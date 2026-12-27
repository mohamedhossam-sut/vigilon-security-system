# Vigilon

An anti-theft security system: a Flutter app, face and QR door access using an ESP32-CAM, and an encrypted cloud backup of access attempts.

Built during a 2026 internship at ExxonMobil, Cairo. **Software: Mohamed Hossam.** Built as part of a team project.

## How it works

```
ESP32-CAM --stream--> face_access (Python) --events--> Firestore <--> mobile_app (Flutter)
                            |
                            +--capture--> cloud_backup (Flask) --encrypted--> Supabase
```

| Folder | What it does |
|---|---|
| `mobile_app` | Arm or disarm the system, open the door, trigger a lockdown, watch the live camera, share the access QR code, use voice commands, and see sensor states and events live from Firestore |
| `face_access` | Reads the ESP32-CAM stream and grants access for an enrolled face or a valid QR code. A face must also move before it is accepted, a basic check against printed photos |
| `cloud_backup` | Encrypts each capture, uploads it to Supabase and logs the attempt. If an upload fails, the file is kept locally and retried every 60 seconds |

Face recognition uses the pretrained InsightFace `buffalo_s` model. `enroll.py` averages five samples into one face embedding, and access is granted at a cosine similarity of 0.70 or higher.

## Setup

You need your own Firebase and Supabase projects. No keys, face data or real access codes are included.

**1. Cloud backup**

```bash
cd cloud_backup
pip install -r requirements.txt
cp .env.example .env      # fill in your values
python check_setup.py
python bridge_server.py
```

Supabase needs a storage bucket named `videos` and a table named `access_logs`.

**2. Face and QR access**

```bash
cd face_access
pip install -r requirements.txt
cp .env.example .env      # fill in your values
# add your Firebase serviceAccountKey.json to this folder
python enroll.py          # saves known_faces/mohamed.pkl
python generate_qr.py
python vigilon_access.py  # or vigilon_access_webcam.py to use a laptop camera
```

`pyzbar` also needs the ZBar library (`brew install zbar` on macOS).

**3. Mobile app**

```bash
cd mobile_app
flutterfire configure     # creates lib/firebase_options.dart
flutter pub get
flutter run
```

Replace `assets/access_qr.png` with the QR code from `generate_qr.py`.

## Not included

- The ESP32 firmware
- Firestore security rules. Restrict who can write to `actuators` and `system_status` before using this on a real door.
