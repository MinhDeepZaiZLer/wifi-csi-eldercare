package com.kynn.care_service.integration;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ThingsBoardClientTest {

    @Test
    void apiKeyTakesPrecedenceOverJwtWhenSendingRpc() throws IOException {
        AtomicReference<String> apiKeyHeader = new AtomicReference<>();
        AtomicReference<String> authorizationHeader = new AtomicReference<>();
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/api/rpc/oneway", exchange -> {
            apiKeyHeader.set(exchange.getRequestHeaders().getFirst("X-Authorization"));
            authorizationHeader.set(exchange.getRequestHeaders().getFirst("Authorization"));
            exchange.getRequestBody().readAllBytes();
            exchange.sendResponseHeaders(200, -1);
            exchange.close();
        });
        server.start();

        try {
            ThingsBoardClient client = new ThingsBoardClient(
                    "http://127.0.0.1:" + server.getAddress().getPort(),
                    "expired-jwt",
                    "",
                    "valid-api-key");

            assertTrue(client.sendOneWayRpc(
                    UUID.randomUUID(),
                    "setMedicationSchedule",
                    Map.of("scheduleId", "schedule-1")));
            assertEquals("ApiKey valid-api-key", apiKeyHeader.get());
            assertNull(authorizationHeader.get());
        } finally {
            server.stop(0);
        }
    }
}
