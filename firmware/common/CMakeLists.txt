idf_component_register(
    SRCS "csi_ring.c" "csi_features.c" "infer.cpp" "tb_client.c"
    INCLUDE_DIRS "include"
    EMBED_FILES "model_wifall.tflite"
    REQUIRES esp_wifi esp_ringbuf mqtt json mbedtls esp_timer esp-tflite-micro heap cxx
)
