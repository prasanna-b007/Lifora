# Lifora

**Emergency alert app for a smart wearable.** When the wearer triggers an SOS, Lifora sends their emergency contacts an alert with a live GPS location. If one way of sending the alert fails, it falls back to the next.

## How it works

1. The Lifora band connects to the phone over **Bluetooth Low Energy**.
2. An SOS from the band (or the in-app button) builds an emergency packet with the time, trigger type, GPS position, address, battery level and device ID.
3. The app tries each delivery layer in turn and shows its progress live:
   - **Layer 1: BLE to phone.** The band hands the alert to the paired phone.
   - **Layer 2: GSM/SMS fallback.** Used when the phone link is unavailable.
   - **Layer 3: BLE mesh relay.** Passes the alert through nearby devices.
4. The backend sends the alert to every emergency contact by **Telegram** and **email**, with a Google Maps link to the location.
5. Every alert is saved on the phone, so it can be reviewed later in Alert History.

## Features

- SOS trigger button and a live status ladder showing each fallback layer
- Emergency contacts management
- Live location map with address lookup
- Alert history with full packet details
- Band settings and pairing over BLE
- Finds the backend on the local network automatically
- Developer mode for simulating alerts without hardware

## Tech stack

| Part | Technology |
|---|---|
| Mobile app (`frontend/`) | Flutter, Dart, Provider, Hive, flutter_blue_plus, geolocator, flutter_map, Google Maps |
| Backend (`backend/`) | Node.js, Express 5, Nodemailer, Telegram Bot API |

## Getting started

### Backend

```bash
cd backend
npm install
cp .env.example .env    # then fill in your own values
npm run dev             # starts the API with nodemon
```

| Setting | Purpose |
|---|---|
| `PORT` | Port the API listens on |
| `TELEGRAM_BOT_TOKEN` | Token of the Telegram bot that sends alerts |
| `TELEGRAM_CHAT_ID` | Default Telegram chat to alert |
| `EMAIL_HOST`, `EMAIL_PORT` | SMTP server used for email alerts |
| `EMAIL_USER`, `EMAIL_PASSWORD` | SMTP login (for Gmail, use an app password) |

### Mobile app

```bash
cd frontend
flutter pub get
flutter run
```

The app needs Bluetooth and location permissions to pair with the band and share the wearer's position.

## API

| Method | Route | Description |
|---|---|---|
| `POST` | `/api/send` | Receives an emergency packet and sends it to the contacts by Telegram and email |
| `GET` | `/api/test` | Health check |

The server listens on port 5000 by default and advertises itself on the local network, so the app can find it without manual setup.
