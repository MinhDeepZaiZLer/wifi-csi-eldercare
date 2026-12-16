idf_component_register(
    SRCS "app_main.c" "reminder_led.c" "med_store.c" "med_scheduler.c"
         "../../common/tb_client.c"
    INCLUDE_DIRS "." "../../common" "../../common/include"
    REQUIRES esp_wifi esp_netif esp_event mqtt json nvs_flash freertos driver
)
