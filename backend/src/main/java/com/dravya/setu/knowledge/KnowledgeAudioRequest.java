package com.dravya.setu.knowledge;

import org.springframework.web.multipart.MultipartFile;

/** Internal multipart audio request; uploaded bytes are forwarded without transcoding. */
public record KnowledgeAudioRequest(
        MultipartFile audio, String requestId, String sessionId,
        String inputLanguage, String responseLanguage, String plantId,
        ConversationContext conversationContext, boolean generateAudio) { }
