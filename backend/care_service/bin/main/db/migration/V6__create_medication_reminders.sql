-- Nhắc uống thuốc (giờ nhắc + quy tắc lặp)
CREATE TABLE medication_reminders (
    id uuid PRIMARY KEY,
    schedule_id uuid NOT NULL REFERENCES medication_schedules (id) ON DELETE CASCADE,
    reminder_time time NOT NULL,
    repeat_rule varchar(64) NOT NULL DEFAULT 'DAILY',
    enabled boolean NOT NULL DEFAULT true
);

CREATE INDEX idx_medication_reminders_schedule ON medication_reminders (schedule_id);
