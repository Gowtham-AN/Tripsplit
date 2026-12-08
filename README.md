# TripSplit — Collaborative Group Trip Planner & Smart Expense Settlement

TripSplit is a collaborative, multi-user web application built with **Flutter Web** and **Supabase (PostgreSQL + Realtime)** for planning multi-stop journeys, tracking shared expenses with late-joiner/early-leaver awareness, and generating fair, minimized end-of-trip settlements.

---

## Key Features

### 1. Trip & Group Management
- Create trips with name, origin, destination, date range, and base currency (`INR`, `USD`, `EUR`, `GBP`, `JPY`, `SGD`, `AED`, `AUD`).
- Shareable **invite links** (`?join=CODE`) and **join codes** (e.g., `RAJ-2026`).
- Join ongoing trips at any time with automatic join timestamp recording.
- **Mark Left / Inactive** from a specific date/time so departing travelers are excluded from future expenses.
- Role-based controls: **Trip Admin** (manage members, roles, join/leave dates, close/reopen trip, override expense exclusions) and **Member**.
- **Real-time multi-user sync** via Supabase Realtime Postgres Changes + manual refresh sync (`LocalDemoRepository` browser-storage fallback included so evaluators can explore immediately).

### 2. Multi-Stop Route Planning
- Origin, destination, and unlimited intermediate stops.
- Add, insert between two existing stops, edit, reorder, and remove stops at any time.
- Select travel mode for every consecutive leg (`Car / Cab`, `Bus`, `Train`, `Flight`, `Bike / 2-Wheeler`, `Walking`).
- Per-stop arrival/departure timestamps, duration of stay, and notes.

### 3. Expense Tracking & Fair Splitting
- Log expenses with title, amount, category (`Stay`, `Food`, `Transport`, `Activities`, `Shopping`, `Other`), date, payer, and participants.
- **Equal split** and **Exact amount** split modes.
- **Pre-booked / Fixed Cost** tagging for advance hotel, ticket, and rental payments.
- **Late-Joiner & Early-Leaver Rule**: Members joining on Day 4 or leaving on Day 3 are automatically excluded from out-of-window expenses unless a Trip Admin explicitly applies an override.
- **Exact Minor-Unit Rounding**: All calculations run in integer minor units (paise/cents) with deterministic remainder distribution so split sums always equal the exact expense total.

### 4. Live Balances & End-of-Trip Analysis
- Persistent running net balance per traveler (`is owed` vs `owes`).
- Closing a trip locks edits and presents:
  - Total trip spend, average per-person spend, and fixed vs variable split
  - Category-wise proportional breakdown chart
  - Day-wise spending trend bar chart
  - Paid vs actual consumed comparison chart
  - **Minimized Settlement Plan** using deterministic debt simplification (eliminates circular debts `A → B → C → A`)

### 5. Extra Features Implemented
1. **Interactive Route Corridor Map** (`RouteMapCard`) plotting stops with coordinate projection and selectable pins.
2. **Stop Insights & Travel Estimates** (`DestinationGuideService`): estimated leg distance/duration by travel mode, suggested places to visit, and local food recommendations (works offline with curated data).
3. **One-Click Exports**: Copy WhatsApp/text-friendly settlement summary or export a full CSV ledger of expenses and transfers.
4. **Persona Switcher & Pre-Filled "Rajasthan Trip" Demo**: Switch seamlessly between `Aman (Admin)`, `Riya`, `Karan`, and `Neha (Late Joiner)` to verify Admin overrides and permissions on the live site.

---

## Tech Stack
- **Frontend**: Flutter Web (Dart, Material 3 with custom Editorial Field-Journal design system)
- **Backend / Database**: Supabase (PostgreSQL + Row-Level Security + Realtime Postgres Changes)
- **Local Fallback**: `SharedPreferences` (`localStorage` on Web) pre-seeded with the Rajasthan Trip scenario
- **Hosting**: Static Flutter Web (`build/web`) ready for Vercel / Netlify / Firebase Hosting

---

## How Late-Joiner & Settlement Logic Works

1. **Eligibility (`TripMember.isEligibleAt(expenseDate)`)**:
   - Compares `expenseDate` against `member.joinedAt` and `member.leftAt`.
   - If `expenseDate` falls before the member's join day (or exact join time on the same day) or after their exit day/time, the member is unchecked by default.
   - Only a **Trip Admin** can toggle the override checkbox to include an ineligible member (`ExpenseSplit.isAdminOverride = true`).

2. **Exact Minor-Unit Splits (`SettlementEngine`)**:
   - Amounts are converted to integer minor units (`100` minor units per major unit, `1` for zero-decimal currencies like `JPY`).
   - For equal splits of `amountMinor` across `N` members: `base = amountMinor ~/ N`, `remainder = amountMinor % N`. The first `remainder` members (sorted deterministically by member ID) receive `+1` minor unit, guaranteeing `sum(splits) == amountMinor`.

3. **Debt Simplification (`SettlementEngine.simplifyDebts`)**:
   - Computes `net[m] = totalPaid[m] - totalConsumed[m]` for each member. (If the payer is part of the split, their own share is subtracted automatically, and circular debts cancel out.)
   - Separates creditors (`net > 0`) and debtors (`net < 0`), sorts both descending, and greedily matches the largest debtor to the largest creditor until all balances reach zero.

---

## Setup & Deployment

### Prerequisites
- Flutter SDK (`>= 3.4.0`)

### 1. Run Locally (Demo Mode — zero config needed)
```bash
flutter pub get
flutter run -d chrome
```

### 2. Run with Supabase Cloud Sync & Google Maps (Recommended)
1. Create a free Supabase project at [supabase.com](https://supabase.com).
2. Open the Supabase SQL Editor and run [`supabase/schema.sql`](supabase/schema.sql).
3. Copy `.env.example` to `.env` (gitignored) and add `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and optionally `GOOGLE_MAPS_API_KEY`.
4. Run using `--dart-define-from-file=.env` (or individual `--dart-define` flags):
```bash
flutter run -d chrome --dart-define-from-file=.env
```

### 3. Build & Deploy to Vercel / Netlify
```bash
flutter build web --release --dart-define-from-file=.env
```
Deploy the `build/web` folder to Vercel (`vercel --prod` using `vercel.json`) or Netlify (`netlify deploy --prod --dir=build/web` using `netlify.toml`).

### 4. Run Tests
```bash
flutter test
```
