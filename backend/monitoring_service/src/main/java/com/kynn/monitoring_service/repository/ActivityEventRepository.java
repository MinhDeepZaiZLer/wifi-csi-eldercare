package com.kynn.monitoring_service.repository;

import com.kynn.monitoring_service.entity.ActivityEvent;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public interface ActivityEventRepository extends JpaRepository<ActivityEvent, UUID> {
    boolean existsByMessageId(String messageId);

    Page<ActivityEvent> findByDeviceIdInOrderByOccurredAtDesc(List<UUID> deviceIds, Pageable pageable);

    Page<ActivityEvent> findByDeviceIdInAndActivityOrderByOccurredAtDesc(
            List<UUID> deviceIds, String activity, Pageable pageable);

    Page<ActivityEvent> findByDeviceIdInAndActivityAndOccurredAtBetweenOrderByOccurredAtDesc(
            List<UUID> deviceIds, String activity, Instant from, Instant to, Pageable pageable);

    Page<ActivityEvent> findByDeviceIdInAndOccurredAtBetweenOrderByOccurredAtDesc(
            List<UUID> deviceIds, Instant from, Instant to, Pageable pageable);
}
