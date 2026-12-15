-- Trạng thái đồng bộ lịch uống thuốc xuống thiết bị (ESP32/ThingsBoard)
CREATE TABLE medication_device_syncs (
    id uuid PRIMARY KEY,
    schedule_id uuid NOT NULL REFERENCES medication_schedules (id) ON DELETE CASCADE,
    device_id uuid NOT NULL,
    version int NOT NULL DEFAULT 0,
    sync_status varchar(20) NOT NULL DEFAULT 'PENDING' CHECK (sync_status IN ('PENDING', 'SENT', 'ACKNOWLEDGED', 'FAILED')),
    synced_at timestamptz,
    acknowledged_at timestamptz,
    error_message text,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_medication_device_syncs_schedule_device_version UNIQUE (schedule_id, device_id, version)
);
