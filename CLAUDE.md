# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

```sh
# Regenerate .xcodeproj after any project.yml change
xcodegen generate

# Build for simulator
xcodebuild -project Tabung.xcodeproj -scheme Tabung \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build

# Run unit tests (TabungTests: domain math, PotPace, PotDeadline, PotHistory, SplitSuggestion, DeadlineSplit, MonthlySummary,
# TransactionFilter, FilterTotals, TransactionEditing, PotDeletion, PotRestoring, PotTransfer, PotSpending, AccountEditing, AccountReconciling, LedgerCheck, CSV, Backup)
xcodebuild test -project Tabung.xcodeproj -scheme Tabung \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

# Open in Xcode
open Tabung.xcodeproj

# Regenerate app icon
swift scripts/GenerateIcon.swift
```

**Prerequisites:** Xcode 16+, XcodeGen (`brew install xcodegen`), iOS 17+ deployment target.

If code signing complains about extended attributes (common with cloud-synced files):
```sh
xattr -cr Tabung build Tabung.xcodeproj
```

## Architecture

The codebase has a strict two-layer split:

**Domain layer** (`Sources/Domain/`) — pure Swift, no frameworks:
- `Models.swift`: Value-type snapshots (`AccountSnapshot`, `PotSnapshot`, `TransactionSnapshot`, `AllocationItem`) used exclusively by the calculator. No SwiftData or SwiftUI imports.
- `MoneyCalculator.swift`: All balance math: `potBalance`, `accountBalance`, `unallocatedBalance`, `totalAllocated`, `potPace` (money to go, recent monthly rate, months to target), plus `violations` / `newViolations` for checking edits. This is intentionally portable for a future Android/KMP port.
- `TransactionFilter.swift`: kind / pot / text-and-amount search used by the Transactions list.
- `FilterTotals.swift`: `filterTotals` adds up the transactions a filter shows (count, money in, spent) for the totals row at the top of the Transactions list.
- `MonthlySummary.swift`: per-month money in, spent and net saved into pots (Monthly Summary sheet), plus `topUpAmount`.
- `MonthlyAverages.swift`: `monthlyAverages` gives the average month (money in, spent, into pots) over up to three complete months (Monthly Summary).
- `YearSummary.swift`: `yearSummary` adds up a calendar year's monthly summaries for "This year so far" in the Monthly Summary.
- `SpendingChange.swift`: `spendingChange` compares a month's spending with the month before (Monthly Summary).
- `PotProjection.swift`: `PotPace.projectedFinish` turns months-to-target into a date (pot detail).
- `SavingsRate.swift`: `MonthSummary.savingsRatePercent` is the share of a month's money in that went into pots (Monthly Summary).
- `SavingsStreak.swift`: `savingsStreak` counts consecutive months with net savings into pots (Monthly Summary).
- `TopSpends.swift`: `topSpends` groups a month's spends by note for "Biggest spends" in the Monthly Summary.
- `SpendTrends.swift`: `spendTrends` compares each top spend with the same note the month before (Monthly Summary).
- `BestSavingMonth.swift`: `bestSavingMonth` finds the month a pot gained the most (pot detail).
- `TopUpReminderSchedule.swift`: the day-of-month and time for the optional monthly top-up reminder (scheduled by `Features/Settings/TopUpReminder.swift`).
- `PotDeadline.swift`: months left until a pot's target date and the monthly amount needed to get there.
- `PotHistory.swift`: one pot's transactions with the change and running balance after each (pot detail screen).
- `SplitSuggestion.swift`: `repeatSplit` fits the previous deposit's pot split to a new amount ("Last split" on Add Money).
- `DeadlineSplit.swift`: `deadlineSplit` gives each pot with a target date its monthly need, in list order while the deposit lasts ("On track" on Add Money).
- `Runway.swift`: `runway` estimates how many months Unallocated lasts at the recent average monthly spend (Unallocated row on the home screen).
- `NoteSuggestions.swift`: `noteSuggestions` ranks past spend notes for the tap-to-fill chips on the spend form.
- `LedgerCheck.swift`: `ledgerIssues` audits an account's history (negative balances, over-allocated deposits, bad amounts, unknown pots); shown in Settings → Check my data.
- `SpendingBudget.swift`: `budgetUsage` compares a month's spending with the optional monthly budget set in Settings (Monthly Summary); `dailyAllowance` turns what is left into an amount per day for the rest of the current month.
- `BehindSchedule.swift`: `monthlyShortfall` is how much more per month a pot with a target date needs than it has recently gained ("Behind by" on the pot row).
- `PotExcess.swift`: `excessAmount` is how much a pot holds above its target; pot detail offers "Release extra" (an ordinary move out of the pot, pre-filled).
- `Reconciliation.swift`: `balanceAdjustment` works out the deposit or spend that makes Tabung's balance match the bank's.

**Persistence layer** (`Sources/Models/`) — SwiftData `@Model` classes:
- `Account`, `Pot`, `Transaction`, `Allocation` are the persisted entities.
- `Snapshots.swift` bridges them: each `@Model` has a `.snapshot` computed property that maps to the value types, and convenience properties (`balance`, `unallocated`, `totalInPots`) that call `MoneyCalculator` via the snapshot.

**Key invariant:** Pot balances are never stored — they are always recomputed from transaction history. Never write a "set balance" operation; always add a transaction.

**Editing history:** Edits and deletions of past transactions go through `Sources/Models/TransactionEditing.swift`. It tries the change on an `AccountSnapshot` copy first and refuses it if `MoneyCalculator.newViolations` reports a pot or Unallocated pushed below zero (or made more negative). Don't mutate or delete `Transaction`s directly from views.

**Deleting pots:** Goes through `Sources/Models/PotDeletion.swift`. Any money left in the pot moves back to Unallocated through a `takeFromPot` transaction ("Closed pot: …"). A pot with history is archived (`isArchived`), not removed, so past transactions keep its name and allocations. A pot with no history is removed. UI lists use `Account.activePots`; balance math still uses `Account.pots`. `TransactionEditing` refuses any edit that would change an archived pot's balance from zero.

**Restoring pots:** `Sources/Models/PotRestoring.swift` un-archives a deleted pot (Settings → Deleted pots). It writes no transaction; the pot was archived at zero and returns at the end of the list.

**Editing accounts:** Goes through `Sources/Models/AccountEditing.swift`. Name, bank, icon and colour are cosmetic. A new `initialBalance` is checked with the same `TransactionEditing.check` and refused if it would push Unallocated below zero. Deleting an account cascades to its pots, transactions and allocations; the UI confirms with the counts first.

**Matching the bank:** Goes through `Sources/Models/AccountReconciling.swift`. The difference between Tabung's balance and the bank's is added as one "Balance adjustment" transaction (a deposit to Unallocated, or a spend from it). A spend bigger than Unallocated is refused. Never set a balance directly.

**Spending from a pot:** Goes through `Sources/Models/PotSpending.swift`, which saves a `takeFromPot` and a `spend` of the same amount together, so spending still comes from Unallocated. `EntryKind.spendFromPot` is a form-only shortcut for it; there is no stored kind. Moving money between two pots works the same way through `PotTransfer`.

**Funding deadline pots:** `Sources/Models/PotFunding.swift` moves Unallocated money into every pot with a target date (each its monthly need, via `deadlineSplit`) as ordinary `moveToPot` transactions, saved together (home screen → "Fund pots with target dates").

**Backup & restore:** `Sources/Models/Backup.swift` copies every account, pot, transaction and allocation to a JSON `BackupFile` (amounts as decimal strings, never numbers) and puts it back. `Backup.read` checks a file (format, version, readable amounts, unique ids, known pots) without touching the app; `Backup.restore` re-checks it, deletes everything and rebuilds from the file. It does not require balanced books, so damaged data can still be restored and then audited with Check my data. Fields added to the backup types later must be optional. UI: `Features/Settings/BackupControls.swift` (Settings → Data). App settings such as the budget are not included.

**App lock:** Optional Face ID / Touch ID / passcode lock in `Sources/Features/Settings/AppLock.swift`, toggled in Settings (`@AppStorage("appLockEnabled")`) and enforced by `RootTabView` on launch and on return from the background. The Face ID usage string is `INFOPLIST_KEY_NSFaceIDUsageDescription` in `project.yml`; removing it makes Face ID crash the app.

## Money Model

| Transaction kind | Effect |
|---|---|
| `addMoney` | External deposit; `allocations` split across pots, remainder = Unallocated |
| `spend` | Always deducted from Unallocated only |
| `takeFromPot` | Moves money from a pot back to Unallocated |
| `moveToPot` | Assigns Unallocated money into a pot |

`accountBalance` = `initialBalance` + deposits − spends (pot transfers don't affect it).
`unallocated` = `accountBalance` − `totalAllocated`.

## Currency

The app uses Malaysian Ringgit (RM). All money formatting goes through `Sources/Theme/Money.swift`:
- `Money.format(_:)` — display (e.g. "RM 400.00")
- `Money.plain(_:)` — locale-independent for inputs/exports
- `Money.parse(_:)` — strips "RM", commas, spaces before converting
- `Money.evenSplit(_:across:)` — splits a total into N parts, distributing leftover cents to the first pots

Always use `Decimal` (not `Double`) for money values to avoid floating-point rounding errors.

## Project Configuration

The `.xcodeproj` is generated by XcodeGen from `project.yml` — do not edit the `.xcodeproj` directly. Any structural changes (new files, build settings) go in `project.yml`, followed by `xcodegen generate`.
