package com.kynn.device_service.config;

import org.springframework.cloud.client.loadbalancer.LoadBalanced;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.client.RestClient;

/**
 * Cac bean dung chung.
 * RestClient.Builder co @LoadBalanced de san sang goi cac service khac qua Eureka
 * (hien tai chua dung nhung khai bao san). ThingsBoardClient dung RestClient.builder()
 * truc tiep vi base-url la URL ben ngoai, khong di qua load balancer.
 */
@Configuration
public class RestClientConfig {

    @Bean
    @LoadBalanced
    public RestClient.Builder loadBalancedRestClientBuilder() {
        return RestClient.builder();
    }
}
