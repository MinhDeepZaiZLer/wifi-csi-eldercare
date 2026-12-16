package com.kynn.care_service.integration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.Arrays;
import java.util.List;
import java.util.UUID;

/** Client gọi device-service (qua Eureka load balancer) để lấy thiết bị theo phòng. */
@Component
public class DeviceServiceClient {

    private static final Logger log = LoggerFactory.getLogger(DeviceServiceClient.class);

    private final RestClient deviceServiceRestClient;

    public DeviceServiceClient(RestClient deviceServiceRestClient) {
        this.deviceServiceRestClient = deviceServiceRestClient;
    }

    /** Lấy danh sách thiết bị của 1 phòng; trả list rỗng nếu device-service không khả dụng. */
    public List<DeviceDto> getDevicesByRoom(UUID roomId) {
        try {
            DeviceDto[] devices = deviceServiceRestClient.get()
                    .uri("http://device-service/internal/rooms/{roomId}/devices", roomId)
                    .retrieve()
                    .body(DeviceDto[].class);
            return devices == null ? List.of() : Arrays.asList(devices);
        } catch (Exception ex) {
            log.warn("Không lấy được thiết bị của phòng {} từ device-service: {}", roomId, ex.getMessage());
            return List.of();
        }
    }

    /** Thiết bị rút gọn nhận từ device-service. */
    public record DeviceDto(
            UUID id,
            UUID thingsboardDeviceId,
            String hardwareId,
            String deviceType,
            String deviceCategory,
            String status) {
    }
}
