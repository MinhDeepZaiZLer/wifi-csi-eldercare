package com.kynn.monitoring_service;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

@SpringBootTest(properties = "app.monitoring.presence-scheduler-enabled=false")
class MonitoringServiceApplicationTests {

	@Test
	void contextLoads() {
	}

}
