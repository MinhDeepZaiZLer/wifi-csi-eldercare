CREATE TABLE sos_events (
    id           UUID PRIMARY KEY,
    elderly_id   UUID NOT NULL,
    device_id    UUID,
    triggered_at TIMESTAMPTZ NOT NULL,
    status       VARCHAR(30) NOT NULL,
    resolved_at  TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_sos_event_status CHECK (
        status IN ('PENDING_CONFIRMATION', 'CONFIRMED', 'FALSE_ALARM', 'RESOLVED')
    )
);

CREATE INDEX idx_sos_events_elderly_triggered ON sos_events (elderly_id, triggered_at DESC);
