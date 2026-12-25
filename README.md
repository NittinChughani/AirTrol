<img src="docs/icon.png" width="84" alt="AirTrol directional keys">

# AirTrol

Control through the air.

AirTrol is a Flutter remote for Android and iOS. This development build stores remotes on the phone. GitHub Pages hosts a screenshot gallery only.

![Home, TV and climate controls](docs/screens.png)

[Browse the mobile screens](https://nittinchughani.github.io/AirTrol/)

## Find your remote

[Browse all 658 profiles by brand](docs/models.md) · 267 brands · 21 categories

Choose a category, search for a brand, then find the model or the number printed on the remote. Try one command and confirm the response before saving. With an imported profile, use **Edit keys** to pin controls. Use the search field to narrow long lists, such as AC commands by mode, fan and temperature.

The offline catalogue adds 653 infrared profiles, including 432 for air conditioners. Android checks the emitter and carrier frequency before sending. iPhones and Android phones without IR can browse the library and use compatible BRAVIA TVs over local Wi-Fi. Android looks for BRAVIA IRCC services after you select Sony TV setup. Always check the address against the TV before entering a key. Manual address entry is available on both platforms.

A profile can refer to a family of appliances or to an original remote. The counts indicate available code sets. Physical compatibility varies by model, region and phone hardware.

### Five original remotes

| Profile | Connection | Controls |
| --- | --- | --- |
| Sony BRAVIA with IRCC-IP | Local Wi-Fi on iOS or Android | Navigation, volume, channel, input and power |
| LG TV, NEC 04 FB | Android 38 kHz emitter | Directional pad, volume, channel and TV keys |
| LG 28-bit AC | Android 38 kHz emitter | Cooling from 16 to 30 °C, four fan settings and off |
| Atomberg fan, 00 F3 | Android 38 kHz emitter | Five speeds, boost, light, sleep, timer and power |
| BenQ W1070 | Android 38 kHz emitter | Menu, direction, input, aspect and power |

These profiles need validation on real appliances. Each setup sends one command at your request and asks you to confirm the response. An IR transmission cannot confirm appliance state. AC values describe the next command. The power icon on the AC screen sends Off.

## Getting started

1. Open the project in Android Studio with Flutter 3.50.4 and its Android toolchain. For iOS use a Mac with Xcode and select your development team in Runner and the widget extension.
2. Get dependencies from the IDE, select a connected phone and run lib/main.dart.
3. Choose a profile. To use BRAVIA, enable IP control and configure a pre-shared key on your own TV. Enter its private IPv4 address and the key. Sony IRCC-IP sends that key over unencrypted local HTTP. Use only a trusted home network and a dedicated key.
4. Confirm the command, then save the remote. Use the device menu to favorite or remove it.

Guests can add two devices. A free Neon Auth account allows additional devices. Signing out preserves saved remotes on this phone. The limit is enforced locally. Profile provides optional manual backup and restore. Passwords go to Neon Auth over HTTPS. Session cookies and local profiles use platform secure storage. Never commit signing keys, database credentials, TV keys or session cookies.

## Daily use

- Pin a favorite to open it from the home screen widget. Long-press the app icon for up to four favorite remotes, subject to launcher limits. Opening a shortcut never sends a command.
- Customize the key order, labels and two- or three-column layout from the device menu. Create a routine with up to 20 actions and pauses of 0–10 seconds. Keep the app open while it runs. Stopping cancels remaining commands.
- For WLED lights, enter the controller’s private IPv4 address on a trusted network. For Home Assistant, use your HTTPS server, a dedicated access token and a light or media player entity.
- On either platform, a compatible Broadlink hub connected to Home Assistant can learn named IR keys or transmit supported imported catalogue signals. Enter the remote entity and test a command. Direct IR requires an Android emitter.
- In Profile, back up devices, layouts and routines to Neon. Restore merges by device ID and routine name. Backing up replaces the previous snapshot. The [database setup](backend/library.sql) requires the Neon Data API and authenticated role.
- Choose **Share a copy** to transfer one remote to another signed-in user. A code expires in 24 hours or on first redemption. Sharing uses original key labels. Deleting the backup and unused codes leaves local and previously redeemed copies intact. Server addresses, tokens, entity IDs and TV keys stay on the phone. Reconnect network devices after importing on another phone.

## Checks and previews

Mobile checks run Flutter analysis, control tests, a simulated setup flow, Android debug compilation and an unsigned iOS compilation. The Mobile screens artifact contains screenshots rendered by Flutter widget tests with sample devices. After a change reaches main the gallery uses the same screenshots. Select GitHub Actions in the repository Pages settings to enable publication. No Flutter web target or browser remote is included.

Before distributing a build, verify account signup and recovery, provide account deletion, configure release signing and test physical remotes, local networking and secure storage on each platform. BRAVIA discovery on iOS still requires manual entry.

The first launch animation runs for 1.5 seconds and respects system reduced motion. The gallery includes [a recording from the Flutter tests](https://nittinchughani.github.io/AirTrol/launch.png). Exo 2 is bundled under the [SIL Open Font License](assets/Exo2-OFL.txt).

## Remote sources

[SmartIR](https://github.com/smartHomeHub/SmartIR/tree/3dca407e3c475b57c02c08b97ae521a4ef0bbf43) ([MIT](assets/SmartIR-LICENSE)) and selected [Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB/tree/677dcea60a8bcfb4071062bbb6bf518768505628) contributions ([CC0](assets/Flipper-IRDB-LICENSE)) supply the additional signals. The importer excludes paths and duplicate file contents from the [earlier snapshot](https://github.com/Lucaslhm/Flipper-IRDB/tree/2319685f2cbf0cd3f809609622cade14d24fb819), as well as third-party converted collections.

To rebuild the assets, run [the catalogue builder](tool/catalog.py) with those three extracted directories in order. It writes an index, individually compressed command sets and the model list. The test suite decodes every indexed signal and checks the timing bounds without sending IR.

## Protocol notes

- [Android ConsumerIrManager](https://developer.android.com/reference/android/hardware/ConsumerIrManager)
- [Sony IRCC-IP](https://pro-bravia.sony.net/remote-display-control/ircc-ip/)
- [LG signal reference](https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_LG.h)
- [Atomberg fan capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Fans/Atomberg/Atomberg_fan.ir) and [BenQ projector capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Projectors/BenQ/BenQ_W1070.ir) from CC0 Flipper-IRDB
