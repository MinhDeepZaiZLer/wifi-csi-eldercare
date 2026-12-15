-- Phòng trong nhà
CREATE TABLE rooms (
    id uuid PRIMARY KEY,
    home_id uuid NOT NULL REFERENCES homes (id) ON DELETE CASCADE,
    name varchar(255) NOT NULL,
    description text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT uq_rooms_home_name UNIQUE (home_id, name)
);

CREATE INDEX idx_rooms_home ON rooms (home_id);
