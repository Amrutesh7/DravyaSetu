package com.dravya.setu.chatbot;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties("app.chat")
public record ChatMemoryProperties(
        @DefaultValue("true") boolean historyEnabled,
        @DefaultValue("6") int historyMessageLimit,
        @DefaultValue("2000") int historyCharLimit,
        @DefaultValue("true") boolean summaryEnabled,
        @DefaultValue("14") int summaryTriggerMessages,
        @DefaultValue("2000") int summaryTriggerEstimatedTokens,
        @DefaultValue("500") int summaryMaxTokens,
        @DefaultValue("64") int summaryBatchMessageLimit) {

    public ChatMemoryProperties {
        if (historyMessageLimit < 2 || historyMessageLimit > 100 || historyMessageLimit % 2 != 0
                || historyCharLimit < 1 || summaryTriggerMessages <= historyMessageLimit
                || summaryTriggerEstimatedTokens < 1 || summaryMaxTokens < 100
                || summaryMaxTokens > 2000 || summaryBatchMessageLimit < 2
                || summaryBatchMessageLimit > 200) {
            throw new IllegalArgumentException("Invalid chat memory settings: keep an even 2-100 recent messages, "
                    + "trigger above that count, use positive budgets, 100-2000 summary tokens and 2-200 batch messages");
        }
    }
}
