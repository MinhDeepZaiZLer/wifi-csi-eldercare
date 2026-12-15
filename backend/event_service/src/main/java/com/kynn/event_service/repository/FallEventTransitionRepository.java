package com.kynn.event_service.repository;

import com.kynn.event_service.entity.FallEventTransition;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface FallEventTransitionRepository extends JpaRepository<FallEventTransition, UUID> {
    List<FallEventTransition> findByFallEventIdOrderByChangedAtAsc(UUID fallEventId);
}
