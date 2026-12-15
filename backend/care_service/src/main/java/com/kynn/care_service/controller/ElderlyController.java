package com.kynn.care_service.controller;

import com.kynn.care_service.common.UserContext;
import com.kynn.care_service.dto.request.CareRelationshipRequest;
import com.kynn.care_service.dto.request.ElderlyRequest;
import com.kynn.care_service.dto.request.HomeRequest;
import com.kynn.care_service.dto.response.CareRelationshipResponse;
import com.kynn.care_service.dto.response.ElderlyResponse;
import com.kynn.care_service.dto.response.HomeResponse;
import com.kynn.care_service.dto.response.RoomResponse;
import com.kynn.care_service.service.CareRelationshipService;
import com.kynn.care_service.service.ElderlyService;
import com.kynn.care_service.service.HomeService;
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

/** API public cho hồ sơ người cao tuổi, quan hệ chăm sóc và nhà. */
@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class ElderlyController {

    private final ElderlyService elderlyService;
    private final CareRelationshipService careRelationshipService;
    private final HomeService homeService;
    private final UserContext userContext;

    @PostMapping("/elderly")
    @ResponseStatus(HttpStatus.CREATED)
    public ElderlyResponse create(@Valid @RequestBody ElderlyRequest request) {
        return elderlyService.create(request, userContext.getUserId());
    }

    @GetMapping("/elderly")
    public List<ElderlyResponse> list() {
        return elderlyService.list(userContext.getUserId());
    }

    @GetMapping("/elderly/{id}")
    public ElderlyResponse get(@PathVariable UUID id) {
        return elderlyService.get(id);
    }

    @PutMapping("/elderly/{id}")
    public ElderlyResponse update(@PathVariable UUID id, @Valid @RequestBody ElderlyRequest request) {
        return elderlyService.update(id, request);
    }

    @DeleteMapping("/elderly/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable UUID id) {
        elderlyService.delete(id);
    }

    @PostMapping("/elderly/{id}/care-relationships")
    @ResponseStatus(HttpStatus.CREATED)
    public CareRelationshipResponse addCareRelationship(@PathVariable UUID id,
                                                        @Valid @RequestBody CareRelationshipRequest request) {
        return careRelationshipService.add(id, request);
    }

    @GetMapping("/elderly/{id}/caregivers")
    public List<CareRelationshipResponse> caregivers(@PathVariable UUID id) {
        return careRelationshipService.listActiveByElderly(id);
    }

    @GetMapping("/me/elderly")
    public List<ElderlyResponse> myElderly() {
        return elderlyService.listForUser(userContext.getUserId());
    }

    @PostMapping("/elderly/{id}/home")
    @ResponseStatus(HttpStatus.CREATED)
    public HomeResponse createHome(@PathVariable UUID id, @Valid @RequestBody HomeRequest request) {
        return homeService.createForElderly(id, request);
    }

    @GetMapping("/elderly/{id}/home")
    public HomeResponse getHome(@PathVariable UUID id) {
        return homeService.getByElderly(id);
    }

    @GetMapping("/elderly/{id}/rooms")
    public List<RoomResponse> roomsByElderly(@PathVariable UUID id) {
        return homeService.listRoomsByElderly(id);
    }
}
