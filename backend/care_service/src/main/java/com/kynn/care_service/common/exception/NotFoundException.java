package com.kynn.care_service.common.exception;

/** Ném khi không tìm thấy tài nguyên -> HTTP 404. */
public class NotFoundException extends RuntimeException {
    public NotFoundException(String message) {
        super(message);
    }
}
