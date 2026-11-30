package com.dravya.setu.chatbot;

import com.dravya.setu.common.ClientErrorException;
import com.dravya.setu.common.LanguageService;
import com.dravya.setu.knowledge.KnowledgeClient;
import com.dravya.setu.knowledge.ConversationContext;
import com.dravya.setu.knowledge.KnowledgeRequest;
import com.dravya.setu.knowledge.KnowledgeResponse;
import com.dravya.setu.knowledge.KnowledgeServiceException;
import com.dravya.setu.knowledge.KnowledgeSource;
import com.dravya.setu.knowledge.KnowledgeAudioRequest;
import com.dravya.setu.storage.NoOpStorageService;
import com.dravya.setu.plants.PlantRepository;
import com.dravya.setu.users.User;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
@Service
public class ChatService {
    private static final Logger log = LoggerFactory.getLogger(ChatService.class);

    private static final int MAX_HISTORY_PAGE_SIZE = 100;

    private final KnowledgeClient knowledgeClient;
    private final LanguageService languageService;
    private final ChatSessionRepository chatSessionRepository;
    private final ChatMessageRepository chatMessageRepository;
    private final PlantRepository plantRepository;
    private final ChatPersistenceService persistence;
    private final ObjectMapper objectMapper = new ObjectMapper();

    private final ChatMemoryService memory;
    private final ChatAudioService audioOutput;

    @org.springframework.beans.factory.annotation.Autowired
    public ChatService(
            KnowledgeClient knowledgeClient, LanguageService languageService,
            ChatSessionRepository chatSessionRepository, ChatMessageRepository chatMessageRepository,
            PlantRepository plantRepository,
            ChatPersistenceService persistence, ChatMemoryService memory, ChatAudioService audioOutput) {

        this.knowledgeClient = knowledgeClient;
        this.languageService = languageService;
        this.chatSessionRepository = chatSessionRepository;
        this.chatMessageRepository = chatMessageRepository;
        this.plantRepository = plantRepository;
        this.persistence = persistence;
        this.memory = memory;
        this.audioOutput = audioOutput;
    }

    public ChatService(KnowledgeClient client, LanguageService languages, ChatSessionRepository sessions,
                       ChatMessageRepository messages, PlantRepository plants,
                       ChatPersistenceService persistence, ChatMemoryService memory) {
        this(client, languages, sessions, messages, plants, persistence, memory,
                new ChatAudioService(new NoOpStorageService(), new ChatVoiceProperties(10485760, 10485760)));
    }

    ChatService(KnowledgeClient client, LanguageService languages, ChatSessionRepository sessions,
                ChatMessageRepository messages, PlantRepository plants, boolean enabled, int limit, int chars) {
        this(client, languages, sessions, messages, plants, enabled, limit, chars,
                new ChatPersistenceService(sessions, messages));
    }

    ChatService(KnowledgeClient client, LanguageService languages, ChatSessionRepository sessions,
                ChatMessageRepository messages, PlantRepository plants, boolean enabled, int limit, int chars,
                ChatPersistenceService persistence) {
        this(client, languages, sessions, messages, plants, persistence,
                sessions == null ? null : new ChatMemoryService(client, sessions, messages,
                        new ChatSummaryPersistenceService(sessions, messages),
                        new ChatMemoryProperties(enabled, Math.max(2, limit), Math.max(1, chars),
                                false, Math.max(14, limit + 1), 2000, 500, 64)));
    }

    /** Convenience constructor that does not persist state; intended for tests. */
    ChatService(KnowledgeClient knowledgeClient, LanguageService languageService) {
        this(knowledgeClient, languageService, null, null, null, false, 0, 0);
    }

    public ChatResponse ask(ChatRequest request) {
        return ask(request, UUID.randomUUID().toString());
    }

    public ChatResponse ask(ChatRequest request, String requestId) {
        return ask(request, null, requestId);
    }

    public ChatResponse ask(ChatRequest request, User user, String requestId) {
        requestId = traceId(requestId);
        if (request == null || request.getMessage() == null || request.getMessage().isBlank()) {
            throw new IllegalArgumentException("message is required");
        }
        if (request.getMessage().length() > 4_000) {
            throw new IllegalArgumentException("message must be at most 4000 characters");
        }
        String message = request.getMessage().trim();
        String language = normaliseLanguage(request.getLanguage());
        languageService.requireSupported(language);
        ChatContext context = resolveContext(user, request.getSessionId(), request.getPlantId(), requestId, language);
        KnowledgeRequest outbound = new KnowledgeRequest(requestId, context.sessionId().toString(), message,
                language, language, context.plantCode(), request.isGenerateAudio());
        outbound.setConversationContext(context.memory());
        KnowledgeResponse response = knowledgeClient.ask(outbound);
        validateKnowledgeResponse(response);
        return complete(context, user, language, message, response, request.isGenerateAudio());
    }

    public ChatResponse askVoice(VoiceChatRequest request) {
        return askVoice(request, null, UUID.randomUUID().toString());
    }

    public ChatResponse askVoice(VoiceChatRequest request, String requestId) {
        return askVoice(request, null, requestId);
    }

    public ChatResponse askVoice(VoiceChatRequest request, User user, String requestId) {
        requestId = traceId(requestId);
        if (request == null) throw new IllegalArgumentException("audio is required");
        audioOutput.validateInput(request.getAudio());
        String language = normaliseLanguage(blankToNull(request.getResponseLanguage()) == null
                ? request.getLanguage() : request.getResponseLanguage());
        languageService.requireSupported(language);
        String inputLanguage = blankToNull(request.getInputLanguage());
        if (inputLanguage == null) inputLanguage = blankToNull(request.getLanguage());
        if ("auto".equalsIgnoreCase(inputLanguage)) inputLanguage = null;
        if (inputLanguage != null) languageService.requireSupported(inputLanguage);
        ChatContext context = resolveContext(user, request.getSessionId(), request.getPlantId(), requestId, language);
        KnowledgeResponse response = knowledgeClient.askAudio(new KnowledgeAudioRequest(request.getAudio(), requestId,
                context.sessionId().toString(), inputLanguage, language, context.plantCode(), context.memory(), request.isGenerateAudio()));
        validateKnowledgeResponse(response);
        if (!requestId.equals(response.getRequestId()) || !context.sessionId().toString().equals(response.getSessionId())
                || response.getTranscript() == null || response.getTranscript().isBlank() || response.getAnswer().isBlank()) {
            throw new KnowledgeServiceException("Knowledge returned invalid audio-chat metadata or transcript");
        }
        return complete(context, user, language, response.getTranscript(), response, request.isGenerateAudio());
    }

    private ChatContext resolveContext(User user, UUID requestedSession, String requestedPlant,
                                       String requestId, String language) {
        String plantCode = blankToNull(requestedPlant);
        boolean persist = user != null && chatSessionRepository != null;
        ChatSession existing = null;
        Long plantDatabaseId = null;
        if (persist) {
            if (requestedSession != null) {
                existing = chatSessionRepository.findByIdAndUserId(requestedSession, user.getId())
                        .orElseThrow(() -> ClientErrorException.notFound("Chat session not found"));
                if (plantCode == null && existing.getPlantId() != null) {
                    plantCode = plantRepository.findById(existing.getPlantId()).map(plant -> plant.getPlantCode()).orElse(null);
                }
            }
            if (plantCode != null) plantDatabaseId = resolvePlantDatabaseId(plantCode);
        }
        UUID sessionId = existing != null ? existing.getId()
                : requestedSession != null ? requestedSession : UUID.randomUUID();
        ConversationContext context = existing == null || memory == null
                ? ConversationContext.empty() : memory.prepare(existing, requestId, language);
        return new ChatContext(sessionId, existing != null, persist, plantDatabaseId, plantCode, context);
    }

    private ChatResponse complete(ChatContext context, User user, String language, String question,
                                  KnowledgeResponse response, boolean generateAudio) {
        ChatAudioService.Prepared prepared = generateAudio
                ? audioOutput.prepare(response.getVoiceOutput(), response.getLanguage(), user == null ? null : user.getId(), context.sessionId())
                : new ChatAudioService.Prepared(null, null);
        try {
            ChatResponse result = new ChatResponse(response.getRequestId(), context.sessionId(),
                    response.getDetectedLanguage(), response.getTranscript(), response.getAnswer(), response.getLanguage(),
                    sourcesOrEmpty(response), prepared.voiceOutput(), warningsOrEmpty(response));
            if (context.persist()) {
                persistence.save(context.sessionId(), context.existing(), user.getId(), context.plantDatabaseId(), language,
                        question, response.getAnswer(), objectMapper.writeValueAsString(result.getSources()), prepared.audio());
            }
            return result;
        } catch (RuntimeException exception) {
            cleanupFailedAudio(prepared.audio());
            throw exception;
        }
    }

    private void cleanupFailedAudio(ChatAudioData audio) {
        if (audio == null) return;
        try {
            // A connection failure at commit can leave the transaction outcome uncertain.
            // Do not delete audio already referenced by a committed message.
            if (chatMessageRepository == null || !chatMessageRepository.existsByAudioStorageKey(audio.storageKey())) {
                audioOutput.cleanup(audio);
            }
        } catch (DataAccessException exception) {
            log.warn("Chat audio cleanup deferred because commit status could not be checked");
        }
    }

    private static String traceId(String requestId) {
        return requestId == null || requestId.isBlank() ? UUID.randomUUID().toString() : requestId;
    }

    private record ChatContext(UUID sessionId, boolean existing, boolean persist, Long plantDatabaseId,
                               String plantCode, ConversationContext memory) { }

    // ---------------------------------------------------------------- chat history

    public Page<ChatSessionSummary> getSessions(User user, int page, int size) {
        requirePaging(page, size);
        requirePersistence();

        Map<Long, String> plantCodes = new HashMap<>();

        return chatSessionRepository
                .findByUserIdOrderByUpdatedAtDesc(user.getId(), PageRequest.of(page, size))
                .map(session -> toSummary(session, plantCodes));
    }

    public ChatSessionSummary getSession(UUID sessionId, User user) {
        requirePersistence();
        return toSummary(requireSession(sessionId, user), new HashMap<>());
    }

    public Page<ChatMessageResponse> getSessionMessages(UUID sessionId, User user, int page, int size) {
        requirePaging(page, size);
        requirePersistence();

        // Ownership check before reading messages.
        requireSession(sessionId, user);

        return chatMessageRepository
                .findBySessionIdOrderByCreatedAtAsc(sessionId, PageRequest.of(page, size))
                .map(this::toMessageResponse);
    }

    private ChatSession requireSession(UUID sessionId, User user) {
        return chatSessionRepository.findByIdAndUserId(sessionId, user.getId())
                .orElseThrow(() -> ClientErrorException.notFound("Chat session not found"));
    }

    private ChatSessionSummary toSummary(ChatSession session, Map<Long, String> plantCodes) {
        return new ChatSessionSummary(
                session.getId(),
                resolvePlantCode(session.getPlantId(), plantCodes),
                session.getLanguage(),
                session.getCreatedAt(),
                session.getUpdatedAt());
    }

    private ChatMessageResponse toMessageResponse(ChatMessage message) {
        return new ChatMessageResponse(
                message.getId(),
                roleLabel(message.getRole()),
                message.getContent(),
                parseSources(message.getSourcesJson()),
                message.getCreatedAt(),
                audioOutput.historyOutput(message));
    }

    private String resolvePlantCode(Long plantDatabaseId, Map<Long, String> cache) {
        if (plantDatabaseId == null || plantRepository == null) {
            return null;
        }
        if (cache.containsKey(plantDatabaseId)) {
            return cache.get(plantDatabaseId);
        }
        String plantCode = plantRepository.findById(plantDatabaseId)
                .map(plant -> plant.getPlantCode())
                .orElse(null);
        cache.put(plantDatabaseId, plantCode);
        return plantCode;
    }

    private List<KnowledgeSource> parseSources(String sourcesJson) {
        if (sourcesJson == null || sourcesJson.isBlank()) {
            return List.of();
        }
        try {
            List<KnowledgeSource> sources =
                    objectMapper.readValue(sourcesJson, new TypeReference<List<KnowledgeSource>>() { });
            return sources == null ? List.of() : sources;
        } catch (RuntimeException exception) {
            // A malformed legacy row must not break history reads.
            return List.of();
        }
    }

    private static void requirePaging(int page, int size) {
        if (page < 0 || size < 1 || size > MAX_HISTORY_PAGE_SIZE) {
            throw ClientErrorException.badRequest(
                    "page must be non-negative and size must be between 1 and " + MAX_HISTORY_PAGE_SIZE);
        }
    }

    private void requirePersistence() {
        if (chatSessionRepository == null || chatMessageRepository == null) {
            throw ClientErrorException.notFound("Chat history is not available");
        }
    }

    private void validateKnowledgeResponse(KnowledgeResponse response) {

        if (response == null) {
            throw new KnowledgeServiceException(
                    "Knowledge service returned an empty response"
            );
        }

        if (response.getRequestId() == null || response.getRequestId().isBlank()) {
            throw new KnowledgeServiceException(
                    "Knowledge service returned an invalid request_id"
            );
        }

        if (response.getAnswer() == null) {
            throw new KnowledgeServiceException(
                    "Knowledge service returned a null answer"
            );
        }

        if (response.getLanguage() == null || response.getLanguage().isBlank()) {
            throw new KnowledgeServiceException(
                    "Knowledge service returned an invalid language"
            );
        }

        /*
         * detected_language, transcript, sources and warnings are required by Person 3's
         * published contract, but a missing list should not discard a usable answer, so
         * nulls are normalised instead of rejected.
         */
    }

    private Long resolvePlantDatabaseId(String plantCode) {
        return plantRepository.findByPlantCode(plantCode)
                .map(plant -> plant.getId())
                .orElseThrow(() -> ClientErrorException.badRequest("Unknown plant_id: " + plantCode));
    }

    private static List<KnowledgeSource> sourcesOrEmpty(KnowledgeResponse response) {
        return response.getSources() == null ? List.of() : response.getSources();
    }

    private static List<String> warningsOrEmpty(KnowledgeResponse response) {
        return response.getWarnings() == null ? List.of() : response.getWarnings();
    }

    private static String roleLabel(String role) {
        return "ASSISTANT".equalsIgnoreCase(role) ? "assistant" : "user";
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private static String normaliseLanguage(String language) {
        return language == null || language.isBlank() ? "en" : language.trim();
    }
}
