# 🌿 Sage — Premium iOS Finance Tracker

Sage is a high-fidelity, local-first private finance and investment tracking application for iOS. Built using **SwiftUI**, **SwiftData**, and **Swift Charts**, Sage delivers a fully automated ledger, dynamic asset allocation visualizer, and manual cash flow manager—all packaged in a warm-minimalist, matte-charcoal design inspired by modern fintech aesthetics.

<p align="center">
  <img src="RupeeFlow/Assets.xcassets/AppIcon.appiconset/icon.png" width="160" height="160" alt="Sage App Icon" style="border-radius: 36px; box-shadow: 0px 8px 24px rgba(0,0,0,0.4);" />
</p>

---

## ✨ Features

### 📨 1. Zero-Click Automated SMS Parsing
* **Automated Logging**: Seamlessly intercepts incoming transaction SMS alerts using **Apple App Intents** integrated with Siri Shortcuts.
* **Context-Aware Parsing**: Advanced heuristics score multiple amount values in a single SMS. Accurately extracts transaction amounts (like a `₹2,350` contribution) while ignoring total account/passbook balances (like `₹52,282`).
* **Noise Suppression**: Detects and silently ignores credit card bill reminders, utility due notices, and standard self-transfers to prevent artificial spend inflation.
* **Card Suffix Normalization**: Matches up to 6 digit suffixes (e.g. `XX0698` vs `560698`) and normalizes them to the last 4 digits (`0698`) so matching cards are grouped under the same account filter.

### 📊 2. Simplified Investment Portfolio & Cash Flows
* **Money In / Money Out Focus**: Removed complex unit tracking and NAV syncing in favor of tracking actual capital flows.
* **Dynamic Asset Allocation**: An interactive sector donut chart powered by **Swift Charts** dynamically pulls all asset types (`GROWW_STOCK`, `GROWW_MUTUAL_FUND`, `PPF`, `NPS`, `FD`, `Salary`, and custom assets) with no blank categories.
* **Granular Cash Flow Sheet**: Tap any asset row to view its complete deposit/withdrawal timeline with full swipe-to-delete support. Log new capital events instantly.

### 🏝️ 3. In-App Dynamic Island Alerts
* **Interactive Approvals**: When a new transaction is registered, a custom, spring-animated Dynamic Island pill drops down from the safe area.
* **Inline Editor**: Tap the pill to expand it into an interactive card to rename the merchant, approve details, and save the transaction directly into the database.

### 🔄 4. Perpetual Spends Scheduler
* **Recurring Templates**: Schedule templates for rents, SIPs, or subscriptions. 
* **Auto-Posting**: The engine automatically posts transactions once the due date passes and advances the schedule. Managing these templates is simple inside the dedicated Ledger sub-view.

### 🔒 5. Uninstall-Proof Keychain Backups
* Every local transaction database change triggers an encrypted JSON backup stored securely in the **iOS Keychain**, ensuring your entire transaction ledger is preserved and automatically restored upon re-installation.

---

## 🎨 Design System

Sage follows a premium warm-minimalist dark theme:
* **Matte Charcoal Canvas (`#0B0C0E`)**: A deep, neutral background replacing typical high-contrast blues or absolute blacks.
* **Warm Matte Containers (`#121517`)**: Frosted glass elements with low-opacity white borders (`rgba(255,255,255,0.04)`) and soft studio dropshadows.
* **Core Pastel Palette**:
  - 🟢 **Pastel Sage Green (`#A6D2C4`)** for positive status indicators, active filters, and tabs.
  - 🍑 **Warm Peach/Pink (`#E9C4BC`)** for negative delta indicators, card labels, and alerts.
  - 🟡 **Pastel Yellow/Gold (`#EAD5A0`)** for total valuation counts and successes.

---

## 🛠️ Tech Stack
* **Framework**: SwiftUI (iOS 17+)
* **Database**: SwiftData (backed by encrypted SQLite containers)
* **Visuals**: Swift Charts (using SectorMark and AreaMark views)
* **Automation**: App Intents (SiriKit integrations)
* **Live Activities**: ActivityKit (Dynamic Island background status alerts)

---

## 🚀 Setup and Simulation

### Requirements
* macOS running Xcode 16.0 or higher.
* iOS Simulator or physical device running iOS 17.0+.

### Building & Running
1. Open the project folder in Xcode: `RupeeFlow.xcodeproj`.
2. **Important**: Change the active scheme in the top-left dropdown from **RupeeFlowWidgetExtension** to **RupeeFlow** (the main app target).
3. Clean the project (`Cmd + Shift + K`) and click **Run** (`Cmd + R`).

### Siri Shortcuts Setup
1. Open the **Shortcuts App** on your iOS device/simulator.
2. Under **Automations**, create a new automation triggered when an SMS is received containing keywords like `debited`, `spent`, `UPI`.
3. Set the action to **Process SMS in Sage**, passing the SMS text body.

### Simulating SMS Inputs
You can simulate incoming transactions inside the simulator sandbox by writing raw SMS text to a file:
```bash
# Locate the app sandbox
CONTAINER=$(xcrun simctl get_app_container booted personal.RupeeFlow data)

# Simulate a Credit Card spend
echo "Spent INR 350 Axis Bank Card no. XX7246 24-05-26 23:25:00 IST STARBUCKS COFFEE Avl Limit: INR 205000" > "$CONTAINER/Documents/mock_sms.txt"

# Simulate a UPI transaction
echo "Spends of INR 150.00 debited from HDFC Bank A/c xx1234 on 24-05-26 to GPAY*CHAIPUR UPI Ref 392817264" > "$CONTAINER/Documents/mock_sms.txt"
```
*The app intercepts this file on launch or in the background, parses the transaction, and drops down the Dynamic Island alert.*

---

## 🔒 Privacy & Local Security
All data parsed, saved, or logged is stored **100% locally** on your device's filesystem and secure enclave. Sage runs entirely offline with no external network requirements.
