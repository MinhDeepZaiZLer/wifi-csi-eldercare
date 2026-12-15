-- Lich su gan thiet bi vao phong
-- room_id la UUID tham chieu LOGIC sang Care Service, KHONG tao FK vat ly
CREATE TABLE device_room_assignments (
    id            uuid PRIMARY KEY,
    device_id     uuid NOT NULL REFERENCES devices (id) ON DELETE CASCADE,
    room_id       uuid NOT NULL,
    assigned_at   timestamptz NOT NULL DEFAULT now(),
    unassigned_at timestamptz
);

-- Dam bao moi thiet bi chi co toi da 1 assignment dang hieu luc (chua unassign)
CREATE UNIQUE INDEX uq_device_active_assignment
    ON device_room_assignments (device_id)
    WHERE unassigned_at IS NULL;

CREATE INDEX idx_device_room_assignments_device_id ON device_room_assignments (device_id);
CREATE INDEX idx_device_room_assignments_room_id ON device_room_assignments (room_id);
