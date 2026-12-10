#pragma once
#include <Arduino.h>

// Set a unique AP password (8+ chars) before deployment; do not ship this sample credential.
static constexpr char AP_SSID[] = "SmartCast-Hub";
static constexpr char AP_PASSWORD[] = "change-this-123";
static constexpr char MDNS_HOST[] = "smartcast";
static constexpr uint32_t STA_TIMEOUT_MS = 10000;
static constexpr uint8_t PIN_PLAY = 25;
static constexpr uint8_t PIN_VOL_UP = 26;
static constexpr uint8_t PIN_VOL_DOWN = 27;
static constexpr uint8_t PIN_TV_POWER = 14;
static constexpr uint8_t PIN_IR = 4;
static constexpr uint8_t PIN_OLED_SDA = 21;
static constexpr uint8_t PIN_OLED_SCL = 22;
static constexpr uint8_t PIN_LED = 2;
static constexpr bool ENABLE_OLED = false;
static constexpr bool ENABLE_IR = false;
static constexpr char DEFAULT_FLOOR[] = "Floor-1";
static constexpr char SERVICE_UUID[] = "7a1e0001-8f6b-4c2a-9d8e-1b2c3d4e5f60";
static constexpr char ROOM_UUID[] = "7a1e0002-8f6b-4c2a-9d8e-1b2c3d4e5f60";
