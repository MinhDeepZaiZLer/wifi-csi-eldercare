#include "csi_capture.h"

#include <stdio.h>
#include <string.h>

#include "csi_ring.h"
#include "csi_types.h"
#include "esp_csi_gain_ctrl.h"
#include "esp_log.h"
#include "esp_mac.h"
#include "esp_wifi.h"
#include "sdkconfig.h"
#include "uart_out.h"

#ifndef CONFIG_UART_CSV_ENABLE
#define CONFIG_UART_CSV_ENABLE 0
#endif

static const char *TAG = "csi-node";
static uint8_t s_sender_mac[6];

#if CONFIG_IDF_TARGET_ESP32S3 || CONFIG_IDF_TARGET_ESP32C3 || \
    CONFIG_IDF_TARGET_ESP32C5 || CONFIG_IDF_TARGET_ESP32C6 || CONFIG_IDF_TARGET_ESP32C61
#define GAIN_CONTROL 1
#else
#define GAIN_CONTROL 0
#endif

static bool parse_sender_mac(void)
{
    unsigned int octets[6];
    char trailing;
    if (sscanf(CONFIG_CSI_SENDER_MAC, "%2x:%2x:%2x:%2x:%2x:%2x%c",
               &octets[0], &octets[1], &octets[2], &octets[3], &octets[4],
               &octets[5], &trailing) != 6) {
        ESP_LOGE(TAG, "invalid CSI sender MAC: %s", CONFIG_CSI_SENDER_MAC);
        return false;
    }
    for (size_t i = 0; i < sizeof(octets) / sizeof(octets[0]); i++) {
        if (octets[i] > 0xff) {
            ESP_LOGE(TAG, "invalid CSI sender MAC: %s", CONFIG_CSI_SENDER_MAC);
            return false;
        }
        s_sender_mac[i] = (uint8_t)octets[i];
    }
    ESP_LOGI(TAG, "accepting CSI sender MAC=" MACSTR, MAC2STR(s_sender_mac));
    return true;
}

static void csi_rx_cb(void *ctx, wifi_csi_info_t *info)
{
    (void)ctx;

    static int raw_dbg;
    if (raw_dbg < 30) {
        if (info) {
            ESP_LOGI(TAG, "CSI CB mac=" MACSTR " len=%d buf=%p first=%d",
                     MAC2STR(info->mac), info->len, info->buf, info->first_word_invalid);
        } else {
            ESP_LOGI(TAG, "CSI CB info=NULL");
        }
        raw_dbg++;
    }

    if (!info || !info->buf || info->len == 0 || info->len > CSI_MAX_LEN || (info->len % 2)) {
        return;
    }

    static int dbg_count;
    if (dbg_count < 100) {
        ESP_LOGI(TAG, "CSI rx mac=" MACSTR " len=%d", MAC2STR(info->mac), info->len);
        dbg_count++;
    }

    if (memcmp(info->mac, s_sender_mac, sizeof(s_sender_mac)) != 0) {
        return;
    }

    static int sender_dbg;
    if (sender_dbg < 5) {
        ESP_LOGI(TAG, "CSI rx SENDER mac=" MACSTR " len=%d", MAC2STR(info->mac), info->len);
        sender_dbg++;
    }

    static int s_count;
    float gain_compensation = 1.0f;

#if GAIN_CONTROL
    static uint8_t agc_gain;
    static int8_t fft_gain;
    static uint8_t agc_baseline;
    static int8_t fft_baseline;
    esp_csi_gain_ctrl_get_rx_gain(&info->rx_ctrl, &agc_gain, &fft_gain);
    if (s_count < 100) {
        esp_csi_gain_ctrl_record_rx_gain(agc_gain, fft_gain);
    } else if (s_count == 100) {
        esp_csi_gain_ctrl_get_rx_gain_baseline(&agc_baseline, &fft_baseline);
        ESP_LOGI(TAG, "gain baseline agc=%u fft=%d", agc_baseline, fft_gain);
    }
    esp_csi_gain_ctrl_get_gain_compensation(&gain_compensation, agc_gain, fft_gain);
#endif
    (void)gain_compensation;

    csi_pkt_t pkt = {0};
    pkt.rx_ctrl = info->rx_ctrl;
    memcpy(pkt.mac, info->mac, sizeof(pkt.mac));
    pkt.len = info->len;
    pkt.first_word_invalid = info->first_word_invalid;
    pkt.gain = 1.0f;
    if (info->payload) {
        memcpy(&pkt.seq, info->payload + 15, sizeof(pkt.seq));
    }
    memcpy(pkt.buf, info->buf, info->len);

    if (!csi_ring_push(&pkt) && (s_count % 100) == 0) {
        ESP_LOGW(TAG, "CSI ring full; dropping packet");
    }

#if CONFIG_UART_CSV_ENABLE
    uart_csv_emit(&pkt);
#endif

    s_count++;
}

static void promiscuous_cb(void *buf, wifi_promiscuous_pkt_type_t type)
{
    static int logged;
    if (logged < 20 && buf) {
        const wifi_promiscuous_pkt_t *pkt = (const wifi_promiscuous_pkt_t *)buf;
        const uint8_t *src = pkt->payload + 10;
        ESP_LOGI(TAG, "PROMISC type=%d len=%d src=" MACSTR,
                 (int)type, (int)pkt->rx_ctrl.sig_len, MAC2STR(src));
        logged++;
    }
}

bool csi_capture_init(void)
{
    if (!parse_sender_mac()) {
        return false;
    }

    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous(true));
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous_rx_cb(promiscuous_cb));

    wifi_promiscuous_filter_t filter = {.filter_mask = WIFI_PROMIS_FILTER_MASK_ALL};
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous_filter(&filter));

    wifi_csi_config_t csi_config = {
        .lltf_en = true,
        .htltf_en = false,
        .stbc_htltf2_en = false,
        .ltf_merge_en = false,
        .channel_filter_en = false,
        .manu_scale = false,
        .shift = false,
    };
    ESP_ERROR_CHECK(esp_wifi_set_csi_config(&csi_config));
    ESP_ERROR_CHECK(esp_wifi_set_csi_rx_cb(csi_rx_cb, NULL));
    ESP_ERROR_CHECK(esp_wifi_set_csi(true));
    return true;
}
