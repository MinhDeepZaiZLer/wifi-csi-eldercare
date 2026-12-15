-- Them owner_user_id de phan tach thiet bi theo tai khoan nguoi dung
ALTER TABLE devices
    ADD COLUMN IF NOT EXISTS owner_user_id uuid;

CREATE INDEX IF NOT EXISTS idx_devices_owner_user_id ON devices (owner_user_id);
