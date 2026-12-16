package com.kynn.monitoring_service.controller;

import com.kynn.monitoring_service.common.exception.UnauthorizedException;
import com.kynn.monitoring_service.dto.request.ThingsBoardTelemetryRequest;
import com.kynn.monitoring_service.service.MonitoringIngestionService;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;

class InternalIntegrationControllerTest {

    @Test
    void rejectsWebhookWhenServerSecretIsNotConfigured() {
        InternalIntegrationController controller =
                new InternalIntegrationController(mock(MonitoringIngestionService.class), "");

        assertThrows(UnauthorizedException.class, () -> controller.telemetry(
                null,
                new ThingsBoardTelemetryRequest("message-1", null, null, "HEARTBEAT", null, null)));
    }

    @Test
    void rejectsWebhookWhenProvidedSecretDoesNotMatch() {
        InternalIntegrationController controller =
                new InternalIntegrationController(mock(MonitoringIngestionService.class), "expected-secret");

        assertThrows(UnauthorizedException.class, () -> controller.telemetry(
                "wrong-secret",
                new ThingsBoardTelemetryRequest("message-1", null, null, "HEARTBEAT", null, null)));
    }
}
