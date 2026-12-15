package com.kynn.care_service.common;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * Đọc thông tin user hiện tại do API Gateway inject qua header.
 * care_service KHÔNG tự xác thực JWT, chỉ đọc header.
 */
@Component
public class UserContext {

    private static final String HEADER_USER_ID = "X-User-Id";
    private static final String HEADER_USER_EMAIL = "X-User-Email";
    private static final String HEADER_USER_ROLES = "X-User-Roles";

    private final HttpServletRequest request;

    public UserContext(HttpServletRequest request) {
        this.request = request;
    }

    /** Id user hiện tại (null nếu không có header / sai định dạng). */
    public UUID getUserId() {
        String raw = request.getHeader(HEADER_USER_ID);
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return UUID.fromString(raw.trim());
        } catch (IllegalArgumentException ex) {
            return null;
        }
    }

    public String getEmail() {
        return request.getHeader(HEADER_USER_EMAIL);
    }

    public String getRoles() {
        return request.getHeader(HEADER_USER_ROLES);
    }
}
