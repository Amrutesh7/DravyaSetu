package com.dravya.setu.chatbot;

/** Durable object reference, never base64 data or an expiring signed URL. */
public record ChatAudioData(String storageKey, String contentType, String format,
                            String language, long sizeBytes) { }
