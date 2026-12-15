package com.kynn.notification_service.service;

import com.kynn.notification_service.dto.request.RegisterDeviceTokenRequest;
import com.kynn.notification_service.dto.request.SendNotificationRequest;
import com.kynn.notification_service.dto.response.NotificationResponse;
import com.kynn.notification_service.dto.response.UserDeviceResponse;
import com.kynn.notification_service.entity.Notification;
import com.kynn.notification_service.entity.UserDevice;
import com.kynn.notification_service.repository.NotificationDeliveryRepository;
import com.kynn.notification_service.repository.NotificationRepository;
import com.kynn.notification_service.repository.UserDeviceRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class NotificationServiceTest {

    @Mock
    private UserDeviceRepository userDeviceRepository;
    @Mock
    private NotificationRepository notificationRepository;
    @Mock
    private NotificationDeliveryRepository deliveryRepository;
    @Mock
    private NotificationPushProvider pushProvider;

    @InjectMocks
    private NotificationService notificationService;

    @AfterEach
    void clearContext() {
        RequestContextHolder.resetRequestAttributes();
    }

    @Test
    void registerToken_savesActiveDeviceForUser() {
        UUID userId = UUID.randomUUID();
        MockHttpServletRequest req = new MockHttpServletRequest();
        req.addHeader("X-User-Id", userId.toString());
        RequestContextHolder.setRequestAttributes(new ServletRequestAttributes(req));

        when(userDeviceRepository.findByFcmToken("fcm-abc")).thenReturn(Optional.empty());
        when(userDeviceRepository.save(any(UserDevice.class))).thenAnswer(inv -> {
            UserDevice d = inv.getArgument(0);
            d.setId(UUID.randomUUID());
            return d;
        });

        UserDeviceResponse res = notificationService.registerToken(
                new RegisterDeviceTokenRequest("fcm-abc", "android"));
        assertEquals(userId, res.userId());
        assertEquals("ANDROID", res.platform());
        assertEquals("ACTIVE", res.status());
    }

    @Test
    void sendBatch_deduplicatesRecipientsAndCreatesNotifications() {
        UUID userId = UUID.randomUUID();
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> {
            Notification n = inv.getArgument(0);
            n.setId(UUID.randomUUID());
            return n;
        });
        when(userDeviceRepository.findByUserIdAndStatus(userId, "ACTIVE")).thenReturn(List.of());

        List<NotificationResponse> responses = notificationService.sendBatch(
                new SendNotificationRequest(
                        List.of(userId, userId),
                        UUID.randomUUID(),
                        "Canh bao",
                        "Phat hien te nga",
                        "FALL_ALERT"));

        assertEquals(1, responses.size());
        assertEquals("UNREAD", responses.getFirst().status());
        verify(deliveryRepository).save(any());
    }
}
