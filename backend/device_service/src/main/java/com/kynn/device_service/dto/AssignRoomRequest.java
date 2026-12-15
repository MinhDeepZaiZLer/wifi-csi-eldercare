package com.kynn.device_service.dto;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

/**
 * Request gan thiet bi vao phong.
 */
public record AssignRoomRequest(

        @NotNull(message = "roomId khong duoc de trong")
        UUID roomId
) {
}
