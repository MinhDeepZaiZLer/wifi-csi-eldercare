package com.kynn.care_service.controller;

import com.kynn.care_service.dto.request.RoomRequest;
import com.kynn.care_service.dto.response.RoomResponse;
import com.kynn.care_service.service.RoomService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/** API public cho phòng. */
@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class HomeRoomController {

    private final RoomService roomService;

    @PostMapping("/homes/{homeId}/rooms")
    @ResponseStatus(HttpStatus.CREATED)
    public RoomResponse create(@PathVariable UUID homeId, @Valid @RequestBody RoomRequest request) {
        return roomService.create(homeId, request);
    }

    @GetMapping("/homes/{homeId}/rooms")
    public List<RoomResponse> list(@PathVariable UUID homeId) {
        return roomService.listByHome(homeId);
    }

    @PutMapping("/rooms/{id}")
    public RoomResponse update(@PathVariable UUID id, @Valid @RequestBody RoomRequest request) {
        return roomService.update(id, request);
    }

    @DeleteMapping("/rooms/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable UUID id) {
        roomService.delete(id);
    }
}
