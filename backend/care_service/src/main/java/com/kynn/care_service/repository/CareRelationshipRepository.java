package com.kynn.care_service.repository;

import com.kynn.care_service.entity.CareRelationship;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface CareRelationshipRepository extends JpaRepository<CareRelationship, UUID> {

    List<CareRelationship> findByElderlyIdAndStatus(UUID elderlyId, String status);

    List<CareRelationship> findByUserIdAndStatus(UUID userId, String status);

    List<CareRelationship> findByUserId(UUID userId);

    boolean existsByUserIdAndElderlyId(UUID userId, UUID elderlyId);
}
