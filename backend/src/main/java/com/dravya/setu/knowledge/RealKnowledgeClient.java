package com.dravya.setu.knowledge;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Profile;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.util.LinkedMultiValueMap;
import tools.jackson.databind.ObjectMapper;
import java.io.IOException;

/**
 * HTTP client for Person 3's deployed knowledge service.
 *
 * <p>Person 3 hosts the service on a free Render instance that sleeps when idle, so the first
 * request after a quiet period can take tens of seconds. The read timeout is therefore much
 * more generous than the AI client's and is configurable through
 * {@code KNOWLEDGE_READ_TIMEOUT_MS}.</p>
 */
@Component
@Profile("real-knowledge")
public class RealKnowledgeClient implements KnowledgeClient {

    private static final Logger log =
            LoggerFactory.getLogger(RealKnowledgeClient.class);

    private final RestClient restClient;
    private final String askPath;
    private final String summarizePath;
    private final String audioPath;
    private final ObjectMapper objectMapper = new ObjectMapper();
    private final int readTimeoutMs;
    private final String upstreamHost;

    @Autowired
    public RealKnowledgeClient(
            @Value("${app.knowledge.base-url}") String baseUrl,
            @Value("${app.knowledge.ask-path}") String askPath,
            @Value("${app.knowledge.summarize-path:/api/v1/chat/memory/summarize}") String summarizePath,
            @Value("${app.knowledge.audio-path:/api/v1/chat/audio}") String audioPath,
            @Value("${app.knowledge.connect-timeout-ms}") int connectTimeoutMs,
            @Value("${app.knowledge.read-timeout-ms}") int readTimeoutMs) {

        SimpleClientHttpRequestFactory requestFactory =
                new SimpleClientHttpRequestFactory();

        requestFactory.setConnectTimeout(connectTimeoutMs);
        requestFactory.setReadTimeout(readTimeoutMs);

        this.restClient = RestClient.builder()
                .baseUrl(baseUrl)
                .requestFactory(requestFactory)
                .build();

        this.askPath = askPath;
        this.summarizePath = summarizePath;
        this.audioPath = audioPath;
        this.readTimeoutMs = readTimeoutMs;
        this.upstreamHost = java.net.URI.create(baseUrl).getHost();
    }

    public RealKnowledgeClient(String baseUrl, String askPath, int connectTimeoutMs, int readTimeoutMs) {
        this(baseUrl, askPath, "/api/v1/chat/memory/summarize", "/api/v1/chat/audio", connectTimeoutMs, readTimeoutMs);
    }

    @Override
    public KnowledgeResponse ask(KnowledgeRequest request) {
        return post(askPath, request, KnowledgeResponse.class, request.getRequestId(), "chat");
    }

    @Override
    public SummarizeResponse summarize(SummarizeRequest request) {
        return post(summarizePath, request, SummarizeResponse.class, request.requestId(), "summary");
    }

    @Override
    public KnowledgeResponse askAudio(KnowledgeAudioRequest request) {
        var body = new LinkedMultiValueMap<String, Object>();
        try {
            var resource = new ByteArrayResource(request.audio().getBytes()) {
                @Override public String getFilename() {
                    return request.audio().getOriginalFilename() == null
                            ? "recording" : request.audio().getOriginalFilename();
                }
            };
            var headers = new HttpHeaders();
            headers.setContentType(request.audio().getContentType() == null
                    ? MediaType.APPLICATION_OCTET_STREAM : MediaType.parseMediaType(request.audio().getContentType()));
            body.add("audio", new HttpEntity<>(resource, headers));
        } catch (IOException exception) {
            throw new KnowledgeServiceException("Uploaded audio could not be read", exception);
        }
        body.add("request_id", request.requestId());
        body.add("session_id", request.sessionId());
        if (request.inputLanguage() != null) body.add("input_language", request.inputLanguage());
        body.add("response_language", request.responseLanguage());
        if (request.plantId() != null) body.add("plant_id", request.plantId());
        body.add("conversation_context", objectMapper.writeValueAsString(request.conversationContext()));
        body.add("generate_audio", Boolean.toString(request.generateAudio()));
        return post(audioPath, body, KnowledgeResponse.class, request.requestId(), "audio", MediaType.MULTIPART_FORM_DATA);
    }

    private <T> T post(String path, Object request, Class<T> type, String requestId, String operation) {
        return post(path, request, type, requestId, operation, MediaType.APPLICATION_JSON);
    }

    private <T> T post(String path, Object request, Class<T> type, String requestId,
                       String operation, MediaType contentType) {
        long started = System.nanoTime();
        log.info("Knowledge call started: operation={} request_id={} host={} read_timeout_ms={}",
                operation, requestId, upstreamHost, readTimeoutMs);
        try {

            T response =
                    restClient.post()
                            .uri(path)
                            .contentType(contentType)
                            .accept(MediaType.APPLICATION_JSON)
                            .header("X-Request-Id", requestId)
                            .body(request)
                            .retrieve()
                            .body(type);

            if (response == null) {
                throw new KnowledgeServiceException(
                        "Knowledge service returned an empty response"
                );
            }

            log.info("Knowledge call completed: operation={} request_id={} duration_ms={}",
                    operation, requestId, elapsedMillis(started));
            return response;

        } catch (RestClientResponseException e) {

            log.warn(
                    "Knowledge service returned HTTP {} for request_id={} operation={} duration_ms={}",
                    e.getStatusCode().value(),
                    requestId, operation,
                    elapsedMillis(started)
            );

            throw new KnowledgeServiceException(
                    "Knowledge service request failed with HTTP "
                            + e.getStatusCode().value(),
                    e
            );

        } catch (ResourceAccessException e) {

            log.warn(
                    "Knowledge service connection failed: request_id={} operation={} duration_ms={} reason={} cause={}",
                    requestId, operation,
                    elapsedMillis(started),
                    networkFailure(e.getMostSpecificCause()),
                    e.getMostSpecificCause().getClass().getSimpleName()
            );

            throw new KnowledgeServiceException(
                    "Knowledge service is unreachable or timed out",
                    e
            );

        } catch (RestClientException e) {
            log.warn("Knowledge response could not be read: request_id={} operation={} duration_ms={} cause={}",
                    requestId, operation, elapsedMillis(started), e.getMostSpecificCause().getClass().getSimpleName());
            throw new KnowledgeServiceException(
                    "Knowledge service request failed",
                    e
            );
        }
    }

    private static long elapsedMillis(long started) {
        return java.util.concurrent.TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - started);
    }

    private static String networkFailure(Throwable cause) {
        if (cause instanceof java.net.SocketTimeoutException) {
            String message = cause.getMessage();
            return message != null && message.toLowerCase(java.util.Locale.ROOT).contains("connect")
                    ? "CONNECT_TIMEOUT" : "READ_TIMEOUT";
        }
        if (cause instanceof java.net.UnknownHostException) return "DNS_ERROR";
        if (cause instanceof javax.net.ssl.SSLException) return "TLS_ERROR";
        return "NETWORK_ERROR";
    }
}
