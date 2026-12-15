package com.kynn.event_service.repository;

import com.kynn.event_service.entity.EventAssignment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface EventAssignmentRepository extends JpaRepository<EventAssignment, UUID> {
    List<EventAssignment> findByEventId(UUID eventId);
}
