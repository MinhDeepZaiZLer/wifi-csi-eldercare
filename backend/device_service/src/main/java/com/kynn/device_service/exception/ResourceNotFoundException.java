package com.kynn.device_service.exception;

/**
 * Nem khi khong tim thay tai nguyen -> HTTP 404.
 */
public class ResourceNotFoundException extends RuntimeException {

    public ResourceNotFoundException(String message) {
        super(message);
    }
}
