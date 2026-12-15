package com.kynn.identity_service.controller;

import com.kynn.identity_service.dto.UserResponse;
import com.kynn.identity_service.service.UserService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * API noi bo cho cac service khac tra cuu thong tin nguoi dung.
 * Khong di qua API Gateway va khong tra ve thong tin nhay cam (password hash).
 */
@RestController
@RequestMapping("/internal/users")
public class InternalUserController {

  private final UserService userService;

  public InternalUserController(UserService userService) {
    this.userService = userService;
  }

  @GetMapping("/{id}")
  public UserResponse get(@PathVariable UUID id) {
    return userService.getUser(id);
  }
}
