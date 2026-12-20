
import re
import html
import logging
from io import BytesIO

import edge_tts


logger = logging.getLogger(__name__)


# --------------------------------------------------
# LANGUAGE VOICES
# --------------------------------------------------

LANGUAGE_VOICES = {
    "en": "en-IN-NeerjaNeural",
    "kn": "kn-IN-SapnaNeural",
    "hi": "hi-IN-SwaraNeural",
    "te": "te-IN-ShrutiNeural",
    "ta": "ta-IN-PallaviNeural",
}


# --------------------------------------------------
# CLEAN MARKDOWN BEFORE TEXT-TO-SPEECH
# --------------------------------------------------

def clean_text_for_tts(text: str) -> str:
    """
    Remove Markdown formatting symbols before sending
    text to Edge TTS.

    The original answer returned by Gemini is unchanged.
    """

    if not text:
        return ""

    text = html.unescape(text)

    # Remove fenced code blocks
    text = re.sub(r"```[\s\S]*?```", " ", text)

    # Remove inline code formatting
    text = re.sub(r"`([^`]*)`", r"\1", text)

    # Convert Markdown links to their visible text
    text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)

    # Remove Markdown images
    text = re.sub(r"!\[([^\]]*)\]\([^)]+\)", r"\1", text)

    # Remove heading markers
    text = re.sub(r"(?m)^\s{0,3}#{1,6}\s*", "", text)

    # Remove bold and italic markers
    text = re.sub(r"\*\*\*(.*?)\*\*\*", r"\1", text, flags=re.DOTALL)
    text = re.sub(r"\*\*(.*?)\*\*", r"\1", text, flags=re.DOTALL)
    text = re.sub(r"\*(.*?)\*", r"\1", text, flags=re.DOTALL)

    text = re.sub(r"___(.*?)___", r"\1", text, flags=re.DOTALL)
    text = re.sub(r"__(.*?)__", r"\1", text, flags=re.DOTALL)
    text = re.sub(r"(?<!\w)_([^_\n]+)_(?!\w)", r"\1", text)

    # Remove horizontal rules
    text = re.sub(r"(?m)^\s*[-*_]{3,}\s*$", " ", text)

    # Remove bullet markers
    text = re.sub(r"(?m)^\s*[-*+]\s+", "", text)

    # Remove numbered list markers
    text = re.sub(r"(?m)^\s*\d+[.)]\s+", "", text)

    # Remove blockquote markers
    text = re.sub(r"(?m)^\s*>\s?", "", text)

    # Remove HTML tags
    text = re.sub(r"<[^>]+>", "", text)

    # Clean extra spaces and blank lines
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n+", " ", text)

    return text.strip()


# --------------------------------------------------
# TEXT-TO-SPEECH GENERATION
# --------------------------------------------------

async def generate_speech(
    text: str,
    language: str = "en",
) -> bytes:
    """
    Convert cleaned text into MP3 audio using Edge TTS.

    Returns:
        bytes: MP3 audio data
    """

    language = (language or "en").lower().strip()

    voice = LANGUAGE_VOICES.get(language)

    if not voice:
        raise RuntimeError(
            f"Unsupported TTS language: {language}"
        )

    # Clean formatting before speech generation
    cleaned_text = clean_text_for_tts(text)

    if not cleaned_text:
        raise RuntimeError(
            "No text available for speech generation"
        )

    logger.info(
        "Generating speech: language=%s voice=%s",
        language,
        voice,
    )

    try:
        communicate = edge_tts.Communicate(
            cleaned_text,
            voice,
        )

        audio_buffer = BytesIO()

        async for chunk in communicate.stream():
            if chunk["type"] == "audio":
                audio_buffer.write(chunk["data"])

        audio_bytes = audio_buffer.getvalue()

        if not audio_bytes:
            raise RuntimeError("Empty audio generated")

        logger.info(
            "Speech generated successfully: %d bytes",
            len(audio_bytes),
        )

        return audio_bytes

    except Exception as exc:
        logger.exception("Edge TTS generation failed")

        raise RuntimeError(
            "TTS_GENERATION_FAILED"
        ) from exc
