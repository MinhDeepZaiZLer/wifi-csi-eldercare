package com.kynn.care_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.UUID;

@Component
public class NotificationServiceClient {

    private static final Logger log = LoggerFactory.getLogger(NotificationServiceClient.class);
    private final RestClient restClient;

    public NotificationServiceClient(RestClient.Builder builder) {
        this.restClient = builder.baseUrl("http://notification-service").build();
    }

    public void sendNotification(List<UUID> recipientUserIds, UUID eventId, String title, String body, String type) {
        if (recipientUserIds == null || recipientUserIds.isEmpty()) {
            return;
        }
        try {
            restClient.post()
                    .uri("/internal/notifications/send")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(new SendNotificationPayload(recipientUserIds, eventId, title, body, type))
                    .retrieve()
                    .toBodilessEntity();
        } catch (Exception ex) {
            log.warn("Gửi thông báo tới notification-service thất bại (eventId={}): {}", eventId, ex.getMessage());
        }
    }

    public record SendNotificationPayload(
            List<UUID> recipientUserIds,
            UUID eventId,
            String title,
            String body,
            String type
    ) {}
}
