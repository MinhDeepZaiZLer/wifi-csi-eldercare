package com.kynn.care_service.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Body tạo nhà cho người cao tuổi. */
public record HomeRequest(
        @NotBlank(message = "name is required")
        @Size(max = 255)
        String name,

        @Size(max = 500)
        String address,

        String description
) {
}
