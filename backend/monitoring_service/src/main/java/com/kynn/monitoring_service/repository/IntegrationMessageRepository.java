package com.kynn.monitoring_service.repository;

import com.kynn.monitoring_service.entity.IntegrationMessage;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface IntegrationMessageRepository extends JpaRepository<IntegrationMessage, UUID> {
    Optional<IntegrationMessage> findByMessageId(String messageId);
}
