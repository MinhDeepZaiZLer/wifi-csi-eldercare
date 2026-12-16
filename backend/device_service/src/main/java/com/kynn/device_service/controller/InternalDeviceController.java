package com.kynn.device_service.controller;

import com.kynn.device_service.dto.DeviceAssignmentResponse;
import com.kynn.device_service.dto.DeviceResponse;
import com.kynn.device_service.dto.RoomDeviceResponse;
import com.kynn.device_service.service.DeviceService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * API noi bo (prefix /internal), khong qua API Gateway, danh cho cac service khac goi.
 */
@RestController
@RequestMapping("/internal")
public class InternalDeviceController {

    private final DeviceService deviceService;

    public InternalDeviceController(DeviceService deviceService) {
        this.deviceService = deviceService;
    }

    /** Tra ve thiet bi theo thingsboardDeviceId (404 neu khong co). */
    @GetMapping("/devices/by-thingsboard/{thingsboardDeviceId}")
    public DeviceResponse getByThingsboardId(@PathVariable UUID thingsboardDeviceId) {
        return deviceService.getDeviceByThingsboardId(thingsboardDeviceId);
    }

    @GetMapping("/devices/by-hardware/{hardwareId}")
    public DeviceResponse getByHardwareId(@PathVariable String hardwareId) {
        return deviceService.getDeviceByHardwareId(hardwareId);
    }

    /** Danh sach thiet bi trong phong (Care Service dung de dong bo lich thuoc). */
    @GetMapping("/rooms/{roomId}/devices")
    public List<RoomDeviceResponse> getRoomDevices(@PathVariable UUID roomId) {
        return deviceService.getRoomDevices(roomId);
    }

    /** Phong hien tai ma thiet bi dang duoc gan (Event Service dung de map device -> room -> elderly). */
    @GetMapping("/devices/{deviceId}/current-room")
    public DeviceAssignmentResponse getCurrentRoom(@PathVariable UUID deviceId) {
        return deviceService.getCurrentAssignment(deviceId);
    }
}
