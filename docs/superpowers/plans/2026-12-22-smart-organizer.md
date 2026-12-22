# Smart Organizer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the offline-first **Smart Organizer** (`स्मार्ट ऑर्गनाइज़र`) Android app in Flutter + Dart with exact UI/UX parity to `igjitendra/Lebar` ("Industrial Clarity"), hierarchical `Godown -> Rack -> Shelf/Bin` storage, `SizeVariant` tracking, partial & cross-godown transfers, auditable `StockMovement` logs, timestamped photo proofs, Party Khata (material qty + `₹`), Reorder Checklist, ASCII-safe PDF/QR sticker export, `.zip` backup/restore, and multi-device QR/LAN sync.

**Architecture:** Clean feature-first Flutter app backed by `Hive` (`hive_ce_flutter` Map serialization, no `TypeAdapter` codegen) and `Provider` controllers (`SettingsController`, `StoreController`, `KhataReorderController`). Pure-Dart domain calculators (`StockCalculator`, `PartyKhataCalculator`) and binary-free `StoreSyncCodec` isolate business rules from UI widgets, while `HomeShell` + `FloatingNavBar` host 4 top-level tabs matching `Lebar`.

**Tech Stack:** Dart `^3.9.2`, Flutter (`3.41.9` CI), `hive_ce_flutter`, `provider`, `lucide_icons_flutter`, `fl_chart`, `pdf`, `qr`, `mobile_scanner`, `image_picker`, `image`, `local_auth`, `archive`, `share_plus`, `file_picker`, `path_provider`, `intl`, `uuid`, `crypto`.

**Spec:** [2026-12-22-smart-organizer-design.md](file:///data/user/0/ai.antigem/files/home/Smart%20Organizer/docs/superpowers/specs/2026-12-22-smart-organizer-design.md)

## Global Constraints

- Dart SDK `^3.9.2`; Flutter CI target `3.41.9`; Android package `com.procsctools.smartorganizer`, `minSdk = 24`, `targetSdk = 36`; zero cloud accounts, login, or Play Core (`app-update`/`review`) dependencies.
- Local Termux environment has **Dart 3.14.2** and **no local Flutter SDK**: `flutter test` / `flutter analyze` / `flutter build apk` require a machine with Flutter SDK or `.github/workflows/build-apk.yml` CI. Pure-Dart modules under `lib/core/calc/`, `lib/core/utils/`, `lib/features/*/data/`, and `lib/features/locations_sync/sync/` MUST use `dart:*` and relative imports only (no `package:flutter/...` or `package:smart_organizer/...`) so `dart analyze` and pure-Dart verification scripts (`dart run tool/verify_pure_dart.dart`) execute natively on Termux alongside standard `flutter_test` files in `test/`.
- Support **Create Company** (`company`) and **Create Shop** (`shop`) (`BusinessType` on `Settings`) with full multi-step `OnboardingPage`, allowing one Company/Shop to create **multiple raw-material storage places (`GodownStore`s)** right in onboarding (and later in Locations/Settings) plus an `"All Locations"` (`'__ALL__'`) unified view toggle alongside individual store selection.
- Visual parity with `igjitendra/Lebar`: `AppPalette` (`#0D0D0D`/`#1A1A1A` dark, `#F5F6FA`/`#FFFFFF` light, 5 accents with `emerald` `#16A34A` default), `ExpressCard`/`ExpressGroup` (`24`/`6` radii), `FloatingNavBar` spring physics, `FontFeature.tabularFigures()`, and instant Hindi/English (`AppStrings`).
- Persistence via `Map<String, dynamic>` in `Hive` boxes (`toMap()`/`fromMap()` with defensive defaults); no `HiveObject` / `build_runner` codegen.
- Opening stock (`quantity > 0`) always emits an `opening` `StockMovement`; individual `StockMovement`s are never deleted directly (only via item cascade tombstone); negative stock on `outIssue`/`transferOut` is blocked.
- PDF reports (`PdfReportService`) and photo timestamp strips (`PhotoProofService`) are strictly ASCII-safe English + `Rs.` (`_asciiSafe`, `AppFormatters.formatAsciiInr`), zero bundled `.ttf` fonts.
- LAN sync (`StoreLanSyncServer`) is metadata + custom categories + tombstones only; remote uncached `photoPaths` are stripped on merge; Offline QR snapshots hard-error above ~120 variants / ~2.5 KB gzip payload.

## Review Focus

1. **Corrupt Hive entries & invalid/negative quantities:** `LocalStore` skips malformed entries without crashing, and `StockCalculator.applyMovement` rejects `<= 0` movement quantities or `outIssue`/`transferOut` exceeding available stock.
2. **Concurrent `Adjustment` vs offline `outIssue` & initial-sync double counting:** `StoreSyncCodec.mergeBundles` imports unseen `SizeVariant`s without re-applying movement deltas, and reconciles physical `Adjustment` timestamps cleanly against concurrent `outIssue` movements (clamping at `>= 0` with `clampedConflictCount > 0`).
3. **Cross-Godown / Partial Transfer without SKU & non-empty Bin deletion:** Cross-godown transfer falls back to normalized `name + brandOrGrade` when `skuOrCode` is empty, and `StoreController.deleteBin` throws if variants remain without `moveVariantsToBinId`.
4. **Zero-rate worker tool issues & Khata Return bounds:** `PartyKhataCalculator` tracks unreturned material quantities even when `ratePerUnit == 0`, and returning material updates bin stock atomically via `StockMovement(returnIn)`.
5. **Path-traversal `.zip` backups & oversized Offline QR snapshots:** `BackupService.importZip` rejects `..` entry paths or missing `manifest.json` without mutating live Hive boxes, and `StoreSyncCodec.encodeSnapshotQr` rejects oversized stores instead of truncating movements.

---

## File Structure Map

- **Build & CI:** `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `.github/workflows/build-apk.yml`, `android/build.gradle.kts`, `android/settings.gradle.kts`, `android/gradle.properties`, `android/app/build.gradle.kts`, `android/app/proguard-rules.pro`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/procsctools/smartorganizer/MainActivity.kt`, `android/app/src/main/res/...`
- **App Shell & Theme:** `lib/main.dart`, `lib/app/smart_organizer_app.dart`, `lib/app/home_shell.dart`, `lib/app/floating_nav_bar.dart`, `lib/app/app_lock_gate.dart`, `lib/app/theme/app_palette.dart`, `lib/app/theme/app_tokens.dart`, `lib/app/theme/app_theme.dart`
- **Core Utilities, Motion, i18n, Widgets, DB:** `lib/core/motion/express_motion.dart`, `lib/core/utils/date_utils.dart`, `lib/core/utils/formatters.dart`, `lib/core/i18n/app_strings.dart`, `lib/core/widgets/express_card.dart`, `lib/core/widgets/photo_viewer_page.dart`, `lib/core/widgets/qr_code_box.dart`, `lib/core/database/local_store.dart`
- **Calculators:** `lib/core/calc/stock_calculator.dart`, `lib/core/calc/party_khata_calculator.dart`
- **Data Models:** `lib/features/stock/data/` (`godown_store.dart`, `storage_rack.dart`, `storage_bin.dart`, `material_category.dart`, `stock_unit.dart`, `material_item.dart`, `size_variant.dart`, `stock_movement.dart`), `lib/features/khata_reorder/data/` (`party_profile.dart`, `party_entry.dart`, `reorder_item.dart`)
- **State Controllers:** `lib/features/reports_settings/state/settings_controller.dart`, `lib/features/stock/state/store_controller.dart`, `lib/features/khata_reorder/state/khata_reorder_controller.dart`
- **Sync & Services:** `lib/features/locations_sync/sync/store_sync_codec.dart`, `lib/features/locations_sync/sync/store_lan_sync_service.dart`, `lib/services/photo_proof_service.dart`, `lib/services/backup_service.dart`, `lib/services/pdf_report_service.dart`, `lib/services/share_card_service.dart`
- **UI Pages & Sheets:**
  - `lib/features/onboarding/pages/onboarding_page.dart`
  - `lib/features/stock/pages/stock_home_page.dart`, `lib/features/stock/widgets/` (`stock_summary_card.dart`, `item_detail_sheet.dart`, `add_edit_item_sheet.dart`, `variant_editor_sheet.dart`, `stock_movement_sheet.dart`)
  - `lib/features/locations_sync/pages/locations_sync_page.dart`, `lib/features/locations_sync/widgets/` (`manage_store_sheet.dart`, `manage_rack_bin_sheet.dart`, `bin_detail_sheet.dart`, `store_qr_sync_sheet.dart`, `store_qr_scanner_sheet.dart`)
  - `lib/features/khata_reorder/pages/tools_organizer_page.dart`, `lib/features/khata_reorder/widgets/` (`party_khata_view.dart`, `add_party_sheet.dart`, `party_khata_sheet.dart`, `reorder_view.dart`, `add_reorder_sheet.dart`, `khata_share_card.dart`, `reorder_share_card.dart`)
  - `lib/features/reports_settings/pages/` (`reports_settings_page.dart`, `settings_page.dart`), `lib/features/reports_settings/widgets/` (`stock_activity_chart.dart`, `category_breakdown_card.dart`)

---

### Task 1: Project Scaffold, Theme System, Motion, Utilities & CI Workflow

**Files:**
- Create: `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `.github/workflows/build-apk.yml`
- Create: `lib/app/theme/app_palette.dart`, `lib/app/theme/app_tokens.dart`, `lib/app/theme/app_theme.dart`
- Create: `lib/core/motion/express_motion.dart`, `lib/core/utils/date_utils.dart`, `lib/core/utils/formatters.dart`, `lib/core/widgets/express_card.dart`
- Test: `test/core/formatters_date_test.dart`

**Interfaces:**
- Produces:
  - `AppPalette`: static colors (`emerald`, `blue`, `violet`, `amber`, `crimson`, `accentOptions`, `inStockGreen`, `lowStockAmber`, `outOfStockRed`, `proofBlue`, `transferCyan`, dark/light backgrounds/cards/elevated/borders)
  - `AppTokens` (`ThemeExtension<AppTokens>` + `AppTokensContext` on `BuildContext`): `inStock`, `lowStock`, `outOfStock`, `proof`, `transfer`, `muted`, `cardBorder`
  - `AppTheme`: `light(Color accent)`, `dark(Color accent)`, `systemBars(Brightness)`
  - `Express`: durations (`quick`, `fast`, `normal`), `settle` curve, radii (`cardRadius = 24`, `groupEdge = 24`, `groupJoint = 6`, `groupGap = 2`), `ExpressSquish`
  - `AppDateUtils`: `dayKey(DateTime)`, `monthKey(DateTime)`, `tryParseDayKey(String)`, `dateOnly(DateTime)`, `formatMonthYear(int year, int month, {bool hindi})`, `formatShortDate(String dateKey, {bool hindi})`, `formatTimestampBanner(DateTime)`
  - `AppFormatters`: `formatNumber(double, {bool decimalIfNeeded = true})`, `formatQty(double value, String unitLabel)`, `formatInr(double, {bool showPlus = false, bool decimalIfNeeded = true})`, `formatAsciiInr(double, {bool decimalIfNeeded = true})`, `formatDimensions({double? length, double? width, double? thickness, double? diameter, required String dimUnit})`
  - `ExpressCard`, `ExpressGroup`, `ExpressGroupTile`, `MiniStatTile`, `MiniStatRow`, `AppToast`

- [ ] **Step 1: Write the failing test `test/core/formatters_date_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/utils/date_utils.dart';
import 'package:smart_organizer/core/utils/formatters.dart';

void main() {
  test('AppFormatters formats Indian numbers, quantities, ASCII Rs, and dimensions', () {
    expect(AppFormatters.formatNumber(125000), '1,25,000');
    expect(AppFormatters.formatNumber(12.5), '12.50');
    expect(AppFormatters.formatQty(24.0, 'pcs'), '24 pcs');
    expect(AppFormatters.formatQty(12.5, 'ft'), '12.50 ft');
    expect(AppFormatters.formatInr(1500), '\u20B91,500');
    expect(AppFormatters.formatAsciiInr(1500), 'Rs. 1,500');
    expect(
      AppFormatters.formatDimensions(length: 20, width: 0.5, thickness: 2, dimUnit: 'inch'),
      '20 x 0.50 x 2 inch',
    );
    expect(
      AppFormatters.formatDimensions(diameter: 1.5, length: 10, dimUnit: 'ft'),
      'Dia 1.50 x 10 ft',
    );
  });

  test('AppDateUtils builds and parses dayKey and bilingual month labels', () {
    final dt = DateTime(2026, 12, 22, 14, 5);
    expect(AppDateUtils.dayKey(dt), '2026-12-22');
    expect(AppDateUtils.monthKey(dt), '2026-12');
    expect(AppDateUtils.tryParseDayKey('2026-12-22'), DateTime(2026, 12, 22));
    expect(AppDateUtils.tryParseDayKey('bad'), isNull);
    expect(AppDateUtils.formatMonthYear(2026, 12, hindi: false), 'December 2026');
    expect(AppDateUtils.formatTimestampBanner(dt), '22 Dec 2026 • 02:05 PM');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/formatters_date_test.dart`
Expected: FAIL because `pubspec.yaml` and utility files do not exist yet.

- [ ] **Step 3: Create `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, and `.github/workflows/build-apk.yml`**

Include exact `Lebar` dependencies (`hive_ce_flutter`, `provider`, `lucide_icons_flutter`, `fl_chart`, `pdf`, `qr`, `mobile_scanner`, `image_picker`, `image`, `local_auth`, `archive`, `share_plus`, `file_picker`, `path_provider`, `intl`, `uuid`, `crypto`, `flutter_localizations`, `flutter_lints`) with `name: smart_organizer`, `sdk: ^3.9.2`, and `.github/workflows/build-apk.yml` targeting Flutter `3.41.9` (`flutter analyze --no-fatal-infos`, `flutter test --timeout 60s`, APK/AAB rename to `SmartOrganizer.apk` / `SmartOrganizer.aab`).

- [ ] **Step 4: Implement pure-Dart utilities `lib/core/utils/date_utils.dart` and `lib/core/utils/formatters.dart`**

Implement `AppDateUtils` and `AppFormatters` with zero Flutter imports (`_groupIndian`, whole-number detection `< 0.005`, `formatDimensions` omitting null/zero fields).

- [ ] **Step 5: Implement theme, motion, and shared widgets (`app_palette.dart`, `app_tokens.dart`, `app_theme.dart`, `express_motion.dart`, `express_card.dart`)**

Mirror `Lebar`'s "Industrial Clarity" palette, `ThemeExtension<AppTokens>`, `CardThemeData` (`radius 24`), `BottomSheetThemeData` (`top radius 28`), `ExpressSquish`, `ExpressCard`, `ExpressGroup`, `ExpressGroupTile`, `MiniStatTile`, `MiniStatRow`, and `AppToast`.

- [ ] **Step 6: Run test & analyze to verify it passes**

Run: `flutter pub get && flutter analyze --no-fatal-infos && flutter test test/core/formatters_date_test.dart`
Expected: PASS (`2` tests pass, 0 analyzer errors).

- [ ] **Step 7: Commit**

```bash
git add pubspec.yaml analysis_options.yaml .gitignore .github/workflows/build-apk.yml lib/app/theme/ lib/core/motion/ lib/core/utils/ lib/core/widgets/express_card.dart test/core/formatters_date_test.dart
git commit -m "chore: scaffold Smart Organizer theme, motion, utils, and CI workflow"
```

---

### Task 2: Pure-Dart Domain Data Models & Defensive Serialization

**Files:**
- Create: `lib/features/stock/data/stock_unit.dart`
- Create: `lib/features/stock/data/godown_store.dart`
- Create: `lib/features/stock/data/storage_rack.dart`
- Create: `lib/features/stock/data/storage_bin.dart`
- Create: `lib/features/stock/data/material_category.dart`
- Create: `lib/features/stock/data/material_item.dart`
- Create: `lib/features/stock/data/size_variant.dart`
- Create: `lib/features/stock/data/stock_movement.dart`
- Create: `lib/features/khata_reorder/data/party_profile.dart`
- Create: `lib/features/khata_reorder/data/party_entry.dart`
- Create: `lib/features/khata_reorder/data/reorder_item.dart`
- Test: `test/core/models_serialization_test.dart`

**Interfaces:**
- Produces (all pure Dart, immutable `const` constructors + `copyWith` + `toMap()` + `static fromMap(Map<String, dynamic>)`):
  - `StockUnit` (`pcs, inch, ft, mm, cm, m, kg, g, liter, ml, roll, box, bundle, sheet, custom`) + `displayLabel(String customLabel)`
  - `DimensionUnit` (`inch, ft, mm, cm, m`)
  - `GodownStore` (with tombstone lists `deletedRackIds`, `deletedBinIds`, `deletedItemIds`, `deletedVariantIds`, `deletedPartyIds`, `deletedPartyEntryIds`, `deletedReorderIds`)
  - `StorageRack`, `StorageBin` (with `String get qrPayload => 'so://bin/$storeId/$binId';` and `static ({String storeId, String binId})? tryParseBinQr(String raw)`)
  - `MaterialCategory` (with `static List<MaterialCategory> builtInPresets()`)
  - `MaterialItem`, `SizeVariant` (with `bool get isLowStock => minStockAlert > 0 && quantity <= minStockAlert;` and `bool get isOutOfStock => quantity <= 0.0001;` and `String get specSignature` normalizing size + dimension + unit for partial-transfer matching)
  - `MovementType` (`opening, inPurchase, outIssue, returnIn, transferOut, transferIn, adjustment`) & `StockMovement`
  - `PartyRole` (`worker, contractor, supplier, customer`) & `PartyProfile`
  - `PartyEntryType` (`materialIssued, materialReturned, purchaseIn, cashPaid, cashReceived`) & `PartyEntry`
  - `ReorderItem`

- [ ] **Step 1: Write the failing test `test/core/models_serialization_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/data/reorder_item.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/features/stock/data/storage_rack.dart';

void main() {
  test('All domain models roundtrip cleanly via toMap and fromMap', () {
    final store = GodownStore(
      storeId: 'st-1',
      name: 'Main Godown',
      code: 'MAIN',
      createdAtMs: 1000,
      updatedAtMs: 2000,
      deletedBinIds: const ['b-old'],
    );
    expect(GodownStore.fromMap(store.toMap()).deletedBinIds, ['b-old']);

    const bin = StorageBin(
      binId: 'b-1',
      storeId: 'st-1',
      rackId: 'r-1',
      shelfLabel: 'Shelf 2',
      binCode: 'RA-S2-B1',
    );
    expect(bin.qrPayload, 'so://bin/st-1/b-1');
    expect(StorageBin.tryParseBinQr(bin.qrPayload), (storeId: 'st-1', binId: 'b-1'));
    expect(StorageBin.tryParseBinQr('invalid'), isNull);

    const variant = SizeVariant(
      variantId: 'v-1',
      itemId: 'i-1',
      storeId: 'st-1',
      binId: 'b-1',
      label: '1/2 inch x 20 ft',
      diameter: 0.5,
      length: 20,
      dimensionUnit: DimensionUnit.ft,
      quantity: 5,
      unit: StockUnit.pcs,
      minStockAlert: 5,
      unitRate: 320,
    );
    final v2 = SizeVariant.fromMap(variant.toMap());
    expect(v2.isLowStock, isTrue);
    expect(v2.specSignature, variant.specSignature);
    expect(MaterialCategory.builtInPresets().length, 9);

    const mv = StockMovement(
      movementId: 'm-1',
      storeId: 'st-1',
      itemId: 'i-1',
      variantId: 'v-1',
      type: MovementType.transferOut,
      quantity: 10,
      signedDelta: -10,
      balanceBefore: 50,
      balanceAfter: 40,
      fromBinId: 'b-1',
      toBinId: 'b-2',
      toStoreId: 'st-2',
      toVariantId: 'v-2',
      transferGroupId: 'tg-1',
      dateKey: '2026-12-22',
      createdAtMs: 5000,
    );
    expect(StockMovement.fromMap(mv.toMap()).toStoreId, 'st-2');

    const entry = PartyEntry(
      entryId: 'pe-1',
      storeId: 'st-1',
      partyId: 'p-1',
      entryType: PartyEntryType.materialIssued,
      itemSummary: 'GI Pipe',
      quantity: 5,
      unit: 'pcs',
      amount: 0,
      dateKey: '2026-12-22',
    );
    expect(PartyEntry.fromMap(entry.toMap()).quantity, 5);
    expect(PartyProfile.fromMap(const PartyProfile(partyId: 'p-1', storeId: 'st-1', name: 'Ramesh', role: PartyRole.worker).toMap()).role, PartyRole.worker);
    expect(ReorderItem.fromMap(const ReorderItem(reorderId: 'ro-1', storeId: 'st-1', title: 'GI Pipe').toMap()).reorderId, 'ro-1');
    expect(StorageRack.fromMap(const StorageRack(rackId: 'r-1', storeId: 'st-1', name: 'Rack A', code: 'RA').toMap()).code, 'RA');
    expect(MaterialItem.fromMap(const MaterialItem(itemId: 'i-1', storeId: 'st-1', name: 'GI Pipe', categoryId: 'pipes').toMap()).name, 'GI Pipe');
  });

  test('fromMap handles corrupt or missing fields defensively without throwing', () {
    final v = SizeVariant.fromMap({'quantity': 'bad', 'unit': 'unknown_unit'});
    expect(v.quantity, 0.0);
    expect(v.unit, StockUnit.pcs);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/models_serialization_test.dart`
Expected: FAIL with missing model files.

- [ ] **Step 3: Implement all 11 pure-Dart models**

Implement `toMap()`/`fromMap()` using defensive `as num?` -> `.toDouble()` / `.toInt()` casting, enum `.fromName` fallbacks, `MaterialCategory.builtInPresets()` (9 built-in universal categories with Hindi/English labels & icon keys), and `SizeVariant.specSignature` normalizing trimmed lowercase label + dimension values + unit so partial transfers match identical variants cleanly.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/models_serialization_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/stock/data/ lib/features/khata_reorder/data/ test/core/models_serialization_test.dart
git commit -m "feat(models): add store, hierarchy, variant, movement, party, and reorder models"
```

---

### Task 3: Pure-Dart `StockCalculator` & `PartyKhataCalculator`

**Files:**
- Create: `lib/core/calc/stock_calculator.dart`
- Create: `lib/core/calc/party_khata_calculator.dart`
- Test: `test/core/calculators_test.dart`

**Interfaces:**
- Consumes: Task 2 models (`MaterialItem`, `SizeVariant`, `StockMovement`, `PartyProfile`, `PartyEntry`)
- Produces:
  - `MovementValidationException`
  - `MovementOutcome` (`updatedSourceVariant`, `destinationVariant`, `createdDestinationItem`, `movements`, `linkedPartyEntry`)
  - `StockCalculator.createOpeningVariant(...) -> ({SizeVariant variant, StockMovement openingMovement})`
  - `StockCalculator.applyMovement({required MaterialItem sourceItem, required SizeVariant sourceVariant, required MovementType type, required double quantity, double? adjustmentTargetQty, String? targetStoreId, String? targetBinId, List<MaterialItem> targetStoreItems = const [], List<SizeVariant> targetStoreVariants = const [], PartyProfile? party, double ratePerUnit = 0, String referenceNo = '', String note = '', List<String> photoPaths = const [], required String dateKey, required int nowMs, required String Function() idGen}) -> MovementOutcome`
  - `PartyBalanceSummary` (`party`, `netRupees`, `unreturnedMaterials`: `List<PartyMaterialBalance>`, `totalIssuedCount`, `totalReturnedCount`)
  - `PartyMaterialBalance` (`itemId`, `variantId`, `itemName`, `sizeLabel`, `unit`, `issuedQty`, `returnedQty`, `pendingQty`)
  - `PartyKhataCalculator.summarizeParty({required PartyProfile party, required List<PartyEntry> entries}) -> PartyBalanceSummary`

- [ ] **Step 1: Write the failing test `test/core/calculators_test.dart`**

Pin Review Focus #1 (reject `<= 0` movement qty and negative stock on `outIssue`/`transferOut`), #3 (partial & cross-godown transfer matching without `skuOrCode`, whole-variant move vs split), and #4 (zero-rate worker material issue qty balance + return updating qty & net `₹` balance):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/core/calc/party_khata_calculator.dart';
import 'package:smart_organizer/core/calc/stock_calculator.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

void main() {
  var seq = 0;
  String nextId() => 'id-${++seq}';

  test('Opening stock emits opening movement; OUT rejects negative balance and <= 0 qty', () {
    final created = StockCalculator.createOpeningVariant(
      variant: const SizeVariant(
        variantId: 'v1', itemId: 'i1', storeId: 's1', binId: 'b1',
        label: '1/2"', quantity: 50, unit: StockUnit.pcs,
      ),
      dateKey: '2026-12-22', nowMs: 1000, idGen: nextId,
    );
    expect(created.openingMovement?.type, MovementType.opening);
    expect(created.openingMovement?.signedDelta, 50);

    const item = MaterialItem(itemId: 'i1', storeId: 's1', name: 'Pipe', categoryId: 'pipes');
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item, sourceVariant: created.variant, type: MovementType.outIssue,
        quantity: 0, dateKey: '2026-12-22', nowMs: 1100, idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
    expect(
      () => StockCalculator.applyMovement(
        sourceItem: item, sourceVariant: created.variant, type: MovementType.outIssue,
        quantity: 51, dateKey: '2026-12-22', nowMs: 1100, idGen: nextId,
      ),
      throwsA(isA<MovementValidationException>()),
    );
  });

  test('Same-store partial transfer splits into new bin variant and cross-godown matches without SKU', () {
    const srcItem = MaterialItem(itemId: 'i1', storeId: 's1', name: 'GI Pipe', brandOrGrade: 'Tata', categoryId: 'pipes');
    const srcVar = SizeVariant(variantId: 'v1', itemId: 'i1', storeId: 's1', binId: 'b1', label: '1/2"', quantity: 100, unit: StockUnit.pcs);

    final partial = StockCalculator.applyMovement(
      sourceItem: srcItem, sourceVariant: srcVar, type: MovementType.transferOut,
      quantity: 20, targetStoreId: 's1', targetBinId: 'b2',
      targetStoreItems: const [srcItem], targetStoreVariants: const [srcVar],
      dateKey: '2026-12-22', nowMs: 2000, idGen: nextId,
    );
    expect(partial.updatedSourceVariant.quantity, 80);
    expect(partial.destinationVariant?.binId, 'b2');
    expect(partial.destinationVariant?.quantity, 20);
    expect(partial.movements.length, 2);

    const destExistingItem = MaterialItem(itemId: 'i2', storeId: 's2', name: 'gi pipe', brandOrGrade: 'tata', categoryId: 'pipes');
    const destExistingVar = SizeVariant(variantId: 'v2', itemId: 'i2', storeId: 's2', binId: 'b9', label: '1/2"', quantity: 5, unit: StockUnit.pcs);

    final cross = StockCalculator.applyMovement(
      sourceItem: srcItem, sourceVariant: partial.updatedSourceVariant, type: MovementType.transferOut,
      quantity: 15, targetStoreId: 's2', targetBinId: 'b9',
      targetStoreItems: const [destExistingItem], targetStoreVariants: const [destExistingVar],
      dateKey: '2026-12-22', nowMs: 3000, idGen: nextId,
    );
    expect(cross.updatedSourceVariant.quantity, 65);
    expect(cross.createdDestinationItem, isNull);
    expect(cross.destinationVariant?.variantId, 'v2');
    expect(cross.destinationVariant?.quantity, 20);
  });

  test('PartyKhataCalculator tracks zero-rate worker material balances and unified rupee balance', () {
    const worker = PartyProfile(partyId: 'p1', storeId: 's1', name: 'Ramesh', role: PartyRole.worker);
    final summary = PartyKhataCalculator.summarizeParty(
      party: worker,
      entries: const [
        PartyEntry(entryId: 'e1', storeId: 's1', partyId: 'p1', itemId: 'i1', variantId: 'v1', entryType: PartyEntryType.materialIssued, itemSummary: 'GI Pipe', sizeLabelSnapshot: '1/2"', quantity: 5, unit: 'pcs', amount: 0, dateKey: '2026-12-22'),
        PartyEntry(entryId: 'e2', storeId: 's1', partyId: 'p1', itemId: 'i1', variantId: 'v1', entryType: PartyEntryType.materialReturned, itemSummary: 'GI Pipe', sizeLabelSnapshot: '1/2"', quantity: 2, unit: 'pcs', amount: 0, dateKey: '2026-12-22'),
        PartyEntry(entryId: 'e3', storeId: 's1', partyId: 'p1', entryType: PartyEntryType.cashPaid, amount: 500, dateKey: '2026-12-22'),
        PartyEntry(entryId: 'e4', storeId: 's1', partyId: 'p1', entryType: PartyEntryType.cashReceived, amount: 200, dateKey: '2026-12-22'),
      ],
    );
    expect(summary.unreturnedMaterials.single.pendingQty, 3);
    expect(summary.netRupees, 300);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/calculators_test.dart`
Expected: FAIL because calculators do not exist.

- [ ] **Step 3: Implement `lib/core/calc/stock_calculator.dart` & `lib/core/calc/party_khata_calculator.dart`**

Implement exact Spec Section 6 rules:
- Whole-variant same-store move (`quantity == sourceVariant.quantity` and no matching variant in `targetBinId`) updates `binId` in place; partial or matching-target splits/merges via `specSignature`.
- Cross-godown transfer matches destination `MaterialItem` by trimmed `skuOrCode` (if non-empty) else normalized `name + brandOrGrade`, cloning if absent, and produces linked `transferOut` + `transferIn` with shared `transferGroupId`.
- `adjustment` computes `signedDelta = adjustmentTargetQty - sourceVariant.quantity` (rejects `< 0`).
- `PartyKhataCalculator` computes per-item `pendingQty = issued - returned` (`> 0.0001`) and unified `netRupees`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/calculators_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/calc/ test/core/calculators_test.dart
git commit -m "feat(calc): implement pure-Dart stock transfer and party khata calculators"
```

---

### Task 4: Multi-Device QR & LAN Sync Codec + HTTP Server

**Files:**
- Create: `lib/features/locations_sync/sync/store_sync_codec.dart`
- Create: `lib/features/locations_sync/sync/store_lan_sync_service.dart`
- Test: `test/core/store_sync_codec_test.dart`

**Interfaces:**
- Consumes: Task 2 models (`GodownStore`, `StorageRack`, `StorageBin`, `MaterialCategory`, `MaterialItem`, `SizeVariant`, `StockMovement`, `PartyProfile`, `PartyEntry`, `ReorderItem`)
- Produces:
  - `StoreSyncBundle`: `store`, `racks`, `bins`, `categories`, `items`, `variants`, `movements`, `parties`, `partyEntries`, `reorderItems`, `deletedCategoryIds`
  - `StoreMergeResult` (`merged`, `addedItems`, `addedMovements`, `clampedConflictCount`, `strippedRemotePhotos`)
  - `QrCapacityExceededException`
  - `StoreSyncCodec.encodeSnapshotQr(StoreSyncBundle bundle, {int maxQrBytes = 2500, int maxVariants = 120}) -> String`
  - `StoreSyncCodec.decodeSnapshotQr(String raw) -> StoreSyncBundle?`
  - `StoreSyncCodec.encodeLiveSyncQr(StoreLiveSyncEndpoint endpoint) -> String`
  - `StoreSyncCodec.decodeLiveSyncQr(String raw) -> StoreLiveSyncEndpoint?`
  - `StoreSyncCodec.mergeBundles({required StoreSyncBundle local, required StoreSyncBundle incoming, required bool Function(String path) localFileExists})`
  - `StoreLanSyncServer.start(...)`, `StoreLanSyncClient.syncWithHost(...)` (matching `Lebar`'s `RoomLanSyncServer` private IPv4 Wi-Fi/Hotspot priority + token auth)

- [ ] **Step 1: Write the failing test `test/core/store_sync_codec_test.dart`**

Pin Review Focus #2 (initial peer variant non-double-counting, concurrent `outIssue` vs `Adjustment` reconciliation with clamping, tombstones) & #5 (Offline QR capacity guard rejecting oversized bundles rather than truncating movements, and stripping missing remote `photoPaths`):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/features/locations_sync/sync/store_sync_codec.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

void main() {
  test('Initial peer variant import does not double-count opening movements and strips missing remote photos', () {
    final emptyLocal = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
    );
    final incoming = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      categories: const [MaterialCategory(categoryId: 'custom-1', nameEn: 'Welding', nameHi: 'वेल्डिंग', isBuiltIn: false, updatedAtMs: 500)],
      items: const [MaterialItem(itemId: 'i1', storeId: 's1', name: 'Rod', categoryId: 'custom-1', photoPaths: ['/remote/only.jpg'], updatedAtMs: 500)],
      variants: const [SizeVariant(variantId: 'v1', itemId: 'i1', storeId: 's1', binId: '', label: '10mm', quantity: 40, unit: StockUnit.pcs, updatedAtMs: 500)],
      movements: const [
        StockMovement(movementId: 'm1', storeId: 's1', itemId: 'i1', variantId: 'v1', type: MovementType.opening, quantity: 40, signedDelta: 40, balanceBefore: 0, balanceAfter: 40, dateKey: '2026-12-22', createdAtMs: 500, updatedAtMs: 500),
      ],
    );

    final res = StoreSyncCodec.mergeBundles(
      local: emptyLocal,
      incoming: incoming,
      localFileExists: (_) => false,
    );
    expect(res.merged.variants.single.quantity, 40);
    expect(res.merged.items.single.photoPaths, isEmpty);
    expect(res.strippedRemotePhotos, 1);
    expect(res.merged.categories.single.categoryId, 'custom-1');
  });

  test('Concurrent Adjustment vs peer OUT movements reconcile cleanly and clamp >= 0', () {
    final local = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      items: const [MaterialItem(itemId: 'i1', storeId: 's1', name: 'Pipe', categoryId: 'pipes')],
      variants: const [SizeVariant(variantId: 'v1', itemId: 'i1', storeId: 's1', binId: '', label: '1"', quantity: 10, unit: StockUnit.pcs, updatedAtMs: 2000)],
      movements: const [
        StockMovement(movementId: 'm-adj', storeId: 's1', itemId: 'i1', variantId: 'v1', type: MovementType.adjustment, quantity: 5, signedDelta: -5, balanceBefore: 15, balanceAfter: 10, dateKey: '2026-12-22', createdAtMs: 2000, updatedAtMs: 2000),
      ],
    );
    final incoming = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      items: const [MaterialItem(itemId: 'i1', storeId: 's1', name: 'Pipe', categoryId: 'pipes')],
      variants: const [SizeVariant(variantId: 'v1', itemId: 'i1', storeId: 's1', binId: '', label: '1"', quantity: 3, unit: StockUnit.pcs, updatedAtMs: 3000)],
      movements: const [
        StockMovement(movementId: 'm-old-out', storeId: 's1', itemId: 'i1', variantId: 'v1', type: MovementType.outIssue, quantity: 4, signedDelta: -4, balanceBefore: 15, balanceAfter: 11, dateKey: '2026-12-22', createdAtMs: 1500, updatedAtMs: 1500),
        StockMovement(movementId: 'm-new-out', storeId: 's1', itemId: 'i1', variantId: 'v1', type: MovementType.outIssue, quantity: 12, signedDelta: -12, balanceBefore: 15, balanceAfter: 3, dateKey: '2026-12-22', createdAtMs: 3000, updatedAtMs: 3000),
      ],
    );

    final res = StoreSyncCodec.mergeBundles(local: local, incoming: incoming, localFileExists: (_) => true);
    // m-old-out (1500ms) predates m-adj (2000ms) so ignored; m-new-out (3000ms, -12) applies to 10 -> clamped to 0
    expect(res.merged.variants.single.quantity, 0);
    expect(res.clampedConflictCount, 1);
  });

  test('encodeSnapshotQr throws QrCapacityExceededException above variant or byte threshold', () {
    final manyVariants = List.generate(
      125,
      (i) => SizeVariant(variantId: 'v$i', itemId: 'i1', storeId: 's1', binId: '', label: 'S$i', quantity: 1, unit: StockUnit.pcs),
    );
    final bundle = StoreSyncBundle(
      store: const GodownStore(storeId: 's1', name: 'Main', code: 'M'),
      variants: manyVariants,
    );
    expect(() => StoreSyncCodec.encodeSnapshotQr(bundle), throwsA(isA<QrCapacityExceededException>()));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/store_sync_codec_test.dart`
Expected: FAIL because sync files do not exist.

- [ ] **Step 3: Implement `store_sync_codec.dart` & `store_lan_sync_service.dart`**

Implement compact JSON + `gzip` + `base64url` codec, tombstone suppression (`deletedRackIds`..`deletedCategoryIds`), exact Spec Section 8 merge rules, and `StoreLanSyncServer` / `StoreLanSyncClient` mirroring `Lebar`'s `RoomLanSyncServer`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/store_sync_codec_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/locations_sync/sync/ test/core/store_sync_codec_test.dart
git commit -m "feat(sync): implement QR snapshot codec, tombstone merge, and LAN sync server"
```

---

### Task 5: `LocalStore` (`Hive`) & Core State Controllers

**Files:**
- Create: `lib/core/database/local_store.dart`
- Create: `lib/features/reports_settings/state/settings_controller.dart`
- Create: `lib/features/stock/state/store_controller.dart`
- Create: `lib/features/khata_reorder/state/khata_reorder_controller.dart`
- Test: `test/core/controllers_store_test.dart`

**Interfaces:**
- Consumes: Task 2 models, Task 3 calculators, Task 4 `StoreSyncCodec`
- Produces:
  - `LocalStore.init({String? testDir})`, `exportAllBoxesMap()`, `importAllBoxesMap(Map<String, dynamic>)`, typed read/write/delete helpers for all 11 boxes (`settingsBox`, `storesBox`, `racksBox`, `binsBox`, `categoriesBox`, `itemsBox`, `variantsBox`, `movementsBox`, `partiesBox`, `partyEntriesBox`, `reorderBox`)
  - `SettingsController` (`ChangeNotifier`): `languageCode`, `themeMode`, `accentColor`, `activeStoreId` (`'__ALL__'` or specific `storeId`), `userName`, `businessType` (`BusinessType.company | BusinessType.shop`), `companyName`, `appLockEnabled`, `onboardingDone`, `defaultUnit`, `setLanguage`, `setThemeMode`, `setAccentColor`, `setActiveStoreId`, `setBusinessProfile`, `setAppLock`, `completeOnboarding`
  - `StoreController` (`ChangeNotifier`): `stores`, `activeStore`, `isAllLocationsSelected`, `racksForStore`, `binsForRack`, `categories`, `itemsForScope(String activeStoreId)`, `variantsForItem`, `variantsInBin`, `movementsForScope(String activeStoreId)`, `lowStockVariantsForScope(String activeStoreId)`, `createStore`, `saveRack`, `saveBin`, `deleteBin(String binId, {String? moveVariantsToBinId})`, `saveCategory`, `saveNewItemWithVariant`, `deleteItem`, `recordMovement(MovementInput)`, `exportStoreBundle(String storeId)`, `applySyncBundle(StoreSyncBundle)`
  - `KhataReorderController` (`ChangeNotifier`): `partiesForStore`, `saveParty`, `deleteParty`, `addCashEntry`, `ingestLinkedMovement(StockMovement, MaterialItem, SizeVariant)`, `summaryForParty(String partyId)`, `reorderItemsForStore`, `saveReorderItem`, `toggleReorderDone`, `deleteReorderItem`

- [ ] **Step 1: Write the failing test `test/core/controllers_store_test.dart`**

Pin Review Focus #1 (skipping corrupt raw Hive map entries on init), #3 (`deleteBin` throws `BinNotEmptyException` when variants exist without `moveVariantsToBinId`, and relocates cleanly when provided), and #4 (`StoreController.recordMovement` with `partyId` updates `KhataReorderController` and `returnIn` increments bin stock + reduces pending party qty):

```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/khata_reorder/state/khata_reorder_controller.dart';
import 'package:smart_organizer/features/reports_settings/state/settings_controller.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/state/store_controller.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_ctrl_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('LocalStore skips corrupt map rows, deleteBin requires relocation, and Party return updates stock', () async {
    // Inject corrupt row directly into itemsBox
    await Hive.box<dynamic>(LocalStore.itemsBoxName).put('bad-row', 'not-a-map');

    final settings = SettingsController()..load();
    final khata = KhataReorderController()..load();
    final store = StoreController(khataController: khata)..load();

    final st = await store.createStore(name: 'Main Godown', code: 'MAIN');
    await settings.setActiveStoreId(st.storeId);
    final rack = await store.saveRack(storeId: st.storeId, name: 'Rack A', code: 'RA');
    final bin1 = await store.saveBin(storeId: st.storeId, rackId: rack.rackId, shelfLabel: 'S1', binCode: 'RA-S1');
    final bin2 = await store.saveBin(storeId: st.storeId, rackId: rack.rackId, shelfLabel: 'S2', binCode: 'RA-S2');

    final itemRes = await store.saveNewItemWithVariant(
      storeId: st.storeId, name: 'GI Pipe', categoryId: 'pipes',
      binId: bin1.binId, variantLabel: '1/2"', initialQty: 20, unit: StockUnit.pcs, minStockAlert: 5,
    );
    expect(store.variantsInBin(bin1.binId).single.quantity, 20);

    // Deleting non-empty bin without relocation target throws
    expect(() => store.deleteBin(bin1.binId), throwsA(isA<BinNotEmptyException>()));

    final worker = await khata.saveParty(storeId: st.storeId, name: 'Ramesh', role: PartyRole.worker);
    await store.recordMovement(
      MovementInput(
        storeId: st.storeId, itemId: itemRes.item.itemId, variantId: itemRes.variant.variantId,
        type: MovementType.outIssue, quantity: 6, party: worker, ratePerUnit: 0,
      ),
    );
    expect(store.variantsInBin(bin1.binId).single.quantity, 14);
    expect(khata.summaryForParty(worker.partyId).unreturnedMaterials.single.pendingQty, 6);

    await store.recordMovement(
      MovementInput(
        storeId: st.storeId, itemId: itemRes.item.itemId, variantId: itemRes.variant.variantId,
        type: MovementType.returnIn, quantity: 2, targetBinId: bin2.binId, party: worker,
      ),
    );
    expect(khata.summaryForParty(worker.partyId).unreturnedMaterials.single.pendingQty, 4);

    // Relocate bin1 remaining variant to bin2 and delete bin1
    await store.deleteBin(bin1.binId, moveVariantsToBinId: bin2.binId);
    expect(store.binsForStore(st.storeId).any((b) => b.binId == bin1.binId), isFalse);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/controllers_store_test.dart`
Expected: FAIL because `LocalStore` and controllers do not exist.

- [ ] **Step 3: Implement `local_store.dart`, `settings_controller.dart`, `store_controller.dart`, & `khata_reorder_controller.dart`**

Ensure `LocalStore.init({String? testDir})` uses `Hive.initFlutter('smart_organizer')` in app mode, seeds built-in categories on first launch, handles corrupt entries cleanly, and executes `StoreController.recordMovement` atomically (persisting variant + movement + linked `PartyEntry` before calling `notifyListeners()`).

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/controllers_store_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/database/ lib/features/reports_settings/state/ lib/features/stock/state/ lib/features/khata_reorder/state/ test/core/controllers_store_test.dart
git commit -m "feat(state): implement Hive LocalStore and Settings, Store, and Khata controllers"
```

---

### Task 6: Bilingual `AppStrings`, Core UI Shell Components (`FloatingNavBar`, `AppLockGate`), & Services (`PhotoProof`, `Backup`, `PDF`)

**Files:**
- Create: `lib/core/i18n/app_strings.dart`
- Create: `lib/core/widgets/photo_viewer_page.dart`, `lib/core/widgets/qr_code_box.dart`
- Create: `lib/app/app_lock_gate.dart`, `lib/app/floating_nav_bar.dart`
- Create: `lib/services/photo_proof_service.dart`, `lib/services/backup_service.dart`, `lib/services/pdf_report_service.dart`, `lib/services/share_card_service.dart`
- Test: `test/core/backup_pdf_test.dart`

**Interfaces:**
- Consumes: `LocalStore`, Task 2 models, `AppDateUtils`, `AppFormatters`
- Produces:
  - `AppStrings(bool hindi)` (full Hindi & English copy for all 4 tabs, units, categories, actions, alerts)
  - `FloatingNavBar` (spring-animated pill nav matching `Lebar`) & `AppLockGate` (`local_auth`)
  - `PhotoViewerPage`, `QrCodeBox`
  - `PhotoProofService.captureAndStamp(...)`, `PhotoProofService.deleteOrphanedPhotos(Set<String> activePaths)`
  - `BackupService.createBackupZip({required String targetDirPath})` & `BackupService.restoreBackupZip(File zipFile)` (with path-traversal check & `manifest.json` verification before overwriting boxes!)
  - `PdfReportService`: `generateStockReportPdf(...)`, `generateChallanPdf(...)`, `generateQrStickersPdf(...)`, `sharePdf(File, {required String title})` (all ASCII-safe `Rs.`)
  - `ShareCardService`: captures `GlobalKey` `RepaintBoundary` widget to PNG and shares via `share_plus`

- [ ] **Step 1: Write the failing test `test/core/backup_pdf_test.dart`**

Pin Review Focus #5 (reject path-traversal `../evil` zip entries & missing `manifest.json` without wiping existing Hive boxes, plus clean `.zip` roundtrip and non-empty ASCII PDF generation):

```dart
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:smart_organizer/core/database/local_store.dart';
import 'package:smart_organizer/features/stock/data/godown_store.dart';
import 'package:smart_organizer/features/stock/data/material_item.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';
import 'package:smart_organizer/features/stock/data/storage_bin.dart';
import 'package:smart_organizer/services/backup_service.dart';
import 'package:smart_organizer/services/pdf_report_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('so_svc_test_');
    await LocalStore.init(testDir: tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('BackupService rejects path traversal zip without clearing live store, and roundtrips valid zip', () async {
    await LocalStore.writeStore(const GodownStore(storeId: 's1', name: 'SafeStore', code: 'SAFE'));

    final badArchive = Archive()
      ..addFile(ArchiveFile.string('manifest.json', '{"version":1}'))
      ..addFile(ArchiveFile.string('../escape.txt', 'bad'));
    final badZip = File('${tempDir.path}/bad.zip')..writeAsBytesSync(ZipEncoder().encode(badArchive));

    expect(() => BackupService.restoreBackupZip(badZip), throwsA(isA<BackupValidationException>()));
    expect(LocalStore.readStores().single.name, 'SafeStore');

    final goodZip = await BackupService.createBackupZip(targetDirPath: tempDir.path);
    await LocalStore.clearAllForTest();
    expect(LocalStore.readStores(), isEmpty);

    await BackupService.restoreBackupZip(goodZip);
    expect(LocalStore.readStores().single.name, 'SafeStore');
  });

  test('PdfReportService generates ASCII-safe stock report and QR sticker sheet PDF bytes', () async {
    final stockPdf = await PdfReportService.generateStockReportPdf(
      outDirPath: tempDir.path,
      storeName: 'Main Godown (मेन)',
      items: const [MaterialItem(itemId: 'i1', storeId: 's1', name: 'GI Pipe', categoryId: 'pipes')],
      variants: const [SizeVariant(variantId: 'v1', itemId: 'i1', storeId: 's1', binId: 'b1', label: '1/2"', quantity: 10, unit: StockUnit.pcs, unitRate: 250)],
      bins: const [StorageBin(binId: 'b1', storeId: 's1', rackId: 'r1', shelfLabel: 'S1', binCode: 'RA-S1')],
    );
    expect(stockPdf.existsSync(), isTrue);
    expect(stockPdf.lengthSync(), greaterThan(500));

    final qrPdf = await PdfReportService.generateQrStickersPdf(
      outDirPath: tempDir.path,
      storeName: 'Main Godown',
      bins: const [StorageBin(binId: 'b1', storeId: 's1', rackId: 'r1', shelfLabel: 'S1', binCode: 'RA-S1')],
    );
    expect(qrPdf.existsSync(), isTrue);
    expect(qrPdf.lengthSync(), greaterThan(500));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/backup_pdf_test.dart`
Expected: FAIL because services do not exist.

- [ ] **Step 3: Implement `app_strings.dart`, core widgets, `app_lock_gate.dart`, `floating_nav_bar.dart`, and the 4 services**

Ensure `BackupService` validates every archive path (`!path.contains('..') && !path.startsWith('/')`) and parses `manifest.json` + JSON payload BEFORE touching any live Hive box; `PdfReportService` uses `_asciiSafe(...)` and `AppFormatters.formatAsciiInr(...)`; `PhotoProofService` stamps `dd MMM yyyy • hh:mm a | <asciiTag>` inside `Isolate.run`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/backup_pdf_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/i18n/ lib/core/widgets/ lib/app/app_lock_gate.dart lib/app/floating_nav_bar.dart lib/services/ test/core/backup_pdf_test.dart
git commit -m "feat(services): add i18n strings, floating nav, app lock, backup, photo proof, and PDF services"
```

---

### Task 7: App Entry, 4-Step Onboarding & `HomeShell`

**Files:**
- Create: `lib/main.dart`, `lib/app/smart_organizer_app.dart`, `lib/app/home_shell.dart`
- Create: `lib/features/onboarding/pages/onboarding_page.dart`
- Test: `test/widgets/onboarding_shell_smoke_test.dart`

**Interfaces:**
- Consumes: `SettingsController`, `StoreController`, `KhataReorderController`, `AppTheme`, `AppStrings`, `FloatingNavBar`, `AppLockGate`
- Produces:
  - `SmartOrganizerApp` (MultiProvider root, `MaterialApp` with Hindi/English locales, onboarding gate)
  - `OnboardingPage` (Complete 4-step swipeable setup matching `Lebar`: Step 1 Language `हिंदी`/`English` + Offline badge; Step 2 `Create Company` vs `Create Shop` selector + Business Name + Manager/Owner Name; Step 3 Multi-Location Raw Material Places creator with Company/Shop presets + custom place add/remove so one Company can configure multiple raw-material locations immediately; Step 4 Category chips + Default Unit + Quick preview -> `"Start Organizing"`)
  - `HomeShell` (`IndexedStack` with 4 tabs + `FloatingNavBar` scroll-compact animation + `QuickActionHub` / Android back handling)

- [ ] **Step 1: Write the failing test `test/widgets/onboarding_shell_smoke_test.dart`**

Verify onboarding renders `Create Company` and `Create Shop` options, allows adding multiple raw-material places for a company (e.g., `Main Raw Material Godown` and `Cutting Bay`), transitions into `HomeShell` with those stores populated, and switches across the 4 `FloatingNavBar` tabs without overflow or exceptions.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/onboarding_shell_smoke_test.dart`
Expected: FAIL because `SmartOrganizerApp`, `OnboardingPage`, and `HomeShell` do not exist.

- [ ] **Step 3: Implement `main.dart`, `smart_organizer_app.dart`, `onboarding_page.dart`, and placeholder-wired `home_shell.dart`**

Match `Lebar`'s `_AmbientGlow` + `PageView` onboarding flow and `HomeShell` `NotificationListener<ScrollUpdateNotification>` compact nav behavior.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/onboarding_shell_smoke_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/main.dart lib/app/smart_organizer_app.dart lib/app/home_shell.dart lib/features/onboarding/ test/widgets/onboarding_shell_smoke_test.dart
git commit -m "feat(app): implement SmartOrganizerApp, 4-step OnboardingPage, and HomeShell"
```

---

### Task 8: Tab 0 — Stock Home, Search, Item/Variant Details & Quick Movement Sheet

**Files:**
- Create: `lib/features/stock/pages/stock_home_page.dart`
- Create: `lib/features/stock/widgets/stock_summary_card.dart`
- Create: `lib/features/stock/widgets/item_detail_sheet.dart`
- Create: `lib/features/stock/widgets/add_edit_item_sheet.dart`
- Create: `lib/features/stock/widgets/variant_editor_sheet.dart`
- Create: `lib/features/stock/widgets/stock_movement_sheet.dart`
- Test: `test/widgets/stock_home_widget_test.dart`

**Interfaces:**
- Consumes: `StoreController`, `KhataReorderController`, `SettingsController`, `ExpressCard`, `AppStrings`, `PhotoProofService`, `PhotoViewerPage`
- Produces:
  - `StockHomePage`: Business header + Location switcher (`All Locations` across the Company/Shop OR any specific Raw Material Place/Godown), instant live Search (by item name, SKU, brand, tag, size label, rack/bin code), QR scanner trigger, Quick strip (`+ IN`, `- OUT`, `⇄ Transfer`, `+ Item`), `StockSummaryCard` (`MiniStatRow`), filter chips (`All`, `Low Stock`, `Out of Stock`, `Category`, `Photos`), `ExpressCard` item cards with Location badge + bin-grouped `SizeVariant` pills.
  - `StockMovementSheet.show(BuildContext, {MovementType initialType, MaterialItem? item, SizeVariant? variant, PartyProfile? preselectedParty, String? preselectedToBinId})`

- [ ] **Step 1: Write the failing test `test/widgets/stock_home_widget_test.dart`**

Verify adding an item with a `SizeVariant`, filtering by `Low Stock` / Search text, running `StockMovementSheet` (`OUT` then `Partial Transfer`), and confirming UI quantities, movement history, and low-stock badge update accurately.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/stock_home_widget_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `StockHomePage` and its 5 sheets/widgets**

Ensure `StockMovementSheet` displays live `Current -> New Balance` preview, validates negative balances inline, supports Party selection (`worker`/`supplier`/`customer`), Store + Bin destination pickers in `Transfer` mode, and Photo Proof capture via `PhotoProofService`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/stock_home_widget_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/stock/pages/ lib/features/stock/widgets/ test/widgets/stock_home_widget_test.dart
git commit -m "feat(stock): build StockHomePage, item/variant editors, and StockMovementSheet"
```

---

### Task 9: Tab 1 — Locations (`Godown -> Rack -> Bin`), QR Stickers & LAN Sync UI

**Files:**
- Create: `lib/features/locations_sync/pages/locations_sync_page.dart`
- Create: `lib/features/locations_sync/widgets/manage_store_sheet.dart`
- Create: `lib/features/locations_sync/widgets/manage_rack_bin_sheet.dart`
- Create: `lib/features/locations_sync/widgets/bin_detail_sheet.dart`
- Create: `lib/features/locations_sync/widgets/store_qr_sync_sheet.dart`
- Create: `lib/features/locations_sync/widgets/store_qr_scanner_sheet.dart`
- Modify: `lib/app/home_shell.dart`, `lib/features/stock/pages/stock_home_page.dart` (wire QR scanner trigger)
- Test: `test/widgets/locations_sync_widget_test.dart`

**Interfaces:**
- Consumes: `StoreController`, `StoreLanSyncServer`, `StoreLanSyncClient`, `StoreSyncCodec`, `QrCodeBox`, `PdfReportService`, `StockMovementSheet`
- Produces:
  - `LocationsSyncPage`: Store switcher, `[Scan QR]` + `[QR & LAN Sync]` bar, `ExpressGroup` Rack -> Bin tree with shelf photos & item counts.
  - `BinDetailSheet`: Bin contents, `[+ IN Here]`, `[Transfer from Bin]`, `[QR Sticker]` (`QrCodeBox` + single-bin/sheet PDF share), safe `[Delete Bin]` with relocation picker.
  - `StoreQrScannerSheet`: scans Bin QR (`so://bin/...`), Item/Variant barcode (`barcodeOrQr`/`skuOrCode`), Live Sync QR (`so-sync://...`), and Offline Snapshot QR (`so-snap://...`), plus gallery QR & paste dialog (`Lebar` pattern).

- [ ] **Step 1: Write the failing test `test/widgets/locations_sync_widget_test.dart`**

Verify creating a Godown -> Rack -> Bin, opening `BinDetailSheet`, validating safe bin deletion with variant relocation, and routing parsed Bin QR / Live Sync QR / Barcode payloads to the right sheet.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/locations_sync_widget_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `LocationsSyncPage` and its 5 sheets, and wire QR button in `StockHomePage`**

Match `Lebar`'s `RoomBookPage` + `RoomQrSyncSheet` + `RoomQrScannerSheet` layout and live server event log UI.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/locations_sync_widget_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/locations_sync/ lib/features/stock/pages/stock_home_page.dart lib/app/home_shell.dart test/widgets/locations_sync_widget_test.dart
git commit -m "feat(locations): build Godown/Rack/Bin explorer, QR scanner, and LAN sync sheets"
```

---

### Task 10: Tab 2 — Party Khata & Reorder Checklist UI + WhatsApp Share Cards

**Files:**
- Create: `lib/features/khata_reorder/pages/tools_organizer_page.dart`
- Create: `lib/features/khata_reorder/widgets/party_khata_view.dart`
- Create: `lib/features/khata_reorder/widgets/add_party_sheet.dart`
- Create: `lib/features/khata_reorder/widgets/party_khata_sheet.dart`
- Create: `lib/features/khata_reorder/widgets/reorder_view.dart`
- Create: `lib/features/khata_reorder/widgets/add_reorder_sheet.dart`
- Create: `lib/features/khata_reorder/widgets/khata_share_card.dart`
- Create: `lib/features/khata_reorder/widgets/reorder_share_card.dart`
- Modify: `lib/app/home_shell.dart`
- Test: `test/widgets/khata_reorder_widget_test.dart`

**Interfaces:**
- Consumes: `KhataReorderController`, `StoreController`, `PartyKhataCalculator`, `StockMovementSheet`, `ShareCardService`
- Produces:
  - `ToolsOrganizerPage` (`SegmentedButton` toggling `Party Khata` and `Reorder List`, matching `Lebar`'s `ToolsPage`)
  - `PartyKhataSheet`: displays unreturned items breakdown + unified `₹` balance + timeline, `[Record Return]` (launches pre-filled `StockMovementSheet(type: returnIn)`), `[Cash Paid / Received]`, `[WhatsApp Share]` (`KhataShareCard`)
  - `ReorderView`: Auto Low-Stock section (`[Restock IN]` + `[Queue Order]`) + Manual Reorder Checklist (`checkbox`, `estimatedCost`, `preferredSupplier`, `[Share List]`)

- [ ] **Step 1: Write the failing test `test/widgets/khata_reorder_widget_test.dart`**

Verify switching between `Party Khata` and `Reorder List` segments, tapping `[Record Return]` from `PartyKhataSheet` to return items into a bin (updating both stock & pending qty), and seeing auto low-stock items inside `ReorderView` + checking off manual items.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/khata_reorder_widget_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `ToolsOrganizerPage` and its 7 views/sheets/share cards**

Ensure zero-rate worker issues show pending item counts clearly and unified `₹` balance renders role-friendly labels (`Due`, `Payable`, `Settled`).

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/khata_reorder_widget_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/khata_reorder/pages/ lib/features/khata_reorder/widgets/ lib/app/home_shell.dart test/widgets/khata_reorder_widget_test.dart
git commit -m "feat(khata): implement Party Khata, Reorder Checklist, and WhatsApp share cards"
```

---

### Task 11: Tab 3 — Reports (`fl_chart` + PDF Exports), Backup/Restore & Settings

**Files:**
- Create: `lib/features/reports_settings/pages/reports_settings_page.dart`
- Create: `lib/features/reports_settings/pages/settings_page.dart`
- Create: `lib/features/reports_settings/widgets/stock_activity_chart.dart`
- Create: `lib/features/reports_settings/widgets/category_breakdown_card.dart`
- Modify: `lib/app/home_shell.dart`, `lib/features/stock/pages/stock_home_page.dart`, `lib/features/locations_sync/pages/locations_sync_page.dart`, `lib/features/khata_reorder/pages/tools_organizer_page.dart` (wire `SettingsIconButton`)
- Test: `test/widgets/reports_settings_widget_test.dart`

**Interfaces:**
- Consumes: `StoreController`, `SettingsController`, `PdfReportService`, `BackupService`, `fl_chart`, `AppStrings`
- Produces:
  - `ReportsSettingsPage`: 30-day/6-month Stock IN vs OUT `BarChart` (`StockActivityChart`), `CategoryBreakdownCard`, PDF export cards (Stock Valuation PDF, Challan PDF, QR Bin Stickers PDF), Backup/Restore `.zip` tiles, `SettingsIconButton`
  - `SettingsPage`: Hindi/English instant switch, Theme (`System`/`Light`/`Dark`), 5 Accent Color circles, Biometric/PIN App Lock toggle, Default Unit preference, Store Management link

- [ ] **Step 1: Write the failing test `test/widgets/reports_settings_widget_test.dart`**

Verify rendering `ReportsSettingsPage` with sample movements, opening `SettingsPage`, toggling Hindi/English language (updating live strings across tabs), and switching theme/accent color cleanly.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widgets/reports_settings_widget_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `ReportsSettingsPage`, `SettingsPage`, `StockActivityChart`, `CategoryBreakdownCard`, and wire `SettingsIconButton`**

Match `Lebar`'s `EarningsChart` bar geometry & `ExpressGroup` settings tiles.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widgets/reports_settings_widget_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/reports_settings/ lib/app/home_shell.dart lib/features/stock/pages/ lib/features/locations_sync/pages/ lib/features/khata_reorder/pages/ test/widgets/reports_settings_widget_test.dart
git commit -m "feat(reports): implement analytics charts, PDF/backup actions, and SettingsPage"
```

---

### Task 12: Android Native Project Files, Launcher Assets & Final Verification

**Files:**
- Create: `android/build.gradle.kts`, `android/settings.gradle.kts`, `android/gradle.properties`, `android/gradle/wrapper/gradle-wrapper.properties`
- Create: `android/app/build.gradle.kts`, `android/app/proguard-rules.pro`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/procsctools/smartorganizer/MainActivity.kt`
- Create: `android/app/src/main/res/values/strings.xml`, `styles.xml`, `colors.xml`, `values-night/styles.xml`, `values-hi/strings.xml`, `drawable/launch_background.xml`, `drawable-v21/launch_background.xml`, `raw/keep.xml`, launcher mipmaps/vector foreground
- Create: `README.md`

**Interfaces:**
- Consumes: `pubspec.yaml`, `lib/main.dart`, `local_auth` (`FlutterFragmentActivity` in `MainActivity.kt`)
- Produces: Complete buildable Android project (`com.procsctools.smartorganizer`, `minSdk = 24`, `targetSdk = 36`, `INTERNET`, `CAMERA`, `USE_BIOMETRIC`, `POST_NOTIFICATIONS` permissions, release R8/proguard rules, keystore env-var support matching `.github/workflows/build-apk.yml`).

- [ ] **Step 1: Create Android Gradle, Manifest, `MainActivity.kt` (`FlutterFragmentActivity` for `local_auth`), resources, and `README.md`**

Note: Omit Google Play Core dependencies from `android/app/build.gradle.kts` per Spec Section 2 Non-Goals. Use `FlutterFragmentActivity` in `MainActivity.kt` so `local_auth` biometric unlock works on Android.

- [ ] **Step 2: Run full static analysis and test suite (on Flutter SDK environment or GitHub Actions CI)**

Run: `flutter pub get && flutter analyze --no-fatal-infos && flutter test --timeout 60s -r expanded`
Expected: PASS (`0` analyzer errors, all unit & widget tests passing).

- [ ] **Step 3: Build release APK verification (on Flutter SDK environment or CI)**

Run: `flutter build apk --release`
Expected: `build/app/outputs/flutter-apk/app-release.apk` produced cleanly.

- [ ] **Step 4: Commit**

```bash
git add android/ README.md
git commit -m "chore(android): configure Android build, biometric activity, resources, and README"
```

---

## Self-Review Check (Spec Coverage & Consistency)

- **Spec Coverage:** Every section of `2026-12-22-smart-organizer-design.md` maps directly to tasks:
  - Theme, motion, formatters (`Task 1`)
  - All 11 domain entities + units + tombstones + bin QR (`Task 2`)
  - Opening stock, IN/OUT/Return, Partial & Cross-Godown Transfer, Party Qty + `₹` Khata (`Task 3`)
  - QR/LAN sync codec, capacity guard, concurrent merge reconciliation (`Task 4`)
  - `Hive` `LocalStore` + 3 `Provider` controllers (`Task 5`)
  - Bilingual `AppStrings`, `FloatingNavBar`, `AppLockGate`, `PhotoProofService`, `BackupService`, `PdfReportService`, `ShareCardService` (`Task 6`)
  - `OnboardingPage` + `HomeShell` (`Task 7`)
  - Tab 0 `StockHomePage` + sheets (`Task 8`), Tab 1 `LocationsSyncPage` + QR/LAN UI (`Task 9`), Tab 2 `ToolsOrganizerPage` + Khata/Reorder (`Task 10`), Tab 3 `ReportsSettingsPage` + `SettingsPage` (`Task 11`), Android native + CI (`Task 12`).
- **Type Consistency:** All method signatures, model fields (`SizeVariant`, `StockMovement`, `PartyEntry`, `StoreSyncBundle`), and error types (`MovementValidationException`, `QrCapacityExceededException`, `BinNotEmptyException`, `BackupValidationException`) match across Tasks 1-12.
- **Environment Check:** Since Termux lacks local `flutter`, full `flutter test` / `flutter build apk` execution requires either setting up Flutter SDK (with user approval) or pushing to GitHub Actions CI.
