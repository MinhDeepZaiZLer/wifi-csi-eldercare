package com.kynn.notification_service.repository;

import com.kynn.notification_service.entity.UserDevice;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserDeviceRepository extends JpaRepository<UserDevice, UUID> {
    Optional<UserDevice> findByFcmToken(String fcmToken);
    List<UserDevice> findByUserIdAndStatus(UUID userId, String status);
}
