package com.kynn.device_service.exception;

import java.time.Instant;

/**
 * Cau truc loi JSON thong nhat cho toan bo API.
 */
public record ErrorResponse(
        Instant timestamp,
        int status,
        String error,
        String message,
        String path
) {
}
