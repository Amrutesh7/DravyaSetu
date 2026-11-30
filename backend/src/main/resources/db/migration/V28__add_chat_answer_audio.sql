-- Audio bytes stay in private B2. Keys allow fresh signed URLs when reading chat history.
ALTER TABLE chat_messages
    ADD COLUMN audio_storage_key TEXT,
    ADD COLUMN audio_content_type VARCHAR(100),
    ADD COLUMN audio_format VARCHAR(10),
    ADD COLUMN audio_language VARCHAR(35),
    ADD COLUMN audio_size_bytes BIGINT,
    ADD CONSTRAINT chk_chat_message_audio CHECK (
        (audio_storage_key IS NULL AND audio_content_type IS NULL AND audio_format IS NULL
            AND audio_language IS NULL AND audio_size_bytes IS NULL)
        OR (role = 'ASSISTANT'
            AND nullif(btrim(audio_storage_key), '') IS NOT NULL
            AND audio_content_type IS NOT NULL AND audio_format IS NOT NULL AND audio_size_bytes IS NOT NULL
            AND audio_content_type IN ('audio/mpeg','audio/wav','audio/ogg','audio/webm','audio/mp4','audio/aac','audio/flac')
            AND audio_format IN ('mp3','wav','ogg','webm','mp4','m4a','aac','flac')
            AND audio_content_type = CASE audio_format
                WHEN 'mp3' THEN 'audio/mpeg' WHEN 'wav' THEN 'audio/wav'
                WHEN 'ogg' THEN 'audio/ogg' WHEN 'webm' THEN 'audio/webm'
                WHEN 'mp4' THEN 'audio/mp4' WHEN 'm4a' THEN 'audio/mp4'
                WHEN 'aac' THEN 'audio/aac' WHEN 'flac' THEN 'audio/flac' END
            AND nullif(btrim(audio_language), '') IS NOT NULL
            AND audio_size_bytes > 0)
    );

CREATE UNIQUE INDEX uq_chat_message_audio_key ON chat_messages(audio_storage_key)
    WHERE audio_storage_key IS NOT NULL;
