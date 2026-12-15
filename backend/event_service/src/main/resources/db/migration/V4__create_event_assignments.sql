CREATE TABLE event_assignments (
    id                UUID PRIMARY KEY,
    event_id          UUID NOT NULL,
    caregiver_user_id UUID NOT NULL,
    assigned_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    response_status   VARCHAR(30) NOT NULL DEFAULT 'NOTIFIED',
    CONSTRAINT chk_assignment_response CHECK (
        response_status IN ('NOTIFIED', 'ACKNOWLEDGED', 'CONFIRMED', 'DISMISSED')
    )
);

CREATE INDEX idx_event_assignments_event ON event_assignments (event_id);
CREATE INDEX idx_event_assignments_caregiver ON event_assignments (caregiver_user_id);
