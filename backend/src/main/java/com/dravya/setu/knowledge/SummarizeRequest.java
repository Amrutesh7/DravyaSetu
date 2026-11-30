package com.dravya.setu.knowledge;

import tools.jackson.databind.PropertyNamingStrategies;
import tools.jackson.databind.annotation.JsonNaming;
import java.util.List;
import java.util.Map;

/** POST /api/v1/chat/memory/summarize on the internal Knowledge service. */
@JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
public record SummarizeRequest(
        String requestId, String sessionId, String existingSummary,
        List<Message> messagesToSummarize, int summaryMaxTokens,
        String language, Map<String, Object> metadata) {

    @JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
    public record Message(String messageId, String role, String content, String createdAt) { }
}
