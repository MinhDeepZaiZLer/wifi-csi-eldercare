package com.kynn.care_service.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

/** Body tạo/cập nhật hồ sơ người cao tuổi. */
public record ElderlyRequest(
        @NotBlank(message = "fullName is required")
        @Size(max = 255)
        String fullName,

        LocalDate dateOfBirth,

        @Size(max = 20)
        String gender,

        @Size(max = 30)
        String phone,

        String notes
) {
}
