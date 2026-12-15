package com.kynn.identity_service.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record UserResponse(
    UUID id,
    String email,
    String fullName,
    String phone,
    String status,
    List<String> roles,
    Instant createdAt
) {
}
