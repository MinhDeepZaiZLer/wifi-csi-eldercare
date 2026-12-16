package com.kynn.monitoring_service.controller;

import com.kynn.monitoring_service.common.exception.UnauthorizedException;
import com.kynn.monitoring_service.dto.request.ThingsBoardDeviceStatusRequest;
import com.kynn.monitoring_service.dto.request.ThingsBoardTelemetryRequest;
import com.kynn.monitoring_service.dto.response.WebhookAckResponse;
import com.kynn.monitoring_service.service.MonitoringIngestionService;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

@RestController
@RequestMapping("/internal/integrations/thingsboard")
public class InternalIntegrationController {

    private final MonitoringIngestionService ingestionService;
    private final String webhookSecret;

    public InternalIntegrationController(
            MonitoringIngestionService ingestionService,
            @Value("${app.integration.webhook-secret:}") String webhookSecret) {
        this.ingestionService = ingestionService;
        this.webhookSecret = webhookSecret;
    }

    @PostMapping("/telemetry")
    public WebhookAckResponse telemetry(
            @RequestHeader(value = "X-Webhook-Secret", required = false) String providedSecret,
            @Valid @RequestBody ThingsBoardTelemetryRequest request) {
        verifySecret(providedSecret);
        return ingestionService.ingestTelemetry(request);
    }

    @PostMapping("/device-status")
    public WebhookAckResponse deviceStatus(
            @RequestHeader(value = "X-Webhook-Secret", required = false) String providedSecret,
            @Valid @RequestBody ThingsBoardDeviceStatusRequest request) {
        verifySecret(providedSecret);
        return ingestionService.ingestDeviceStatus(request);
    }

    private void verifySecret(String providedSecret) {
        if (webhookSecret == null
                || webhookSecret.isBlank()
                || providedSecret == null
                || !MessageDigest.isEqual(
                        webhookSecret.getBytes(StandardCharsets.UTF_8),
                        providedSecret.getBytes(StandardCharsets.UTF_8))) {
            throw new UnauthorizedException("Invalid webhook secret or server secret is not configured");
        }
    }
}
