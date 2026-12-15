package com.kynn.event_service.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "fall_events")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class FallEvent {

    @Id
    private UUID id;

    @Column(name = "elderly_id", nullable = false)
    private UUID elderlyId;

    @Column(name = "room_id")
    private UUID roomId;

    @Column(name = "device_id", nullable = false)
    private UUID deviceId;

    @Column(name = "detected_at", nullable = false)
    private Instant detectedAt;

    @Column(name = "status", nullable = false, length = 30)
    private String status;

    @Column(name = "severity", nullable = false, length = 20)
    private String severity;

    @Column(name = "confirmed_at")
    private Instant confirmedAt;

    @Column(name = "resolved_at")
    private Instant resolvedAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void prePersist() {
        Instant now = Instant.now();
        if (id == null) id = UUID.randomUUID();
        if (createdAt == null) createdAt = now;
        if (updatedAt == null) updatedAt = now;
        if (severity == null) severity = "HIGH";
    }

    @PreUpdate
    void preUpdate() {
        updatedAt = Instant.now();
    }
}
