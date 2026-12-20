-- Preserve full chat history; the summary cursor only records successfully compressed messages.
ALTER TABLE chat_sessions
    ADD COLUMN conversation_summary TEXT,
    ADD COLUMN summary_through_message_id BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN summary_message_count BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN summary_token_count INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN summary_updated_at TIMESTAMPTZ,
    ADD CONSTRAINT chk_chat_summary_state CHECK (
        (conversation_summary IS NULL AND summary_through_message_id = 0
            AND summary_message_count = 0 AND summary_token_count = 0 AND summary_updated_at IS NULL)
        OR (nullif(btrim(conversation_summary), '') IS NOT NULL AND summary_through_message_id > 0
            AND summary_message_count > 0 AND summary_token_count >= 0 AND summary_updated_at IS NOT NULL)
    );

CREATE INDEX idx_chat_messages_session_id_cursor ON chat_messages(session_id, id);
