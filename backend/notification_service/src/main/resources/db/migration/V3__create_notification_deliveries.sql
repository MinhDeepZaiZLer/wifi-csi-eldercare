CREATE TABLE notification_deliveries (
    id              UUID PRIMARY KEY,
    notification_id UUID NOT NULL REFERENCES notifications(id) ON DELETE CASCADE,
    provider        VARCHAR(30) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    sent_at         TIMESTAMPTZ,
    error_message   TEXT,
    attempt_number  INT NOT NULL DEFAULT 1,
    CONSTRAINT chk_delivery_status CHECK (
        status IN ('SENT', 'FAILED', 'SKIPPED_NO_TOKEN', 'SKIPPED_FCM_DISABLED')
    )
);

CREATE INDEX idx_notification_deliveries_notif ON notification_deliveries (notification_id);
