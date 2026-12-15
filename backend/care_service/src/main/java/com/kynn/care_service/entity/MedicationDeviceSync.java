package com.kynn.care_service.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;
import java.util.UUID;

/** Trạng thái đồng bộ lịch uống thuốc xuống thiết bị. */
@Entity
@Table(name = "medication_device_syncs")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MedicationDeviceSync {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "id", updatable = false, nullable = false)
    private UUID id;

    @Column(name = "schedule_id", nullable = false)
    private UUID scheduleId;

    @Column(name = "device_id", nullable = false)
    private UUID deviceId;

    @Column(name = "version", nullable = false)
    private Integer version;

    @Column(name = "sync_status", nullable = false)
    private String syncStatus;

    @Column(name = "synced_at")
    private Instant syncedAt;

    @Column(name = "acknowledged_at")
    private Instant acknowledgedAt;

    @Column(name = "error_message", columnDefinition = "text")
    private String errorMessage;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
}
