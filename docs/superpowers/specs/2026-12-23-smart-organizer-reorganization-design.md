# Smart Organizer — UI/UX & Application Reorganization Design

**Date:** 2026-12-23
**Branch Target:** `feat/smart-organizer` (followed by clean merge & push to `main` on `https://github.com/igjitendra/smart-organizer.git` after verification)
**Package ID:** `com.procsctools.smartorganizer`
**Visual Reference:** [`igjitendra/Lebar`](https://github.com/igjitendra/Lebar) — Industrial Clarity design tokens, spring `FloatingNavBar`, `ExpressCard` / `ExpressGroup` / `ExpressSquish`, `SummaryCard`, clean top-bar hierarchy, and compact modal ergonomics.

---

## 1. Intent & Why This Reorganization Is Needed

Even though Smart Organizer's underlying domain data models, `StockCalculator`, `PartyKhataCalculator`, Hive persistence, LAN sync, PDF export, and Android release builds work reliably, the **application's UX, screen hierarchy, and codebase structure feel cluttered and hard to navigate**:

1. **Disjointed Location & Stock Flow:** `LocationsSyncPage` dumps Manage Stores, QR Scan, LAN Sync, Racks, tiny shelf `ActionChip`s, and unassigned items into one flat scroll view. Meanwhile `AddEditItemSheet` and `VariantEditorSheet` present a flat dropdown of every bin across every rack instead of guiding the user cleanly through `Store/Godown -> Rack -> Shelf/Bin -> Size`.
2. **Cluttered Top-Heavy `StockHomePage` & Static `FloatingNavBar`:** Stack of location chip + search bar + 4 horizontal action buttons + summary card + filter chips + unstyled `DropdownButton` pushes actual material cards down offscreen. Furthermore, turning modules OFF in `SettingsPage` leaves dead tabs pinned in `FloatingNavBar` showing `"turned OFF"` placeholders.
3. **Overwhelming 14-Field Forms:** `AddEditItemSheet` and `StockMovementSheet` stack up to 18 inputs in one scrolling modal bottom sheet without a docked `Save` footer, pushing the primary CTA offscreen on mobile viewports.
4. **Mega-Files & Default `main` Branch State:** `onboarding_page.dart` (1,225 lines), `settings_page.dart` (1,024 lines), `stock_home_page.dart` (713 lines), `stock_movement_sheet.dart` (802 lines), and `store_controller.dart` (1,825 lines) hinder maintenance, while GitHub `main` still sits on the initial planning commit (`e8ddd2d`) instead of the full application.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- Reorganize all 4 tabs, modal sheets, and `SettingsPage` into a crisp `Lebar`-style flow with clear visual hierarchy (`Company/Shop -> Godown/Area -> Rack -> Shelf/Bin -> Material -> Sizes`).
- Make `FloatingNavBar` and every view dynamically respond when modules are toggled ON/OFF in `SettingsPage` (no dead `"module turned OFF"` tabs).
- Redesign `AddEditItemSheet`, `VariantEditorSheet`, and `StockMovementSheet` with progressive disclosure + pinned bottom CTA footer (`Save` always visible).
- Introduce a reusable hierarchical `LocationBinPicker` (`Store -> Rack -> Shelf/Bin` with inline `+ Rack` / `+ Bin` quick creation).
- Split mega-files (`>500` lines UI/controller files) into cohesive, focused widgets and mixins/helpers without breaking existing pure-Dart layers or test guarantees.
- Merge/push verified work cleanly so `main` on `https://github.com/igjitendra/smart-organizer.git` contains the complete, CI-verified application + `SmartOrganizer.apk` / `SmartOrganizer.aab` workflow.

### Non-Goals
- Rewriting `StockCalculator`, `PartyKhataCalculator`, `StoreSyncCodec`, `StoreLanSyncServer`, `BackupService`, `PdfReportService`, or `Hive` box schemas (all existing stored user data and tests remain 100% compatible).
- Changing the package ID (`com.procsctools.smartorganizer`), CI toolchain (`Flutter 3.41.9`), or adding cloud servers/Play Core dependencies.

### Anti-Goals
- No placeholder/dead tabs when features are turned OFF in Settings.
- No 15-field scrolling walls without sticky primary actions.
- No breaking of bilingual English/Hindi support or ASCII-safe PDF/photo rules.

---

## 3. Selected Approach & Trade-Offs

Three organizational approaches were evaluated with the user:

1. **Selected — Lebar-Style Clean 4-Tab Flow + Hierarchical Location Drill-Down + Fast Forms + Mega-File Split + `main` Sync:**
   - Keeps Tab 0 (`Stock`) as the fast operational dashboard with a `Lebar`-inspired clean header, summary card, compact action bar, and clear `Store › Rack › Bin` breadcrumb chips on every item/variant.
   - Turns Tab 1 (`Locations`) into a genuine 2-level Godown/Store Workspace -> Expandable Rack Cards -> Structured Bin Rows (plus inline `Add Item here`, QR Sticker, LAN Sync), instead of a tiny chip cloud.
   - Makes `FloatingNavBar` dynamic (1 to 4 visible tabs based on `SettingsController` module flags).
   - Splits forms into Essential core + Collapsible `More Specs`, with a pinned bottom Save bar.
   - Refactoring mega-files into modular components keeps every UI/state file focused (~120–380 lines) while preserving pure-Dart domain tests.
   - *Trade-off:* Moderate refactoring across UI sheets/pages and widget tests, requiring careful update of widget test finders for the cleaner layout.
2. **Location-First Workspace (Rejected):** Making home screen a grid of Store/Godown cards first (`RoomBook`-style) slows down daily Stock IN/OUT lookup when a shopkeeper wants to search `"GI Pipe 1/2"` across all locations in 2 taps.
3. **Minimal Visual Polish Only (Rejected):** Leaving `AddEditItemSheet`, flat bin dropdowns, static nav bar, and mega-files intact would not solve the core organization complaints.

---

## 4. Detailed Architecture & Screen Design

### 4.1 Dynamic `HomeShell` & `FloatingNavBar`
`HomeShell` watches `SettingsController` feature flags and computes an ordered list of `_NavTabSpec` descriptors:
1. **`Stock` (`_TabId.stock`)** — Always present (`LucideIcons.boxes`).
2. **`Locations` (`_TabId.locations`)** — Present when `settings.enableLocationsHierarchy || settings.enableQrScanner || settings.enableLanSync`. Label adapts: `Locations` when `enableLocationsHierarchy` is true, or `Stores & Sync` when hierarchy is OFF and only QR/LAN Sync is enabled.
3. **`Khata` (`_TabId.khata`)** — Present when `settings.enablePartyKhata || settings.enableReorderChecklist`. Label adapts if only one sub-module is enabled (`Khata` or `Reorder` vs `Khata`).
4. **`Reports` (`_TabId.reports`)** — Present when `settings.enablePdfReports` is true (Charts + PDF Exports + Backup). When `enablePdfReports` is false, Backup & Restore remains accessible inside `SettingsPage` via the `SettingsIconButton` present in every visible tab's header, so `FloatingNavBar` never shows an empty disabled screen.

**Index Safety:** When `SettingsPage` toggles modules OFF/ON and pops back, `HomeShell` maps `_selectedTabId` cleanly (falling back to `_TabId.stock` if the active tab was disabled) and passes normalized `selectedIndex` to `FloatingNavBar` (1–4 items supported natively by `FloatingNavBar`).

### 4.2 Tab 0 — Reorganized `StockHomePage` (`Lebar`-Aligned Hierarchy)
Replacing stacked toolbars with a clean 4-block vertical rhythm (`CustomScrollView` + `SliverPadding` `fromLTRB(16, 12, 16, 110)`):
1. **Clean Top Header Row:**
   - Left: Business Name (`24sp w900`) + subtle subtitle (`StoreCode / BusinessType`)
   - Right controls (`Lebar` style `42px` rounded-13 pills):
     - **Location Selector Pill** (`mapPin` + `All (3)` or `MAIN`, opens `_pickActiveLocation` sheet)
     - **QR Scan Button** (if `settings.enableQrScanner`)
     - **Settings Button** (`SettingsIconButton`)
2. **Hero `StockSummaryCard`:**
   - Top hero stat (Total Stock Value in `₹` when `enablePricingValuation` is true, or Total Units Count when pricing is OFF) + Today's Movement badge (`+N moves today`)
   - Bottom `MiniStatRow`: `Items`, `Sizes/Variants` (or `Bins` if sizes OFF), tappable `Low Stock` (if `enableReorderChecklist`) -> filters list directly.
3. **Compact Action + Search Strip:**
   - **Row 1 — 2 Primary Actions + Overflow:** Full-width split `FilledButton.icon`: **`Stock IN`** (`tokens.inStock`) and **`Stock OUT`** (`tokens.lowStock`), plus compact `OutlinedButton` **`+ Item`** and (when multi-bin/multi-store enabled) **`Transfer`** icon button!
   - **Row 2 — Search & Filter Trigger:** Single rounded `TextField` (`Search item, size, SKU, bin...`) with **inline Filter Icon Button** on `suffixIcon` (badge dot when category/low-stock/out/photo filter is active) that opens a neat **Filter Bottom Sheet** (`Status Chips` + `Category Chips`), eliminating the cluttered inline filter chip row + Material `DropdownButton`. Active non-default filter displays one dismissible active-filter chip cleanly below the search bar.
4. **Structured Material Item Cards (`_MaterialItemCard`):**
   - Clean card showing: Photo thumbnail (if `enablePhotoProofs`), Item Name, Store badge (in `All Locations` mode) + Category label, Total Quantity right-aligned, and concise **Size/Location Chips**:
     - Shows `SizeLabel • Qty • BinCode` (respecting `enableSizeVariants`, `enableLocationsHierarchy`, `compactView`, `enableReorderChecklist`).
     - Quick `+` / `-` icon actions hidden cleanly in `compactView`.

### 4.3 Tab 1 — Structured `LocationsSyncPage` (`Company/Shop -> Godown -> Rack -> Shelf/Bin`)
Replaces the current flat wall of chips with an organized **Location Workspace**:
1. **Top Header + Action Strip:**
   - Header: Title (`Locations` or `Stores & Sync`) + concise count subtitle (`3 Places • 6 Racks • 18 Bins`) + `SettingsIconButton`.
   - Action row: `[+ Add Place / Switch]` (opens `ManageStoreSheet`), `[Scan QR]` (if `enableQrScanner`), `[Sync / Backup QR]` (if `enableLanSync || enableQrScanner`).
2. **Store Scope Switcher Bar (Horizontal Pills like `Lebar` Rooms/People):**
   - `All Places (N)` or individual Store pills (`MAIN • Main Godown`, `SHOP • Shop Floor`), plus `[+ Rack]` CTA right on the selected Store card!
3. **Store Card -> Expandable Rack Cards -> Structured Bin Tiles:**
   - Each visible Store renders an organized `ExpressCard` container with Store header (`MAIN • Main Godown • 2 Racks • 14 Items`) and **`+ Add Rack`** button.
   - Inside a Store (when `enableLocationsHierarchy` is true):
     - Each **Rack Card** shows Rack Code pill (`RA`), Rack Name (`Rack A`), Zone (`Ground Floor`), summary counts (`4 Bins • 9 Items`), `[+ Bin]` button, and Edit/Delete actions.
     - Instead of tiny wrapped `ActionChip`s, Bins inside a Rack render as clean **`ExpressGroupTile` / `InkWell` Bin Rows**:
       - Left icon (`box` / `qrCode`), Title (`RA-S1 • Shelf 1`), Subtitle (`3 items • 42 pcs • Capacity: 500 kg`), right-aligned **+ Quick Add Material** icon (`plus`) + Chevron!
       - Tapping a Bin row opens `BinDetailSheet` (already supports items list, Stock IN, Transfer, QR sticker PDF, and Safe Delete with merge/relocation — enhanced with `+ Add Material in this Bin` pre-selecting `storeId` + `binId`!).
     - **Unassigned Stock Alert Card** at bottom of Store (when any variants lack a bin) with 1-tap assign/open action.

### 4.4 Reusable Hierarchical `LocationBinPicker` & Lean Docked-CTA Forms
1. **New Shared `LocationBinPicker` (`lib/features/locations_sync/widgets/location_bin_picker.dart`):**
   - Whenever a form selects a storage location (`AddEditItemSheet`, `VariantEditorSheet`, `StockMovementSheet`), replaces flat bin lists with a clear step selector:
     - **Store/Godown** (when `activeStores.length > 1` or editable)
     - **Rack** (filtered to selected Store, plus `All Racks` / `Unassigned` + quick `+` inline Rack creation button!)
     - **Shelf / Bin** (filtered to selected Rack, plus quick `+` inline Bin creation button!)
   - Displays selected breadcrumb pill: e.g. `MAIN › Rack A › RA-S1` (or `Unassigned`).
   - When a Store has no Racks yet (or `"No Rack"` is selected), allows picking unassigned/direct bins or creating a Rack / Bin inline on the spot (`+ Rack`, `+ Bin`) without leaving the form.
2. **Lean `AddEditItemSheet` (`BottomSheet` with Sticky Footer):**
   - Fixed footer layout (`ConstrainedBox(maxHeight: 0.90 * h)` -> `Column([Expanded(SingleChildScrollView(...)), StickySaveBar])`) so **`Save` is always docked above the bottom inset and never buried offscreen**.
   - **Essential Top Fields (Always Open):**
     - Item Name `*`
     - Category `Wrap` / scrollable `ChoiceChip`s (instant 1-tap selection instead of dropdown!)
     - When creating new item: Size/Spec Label (if `enableSizeVariants`), Quantity + Unit selector, and `LocationBinPicker` (`Store -> Rack -> Bin`, if `enableLocationsHierarchy`)
   - **Collapsible `"More Specs (Dimensions, Rate, Min Alert, SKU, Photo)"` Card:**
     - Closed by default during fast add (auto-expanded when editing existing SKU/Brand/Notes or tapped open) holding `Length x Width x Thickness / Diameter + DimUnit`, `Min Stock Alert`, `Rate`, `SKU`, `Brand/Grade`, `Barcode/QR`, `Notes`, and `Photos`.
3. **Lean `StockMovementSheet` (`BottomSheet` with Sticky Footer):**
   - Same sticky-footer container (`Save` docked at bottom).
   - **Always Open Core:** Movement Type chips (`IN`, `OUT`, `Return`, `Transfer`, `Adjust`), Item + Size selector, Quantity field + `quickQtyPresets` (`+1 +5 +10...`) + live `Before -> After` preview pill, conditional `Party` dropdown (if `enablePartyKhata`; shows `* Required` helper when `requirePartyOnOut && OUT`), conditional Destination `LocationBinPicker` (for `Transfer` / `Return`).
   - **Collapsible `"Rate, Challan & Photo Proof"` Card:** tucked neatly so quick stock IN/OUT takes 2 taps + Save!

### 4.5 Complete Settings ON/OFF & Customization Synchronization
- **`SettingsPage` Section Structure (matching `Lebar` clean `ExpressGroup` style):**
  1. `Business & Storage Places` (Company/Shop profile + Active Godowns/Locations + **Read-Only Hierarchy & Workflow Guide** modal — architect call: keeps `OnboardingPage` strictly first-run and avoids destructive re-run state clashes since all profile/store/category/unit edits already live natively in Settings)
  2. `Feature Modules (ON / OFF)` (9 module switches immediately controlling `FloatingNavBar` tabs, page sections, cards, and forms)
  3. `Stock Workflow & Defaults` (3 behavior switches: `requirePartyOnOut`, `autoAddLowStockReorder`, `compactView` + Currency, Default Unit/Dimension/Alert, Quick Qty Presets, Categories Manager, Reset Feature Defaults)
  4. `Appearance, Security & Backup` (Language `EN / हिंदी`, Theme `System / Light / Dark`, 5 Accent Colors, App Lock, Export `.zip`, Restore `.zip`)
- **Explicit Audit Fixes:**
  - `enableLocationsHierarchy`, `enableSizeVariants`, `enablePhotoProofs`, `enablePartyKhata`, `enableReorderChecklist`, `enableQrScanner`, `enableLanSync`, `enablePdfReports`, `enablePricingValuation`, `requirePartyOnOut`, `autoAddLowStockReorder`, `compactView` verified end-to-end across `HomeShell`, all pages, and all forms.
  - When `autoAddLowStockReorder` triggers during `StockMovementSheet._save()`, display a subtle confirmation suffix in `AppToast` so user observes auto-reorder working immediately.

### 4.6 Codebase Refactoring & GitHub `main` Branch Strategy
Split oversized files into clean, cohesive modules without changing public signatures of pure-Dart data/calc/sync classes:
- `lib/features/onboarding/pages/onboarding_page.dart` (~1,225 lines) -> split steps & choice cards into `lib/features/onboarding/widgets/onboarding_steps.dart` (`onboarding_page.dart` < 350 lines).
- `lib/features/reports_settings/pages/settings_page.dart` (~1,024 lines) -> split dialogs/sheets into `lib/features/reports_settings/widgets/settings_dialogs.dart` (`settings_page.dart` < 420 lines).
- `lib/features/stock/pages/stock_home_page.dart` (~713 lines) -> extract `lib/features/stock/widgets/material_item_card.dart` and `lib/features/stock/widgets/stock_filter_sheet.dart` (`stock_home_page.dart` < 350 lines).
- `lib/features/stock/state/store_controller.dart` (~1,825 lines) -> extract pure/stateless sync & query helpers into `lib/features/stock/state/store_controller_sync.dart` (`part` or clean helper functions/extension) so `store_controller.dart` focuses cleanly on Hive state & reactive mutations (< 900 lines).
- `lib/features/stock/widgets/add_edit_item_sheet.dart` & `stock_movement_sheet.dart` -> extract reusable sticky sheet scaffold + expandable specs section into `lib/core/widgets/express_sheet_scaffold.dart`.
- Update all core & widget tests to match the reorganized UI, run local pure-Dart verification + GitHub Actions CI (`flutter analyze`, `flutter test`, release APK + AAB), and finally fast-forward/merge `feat/smart-organizer` into `main` on `https://github.com/igjitendra/smart-organizer.git` (with user approval) so default branch has the full app.

---

## 5. Verification Strategy
- **Local Termux (`dart` SDK):**
  - `dart format --output=none --set-exit-if-changed lib test tool`
  - `dart analyze lib/core/calc lib/core/utils lib/features/stock/data lib/features/khata_reorder/data lib/features/locations_sync/sync tool/verify_pure_dart.dart`
  - `dart run tool/verify_pure_dart.dart`
  - Asset/icon verification against `lucide_icons_flutter 3.1.6`
- **GitHub Actions CI (`.github/workflows/build-apk.yml`):**
  - `flutter pub get`
  - `flutter analyze --no-fatal-infos`
  - `flutter test --concurrency=2 --timeout 60s -r expanded` (updating widget tests to verify dynamic `FloatingNavBar` tab hiding, hierarchical `LocationBinPicker` -> `Store -> Rack -> Bin`, docked `Save` visibility on 800x600 without awkward scrolling past 14 fields, and all Settings ON/OFF behaviors)
  - `flutter build apk --release` & `flutter build appbundle --release` -> artifact upload

---

## 6. Workshop Offcut, `L × W × T` Fit-Finder & Full Customization Addendum

Added per user's fabrication workshop requirements (raw MS / EN-31 steel plates cut from drawings like `JT-2026-208-04`, leaving `L × W × T` leftover offcuts whose rack/bin location gets lost without structured tracking):

- **Data Model (`SizeVariant` & `StockMovement` backward-compatible):**
  - Add `MaterialStage` enum (`fullRaw`, `offcut`, `inProcess`, `finished`, defaulting to `fullRaw`).
  - Add optional defaulted fields on `SizeVariant`: `stage` (`MaterialStage.fullRaw`), `drawingRef` (`''`), `sourceVariantId` (`''`). Preserve `specSignature` equality for existing `fullRaw` records while keeping distinct stages (`offcut`, etc.) separate across transfers.
- **Pure-Dart `StockFitCalculator` (`lib/core/calc/stock_fit_calculator.dart`):**
  - Convert stored plate dimensions (`mm`, `cm`, `m`, `inch`, `ft`) into common millimeters and match required cut dimensions (`L × W × T`, rotation-aware descending check) with quantity > 0.
  - Rank results with **Offcut pieces (`MaterialStage.offcut`) first**, sorted ascending by leftover waste volume so operators always reuse the smallest suitable leftover block before cutting a full raw plate.
  - Normalized multi-token search matching across `name`, `brandOrGrade` (`EN-31` matches `EN31`), `skuOrCode`, `drawingRef`, formatted `L × W × T`, and `Rack`/`Bin` codes.
- **1-Tap Leftover / Offcut Capture inside `Stock OUT`:**
  - Optional `OffcutDraft` inside `MovementInput` + `StoreController.recordMovement` creates the child offcut `SizeVariant` (`stage: MaterialStage.offcut`, `sourceVariantId`, `drawingRef`) in the chosen Offcut Bin atomically alongside issuing the parent plate/bar.
- **Full ON/OFF Customization & Presets (`SettingsController` + `SettingsPage`):**
  - Add toggle flags (all default `true` and resettable): `enableOffcutTracking`, `enableDimensionFitSearch`, `enableDrawingRefField`.
  - Add 1-tap `applyShopPreset(...)` (`Workshop / Metal Fabrication` vs `General Store / Shop`) in Settings alongside individual module ON/OFF toggles.
  - Keep primary `L × W × T` (`mm`/`inch`) inputs visible directly inside `AddEditItemSheet` / `VariantEditorSheet` whenever `enableSizeVariants` is ON (auto-generating size label from `L × W × T` if left empty), and render `Material Stage` + `Fit-Finder (Min L × W × T)` inside `StockFilterSheet` when enabled.
