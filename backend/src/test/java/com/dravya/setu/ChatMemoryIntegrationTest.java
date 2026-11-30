package com.dravya.setu;

import com.dravya.setu.chatbot.*;
import com.dravya.setu.knowledge.*;
import com.dravya.setu.users.User;
import com.dravya.setu.users.UserRepository;
import com.dravya.setu.common.ClientErrorException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.jdbc.core.JdbcTemplate;
import org.mockito.ArgumentCaptor;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

@SpringBootTest
@ActiveProfiles("test")
@Import(TestFlywayConfig.class)
class ChatMemoryIntegrationTest {
    @Autowired ChatService chat;
    @Autowired ChatSessionRepository sessions;
    @Autowired ChatSummaryPersistenceService summaries;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @MockitoBean KnowledgeClient knowledge;

    @BeforeEach void setup() {
        when(knowledge.ask(any())).thenAnswer(call -> {
            KnowledgeRequest request = call.getArgument(0);
            var response = new KnowledgeResponse(); response.setRequestId(request.getRequestId());
            response.setSessionId(request.getSessionId()); response.setDetectedLanguage("en");
            response.setLanguage("en"); response.setAnswer("A grounded answer.");
            response.setSources(List.of()); response.setWarnings(List.of()); return response;
        });
        when(knowledge.summarize(any())).thenAnswer(call -> {
            SummarizeRequest request = call.getArgument(0);
            return new SummarizeResponse(request.requestId(), request.sessionId(),
                    request.existingSummary() == null ? "First rolling memory" : "Merged rolling memory",
                    request.messagesToSummarize().size(), request.messagesToSummarize().getLast().messageId(),
                    30, List.of());
        });
    }

    @Test void rollingMemorySurvivesReloadAndOriginalHistoryIsNeverDeleted() {
        User user = user(); UUID session = turn(user, null, 1);
        for (int i=2;i<=7;i++) turn(user, session, i);
        verify(knowledge, never()).summarize(any());
        turn(user, session, 8);
        var saved = sessions.findById(session).orElseThrow();
        assertEquals("First rolling memory", saved.getConversationSummary());
        assertEquals(8, saved.getSummaryMessageCount()); assertEquals(30, saved.getSummaryTokenCount());
        assertNotNull(saved.getSummaryUpdatedAt());
        var sent = ArgumentCaptor.forClass(KnowledgeRequest.class);
        verify(knowledge, times(8)).ask(sent.capture());
        var last = sent.getValue();
        assertEquals("Question 8", last.getMessage());
        assertEquals("First rolling memory", last.getConversationContext().summary());
        assertEquals(6, last.getConversationContext().recentMessages().size());
        for (int i=9;i<=12;i++) turn(user, session, i);
        saved = sessions.findById(session).orElseThrow();
        assertEquals("Merged rolling memory", saved.getConversationSummary());
        assertEquals(16, saved.getSummaryMessageCount());
        assertEquals(24, chat.getSessionMessages(session,user,0,100).getTotalElements());
        var summarized = ArgumentCaptor.forClass(SummarizeRequest.class);
        verify(knowledge, times(2)).summarize(summarized.capture());
        assertEquals("First rolling memory", summarized.getValue().existingSummary());
        long firstCursor=Long.parseLong(summarized.getAllValues().getFirst().messagesToSummarize().getLast().messageId());
        assertTrue(summarized.getValue().messagesToSummarize().stream().allMatch(m -> Long.parseLong(m.messageId())>firstCursor));
        assertFalse(last.getMessage().contains("Earlier conversation"));
    }

    @Test void summaryOutageStillPersistsTheSuccessfulChatAndCanRecover() {
        User user=user(); UUID session=turn(user,null,1);
        for(int i=2;i<=7;i++)turn(user,session,i);
        doThrow(new KnowledgeServiceException("Unavailable")).when(knowledge).summarize(any());
        turn(user,session,8);
        assertEquals(0,sessions.findById(session).orElseThrow().getSummaryThroughMessageId());
        assertEquals(16,chat.getSessionMessages(session,user,0,100).getTotalElements());
        assertNull(sessions.findById(session).orElseThrow().getConversationSummary());
    }

    @Test void concurrentSummaryWritersCannotOverwriteTheWinningCursor() throws Exception {
        User user=user(); UUID session=turn(user,null,1);
        for(int i=2;i<=7;i++)turn(user,session,i);
        long through=chat.getSessionMessages(session,user,0,100).getContent().get(7).id();
        var executor=Executors.newFixedThreadPool(2); var start=new CountDownLatch(1);
        var won=new AtomicInteger();
        try {
            var a=executor.submit(()->{await(start);if(summaries.save(session,user.getId(),0,through,8,"Memory A",10))won.incrementAndGet();});
            var b=executor.submit(()->{await(start);if(summaries.save(session,user.getId(),0,through,8,"Memory B",10))won.incrementAndGet();});
            start.countDown();a.get(15,TimeUnit.SECONDS);b.get(15,TimeUnit.SECONDS);
        } finally {executor.shutdownNow();}
        assertEquals(1,won.get());assertEquals(8,sessions.findById(session).orElseThrow().getSummaryMessageCount());
        assertEquals(14,chat.getSessionMessages(session,user,0,100).getTotalElements());
    }

    @Test void ownershipAndInvalidCursorChecksProtectStoredMemory() {
        User user=user(); UUID session=turn(user,null,1); User other=user();
        long first=chat.getSessionMessages(session,user,0,50).getContent().getFirst().id();
        assertThrows(ClientErrorException.class,()->summaries.save(session,other.getId(),0,first,1,"Other",1));
        assertThrows(IllegalArgumentException.class,()->summaries.save(session,user.getId(),0,first,1,"Half a turn",1));
        ChatRequest request=new ChatRequest();request.setSessionId(session);request.setMessage("Other user's question");
        assertThrows(ClientErrorException.class,()->chat.ask(request,other,"other-request"));
        verify(knowledge,never()).summarize(any());
        assertNull(sessions.findById(session).orElseThrow().getConversationSummary());
    }

    @Test void databaseRejectsAnInconsistentSummaryState() {
        User user=user();UUID session=turn(user,null,1);
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->
                jdbc.update("update chat_sessions set conversation_summary='Memory' where id=?",session));
        assertNull(sessions.findById(session).orElseThrow().getConversationSummary());
    }

    @Test void failedSummaryWriteRollsBackMemoryWithoutLosingTheSuccessfulTurn() {
        User user=user(); UUID session=turn(user,null,1);
        for(int i=2;i<=7;i++)turn(user,session,i);
        jdbc.execute("CREATE FUNCTION reject_test_summary() RETURNS trigger LANGUAGE plpgsql AS 'BEGIN IF NEW.conversation_summary IS DISTINCT FROM OLD.conversation_summary THEN RAISE EXCEPTION ''test summary failure''; END IF; RETURN NEW; END'");
        jdbc.execute("CREATE TRIGGER reject_test_summary BEFORE UPDATE ON chat_sessions FOR EACH ROW EXECUTE FUNCTION reject_test_summary()");
        try {
            turn(user,session,8);
            assertNull(sessions.findById(session).orElseThrow().getConversationSummary());
            assertEquals(0,sessions.findById(session).orElseThrow().getSummaryThroughMessageId());
            assertEquals(16,chat.getSessionMessages(session,user,0,100).getTotalElements());
        } finally {
            jdbc.execute("DROP TRIGGER reject_test_summary ON chat_sessions");
            jdbc.execute("DROP FUNCTION reject_test_summary()");
        }
    }

    @Test void upgradesPopulatedV26ChatHistoryWithoutChangingMessages() {
        try(var database=new org.testcontainers.containers.PostgreSQLContainer<>("postgres:16")) {
            database.start();
            var source=new org.springframework.jdbc.datasource.DriverManagerDataSource(database.getJdbcUrl(),database.getUsername(),database.getPassword());
            org.flywaydb.core.Flyway.configure().dataSource(source).locations("classpath:db/migration").target("26").load().migrate();
            var sql=new JdbcTemplate(source);
            Long owner=sql.queryForObject("insert into users(email,password_hash,role) values ('memory-upgrade@example.test','test','USER') returning id",Long.class);
            UUID session=UUID.randomUUID();
            sql.update("insert into chat_sessions(id,user_id,language) values (?,?,'en')",session,owner);
            sql.update("insert into chat_messages(session_id,role,content) values (?,'USER','Original question'),(?,'ASSISTANT','Original answer')",session,session);
            org.flywaydb.core.Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
            assertEquals(2,sql.queryForObject("select count(*) from chat_messages where session_id=?",Integer.class,session));
            assertEquals(0,sql.queryForObject("select summary_through_message_id from chat_sessions where id=?",Long.class,session));
            assertNull(sql.queryForObject("select conversation_summary from chat_sessions where id=?",String.class,session));
            assertEquals("Original question",sql.queryForObject("select content from chat_messages where session_id=? and role='USER'",String.class,session));
        }
    }

    private User user() {
        var user=new User();user.setEmail(UUID.randomUUID()+"@example.test");user.setPasswordHash("test-only");
        user.setRole("USER");user.setEmailVerified(true);user.setEmailVerifiedAt(OffsetDateTime.now());
        return users.saveAndFlush(user);
    }
    private UUID turn(User user,UUID session,int number) {
        var request=new ChatRequest();request.setMessage("Question "+number);request.setLanguage("en");request.setSessionId(session);
        return chat.ask(request,user,"memory-test-"+UUID.randomUUID()).getSessionId();
    }
    private static void await(CountDownLatch latch) {try {latch.await();}catch(InterruptedException e){Thread.currentThread().interrupt();throw new RuntimeException(e);}}
}
