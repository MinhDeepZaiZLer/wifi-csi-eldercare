CREATE TABLE fall_events (
    id          UUID PRIMARY KEY,
    elderly_id  UUID NOT NULL,
    room_id     UUID,
    device_id   UUID NOT NULL,
    detected_at TIMESTAMPTZ NOT NULL,
    status      VARCHAR(30) NOT NULL,
    severity    VARCHAR(20) NOT NULL DEFAULT 'HIGH',
    confirmed_at TIMESTAMPTZ,
    resolved_at  TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_fall_event_status CHECK (
        status IN ('PENDING_CONFIRMATION', 'CONFIRMED', 'FALSE_ALARM', 'RESOLVED')
    ),
    CONSTRAINT chk_fall_event_severity CHECK (
        severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')
    )
);

CREATE INDEX idx_fall_events_elderly_detected ON fall_events (elderly_id, detected_at DESC);
CREATE INDEX idx_fall_events_status_detected ON fall_events (status, detected_at);
