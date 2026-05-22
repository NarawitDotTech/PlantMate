# 🌿 Plant mate

**Plant mate** is an AI-powered plant care app built with Flutter. It helps you identify plants, monitor your garden, chat with an AI plant doctor, and control smart watering hardware via IoT — all from your phone.

---

## Features

| Feature | Description |
|---|---|
| **My Garden** | Add and track your plants with health status and watering history |
| **Plant Identification** | Scan a plant with your camera or gallery to identify its species using PlantNet |
| **AI Plant Doctor** | Chat with an OpenAI-powered assistant for personalized plant care advice |
| **IoT Dashboard** | Connect an ESP32 sensor over MQTT to monitor soil moisture and trigger watering |
| **Weather Widget** | See local weather on the home screen using your device location |
| **Auth** | Secure email/password sign-in and sign-up via Supabase |

---

## Tech Stack

- **Framework:** Flutter (Dart, null-safe)
- **State Management:** Riverpod
- **Backend & Auth:** Supabase (database, auth, file storage)
- **Navigation:** go_router
- **AI Chatbot:** OpenAI API
- **Plant ID:** PlantNet API
- **IoT:** MQTT over ESP32 (`mqtt_client`)
- **Location:** `geolocator`
- **Camera:** `camera`, `image_picker`
- **UI:** Google Fonts, flutter_svg, flutter_markdown

---

## Project Structure

```
lib/
├── main.dart                   # App entry point
├── core/                       # Theme, router, shared services
├── data/                       # Remote data sources (OpenAI, PlantNet)
├── features/
│   ├── auth/                   # Login & profile screens
│   ├── garden/                 # Home, My Garden, Plant Detail
│   ├── plant_identification/   # Scan / identify screen
│   ├── chatbot/                # AI Plant Doctor chat
│   └── iot_dashboard/          # ESP32 sensor dashboard & device setup
└── presentation/               # Shared shell scaffold
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) `>=3.2.0`
- A [Supabase](https://supabase.com) project
- OpenAI API key
- PlantNet API key

### 1. Clone & install dependencies

```bash
git clone https://github.com/your-username/plant_pal.git
cd plant_pal
flutter pub get
```

### 2. Configure environment variables

Create a `.env` file in the project root:

```env
SUPABASE_URL=your_supabase_project_url
SUPABASE_ANON_KEY=your_supabase_anon_key
OPENAI_API_KEY=your_openai_api_key
PLANTNET_API_KEY=your_plantnet_api_key
```

### 3. Set up Supabase

Follow the full backend setup guide: [supabase_setup_instructions.md](supabase_setup_instructions.md)

### 4. Run the app

```bash
flutter run
```

---

## IoT / ESP32 Setup

Plant mate can connect to an ESP32 microcontroller over MQTT to read soil moisture and trigger watering.

1. Flash the ESP32 with the firmware from [esp32_mqtt_example.ino](esp32_mqtt_example.ino)
2. Connect the ESP32 to your WiFi network
3. Open the **IoT Dashboard** tab in the app and tap **Connect Device**
4. Enter the 5-digit code shown on the ESP32's Serial Monitor

---

## Available Commands

```bash
flutter pub get      # Install dependencies
flutter run          # Run in debug mode
flutter analyze      # Static analysis
flutter test         # Run unit/widget tests
flutter build apk    # Build Android APK
```

---

## Contributing

Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

---

## License

This project is for personal/educational use. See [LICENSE](LICENSE) if present.
