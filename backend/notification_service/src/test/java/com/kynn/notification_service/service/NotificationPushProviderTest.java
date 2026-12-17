package com.kynn.notification_service.service;

import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;

class NotificationPushProviderTest {

    @Test
    void buildMessage_addsCustomAndroidSoundForFallAndSosAlerts() {
        for (String type : new String[]{"FALL_ALERT", "SOS_ALERT"}) {
            Map<String, Object> message = NotificationPushProvider.buildMessage(
                    "device-token", "Alert", "Please check", type);

            Map<?, ?> android = (Map<?, ?>) message.get("android");
            Map<?, ?> notification = (Map<?, ?>) android.get("notification");
            assertEquals(NotificationPushProvider.CRITICAL_ALERT_CHANNEL_ID, notification.get("channel_id"));
            assertEquals(NotificationPushProvider.CRITICAL_ALERT_SOUND, notification.get("sound"));
        }
    }

    @Test
    void buildMessage_keepsDefaultSoundForMedicationReminder() {
        Map<String, Object> message = NotificationPushProvider.buildMessage(
                "device-token", "Reminder", "Time for medication", "MEDICATION_REMINDER");

        assertFalse(message.containsKey("android"));
    }
}
