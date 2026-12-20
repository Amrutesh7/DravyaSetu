package com.dravya.setu.chatbot;

import com.dravya.setu.common.ClientErrorException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.OffsetDateTime;
import java.util.UUID;

/** Small local transaction only; never hold a database lock during summarization HTTP calls. */
@Service
public class ChatSummaryPersistenceService {
    private final ChatSessionRepository sessions;
    private final ChatMessageRepository messages;

    public ChatSummaryPersistenceService(ChatSessionRepository sessions, ChatMessageRepository messages) {
        this.sessions = sessions;
        this.messages = messages;
    }

    @Transactional
    public boolean save(UUID sessionId, Long userId, long expectedCursor, long throughMessageId,
                        int count, String summary, int tokens) {
        ChatSession session = sessions.findByIdAndUserIdForUpdate(sessionId, userId)
                .orElseThrow(() -> ClientErrorException.notFound("Chat session not found"));
        if (session.getSummaryThroughMessageId() != expectedCursor) return false;
        // Scope the cursor to this session; a provider response cannot move it to another chat.
        long actualCount = messages.countBySessionIdAndIdGreaterThanAndIdLessThanEqual(
                sessionId, expectedCursor, throughMessageId);
        ChatMessage last = messages.findByIdAndSessionId(throughMessageId, sessionId).orElseThrow();
        if (throughMessageId <= expectedCursor || actualCount != count || !"ASSISTANT".equals(last.getRole())) {
            throw new IllegalArgumentException("Invalid chat summary cursor");
        }
        session.setConversationSummary(summary);
        session.setSummaryThroughMessageId(throughMessageId);
        session.setSummaryMessageCount(session.getSummaryMessageCount() + count);
        session.setSummaryTokenCount(tokens);
        session.setSummaryUpdatedAt(OffsetDateTime.now());
        sessions.saveAndFlush(session);
        return true;
    }
}
