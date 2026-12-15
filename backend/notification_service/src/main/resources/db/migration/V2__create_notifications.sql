CREATE TABLE notifications (
    id                UUID PRIMARY KEY,
    recipient_user_id UUID NOT NULL,
    event_id          UUID,
    title             VARCHAR(255) NOT NULL,
    body              TEXT NOT NULL,
    type              VARCHAR(50) NOT NULL,
    status            VARCHAR(30) NOT NULL DEFAULT 'UNREAD',
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    read_at           TIMESTAMPTZ,
    CONSTRAINT chk_notification_status CHECK (status IN ('UNREAD', 'READ'))
);

CREATE INDEX idx_notifications_recipient_created ON notifications (recipient_user_id, created_at DESC);
