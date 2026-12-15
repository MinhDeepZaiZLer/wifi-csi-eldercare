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

/** Quan hệ chăm sóc giữa user (caregiver) và người cao tuổi. */
@Entity
@Table(name = "care_relationships")
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CareRelationship {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "id", updatable = false, nullable = false)
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "elderly_id", nullable = false)
    private UUID elderlyId;

    @Column(name = "relationship_type")
    private String relationshipType;

    @Column(name = "permission", nullable = false)
    private String permission;

    @Column(name = "status", nullable = false)
    private String status;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "ended_at")
    private Instant endedAt;
}
