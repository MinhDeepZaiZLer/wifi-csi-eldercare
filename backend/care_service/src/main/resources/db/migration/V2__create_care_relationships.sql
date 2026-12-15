-- Quan hệ chăm sóc giữa user (caregiver) và người cao tuổi
CREATE TABLE care_relationships (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL,
    elderly_id uuid NOT NULL,
    relationship_type varchar(50),
    permission varchar(20) NOT NULL DEFAULT 'VIEWER' CHECK (permission IN ('OWNER', 'CAREGIVER', 'VIEWER')),
    status varchar(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'REVOKED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    ended_at timestamptz,
    CONSTRAINT uq_care_relationships_user_elderly UNIQUE (user_id, elderly_id)
);

CREATE INDEX idx_care_relationships_elderly ON care_relationships (elderly_id);
