-- Hồ sơ người cao tuổi
CREATE TABLE elderly_profiles (
    id uuid PRIMARY KEY,
    full_name varchar(255) NOT NULL,
    date_of_birth date,
    gender varchar(20),
    phone varchar(30),
    notes text,
    status varchar(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'INACTIVE', 'ARCHIVED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
