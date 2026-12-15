-- Lịch uống thuốc
CREATE TABLE medication_schedules (
    id uuid PRIMARY KEY,
    elderly_id uuid NOT NULL,
    medicine_name varchar(255) NOT NULL,
    dosage varchar(255),
    instructions text,
    start_date date NOT NULL,
    end_date date,
    timezone varchar(64) NOT NULL DEFAULT 'Asia/Ho_Chi_Minh',
    status varchar(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'PAUSED', 'COMPLETED', 'CANCELLED')),
    version int NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_medication_schedules_elderly_status ON medication_schedules (elderly_id, status);
