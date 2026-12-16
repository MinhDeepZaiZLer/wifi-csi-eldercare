package com.kynn.care_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.UUID;

/**
 * Client gọi ThingsBoard REST API (chiều backend -> ThingsBoard/ESP32).
 * Không làm sập service khi ThingsBoard không khả dụng.
 */
@Component
public class ThingsBoardClient {

    private static final Logger log = LoggerFactory.getLogger(ThingsBoardClient.class);
    private static final String BEARER_PREFIX = "Bearer ";

    private final RestClient restClient;
    private final String devicesAccessToken;
    private final String apiKey;

    public ThingsBoardClient(
            @Value("${thingsboard.base-url}") String baseUrl,
            @Value("${thingsboard.jwt-token:}") String jwtToken,
            @Value("${thingsboard.devices-access-token:}") String devicesAccessToken,
            @Value("${thingsboard.api-key:}") String apiKey) {
        this.devicesAccessToken = devicesAccessToken;
        this.apiKey = apiKey;

        // ThingsBoard dùng URL tuyệt đối (không qua Eureka) nên KHÔNG dùng load-balanced builder.
        RestClient.Builder builder = RestClient.builder().baseUrl(baseUrl);
        if (apiKey != null && !apiKey.isBlank()) {
            String key = apiKey.trim();
            if (!key.regionMatches(true, 0, "ApiKey ", 0, 7)) {
                key = "ApiKey " + key;
            }
            builder.defaultHeader("X-Authorization", key);
        } else {
            String authorization = normalizeBearer(jwtToken);
            if (authorization != null) {
                builder.defaultHeader(HttpHeaders.AUTHORIZATION, authorization);
            }
        }
        this.restClient = builder.build();
    }

    /**
     * Gửi one-way RPC tới thiết bị.
     *
     * @return true nếu gửi thành công, false nếu lỗi (đã log warning).
     */
    public boolean sendOneWayRpc(UUID thingsboardDeviceId, String method, Object params) {
        if (thingsboardDeviceId == null) {
            log.warn("Bỏ qua oneway RPC: thingsboardDeviceId null (method={})", method);
            return false;
        }
        try {
            Map<String, Object> body = Map.of("method", method, "params", params);
            restClient.post()
                    .uri("/api/rpc/oneway/{deviceId}", thingsboardDeviceId)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .toBodilessEntity();
            return true;
        } catch (Exception ex) {
            log.warn("Gửi oneway RPC tới ThingsBoard thất bại (deviceId={}, method={}): {}",
                    thingsboardDeviceId, method, ex.getMessage());
            return false;
        }
    }

    private String normalizeBearer(String token) {
        if (token == null || token.isBlank()) {
            return null;
        }
        String trimmed = token.trim();
        return trimmed.startsWith(BEARER_PREFIX) ? trimmed : BEARER_PREFIX + trimmed;
    }

    public String getDevicesAccessToken() {
        return devicesAccessToken;
    }

    public String getApiKey() {
        return apiKey;
    }
}
