<div align="center">
  <img src="docs/icon.png" width="96" height="96" alt="AirTrol directional control icon">

  <h1>AirTrol</h1>
  <p><strong>Control through the air.</strong></p>
  <p>A mobile remote for your screens, Climate controls and connected devices.</p>

  <p>
    <a href="https://github.com/NittinChughani/AirTrol/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/NittinChughani/AirTrol?style=flat-square&color=F15B3D&label=Release"></a>
    <img alt="Android and iOS" src="https://img.shields.io/badge/Android%20%7C%20iOS-252521?style=flat-square&logo=android&logoColor=F3EFE5">
    <img alt="Flutter" src="https://img.shields.io/badge/Flutter-252521?style=flat-square&logo=flutter&logoColor=F3EFE5">
  </p>
  <p>
    <a href="https://github.com/NittinChughani/AirTrol/releases/latest"><strong>Download Android APK</strong></a>
    &nbsp; · &nbsp;
    <a href="https://nittinchughani.github.io/AirTrol/"><strong>Explore the interface</strong></a>
    &nbsp; · &nbsp;
    <a href="docs/models.md"><strong>Browse device profiles</strong></a>
  </p>

  <a href="https://nittinchughani.github.io/AirTrol/">
    <img src="docs/screens.png" width="900" alt="AirTrol mobile Home, television remote and climate control screens">
  </a>
</div>

---

## A remote for your everyday setup

Add a device by category and brand, test a suggested configuration and save the one that responds. Keep your most-used controls close at hand and organize your remotes by room.

| **Home** | **Devices** | **Routines** | **Profile** |
|:---|:---|:---|:---|
| Last-used remote, favorites and quick actions | Your complete library, grouped by room | Save and run sequences of supported commands | Sign in, manage appearance and back up remotes |

## Current version · 0.6.0

[**Download AirTrol 0.6.0 for Android**](https://github.com/NittinChughani/AirTrol/releases/tag/v0.6.0) · [Release notes](.github/release-060.md)

### What’s new

- **Larger infrared library** brings the catalog to 2,840 profiles across 919 brand labels, with more TVs, air conditioners, fans, projectors, receivers, DVD players and cameras.
- **Shared and universal codes** help you continue searching within a category when the brand’s configurations do not respond.
- **Compatibility reports** let you review and send an optional result. Broadlink learning is available through Home Assistant.

### Improvements and fixes

- **Guided matching** keeps alternative configurations available and lets you confirm the buttons that actually respond.
- **Signal decoding** handles additional Xiaomi-controller captures and learned infrared frames with a final mark.
- **IR transmitter checks** show whether Android can send the selected signal frequency.

<details>
<summary><strong>Previous updates</strong></summary>

### [0.5.1](https://github.com/NittinChughani/AirTrol/releases/tag/v0.5.1)

**New**

- Pin favorites and choose up to three quick keys on Home.
- Preview a remote layout before saving without sending signals.

**Improvements and fixes**

- Verify Google sessions before closing sign-in and restore them on launch.
- Refine the 1.85-second launch animation, haptics and command feedback.
- Retry a dropped Android Bluetooth trackpad connection once without replaying input.

### [0.5.0](https://github.com/NittinChughani/AirTrol/releases/tag/v0.5.0)

**New**

- Native Google account selection on supported Android phones.
- Room controls, reusable layouts, connection checks and animated theme switching.

**Improvements and fixes**

- Prioritize saved configurations and simplify add-device actions.
- Add two-finger right-click to the Android trackpad and verify signed upgrades from 0.4.0.

### [0.4.0](https://github.com/NittinChughani/AirTrol/releases/tag/v0.4.0)

**New**

- Animated cold launch and a remote animation on Home before the first device is added.
- Home, Devices, Routines and Profile have dedicated roles.
- Google sign-in and six-digit email verification.

**Improvements and fixes**

- Keep the two-remote guest limit and preserve the current screen when switching appearance.
- Share the remote library across Android and iOS. The signed Android APK can be installed after backing up and removing an older debug build with a different signature.

### [0.3.0](https://github.com/NittinChughani/AirTrol/commit/28a9260)

**New**

- Mobile motion, routines, home integrations and remote sharing.
- Brand-first setup, swipe navigation and Android Bluetooth trackpad support.

**Improvements and fixes**

- Preserve routine commands in backups, edit room assignments and verify custom layouts.
- Improve guided matching and expand device coverage.

### [0.2.0](https://github.com/NittinChughani/AirTrol/commit/c5b1aa6)

**New**

- Directional Control identity and a larger offline remote library.

**Improvements and fixes**

- Group media devices by type and distinguish alternate codes.
- Adapt the Android app icon.

### [0.1.0](https://github.com/NittinChughani/AirTrol/commit/6e4a423)

**New**

- Initial Android and iOS Flutter app, mobile screenshot gallery and Neon accounts.
- Initial TV, climate, fan and projector remotes.

**Improvements and fixes**

- Verified Neon authentication and expanded mobile tests during the initial build.

</details>

## See AirTrol in action

<div align="center">
  <a href="https://nittinchughani.github.io/AirTrol/"><img src="https://nittinchughani.github.io/AirTrol/launch.png" width="160" alt="Animated AirTrol launch sequence"></a>
  &nbsp;&nbsp;
  <a href="https://nittinchughani.github.io/AirTrol/"><img src="https://nittinchughani.github.io/AirTrol/television.png" width="160" alt="Television remote controls"></a>
  &nbsp;&nbsp;
  <a href="https://nittinchughani.github.io/AirTrol/"><img src="https://nittinchughani.github.io/AirTrol/ceramic.png" width="160" alt="Ceramic light appearance"></a>
  <p>Launch · First remote · TV controls · Ceramic light</p>
</div>

[Open the full mobile screenshot gallery](https://nittinchughani.github.io/AirTrol/)

## Device support

**2,840 infrared profiles · 919 brand labels · 12 setup categories**.

The current release includes the expanded library and matching options below.

### When a device does not respond

Start with the brand and test a button with the appliance on. AirTrol puts saved configurations first, then built-in shortcuts and profiles with more controls. Only a tap sends a command. Confirm the visible result before saving.

- **Try shared codes** appears after the brand list runs out when another brand in that category shares at least two distinct, similarly timed commands. These suggestions still need testing.
- **Try universal codes** is also available when a brand is missing. It cycles through brands in the same category before returning to other models. Use **Check IR transmitter** to check Android hardware and the current signal frequency.
- **Learn with a Broadlink hub** uses Home Assistant and the original remote. Any compatibility report is optional. Review the four fields before sending. Normal infrared use works offline.

Explore [the full profile catalog](docs/models.md). Categories include TVs, air conditioners, fans, projectors, smart boxes, set-top boxes, satellite receivers, A/V receivers, DVD players, cameras, computers and smart lighting.

| Connection | What to know |
|:---|:---|
| Infrared | Compatible Android IR emitter required. Supported signals can also be sent through a Broadlink hub connected to Home Assistant. |
| Network | Supported devices and Home Assistant integrations require their own authorization. |
| Bluetooth trackpad | Compatible Android 9+ phones can act as a mouse for a paired host. |

Compatibility depends on the model, region and hardware. Infrared commands do not confirm a device’s power state. Only control equipment you have permission to use.

## Get started

1. [Download the latest signed APK](https://github.com/NittinChughani/AirTrol/releases/latest) and install it on Android.
2. Open AirTrol and tap **Add a device**.
3. Choose the category and brand, then confirm the test command that works.
4. Save your remote. Guests can keep two remotes. A free account unlocks additional devices and optional backup.

**Upgrading from a signed 0.5.x release?** Install 0.6.0 over your existing app to retain remotes and settings. Debug builds may use a different signature.

AirTrol supports Android and iOS development with Flutter. The public APK is for Android. The gallery displays mobile screenshots and is not a browser remote.

## Account and privacy

Sign in with Google or verify an email address using a six-digit code. Local remotes remain available to guests. Optional Neon backups exclude connection secrets and device addresses. Sharing transfers a remote configuration using a one-time code.

<details>
<summary><strong>Controls and connection details</strong></summary>

## Gesture and network controls

- A remote with four direction keys has a **Swipe pad**. Swipe to send a direction and tap to select where supported.
- **Bluetooth trackpad** is for Android 9 and later phones with Bluetooth HID Device support. Pair the phone in Bluetooth settings with a computer or another device that accepts Bluetooth mice. Approve the pairing on both devices, then select the paired host in AirTrol. The pad supports pointer movement, tapping, two-finger scroll, mouse buttons, US keyboard text and slide controls. Closing the pad ends the input session. The Bluetooth address stays on this phone.
- On either phone platform, Computer supports media controls for a PC already set up as a Home Assistant media player. iOS currently has no Bluetooth mouse output. AirTrol does not stream the desktop or install a background agent.
- Use an HTTPS Home Assistant server you trust. **Find on my server** lists matching entities after authentication. Use a paired Android TV Remote entity for smart TV navigation, or a supported ONVIF camera for relative pan, tilt and zoom. The camera preview requests a fresh frame approximately once per second for up to a minute while open. The app closes the preview when backgrounded. Support depends on the camera, server and integration.

A profile can refer to a family of appliances or to an original remote. The counts indicate available code sets. Physical compatibility varies by model, region and phone hardware.

### Original built-in remotes

| Profile | Connection | Controls |
| --- | --- | --- |
| Sony BRAVIA with IRCC-IP | Local Wi-Fi on iOS or Android | Navigation, volume, channel, input and power |
| LG TV, NEC 04 FB | Android 38 kHz emitter | Directional pad, volume, channel and TV keys |
| LG 28-bit AC | Android 38 kHz emitter | Cooling from 16 to 30 °C, four fan settings and off |
| Atomberg fan, 00 F3 | Android 38 kHz emitter | Five speeds, boost, light, sleep, timer and power |
| BenQ W1070 | Android 38 kHz emitter | Menu, direction, input, aspect and power |

These profiles need validation on real appliances. Each test sends one command at your request. An IR transmission cannot confirm appliance state. AC values describe the next command. The power icon on the AC screen sends Off.


</details>

<details>
<summary><strong>Build and test locally</strong></summary>

### Development setup

1. Open the project in Android Studio with Flutter 3.50.4 and its Android toolchain. For iOS use a Mac with Xcode and select your development team in Runner and the widget extension.
2. Get dependencies from the IDE, select a connected phone and run lib/main.dart.
3. Choose a profile. To use BRAVIA, enable IP control and configure a pre-shared key on your own TV. Enter its private IPv4 address and the key. Sony IRCC-IP sends that key over unencrypted local HTTP. Use only a trusted home network and a dedicated key.
4. Confirm the command, then save the remote. Use the device menu to favorite or remove it.

Guests can add two devices. A free AirTrol account allows additional devices. Signing out preserves saved remotes on this phone. The limit is enforced locally. Profile provides optional manual backup and restore. Passwords go to Neon Auth over HTTPS. Session credentials and local profiles use platform secure storage. Never commit signing keys, database credentials, TV keys or session cookies.

Use **Continue with Google** to start the system account flow. The release build keeps retries inside the native flow. Use the same sign-in method on each phone. Native Google and email sign-in have separate backup libraries even when the email addresses match. Email and password users must verify their email with the six-digit Neon code before AirTrol accepts a session. A pending registration alone does not unlock an account. If you registered before verification was required, sign in to receive a code. Check spam for messages from Neon Auth. AirTrol uses its own Google OAuth project. Neon Auth handles email verification and delivery.

The [mobile session service](backend/mobile/service.mjs) verifies Google ID tokens against Google’s signing keys and the AirTrol web client ID. It assigns each verified Google subject its own backup library and issues a 30-day session. The database stores only a digest of the random session token. Signing out clears the phone’s copy and attempts server revocation. Existing email and browser sessions continue to use Neon Auth.

For a separate deployment, apply [the library schema](backend/library.sql) and [the mobile migration](backend/mobile/sessions.sql) to a Neon database with Neon Auth enabled. Deploy the bundled Node.js handler built by [Mobile sessions](.github/workflows/sessions.yml) as a Neon function with the database connection and the same public `GOOGLE_SERVER_CLIENT_ID`. Point the app and the live checks at your own endpoints. Keep the database connection string on the server.

For local builds, pass the Web OAuth client ID as `GOOGLE_SERVER_CLIENT_ID` and the iOS client ID as `GOOGLE_IOS_CLIENT_ID` in Flutter's Dart defines. Set the same environment variables when running [the iOS scheme setup](tool/google_config.py) before the iOS build. Register the Android package and the SHA-1 of the certificate used to sign your build in Google Cloud. Local builds without client IDs use the browser flow. The Google client secret belongs only in the Neon provider settings.



Flutter analysis and tests run in [Mobile checks](.github/workflows/mobile.yml), alongside Android release and iOS compilation. GitHub Pages publishes screenshots generated by Flutter widget tests. Release signing happens offline. The release workflow verifies the signed APK and publishes its SHA-256 checksum.

Before a store launch, test real account consent and email delivery, account recovery and deletion, physical remotes, local networking and secure storage on both platforms. iOS BRAVIA setup currently requires manual entry.

</details>

<details>
<summary><strong>Daily use and integrations</strong></summary>

- Home shows the last remote, favorites, recent remotes and up to three routines. Devices organizes the entire library by room. Local history and appearance stay on this phone.
- Routines lets you create, edit, confirm, run and stop sequences. Switching tabs stops the remaining commands.

- Pin a favorite to open it from the home screen widget. Long-press the app icon for up to four favorite remotes, subject to launcher limits. Opening a shortcut never sends a command.
- Customize the key order, labels and two- or three-column layout from the device menu. Create a routine with up to 20 actions and pauses of 0–10 seconds. Keep the app open while it runs. Stopping cancels remaining commands.
- For WLED lights, enter the controller’s private IPv4 address on a trusted network. For Home Assistant, use your HTTPS server, a dedicated access token and a light or media player entity.
- On either platform, a compatible Broadlink hub connected to Home Assistant can learn named IR keys or transmit supported imported catalogue signals. Enter the remote entity and test a command. Direct IR requires an Android emitter.
- In Profile, back up devices, layouts and routines to Neon. Restore merges by device ID and routine name. Backing up replaces the previous snapshot. The [database setup](backend/library.sql) requires the Neon Data API and authenticated role.
- Choose **Share a copy** to transfer one remote to another signed-in user. A code expires in 24 hours or on first redemption. Sharing uses original key labels. Deleting the backup and unused codes leaves local and previously redeemed copies intact. Server addresses, tokens, entity IDs and TV keys stay on the phone. Reconnect network devices after importing on another phone.

</details>

## Remote sources

[SmartIR](https://github.com/smartHomeHub/SmartIR/tree/3dca407e3c475b57c02c08b97ae521a4ef0bbf43) ([MIT](assets/SmartIR-LICENSE)) and selected [Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB/tree/677dcea60a8bcfb4071062bbb6bf518768505628) contributions ([CC0](assets/Flipper-IRDB-LICENSE)) supply the additional signals. The importer excludes paths and duplicate file contents from the [earlier snapshot](https://github.com/Lucaslhm/Flipper-IRDB/tree/2319685f2cbf0cd3f809609622cade14d24fb819), as well as third-party converted collections.

The independent [OpenInfrared pack](assets/openir) contains [OpenInfrared database](https://github.com/openinfrared/database/tree/31929ce275a9addc79d13ef3ca559974ff89e4ec) sources under [GPL v2](assets/openir/LICENSE.txt). AirTrol includes the original JSON mappings inside each gzip member alongside a filtered display-key map. The data have been selected, indexed, relabeled and compressed for this release. The source extractor is in [expand.py](tool/expand.py). Use its `--export DIRECTORY` option to recover the input JSON, or pass the extracted upstream directory to regenerate the pack.

The camera supplement uses a post-cutoff Hayear capture, [Sony camera protocol measurements](https://gist.github.com/fastriker/ff15703ee156ebfac8db45e356fd9c22) and [Pentax timing information](https://www.edn.com/ir-interval-timer-for-pentax-dslr-camera/). Rebuild with [cameras.py](tool/cameras.py) and the Flipper snapshot, then use [models.py](tool/models.py) after all packs to regenerate the model list and reporting allowlist. Run [compatibility.py](tool/compatibility.py) last to rebuild the offline related-code index.

The importer supports two SmartIR Xiaomi-controller formats (packed timing tables and compressed pulse lists), learned Pronto frames with an unpaired final mark, and reviewed category assignments in [families.json](tool/families.json). These are independently sourced profiles. AirTrol does not include Xiaomi’s private Mi Remote database.

To rebuild the original assets, run [the catalogue builder](tool/catalog.py) with those three extracted directories in order. It writes an index, individually compressed command sets and the model list. The test suite decodes every indexed signal and checks the timing bounds without sending IR.

## Protocol notes

- [Android ConsumerIrManager](https://developer.android.com/reference/android/hardware/ConsumerIrManager)
- [Sony IRCC-IP](https://pro-bravia.sony.net/remote-display-control/ircc-ip/)
- [LG signal reference](https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_LG.h)
- [Atomberg fan capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Fans/Atomberg/Atomberg_fan.ir) and [BenQ projector capture](https://github.com/Lucaslhm/Flipper-IRDB/blob/main/Projectors/BenQ/BenQ_W1070.ir) from CC0 Flipper-IRDB

---

<div align="center">
  <a href="https://github.com/NittinChughani/AirTrol/releases/latest"><strong>Get AirTrol for Android</strong></a>
  &nbsp; · &nbsp;
  <a href="https://nittinchughani.github.io/AirTrol/">Mobile gallery</a>
  &nbsp; · &nbsp;
  <a href="https://github.com/NittinChughani/AirTrol/issues">Report an issue</a>
</div>
