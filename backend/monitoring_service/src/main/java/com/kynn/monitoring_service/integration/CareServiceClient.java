package com.kynn.monitoring_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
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

    public record RoomDto(UUID id, UUID homeId, String name) {}
    public record ElderlyContextDto(Object elderly, Object home, List<RoomDto> rooms) {}
}
