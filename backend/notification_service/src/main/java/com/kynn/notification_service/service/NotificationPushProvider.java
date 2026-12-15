package com.kynn.notification_service.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Map;

@Component
public class NotificationPushProvider {

    private static final Logger log = LoggerFactory.getLogger(NotificationPushProvider.class);

    private final boolean fcmEnabled;
    private final String fcmEndpoint;
    private final String fcmBearerToken;
    private final RestClient restClient;

    public NotificationPushProvider(
            @Value("${app.fcm.enabled:false}") boolean fcmEnabled,
            @Value("${app.fcm.endpoint:}") String fcmEndpoint,
            @Value("${app.fcm.bearer-token:}") String fcmBearerToken) {
        this.fcmEnabled = fcmEnabled;
        this.fcmEndpoint = fcmEndpoint;
        this.fcmBearerToken = fcmBearerToken;
        this.restClient = RestClient.builder().build();
    }

    public DeliveryResult sendPush(String fcmToken, String title, String body, String type) {
        if (!fcmEnabled || fcmBearerToken == null || fcmBearerToken.isBlank()) {
            log.info("[FCM-DEV] Push skipped (FCM disabled): token={}, title={}, type={}", fcmToken, title, type);
            return new DeliveryResult("SKIPPED_FCM_DISABLED", null);
        }
        try {
            Map<String, Object> payload = Map.of(
                    "message", Map.of(
                            "token", fcmToken,
                            "notification", Map.of("title", title, "body", body),
                            "data", Map.of("type", type)
                    )
            );
            restClient.post()
                    .uri(fcmEndpoint)
                    .header(HttpHeaders.AUTHORIZATION, "Bearer " + fcmBearerToken.trim())
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(payload)
                    .retrieve()
                    .toBodilessEntity();
            return new DeliveryResult("SENT", null);
        } catch (Exception ex) {
            log.warn("FCM push failed for token={}: {}", fcmToken, ex.getMessage());
            return new DeliveryResult("FAILED", ex.getMessage());
        }
    }

    public record DeliveryResult(String status, String errorMessage) {}
}
