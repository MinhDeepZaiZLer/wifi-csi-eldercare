CREATE TABLE device_status_history (
    id          UUID PRIMARY KEY,
    device_id   UUID NOT NULL,
    status      VARCHAR(20) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    message_id  VARCHAR(120) NOT NULL UNIQUE,
    CONSTRAINT chk_device_status_value CHECK (status IN ('ONLINE', 'OFFLINE'))
);

CREATE INDEX idx_device_status_history_device_occurred ON device_status_history (device_id, occurred_at DESC);
