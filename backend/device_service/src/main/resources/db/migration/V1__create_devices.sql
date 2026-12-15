-- Bang thiet bi (ESP32) va anh xa sang ThingsBoard
CREATE TABLE devices (
    id                    uuid PRIMARY KEY,
    hardware_id           varchar(100) NOT NULL UNIQUE,
    thingsboard_device_id uuid UNIQUE,
    device_name           varchar(255) NOT NULL,
    device_type           varchar(50) NOT NULL DEFAULT 'ESP32',
    status                varchar(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'INACTIVE')),
    last_connected_at     timestamptz,
    created_at            timestamptz NOT NULL DEFAULT now(),
    updated_at            timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_devices_thingsboard_device_id ON devices (thingsboard_device_id);
