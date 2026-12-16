package com.kynn.api_gateway.filter;

import com.kynn.api_gateway.security.JwtService;
import io.jsonwebtoken.Claims;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.core.io.buffer.DataBuffer;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Optional;

/**
 * Global filter: xac thuc JWT cho cac request can bao ve, sau do inject thong tin
 * nguoi dung xuong service phia sau qua header X-User-Id / X-User-Email / X-User-Roles.
 */
@Component
public class JwtAuthenticationFilter implements GlobalFilter, Ordered {

  private static final List<String> PUBLIC_PREFIXES = List.of(
      "/api/v1/auth/",
      "/internal/integrations/thingsboard/",
      "/actuator",
      "/swagger-ui",
      "/v3/api-docs",
      "/webjars/"
  );

  private final JwtService jwtService;

  public JwtAuthenticationFilter(JwtService jwtService) {
    this.jwtService = jwtService;
  }

  @Override
  public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
    ServerHttpRequest request = exchange.getRequest();
    String path = request.getPath().value();

    // Bo qua CORS preflight va cac endpoint cong khai (login/register/refresh, health)
    if ("OPTIONS".equalsIgnoreCase(request.getMethod().name()) || isPublic(path)) {
      return chain.filter(exchange);
    }

    String authorization = request.getHeaders().getFirst("Authorization");
    if (authorization == null || !authorization.startsWith("Bearer ")) {
      return unauthorized(exchange, "Thieu Authorization header");
    }

    Optional<Claims> claimsOpt = jwtService.parse(authorization.substring(7));
    if (claimsOpt.isEmpty()) {
      return unauthorized(exchange, "Token khong hop le hoac da het han");
    }

    Claims claims = claimsOpt.get();
    Object rolesClaim = claims.get("roles");
    String roles = rolesClaim instanceof List<?> list ? String.join(",", list.stream().map(String::valueOf).toList()) : "";

    ServerHttpRequest mutated = request.mutate()
        .header("X-User-Id", claims.getSubject() == null ? "" : claims.getSubject())
        .header("X-User-Email", claims.get("email") == null ? "" : String.valueOf(claims.get("email")))
        .header("X-User-Roles", roles)
        .build();

    return chain.filter(exchange.mutate().request(mutated).build());
  }

  private boolean isPublic(String path) {
    return PUBLIC_PREFIXES.stream().anyMatch(path::startsWith);
  }

  private Mono<Void> unauthorized(ServerWebExchange exchange, String message) {
    exchange.getResponse().setStatusCode(HttpStatus.UNAUTHORIZED);
    exchange.getResponse().getHeaders().setContentType(MediaType.APPLICATION_JSON);
    String body = "{\"status\":401,\"error\":\"Unauthorized\",\"message\":\"" + message + "\"}";
    DataBuffer buffer = exchange.getResponse().bufferFactory().wrap(body.getBytes(StandardCharsets.UTF_8));
    return exchange.getResponse().writeWith(Mono.just(buffer));
  }

  @Override
  public int getOrder() {
    return -1;
  }
}
