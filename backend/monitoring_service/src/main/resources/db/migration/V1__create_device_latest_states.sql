CREATE TABLE device_latest_states (
    device_id         UUID PRIMARY KEY,
    activity          VARCHAR(30),
    online_status     VARCHAR(20),
    last_heartbeat_at TIMESTAMPTZ,
    last_seen_at      TIMESTAMPTZ,
    last_activity_at  TIMESTAMPTZ,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_latest_activity CHECK (
        activity IS NULL OR activity IN ('SITTING', 'STANDING', 'WALKING', 'LYING', 'FALL')
    ),
    CONSTRAINT chk_latest_online_status CHECK (
        online_status IS NULL OR online_status IN ('ONLINE', 'OFFLINE')
    )
);
