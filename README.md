# Ledger — Native SwiftUI Personal Finance iOS App

> **Developed by [`rushil_prj`](https://rushilprj.vercel.app)** · GitHub: [`@rushilprj`](https://github.com/rushilprj) · Native iPhone SwiftUI App

A native iPhone personal finance, budgeting, and wealth-tracking application crafted with **SwiftUI**, **Swift Charts**, **Vision OCR**, **Core Data**, and **LocalAuthentication**.

---

## Key Features

### 1. Overview Dashboard & Swift Charts Analytics
* **Hero Balance Card**: Live Net Balance, Monthly Income, Monthly Expense, and Savings Rate KPI pills.
* **7-Day Cashflow Chart**: Interactive **Swift Charts** grouped bar visualization comparing daily Income vs Expense.
* **Category Spending Donut**: Interactive `SectorMark` donut breakdown with tap-to-inspect slices.
* **Financial Health Score**: Dynamic 20–100 health score computed from savings rate, budget compliance, and active goal contributions.

### 2. Activity Feed & Rich Transaction Composer
* **Grouped Ledger Feed**: Day-grouped transaction list (`Today`, `Yesterday`, etc.) with category icons, recurring badges, and net balance calculation.
* **Search & Filters**: Instant filter across merchants, notes, categories, and transaction type (`All`, `Expenses`, `Income`) plus trailing swipe-to-delete.
* **Quick Amount Composer & Receipt OCR**: Add/edit expense and income entries with `+10 / +50 / +100 / +500` quick pills or **Auto-Fill from Receipt Photo** powered by Apple's **Vision** text recognition (`VNRecognizeTextRequest`).

### 3. Budgets & Savings Goals Planner
* **Category Budgets**: Monthly spending limits across expense categories with real-time progress bars and threshold warnings.
* **Savings Goals**: Goal cards (Emergency Fund, Travel, Hardware Upgrades) with progress rings and instant contribution logging.

### 4. Security, Multi-Currency & Customization
* **Biometrics & PIN Lock**: Face ID / Touch ID (`LocalAuthentication`) and customizable 4-digit PIN gate with shake feedback.
* **Multi-Currency**: Instant formatting across **USD (`$`)**, **INR (`₹`)**, **EUR (`€`)**, **GBP (`£`)**, and **JPY (`¥`)**.
* **Privacy & Themes**: Toggle **Hide Balances**, switch between **System / Light / Dark** modes, and customize **6 Accent Colors** (*Indigo*, *Emerald*, *Coral*, *Amber*, *Violet*, *Cyan*), plus **CSV Export** via `ShareLink`.

---

## How to Run in Xcode

1. Clone the repository:
   ```bash
   git clone https://github.com/rushilprj/ledger.git
   ```
2. Open `./Ledger.xcodeproj` in **Xcode**.
3. Select an iOS Simulator (e.g., **iPhone 17 / 18 Pro**).
4. Press **Run** (`⌘ + R`).

---

## Project Structure

```text
Ledger/
├── Ledger.xcodeproj/
├── Ledger/
│   ├── LedgerApp.swift          # App entry & Core Data persistence container
│   ├── ContentView.swift        # Auth/Main router & Liquid Glass 4-tab bar
│   ├── Models.swift             # Transactions, Budgets, Goals, DataStore & metrics
│   ├── TransactionsService.swift # Plaid JSON parser & Vision ReceiptOCRExtractor
│   ├── AuthViewModel.swift      # Biometrics (LocalAuthentication) & PIN lock state
│   ├── ThemeViewModel.swift     # Theme, 6 Accent Presets, Currency & Privacy mode
│   ├── Persistence.swift        # Core Data stack
│   ├── PersistenceManager.swift # Async Core Data importer pipeline
│   └── Views.swift              # Dashboard, Activity, Budgets, Goals, Settings & Auth
├── LedgerTests/
└── LedgerUITests/
```

---

## 👨‍💻 Developer & Credits

* **Developer:** **rushil_prj** (Rushil Prajapati)
* **GitHub:** [@rushilprj](https://github.com/rushilprj)
* **Source Repository:** [github.com/rushilprj/ledger](https://github.com/rushilprj/ledger)
* **Case Study & Portfolio:** [rushilprj.vercel.app/projects/ledger](https://rushilprj.vercel.app/projects/ledger)

> **Developed by `rushil_prj`** · Released under the [MIT License](LICENSE) © 2026 `rushil_prj`.
