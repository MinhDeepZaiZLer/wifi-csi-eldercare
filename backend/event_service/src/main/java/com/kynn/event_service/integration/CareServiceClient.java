package com.kynn.event_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.UUID;

@Component
public class CareServiceClient {

    private static final Logger log = LoggerFactory.getLogger(CareServiceClient.class);
    private final RestClient restClient;

    public CareServiceClient(RestClient.Builder builder) {
        this.restClient = builder.baseUrl("http://care-service").build();
    }

    public RoomContextDto getRoomContext(UUID roomId) {
        if (roomId == null) {
            return null;
        }
        try {
            return restClient.get()
                    .uri("/internal/rooms/{roomId}/context", roomId)
                    .retrieve()
                    .body(RoomContextDto.class);
        } catch (Exception ex) {
            log.warn("Failed to fetch room context for roomId={}: {}", roomId, ex.getMessage());
            return null;
        }
    }

    public List<CaregiverInfoDto> getCaregivers(UUID elderlyId) {
        try {
            List<CaregiverInfoDto> list = restClient.get()
                    .uri("/internal/elderly/{elderlyId}/caregivers", elderlyId)
                    .retrieve()
                    .body(new ParameterizedTypeReference<>() {});
            return list != null ? list : List.of();
        } catch (Exception ex) {
            log.warn("Failed to fetch caregivers for elderlyId={}: {}", elderlyId, ex.getMessage());
            return List.of();
        }
    }

    public record RoomDto(UUID id, UUID homeId, String name) {}
    public record HomeDto(UUID id, UUID elderlyId, String name) {}
    public record ElderlyDto(UUID id, String fullName) {}
    public record RoomContextDto(RoomDto room, HomeDto home, ElderlyDto elderly) {}
    public record CaregiverInfoDto(UUID userId, String relationshipType, String permission) {}
}
