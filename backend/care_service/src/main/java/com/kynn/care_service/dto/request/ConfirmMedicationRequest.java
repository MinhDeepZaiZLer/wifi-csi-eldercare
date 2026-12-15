package com.kynn.care_service.dto.request;

/** Body xác nhận uống thuốc từ app (note tùy chọn). */
public record ConfirmMedicationRequest(
        String note
) {
}
