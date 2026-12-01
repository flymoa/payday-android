# Payday (Local)

[![Tests](https://img.shields.io/badge/tests-306%20passed-success)](test/)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

An offline-first, privacy-focused personal finance manager designed for envelope budgeting, reserve planning, and month-end reconciliation. No accounts, no cloud sync, no tracking, and no external servers.

---

## Key Features

- **100% Offline-First:** Zero network requests. Your financial data stays strictly on your local device.
- **Password-Encrypted Backups:** Full database backup encrypted with user-defined passwords via AES/SQLCipher.
- **Spreadsheet Ready:** One-tap CSV export of all transactions and accounts.
- **Envelope & Reserve Budgeting:** Allocate income to categories, track savings goals, and manage emergency reserves.
- **Informal Credit & Wallet Support:** Multi-wallet tracking (Cash vs. Bank) with built-in debt/credit balance reconciliation.
- **Month-End Reconciliation:** Structured month-close reviews (`opening_balance`, entry validation, and surplus tracking).
- **Trilingual & RTL Support:** Fully localized in **English**, **French (Français)**, and **Arabic (العربية)** with proper Right-to-Left (RTL) layout.
- **Accessible Design:** Tested for large-text accessibility modes up to 200% font scaling across all screens.

---

## Architecture & Tech Stack

- **Framework:** [Flutter](https://flutter.dev) (Dart)
- **Local Database:** SQLite via `sqflite` / `sqflite_sqlcipher` with active Foreign Key enforcement
- **Financial Precision:** Strict integer-cent arithmetic (zero IEEE-754 floating-point rounding errors)
- **Testing:** Comprehensive test suite (300+ unit, integration, and accessibility tests)

---

## Getting Started

### Prerequisites
- Flutter SDK (3.22+ recommended)
- Android Studio / VS Code with Flutter extension
- Android SDK 21+

### Installation & Run

```bash
# Clone the repository
git clone https://github.com/flymoa/payday-android.git
cd payday-android

# Fetch dependencies
flutter pub get

# Run test suite
flutter test

# Run the app in debug mode
flutter run
```

---

## Project Structure

```
payday-android/
├── lib/
│   ├── screens/           # UI screens (Home, Budgets, Reserves, Settings)
│   ├── offline_store.dart # SQLite database layer & migrations
│   ├── finance.dart       # Core financial calculations & reconciliation
│   ├── recurring.dart     # Recurring transaction rules & clamping
│   └── app_preferences.dart # Theme, localization, and lock settings
├── test/                  # Unit, logic, and accessibility tests
├── android/               # Android native host config
└── pubspec.yaml           # Flutter dependencies and assets
```

---

## Privacy & Security

Payday Local does not request or require the `android.permission.INTERNET` permission. Financial data cannot leave your device unless you explicitly export an encrypted backup file or CSV.
