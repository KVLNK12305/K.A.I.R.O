# K.A.I.R.O.

> **168 HOURS. NOTHING MORE. NOTHING LESS.**

K.A.I.R.O. is not a to-do list. It is a brutalist Life OS and personal command center engineered for absolute self-accountability.

Built on the Neo-Pastel Editorial Bento Design System. Zero friction. Maximum aura.

---

## ⚡ CORE TENETS

- **The Ledger:** You get 168 hours a week. Where are they going? K.A.I.R.O. demands answers.
- **Cost of Delay:** Procrastination mapped directly to financial loss.
- **Deep Work Telemetry:** Live WakaTime, GitHub hooks, and Focus Modes integrated at the core.
- **Automation Node:** Background broadcast receivers silently log your expenses from Ivy Wallet.
- **Energy Gauntlet:** Your active peaks, quantified. Complete them, or fail the day.

---

## 🛠️ THE STACK

- **Engine:** Flutter (Material 3 UI).
- **Brain:** Isar (On-Device DB. Fast. Offline. Brutal).
- **State:** Riverpod.
- **Integration:** Android Native AppWidgets & MethodChannels for absolute system control (Digital Wellbeing, DND).

---

## 🚀 INITIATE

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run --release
```

Requires Flutter 3.50.4 (stable), JDK 17 and Android SDK 37. Gradle 9.5.0, AGP 9.3.1 and Kotlin 2.4.20 are the newest versions Flutter 3.50 supports, so upgrade them together with Flutter.

Release builds are signed with this machine's `~/.android/debug.keystore`. A build signed with a different key can't update an installed app, and uninstalling deletes its data, so make a backup first in **Profile → Back up**.

The Groq API key is entered at runtime in **Profile → Settings**. For local development you can instead copy `.env.example` to `.env` and run `flutter run --dart-define-from-file=.env` — values passed this way are compiled into the binary, so never do this for a build you distribute.

---

> *"Ascension requires introspection. Overcoming is mandatory."*
