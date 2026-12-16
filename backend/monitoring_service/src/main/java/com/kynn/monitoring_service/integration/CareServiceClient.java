package com.kynn.monitoring_service.integration;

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

    public ElderlyContextDto getElderlyContext(UUID elderlyId) {
        try {
            return restClient.get()
                    .uri("/internal/elderly/{elderlyId}", elderlyId)
                    .retrieve()
                    .body(ElderlyContextDto.class);
        } catch (Exception ex) {
            log.warn("Failed to fetch elderly context for elderlyId={}: {}", elderlyId, ex.getMessage());
            return null;
        }
    }

    public RoomContextDto getRoomContext(UUID roomId) {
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

    public List<CaregiverDto> getCaregivers(UUID elderlyId) {
        List<CaregiverDto> caregivers = restClient.get()
                .uri("/internal/elderly/{elderlyId}/caregivers", elderlyId)
                .retrieve()
                .body(new ParameterizedTypeReference<>() {});
        return caregivers != null ? caregivers : List.of();
    }

    public record RoomDto(UUID id, UUID homeId, String name) {}
    public record ElderlyContextDto(Object elderly, Object home, List<RoomDto> rooms) {}
    public record ElderlyDto(UUID id, String fullName) {}
    public record RoomContextDto(RoomDto room, Object home, ElderlyDto elderly) {}
    public record CaregiverDto(UUID userId, String relationshipType, String permission) {}
}
