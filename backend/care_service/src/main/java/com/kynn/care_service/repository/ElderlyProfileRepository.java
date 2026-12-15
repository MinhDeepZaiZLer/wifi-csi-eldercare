package com.kynn.care_service.repository;

import com.kynn.care_service.entity.ElderlyProfile;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ElderlyProfileRepository extends JpaRepository<ElderlyProfile, UUID> {

    List<ElderlyProfile> findByStatus(String status);

    List<ElderlyProfile> findAllByOrderByCreatedAtDesc();

    List<ElderlyProfile> findByIdInOrderByCreatedAtDesc(List<UUID> ids);
}
