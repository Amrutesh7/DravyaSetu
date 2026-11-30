package com.dravya.setu.chatbot;

import com.dravya.setu.knowledge.ConversationContext;
import com.dravya.setu.knowledge.KnowledgeClient;
import com.dravya.setu.knowledge.KnowledgeServiceException;
import com.dravya.setu.knowledge.SummarizeRequest;
import com.dravya.setu.knowledge.SummarizeResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;

/** Rolling summary + recent raw messages, using committed database messages only. */
@Service
@EnableConfigurationProperties(ChatMemoryProperties.class)
public class ChatMemoryService {
    private static final Logger log = LoggerFactory.getLogger(ChatMemoryService.class);
    private final KnowledgeClient knowledge;
    private final ChatSessionRepository sessions;
    private final ChatMessageRepository messages;
    private final ChatSummaryPersistenceService persistence;
    private final ChatMemoryProperties settings;

    public ChatMemoryService(KnowledgeClient knowledge, ChatSessionRepository sessions,
                             ChatMessageRepository messages, ChatSummaryPersistenceService persistence,
                             ChatMemoryProperties settings) {
        this.knowledge = knowledge;
        this.sessions = sessions;
        this.messages = messages;
        this.persistence = persistence;
        this.settings = settings;
    }

    public ConversationContext prepare(ChatSession ownedSession, String requestId, String language) {
        if (!settings.historyEnabled()) return ConversationContext.empty();
        ChatSession snapshot = ownedSession;
        if (settings.summaryEnabled()) {
            try {
                summarizeOlderMessages(snapshot, requestId, language);
            } catch (RuntimeException exception) {
                // Compression is optional. Keep the cursor unchanged and try again on a later turn.
                log.warn("Chat summary unavailable: request_id={} session_id={} cause={}",
                        requestId, snapshot.getId(), exception.getClass().getSimpleName());
            }
            // Re-read even after a lost race: use the winning summary, never a stale local candidate.
            snapshot = sessions.findByIdAndUserId(snapshot.getId(), snapshot.getUserId())
                    .orElseThrow(() -> com.dravya.setu.common.ClientErrorException.notFound("Chat session not found"));
        }
        List<ChatMessage> recent = messages.findBySessionIdAndIdGreaterThanOrderByIdDesc(
                snapshot.getId(), snapshot.getSummaryThroughMessageId(),
                PageRequest.of(0, settings.historyMessageLimit()));
        List<ConversationContext.RecentMessage> context = new ArrayList<>();
        int budget = settings.historyCharLimit();
        for (ChatMessage message : recent) {
            String content = message.getContent();
            if (content == null || content.isBlank()) continue;
            int length = content.codePointCount(0, content.length());
            if (length > budget) {
                // Keep the newest useful message rather than returning an empty context.
                if (context.isEmpty() && budget > 0) {
                    context.add(new ConversationContext.RecentMessage(role(message),
                            content.substring(0, content.offsetByCodePoints(0, budget))));
                }
                break;
            }
            context.add(new ConversationContext.RecentMessage(role(message), content));
            budget -= length;
        }
        Collections.reverse(context);
        return new ConversationContext(snapshot.getConversationSummary(), context);
    }

    private void summarizeOlderMessages(ChatSession session, String requestId, String language) {
        int keep = settings.historyMessageLimit();
        // Bounded loading/cost, including when enabling summaries on a very old session.
        var pending = messages.findBySessionIdAndIdGreaterThanOrderByIdAsc(
                session.getId(), session.getSummaryThroughMessageId(),
                PageRequest.of(0, settings.summaryBatchMessageLimit() + keep));
        if (pending.getNumberOfElements() <= keep) return;

        long characters = pending.getContent().stream().map(ChatMessage::getContent)
                .filter(java.util.Objects::nonNull)
                .mapToLong(value -> value.codePointCount(0, value.length())).sum();
        // An estimate only: the provider does not publish its tokenizer.
        long estimatedTokens = (characters + 3) / 4;
        if (pending.getTotalElements() < settings.summaryTriggerMessages()
                && estimatedTokens < settings.summaryTriggerEstimatedTokens()) return;

        int count = Math.min(settings.summaryBatchMessageLimit(), pending.getNumberOfElements() - keep);
        // Never compress half of a normal user/assistant turn.
        while (count > 0 && !"ASSISTANT".equals(pending.getContent().get(count - 1).getRole())) count--;
        if (count == 0) return;
        List<ChatMessage> candidates = pending.getContent().subList(0, count);
        List<SummarizeRequest.Message> payload = candidates.stream()
                .map(item -> new SummarizeRequest.Message(item.getId().toString(), role(item),
                        item.getContent(), item.getCreatedAt().toString())).toList();
        SummarizeRequest request = new SummarizeRequest(requestId, session.getId().toString(),
                session.getConversationSummary(), payload, settings.summaryMaxTokens(), language, Map.of());
        SummarizeResponse response = knowledge.summarize(request);
        validateSummary(request, response);
        long through = candidates.getLast().getId();
        boolean saved = persistence.save(session.getId(), session.getUserId(), session.getSummaryThroughMessageId(),
                through, count, response.summary().strip(), response.summaryTokenCount());
        log.info("Chat summary processed: request_id={} session_id={} message_count={} saved={}",
                requestId, session.getId(), count, saved);
    }

    private static void validateSummary(SummarizeRequest request, SummarizeResponse response) {
        if (response == null || !request.requestId().equals(response.requestId())
                || !request.sessionId().equals(response.sessionId())
                || response.summary() == null || response.summary().isBlank() || response.summary().length() > 32_000
                || response.summarizedMessageCount() == null
                || response.summarizedMessageCount() != request.messagesToSummarize().size()
                || !request.messagesToSummarize().getLast().messageId().equals(response.summarizedThroughMessageId())
                || response.summaryTokenCount() == null || response.summaryTokenCount() < 0) {
            throw new KnowledgeServiceException("Knowledge service returned invalid summary metadata");
        }
    }

    private static String role(ChatMessage message) {
        return "ASSISTANT".equals(message.getRole()) ? "assistant" : "user";
    }
}
