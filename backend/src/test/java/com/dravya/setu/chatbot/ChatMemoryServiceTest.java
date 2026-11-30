package com.dravya.setu.chatbot;

import com.dravya.setu.knowledge.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class ChatMemoryServiceTest {
    private final KnowledgeClient knowledge = mock(KnowledgeClient.class);
    private final ChatSessionRepository sessions = mock(ChatSessionRepository.class);
    private final ChatMessageRepository messages = mock(ChatMessageRepository.class);
    private final ChatSummaryPersistenceService persistence = mock(ChatSummaryPersistenceService.class);
    private final List<ChatMessage> history = new ArrayList<>();
    private final ChatSession session = new ChatSession();
    private final AtomicReference<SummarizeRequest> sent = new AtomicReference<>();

    @BeforeEach void setup() {
        session.setId(UUID.randomUUID()); session.setUserId(7L); session.setLanguage("en");
        when(sessions.findByIdAndUserId(session.getId(), 7L)).thenReturn(Optional.of(session));
        when(messages.findBySessionIdAndIdGreaterThanOrderByIdAsc(eq(session.getId()), anyLong(), any()))
                .thenAnswer(call -> {
                    long cursor = call.getArgument(1); Pageable page = call.getArgument(2);
                    var all = history.stream().filter(m -> m.getId() > cursor).toList();
                    return new PageImpl<>(all.stream().limit(page.getPageSize()).toList(), page, all.size());
                });
        when(messages.findBySessionIdAndIdGreaterThanOrderByIdDesc(eq(session.getId()), anyLong(), any()))
                .thenAnswer(call -> {
                    long cursor = call.getArgument(1); Pageable page = call.getArgument(2);
                    return history.reversed().stream().filter(m -> m.getId() > cursor).limit(page.getPageSize()).toList();
                });
        when(knowledge.summarize(any())).thenAnswer(call -> {
            SummarizeRequest request = call.getArgument(0); sent.set(request);
            return valid(request, "Rolling memory");
        });
        when(persistence.save(any(), anyLong(), anyLong(), anyLong(), anyInt(), anyString(), anyInt()))
                .thenAnswer(call -> {
                    session.setSummaryThroughMessageId(call.getArgument(3));
                    session.setConversationSummary(call.getArgument(5));
                    return true;
                });
    }

    @Test void belowThresholdOnlySendsRecentMessages() {
        add(12);
        var context = service(true, true, 2000, 2000).prepare(session, "REQ", "en");
        verify(knowledge, never()).summarize(any());
        assertNull(context.summary()); assertEquals(6, context.recentMessages().size());
        assertEquals("Message 7", context.recentMessages().getFirst().content());
    }

    @Test void thresholdCompressesOnlyOlderCompleteTurnsAndPreservesRecentOrder() {
        add(14);
        var context = service(true, true, 2000, 2000).prepare(session, "REQ", "en");
        assertEquals(8, sent.get().messagesToSummarize().size());
        assertEquals("8", sent.get().messagesToSummarize().getLast().messageId());
        assertEquals("assistant", sent.get().messagesToSummarize().getLast().role());
        assertEquals("Rolling memory", context.summary());
        assertEquals(List.of("Message 9", "Message 10", "Message 11", "Message 12", "Message 13", "Message 14"),
                context.recentMessages().stream().map(ConversationContext.RecentMessage::content).toList());
    }

    @Test void nextSummaryMergesPreviousMemoryWithoutResendingCoveredMessages() {
        add(22); session.setSummaryThroughMessageId(8); session.setConversationSummary("Previous memory");
        service(true, true, 2000, 2000).prepare(session, "REQ", "kn");
        assertEquals("Previous memory", sent.get().existingSummary());
        assertEquals("9", sent.get().messagesToSummarize().getFirst().messageId());
        assertEquals("16", sent.get().messagesToSummarize().getLast().messageId());
        assertEquals("kn", sent.get().language());
    }

    @Test void estimatedTokenThresholdCanTriggerBeforeMessageThreshold() {
        add(8); history.getFirst().setContent("x".repeat(1000));
        service(true, true, 2000, 100).prepare(session, "REQ", "en");
        assertEquals(2, sent.get().messagesToSummarize().size());
    }

    @Test void summaryFailureRetainsOldMemoryAndCursorAndRetriesOnNextTurn() {
        add(14);
        doThrow(new KnowledgeServiceException("unavailable")).when(knowledge).summarize(any());
        var memory = service(true, true, 2000, 2000);
        assertEquals(6, memory.prepare(session, "REQ", "en").recentMessages().size());
        memory.prepare(session, "REQ2", "en");
        assertEquals(0, session.getSummaryThroughMessageId());
        verifyNoInteractions(persistence); verify(knowledge, times(2)).summarize(any());
    }

    @ParameterizedTest
    @ValueSource(strings={"request", "session", "count", "cursor", "empty", "tokens"})
    void invalidProviderMetadataNeverAdvancesTheCursor(String failure) {
        add(14);
        doAnswer(call -> {
            var good = valid(call.getArgument(0), "Memory");
            return new SummarizeResponse(failure.equals("request") ? "other" : good.requestId(),
                    failure.equals("session") ? "other" : good.sessionId(),
                    failure.equals("empty") ? " " : good.summary(),
                    failure.equals("count") ? 1 : good.summarizedMessageCount(),
                    failure.equals("cursor") ? "999" : good.summarizedThroughMessageId(),
                    failure.equals("tokens") ? -1 : good.summaryTokenCount(), List.of());
        }).when(knowledge).summarize(any());
        service(true, true, 2000, 2000).prepare(session, "REQ", "en");
        verifyNoInteractions(persistence); assertEquals(0, session.getSummaryThroughMessageId());
    }

    @Test void aConcurrentWinnerIsReloadedInsteadOfUsingTheLosingCandidate() {
        add(14);
        doAnswer(call -> {
                    session.setConversationSummary("Concurrent winner"); session.setSummaryThroughMessageId(10); return false;
                }).when(persistence).save(any(), anyLong(), anyLong(), anyLong(), anyInt(), anyString(), anyInt());
        var context = service(true, true, 2000, 2000).prepare(session, "REQ", "en");
        assertEquals("Concurrent winner", context.summary());
        assertEquals("Message 11", context.recentMessages().getFirst().content());
    }

    @Test void disablingMemoryDoesNotReadOrSummarizeHistory() {
        assertEquals(ConversationContext.empty(), service(false, true, 2000, 2000).prepare(session, "REQ", "en"));
        verifyNoInteractions(knowledge, messages, persistence);
    }

    @Test void disablingNewSummariesStillUsesAlreadySavedMemory() {
        add(10); session.setSummaryThroughMessageId(8); session.setConversationSummary("Saved memory");
        var context = service(true, false, 2000, 2000).prepare(session, "REQ", "en");
        assertEquals("Saved memory", context.summary()); assertEquals(2, context.recentMessages().size());
        verifyNoInteractions(knowledge, persistence);
    }

    @Test void anOutageDoesNotDiscardTheExistingRollingSummary() {
        add(22);session.setSummaryThroughMessageId(8);session.setConversationSummary("Already saved memory");
        doThrow(new KnowledgeServiceException("Unavailable")).when(knowledge).summarize(any());
        var context=service(true,true,2000,2000).prepare(session,"REQ","en");
        assertEquals("Already saved memory",context.summary());
        assertEquals(8,session.getSummaryThroughMessageId());
        assertEquals("Message 17",context.recentMessages().getFirst().content());
        verifyNoInteractions(persistence);
    }

    @Test void truncationDoesNotSplitUnicodeSurrogatePairsOrLoseAllRecentContext() {
        add(2); history.getLast().setContent("\uD83C\uDF3F".repeat(20));
        var context = service(true, false, 3, 2000).prepare(session, "REQ", "en");
        assertEquals("\uD83C\uDF3F".repeat(3), context.recentMessages().getFirst().content());
    }

    @Test void enablingSummariesOnAnOldSessionBoundsEachRemoteBatch() {
        add(300);
        service(true, true, 2000, 2000).prepare(session, "REQ", "en");
        assertEquals(64, sent.get().messagesToSummarize().size());
        assertEquals("64", sent.get().messagesToSummarize().getLast().messageId());
        assertEquals(300, history.size());
    }

    private ChatMemoryService service(boolean enabled, boolean summary, int chars, int tokens) {
        return new ChatMemoryService(knowledge, sessions, messages, persistence,
                new ChatMemoryProperties(enabled, 6, chars, summary, 14, tokens, 500, 64));
    }
    private void add(int count) {
        for (int i=1;i<=count;i++) {
            var message = new ChatMessage(); message.setSessionId(session.getId());
            message.setRole(i%2==0 ? "ASSISTANT" : "USER"); message.setContent("Message "+i);
            ReflectionTestUtils.setField(message,"id",(long)i);
            ReflectionTestUtils.setField(message,"createdAt", OffsetDateTime.parse("2026-11-28T09:00:00Z"));
            history.add(message);
        }
    }
    private static SummarizeResponse valid(SummarizeRequest request, String summary) {
        return new SummarizeResponse(request.requestId(), request.sessionId(), summary,
                request.messagesToSummarize().size(), request.messagesToSummarize().getLast().messageId(), 10, List.of());
    }
}
