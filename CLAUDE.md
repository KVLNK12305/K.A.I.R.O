# K.A.I.R.O.

A personal, offline-first Android app (Flutter): today's plan and focus, money, workouts, Gita, projects.
One user, real data on their phone, public GitHub repo.

## Stack: keep it
- Flutter 3.50.4, Riverpod, Isar (`isar_community`), plain `Navigator`. Don't move to Drift or GoRouter.
- No backend. Data stays on the phone unless the user connects a service.
- Material comes from `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Ask before adding a package or changing the architecture.

## Layout
- `lib/features/<name>/`: screens and their widgets
- `lib/core/services/`: logic and database access. Keep it out of widgets.
- `lib/core/models/`: Isar collections; `*.g.dart` is generated
- `android/app/src/main/kotlin/com/kairo/app/`: SMS and notification capture, home-screen widgets
- `test/support/test_isar.dart`: opens a real temporary Isar for tests

## Commands
```bash
flutter analyze
flutter test -j 4                # Run once for the whole suite; it already runs files in parallel
flutter test test/some_test.dart
dart run build_runner build --delete-conflicting-outputs   # After changing a model
flutter build apk --debug --target-platform android-arm64
```
The user runs the app on their phone with `flutter run`. Ask before installing or clearing anything there.

## Rules
- Never run more than one `flutter test` process at a time: no background shards or `&` loops. Use a single `flutter test -j 4`. Parallel runs exhaust RAM and crash the desktop.
- Don't run `dart format` on existing files: the code isn't formatted that way, so it buries the real change.
- Existing data must survive every change. A new Isar collection goes in `kairoIsarSchemas` and, if it holds user
  data, in `backup_export_service.dart`, with a backup test.
- Tests, screenshots and commits use invented names, numbers and messages, never ones the user pasted.
- Fix a bug with a test that fails without the fix.
- Say what was checked and how. Widget tests and pictures from them aren't a check on the phone.
- Work on a branch. Commit or push only when asked.

## Skills
`money` for anything touching payments, `kairo-ui` for screens and motion, `visual-qa` to review a screen,
`data-safety` for keys, permissions, storage and new connections.
