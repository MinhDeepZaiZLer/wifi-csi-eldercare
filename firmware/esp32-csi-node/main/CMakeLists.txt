idf_component_register(
    SRCS "app_main.c" "wifi_setup.c" "csi_capture.c" "fall_gate.c"
         "room_profile.c" "infer_task.c" "uart_out.c" "tb_sim_task.c"
    INCLUDE_DIRS "."
    REQUIRES common esp_wifi esp_netif esp_event mqtt json nvs_flash freertos
             driver esp_timer esp_csi_gain_ctrl
)
