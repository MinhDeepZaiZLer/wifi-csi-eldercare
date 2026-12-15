package com.kynn.notification_service.service;

import com.kynn.notification_service.common.UserContext;
import com.kynn.notification_service.common.exception.NotFoundException;
import com.kynn.notification_service.dto.request.RegisterDeviceTokenRequest;
import com.kynn.notification_service.dto.request.SendNotificationRequest;
import com.kynn.notification_service.dto.response.NotificationResponse;
import com.kynn.notification_service.dto.response.UserDeviceResponse;
import com.kynn.notification_service.entity.Notification;
import com.kynn.notification_service.entity.NotificationDelivery;
import com.kynn.notification_service.entity.UserDevice;
import com.kynn.notification_service.repository.NotificationDeliveryRepository;
import com.kynn.notification_service.repository.NotificationRepository;
import com.kynn.notification_service.repository.UserDeviceRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class NotificationService {

    private static final Set<String> VALID_PLATFORMS = Set.of("ANDROID", "IOS", "WEB");

    private final UserDeviceRepository userDeviceRepository;
    private final NotificationRepository notificationRepository;
    private final NotificationDeliveryRepository deliveryRepository;
    private final NotificationPushProvider pushProvider;

    @Transactional
    public UserDeviceResponse registerToken(RegisterDeviceTokenRequest request) {
        UUID userId = UserContext.requireUserId();
        String platform = request.platform().trim().toUpperCase();
        if (!VALID_PLATFORMS.contains(platform)) {
            throw new IllegalArgumentException("Invalid platform: " + request.platform());
        }

        Instant now = Instant.now();
        UserDevice device = userDeviceRepository.findByFcmToken(request.fcmToken())
                .orElseGet(() -> UserDevice.builder()
                        .fcmToken(request.fcmToken())
                        .createdAt(now)
                        .build());
        device.setUserId(userId);
        device.setPlatform(platform);
        device.setStatus("ACTIVE");
        device.setLastSeenAt(now);
        return UserDeviceResponse.from(userDeviceRepository.save(device));
    }

    @Transactional
    public void unregisterToken(String fcmToken) {
        userDeviceRepository.findByFcmToken(fcmToken).ifPresent(device -> {
            device.setStatus("INACTIVE");
            userDeviceRepository.save(device);
        });
    }

    @Transactional(readOnly = true)
    public Page<NotificationResponse> listMyNotifications(int page, int size) {
        UUID userId = UserContext.requireUserId();
        return notificationRepository
                .findByRecipientUserIdOrderByCreatedAtDesc(userId, PageRequest.of(page, size))
                .map(NotificationResponse::from);
    }

    @Transactional
    public NotificationResponse markAsRead(UUID notificationId) {
        UUID userId = UserContext.requireUserId();
        Notification notification = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new NotFoundException("Notification not found: " + notificationId));
        if (!userId.equals(notification.getRecipientUserId())) {
            throw new NotFoundException("Notification not found: " + notificationId);
        }
        if (!"READ".equals(notification.getStatus())) {
            notification.setStatus("READ");
            notification.setReadAt(Instant.now());
            notification = notificationRepository.save(notification);
        }
        return NotificationResponse.from(notification);
    }

    @Transactional
    public List<NotificationResponse> sendBatch(SendNotificationRequest request) {
        List<NotificationResponse> results = new ArrayList<>();
        for (UUID recipientId : request.recipientUserIds().stream().distinct().toList()) {
            Notification notification = notificationRepository.save(Notification.builder()
                    .recipientUserId(recipientId)
                    .eventId(request.eventId())
                    .title(request.title())
                    .body(request.body())
                    .type(request.type())
                    .status("UNREAD")
                    .build());

            List<UserDevice> activeTokens = userDeviceRepository.findByUserIdAndStatus(recipientId, "ACTIVE");
            if (activeTokens.isEmpty()) {
                deliveryRepository.save(NotificationDelivery.builder()
                        .notificationId(notification.getId())
                        .provider("FCM")
                        .status("SKIPPED_NO_TOKEN")
                        .attemptNumber(1)
                        .build());
            } else {
                for (UserDevice token : activeTokens) {
                    NotificationPushProvider.DeliveryResult res = pushProvider.sendPush(
                            token.getFcmToken(), request.title(), request.body(), request.type());
                    deliveryRepository.save(NotificationDelivery.builder()
                            .notificationId(notification.getId())
                            .provider("FCM")
                            .status(res.status())
                            .sentAt("SENT".equals(res.status()) ? Instant.now() : null)
                            .errorMessage(res.errorMessage())
                            .attemptNumber(1)
                            .build());
                }
            }
            results.add(NotificationResponse.from(notification));
        }
        return results;
    }
}
