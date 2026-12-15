package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.ConflictException;
import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.request.RoomRequest;
import com.kynn.care_service.dto.response.RoomResponse;
import com.kynn.care_service.entity.Room;
import com.kynn.care_service.repository.HomeRepository;
import com.kynn.care_service.repository.RoomRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class RoomService {

    private final RoomRepository roomRepository;
    private final HomeRepository homeRepository;

    @Transactional
    public RoomResponse create(UUID homeId, RoomRequest request) {
        homeRepository.findById(homeId)
                .orElseThrow(() -> new NotFoundException("Home not found: " + homeId));
        if (roomRepository.existsByHomeIdAndName(homeId, request.name())) {
            throw new ConflictException("Room name already exists in home: " + request.name());
        }
        Room room = Room.builder()
                .homeId(homeId)
                .name(request.name())
                .description(request.description())
                .build();
        return RoomResponse.from(roomRepository.save(room));
    }

    @Transactional(readOnly = true)
    public List<RoomResponse> listByHome(UUID homeId) {
        homeRepository.findById(homeId)
                .orElseThrow(() -> new NotFoundException("Home not found: " + homeId));
        return roomRepository.findByHomeId(homeId).stream().map(RoomResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public Room getEntity(UUID roomId) {
        return roomRepository.findById(roomId)
                .orElseThrow(() -> new NotFoundException("Room not found: " + roomId));
    }

    @Transactional
    public RoomResponse update(UUID roomId, RoomRequest request) {
        Room room = getEntity(roomId);
        room.setName(request.name());
        room.setDescription(request.description());
        return RoomResponse.from(roomRepository.save(room));
    }

    @Transactional
    public void delete(UUID roomId) {
        Room room = getEntity(roomId);
        roomRepository.delete(room);
    }
}
