package com.kynn.identity_service.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.UUID;

/**
 * Tao va xac thuc JWT access token (HS256).
 * Secret phai trung voi secret cua API Gateway de gateway xac thuc duoc token.
 */
@Component
public class JwtService {

  private final SecretKey key;
  private final String issuer;
  private final long accessTtlSeconds;

  public JwtService(
      @Value("${app.jwt.secret}") String secret,
      @Value("${app.jwt.issuer}") String issuer,
      @Value("${app.jwt.access-token-ttl-seconds}") long accessTtlSeconds) {
    this.key = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
    this.issuer = issuer;
    this.accessTtlSeconds = accessTtlSeconds;
  }

  public String generateAccessToken(UUID userId, String email, List<String> roles) {
    Instant now = Instant.now();
    return Jwts.builder()
        .subject(userId.toString())
        .issuer(issuer)
        .issuedAt(Date.from(now))
        .expiration(Date.from(now.plusSeconds(accessTtlSeconds)))
        .claim("email", email)
        .claim("roles", roles)
        .signWith(key)
        .compact();
  }

  public Claims parse(String token) {
    return Jwts.parser()
        .verifyWith(key)
        .requireIssuer(issuer)
        .build()
        .parseSignedClaims(token)
        .getPayload();
  }

  public long getAccessTtlSeconds() {
    return accessTtlSeconds;
  }
}
