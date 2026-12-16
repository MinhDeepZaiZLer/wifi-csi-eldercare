package com.kynn.device_service.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.util.UUID;

/**
 * Thiet bi (ESP32) duoc dang ky voi he thong va anh xa sang ThingsBoard.
 */
@Entity
@Table(name = "devices")
@Getter
@Setter
@NoArgsConstructor
public class Device {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "id", updatable = false, nullable = false)
    private UUID id;

    @Column(name = "hardware_id", nullable = false, unique = true, length = 100)
    private String hardwareId;

    @Column(name = "thingsboard_device_id", unique = true)
    private UUID thingsboardDeviceId;

    @Column(name = "owner_user_id")
    private UUID ownerUserId;

    @Column(name = "device_name", nullable = false, length = 255)
    private String deviceName;

    @Column(name = "device_type", nullable = false, length = 50)
    private String deviceType = "ESP32";

    @Enumerated(EnumType.STRING)
    @Column(name = "device_category", nullable = false, length = 20)
    private DeviceCategory deviceCategory = DeviceCategory.CSI;

    @Column(name = "status", nullable = false, length = 20)
    private String status = "ACTIVE";

    @Column(name = "last_connected_at")
    private Instant lastConnectedAt;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        if (createdAt == null) {
            createdAt = now;
        }
        updatedAt = now;
        if (deviceType == null || deviceType.isBlank()) {
            deviceType = "ESP32";
        }
        if (deviceCategory == null) {
            deviceCategory = DeviceCategory.CSI;
        }
        if (status == null || status.isBlank()) {
            status = "ACTIVE";
        }
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }
}
