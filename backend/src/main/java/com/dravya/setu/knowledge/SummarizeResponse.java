package com.dravya.setu.knowledge;

import tools.jackson.databind.PropertyNamingStrategies;
import tools.jackson.databind.annotation.JsonNaming;
import java.util.List;

@JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
public record SummarizeResponse(
        String requestId, String sessionId, String summary, Integer summarizedMessageCount,
        String summarizedThroughMessageId, Integer summaryTokenCount, List<String> warnings) { }
