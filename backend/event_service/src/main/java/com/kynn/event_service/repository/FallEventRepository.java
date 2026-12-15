package com.kynn.event_service.repository;

import com.kynn.event_service.entity.FallEvent;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface FallEventRepository extends JpaRepository<FallEvent, UUID> {

    Page<FallEvent> findByElderlyIdOrderByDetectedAtDesc(UUID elderlyId, Pageable pageable);

    Optional<FallEvent> findFirstByElderlyIdAndStatusInAndDetectedAtAfterOrderByDetectedAtDesc(
            UUID elderlyId, List<String> statuses, Instant after);
}
