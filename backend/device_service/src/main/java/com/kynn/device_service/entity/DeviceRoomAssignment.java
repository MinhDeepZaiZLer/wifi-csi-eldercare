package com.kynn.device_service.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;
import java.util.UUID;

/**
 * Assignment: gan thiet bi vao mot phong trong khoang thoi gian [assigned_at, unassigned_at).
 * unassigned_at == null nghia la assignment dang hieu luc.
 * room_id chi la tham chieu LOGIC sang Care Service, khong co FK vat ly.
 */
@Entity
@Table(name = "device_room_assignments")
@Getter
@Setter
@NoArgsConstructor
public class DeviceRoomAssignment {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "id", updatable = false, nullable = false)
    private UUID id;

    @Column(name = "device_id", nullable = false)
    private UUID deviceId;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @Column(name = "assigned_at", nullable = false)
    private Instant assignedAt;

    @Column(name = "unassigned_at")
    private Instant unassignedAt;

    @PrePersist
    void onCreate() {
        if (assignedAt == null) {
            assignedAt = Instant.now();
        }
    }

    /** Assignment con hieu luc khi chua duoc unassign. */
    public boolean isActive() {
        return unassignedAt == null;
    }
}
