package com.dravya.setu.knowledge;

import tools.jackson.databind.PropertyNamingStrategies;
import tools.jackson.databind.annotation.JsonNaming;
import java.util.List;

/** Backend-owned memory sent to the stateless Knowledge service. */
@JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
public record ConversationContext(String summary, List<RecentMessage> recentMessages) {
    public ConversationContext {
        recentMessages = recentMessages == null ? List.of() : List.copyOf(recentMessages);
    }

    public static ConversationContext empty() {
        return new ConversationContext(null, List.of());
    }

    @JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
    public record RecentMessage(String role, String content) { }
}
