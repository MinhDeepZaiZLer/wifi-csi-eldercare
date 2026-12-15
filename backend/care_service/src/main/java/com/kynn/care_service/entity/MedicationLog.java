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

import java.time.Instant;
import java.util.UUID;

/** Log uống thuốc. */
@Entity
@Table(name = "medication_logs")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MedicationLog {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "id", updatable = false, nullable = false)
    private UUID id;

    @Column(name = "schedule_id", nullable = false)
    private UUID scheduleId;

    @Column(name = "scheduled_at", nullable = false)
    private Instant scheduledAt;

    @Column(name = "confirmed_at")
    private Instant confirmedAt;

    @Column(name = "status", nullable = false)
    private String status;

    @Column(name = "source_device_id")
    private UUID sourceDeviceId;

    @Column(name = "note", columnDefinition = "text")
    private String note;
}
