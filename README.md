# Tabung 🪙

A native iOS savings-pot tracker. Split one bank balance into multiple
savings pots — so your **Car** and **House** savings stay separate even
though they live inside the same account.

Deposit RM800? Tell the app "Car RM400, House RM400" and it remembers the
split forever.

## The money model

| Action | What happens |
|---|---|
| **Add Money** | Deposit split across pots; remainder goes to **Unallocated** |
| **Spend** | Always comes out of Unallocated only (pots are "locked") |
| **Move Out of Pot** | Deliberately move money from a pot back to Unallocated |
| **Move Into Pot** | Assign previously unallocated money to a pot |

Every pot balance is **computed from transaction history** — never typed in
by hand — so it always reconciles with the account.

## Architecture

```
Tabung/Sources/
├── Domain/        # Pure value types + MoneyCalculator — no UI, no persistence.
│                  #   (intentionally Android-portable: same logic ports to KMP/Kotlin)
├── Models/        # SwiftData @Model classes + snapshot mapping
├── Theme/         # RM formatting, hex colours, picker options
├── Components/    # ProgressRing, PotRow, TransactionRow
├── Features/      # Savings home, transaction entry (split allocator),
│                  # transactions list, accounts, settings
└── Seed/          # First-launch demo data (Car + House scenario)
```

## Prerequisites

- Xcode 16+ (built & tested on Xcode 26.6)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build & run

```sh
# 1. Regenerate the .xcodeproj after any project.yml change
xcodegen generate

# 2. Build for the simulator
xcodebuild -project Tabung.xcodeproj -scheme Tabung \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build

# or simply open in Xcode and hit Run
open Tabung.xcodeproj
```

### Running on your iPhone

1. Open `Tabung.xcodeproj` in Xcode.
2. Select the **Tabung** target → *Signing & Capabilities* → choose your
   **Team** (a free Apple ID works; apps must be re-signed every 7 days, a
   paid account removes that).
3. Plug in your iPhone (iOS 17+), pick it as the run destination, and press
   **Run**.

> If code signing ever complains about "resource fork / Finder information"
> (files synced by cloud drives), clear the extended attributes first:
> `xattr -cr Tabung build Tabung.xcodeproj`

## Regenerating the app icon

```sh
swift scripts/GenerateIcon.swift
```

## Roadmap ideas

- Home Screen widget with pot progress
- iCloud sync (CloudKit)
- Editing / deleting pots (transactions can already be edited and deleted)
- Android port (the Domain layer is already framework-free)
