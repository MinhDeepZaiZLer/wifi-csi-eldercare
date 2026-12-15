CREATE TABLE user_devices (
    id           UUID PRIMARY KEY,
    user_id      UUID NOT NULL,
    fcm_token    VARCHAR(512) NOT NULL UNIQUE,
    platform     VARCHAR(20) NOT NULL,
    status       VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_user_device_platform CHECK (platform IN ('ANDROID', 'IOS', 'WEB')),
    CONSTRAINT chk_user_device_status CHECK (status IN ('ACTIVE', 'INACTIVE', 'EXPIRED'))
);

CREATE INDEX idx_user_devices_user_id ON user_devices (user_id);
