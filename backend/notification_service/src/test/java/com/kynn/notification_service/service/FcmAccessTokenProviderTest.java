package com.kynn.notification_service.service;

import com.google.auth.oauth2.AccessToken;
import com.google.auth.oauth2.GoogleCredentials;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.Resource;
import org.springframework.core.io.ResourceLoader;

import java.io.IOException;
import java.io.InputStream;
import java.time.Instant;
import java.util.Date;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class FcmAccessTokenProviderTest {

    @Test
    void getAccessToken_refreshesCredentialsBeforeReturningToken() throws Exception {
        GoogleCredentials credentials = mock(GoogleCredentials.class);
        when(credentials.getAccessToken()).thenReturn(
                new AccessToken("refreshed-access-token", Date.from(Instant.now().plusSeconds(3600))));
        FcmAccessTokenProvider provider = new FcmAccessTokenProvider(credentials);

        assertEquals("refreshed-access-token", provider.getAccessToken());
        verify(credentials).refreshIfExpired();
    }

    @Test
    void getAccessToken_loadsClasspathCredentialResource() throws Exception {
        ResourceLoader resourceLoader = mock(ResourceLoader.class);
        Resource resource = mock(Resource.class);
        when(resourceLoader.getResource("classpath:eldercare-csi-credential.json"))
                .thenReturn(resource);
        when(resource.getInputStream()).thenThrow(new IOException("test read"));
        FcmAccessTokenProvider provider =
                new FcmAccessTokenProvider("classpath:eldercare-csi-credential.json", resourceLoader);

        assertThrows(IOException.class, provider::getAccessToken);
        verify(resourceLoader).getResource("classpath:eldercare-csi-credential.json");
        verify(resource).getInputStream();
    }
}
