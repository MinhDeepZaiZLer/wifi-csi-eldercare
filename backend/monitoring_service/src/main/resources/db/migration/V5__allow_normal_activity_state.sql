ALTER TABLE device_latest_states
    DROP CONSTRAINT chk_latest_activity;

ALTER TABLE device_latest_states
    ADD CONSTRAINT chk_latest_activity CHECK (
        activity IS NULL OR activity IN ('NORMAL', 'SITTING', 'STANDING', 'WALKING', 'LYING', 'FALL')
    );

ALTER TABLE activity_events
    DROP CONSTRAINT chk_activity_value;

ALTER TABLE activity_events
    ADD CONSTRAINT chk_activity_value CHECK (
        activity IN ('NORMAL', 'SITTING', 'STANDING', 'WALKING', 'LYING', 'FALL')
    );
