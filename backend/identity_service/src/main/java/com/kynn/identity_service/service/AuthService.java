package com.kynn.identity_service.service;

import com.kynn.identity_service.dto.LoginRequest;
import com.kynn.identity_service.dto.RefreshRequest;
import com.kynn.identity_service.dto.RegisterRequest;
import com.kynn.identity_service.dto.TokenResponse;
import com.kynn.identity_service.entity.RefreshToken;
import com.kynn.identity_service.entity.User;
import com.kynn.identity_service.entity.UserRole;
import com.kynn.identity_service.exception.ConflictException;
import com.kynn.identity_service.exception.UnauthorizedException;
import com.kynn.identity_service.repository.RefreshTokenRepository;
import com.kynn.identity_service.repository.UserRepository;
import com.kynn.identity_service.repository.UserRoleRepository;
import com.kynn.identity_service.security.JwtService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

@Service
public class AuthService {

  private static final String ROLE_ADMIN = "ADMIN";
  private static final String ROLE_CAREGIVER = "CAREGIVER";

  private final UserRepository userRepository;
  private final UserRoleRepository userRoleRepository;
  private final RefreshTokenRepository refreshTokenRepository;
  private final UserService userService;
  private final PasswordEncoder passwordEncoder;
  private final JwtService jwtService;
  private final long refreshTtlSeconds;

  public AuthService(UserRepository userRepository,
                     UserRoleRepository userRoleRepository,
                     RefreshTokenRepository refreshTokenRepository,
                     UserService userService,
                     PasswordEncoder passwordEncoder,
                     JwtService jwtService,
                     @Value("${app.jwt.refresh-token-ttl-seconds}") long refreshTtlSeconds) {
    this.userRepository = userRepository;
    this.userRoleRepository = userRoleRepository;
    this.refreshTokenRepository = refreshTokenRepository;
    this.userService = userService;
    this.passwordEncoder = passwordEncoder;
    this.jwtService = jwtService;
    this.refreshTtlSeconds = refreshTtlSeconds;
  }

  @Transactional
  public TokenResponse register(RegisterRequest request) {
    if (userRepository.existsByEmail(request.email())) {
      throw new ConflictException("Email da duoc su dung: " + request.email());
    }
    User user = User.builder()
        .email(request.email())
        .passwordHash(passwordEncoder.encode(request.password()))
        .fullName(request.fullName())
        .phone(request.phone())
        .status("ACTIVE")
        .build();
    user = userRepository.save(user);

    String role = normalizeRole(request.role());
    userRoleRepository.save(UserRole.builder().userId(user.getId()).role(role).build());

    return issueTokens(user);
  }

  @Transactional
  public TokenResponse login(LoginRequest request) {
    User user = userRepository.findByEmail(request.email())
        .orElseThrow(() -> new UnauthorizedException("Email hoac mat khau khong dung"));
    if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
      throw new UnauthorizedException("Email hoac mat khau khong dung");
    }
    if (!"ACTIVE".equals(user.getStatus())) {
      throw new UnauthorizedException("Tai khoan khong o trang thai hoat dong");
    }
    return issueTokens(user);
  }

  @Transactional
  public TokenResponse refresh(RefreshRequest request) {
    String hash = sha256(request.refreshToken());
    RefreshToken stored = refreshTokenRepository.findByTokenHash(hash)
        .orElseThrow(() -> new UnauthorizedException("Refresh token khong hop le"));
    if (stored.getRevokedAt() != null || stored.getExpiresAt().isBefore(Instant.now())) {
      throw new UnauthorizedException("Refresh token het han hoac da bi thu hoi");
    }
    User user = userRepository.findById(stored.getUserId())
        .orElseThrow(() -> new UnauthorizedException("Nguoi dung khong ton tai"));

    // Xoay vong refresh token: thu hoi token cu, cap token moi
    stored.setRevokedAt(Instant.now());
    refreshTokenRepository.save(stored);
    return issueTokens(user);
  }

  @Transactional
  public void logout(RefreshRequest request) {
    refreshTokenRepository.findByTokenHash(sha256(request.refreshToken()))
        .ifPresent(token -> {
          token.setRevokedAt(Instant.now());
          refreshTokenRepository.save(token);
        });
  }

  private TokenResponse issueTokens(User user) {
    List<String> roles = userRoleRepository.findByUserId(user.getId()).stream()
        .map(UserRole::getRole)
        .toList();
    String accessToken = jwtService.generateAccessToken(user.getId(), user.getEmail(), roles);

    String rawRefreshToken = UUID.randomUUID().toString();
    refreshTokenRepository.save(RefreshToken.builder()
        .userId(user.getId())
        .tokenHash(sha256(rawRefreshToken))
        .expiresAt(Instant.now().plusSeconds(refreshTtlSeconds))
        .build());

    return new TokenResponse(
        accessToken,
        rawRefreshToken,
        "Bearer",
        jwtService.getAccessTtlSeconds(),
        userService.toResponse(user));
  }

  private String normalizeRole(String role) {
    if (role == null || role.isBlank()) {
      return ROLE_CAREGIVER;
    }
    String normalized = role.trim().toUpperCase();
    if (!normalized.equals(ROLE_ADMIN) && !normalized.equals(ROLE_CAREGIVER)) {
      throw new IllegalArgumentException("Vai tro khong hop le: " + role);
    }
    return normalized;
  }

  private static String sha256(String value) {
    try {
      MessageDigest digest = MessageDigest.getInstance("SHA-256");
      byte[] hash = digest.digest(value.getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(hash);
    } catch (NoSuchAlgorithmException e) {
      throw new IllegalStateException("Khong the hash token", e);
    }
  }
}
