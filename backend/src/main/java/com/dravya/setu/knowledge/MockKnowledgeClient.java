package com.dravya.setu.knowledge;

import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;

/**
 * Default knowledge client. It mirrors the deployed response shape exactly so that the public
 * API contract is the same whether the real service is wired in or not.
 */
@Component
@Profile("!real-knowledge")
public class MockKnowledgeClient implements KnowledgeClient {

    @Override
    public KnowledgeResponse askAudio(KnowledgeAudioRequest request) {
        KnowledgeResponse response = ask(new KnowledgeRequest(request.requestId(), request.sessionId(),
                "Mock transcribed voice question.", request.inputLanguage() == null ? "en" : request.inputLanguage(),
                request.responseLanguage(), request.plantId(), request.generateAudio()));
        response.setTranscript("Mock transcribed voice question.");
        return response;
    }

    @Override
    public SummarizeResponse summarize(SummarizeRequest request) {
        StringBuilder text = new StringBuilder();
        if (request.existingSummary() != null) text.append(request.existingSummary()).append("\n");
        for (SummarizeRequest.Message message : request.messagesToSummarize()) {
            text.append(message.role()).append(": ").append(message.content()).append("\n");
        }
        // A bounded deterministic fixture, not an LLM-generated semantic summary.
        String summary = text.toString().strip();
        int limit = request.summaryMaxTokens() * 3;
        if (summary.codePointCount(0, summary.length()) > limit) {
            summary = summary.substring(0, summary.offsetByCodePoints(0, limit));
        }
        var messages = request.messagesToSummarize();
        return new SummarizeResponse(request.requestId(), request.sessionId(), summary,
                messages.size(), messages.getLast().messageId(),
                (summary.codePointCount(0, summary.length()) + 3) / 4,
                List.of("Conversation summary is mocked during local development"));
    }

    @Override
    public KnowledgeResponse ask(KnowledgeRequest request) {

        KnowledgeResponse response =
                new KnowledgeResponse();

        response.setRequestId(request.getRequestId());

        response.setSessionId(
                request.getSessionId()
        );

        response.setDetectedLanguage(
                request.getInputLanguage()
        );

        // Text input never carries a transcript.
        response.setTranscript(
                null
        );

        response.setAnswer(
                "This is a temporary knowledge-service response for "
                        + (request.getPlantId() == null ? "general plant knowledge" : request.getPlantId())
                        + "."
        );

        response.setLanguage(
                request.getResponseLanguage()
        );

        response.setSources(
                List.of(new KnowledgeSource(
                        "SRC_MOCK_001",
                        "Mock medicinal plant reference",
                        "mock-plant-reference.md"
                ))
        );

        if (request.isGenerateAudio()) {
            response.setVoiceOutput(Map.of(
                    "available", false,
                    "message", "Mock audio output is not generated"
            ));
            response.setWarnings(List.of(
                    "Voice output is mocked during local development"
            ));
        } else {
            response.setVoiceOutput(
                    null
            );
            response.setWarnings(
                    List.of()
            );
        }

        return response;
    }
}
