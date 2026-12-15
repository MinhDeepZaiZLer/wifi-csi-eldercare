CREATE TABLE fall_event_transitions (
    id            UUID PRIMARY KEY,
    fall_event_id UUID NOT NULL REFERENCES fall_events(id) ON DELETE CASCADE,
    from_status   VARCHAR(30),
    to_status     VARCHAR(30) NOT NULL,
    changed_by    UUID,
    changed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    note          TEXT
);

CREATE INDEX idx_fall_transitions_event ON fall_event_transitions (fall_event_id, changed_at);
