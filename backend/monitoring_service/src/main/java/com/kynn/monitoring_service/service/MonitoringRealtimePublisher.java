package com.kynn.monitoring_service.service;

import com.kynn.monitoring_service.dto.response.DeviceStateResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.IOException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Slf4j
@Component
public class MonitoringRealtimePublisher {

    private final ConcurrentHashMap<UUID, Set<SseEmitter>> emittersByElderly = new ConcurrentHashMap<>();

    public SseEmitter subscribe(UUID elderlyId, List<DeviceStateResponse> states) {
        SseEmitter emitter = new SseEmitter(0L);
        Set<SseEmitter> emitters = emittersByElderly.computeIfAbsent(
                elderlyId, ignored -> ConcurrentHashMap.newKeySet());
        emitters.add(emitter);
        emitter.onCompletion(() -> remove(emitter, elderlyId, emitters));
        emitter.onTimeout(() -> remove(emitter, elderlyId, emitters));
        emitter.onError(error -> remove(emitter, elderlyId, emitters));
        if (!send(emitter, "snapshot", new MonitoringSnapshot("SNAPSHOT", states))) {
            remove(emitter, elderlyId, emitters);
        }
        return emitter;
    }

    public void publish(UUID elderlyId, Object update) {
        Set<SseEmitter> emitters = emittersByElderly.get(elderlyId);
        if (emitters == null) {
            return;
        }
        for (SseEmitter emitter : emitters) {
            if (!send(emitter, "update", update)) {
                remove(emitter, elderlyId, emitters);
            }
        }
    }

    @Scheduled(fixedRateString = "${app.monitoring.sse-heartbeat-interval-ms:20000}")
    public void sendKeepalives() {
        emittersByElderly.forEach((elderlyId, emitters) -> {
            for (SseEmitter emitter : emitters) {
                try {
                    emitter.send(SseEmitter.event().comment("keep-alive"));
                } catch (IOException | IllegalStateException ex) {
                    log.debug("Removing closed monitoring SSE connection for elderlyId={}: {}",
                            elderlyId, ex.getMessage());
                    remove(emitter, elderlyId, emitters);
                }
            }
        });
    }

    private boolean send(SseEmitter emitter, String eventName, Object data) {
        try {
            emitter.send(SseEmitter.event().name(eventName).data(data));
            return true;
        } catch (IOException | IllegalStateException ex) {
            log.debug("Removing closed monitoring SSE connection: {}", ex.getMessage());
            emitter.completeWithError(ex);
            return false;
        }
    }

    private void remove(SseEmitter emitter, UUID elderlyId, Set<SseEmitter> emitters) {
        emitters.remove(emitter);
        if (emitters.isEmpty()) {
            emittersByElderly.remove(elderlyId, emitters);
        }
    }

    public record MonitoringSnapshot(String type, List<DeviceStateResponse> states) {}
}
