---
name: data-safety
description: Protect the private data in K.A.I.R.O. Use when touching API keys, permissions, storage, backups, logs, exported Android components, imported files or any new network connection.
---

# Data safety

The app holds bank messages, balances, contacts, sleep and personal notes. The repo is public.

## Rules
- SMS bodies, contacts and payments never leave the phone, and never go in logs or error messages.
- Before sending anything to an AI or web service, check exactly what is in the request. Money and message text stay out
  unless the user agrees to it.
- The Ask page can read only what `AssistantSource` lists. A new source or field needs the user's yes and a line in
  `assistant_test.dart`. The model only proposes; nothing is saved before the user approves it.
- No secrets in code, tests, the APK or git. `--dart-define-from-file` compiles values into the app, so it is for development only.
- An exported receiver, service or activity can be called by any app on the phone. Check who is calling, or don't export it.
- Ask for a permission when the feature needs it, explain why, and keep working when it is refused.
- Treat CSV files, backups, notifications and intents as untrusted: check them, and never crash or half-save.
- `allowBackup` stays off. A restore must reject a bad file without touching existing data.

## Before a commit
Check the staged changes for keys, phone numbers, account digits, references and balances copied from real messages.

## Reporting
Give severity, the evidence (file and line), what could happen, and the fix. Never print a secret's value. Say what is
still at risk; encryption alone doesn't make something safe.

## Known gaps
Keys entered in Profile are encrypted with Android's Keystore (`secret_store.dart`), but a rooted phone or code running
inside the app can still use them. Add new keys to `SecretStore.all`, never to SharedPreferences.
