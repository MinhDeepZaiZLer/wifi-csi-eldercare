-- Log uống thuốc (xác nhận từ app hoặc webhook ThingsBoard)
CREATE TABLE medication_logs (
    id uuid PRIMARY KEY,
    schedule_id uuid NOT NULL REFERENCES medication_schedules (id) ON DELETE CASCADE,
    scheduled_at timestamptz NOT NULL,
    confirmed_at timestamptz,
    status varchar(20) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'TAKEN', 'MISSED', 'SKIPPED')),
    source_device_id uuid,
    note text,
    CONSTRAINT uq_medication_logs_schedule_time UNIQUE (schedule_id, scheduled_at)
);
