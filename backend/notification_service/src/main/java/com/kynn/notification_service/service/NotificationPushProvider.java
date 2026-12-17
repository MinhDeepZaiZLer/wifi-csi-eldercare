package com.kynn.notification_service.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.HashMap;
import java.util.Map;
import java.util.Set;

@Component
public class NotificationPushProvider {

    private static final Logger log = LoggerFactory.getLogger(NotificationPushProvider.class);
    static final String CRITICAL_ALERT_CHANNEL_ID = "fall_sos_alerts";
    static final String CRITICAL_ALERT_SOUND = "fall_notification";
    private static final Set<String> CRITICAL_ALERT_TYPES = Set.of("FALL_ALERT", "SOS_ALERT");

    private final boolean fcmEnabled;
    private final String fcmEndpoint;
    private final FcmAccessTokenProvider accessTokenProvider;
    private final RestClient restClient;

    public NotificationPushProvider(
            @Value("${app.fcm.enabled:false}") boolean fcmEnabled,
            @Value("${app.fcm.endpoint:}") String fcmEndpoint,
            FcmAccessTokenProvider accessTokenProvider) {
        this.fcmEnabled = fcmEnabled;
        this.fcmEndpoint = fcmEndpoint;
        this.accessTokenProvider = accessTokenProvider;
        this.restClient = RestClient.builder().build();
    }

    public DeliveryResult sendPush(String fcmToken, String title, String body, String type) {
        if (!fcmEnabled) {
            log.info("[FCM-DEV] Push skipped: type={}", type);
            return new DeliveryResult("SKIPPED_FCM_DISABLED", null);
        }
        try {
            Map<String, Object> payload = Map.of(
                    "message", buildMessage(fcmToken, title, body, type));
            restClient.post()
                    .uri(fcmEndpoint)
                    .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessTokenProvider.getAccessToken())
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(payload)
                    .retrieve()
                    .toBodilessEntity();
            return new DeliveryResult("SENT", null);
        } catch (Exception ex) {
            log.warn("FCM push failed for type={}: {}", type, ex.getMessage());
            return new DeliveryResult("FAILED", ex.getMessage());
        }
    }

    static Map<String, Object> buildMessage(String fcmToken, String title, String body, String type) {
        Map<String, Object> message = new HashMap<>();
        message.put("token", fcmToken);
        message.put("notification", Map.of("title", title, "body", body));
        message.put("data", Map.of("type", type));
        if (CRITICAL_ALERT_TYPES.contains(type)) {
            message.put("android", Map.of(
                    "notification", Map.of(
                            "channel_id", CRITICAL_ALERT_CHANNEL_ID,
                            "sound", CRITICAL_ALERT_SOUND)));
        }
        return message;
    }

    public record DeliveryResult(String status, String errorMessage) {}
}
