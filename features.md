# Feature Blueprint (What to Include in Your App)

**Target Framework:** Flutter (iOS & Android)  
**Design Reference Folder:** [UI design photos](file:///D:/Projects/Unique%20health%20app/UI%20design%20photos)

---

## 1. Navigation & Core App Structure

Bottom Navigation Bar (5 slots, matching reference UI):
1. **Home** — Active user pill, latest weight & BMI snapshot, quick-action shortcuts, body composition overview cards.
2. **Trend** — Historical charts (Day / Week / Month / Year) + stage-by-stage and side-by-side measurement comparison.
3. **`+` (Center Action Button)** — Quick weigh-in trigger, manual weight entry, or quick meal/food log.
4. **Diet** — Food calorie search, nutrition breakdown, daily intake & macro tracking.
5. **More** — Account card, Archives (`Member management`, `Device management`), Settings (`General settings`, `Permission management`, `Food Database`), Theme toggle, and Feedback.

---

## 2. Detailed Feature Modules

### A. Onboarding, User Profiles & Modes
- **BIA Profile Setup:** Collects height, age/date of birth, biological sex, and target weight (required for accurate Bioelectrical Impedance Analysis calculations).
- **Multi-User Household Profiles (`Member management`):**
  - Switch active profile from Home, Diet, or More tabs.
  - Auto-recognition by weight proximity when stepping on the scale (with manual reassignment fallback).
- **Specialized Measurement Modes:**
  - **Athlete Mode** — Adjusted BIA equations for high-muscle/low-body-fat users.
  - **Baby / Pet Mode** — Tare workflow (weigh adult alone → weigh adult holding baby/pet → log difference).
  - **Pregnancy Mode** — Weight-only measurement without sending BIA electrical current or body-fat alerts.

### B. Bluetooth (BLE) Device Management & Live Weigh-In
*(Ref: `Screenshot 2026-11-27 230137.png`)*
- **Device Management Screen:**
  - Horizontal carousel of paired scales with visual scale card, device model tag (e.g., `Body fat scale`), and pagination dots.
  - Displays device name, Bluetooth MAC / device ID, and connection status.
  - **Device Controls:**
    - `Voice broadcast` toggle (if supported by hardware).
    - `Add Shortcut to Home Screen` / quick-weigh shortcut.
    - `Device Details` (firmware/hardware info, unit sync, unpair).
    - `+ Add device` primary CTA for scanning & pairing new scales.
- **Live Weigh-In Flow:**
  - States: *Idle → Scanning → Connecting → Live Weight Streaming → Impedance Measuring (~20–25s on 8-electrode) → Report Locked & Saved*.
  - Unit preferences: `kg`, `lb`, `st`.
  - Optional Wi-Fi provisioning for dual-mode BLE + Wi-Fi scales.

### C. Measurement Result & Metric Detail Interpretation
*(Ref: `Screenshot 2026-11-27 230026.png`, `Screenshot 2026-11-27 230118.png`)*
- **Measurement Result Summary:**
  - Categorized metric cards (e.g., *Body Weight and Basic Indicators*, *Fat Analysis*, *Muscle & Water*, *Bone & Metabolic*).
  - Each card shows value, unit, and colored status pill (e.g., `Slightly low`, `Standard`, `Slightly high`, `Overweight`, `Obese`).
- **Data Details View (Tabbed Metric Inspector):**
  - Horizontal metric tabs (`Weight | BMI | Fat Ratio | Fat Mass | ...`).
  - Plain-language definition of what each metric means.
  - **Color-Coded Horizontal Gauge Bar** with exact numeric thresholds and position dot (3-zone or 4-zone bar).
  - **Status Explanation & Actionable Tips** (tailored diet, cardio/strength exercise, and sleep/recovery guidance).

### D. Full Body Composition Metrics & 8-Electrode Deep Report
*(Ref: `Screenshot 2026-11-27 230200.png`, `Screenshot 2026-11-27 230233.png`)*
- **Supported Metrics (depending on 4-electrode vs 8-electrode scale):**
  - **Core:** Weight, BMI, Heart Rate (on supported hardware)
  - **Fat & Mass:** Body Fat %, Fat Mass, Lean Body Mass, Subcutaneous Fat %, Visceral Fat Index, Obesity Level
  - **Muscle & Hydration:** Skeletal Muscle Mass, Muscle Rate, Total Body Water (TBW), Intracellular / Extracellular Water, Protein Mass, Bone Mass / Minerals
  - **Metabolic:** Basal Metabolic Rate (BMR), Metabolic Age, Body Score (0–100 points)
  - **8-Electrode Segmental Analysis:** Individual muscle mass & fat breakdown for **Left Arm, Right Arm, Trunk, Left Leg, Right Leg**
- **Professional Measurement Report ("Deep Analysis"):**
  - Header with user info, timestamp, age, height, and overall Body Score ring.
  - **Body Composition Analysis** breakdown (Water, Protein, Minerals, Fat Mass).
  - **Muscle-Fat Analysis** & **Obesity Analysis** horizontal bar tables (`Low | Normal | High`).
  - **Body Type 3×3 Matrix Grid** (Muscle vs. Fat classification).
  - **Segmental Human Silhouette Diagram** displaying arm/leg/trunk values visually.
  - **Share Data / Export Report** button (exportable image/PDF) + non-diagnostic health disclaimer.

### E. Trends & Data Comparison
- **Trends Tab:**
  - Interactive line/area charts across `Day`, `Week`, `Month`, and `Year` ranges.
  - Switchable metric selector (Weight, Body Fat %, Muscle Mass, BMI, Water %, etc.).
  - Summary deltas (min, max, average, net change).
- **Comparison Screen:**
  - Side-by-side comparison of two selected timestamps (or two users/periods) showing numeric deltas across all key metrics.

### F. Diet & Nutrition Tracking
*(Ref: `Screenshot 2026-11-27 230104.png`, `Screenshot 2026-11-27 230217.png`)*
- **Food Search & Database:**
  - Top search bar (`Search for food calories`) + optional barcode/AI food scan trigger.
  - Curated `Food Database` accessible from `More → Setting`.
  - Favorites star toggle on food items.
- **Nutrition Detail Card (`Every 100 g` / serving size):**
  - Calories per 100g / serving.
  - Horizontal macro bars for **Protein**, **Fat**, and **Carbohydrate** (grams + percentage split).
  - **Three Major Nutrients** summary card with total kcal and macro % ring/chart.
- **Daily Food Log:** Breakfast / Lunch / Dinner / Snacks intake vs. daily calorie & macro targets.

### G. System Health Sync, Permissions & Settings
*(Ref: `Screenshot 2026-11-27 230048.png`)*
- **Health Integrations:**
  - **Apple Health (HealthKit)** on iOS (Weight, BMI, Body Fat %, Lean Body Mass).
  - **Google Health Connect** on Android.
- **General Settings & Privacy:**
  - Light/Dark theme toggle, unit defaults, language, reminders.
  - `Permission management` screen explaining Bluetooth, Location (legacy Android), Camera (food scan), and Health sync permissions clearly.
  - Local offline-first SQLite/Drift database with optional cloud backup/account login.

---

## 3. Bluetooth (BLE) Engineering Architecture

Design a **hardware-agnostic BLE Scale Abstraction Layer** (`ScaleDriver` interface) so the UI works identically across real scales, multiple brands, and our offline simulator:

1. **Driver 1 — Mock BLE Scale Simulator (Dev & Automated Testing):**
   - Simulates scanning, connection, fluctuating live weight, 4-electrode/8-electrode impedance lock, and disconnect/timeout edge cases without physical hardware.
2. **Driver 2 — Vendor GATT (`0xFFB0` / Lefu-style) or Official OEM SDK (`PPBluetoothKit` / `PPCalculateKit`):**
   - Subscribes to `0xFFB3` (`INDICATE`) then `0xFFB2` (`NOTIFY`), writes user profile/handshake to `0xFFB1` (`WRITE`), parses framed packets (`SEQ + LEN + PART + TYPE + PAYLOAD + CHECKSUM`), or wraps the official vendor SDK via Flutter MethodChannel/EventChannel.
3. **Driver 3 — Standard Bluetooth SIG Profiles (`0x181D` Weight Scale / `0x181B` Body Composition) & Passive Advertising:**
   - Supports standard GATT scales and passive manufacturer-data broadcasts.

---

## 4. Flutter Development Workflow (Step-by-Step Roadmap)

### Phase 0: Environment & Project Setup
1. Verify/install **Flutter SDK**, **Android Studio / Android SDK + ADB**, and **VS Code** on Windows.
2. Initialize Flutter project inside `d:\Projects\Unique health app` with clean feature-first folder structure (`core/`, `features/ble/`, `features/home/`, `features/measurement/`, `features/trends/`, `features/diet/`, `features/profile/`, `features/settings/`).
3. Configure state management (e.g., **Riverpod**), routing (**GoRouter**), local DB (**Drift / SQLite**), charts (**fl_chart**), and BLE (**`universal_ble`** or **`flutter_blue_plus`**) + Health sync (**`health`**).
4. Configure Android `AndroidManifest.xml` (BLE + Health Connect permissions) and iOS `Info.plist` (Bluetooth + HealthKit usage descriptions).

### Phase 1: Design System & App Shell
1. Build theme tokens matching the UI reference: clean light/cool-blue aesthetic, crisp white rounded cards, status colors (amber/green/orange/red), typography scale.
2. Build the 5-tab navigation shell (`Home`, `Trend`, center `+` action sheet, `Diet`, `More`).
3. Create reusable core widgets: segmented horizontal range gauge bar, metric summary card, status pill, body-score ring.

### Phase 2: Data Layer, BIA Engine & Mock BLE Simulator
1. Define domain models: `UserProfile`, `ScaleDevice`, `RawScalePacket`, `BodyMeasurement`, `SegmentalMetrics`, `FoodItem`, `MealLog`.
2. Build local Drift/SQLite persistence + repositories.
3. Implement `MockScaleDriver` + `ScaleSessionController` so we can simulate complete weigh-ins end-to-end.
4. Implement open BIA calculation formulas (with pluggable hook to swap in vendor `PPCalculateKit` later if using Lefu/Unique OEM scales).

### Phase 3: Core Feature Screens (UI + Logic)
1. **Onboarding & Member Management:** Profile creation, multi-user switching, Athlete/Baby/Pregnancy modes.
2. **Device Management & Live Weigh-In Sheet:** Carousel, MAC/name display, toggles, `+ Add device` scanner, live animated weight readout.
3. **Measurement Result & Data Details:** Card grid, tabbed metric inspector, threshold gauge bars, tailored tips.
4. **8-Electrode Deep Report:** Overall score donut, Muscle-Fat & Obesity bar tables, 3×3 Body Type matrix, segmental silhouette diagram, Share/Export image/PDF.
5. **Trends & Comparison:** Interactive multi-range charts + side-by-side date comparison.
6. **Diet & Nutrition:** Food search, 100g macro card, Three Major Nutrients breakdown, daily meal log.
7. **More & Settings:** Account card, Permission manager, Units, Theme, Feedback.

### Phase 4: Real Bluetooth Hardware & Health Sync Testing
1. Connect a physical Android phone via USB (`adb`) and test real BLE scanning, pairing, notifications/indications, and reconnection edge cases against your physical scale.
2. If you obtain an official OEM SDK or capture GATT packets from your scale, plug the real driver into `ScaleDriver`.
3. Wire up **Health Connect** (Android) and **Apple HealthKit** (iOS, built/tested on macOS/Xcode or cloud macOS CI).

### Phase 5: Automated Testing & Release Prep
1. Unit tests for BIA math, BLE packet parsing/checksums, and food macro calculations.
2. Widget & integration tests with `MockScaleDriver`.
3. Release signing, Play Console Health Connect declaration, and App Store Connect setup.
