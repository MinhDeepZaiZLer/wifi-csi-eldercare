package com.kynn.notification_service.service;

import com.google.auth.oauth2.AccessToken;
import com.google.auth.oauth2.GoogleCredentials;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.ResourceLoader;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

@Component
public class FcmAccessTokenProvider {

    private static final List<String> FCM_SCOPES =
            List.of("https://www.googleapis.com/auth/firebase.messaging");

    private final String credentialsFile;
    private final ResourceLoader resourceLoader;
    private volatile GoogleCredentials credentials;

    @Autowired
    public FcmAccessTokenProvider(
            @Value("${app.fcm.credentials-file:}") String credentialsFile,
            ResourceLoader resourceLoader) {
        this.credentialsFile = credentialsFile;
        this.resourceLoader = resourceLoader;
    }

    FcmAccessTokenProvider(GoogleCredentials credentials) {
        this.credentialsFile = "";
        this.resourceLoader = null;
        this.credentials = credentials;
    }

    public String getAccessToken() throws IOException {
        GoogleCredentials current = getCredentials();
        current.refreshIfExpired();

        AccessToken accessToken = current.getAccessToken();
        if (accessToken == null || accessToken.getTokenValue() == null
                || accessToken.getTokenValue().isBlank()) {
            current.refresh();
            accessToken = current.getAccessToken();
        }
        if (accessToken == null || accessToken.getTokenValue() == null
                || accessToken.getTokenValue().isBlank()) {
            throw new IOException("Google credentials did not provide an FCM access token");
        }
        return accessToken.getTokenValue();
    }

    private GoogleCredentials getCredentials() throws IOException {
        GoogleCredentials current = credentials;
        if (current != null) {
            return current;
        }
        synchronized (this) {
            current = credentials;
            if (current == null) {
                current = loadCredentials();
                if (current.createScopedRequired()) {
                    current = current.createScoped(FCM_SCOPES);
                }
                credentials = current;
            }
        }
        return current;
    }

    private GoogleCredentials loadCredentials() throws IOException {
        String location = credentialsFile == null ? "" : credentialsFile.trim();
        if (location.startsWith("classpath:")) {
            Resource resource = resourceLoader.getResource(location);
            try (InputStream input = resource.getInputStream()) {
                return GoogleCredentials.fromStream(input);
            }
        }
        if (!location.isBlank()) {
            try (InputStream input = Files.newInputStream(Path.of(location))) {
                return GoogleCredentials.fromStream(input);
            }
        }
        return GoogleCredentials.getApplicationDefault();
    }
}
