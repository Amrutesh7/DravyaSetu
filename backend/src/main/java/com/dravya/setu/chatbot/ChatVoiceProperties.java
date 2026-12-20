package com.dravya.setu.chatbot;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

@ConfigurationProperties("app.chat.voice")
public record ChatVoiceProperties(@DefaultValue("10485760") int maxInputBytes,
                                   @DefaultValue("10485760") int maxOutputBytes) {
    public ChatVoiceProperties {
        if (maxInputBytes < 1 || maxInputBytes > 10485760 || maxOutputBytes < 1 || maxOutputBytes > 20971520) {
            throw new IllegalArgumentException("Chat audio limits must be positive, with input at most 10 MiB and output at most 20 MiB");
        }
    }
}
