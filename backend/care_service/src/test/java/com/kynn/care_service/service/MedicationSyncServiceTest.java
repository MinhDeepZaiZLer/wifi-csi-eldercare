package com.kynn.care_service.service;

import com.kynn.care_service.entity.Home;
import com.kynn.care_service.entity.MedicationSchedule;
import com.kynn.care_service.entity.Room;
import com.kynn.care_service.integration.DeviceServiceClient;
import com.kynn.care_service.integration.MedicationHardwareChannel;
import com.kynn.care_service.repository.HomeRepository;
import com.kynn.care_service.repository.MedicationDeviceSyncRepository;
import com.kynn.care_service.repository.MedicationReminderRepository;
import com.kynn.care_service.repository.MedicationScheduleRepository;
import com.kynn.care_service.repository.RoomRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MedicationSyncServiceTest {

    @Mock
    private MedicationScheduleRepository scheduleRepository;
    @Mock
    private MedicationReminderRepository reminderRepository;
    @Mock
    private MedicationDeviceSyncRepository deviceSyncRepository;
    @Mock
    private HomeRepository homeRepository;
    @Mock
    private RoomRepository roomRepository;
    @Mock
    private DeviceServiceClient deviceServiceClient;
    @Mock
    private MedicationHardwareChannel hardwareChannel;

    @InjectMocks
    private MedicationSyncService medicationSyncService;

    @Test
    void syncSchedule_sendsOnlyToActiveReminderDevices() {
        UUID scheduleId = UUID.randomUUID();
        UUID elderlyId = UUID.randomUUID();
        UUID homeId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        UUID csiDeviceId = UUID.randomUUID();
        UUID reminderDeviceId = UUID.randomUUID();
        MedicationSchedule schedule = schedule(scheduleId, elderlyId);
        when(scheduleRepository.findById(scheduleId)).thenReturn(Optional.of(schedule));
        when(hardwareChannel.isEnabled()).thenReturn(true);
        when(homeRepository.findByElderlyId(elderlyId))
                .thenReturn(Optional.of(Home.builder().id(homeId).build()));
        when(roomRepository.findByHomeId(homeId))
                .thenReturn(List.of(Room.builder().id(roomId).build()));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(List.of(
                new DeviceServiceClient.DeviceDto(
                        csiDeviceId, UUID.randomUUID(), "CSI-01", "ESP32_CSI", "CSI", "ACTIVE"),
                new DeviceServiceClient.DeviceDto(
                        reminderDeviceId, UUID.randomUUID(), "REM-01", "ESP32", "REMINDER", "ACTIVE"),
                new DeviceServiceClient.DeviceDto(
                        UUID.randomUUID(), UUID.randomUUID(), "REM-02", "ESP32", "REMINDER", "INACTIVE")));
        when(reminderRepository.findByScheduleId(scheduleId)).thenReturn(List.of());
        when(deviceSyncRepository.findByScheduleIdAndDeviceIdAndVersion(
                eq(scheduleId), eq(reminderDeviceId), eq(1))).thenReturn(Optional.empty());
        when(deviceSyncRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));
        when(hardwareChannel.dispatchSchedule(any(), any()))
                .thenReturn(new MedicationHardwareChannel.ChannelDispatchResult("SENT", null));

        var result = medicationSyncService.syncSchedule(scheduleId);

        assertEquals("SENT", result.status());
        assertEquals(1, result.devices().size());
        assertEquals(reminderDeviceId, result.devices().getFirst().deviceId());
        verify(hardwareChannel).dispatchSchedule(any(), any());
    }

    @Test
    void syncSchedule_doesNotFallbackToCsiWhenNoReminderDeviceExists() {
        UUID scheduleId = UUID.randomUUID();
        UUID elderlyId = UUID.randomUUID();
        UUID homeId = UUID.randomUUID();
        UUID roomId = UUID.randomUUID();
        MedicationSchedule schedule = schedule(scheduleId, elderlyId);
        when(scheduleRepository.findById(scheduleId)).thenReturn(Optional.of(schedule));
        when(hardwareChannel.isEnabled()).thenReturn(true);
        when(homeRepository.findByElderlyId(elderlyId))
                .thenReturn(Optional.of(Home.builder().id(homeId).build()));
        when(roomRepository.findByHomeId(homeId))
                .thenReturn(List.of(Room.builder().id(roomId).build()));
        when(deviceServiceClient.getDevicesByRoom(roomId)).thenReturn(List.of(
                new DeviceServiceClient.DeviceDto(
                        UUID.randomUUID(), UUID.randomUUID(), "CSI-01", "ESP32_CSI", "CSI", "ACTIVE")));
        when(reminderRepository.findByScheduleId(scheduleId)).thenReturn(List.of());

        var result = medicationSyncService.syncSchedule(scheduleId);

        assertEquals("PENDING", result.status());
        assertEquals(0, result.devices().size());
        verify(hardwareChannel, never()).dispatchSchedule(any(), any());
    }

    private MedicationSchedule schedule(UUID scheduleId, UUID elderlyId) {
        return MedicationSchedule.builder()
                .id(scheduleId)
                .elderlyId(elderlyId)
                .medicineName("Medicine")
                .startDate(LocalDate.now())
                .timezone("Asia/Ho_Chi_Minh")
                .status("ACTIVE")
                .version(1)
                .build();
    }
}
