# ThermoSense — IoT Temperature Monitoring & Context-Aware Recommendation System

**ESP8266 · Flutter · ThingSpeak · REST API · GPS · Geocoding · AI Integration**

ThermoSense reads live temperature data from an ESP8266 sensor node through the ThingSpeak IoT cloud, combines it with the user's GPS location and public weather data, and produces context-aware clothing recommendations. Collected readings are stored locally and used to train a KNN model that predicts the temperature of known locations by time of day and month.

## Architecture

```
ESP8266 sensor node ──▶ ThingSpeak channel
                              │  REST (JSON)
                              ▼
                     Flutter app (iot_mobile_app)
                     · reads sensor temperature from ThingSpeak
                     · fetches outdoor weather (Open-Meteo API)
                     · resolves location via GPS + reverse geocoding
                     · detects indoor/outdoor from sensor-vs-weather delta
                     · asks an LLM (OpenRouter) for outfit recommendations
                     · stores readings in SQLite (sqflite)
                              │  POST /predict
                              ▼
                     Flask KNN service (ml_service)
                     · trains KNeighborsRegressor on stored readings
                     · predicts temperature per location/time-of-day/month
                     · falls back to historical averages on sparse data
```

> The ESP8266 firmware is not part of this repository; the app consumes the sensor feed directly from ThingSpeak.

## Repository layout

| Path | Description |
|---|---|
| `iot_mobile_app/` | Flutter application (Android/iOS/desktop) |
| `ml_service/` | Flask + scikit-learn KNN prediction service |
| `create_iot_db.py`, `ml_service/seed_data.py` | Database bootstrap and seed scripts |
| `check_db.py`, `verify_iot_db.py`, `view_database.py`, `analyze_predictions.py` | Inspection and analysis utilities |
| `iot.db`, `sensor_data.db` | Sample SQLite databases with collected readings |

## Running

### 1. ML service

```bash
cd ml_service
python -m venv venv && venv\Scripts\activate
pip install -r requirements.txt
python predictor.py            # serves http://127.0.0.1:5000
```

The service reads `sensor_data.db` next to `predictor.py` by default. Point it at another database with the `THERMOSENSE_DB` environment variable or a `db_path` field in the request body.

### 2. Flutter app

API keys are injected at build time and are **not** stored in the source:

```bash
cd iot_mobile_app
flutter pub get
flutter run ^
  --dart-define=THINGSPEAK_READ_KEY=<your ThingSpeak read key> ^
  --dart-define=OPENROUTER_API_KEY=<your OpenRouter key> ^
  --dart-define=THINGSPEAK_CHANNEL_ID=<your channel id>
```

Without `OPENROUTER_API_KEY` the app still runs and falls back to rule-based recommendations; without a ThingSpeak key it cannot read the sensor feed.

## API

`POST http://127.0.0.1:5000/predict`

```json
{ "location": "Fakülte Kantin", "time_category": "Afternoon", "month": 12 }
```

Response: `{ "prediction": 22.5, "status": "success" }`
