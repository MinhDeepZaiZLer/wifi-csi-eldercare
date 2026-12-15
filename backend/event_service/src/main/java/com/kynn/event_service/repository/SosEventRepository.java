package com.kynn.event_service.repository;

import com.kynn.event_service.entity.SosEvent;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.UUID;

public interface SosEventRepository extends JpaRepository<SosEvent, UUID> {
    Page<SosEvent> findByElderlyIdOrderByTriggeredAtDesc(UUID elderlyId, Pageable pageable);
}
