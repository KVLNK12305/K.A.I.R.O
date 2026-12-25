---
name: money
description: Rules for K.A.I.R.O.'s money code. Use when changing how bank SMS, payment notifications or CSV statements are read, or accounts, balances, transfers, refunds, tags, analytics or a future Kite connection.
---

# Money

## How a payment gets in
1. `KairoFinanceInbox.kt` filters SMS and notifications on the phone.
2. `AndroidNotificationAdapter.readMessage` tries the formats the user taught, then `PaymentNotificationParser`.
3. `PaymentResolutionEngine.resolveSingle` finds duplicates, matches the account, tags and saves.
4. `AccountBalanceService.refresh` recomputes balances from the last balance the bank quoted.

CSV statements join at step 3 through `CsvPaymentAdapter`. Shop names and automatic tags live in `MerchantRules`.

## What must stay true
- **Bank-agnostic:** read a message by its parts. Never add a rule for one bank's name.
- **Unsure means ask:** a message that might be a payment goes to the user. Don't guess, and don't drop it silently.
- **Two payments stay two.** Merge only on a shared reference, or when nothing in the messages tells them apart.
- **One payment stays one,** even when the app, the live SMS and the inbox all report it.
- **Direction is about this account.** Refunds, reversals, payouts and incoming transfers are money in.
  "Will be", "if failed" and "requested" mean nothing has moved.
- **Transfers between own accounts** are neither income nor spending.
- **The user's word wins:** never overwrite a name, tag or type they chose, or bring back a payment they deleted.
- **Chats and emails aren't evidence:** only payment and bank apps' notifications count, and only bank SMS sets a balance.
- The order messages arrive in never changes the balance.

## When changing the reader
- Keep the Kotlin filter in step with the Dart parser. A message Kotlin drops never reaches Dart, and Dart tests won't show it.
- Raise `_readerVersion` in `financial_ledger_service.dart` so saved messages are read again, and check `rereadSaved()` handles the change.
- Match short words as whole words: "ola" is inside "Chocolate".
- Add the message, with invented details, to `test/money_edge_cases_test.dart`. Run `bank_agnostic_test.dart` too.

## Known limits
- Amounts are stored as rupees in doubles, which hold whole paise exactly. Adding them is what drifts, so never use
  `+`, `-`, `+=` or `fold` on money: use `addMoney`, `subtractMoney` and `sumMoney` from `paise.dart`.
- Foreign-currency card payments are skipped without telling the user.

## Kite, if it is ever added
Read-only, through a trusted backend that holds the secret. No trading, ever. Charts describe spending; they don't give advice.
