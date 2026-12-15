package com.kynn.identity_service.service;

import com.kynn.identity_service.dto.UserResponse;
import com.kynn.identity_service.entity.User;
import com.kynn.identity_service.entity.UserRole;
import com.kynn.identity_service.exception.NotFoundException;
import com.kynn.identity_service.repository.UserRepository;
import com.kynn.identity_service.repository.UserRoleRepository;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.UUID;

@Service
public class UserService {

  private final UserRepository userRepository;
  private final UserRoleRepository userRoleRepository;

  public UserService(UserRepository userRepository, UserRoleRepository userRoleRepository) {
    this.userRepository = userRepository;
    this.userRoleRepository = userRoleRepository;
  }

  public User getEntity(UUID id) {
    return userRepository.findById(id)
        .orElseThrow(() -> new NotFoundException("Khong tim thay nguoi dung: " + id));
  }

  public List<String> getRoles(UUID userId) {
    return userRoleRepository.findByUserId(userId).stream().map(UserRole::getRole).toList();
  }

  public UserResponse toResponse(User user) {
    return new UserResponse(
        user.getId(),
        user.getEmail(),
        user.getFullName(),
        user.getPhone(),
        user.getStatus(),
        getRoles(user.getId()),
        user.getCreatedAt());
  }

  public UserResponse getUser(UUID id) {
    return toResponse(getEntity(id));
  }

  public List<UserResponse> listUsers() {
    return userRepository.findAll().stream().map(this::toResponse).toList();
  }
}
