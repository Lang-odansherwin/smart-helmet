# SmartHelmet Safety System

Flutter mobile app for automatic crash detection and emergency alerts.
Connects to a **Lafvin UNO R3 + HC-05 Bluetooth module + MPU6050 sensor**.

---

## Hardware Required
- Lafvin UNO R3 (your existing board)
- HC-05 Bluetooth Module
- MPU6050 Accelerometer/Gyroscope
- Jumper wires + Breadboard

## Wiring (UNO R3 + HC-05 + MPU6050)

### MPU6050 → UNO R3
| MPU6050 | UNO R3 |
|---------|--------|
| VCC     | 3.3V   |
| GND     | GND    |
| SDA     | A4     |
| SCL     | A5     |
| AD0     | GND    |

### HC-05 → UNO R3
| HC-05 | UNO R3  |
|-------|---------|
| VCC   | 5V      |
| GND   | GND     |
| TX    | Pin 10  |
| RX    | Pin 11 (via voltage divider: 1kΩ + 2kΩ) |

---

## Setup in VS Code

### 1. Install Flutter
```
winget install Google.Flutter
```

### 2. Install VS Code Extensions
- Flutter (by Dart Code)
- Dart (by Dart Code)

### 3. Open this project
```
cd smart_helmet
code .
```

### 4. Install dependencies
```
flutter pub get
```

### 5. Pair HC-05 on Android first
- Go to Android Settings → Bluetooth
- Pair "HC-05" (PIN: 1234 or 0000)
- Come back to the app

### 6. Run the app
- Connect Android phone via USB
- Enable USB Debugging
- Press F5 in VS Code

---

## Arduino Firmware

Upload this to your UNO R3 via Arduino IDE:

```cpp
#include <Wire.h>
#include <MPU6050.h>
#include <SoftwareSerial.h>

SoftwareSerial BT(10, 11); // RX=10, TX=11
MPU6050 mpu;

#define CRASH_THRESHOLD 2.5

void setup() {
  Serial.begin(9600);
  BT.begin(9600);
  Wire.begin();
  mpu.initialize();
  Serial.println("SmartHelmet Ready");
}

void loop() {
  int16_t ax, ay, az, gx, gy, gz;
  mpu.getMotion6(&ax, &ay, &az, &gx, &gy, &gz);
  float accel = sqrt(ax*ax + ay*ay + az*az) / 16384.0;

  if (accel > CRASH_THRESHOLD) {
    BT.println("CRASH");
    Serial.println("CRASH DETECTED");
    delay(3000);
  }
  delay(100);
}
```

---

## Project Structure
```
lib/
├── main.dart                  # App entry point
├── constants.dart             # Colors, shared widgets
├── app_state.dart             # Global state management
├── screens/
│   ├── splash_screen.dart
│   ├── main_shell.dart        # Bottom nav + crash dialog
│   ├── home_screen.dart       # Dashboard
│   ├── bluetooth_screen.dart  # HC-05 pairing
│   ├── history_screen.dart
│   ├── contacts_screen.dart
│   └── settings_screen.dart
└── services/
    ├── bluetooth_service.dart # HC-05 connection
    ├── gps_service.dart       # Location tracking
    └── alert_service.dart     # Emergency SMS
```
