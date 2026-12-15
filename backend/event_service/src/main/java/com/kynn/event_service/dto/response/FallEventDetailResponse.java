package com.kynn.event_service.dto.response;

import com.kynn.event_service.entity.FallEventTransition;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record FallEventDetailResponse(
        FallEventResponse event,
        List<TransitionDto> transitions
) {
    public record TransitionDto(
            UUID id,
            String fromStatus,
            String toStatus,
            UUID changedBy,
            Instant changedAt,
            String note
    ) {
        public static TransitionDto from(FallEventTransition t) {
            return new TransitionDto(t.getId(), t.getFromStatus(), t.getToStatus(), t.getChangedBy(), t.getChangedAt(), t.getNote());
        }
    }
}
