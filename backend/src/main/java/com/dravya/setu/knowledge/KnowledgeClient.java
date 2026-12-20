package com.dravya.setu.knowledge;

/**
 * Internal contract with Person 3's knowledge service.
 *
 * <p>Text chat and rolling-memory summaries are separate internal calls.
 * Audio input uses the provider's multipart endpoint; returned audio is decoded by Spring Boot.</p>
 */
public interface KnowledgeClient {

    KnowledgeResponse ask(KnowledgeRequest request);

    default KnowledgeResponse askAudio(KnowledgeAudioRequest request) {
        throw new KnowledgeServiceException("Knowledge audio chat is not configured");
    }

    default SummarizeResponse summarize(SummarizeRequest request) {
        throw new KnowledgeServiceException("Knowledge summarization is not configured");
    }
}
