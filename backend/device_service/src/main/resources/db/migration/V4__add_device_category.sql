ALTER TABLE devices
    ADD COLUMN device_category varchar(20) NOT NULL DEFAULT 'CSI';

ALTER TABLE devices
    ADD CONSTRAINT chk_devices_device_category
    CHECK (device_category IN ('CSI', 'REMINDER'));

UPDATE devices
SET device_category = 'REMINDER'
WHERE device_type ILIKE '%reminder%'
   OR hardware_id ILIKE '%reminder%'
   OR device_name ILIKE '%reminder%';
