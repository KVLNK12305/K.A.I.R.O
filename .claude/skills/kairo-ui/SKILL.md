---
name: kairo-ui
description: Design and build K.A.I.R.O. screens, components and motion. Use when adding or restyling a screen, widget, chart, animation or gesture.
---

# Screens and motion

## Two looks, on purpose
- **Money, Time, Gym, Ask and Settings** (`features/finance`, `time`, `workout`, `assistant`, `profile`): tokens in `finance/widgets/money_style.dart`. Pure black, solid colour blocks, pills, Anek Latin
  throughout. Amounts use `Money.rupees` or `BigAmount`.
- **Everywhere else:** `core/theme/kairo_design_system.dart`: `KairoTheme`, `KairoCard`, `KairoButton`, `KairoEmptyState`.

`app_theme.dart` is older; don't add to it. Use tokens instead of one-off colours and sizes. Look for an existing component first.

## Before building
For a new screen or a redesign, give a short plan and get a yes: what the user comes here to do, the one thing they see
first, the order of the rest, and the states. Small fixes don't need this.

## Building
- One strong focal point per screen. Use type, space and proportion before effects.
- Colour carries meaning. Avoid glow, blur, grids of identical cards and all-caps labels.
- Cover loading, empty, error and disabled. An empty screen says how to fill it.
- Touch targets at least 48 dp, with semantics on anything custom. Never use colour alone to tell things apart.
- Must fit a small phone with large text. The floating dock covers the bottom, so leave room above it.
- Plain labels: say what a button does.

## Motion
- Animate only to show what changed or where something went. Prefer implicit animations; dispose every controller.
- Usually 150–300 ms, and it can be interrupted.
- When `MediaQuery.disableAnimationsOf(context)` is true, jump to the end state. Older screens don't do this yet; add it when you touch them.
- Don't animate large blurred or repainting areas, or anything during scrolling.

## Finish
Run `flutter analyze`, add a widget test for the main action, and one for a small phone with large text. Then use `visual-qa`.
