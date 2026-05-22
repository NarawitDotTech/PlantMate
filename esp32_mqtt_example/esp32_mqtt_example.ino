/*
 * Plant Pal - ESP32 Sensor Publisher
 * Features:
 *   - Captive portal WiFi setup (no hardcoded credentials!)
 *   - 5-digit pairing code shown on Serial after WiFi connects
 *   - Publishes to plantmate/sensors/<CODE> on HiveMQ Cloud (TLS)
 *   - Hold BOOT button for 3s to reset WiFi and re-run setup
 *
 * Required libraries (install via Arduino Library Manager):
 *   - WiFiManager       (by tzapu)
 *   - PubSubClient      (by Nick O'Leary)
 *   - ArduinoJson       (by Benoit Blanchon)
 */

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <WiFiManager.h>
#include <PubSubClient.h>
#include <ArduinoJson.h>
#include <Preferences.h>

// ─── ONLY FILL IN MQTT CREDENTIALS ───────────────────────────────────────────
const char* mqtt_server = "";
const int   mqtt_port   = 8883;
const char* mqtt_user   = "";
const char* mqtt_pass   = "";
// ─────────────────────────────────────────────────────────────────────────────

#define RESET_BUTTON_PIN 0   // BOOT button
#define SOIL_PIN        34   // Analog input — connect sensor AOUT here
#define PUMP_PIN        14   // HW-482 relay IN pin

// Calibration: read SOIL_PIN in open air → set DRY_VAL
//              submerge sensor in water  → set WET_VAL
// Run the sketch and watch Serial to find your exact values.
#define SOIL_DRY_VAL  3600   // ADC reading in dry air
#define SOIL_WET_VAL  1400   // ADC reading fully submerged

WiFiClientSecure espClient;
PubSubClient client(espClient);
Preferences preferences;

String deviceCode    = "";
String mqttTopic     = "";
String commandTopic  = "";

// ── MQTT message callback ─────────────────────────────────────────────────────
void mqttCallback(char* topic, byte* payload, unsigned int length) {
  String msg = "";
  for (unsigned int i = 0; i < length; i++) msg += (char)payload[i];
  Serial.println("Command received: " + msg);

  if (msg.indexOf("water") >= 0) {
    Serial.println("Watering plant for 3 seconds...");
    digitalWrite(PUMP_PIN, LOW);          // Active-LOW: LOW turns relay ON
    delay(3000);
    digitalWrite(PUMP_PIN, HIGH);         // HIGH turns relay OFF
    Serial.println("Watering done.");
  }
}


// ── Generate or load a persistent 5-digit pairing code ───────────────────────
void loadOrCreateCode() {
  preferences.begin("plantmate", false);
  deviceCode = preferences.getString("code", "");

  if (deviceCode == "") {
    // Generate a new random 5-digit code
    randomSeed(esp_random());
    int code = 10000 + random(0, 90000); // 10000–99999
    deviceCode = String(code);
    preferences.putString("code", deviceCode);
    Serial.println("Generated new pairing code: " + deviceCode);
  } else {
    Serial.println("Loaded existing pairing code: " + deviceCode);
  }
  preferences.end();
  mqttTopic    = "plantmate/sensors/"  + deviceCode;
  commandTopic = "plantmate/commands/" + deviceCode;
}

// ── Print pairing code clearly on Serial ─────────────────────────────────────
void printPairingCode() {
  Serial.println("\n╔══════════════════════════╗");
  Serial.println("║   PLANT PAL PAIR CODE    ║");
  Serial.println("╠══════════════════════════╣");
  Serial.println("║        " + deviceCode + "           ║");
  Serial.println("╚══════════════════════════╝");
  Serial.println("Enter this code in the Plant Pal app.\n");
}

// ── WiFi Setup via Captive Portal ─────────────────────────────────────────────
void startWiFiSetup() {
  WiFiManager wm;
  wm.setTitle("Plant Pal Setup");
  wm.setConfigPortalTimeout(180);

  Serial.println("Connect to 'PlantMate-Setup' WiFi to configure...");
  bool connected = wm.autoConnect("PlantMate-Setup", "plantmate123");

  if (!connected) {
    Serial.println("Setup timed out. Restarting...");
    ESP.restart();
  }

  Serial.println("WiFi connected! IP: " + WiFi.localIP().toString());
}

// ── MQTT Reconnect ────────────────────────────────────────────────────────────
void reconnectMQTT() {
  while (!client.connected()) {
    Serial.print("Connecting to HiveMQ...");
    String clientId = "ESP32-PlantMate-" + String(random(0xffff), HEX);

    if (client.connect(clientId.c_str(), mqtt_user, mqtt_pass)) {
      Serial.println(" connected! Topic: " + mqttTopic);
      client.subscribe(commandTopic.c_str());
      Serial.println("Subscribed to: " + commandTopic);
    } else {
      Serial.print(" failed (rc=");
      Serial.print(client.state());
      Serial.println("). Retry in 5s...");
      delay(5000);
    }
  }
}

// ── Arduino Setup ─────────────────────────────────────────────────────────────
void setup() {
  // Set relay OFF FIRST before anything else to prevent boot-time trigger
  pinMode(PUMP_PIN, OUTPUT);
  digitalWrite(PUMP_PIN, HIGH); // HIGH = relay OFF (active-LOW)

  Serial.begin(115200);
  pinMode(RESET_BUTTON_PIN, INPUT_PULLUP);

  // Hold BOOT at startup to reset WiFi + pairing code
  if (digitalRead(RESET_BUTTON_PIN) == LOW) {
    Serial.println("Resetting WiFi and pairing code...");
    WiFiManager wm;
    wm.resetSettings();
    preferences.begin("plantmate", false);
    preferences.clear();
    preferences.end();
    Serial.println("Reset done. Restarting...");
    delay(1000);
    ESP.restart();
  }

  loadOrCreateCode();
  startWiFiSetup();
  printPairingCode();

  espClient.setInsecure(); // TLS without cert verification (easy setup)
  client.setServer(mqtt_server, mqtt_port);
  client.setCallback(mqttCallback);
  client.setBufferSize(512);
}

// ── Main Loop ─────────────────────────────────────────────────────────────────
void loop() {
  // Hold BOOT for 3s during runtime to reset
  if (digitalRead(RESET_BUTTON_PIN) == LOW) {
    delay(3000);
    if (digitalRead(RESET_BUTTON_PIN) == LOW) {
      Serial.println("Resetting WiFi and pairing code...");
      WiFiManager wm;
      wm.resetSettings();
      preferences.begin("plantmate", false);
      preferences.clear();
      preferences.end();
      ESP.restart();
    }
  }

  if (!client.connected()) reconnectMQTT();
  client.loop();

  // ── Read sensors ────────────────────────────────────────────────────────────
  // Real soil moisture sensor (capacitive/resistive, analog out on SOIL_PIN)
  int   rawSoil      = analogRead(SOIL_PIN);
  float soilMoisture = constrain(
      map(rawSoil, SOIL_DRY_VAL, SOIL_WET_VAL, 0, 100), 0, 100);
  Serial.print("Soil raw ADC: "); Serial.println(rawSoil);
  // ──────────────────────────────────────────────────────────────────────────

  StaticJsonDocument<64> doc;
  doc["soil"] = soilMoisture;

  char jsonBuffer[256];
  serializeJson(doc, jsonBuffer);

  Serial.println("Publishing to " + mqttTopic + ": " + String(jsonBuffer));
  client.publish(mqttTopic.c_str(), jsonBuffer);

  delay(5000);
}
