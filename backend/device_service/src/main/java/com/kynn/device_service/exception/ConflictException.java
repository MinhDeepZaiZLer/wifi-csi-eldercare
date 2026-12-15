package com.kynn.device_service.exception;

/**
 * Nem khi vi pham rang buoc du lieu / trung lap -> HTTP 409.
 */
public class ConflictException extends RuntimeException {

    public ConflictException(String message) {
        super(message);
    }
}
