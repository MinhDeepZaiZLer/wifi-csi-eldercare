package com.kynn.care_service.dto.response;

import com.kynn.care_service.entity.Room;

import java.time.Instant;
import java.util.UUID;

public record RoomResponse(
        UUID id,
        UUID homeId,
        String name,
        String description,
        Instant createdAt,
        Instant updatedAt
) {
    public static RoomResponse from(Room r) {
        return new RoomResponse(
                r.getId(), r.getHomeId(), r.getName(), r.getDescription(),
                r.getCreatedAt(), r.getUpdatedAt());
    }
}
