# BeamHeld.cam iOS

<p align="center">
  <img src="assets/icon.png" width="120" alt="BeamHeld.cam iOS icon"/>
</p>

<p align="center">
  <strong>Turn your iPhone into a 6-DOF virtual camera for BeamNG.drive</strong><br/>
  Powered by ARKit · Communicates over Wi-Fi UDP · 100% compatible with the original BeamHeld.cam mod
</p>

<p align="center">
  <a href="https://github.com/HG-ERIK/BeamHeld.cam"><img src="https://img.shields.io/badge/Mod-BeamHeld.cam-blue?logo=github" /></a>
  <img src="https://img.shields.io/badge/iOS-16%2B-lightgrey?logo=apple" />
  <img src="https://img.shields.io/badge/ARKit-6--DOF-green" />
  <img src="https://img.shields.io/badge/License-MIT-yellow" />
</p>

---

## ✨ What is this?

**BeamHeld.cam iOS** is an unofficial iOS companion app for the [BeamHeld.cam](https://github.com/HG-ERIK/BeamHeld.cam) BeamNG.drive mod, originally developed for Android by HG-ERIK.

It uses your iPhone's **ARKit** to track its physical position and rotation in 3D space (6 Degrees of Freedom), then streams that data over **Wi-Fi UDP** to your PC running BeamNG.drive — giving you a **realistic handheld camera** that responds to your real-world movements.

> Walk around your room → the in-game camera walks too.  
> Tilt your phone → the camera tilts. Shake it → the camera shakes.

---

## 🎬 Use cases

- 🎥 Cinematic crash videos with realistic camera shake
- 🏎️ Dynamic follow shots alongside vehicles
- 🧍 Walking POV alongside cars in Freeroam
- 🎮 Immersive first-person driver view controlled by head movement

---

## 📱 Features

| Feature | Detail |
|---------|--------|
| **Full 6-DOF tracking** | Position (X/Y/Z) + Rotation (quaternion) via ARKit World Tracking |
| **60 Hz UDP stream** | Low-latency pose data sent 60 times per second |
| **Hold mode** | Freeze the camera instantly with one tap |
| **Test 360°** | Verify connection with an in-game 360° rotation |
| **Gyro-Only mode** | Rotation-only tracking — smoother for seated use |
| **Axis inversion** | Invert X/Y/Z independently to fix wrong-direction movement |
| **Live pose readout** | See real-time position and quaternion values on screen |
| **PPS counter** | Packets-per-second indicator for connection quality |
| **Dark UI** | Clean, gaming-style dark interface |

---

## 📋 Requirements

| Requirement | Minimum |
|-------------|---------|
| iPhone | A12 Bionic chip or newer (iPhone XS / XR and later) |
| iOS | 16.0+ |
| BeamNG.drive | Any recent version |
| BeamHeld.cam mod | [github.com/HG-ERIK/BeamHeld.cam](https://github.com/HG-ERIK/BeamHeld.cam) |
| Network | PC and iPhone on the **same Wi-Fi network** |

---

## 🚀 Quick Start

### 1. Install the BeamNG mod
Download and install the [BeamHeld.cam mod](https://github.com/HG-ERIK/BeamHeld.cam) on your PC.

### 2. Find your PC's IP
```
Win + R → cmd → ipconfig
```
Note the **IPv4 address** of your Wi-Fi adapter (e.g. `192.168.1.42`).

### 3. Open the iOS app
- Enter your PC's IP address
- Tap **Connect**
- Wait for `✅ Connected`

### 4. Launch BeamNG
Start a Freeroam session, press `C` to open camera modes.

### 5. Test & shoot
Tap **Test 360°** — if the in-game camera spins, you're ready!  
Choose **Freecam**, **Relative Cam**, or **Driver** mode and start moving your phone.

---

## 🔧 Build from Source

> Requires macOS + Xcode 15+

```bash
git clone https://github.com/YOUR_USERNAME/BeamHeldCam-iOS
open BeamHeldCam.xcodeproj
# Set your Team in Signing & Capabilities
# Connect iPhone → ⌘R
```

**No Mac?** Use the included GitHub Actions workflow:
1. Push to GitHub
2. Go to **Actions → Build iOS IPA → Run workflow**
3. Download the `.ipa` from Artifacts
4. Install via [Sideloadly](https://sideloadly.io) on Windows

---

## 📡 UDP Packet Format

The app is **100% wire-compatible** with the original Android BeamHeld.cam app — no mod changes needed.

```
28 bytes, little-endian IEEE 754 floats:
[ x(4) | y(4) | z(4) | qx(4) | qy(4) | qz(4) | qw(4) ]
```

---

## 🗂️ Project Structure

```
BeamHeldCam-iOS/
├── .github/workflows/build.yml   ← GitHub Actions CI (builds IPA in cloud)
├── BeamHeldCam.xcodeproj/
└── BeamHeldCam/
    ├── BeamHeldCamApp.swift      ← @main entry point
    ├── ContentView.swift         ← SwiftUI UI
    ├── ARSessionManager.swift    ← ARKit 6-DOF tracking
    ├── UDPSender.swift           ← UDP networking
    └── Info.plist                ← Permissions & configuration
```

---

## ❓ Troubleshooting

| Problem | Fix |
|---------|-----|
| Test 360° does nothing | Check IP is correct (`ipconfig`). Open UDP port 5555 in Windows Firewall. |
| Camera goes wrong direction | Advanced HUD → toggle **Invert X / Y / Z** |
| Jitter or drift | Enable **Gyro-Only**, move phone slowly at startup |
| `ARKit Not available` | Supported device required (A12+). Grant camera permission. |
| `PPS = 0` despite Connected | Same Wi-Fi subnet? Disable VPN on iPhone. |

---

## 🙏 Credits

- Original **BeamHeld.cam** mod & Android app by [HG-ERIK](https://github.com/HG-ERIK/BeamHeld.cam)
- iOS port: community contribution
- Built with **ARKit**, **SwiftUI**, **Network.framework**

---

## 📄 License

MIT License — see [LICENSE](LICENSE) file.

> This project is not affiliated with or endorsed by BeamNG GmbH.
