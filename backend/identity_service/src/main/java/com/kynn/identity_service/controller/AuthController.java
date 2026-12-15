package com.kynn.identity_service.controller;

import com.kynn.identity_service.dto.LoginRequest;
import com.kynn.identity_service.dto.RefreshRequest;
import com.kynn.identity_service.dto.RegisterRequest;
import com.kynn.identity_service.dto.TokenResponse;
import com.kynn.identity_service.dto.UserResponse;
import com.kynn.identity_service.exception.UnauthorizedException;
import com.kynn.identity_service.service.AuthService;
import com.kynn.identity_service.service.UserService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

  private final AuthService authService;
  private final UserService userService;

  public AuthController(AuthService authService, UserService userService) {
    this.authService = authService;
    this.userService = userService;
  }

  @PostMapping("/register")
  public ResponseEntity<TokenResponse> register(@Valid @RequestBody RegisterRequest request) {
    return ResponseEntity.status(HttpStatus.CREATED).body(authService.register(request));
  }

  @PostMapping("/login")
  public TokenResponse login(@Valid @RequestBody LoginRequest request) {
    return authService.login(request);
  }

  @PostMapping("/refresh")
  public TokenResponse refresh(@Valid @RequestBody RefreshRequest request) {
    return authService.refresh(request);
  }

  @PostMapping("/logout")
  public ResponseEntity<Void> logout(@Valid @RequestBody RefreshRequest request) {
    authService.logout(request);
    return ResponseEntity.noContent().build();
  }

  @GetMapping("/me")
  public UserResponse me() {
    return userService.getUser(currentUserId());
  }

  /**
   * Lay userId cua nguoi dung dang dang nhap tu SecurityContext (principal = userId).
   */
  private UUID currentUserId() {
    Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
    if (authentication == null || authentication.getName() == null) {
      throw new UnauthorizedException("Chua xac thuc");
    }
    return UUID.fromString(authentication.getName());
  }
}
