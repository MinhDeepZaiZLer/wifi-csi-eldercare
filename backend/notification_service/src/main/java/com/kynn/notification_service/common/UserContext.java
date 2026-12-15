package com.kynn.notification_service.common;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.util.UUID;

public final class UserContext {

    private UserContext() {}

    public static UUID requireUserId() {
        if (!(RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attrs)) {
            throw new IllegalArgumentException("Missing request context");
        }
        HttpServletRequest req = attrs.getRequest();
        String raw = req.getHeader("X-User-Id");
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException("Missing X-User-Id header");
        }
        return UUID.fromString(raw.trim());
    }
}
