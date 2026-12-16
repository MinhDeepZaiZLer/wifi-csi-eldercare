package com.kynn.care_service.controller;

import com.kynn.care_service.dto.request.ThingsBoardConfirmationRequest;
import com.kynn.care_service.dto.response.CaregiverInfoResponse;
import com.kynn.care_service.dto.response.ElderlyContextResponse;
import com.kynn.care_service.dto.response.ElderlyResponse;
import com.kynn.care_service.dto.response.HomeResponse;
import com.kynn.care_service.dto.response.MedicationLogResponse;
import com.kynn.care_service.dto.response.RoomContextResponse;
import com.kynn.care_service.dto.response.RoomResponse;
import com.kynn.care_service.entity.Home;
import com.kynn.care_service.entity.Room;
import com.kynn.care_service.service.CareRelationshipService;
import com.kynn.care_service.service.ElderlyService;
import com.kynn.care_service.service.HomeService;
import com.kynn.care_service.service.MedicationService;
import com.kynn.care_service.service.RoomService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.List;
import java.util.UUID;

/** API nội bộ cho service khác gọi (không đi qua gateway). */
@RestController
@RequestMapping("/internal")
@RequiredArgsConstructor
public class InternalController {

    private final ElderlyService elderlyService;
    private final HomeService homeService;
    private final RoomService roomService;
    private final CareRelationshipService careRelationshipService;
    private final MedicationService medicationService;

    @Value("${app.integration.webhook-secret:}")
    private String webhookSecret;

    @GetMapping("/elderly/{elderlyId}")
    public ElderlyContextResponse elderlyContext(@PathVariable UUID elderlyId) {
        ElderlyResponse elderly = elderlyService.get(elderlyId);
        HomeResponse home = homeService.getByElderlyOrNull(elderlyId);
        List<RoomResponse> rooms = home == null ? List.of() : roomService.listByHome(home.id());
        return new ElderlyContextResponse(elderly, home, rooms);
    }

    @GetMapping("/rooms/{roomId}/context")
    public RoomContextResponse roomContext(@PathVariable UUID roomId) {
        Room room = roomService.getEntity(roomId);
        Home home = homeService.getEntity(room.getHomeId());
        ElderlyResponse elderly = elderlyService.get(home.getElderlyId());
        return new RoomContextResponse(RoomResponse.from(room), HomeResponse.from(home), elderly);
    }

    @GetMapping("/elderly/{elderlyId}/caregivers")
    public List<CaregiverInfoResponse> caregivers(@PathVariable UUID elderlyId) {
        return careRelationshipService.listCaregiverInfo(elderlyId);
    }

    /** Webhook từ ThingsBoard Rule Engine - idempotent. */
    @PostMapping("/integrations/thingsboard/medication-confirmations")
    public MedicationLogResponse thingsboardConfirmation(
            @RequestHeader(value = "X-Webhook-Secret", required = false) String providedSecret,
            @RequestBody ThingsBoardConfirmationRequest request) {
        verifyWebhookSecret(providedSecret);
        return medicationService.handleConfirmation(request);
    }

    private void verifyWebhookSecret(String providedSecret) {
        if (webhookSecret == null
                || webhookSecret.isBlank()
                || providedSecret == null
                || !MessageDigest.isEqual(
                        webhookSecret.getBytes(StandardCharsets.UTF_8),
                        providedSecret.getBytes(StandardCharsets.UTF_8))) {
            throw new ResponseStatusException(
                    HttpStatus.UNAUTHORIZED, "Invalid webhook secret or server secret is not configured");
        }
    }
}
