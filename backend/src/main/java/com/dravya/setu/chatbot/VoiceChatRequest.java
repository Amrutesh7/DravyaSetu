package com.dravya.setu.chatbot;

import org.springframework.web.multipart.MultipartFile;
import java.util.UUID;
import tools.jackson.databind.PropertyNamingStrategies;
import tools.jackson.databind.annotation.JsonNaming;
import io.swagger.v3.oas.annotations.media.Schema;

@JsonNaming(PropertyNamingStrategies.SnakeCaseStrategy.class)
public class VoiceChatRequest {
    @Schema(type = "string", format = "binary", requiredMode = Schema.RequiredMode.REQUIRED)
    private MultipartFile audio;
    private String plantId;
    private String language;
    private String inputLanguage;
    private String responseLanguage;
    private UUID sessionId;
    @Schema(defaultValue = "true")
    private boolean generateAudio = true;

    public MultipartFile getAudio() { return audio; }
    public String getPlantId() { return plantId; }
    public String getLanguage() { return language; }
    public String getInputLanguage() { return inputLanguage; }
    public String getResponseLanguage() { return responseLanguage; }
    public UUID getSessionId() { return sessionId; }
    public boolean isGenerateAudio() { return generateAudio; }
    public void setAudio(MultipartFile audio) { this.audio = audio; }
    public void setPlantId(String plantId) { this.plantId = plantId; }
    public void setLanguage(String language) { this.language = language; }
    public void setInputLanguage(String value) { inputLanguage = value; }
    public void setResponseLanguage(String value) { responseLanguage = value; }
    public void setSessionId(UUID value) { sessionId = value; }
    public void setGenerateAudio(boolean value) { generateAudio = value; }
}
