package com.dravya.setu.chatbot;

import com.dravya.setu.knowledge.KnowledgeServiceException;
import com.dravya.setu.storage.StorageException;
import com.dravya.setu.storage.StorageService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.web.server.ResponseStatusException;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.AdditionalMatchers.aryEq;

class ChatAudioServiceTest {
    private final StorageService storage = mock(StorageService.class);
    private final byte[] mp3 = {'I','D','3',4,0,0,0,0,0,0,1,2,3};
    private final UUID session = UUID.randomUUID();
    private ChatAudioService service;

    @BeforeEach void setup() {
        service = new ChatAudioService(storage, new ChatVoiceProperties(1024, 1024));
        when(storage.isEnabled()).thenReturn(true);
        when(storage.displayUrl(anyString())).thenReturn("https://example.invalid/audio?signature=example");
    }

    @Test void decodesBase64AndUploadsActualAudioBytesWithTheRightMimeType() {
        var prepared = service.prepare(raw(), "en", 7L, session);
        verify(storage).upload(matches("chat/7/"+session+"/.+/answer\\.mp3"), aryEq(mp3), eq("audio/mpeg"));
        assertEquals(mp3.length, prepared.audio().sizeBytes());
        assertEquals("audio/mpeg", prepared.voiceOutput().get("content_type"));
        assertEquals("mp3", prepared.voiceOutput().get("format"));
        assertEquals(true, prepared.voiceOutput().get("available"));
        assertFalse(prepared.voiceOutput().containsKey("audio_base64"));
    }

    @Test void acceptsBase64AudioDataUrisWithoutReencodingTheirContents() {
        var data=Map.<String,Object>of("audio_base64","data:audio/mpeg;base64,"+Base64.getEncoder().encodeToString(mp3),"format","mp3","language","en");
        service.prepare(data,"en",7L,session);
        verify(storage).upload(anyString(),aryEq(mp3),eq("audio/mpeg"));
    }

    @Test void rejectsCorruptAndMislabeledAudioBeforeUploadingAnything() {
        assertThrows(KnowledgeServiceException.class,()->service.prepare(Map.of("audio_base64","not base64!","format","mp3"),"en",7L,session));
        assertThrows(KnowledgeServiceException.class,()->service.prepare(Map.of("audio_base64",Base64.getEncoder().encodeToString("<script>bad</script>".getBytes()),"format","mp3"),"en",7L,session));
        assertThrows(KnowledgeServiceException.class,()->service.prepare(Map.of("audio_base64",Base64.getEncoder().encodeToString(mp3),"format","wav"),"en",7L,session));
        assertThrows(KnowledgeServiceException.class,()->service.prepare(Map.of("audio_base64","data:audio/wav;base64,"+Base64.getEncoder().encodeToString(mp3),"format","mp3"),"en",7L,session));
        verify(storage,never()).upload(anyString(),any(),anyString());
    }

    @Test void rejectsOversizedDecodedAndEncodedAudio() {
        var small=new ChatAudioService(storage,new ChatVoiceProperties(1024,4));
        assertThrows(KnowledgeServiceException.class,()->small.prepare(raw(),"en",7L,session));
        assertThrows(KnowledgeServiceException.class,()->small.prepare(Map.of("audio_base64","A".repeat(2000),"format","mp3"),"en",7L,session));
        verify(storage,never()).upload(anyString(),any(),anyString());
    }

    @Test void requiresStorageOnlyWhenTheProviderReturnsAnAudioFile() {
        when(storage.isEnabled()).thenReturn(false);
        assertThrows(StorageException.class,()->service.prepare(raw(),"en",7L,session));
        assertNull(service.prepare(null,"en",7L,session).voiceOutput());
        assertEquals(false,service.prepare(Map.of("available",false,"message","TTS unavailable"),"en",7L,session).voiceOutput().get("available"));
    }

    @Test void cleansUpAnUploadIfCreatingItsPlaybackUrlFails() {
        when(storage.displayUrl(anyString())).thenThrow(new StorageException("unavailable"));
        assertThrows(StorageException.class,()->service.prepare(raw(),"en",7L,session));
        verify(storage).delete(anyString());
    }

    @Test void validatesUploadsButDoesNotAlterTheirBytesOrCodecParameters() throws Exception {
        byte[] bytes={1,2,3,4};
        var input=new MockMultipartFile("audio","recording.webm","audio/webm;codecs=opus",bytes);
        service.validateInput(input);
        assertArrayEquals(bytes,input.getBytes());
        assertEquals("audio/webm;codecs=opus",input.getContentType());
        service.validateInput(new MockMultipartFile("audio","recording.m4a","application/octet-stream",bytes));
        assertThrows(IllegalArgumentException.class,()->service.validateInput(new MockMultipartFile("audio","bad.txt","text/plain",bytes)));
        assertThrows(IllegalArgumentException.class,()->service.validateInput(new MockMultipartFile("audio","recording.wav","audio/wav",new byte[0])));
        assertThrows(ResponseStatusException.class,()->service.validateInput(new MockMultipartFile("audio","recording.wav","audio/wav",new byte[1025])));
    }

    @Test void historyGeneratesFreshUrlsAndDegradesWithoutBreakingMessageHistory() {
        var message=new ChatMessage();
        message.setAudio(new ChatAudioData("key","audio/mpeg","mp3","en",mp3.length));
        when(storage.displayUrl("key")).thenReturn("https://example.invalid/first","https://example.invalid/second");
        assertNotEquals(service.historyOutput(message).get("audio_url"),service.historyOutput(message).get("audio_url"));
        when(storage.isEnabled()).thenReturn(false);
        assertEquals(false,service.historyOutput(message).get("available"));
    }

    private Map<String,Object> raw() {return Map.of("audio_base64",Base64.getEncoder().encodeToString(mp3),"format","mp3","language","en");}
}
