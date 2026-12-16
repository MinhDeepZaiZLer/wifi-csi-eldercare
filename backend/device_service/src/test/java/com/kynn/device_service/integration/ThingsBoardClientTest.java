package com.kynn.device_service.integration;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ThingsBoardClientTest {

    @Test
    void getDeviceActiveUsesApiKeyAndReadsBooleanAttribute() throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        AtomicReference<String> authorization = new AtomicReference<>();
        AtomicReference<String> requestPath = new AtomicReference<>();
        server.createContext("/", exchange -> {
            authorization.set(exchange.getRequestHeaders().getFirst("X-Authorization"));
            requestPath.set(exchange.getRequestURI().toString());
            byte[] body = "[{\"key\":\"active\",\"value\":true}]".getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();

        try {
            UUID deviceId = UUID.randomUUID();
            ThingsBoardClient client = new ThingsBoardClient(
                    "http://127.0.0.1:" + server.getAddress().getPort(),
                    "",
                    "test-api-key");

            assertTrue(client.getDeviceActive(deviceId).orElse(false));
            assertEquals("ApiKey test-api-key", authorization.get());
            assertEquals(
                    "/api/plugins/telemetry/DEVICE/" + deviceId
                            + "/values/attributes/SERVER_SCOPE?keys=active",
                    requestPath.get());
        } finally {
            server.stop(0);
        }
    }
}
