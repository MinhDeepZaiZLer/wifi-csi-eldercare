package com.kynn.care_service.service;

import com.kynn.care_service.common.exception.ConflictException;
import com.kynn.care_service.common.exception.NotFoundException;
import com.kynn.care_service.dto.request.HomeRequest;
import com.kynn.care_service.dto.response.HomeResponse;
import com.kynn.care_service.dto.response.RoomResponse;
import com.kynn.care_service.entity.Home;
import com.kynn.care_service.repository.ElderlyProfileRepository;
import com.kynn.care_service.repository.HomeRepository;
import com.kynn.care_service.repository.RoomRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class HomeService {

    private final HomeRepository homeRepository;
    private final RoomRepository roomRepository;
    private final ElderlyProfileRepository elderlyProfileRepository;

    @Transactional
    public HomeResponse createForElderly(UUID elderlyId, HomeRequest request) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        // 1 người già chỉ có 1 nhà
        if (homeRepository.existsByElderlyId(elderlyId)) {
            throw new ConflictException("Home already exists for elderly: " + elderlyId);
        }
        Home home = Home.builder()
                .elderlyId(elderlyId)
                .name(request.name())
                .address(request.address())
                .description(request.description())
                .build();
        return HomeResponse.from(homeRepository.save(home));
    }

    @Transactional(readOnly = true)
    public HomeResponse getByElderly(UUID elderlyId) {
        elderlyProfileRepository.findById(elderlyId)
                .orElseThrow(() -> new NotFoundException("Elderly profile not found: " + elderlyId));
        return homeRepository.findByElderlyId(elderlyId)
                .map(HomeResponse::from)
                .orElseThrow(() -> new NotFoundException("Home not found for elderly: " + elderlyId));
    }

    /** Trả về null nếu người già chưa có nhà (dùng cho API nội bộ). */
    @Transactional(readOnly = true)
    public HomeResponse getByElderlyOrNull(UUID elderlyId) {
        return homeRepository.findByElderlyId(elderlyId).map(HomeResponse::from).orElse(null);
    }

    @Transactional(readOnly = true)
    public Home getEntity(UUID homeId) {
        return homeRepository.findById(homeId)
                .orElseThrow(() -> new NotFoundException("Home not found: " + homeId));
    }

    @Transactional(readOnly = true)
    public List<RoomResponse> listRoomsByElderly(UUID elderlyId) {
        return homeRepository.findByElderlyId(elderlyId)
                .map(home -> roomRepository.findByHomeId(home.getId()).stream().map(RoomResponse::from).toList())
                .orElse(List.of());
    }
}
