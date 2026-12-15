CREATE TABLE activity_events (
    id          UUID PRIMARY KEY,
    device_id   UUID NOT NULL,
    activity    VARCHAR(30) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    message_id  VARCHAR(120) NOT NULL UNIQUE,
    CONSTRAINT chk_activity_value CHECK (
        activity IN ('SITTING', 'STANDING', 'WALKING', 'LYING', 'FALL')
    )
);

CREATE INDEX idx_activity_events_device_occurred ON activity_events (device_id, occurred_at DESC);
CREATE INDEX idx_activity_events_activity_occurred ON activity_events (activity, occurred_at DESC);
