package com.dravya.setu.storage;

import java.util.Locale;
import java.util.Map;

/** Audio MIME aliases and container signatures; no decoding/transcoding of user recordings. */
public final class AudioContent {
    private static final Map<String, String> TYPES = Map.of(
            "mp3", "audio/mpeg", "wav", "audio/wav", "ogg", "audio/ogg", "webm", "audio/webm",
            "mp4", "audio/mp4", "m4a", "audio/mp4", "aac", "audio/aac", "flac", "audio/flac");
    private AudioContent() { }

    public static String normalizeType(String type) {
        if (type == null) return null;
        String value = type.split(";", 2)[0].strip().toLowerCase(Locale.ROOT);
        return switch (value) {
            case "audio/mp3", "audio/x-mp3" -> "audio/mpeg";
            case "audio/x-wav", "audio/wave" -> "audio/wav";
            case "audio/x-m4a" -> "audio/mp4";
            case "audio/x-flac" -> "audio/flac";
            default -> value;
        };
    }

    public static String typeForFormat(String format) {
        return format == null ? null : TYPES.get(format.toLowerCase(Locale.ROOT));
    }

    public static boolean isSupportedType(String type) {
        String normalized = normalizeType(type);
        return normalized != null && TYPES.containsValue(normalized);
    }

    public static boolean matches(String type, byte[] bytes) {
        String normalized = normalizeType(type);
        if (bytes == null || bytes.length < 4 || normalized == null) return false;
        return switch (normalized) {
            case "audio/mpeg" -> starts(bytes, "ID3") || ((bytes[0] & 255) == 255
                    && (bytes[1] & 224) == 224 && (bytes[1] & 6) != 0);
            case "audio/wav" -> bytes.length >= 12 && starts(bytes, "RIFF") && at(bytes, 8, "WAVE");
            case "audio/ogg" -> starts(bytes, "OggS");
            case "audio/webm" -> (bytes[0] & 255) == 0x1a && (bytes[1] & 255) == 0x45
                    && (bytes[2] & 255) == 0xdf && (bytes[3] & 255) == 0xa3;
            case "audio/mp4" -> bytes.length >= 12 && at(bytes, 4, "ftyp");
            case "audio/aac" -> (bytes[0] & 255) == 255 && (bytes[1] & 246) == 240;
            case "audio/flac" -> starts(bytes, "fLaC");
            default -> false;
        };
    }
    private static boolean starts(byte[] bytes, String signature) { return at(bytes, 0, signature); }
    private static boolean at(byte[] bytes, int offset, String signature) {
        if (bytes.length < offset + signature.length()) return false;
        for (int i=0; i<signature.length(); i++) if (bytes[offset+i] != (byte)signature.charAt(i)) return false;
        return true;
    }
}
