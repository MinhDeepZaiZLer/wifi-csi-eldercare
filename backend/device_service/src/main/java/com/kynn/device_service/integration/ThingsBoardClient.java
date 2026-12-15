package com.kynn.device_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/**
 * Client goi ThingsBoard REST API.
 * Moi phuong thuc deu bat exception, log warning va tra ve gia tri an toan
 * de KHONG lam sap device_service khi ThingsBoard khong kha dung.
 */
@Component
public class ThingsBoardClient {

    private static final Logger log = LoggerFactory.getLogger(ThingsBoardClient.class);

    private final RestClient restClient;

    public ThingsBoardClient(
            @Value("${thingsboard.base-url}") String baseUrl,
            @Value("${thingsboard.jwt-token:}") String jwtToken) {
        RestClient.Builder builder = RestClient.builder().baseUrl(baseUrl);
        if (jwtToken != null && !jwtToken.isBlank()) {
            // Gia tri co the da co san "Bearer ", neu chua thi them vao header Authorization.
            String token = jwtToken.startsWith("Bearer ") ? jwtToken : "Bearer " + jwtToken;
            builder.defaultHeader(HttpHeaders.AUTHORIZATION, token);
        }
        this.restClient = builder.build();
    }

    /** Lay thong tin thiet bi theo id ThingsBoard. */
    public Optional<TbDevice> getDevice(UUID tbDeviceId) {
        try {
            TbDevice device = restClient.get()
                    .uri("/api/device/{id}", tbDeviceId)
                    .retrieve()
                    .body(TbDevice.class);
            return Optional.ofNullable(device);
        } catch (Exception e) {
            log.warn("Khong lay duoc thiet bi ThingsBoard {}: {}", tbDeviceId, e.getMessage());
            return Optional.empty();
        }
    }

    /** Tao thiet bi moi tren ThingsBoard. */
    public Optional<TbDevice> createDevice(String name, String type) {
        try {
            TbDevice device = restClient.post()
                    .uri("/api/device")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("name", name, "type", type))
                    .retrieve()
                    .body(TbDevice.class);
            return Optional.ofNullable(device);
        } catch (Exception e) {
            log.warn("Khong tao duoc thiet bi ThingsBoard '{}': {}", name, e.getMessage());
            return Optional.empty();
        }
    }

    /** Lay credentials (access token) cua thiet bi tren ThingsBoard. */
    public Optional<TbCredentials> getDeviceCredentials(UUID tbDeviceId) {
        try {
            TbCredentials credentials = restClient.get()
                    .uri("/api/device/{tbDeviceId}/credentials", tbDeviceId)
                    .retrieve()
                    .body(TbCredentials.class);
            return Optional.ofNullable(credentials);
        } catch (Exception e) {
            log.warn("Khong lay duoc credentials ThingsBoard cho {}: {}", tbDeviceId, e.getMessage());
            return Optional.empty();
        }
    }

    /** Xoa thiet bi tren ThingsBoard. */
    public boolean deleteDevice(UUID tbDeviceId) {
        try {
            restClient.delete()
                    .uri("/api/device/{id}", tbDeviceId)
                    .retrieve()
                    .toBodilessEntity();
            return true;
        } catch (Exception e) {
            log.warn("Khong xoa duoc thiet bi ThingsBoard {}: {}", tbDeviceId, e.getMessage());
            return false;
        }
    }
}
