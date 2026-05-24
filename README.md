# EDI Sensor Simulator App

Multi-modal sensor simulator for Android that generates realistic EMG, Eye Tracker, Sip-and-Puff signals and captures real gyroscope data, then transmits everything to a PC via TCP.

## Features

- **EMG Simulation**: Realistic muscle signal waveforms with noise (Move Up/Down/Left/Right, Strong Contraction)
- **Eye Tracker Simulation**: Eye movement signals (Blink, Look Left/Right/Up/Down)
- **Sip-and-Puff Simulation**: Pressure sensor signals
- **Real Gyroscope**: Captures actual device motion (X, Y, Z angular velocity)
- **TCP Transmission**: Sends all data over ADB port-forwarded connection

## Quick Start

### 1. Install the App

```bash
cd D:\Hackathon\EDIAPP
flutter run -d <your-device-id>
```

### 2. Start the PC Receiver

Open a terminal and run:
```bash
cd D:\Projects\EDIAPP\pc_receiver
python receiver.py
```

This now saves per-sensor CSV files by default in `pc_receiver\`.

### 3. Set Up ADB Reverse Port (IMPORTANT!)

In another terminal:
```bash
adb reverse tcp:5000 tcp:5000
```

**Note:** Use `reverse` not `forward`! This makes the phone's localhost:5000 connect to PC's localhost:5000.

### 4. Connect from App

- Open the app on your phone
- IP: `127.0.0.1`, Port: `5000`
- Tap **Connect**
- Select one sensor at a time
- Tap **Start** to begin continuous streaming for that selected sensor
- For EMG, Eye Tracker, and Sip-and-Puff, button presses temporarily change the ongoing fake signal while idle baseline data continues streaming

## Data Format

All data is sent as newline-delimited JSON:

```json
{"type":"GYRO","source":"SENSOR","timestamp":1711305600123,"payload":{"x":0.12,"y":-0.05,"z":0.03}}
{"type":"EMG","source":"SIMULATION","timestamp":1711305600456,"payload":{"action":"moveUp","samples":[...],"sample_rate":250,"unit":"microvolts"}}
{"type":"EOG","source":"SIMULATION","timestamp":1711305600789,"payload":{"action":"blink","samples":[...],"sample_rate":256,"unit":"microvolts"}}
{"type":"SIPPUFF","source":"SIMULATION","timestamp":1711305601000,"payload":{"action":"sip","samples":[...],"sample_rate":100,"unit":"pressure_units"}}
```

## Project Structure

```
EDIAPP/
├── lib/
│   ├── main.dart              # App entry point
│   ├── models/                # Data models (SensorData, AppConfig)
│   ├── services/              # Signal generator, TCP, Gyroscope
│   ├── providers/             # State management
│   ├── screens/               # Home and Settings screens
│   └── widgets/               # UI components
├── pc_receiver/
│   └── receiver.py            # Python TCP server for PC
└── android/                   # Android platform files
```

## Troubleshooting

### "Connection refused" error

**Step 1: Verify receiver is running**
```bash
cd pc_receiver
python check_connection.py
```
Should output: "SUCCESS: Receiver is accepting connections!"

**Step 2: Set up ADB reverse (Phone → PC)**
```bash
adb reverse tcp:5000 tcp:5000
```
Verify with: `adb reverse --list`

**Step 3: Tap Connect in app again**
After setting up ADB forward, you must tap Connect button again.

**Step 4: Check Windows Firewall**
Make sure port 5000 isn't blocked.

### App not detected
```bash
adb devices
```
If shows "unauthorized", check phone for USB debugging prompt.

### Gyroscope not working
Some emulators don't support gyroscope. Use a real device.
