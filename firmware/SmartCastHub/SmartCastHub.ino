/* SmartCast ESP32 control-plane hub. Video payloads never pass through this device.
 * Dependencies: ESPAsyncWebServer (ESP32Async fork), AsyncTCP, ArduinoJson 7,
 * NimBLE-Arduino, Adafruit GFX + SSD1306 (optional), IRremoteESP8266 (optional).
 */
#include <WiFi.h>
#include <Preferences.h>
#include <ESPmDNS.h>
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <ArduinoJson.h>
#include <NimBLEDevice.h>
#include "Config.h"
#if ENABLE_OLED
#include <Wire.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#endif
#if ENABLE_IR
#include <IRremoteESP8266.h>
#include <IRsend.h>
#endif

Preferences prefs;
AsyncWebServer server(80);
AsyncWebSocket ws("/ws");
String currentMode = "BOOT", currentIp = "0.0.0.0", activeSession = "idle";
String floorName = DEFAULT_FLOOR;
uint32_t lastButtonMs[4] = {0,0,0,0};
const uint8_t buttonPins[4] = {PIN_PLAY, PIN_VOL_UP, PIN_VOL_DOWN, PIN_TV_POWER};
const char* buttonCommands[4] = {"PLAY_PAUSE", "VOLUME_UP", "VOLUME_DOWN", "TV_POWER"};
#if ENABLE_OLED
Adafruit_SSD1306 display(128, 64, &Wire, -1);
#endif
#if ENABLE_IR
IRsend irsend(PIN_IR);
#endif

void broadcastEvent(const String& type, JsonVariantConst data = JsonVariantConst()) {
  JsonDocument doc; doc["type"] = type;
  if (!data.isUnbound()) doc["data"] = data;
  String payload; serializeJson(doc, payload); ws.textAll(payload);
}
void onWsEvent(AsyncWebSocket*, AsyncWebSocketClient* client, AwsEventType type, void* arg, uint8_t* data, size_t len) {
  if (type == WS_EVT_CONNECT) { JsonDocument doc; doc["type"]="HUB_STATUS"; doc["mode"]=currentMode; doc["ip"]=currentIp; doc["floor"]=floorName; String out; serializeJson(doc,out); client->text(out); }
  if (type != WS_EVT_DATA) return;
  AwsFrameInfo* info = (AwsFrameInfo*)arg;
  if (!info->final || info->index != 0 || info->len != len || info->opcode != WS_TEXT) return;
  JsonDocument incoming;
  if (deserializeJson(incoming, data, len)) { client->text("{\"type\":\"ERROR\",\"message\":\"invalid json\"}"); return; }
  const char* cmd = incoming["type"] | incoming["command"] | "";
  if (!strcmp(cmd,"PLAY") || !strcmp(cmd,"PAUSE") || !strcmp(cmd,"SEEK") || !strcmp(cmd,"HOST_CHANGED")) broadcastEvent(cmd, incoming.as<JsonVariantConst>());
#if ENABLE_IR
  if (!strcmp(cmd,"TV_POWER")) { irsend.sendNEC(0x20DF10EF, 32); broadcastEvent("TV_POWER_SENT"); }
#endif
  if (incoming["session"].is<const char*>()) activeSession = incoming["session"].as<String>();
}
void startBleBeacon() {
  NimBLEDevice::init("SmartCast-" + floorName);
  NimBLEServer* ble = NimBLEDevice::createServer();
  NimBLEService* service = ble->createService(SERVICE_UUID);
  NimBLECharacteristic* room = service->createCharacteristic(ROOM_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  room->setValue(floorName.c_str()); service->start();
  NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
  advertising->addServiceUUID(SERVICE_UUID); advertising->setName("SmartCast-" + floorName); advertising->start();
}
void startNetwork() {
  WiFi.mode(WIFI_AP_STA);
  WiFi.setSleep(false);
  const String ssid = prefs.getString("ssid", "");
  const String pass = prefs.getString("pass", "");
  if (ssid.length()) {
    WiFi.begin(ssid.c_str(), pass.c_str());
    const uint32_t started = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - started < STA_TIMEOUT_MS) { delay(100); yield(); }
  }
  if (WiFi.status() == WL_CONNECTED) { currentMode="STA"; currentIp=WiFi.localIP().toString(); }
  else {
    WiFi.softAP(AP_SSID, AP_PASSWORD); currentMode="AP"; currentIp=WiFi.softAPIP().toString();
  }
  MDNS.begin(MDNS_HOST); MDNS.addService("http", "tcp", 80); MDNS.addService("smartcast", "tcp", 80);
}
void setupRoutes() {
  server.on("/api/status", HTTP_GET, [](AsyncWebServerRequest* request) {
    JsonDocument doc; doc["mode"]=currentMode; doc["ip"]=currentIp; doc["floor"]=floorName; doc["session"]=activeSession; doc["staConnected"]=WiFi.status()==WL_CONNECTED;
    String out; serializeJson(doc,out); request->send(200,"application/json",out);
  });
  server.on("/api/wifi/configure", HTTP_POST, [](AsyncWebServerRequest* request) {}, nullptr,
    [](AsyncWebServerRequest* request, uint8_t* data, size_t len, size_t, size_t) {
      JsonDocument body; if (deserializeJson(body,data,len)) { request->send(400,"application/json","{\"error\":\"invalid json\"}"); return; }
      String ssid=body["ssid"] | "", password=body["password"] | "";
      if (!ssid.length() || ssid.length()>32 || password.length()>63) { request->send(422,"application/json","{\"error\":\"invalid credentials\"}"); return; }
      prefs.putString("ssid",ssid); prefs.putString("pass",password);
      request->send(202,"application/json","{\"ok\":true,\"rebooting\":true}");
      // Restart outside the response callback window.
      xTaskCreate([](void*) { vTaskDelay(pdMS_TO_TICKS(700)); ESP.restart(); },"restart",2048,nullptr,1,nullptr);
    });
  server.on("/api/command", HTTP_POST, [](AsyncWebServerRequest* request) {}, nullptr,
    [](AsyncWebServerRequest* request, uint8_t* data, size_t len, size_t, size_t) {
      JsonDocument doc; if (deserializeJson(doc,data,len)) { request->send(400,"application/json","{\"error\":\"invalid json\"}"); return; }
      const String command=doc["command"] | "";
#if ENABLE_IR
      if(command=="TV_POWER") irsend.sendNEC(0x20DF10EF,32);
#endif
      String serialized; serializeJson(doc,serialized); ws.textAll(serialized); request->send(202,"application/json","{\"ok\":true}");
    });
  ws.onEvent(onWsEvent); server.addHandler(&ws); server.begin();
}
void updateOled() {
#if ENABLE_OLED
  static uint32_t previous=0; if(millis()-previous<1000)return; previous=millis();
  display.clearDisplay(); display.setTextColor(SSD1306_WHITE); display.setTextSize(1); display.setCursor(0,0);
  display.println("SmartCast Hub / "+currentMode); display.println(currentIp); display.println(floorName); display.println("Session: "+activeSession); display.display();
#endif
}
void setup() {
  Serial.begin(115200); pinMode(PIN_LED,OUTPUT);
  for(uint8_t pin:buttonPins) pinMode(pin,INPUT_PULLUP);
  prefs.begin("smartcast",false); startNetwork();
#if ENABLE_OLED
  Wire.begin(PIN_OLED_SDA,PIN_OLED_SCL); display.begin(SSD1306_SWITCHCAPVCC,0x3C);
#endif
#if ENABLE_IR
  irsend.begin();
#endif
  startBleBeacon(); setupRoutes(); Serial.printf("SmartCast %s at %s\n",currentMode.c_str(),currentIp.c_str());
}
void loop() {
  const uint32_t now=millis();
  for(uint8_t i=0;i<4;i++) if(digitalRead(buttonPins[i])==LOW && now-lastButtonMs[i]>280) {
    lastButtonMs[i]=now; JsonDocument event; event["type"]="BUTTON"; event["command"]=buttonCommands[i]; event["floor"]=floorName;
    String payload; serializeJson(event,payload); ws.textAll(payload);
#if ENABLE_IR
    if(i==3) irsend.sendNEC(0x20DF10EF,32);
#endif
  }
  ws.cleanupClients(); updateOled(); delay(2);
}
