package com.kynn.care_service.controller;

import com.kynn.care_service.dto.request.ConfirmMedicationRequest;
import com.kynn.care_service.dto.request.MedicationScheduleRequest;
import com.kynn.care_service.dto.request.MedicationScheduleUpdateRequest;
import com.kynn.care_service.dto.response.MedicationLogResponse;
import com.kynn.care_service.dto.response.MedicationScheduleResponse;
import com.kynn.care_service.dto.response.SyncResultResponse;
import com.kynn.care_service.service.MedicationSchedulerService;
import com.kynn.care_service.service.MedicationService;
import com.kynn.care_service.service.MedicationSyncService;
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
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/** API public cho lịch uống thuốc, log và đồng bộ thiết bị. */
@RestController
@RequestMapping("/api/v1")
@RequiredArgsConstructor
public class MedicationController {

    private final MedicationService medicationService;
    private final MedicationSyncService medicationSyncService;
    private final MedicationSchedulerService medicationSchedulerService;

    @PostMapping("/elderly/{id}/medication-schedules")
    @ResponseStatus(HttpStatus.CREATED)
    public MedicationScheduleResponse create(@PathVariable UUID id,
                                             @Valid @RequestBody MedicationScheduleRequest request) {
        return medicationService.create(id, request);
    }

    @GetMapping("/elderly/{id}/medication-schedules")
    public List<MedicationScheduleResponse> list(@PathVariable UUID id) {
        return medicationService.listByElderly(id);
    }

    @GetMapping("/medication-schedules/{id}")
    public MedicationScheduleResponse get(@PathVariable UUID id) {
        return medicationService.get(id);
    }

    @PutMapping("/medication-schedules/{id}")
    public MedicationScheduleResponse update(@PathVariable UUID id,
                                             @Valid @RequestBody MedicationScheduleUpdateRequest request) {
        return medicationService.update(id, request);
    }

    @DeleteMapping("/medication-schedules/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable UUID id) {
        medicationService.delete(id);
    }

    @PostMapping("/medication-schedules/{id}/sync")
    public SyncResultResponse sync(@PathVariable UUID id) {
        return medicationSyncService.syncSchedule(id);
    }

    @PostMapping("/elderly/{id}/medication-schedules/sync")
    public List<SyncResultResponse> syncAllForElderly(@PathVariable UUID id) {
        return medicationSyncService.syncSchedulesForElderly(id);
    }

    @PostMapping("/medication-logs/{id}/confirm")
    public MedicationLogResponse confirm(@PathVariable UUID id,
                                         @RequestBody(required = false) ConfirmMedicationRequest request) {
        return medicationService.confirm(id, request);
    }

    @PostMapping("/medication-logs/{id}/skip")
    public MedicationLogResponse skip(@PathVariable UUID id,
                                      @RequestBody(required = false) ConfirmMedicationRequest request) {
        return medicationService.skip(id, request);
    }

    @GetMapping("/elderly/{id}/medication-logs")
    public List<MedicationLogResponse> listLogsByElderly(
            @PathVariable UUID id,
            @RequestParam(required = false) String status) {
        return medicationService.listLogsByElderly(id, status);
    }

    @GetMapping("/medication-schedules/{id}/logs")
    public List<MedicationLogResponse> listLogsBySchedule(@PathVariable UUID id) {
        return medicationService.listLogsBySchedule(id);
    }

    @PostMapping("/elderly/{id}/medication-reminders/trigger-check")
    public List<MedicationLogResponse> triggerReminderCheck(@PathVariable UUID id) {
        return medicationSchedulerService.triggerCheckForElderly(id);
    }
}
