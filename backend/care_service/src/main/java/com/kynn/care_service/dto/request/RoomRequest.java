package com.kynn.care_service.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Body tạo/cập nhật phòng. */
public record RoomRequest(
        @NotBlank(message = "name is required")
        @Size(max = 255)
        String name,

        String description
) {
}
