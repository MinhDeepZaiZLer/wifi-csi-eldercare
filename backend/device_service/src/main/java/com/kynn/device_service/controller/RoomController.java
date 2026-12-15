package com.kynn.device_service.controller;

import com.kynn.device_service.dto.RoomDeviceResponse;
import com.kynn.device_service.service.DeviceService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/rooms")
public class RoomController {

    private final DeviceService deviceService;

    public RoomController(DeviceService deviceService) {
        this.deviceService = deviceService;
    }

    /** Danh sach thiet bi dang duoc gan vao phong (dua tren assignment dang hieu luc). */
    @GetMapping("/{roomId}/devices")
    public List<RoomDeviceResponse> getDevicesInRoom(@PathVariable UUID roomId) {
        return deviceService.getRoomDevices(roomId);
    }
}
