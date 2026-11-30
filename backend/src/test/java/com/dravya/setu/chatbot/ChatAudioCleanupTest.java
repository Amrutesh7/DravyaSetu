package com.dravya.setu.chatbot;

import com.dravya.setu.common.LanguageService;
import com.dravya.setu.knowledge.*;
import com.dravya.setu.plants.PlantRepository;
import com.dravya.setu.storage.StorageService;
import com.dravya.setu.users.User;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessResourceFailureException;
import org.springframework.mock.web.MockMultipartFile;
import java.util.Base64;
import java.util.List;
import java.util.Map;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class ChatAudioCleanupTest {
    @Test void uncertainCommitNeverDeletesAudioReferencedByACommittedMessage() { verifyCleanup(true,false); }
    @Test void unavailableDatabaseDefersCleanupWithoutMaskingTheOriginalFailure() { verifyCleanup(false,true); }
    @Test void confirmedRollbackDeletesUnreferencedAudio() { verifyCleanup(false,false); }

    private void verifyCleanup(boolean referenced,boolean checkFails) {
        var knowledge=mock(KnowledgeClient.class);var sessions=mock(ChatSessionRepository.class);
        var messages=mock(ChatMessageRepository.class);var persistence=mock(ChatPersistenceService.class);
        var storage=mock(StorageService.class);var user=mock(User.class);
        when(user.getId()).thenReturn(7L);when(storage.isEnabled()).thenReturn(true);
        when(storage.displayUrl(anyString())).thenReturn("https://example.invalid/play.mp3");
        when(knowledge.askAudio(any())).thenAnswer(call->{
            KnowledgeAudioRequest request=call.getArgument(0);var response=new KnowledgeResponse();
            response.setRequestId(request.requestId());response.setSessionId(request.sessionId());
            response.setTranscript("Question");response.setAnswer("Answer");response.setLanguage("en");
            response.setSources(List.of());response.setWarnings(List.of());
            response.setVoiceOutput(Map.of("audio_base64",Base64.getEncoder().encodeToString(new byte[]{'I','D','3',0}),"format","mp3","language","en"));
            return response;
        });
        var failure=new DataAccessResourceFailureException("Commit status uncertain");
        doThrow(failure).when(persistence).save(any(),anyBoolean(),anyLong(),any(),anyString(),anyString(),anyString(),anyString(),any());
        if(checkFails) when(messages.existsByAudioStorageKey(anyString())).thenThrow(new DataAccessResourceFailureException("Unavailable"));
        else when(messages.existsByAudioStorageKey(anyString())).thenReturn(referenced);
        var service=new ChatService(knowledge,new LanguageService(),sessions,messages,mock(PlantRepository.class),persistence,
                mock(ChatMemoryService.class),new ChatAudioService(storage,new ChatVoiceProperties(1024,1024)));
        var request=new VoiceChatRequest();request.setAudio(new MockMultipartFile("audio","voice.wav","audio/wav",new byte[]{1,2}));
        assertSame(failure,assertThrows(DataAccessResourceFailureException.class,()->service.askVoice(request,user,"REQ")));
        verify(storage,times(referenced||checkFails?0:1)).delete(anyString());
    }
}
