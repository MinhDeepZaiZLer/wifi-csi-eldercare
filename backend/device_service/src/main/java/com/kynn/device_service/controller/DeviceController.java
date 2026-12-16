package com.kynn.device_service.controller;

import com.kynn.device_service.dto.AssignRoomRequest;
import com.kynn.device_service.dto.CreateDeviceRequest;
import com.kynn.device_service.dto.DeviceAssignmentResponse;
import com.kynn.device_service.dto.DeviceResponse;
import com.kynn.device_service.dto.ProvisionResponse;
import com.kynn.device_service.dto.UpdateDeviceRequest;
import com.kynn.device_service.entity.DeviceCategory;
import com.kynn.device_service.service.DeviceService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/devices")
public class DeviceController {

    private final DeviceService deviceService;

    public DeviceController(DeviceService deviceService) {
        this.deviceService = deviceService;
    }

    @PostMapping
    public ResponseEntity<DeviceResponse> create(@Valid @RequestBody CreateDeviceRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(deviceService.createDevice(request));
    }

    @GetMapping
    public List<DeviceResponse> list(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) DeviceCategory deviceCategory) {
        return deviceService.listDevices(status, deviceCategory);
    }

    @GetMapping("/{id}")
    public DeviceResponse getById(@PathVariable UUID id) {
        return deviceService.getDevice(id);
    }

    @PutMapping("/{id}")
    public DeviceResponse update(@PathVariable UUID id, @Valid @RequestBody UpdateDeviceRequest request) {
        return deviceService.updateDevice(id, request);
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(@PathVariable UUID id) {
        deviceService.deleteDevice(id);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{id}/assign-room")
    public DeviceAssignmentResponse assignRoom(@PathVariable UUID id, @Valid @RequestBody AssignRoomRequest request) {
        return deviceService.assignRoom(id, request.roomId());
    }

    @PostMapping("/{id}/unassign")
    public DeviceAssignmentResponse unassign(@PathVariable UUID id) {
        return deviceService.unassign(id);
    }

    @PostMapping("/{id}/provision-thingsboard")
    public ProvisionResponse provisionThingsBoard(@PathVariable UUID id) {
        return deviceService.provisionThingsBoard(id);
    }

    @GetMapping("/{id}/assignments")
    public List<DeviceAssignmentResponse> getAssignments(@PathVariable UUID id) {
        return deviceService.getAssignments(id);
    }
}
