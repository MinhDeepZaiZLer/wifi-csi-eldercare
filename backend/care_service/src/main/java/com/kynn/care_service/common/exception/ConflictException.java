package com.kynn.care_service.common.exception;

/** Ném khi vi phạm ràng buộc dữ liệu -> HTTP 409. */
public class ConflictException extends RuntimeException {
    public ConflictException(String message) {
        super(message);
    }
}
