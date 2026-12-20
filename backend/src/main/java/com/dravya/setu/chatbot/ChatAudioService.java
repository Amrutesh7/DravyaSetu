package com.dravya.setu.chatbot;

import com.dravya.setu.knowledge.KnowledgeServiceException;
import com.dravya.setu.storage.AudioContent;
import com.dravya.setu.storage.StorageException;
import com.dravya.setu.storage.StorageService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;

import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/** Decode provider audio, archive the binary in private storage and issue playable signed URLs. */
@Service
@EnableConfigurationProperties(ChatVoiceProperties.class)
public class ChatAudioService {
    private static final Logger log = LoggerFactory.getLogger(ChatAudioService.class);
    private final StorageService storage;
    private final ChatVoiceProperties properties;

    public ChatAudioService(StorageService storage, ChatVoiceProperties properties) {
        this.storage = storage;
        this.properties = properties;
    }

    public record Prepared(ChatAudioData audio, Map<String, Object> voiceOutput) { }

    public void validateInput(MultipartFile audio) {
        if (audio == null || audio.isEmpty()) throw new IllegalArgumentException("audio is required");
        if (audio.getSize() > properties.maxInputBytes()) {
            throw new ResponseStatusException(HttpStatus.PAYLOAD_TOO_LARGE, "Audio exceeds the allowed size");
        }
        String type = AudioContent.normalizeType(audio.getContentType());
        if (AudioContent.isSupportedType(type)) return;
        // Some native clients send octet-stream. Require a recognized file extension in that case.
        if ("application/octet-stream".equals(type) && audio.getOriginalFilename() != null) {
            String name = audio.getOriginalFilename();
            int dot = name.lastIndexOf('.');
            if (dot >= 0 && AudioContent.typeForFormat(name.substring(dot + 1)) != null) return;
        }
        throw new IllegalArgumentException("audio must be MP3, WAV, OGG, WebM, MP4/M4A, AAC or FLAC");
    }

    public Prepared prepare(Map<String, Object> raw, String responseLanguage, Long userId, UUID sessionId) {
        if (raw == null) return new Prepared(null, null);
        if (!raw.containsKey("audio_base64") && Boolean.FALSE.equals(raw.get("available"))) {
            var unavailable = new LinkedHashMap<String, Object>();
            unavailable.put("available", false);
            if (raw.get("message") instanceof String message) {
                unavailable.put("message", message.substring(0, Math.min(message.length(), 1000)));
            }
            return new Prepared(null, unavailable);
        }
        if (!(raw.get("audio_base64") instanceof String encoded) || encoded.isBlank()
                || !(raw.get("format") instanceof String format)) {
            throw new KnowledgeServiceException("Knowledge voice_output is missing audio_base64 or format");
        }
        format = format.strip().toLowerCase(Locale.ROOT);
        String contentType = AudioContent.typeForFormat(format);
        if (contentType == null) throw new KnowledgeServiceException("Knowledge returned an unsupported audio format");
        // Reject overlarge encoded data before creating more copies or allocating decoded bytes.
        long encodedLimit = 4L * ((properties.maxOutputBytes() + 2L) / 3L) + 1024;
        if (encoded.length() > encodedLimit) throw new KnowledgeServiceException("Knowledge audio output exceeds its size limit");
        if (encoded.regionMatches(true, 0, "data:", 0, 5)) {
            int comma = encoded.indexOf(',');
            if (comma < 0 || !encoded.substring(0, comma).toLowerCase(Locale.ROOT).endsWith(";base64")
                    || !contentType.equals(AudioContent.normalizeType(encoded.substring(5, comma - 7)))) {
                throw new KnowledgeServiceException("Knowledge returned invalid audio data URI metadata");
            }
            encoded = encoded.substring(comma + 1);
        }
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(encoded.replaceAll("\\s", ""));
        } catch (IllegalArgumentException exception) {
            throw new KnowledgeServiceException("Knowledge returned invalid base64 audio");
        }
        if (bytes.length == 0 || bytes.length > properties.maxOutputBytes() || !AudioContent.matches(contentType, bytes)) {
            throw new KnowledgeServiceException("Knowledge returned invalid or overlarge audio data");
        }
        String language = raw.get("language") instanceof String value ? value : responseLanguage;
        if (language == null || language.length() > 35 || !language.matches("[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*")) {
            throw new KnowledgeServiceException("Knowledge returned invalid audio language metadata");
        }
        if (userId == null || sessionId == null) throw new IllegalArgumentException("Authenticated audio context is required");
        if (!storage.isEnabled()) throw new StorageException("Private storage must be enabled for audio playback");
        String key = "chat/" + userId + "/" + sessionId + "/" + UUID.randomUUID() + "/answer." + format;
        ChatAudioData audio = new ChatAudioData(key, contentType, format, language, bytes.length);
        try {
            storage.upload(key, bytes, contentType);
            return new Prepared(audio, output(audio));
        } catch (RuntimeException exception) {
            cleanup(audio);
            throw exception;
        }
    }

    private Map<String, Object> output(ChatAudioData audio) {
        String url = storage.displayUrl(audio.storageKey());
        if (url == null || url.isBlank()) throw new StorageException("Could not create audio playback URL");
        return Map.of("available", true, "audio_url", url, "format", audio.format(),
                "content_type", audio.contentType(), "language", audio.language());
    }

    public Map<String, Object> historyOutput(ChatMessage message) {
        if (message.getAudioStorageKey() == null) return null;
        try {
            if (!storage.isEnabled()) throw new StorageException("Private storage is disabled");
            return output(new ChatAudioData(message.getAudioStorageKey(), message.getAudioContentType(),
                    message.getAudioFormat(), message.getAudioLanguage(), message.getAudioSizeBytes()));
        } catch (StorageException exception) {
            log.warn("Chat audio playback URL unavailable: message_id={}", message.getId());
            return Map.of("available", false, "message", "Audio playback is temporarily unavailable");
        }
    }

    public void cleanup(ChatAudioData audio) {
        if (audio == null) return;
        try { storage.delete(audio.storageKey()); }
        catch (RuntimeException exception) { log.warn("Chat audio cleanup failed: cause={}", exception.getClass().getSimpleName()); }
    }
}
