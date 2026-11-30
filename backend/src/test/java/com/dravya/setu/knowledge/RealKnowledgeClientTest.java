package com.dravya.setu.knowledge;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.ObjectMapper;
import org.springframework.mock.web.MockMultipartFile;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class RealKnowledgeClientTest {

    private HttpServer server;
    private RealKnowledgeClient knowledgeClient;

    @BeforeEach
    void setUp() throws IOException {

        server = HttpServer.create(
                new InetSocketAddress("localhost", 0),
                0
        );

        server.start();

        int port = server.getAddress().getPort();

        knowledgeClient = new RealKnowledgeClient(
                "http://localhost:" + port,
                "/knowledge/chat",
                2000,
                2000
        );
    }

    @AfterEach
    void tearDown() {

        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void ask_shouldSendTheDeployedRequestContract()
            throws Exception {

        AtomicReference<String> body = new AtomicReference<>();
        AtomicReference<String> requestIdHeader = new AtomicReference<>();

        server.createContext(
                "/knowledge/chat",
                exchange -> {
                    body.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
                    requestIdHeader.set(exchange.getRequestHeaders().getFirst("X-Request-Id"));
                    sendResponse(exchange, 200, canonicalResponse());
                }
        );

        KnowledgeRequest request = new KnowledgeRequest(
                "REQ_001",
                "SESSION_001",
                "What are the traditional uses of Tulasi?",
                "en",
                "kn",
                "PLANT_033",
                false
        );

        knowledgeClient.ask(request);

        String sent = body.get();

        assertNotNull(sent);
        assertTrue(sent.contains("\"request_id\":\"REQ_001\""), sent);
        assertTrue(sent.contains("\"session_id\":\"SESSION_001\""), sent);
        assertTrue(sent.contains("\"input_type\":\"text\""), sent);
        assertTrue(sent.contains("\"input_language\":\"en\""), sent);
        assertTrue(sent.contains("\"response_language\":\"kn\""), sent);
        assertTrue(sent.contains("\"plant_id\":\"PLANT_033\""), sent);
        assertTrue(sent.contains("\"generate_audio\":false"), sent);
        assertTrue(sent.contains("\"conversation_context\":{\"summary\":null,\"recent_messages\":[]}"), sent);
        assertFalse(sent.contains("\"language\":"), sent);

        assertEquals("REQ_001", requestIdHeader.get());
    }

    @Test
    void ask_shouldDeserializeTheDeployedResponseContract()
            throws Exception {

        server.createContext(
                "/knowledge/chat",
                exchange -> sendResponse(exchange, 200, canonicalResponse())
        );

        KnowledgeResponse response = knowledgeClient.ask(new KnowledgeRequest(
                "REQ_001", "SESSION_001", "What are the traditional uses of Tulasi?",
                "en", null));

        assertNotNull(response);

        assertEquals("REQ_001", response.getRequestId());
        assertEquals("SESSION_001", response.getSessionId());
        assertEquals("en", response.getDetectedLanguage());
        assertNull(response.getTranscript());
        assertEquals("Tulasi is traditionally used for various purposes.", response.getAnswer());
        assertEquals("en", response.getLanguage());
        assertNotNull(response.getSources());
        assertEquals(1, response.getSources().size());
        assertEquals("SRC_001", response.getSources().get(0).getSourceId());
        assertEquals("Tulasi", response.getSources().get(0).getTitle());
        assertEquals("Tulasi.pdf", response.getSources().get(0).getReference());
        assertNull(response.getVoiceOutput());
        assertNotNull(response.getWarnings());
        assertTrue(response.getWarnings().isEmpty());
    }

    @Test
    void ask_shouldThrowKnowledgeServiceException_whenServerReturns500()
            throws Exception {

        server.createContext(
                "/knowledge/chat",
                exchange ->
                        sendResponse(
                                exchange,
                                500,
                                """
                                {
                                  "detail": "internal server error"
                                }
                                """
                        )
        );

        assertThrows(
                KnowledgeServiceException.class,
                () -> knowledgeClient.ask(new KnowledgeRequest(
                        "REQ_001", "SESSION_001", "What is this plant used for?",
                        "en", "PLANT_001"))
        );
    }

    @Test
    void ask_shouldThrowKnowledgeServiceException_whenResponseBodyIsEmpty()
            throws Exception {

        server.createContext(
                "/knowledge/chat",
                exchange -> sendResponse(exchange, 200, "")
        );

        assertThrows(
                KnowledgeServiceException.class,
                () -> knowledgeClient.ask(new KnowledgeRequest(
                        "REQ_001", "SESSION_001", "What is this plant used for?",
                        "en", "PLANT_001"))
        );
    }

    @Test
    void summarizeUsesThePublishedEndpointAndPreservesRollingMemoryFields() throws Exception {
        AtomicReference<String> body = new AtomicReference<>();
        AtomicReference<String> trace = new AtomicReference<>();
        server.createContext("/api/v1/chat/memory/summarize", exchange -> {
            body.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            trace.set(exchange.getRequestHeaders().getFirst("X-Request-Id"));
            sendResponse(exchange, 200, """
                    {"request_id":"REQ_2","session_id":"SESSION_1","summary":"Merged memory",
                     "summarized_message_count":1,"summarized_through_message_id":"12",
                     "summary_token_count":3,"warnings":[]}
                    """);
        });
        var response = knowledgeClient.summarize(new SummarizeRequest("REQ_2", "SESSION_1", "Previous memory",
                List.of(new SummarizeRequest.Message("12", "assistant", "Earlier answer", "2026-11-28T09:00:00Z")),
                500, "kn", Map.of()));
        var json = new ObjectMapper().readTree(body.get());
        assertEquals("Previous memory", json.get("existing_summary").asString());
        assertEquals("12", json.get("messages_to_summarize").get(0).get("message_id").asString());
        assertEquals("kn", json.get("language").asString());
        assertEquals(500, json.get("summary_max_tokens").asInt());
        assertEquals("REQ_2", trace.get());
        assertEquals("Merged memory", response.summary());
        assertEquals("12", response.summarizedThroughMessageId());
        assertEquals(1, response.summarizedMessageCount());
    }

    @Test
    void chatSendsTheQuestionSeparatelyFromSummaryAndRecentMessages() throws Exception {
        AtomicReference<String> body = new AtomicReference<>();
        server.createContext("/knowledge/chat", exchange -> {
            body.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            sendResponse(exchange, 200, canonicalResponse());
        });
        var request = new KnowledgeRequest("REQ_001", "SESSION_001", "Current question", "en", null);
        request.setConversationContext(new ConversationContext("Saved memory",
                List.of(new ConversationContext.RecentMessage("user", "Earlier question"))));
        knowledgeClient.ask(request);
        var json = new ObjectMapper().readTree(body.get());
        assertEquals("Current question", json.get("message").asString());
        assertEquals("Saved memory", json.get("conversation_context").get("summary").asString());
        assertEquals("Earlier question", json.get("conversation_context").get("recent_messages").get(0).get("content").asString());
    }

    @Test
    void failedSummaryResponseBecomesAControlledKnowledgeException() {
        server.createContext("/api/v1/chat/memory/summarize", exchange -> sendResponse(exchange, 503, "{}"));
        assertThrows(KnowledgeServiceException.class, () -> knowledgeClient.summarize(
                new SummarizeRequest("REQ", "SESSION", null,
                        List.of(new SummarizeRequest.Message("1", "user", "Question", "2026-11-28T09:00:00Z")),
                        500, "en", Map.of())));
    }

    @Test
    void audioMultipartPreservesOriginalBytesAndSendsStructuredContextAsJsonText() throws Exception {
        byte[] original = {(byte)255, 0, 1, 2, (byte)144};
        AtomicReference<byte[]> body = new AtomicReference<>();
        AtomicReference<String> contentType = new AtomicReference<>();
        AtomicReference<String> trace = new AtomicReference<>();
        server.createContext("/api/v1/chat/audio", exchange -> {
            body.set(exchange.getRequestBody().readAllBytes());
            contentType.set(exchange.getRequestHeaders().getFirst("Content-Type"));
            trace.set(exchange.getRequestHeaders().getFirst("X-Request-Id"));
            sendResponse(exchange, 200, canonicalResponse());
        });
        knowledgeClient.askAudio(new KnowledgeAudioRequest(
                new MockMultipartFile("audio", "voice.webm", "audio/webm;codecs=opus", original),
                "REQ_001", "SESSION_001", null, "kn", "PLANT_033",
                new ConversationContext("Earlier summary", List.of(new ConversationContext.RecentMessage("user", "Earlier question"))), true));
        String sent = new String(body.get(), StandardCharsets.ISO_8859_1);
        assertTrue(contentType.get().startsWith("multipart/form-data;"), contentType.get());
        assertTrue(sent.contains(new String(original, StandardCharsets.ISO_8859_1)));
        assertTrue(sent.contains("filename=\"voice.webm\""),sent);
        assertTrue(sent.contains("audio/webm;codecs=opus"),sent);
        assertTrue(sent.contains("name=\"request_id\""),sent);
        assertTrue(sent.contains("REQ_001"),sent);
        assertTrue(sent.contains("name=\"response_language\""),sent);
        assertTrue(sent.contains("name=\"generate_audio\""),sent);
        assertTrue(sent.contains("\"summary\":\"Earlier summary\""),sent);
        assertTrue(sent.contains("\"recent_messages\":[{\"role\":\"user\",\"content\":\"Earlier question\"}]"),sent);
        assertFalse(sent.contains("name=\"input_language\""),sent);
        assertEquals("REQ_001",trace.get());
    }

    @Test
    void audioChatMapsProviderFailuresToControlledKnowledgeErrors() {
        server.createContext("/api/v1/chat/audio", exchange -> sendResponse(exchange, 503, "{\"detail\":\"STT unavailable\"}"));
        assertThrows(KnowledgeServiceException.class, () -> knowledgeClient.askAudio(new KnowledgeAudioRequest(
                new MockMultipartFile("audio","voice.wav","audio/wav",new byte[]{1,2,3}),
                "REQ","SESSION","en","en",null,ConversationContext.empty(),false)));
    }

    private String canonicalResponse() {
        return """
                {
                  "request_id": "REQ_001",
                  "session_id": "SESSION_001",
                  "detected_language": "en",
                  "transcript": null,
                  "answer": "Tulasi is traditionally used for various purposes.",
                  "language": "en",
                  "sources": [
                    {
                      "source_id": "SRC_001",
                      "title": "Tulasi",
                      "reference": "Tulasi.pdf"
                    }
                  ],
                  "voice_output": null,
                  "warnings": []
                }
                """;
    }

    private void sendResponse(
            HttpExchange exchange,
            int statusCode,
            String responseBody)
            throws IOException {

        byte[] bytes =
                responseBody.getBytes(
                        StandardCharsets.UTF_8
                );

        exchange.getResponseHeaders()
                .set(
                        "Content-Type",
                        "application/json"
                );

        exchange.sendResponseHeaders(
                statusCode,
                bytes.length
        );

        try (OutputStream outputStream =
                     exchange.getResponseBody()) {

            outputStream.write(bytes);
        }
    }
}
