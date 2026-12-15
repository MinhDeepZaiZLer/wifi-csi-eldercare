package com.kynn.identity_service.config;

import com.kynn.identity_service.entity.User;
import com.kynn.identity_service.entity.UserRole;
import com.kynn.identity_service.repository.UserRepository;
import com.kynn.identity_service.repository.UserRoleRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/**
 * Tao san tai khoan ADMIN mac dinh o moi truong dev khi database con trong.
 * Tat bang bien moi truong APP_SEED_ENABLED=false.
 */
@Component
public class DataSeeder implements CommandLineRunner {

  private static final Logger log = LoggerFactory.getLogger(DataSeeder.class);

  private final UserRepository userRepository;
  private final UserRoleRepository userRoleRepository;
  private final PasswordEncoder passwordEncoder;
  private final boolean enabled;
  private final String adminEmail;
  private final String adminPassword;

  public DataSeeder(UserRepository userRepository,
                    UserRoleRepository userRoleRepository,
                    PasswordEncoder passwordEncoder,
                    @Value("${app.seed.enabled:false}") boolean enabled,
                    @Value("${app.seed.admin-email:admin@example.com}") String adminEmail,
                    @Value("${app.seed.admin-password:Admin@123}") String adminPassword) {
    this.userRepository = userRepository;
    this.userRoleRepository = userRoleRepository;
    this.passwordEncoder = passwordEncoder;
    this.enabled = enabled;
    this.adminEmail = adminEmail;
    this.adminPassword = adminPassword;
  }

  @Override
  public void run(String... args) {
    if (!enabled || userRepository.existsByEmail(adminEmail)) {
      return;
    }
    User admin = userRepository.save(User.builder()
        .email(adminEmail)
        .passwordHash(passwordEncoder.encode(adminPassword))
        .fullName("System Administrator")
        .status("ACTIVE")
        .build());
    userRoleRepository.save(UserRole.builder().userId(admin.getId()).role("ADMIN").build());
    log.warn("Da tao tai khoan ADMIN mac dinh: {} (doi mat khau sau khi dang nhap!)", adminEmail);
  }
}
