package com.dravya.setu;

import com.dravya.setu.chatbot.*;
import com.dravya.setu.knowledge.*;
import com.dravya.setu.security.JwtService;
import com.dravya.setu.storage.StorageException;
import com.dravya.setu.storage.StorageService;
import com.dravya.setu.users.User;
import com.dravya.setu.users.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

import java.time.OffsetDateTime;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.AdditionalMatchers.aryEq;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(TestFlywayConfig.class)
class ChatVoiceWorkflowIntegrationTest {
    private final byte[] mp3={'I','D','3',4,0,0,0,0,0,0,1,2,3};
    @Autowired ChatService chat;
    @Autowired ChatSessionRepository sessions;
    @Autowired UserRepository users;
    @Autowired JwtService jwt;
    @Autowired JdbcTemplate jdbc;
    @Autowired MockMvc mvc;
    @MockitoBean KnowledgeClient knowledge;
    @MockitoBean StorageService storage;
    private final ObjectMapper mapper=new ObjectMapper();

    @BeforeEach void setup() {
        when(storage.isEnabled()).thenReturn(true);
        when(storage.displayUrl(anyString())).thenAnswer(call->"https://example.invalid/audio?key="+call.getArgument(0));
        when(knowledge.askAudio(any())).thenAnswer(call->response(call.getArgument(0)));
        when(knowledge.ask(any())).thenAnswer(call->{
            KnowledgeRequest request=call.getArgument(0);
            return response(new KnowledgeAudioRequest(null,request.getRequestId(),request.getSessionId(),
                    request.getInputLanguage(),request.getResponseLanguage(),request.getPlantId(),request.getConversationContext(),request.isGenerateAudio()));
        });
        when(knowledge.summarize(any())).thenAnswer(call->{
            SummarizeRequest request=call.getArgument(0);
            return new SummarizeResponse(request.requestId(),request.sessionId(),"Saved voice conversation summary",
                    request.messagesToSummarize().size(),request.messagesToSummarize().getLast().messageId(),12,List.of());
        });
    }

    @Test void voiceCreatesAnOwnedSessionAndStoresTranscriptAnswerSourcesAndDecodedAudio() throws Exception {
        User user=user();
        var response=chat.askVoice(request(null,true),user,"voice-first");
        assertEquals("Tell me about Tulasi.",response.getTranscript());
        assertEquals(true,response.getVoiceOutput().get("available"));
        assertFalse(response.getVoiceOutput().containsKey("audio_base64"));
        var session=sessions.findById(response.getSessionId()).orElseThrow();
        assertEquals(user.getId(),session.getUserId());
        var messages=chat.getSessionMessages(session.getId(),user,0,50).getContent();
        assertEquals(2,messages.size());
        assertEquals("Tell me about Tulasi.",messages.getFirst().content());
        assertEquals("user",messages.getFirst().role());
        assertNull(messages.getFirst().voiceOutput());
        assertEquals("assistant",messages.getLast().role());
        assertEquals("SRC_1",messages.getLast().sources().getFirst().getSourceId());
        assertEquals("mp3",messages.getLast().voiceOutput().get("format"));
        assertEquals(mp3.length,jdbc.queryForObject("select audio_size_bytes from chat_messages where id=?",Long.class,messages.getLast().id()));
        assertEquals("audio/mpeg",jdbc.queryForObject("select audio_content_type from chat_messages where id=?",String.class,messages.getLast().id()));
        verify(storage).upload(anyString(),aryEq(mp3),eq("audio/mpeg"));
    }

    @Test void protectedMultipartEndpointDefaultsToAudioAndSupportsLanguageAndSessionFields() throws Exception {
        User user=user();String token=jwt.generateToken(user);
        var first=mvc.perform(multipart("/chat/voice").file(file()).param("plant_id","PLANT_033")
                        .param("response_language","kn").param("input_language","auto")
                        .header("Authorization","Bearer "+token).header("X-Request-Id","voice-http"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.transcript").value("Tell me about Tulasi."))
                .andExpect(jsonPath("$.language").value("kn"))
                .andExpect(jsonPath("$.voice_output.audio_url").isNotEmpty())
                .andExpect(jsonPath("$.voice_output.audio_base64").doesNotExist()).andReturn();
        UUID session=UUID.fromString(mapper.readTree(first.getResponse().getContentAsString()).get("session_id").asString());
        mvc.perform(multipart("/chat/voice").file(file()).param("session_id",session.toString())
                        .param("generate_audio","false").header("Authorization","Bearer "+token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.session_id").value(session.toString()))
                .andExpect(jsonPath("$.voice_output").isEmpty());
        var sent=ArgumentCaptor.forClass(KnowledgeAudioRequest.class);
        verify(knowledge,times(2)).askAudio(sent.capture());
        assertNull(sent.getAllValues().getFirst().inputLanguage());
        assertEquals("kn",sent.getAllValues().getFirst().responseLanguage());
        assertEquals("PLANT_033",sent.getValue().plantId());
        assertEquals(2,sent.getValue().conversationContext().recentMessages().size());
        assertArrayEquals(file().getBytes(),sent.getValue().audio().getBytes());
    }

    @Test void teluguIsAdvertisedForwardedAndPreservedAcrossTextVoiceAndHistory() throws Exception {
        mvc.perform(get("/languages"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.languages[?(@.code == 'te')].name")
                        .value(org.hamcrest.Matchers.contains("Telugu")));

        String question="తులసి గురించి చెప్పండి.";
        String answer="ఇది పరీక్ష సమాధానం.";
        doAnswer(call->{
            KnowledgeRequest request=call.getArgument(0);
            KnowledgeResponse response=response(new KnowledgeAudioRequest(null,request.getRequestId(),
                    request.getSessionId(),request.getInputLanguage(),request.getResponseLanguage(),
                    request.getPlantId(),request.getConversationContext(),request.isGenerateAudio()));
            response.setTranscript(null);
            response.setAnswer(answer);
            return response;
        }).when(knowledge).ask(any());
        doAnswer(call->{
            KnowledgeResponse response=response(call.getArgument(0));
            response.setTranscript(question);
            response.setAnswer(answer);
            return response;
        }).when(knowledge).askAudio(any());

        User user=user();
        String authorization="Bearer "+jwt.generateToken(user);
        var first=mvc.perform(post("/chat").header("Authorization",authorization)
                        .contentType("application/json")
                        .content(mapper.writeValueAsBytes(Map.of("message",question,"language","te",
                                "plant_id","PLANT_033","generate_audio",false))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.language").value("te"))
                .andExpect(jsonPath("$.detected_language").value("te")).andReturn();
        var firstBody=mapper.readTree(first.getResponse().getContentAsByteArray());
        assertEquals(answer,firstBody.get("answer").asString());
        UUID session=UUID.fromString(firstBody.get("session_id").asString());
        var textRequest=ArgumentCaptor.forClass(KnowledgeRequest.class);
        verify(knowledge).ask(textRequest.capture());
        assertEquals(question,textRequest.getValue().getMessage());
        assertEquals("te",textRequest.getValue().getInputLanguage());
        assertEquals("te",textRequest.getValue().getResponseLanguage());

        var spoken=mvc.perform(multipart("/chat/voice").file(file())
                        .param("session_id",session.toString()).param("input_language","te")
                        .param("response_language","te").header("Authorization",authorization))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.session_id").value(session.toString()))
                .andExpect(jsonPath("$.language").value("te"))
                .andExpect(jsonPath("$.voice_output.language").value("te")).andReturn();
        assertEquals(question,mapper.readTree(spoken.getResponse().getContentAsByteArray())
                .get("transcript").asString());
        var voiceRequest=ArgumentCaptor.forClass(KnowledgeAudioRequest.class);
        verify(knowledge).askAudio(voiceRequest.capture());
        assertEquals("te",voiceRequest.getValue().inputLanguage());
        assertEquals("te",voiceRequest.getValue().responseLanguage());
        assertArrayEquals(file().getBytes(),voiceRequest.getValue().audio().getBytes());

        assertEquals("te",sessions.findById(session).orElseThrow().getLanguage());
        var history=chat.getSessionMessages(session,user,0,50).getContent();
        assertEquals(4,history.size());
        assertEquals(question,history.getFirst().content());
        assertEquals(answer,history.getLast().content());
        assertEquals("te",history.getLast().voiceOutput().get("language"));
        assertEquals("te",jdbc.queryForObject("select audio_language from chat_messages where id=?",
                String.class,history.getLast().id()));
        mvc.perform(get("/chat/sessions/{sessionId}/messages",session).header("Authorization",authorization))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[3].voice_output.language").value("te"));
    }

    @Test void missingAuthenticationAndForeignSessionsNeverReachTheProvider() throws Exception {
        mvc.perform(multipart("/chat/voice").file(file())).andExpect(status().isUnauthorized());
        verifyNoInteractions(knowledge);
        User owner=user();UUID session=chat.askVoice(request(null,false),owner,"owner").getSessionId();
        User other=user();clearInvocations(knowledge,storage);
        mvc.perform(multipart("/chat/voice").file(file()).param("session_id",session.toString())
                        .header("Authorization","Bearer "+jwt.generateToken(other)))
                .andExpect(status().isNotFound());
        verifyNoInteractions(knowledge,storage);
    }

    @Test void voiceTurnsUseRollingSummariesAndNeverStoreBase64InPostgres() {
        User user=user();UUID session=chat.askVoice(request(null,false),user,"voice-1").getSessionId();
        for(int i=2;i<=8;i++) chat.askVoice(request(session,false),user,"voice-"+i);
        assertEquals(8,sessions.findById(session).orElseThrow().getSummaryMessageCount());
        var sent=ArgumentCaptor.forClass(KnowledgeAudioRequest.class);
        verify(knowledge,times(8)).askAudio(sent.capture());
        assertEquals("Saved voice conversation summary",sent.getValue().conversationContext().summary());
        assertEquals(6,sent.getValue().conversationContext().recentMessages().size());
        assertEquals(16,chat.getSessionMessages(session,user,0,100).getTotalElements());
        assertEquals(0,jdbc.queryForObject("select count(*) from chat_messages where session_id=? and audio_storage_key is not null",Integer.class,session));
        verify(storage,never()).upload(anyString(),any(),anyString());
    }

    @Test void textChatCanUseTheSameDecodedAudioOutputFlow() {
        User user=user();var request=new ChatRequest();request.setMessage("Explain Tulasi");request.setGenerateAudio(true);
        var response=chat.ask(request,user,"text-tts");
        assertEquals(true,response.getVoiceOutput().get("available"));
        assertEquals("Explain Tulasi",chat.getSessionMessages(response.getSessionId(),user,0,50).getContent().getFirst().content());
        verify(storage).upload(anyString(),aryEq(mp3),eq("audio/mpeg"));
    }

    @ParameterizedTest @ValueSource(strings={"request","session","transcript","base64"})
    void invalidProviderResponsesCannotCreateChatHistory(String failure) throws Exception {
        User user=user();
        doAnswer(call->{
            KnowledgeResponse response=response(call.getArgument(0));
            switch(failure) {
                case "request" -> response.setRequestId("wrong");
                case "session" -> response.setSessionId(UUID.randomUUID().toString());
                case "transcript" -> response.setTranscript(" ");
                case "base64" -> response.setVoiceOutput(Map.of("audio_base64","invalid!","format","mp3"));
            }
            return response;
        }).when(knowledge).askAudio(any());
        mvc.perform(multipart("/chat/voice").file(file()).header("Authorization","Bearer "+jwt.generateToken(user)))
                .andExpect(status().isServiceUnavailable()).andExpect(jsonPath("$.error.code").value("KNOWLEDGE_SERVICE_UNAVAILABLE"));
        assertEquals(0,sessions.findByUserIdOrderByUpdatedAtDesc(user.getId(),org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements());
        verify(storage,never()).upload(anyString(),any(),anyString());
    }

    @Test void missingStorageReturnsControlled503ForRequestedAudioOutput() throws Exception {
        when(storage.isEnabled()).thenReturn(false);User user=user();
        mvc.perform(multipart("/chat/voice").file(file()).header("Authorization","Bearer "+jwt.generateToken(user)))
                .andExpect(status().isServiceUnavailable()).andExpect(jsonPath("$.error.code").value("STORAGE_UNAVAILABLE"));
        verify(storage,never()).upload(anyString(),any(),anyString());
    }

    @Test void databaseRollbackRemovesTheOrphanedAudioAndKeepsTheTurnAtomic() {
        User user=user();
        jdbc.execute("CREATE FUNCTION reject_voice_answer() RETURNS trigger LANGUAGE plpgsql AS 'BEGIN IF NEW.role = ''ASSISTANT'' THEN RAISE EXCEPTION ''test failure''; END IF; RETURN NEW; END'");
        jdbc.execute("CREATE TRIGGER reject_voice_answer BEFORE INSERT ON chat_messages FOR EACH ROW EXECUTE FUNCTION reject_voice_answer()");
        try {
            assertThrows(RuntimeException.class,()->chat.askVoice(request(null,true),user,"rollback-voice"));
            assertEquals(0,sessions.findByUserIdOrderByUpdatedAtDesc(user.getId(),org.springframework.data.domain.PageRequest.of(0,20)).getTotalElements());
            verify(storage).delete(anyString());
        } finally {
            jdbc.execute("DROP TRIGGER reject_voice_answer ON chat_messages");
            jdbc.execute("DROP FUNCTION reject_voice_answer()");
        }
    }

    @Test void databaseRejectsPartialAndWrongRoleAudioMetadata() {
        User user=user();UUID session=chat.askVoice(request(null,false),user,"constraint-voice").getSessionId();
        var messages=chat.getSessionMessages(session,user,0,50).getContent();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->
                jdbc.update("update chat_messages set audio_storage_key='incomplete' where id=?",messages.getLast().id()));
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,()->
                jdbc.update("update chat_messages set audio_storage_key='key',audio_content_type='audio/mpeg',audio_format='mp3',audio_language='en',audio_size_bytes=10 where id=?",messages.getFirst().id()));
    }

    @ParameterizedTest @ValueSource(strings={"session_id","response_language","input_language","generate_audio"})
    void malformedVoiceFieldsAreRejectedBeforeAnyProviderRequest(String field) throws Exception {
        User user=user();
        mvc.perform(multipart("/chat/voice").file(file()).param(field,"invalid-value")
                        .header("Authorization","Bearer "+jwt.generateToken(user)))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.error.code").value("INVALID_REQUEST"));
        verifyNoInteractions(knowledge,storage);
    }

    @Test void upgradesPopulatedV27WithoutChangingExistingHistoryOrMemory() {
        try(var database=new org.testcontainers.containers.PostgreSQLContainer<>("postgres:16")) {
            database.start();
            var source=new org.springframework.jdbc.datasource.DriverManagerDataSource(database.getJdbcUrl(),database.getUsername(),database.getPassword());
            org.flywaydb.core.Flyway.configure().dataSource(source).locations("classpath:db/migration").target("27").load().migrate();
            var sql=new JdbcTemplate(source);UUID session=UUID.randomUUID();
            Long owner=sql.queryForObject("insert into users(email,password_hash,role) values ('voice-upgrade@example.test','test','USER') returning id",Long.class);
            sql.update("insert into chat_sessions(id,user_id,language) values (?,?,'en')",session,owner);
            sql.update("insert into chat_messages(session_id,role,content) values (?,'USER','Original question')",session);
            Long last=sql.queryForObject("insert into chat_messages(session_id,role,content) values (?,'ASSISTANT','Original answer') returning id",Long.class,session);
            sql.update("update chat_sessions set conversation_summary='Original memory',summary_through_message_id=?,summary_message_count=2,summary_token_count=3,summary_updated_at=now() where id=?",last,session);
            org.flywaydb.core.Flyway.configure().dataSource(source).locations("classpath:db/migration").load().migrate();
            assertEquals("Original memory",sql.queryForObject("select conversation_summary from chat_sessions where id=?",String.class,session));
            assertEquals(2,sql.queryForObject("select count(*) from chat_messages where session_id=?",Integer.class,session));
            assertEquals("Original answer",sql.queryForObject("select content from chat_messages where id=?",String.class,last));
            assertNull(sql.queryForObject("select audio_storage_key from chat_messages where id=?",String.class,last));
        }
    }

    private KnowledgeResponse response(KnowledgeAudioRequest request) {
        var response=new KnowledgeResponse();response.setRequestId(request.requestId());response.setSessionId(request.sessionId());
        response.setDetectedLanguage(request.inputLanguage()==null?"en":request.inputLanguage());response.setTranscript("Tell me about Tulasi.");
        response.setAnswer("Example grounded answer.");response.setLanguage(request.responseLanguage());
        response.setSources(List.of(new KnowledgeSource("SRC_1","Tulasi reference","Example reference")));response.setWarnings(List.of());
        if(request.generateAudio()) response.setVoiceOutput(Map.of("audio_base64",Base64.getEncoder().encodeToString(mp3),"format","mp3","language",request.responseLanguage()));
        return response;
    }
    private VoiceChatRequest request(UUID session,boolean generate) {
        var request=new VoiceChatRequest();request.setAudio(file());request.setSessionId(session);request.setGenerateAudio(generate);return request;
    }
    private MockMultipartFile file() {return new MockMultipartFile("audio","question.wav","audio/wav",new byte[]{'R','I','F','F',0,0,0,0,'W','A','V','E'});}
    private User user() {var user=new User();user.setEmail(UUID.randomUUID()+"@example.test");user.setPasswordHash("test-only");user.setRole("USER");user.setEmailVerified(true);user.setEmailVerifiedAt(OffsetDateTime.now());return users.saveAndFlush(user);}
}
