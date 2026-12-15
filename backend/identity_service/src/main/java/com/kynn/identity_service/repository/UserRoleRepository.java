package com.kynn.identity_service.repository;

import com.kynn.identity_service.entity.UserRole;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface UserRoleRepository extends JpaRepository<UserRole, UUID> {

  List<UserRole> findByUserId(UUID userId);

  boolean existsByUserIdAndRole(UUID userId, String role);

  void deleteByUserId(UUID userId);
}
