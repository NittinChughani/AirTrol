# AirTrol

Control through the air.

AirTrol is a Flutter remote for Android and iOS. This first development build stores remotes on the phone. GitHub Pages hosts a screenshot gallery only.

![Home screen, television and cooling remotes](docs/screens.png)

[Browse the mobile screens](https://nittinchughani.github.io/AirTrol/)

## Device support

| Profile | Connection | Controls |
| --- | --- | --- |
| Sony BRAVIA with IRCC-IP | Local Wi-Fi on iOS or Android | Navigation, volume, channel, input and power |
| LG TV, NEC 04 FB | Android 38 kHz emitter | Directional pad, volume, channel and TV keys |
| LG 28-bit AC | Android 38 kHz emitter | Cooling from 16 to 30 °C, four fan settings and off |
| Atomberg fan, 00 F3 | Android 38 kHz emitter | Five speeds, boost, light, sleep, timer and power |
| BenQ W1070 | Android 38 kHz emitter | Menu, direction, input, aspect and power |

These profiles need validation on real appliances. Each setup sends one command at your request and asks you to confirm the response. An IR transmission cannot confirm appliance state. AC values describe the next command. The power icon on the AC screen sends Off.

## Getting started

1. Open the project in Android Studio with Flutter 3.50.4 and its Android toolchain. For iOS use a Mac with Xcode and select your development team in Runner.
2. Get dependencies from the IDE, select a connected phone and run lib/main.dart.
3. Choose a profile. To use BRAVIA, enable IP control and configure a pre-shared key on your own TV. Enter its private IPv4 address and the key. Sony IRCC-IP sends that key over unencrypted local HTTP. Use only a trusted home network and a dedicated key.
4. Confirm the command, then save the remote. Use the device menu to favorite or remove it.

Guests can add two devices. A free Neon Auth account allows additional devices. Signing out preserves saved remotes on this phone. The limit is enforced locally. There is no cloud device sync. Passwords go to Neon Auth over HTTPS. Session cookies and local profiles use platform secure storage. Never commit signing keys, database credentials, TV keys or session cookies.

## Checks and previews

Mobile checks run Flutter analysis, control tests, a simulated setup flow, Android debug compilation and an unsigned iOS compilation. The Mobile screens artifact contains ten screenshots rendered by Flutter widget tests with sample devices. After a change reaches main the gallery uses the same screenshots. Select GitHub Actions in the repository Pages settings to enable publication. No Flutter web target or browser remote is included.

Before distributing a build, verify account signup and recovery, provide account deletion, configure release signing and test physical remotes, local networking and secure storage on each platform. Automatic discovery, routines and hub integration remain future work.

## Protocol notes

- [Android ConsumerIrManager](https://developer.android.com/reference/android/hardware/ConsumerIrManager)
- [Sony IRCC-IP](https://pro-bravia.sony.net/remote-display-control/ircc-ip/)
- [LG signal reference](https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_LG.h)
- [Atomberg fan capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Fans/Atomberg/Atomberg_fan.ir) and [BenQ projector capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Projectors/BenQ/BenQ_W1070.ir) from CC0 Flipper-IRDB
