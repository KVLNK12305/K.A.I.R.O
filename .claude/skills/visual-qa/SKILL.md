---
name: visual-qa
description: Review how a K.A.I.R.O. screen actually looks, from rendered pictures or a user's screenshot. Use after changing a screen or when asked to critique one.
---

# Visual QA

## Get a picture first
Money, Time, Gym, Ask and Settings can be rendered by their tests (`test/*_page_test.dart`; new ones use `test/support/pages.dart`):
```bash
FLUTTER_ROOT=$HOME/development/flutter-3.50.4 KAIRO_SHOTS=<empty scratch folder> flutter test --update-goldens test/money_page_test.dart
```
Look at each picture with Read. For other screens, add the same option to their test or ask the user for a screenshot.
With no picture, say so and review only the code. Never describe a screen you haven't seen.

## Check
1. Is it obvious what matters most?
2. Spacing, alignment, cut-off or wrapped text
3. Contrast, and meaning that relies on colour alone
4. Charts: readable labels, sensible scale, one-item and empty cases
5. Touch targets, semantics, small phone, large text
6. Long names, large amounts (₹1,00,00,000), Hindi and other scripts
7. Loading, empty, error and disabled states
8. Does it match its section's look? (see `kairo-ui`)

## Report
Rank as blocker, major, moderate or polish. For each: what is wrong, where, and the fix. Keep what you saw apart from what you assume.
