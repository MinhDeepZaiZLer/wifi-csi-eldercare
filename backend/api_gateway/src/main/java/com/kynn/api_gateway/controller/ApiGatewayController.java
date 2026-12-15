package com.kynn.api_gateway.controller;


import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class ApiGatewayController {

  @GetMapping("test-gateway")
  public String testGateway() {
    return "Gateway service is running!";
  }


}
