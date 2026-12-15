CREATE TABLE integration_messages (
    id                UUID PRIMARY KEY,
    message_id        VARCHAR(120) NOT NULL UNIQUE,
    device_id         UUID,
    event_type        VARCHAR(50) NOT NULL,
    processing_status VARCHAR(30) NOT NULL,
    received_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at      TIMESTAMPTZ,
    error_message     TEXT,
    CONSTRAINT chk_integration_status CHECK (
        processing_status IN ('RECEIVED', 'PROCESSED', 'DUPLICATE', 'FAILED')
    )
);

CREATE INDEX idx_integration_messages_device ON integration_messages (device_id, received_at DESC);
