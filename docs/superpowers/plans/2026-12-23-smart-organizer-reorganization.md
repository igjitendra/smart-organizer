# Smart Organizer Reorganization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reorganize `Smart Organizer` (`com.procsctools.smartorganizer`) around a clean Lebar-inspired UX: dynamic module-driven navigation tabs, unified `Store -> Rack -> Bin` drill-down & cascading pickers, lean docked-CTA forms (`ExpressSheetScaffold`), real-time Settings customization & read-only workflow guide, modular <=600-line source files, verified CI release APK/AAB build, and clean sync onto `origin/main`.

**Architecture:** Preserve all existing 11 Hive boxes in `LocalStore`, `StockCalculator`/`PartyKhataCalculator`, `StoreSyncCodec`/`StoreLanSyncService`, `AppFormatters`, and ASCII-safe PDF/photo rules cleanly. Refactor presentation and mega-controllers into small single-purpose widgets (`ExpressSheetScaffold`, `ExpressExpandableSection`, `LocationBinPicker`, `RackHierarchyCard`, `MaterialItemCard`, `StockFilterSheet`, `SetupGuideSheet`, `BackupActionsHelper`) and cohesive Dart `part` modules (`store_controller_locations.dart`, `store_controller_movements.dart`, `store_controller_sync.dart`) so every UI toggle (`SettingsController`) takes effect live across navigation, lists, and forms without dead screens or duplicated logic.

**Tech Stack:** Flutter 3.41.9 / Dart 3.14.x (`provider`, `hive_ce`, `lucide_icons_flutter` 3.1.6, `uuid`), Offline Termux Dart verification (`dart analyze`, `dart format`, `dart run tool/verify_pure_dart.dart`) + GitHub Actions CI (`flutter analyze`, `flutter test` with `LocalStore.init(memoryOnly: true)` inside `FakeAsync`, `flutter build apk --release`, `flutter build appbundle --release`).

**Spec:** [`docs/superpowers/specs/2026-12-23-smart-organizer-reorganization-design.md`](../specs/2026-12-23-smart-organizer-reorganization-design.md)

**Global Constraints:**
- Never alter existing Hive box schemas, box names, `StockCalculator` math, or `StoreSyncCodec` serialization keys.
- Keep `LocalStore.init(memoryOnly: true)` in every widget test so Flutter `FakeAsync` never deadlocks on VM file I/O, and use `tester.ensureVisible` when tapping off-screen scrollable items.
- Only use `LucideIcons.*` constants already verified in `lucide_icons_flutter 3.1.6` (existing repo icon inventory — never invent unverified icon names).
- Maintain complete bilingual support (`en` & `hi`) via `AppStrings`.
- Never embed raw Unicode/₹ in PDF widgets (keep `AppFormatters.formatAsciiInr`).
- Keep every modified or newly extracted Dart file concise (target `<= 550` lines).

**Review Focus:**
1. **Dynamic Tab Index Safety on Live Settings Toggle:** Turning OFF the currently open module (e.g., `enablePdfReports = false` while on `Reports`, or turning off `Khata`/`Locations`) in `SettingsPage` and popping back to `HomeShell` clamps `_index` to `0` (`Stock`) cleanly with no `RangeError` or stale index.
2. **Inline `+ Rack` / `+ Bin` Dropdown Sync:** Creating a Rack or Bin inline inside `LocationBinPicker` immediately inserts the entity into `StoreController`, binds `DropdownButtonFormField` with safe state updates (`ValueKey` / cleared stale child `binId`), and avoids Flutter `DropdownButton` duplicate/missing-value assertions.
3. **Hierarchy OFF vs Cross-Godown Transfer:** Turning OFF `enableLocationsHierarchy` collapses same-store Rack/Bin selectors across `StockMovementSheet`, `AddEditItemSheet`, `VariantEditorSheet`, and `LocationsSyncPage`, while preserving Cross-Godown `Transfer` (store-to-store only) whenever `store.activeStores.length > 1`.
4. **Compact Viewport Docked Forms (`Save` Always Accessible):** Opening `AddEditItemSheet`, `VariantEditorSheet`, or `StockMovementSheet` on small heights (`600px` viewport / soft keyboard open) keeps primary fields visible, `"More Specs"` collapsed by default, and the `Save` CTA pinned in `ExpressSheetScaffold` footer.
5. **Controller Part Split & Sync Invariants:** Extracting `StoreController` CRUD/movement/sync helpers into Dart `part` files (`store_controller_locations.dart`, `store_controller_movements.dart`, `store_controller_sync.dart`) preserves 100% of public API signatures, Hive write order, `_schedulePhotoCleanup()`, and `tool/verify_pure_dart.dart` + `test/core/*` invariants.

---

### Task 1: Shared Express Sheet Scaffolding, Accordions & Bilingual Strings

**Files:**
- Create: `lib/core/widgets/express_sheet_scaffold.dart`
- Create: `lib/core/widgets/express_expandable_section.dart`
- Modify: `lib/core/i18n/app_strings.dart`
- Test: `test/widgets/express_sheet_widgets_test.dart`

**Interfaces:**
- Consumes: `AppTokens`, `AppStrings`, `Express`, `LucideIcons.chevronDown`, `LucideIcons.chevronUp`, `LucideIcons.x`, `LucideIcons.check`.
- Produces:
  - `ExpressSheetScaffold({Key? key, required String title, String? subtitle, Widget? trailing, required Widget child, required String primaryLabel, VoidCallback? onPrimaryPressed, IconData primaryIcon = LucideIcons.check, bool primaryBusy = false, String? secondaryLabel, VoidCallback? onSecondaryPressed, String? errorText})`
  - `ExpressExpandableSection({Key? key, required String title, String? summary, required Widget child, bool initiallyExpanded = false, IconData? icon})`
  - `AppStrings` getters: `storesAndSyncTab`, `moreSpecsLabel`, `optionalDetailsLabel`, `filtersTitle`, `clearAllLabel`, `applyBtn`, `createRackInlineBtn`, `createBinInlineBtn`, `addItemInThisBinBtn`, `autoReorderAddedMsg`, `tapStoreToExploreHint`, `viewSetupGuideTitle`, `viewSetupGuideSubtitle`, `setupGuideTitle`, `setupGuideHierarchyTitle`, `setupGuideHierarchyDesc`, `setupGuideFlowTitle`, `setupGuideFlowDesc`, `setupGuideControlsTitle`, `setupGuideControlsDesc`, `setupGuideGotItBtn`, `racksCountLabel(int)`, `binsCountLabel(int)`, `itemsCountLabel(int)`, `stageSectionLabel`, `stageLabel(MaterialStage)`, `drawingRefLabel`, `saveLeftoverOffcutLabel`, `leftoverOffcutSavedMsg`, `fitFinderTitle`, `fitFinderSubtitle`, `reqLengthLabel`, `reqWidthLabel`, `reqThicknessLabel`, `featOffcutTracking`, `featOffcutTrackingDesc`, `featFitFinder`, `featFitFinderDesc`, `featDrawingRef`, `featDrawingRefDesc`, `workshopPresetBtn`, `generalPresetBtn`.

- [ ] **Step 1: Write failing widget test for `ExpressSheetScaffold` and `ExpressExpandableSection`**

Create `test/widgets/express_sheet_widgets_test.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_organizer/app/theme/app_palette.dart';
import 'package:smart_organizer/app/theme/app_theme.dart';
import 'package:smart_organizer/core/widgets/express_expandable_section.dart';
import 'package:smart_organizer/core/widgets/express_sheet_scaffold.dart';

void main() {
  testWidgets('ExpressSheetScaffold keeps Save pinned and Expandable toggles', (
    tester,
  ) async {
    var saved = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPalette.emerald),
        home: Scaffold(
          body: ExpressSheetScaffold(
            title: 'Test Sheet',
            primaryLabel: 'Save',
            errorText: 'Missing field',
            onPrimaryPressed: () => saved = true,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < 12; i++)
                  SizedBox(height: 56, child: Text('Field $i')),
                const ExpressExpandableSection(
                  title: 'More Specs & Options',
                  summary: 'Dimensions, Rate, Barcode',
                  child: Text('Hidden Dimension Input'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Pinned CTA must be immediately visible and tappable without scrolling body
    expect(find.text('Missing field'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('Save'));
    expect(saved, isTrue);

    // Collapsed section hides child until header tapped
    expect(find.text('More Specs & Options'), findsOneWidget);
    expect(find.text('Hidden Dimension Input'), findsNothing);
    await tester.ensureVisible(find.text('More Specs & Options'));
    await tester.tap(find.text('More Specs & Options'));
    await tester.pumpAndSettle();
    expect(find.text('Hidden Dimension Input'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run analyzer baseline to confirm missing imports fail cleanly**

Run: `dart analyze lib/core/widgets lib/core/i18n`
Expected: `No issues found!` on existing files; `test/widgets/express_sheet_widgets_test.dart` fails analysis cleanly because the two new widgets do not exist yet.

- [ ] **Step 3: Implement `ExpressSheetScaffold` & `ExpressExpandableSection`**

Write `lib/core/widgets/express_sheet_scaffold.dart` (~130 lines):
- Drag handle centered (`width: 38, height: 4`, muted alpha `0.3`).
- Header row: `title` (`fontSize: 19, fontWeight: FontWeight.w900`), optional `subtitle` (`12.5`, `tokens.muted`), optional `trailing`, plus compact `IconButton(icon: const Icon(LucideIcons.x, size: 19), onPressed: () => Navigator.of(context).maybePop())`.
- Hairline divider (`tokens.cardBorder`).
- `Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 12), child: child))`.
- Pinned bottom dock container (`SafeArea(top: false, child: Padding(...))`) padded dynamically for `MediaQuery.viewInsetsOf(context).bottom`:
  - Renders `errorText` (if non-null & non-empty) in `tokens.outOfStock` directly above buttons.
  - Renders optional `secondaryLabel` (`OutlinedButton`) beside `Expanded(child: FilledButton.icon(...))` with `primaryBusy ? CircularProgressIndicator : Icon(primaryIcon)` and `Text(primaryLabel)`.
- Wrap everything in `ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92))`.

Write `lib/core/widgets/express_expandable_section.dart` (~90 lines):
- `StatefulWidget` tracking `_expanded = widget.initiallyExpanded`.
- Renders bordered rounded card (`Express.cardRadius`, `scheme.surfaceContainerLow`, `tokens.cardBorder`):
  - Interactive header (`InkWell` on `Row`: optional `icon`, `title` (`w800`) + collapsed `summary` (`tokens.muted`, `maxLines: 1`), and animated `LucideIcons.chevronUp` / `LucideIcons.chevronDown`).
  - Conditionally mounts `child` wrapped in `AnimatedSize` (`duration: Express.fast`) ONLY when `_expanded` is `true` so hidden optional widgets don't stay in the widget tree when collapsed (clean `findsNothing` semantics & lighter builds).

- [ ] **Step 4: Add new bilingual getters to `lib/core/i18n/app_strings.dart`**

Add after line 426 in `lib/core/i18n/app_strings.dart` (verified non-duplicate with existing getters):
- `storesAndSyncTab`, `moreSpecsLabel`, `optionalDetailsLabel`, `filtersTitle`, `clearAllLabel`, `applyBtn`, `createRackInlineBtn`, `createBinInlineBtn`, `addItemInThisBinBtn`, `autoReorderAddedMsg`, `tapStoreToExploreHint`, `viewSetupGuideTitle`, `viewSetupGuideSubtitle`, `setupGuideTitle`, `setupGuideHierarchyTitle`, `setupGuideHierarchyDesc`, `setupGuideFlowTitle`, `setupGuideFlowDesc`, `setupGuideControlsTitle`, `setupGuideControlsDesc`, `setupGuideGotItBtn`, `racksCountLabel(int count)`, `binsCountLabel(int count)`, `itemsCountLabel(int count)`, `stageSectionLabel`, `stageLabel(MaterialStage stage)`, `drawingRefLabel`, `saveLeftoverOffcutLabel`, `leftoverOffcutSavedMsg`, `fitFinderTitle`, `fitFinderSubtitle`, `reqLengthLabel`, `reqWidthLabel`, `reqThicknessLabel`, `featOffcutTracking`, `featOffcutTrackingDesc`, `featFitFinder`, `featFitFinderDesc`, `featDrawingRef`, `featDrawingRefDesc`, `workshopPresetBtn`, `generalPresetBtn`.

- [ ] **Step 5: Verify formatting & analysis**

Run: `dart format lib/core/widgets/express_sheet_scaffold.dart lib/core/widgets/express_expandable_section.dart lib/core/i18n/app_strings.dart test/widgets/express_sheet_widgets_test.dart && dart analyze`
Expected: `No issues found!` across repo (including `test/widgets/express_sheet_widgets_test.dart`).

- [ ] **Step 6: Commit**

```bash
git add -- lib/core/widgets/express_sheet_scaffold.dart lib/core/widgets/express_expandable_section.dart lib/core/i18n/app_strings.dart test/widgets/express_sheet_widgets_test.dart
git commit -m "feat: add ExpressSheetScaffold, ExpressExpandableSection, and reorganization strings"
```

---

### Task 1B: Workshop Offcut Model, `StockFitCalculator`, Search Upgrade & Workshop `SettingsController` Flags

**Files:**
- Modify: `lib/features/stock/data/size_variant.dart`
- Create: `lib/core/calc/stock_fit_calculator.dart`
- Modify: `lib/features/reports_settings/state/settings_controller.dart`
- Modify: `lib/features/stock/state/store_controller.dart`
- Create: `test/core/stock_fit_calculator_test.dart`
- Modify: `test/core/models_serialization_test.dart`
- Modify: `test/core/controllers_store_test.dart`

**Interfaces:**
- Consumes: `SizeVariant`, `MaterialItem`, `StockUnit`, `DimensionUnit`, `MovementInput`, `StoreController`, `SettingsController`, `LocalStore`, `StockCalculator`.
- Produces:
  - `enum MaterialStage { fullRaw, offcut, inProcess, finished }` (with `fromName`).
  - `SizeVariant` defaulted fields `MaterialStage stage = MaterialStage.fullRaw`, `String drawingRef = ''`, `String sourceVariantId = ''`.
  - `OffcutDraft({required String destinationBinId, String destinationStoreId = '', double? length, double? width, double? thickness, required DimensionUnit dimensionUnit, double quantity = 1.0, StockUnit unit = StockUnit.pcs, String customUnitLabel = '', String label = '', String note = '', List<String> photoPaths = const <String>[]})` + optional `OffcutDraft? leftoverOffcut` field on `MovementInput` and `bool queuedAutoReorder` / `SizeVariant? createdOffcutVariant` on controller movement result (wait: keep `StockCalculator`'s `MovementOutcome` intact or add a thin wrapper `StoreMovementResult({required MovementOutcome outcome, required bool queuedAutoReorder, SizeVariant? createdOffcutVariant})` returned ONLY by `StoreController.recordMovement` or check existing return type of `StoreController.recordMovement`!).
  - Pure-Dart `StockFitCalculator`: `toMillimeters(double? value, DimensionUnit unit)`, `fitsRequiredCut({required SizeVariant variant, double? reqLength, double? reqWidth, double? reqThickness, DimensionUnit reqDimUnit = DimensionUnit.mm})`, `findFittingVariants(...)`, `matchesSearchQuery(...)`.
  - `SettingsController` flags `enableOffcutTracking`, `enableDimensionFitSearch`, `enableDrawingRefField` + `applyShopPreset({required bool workshopMode})`.

- [ ] **Step 1: Inspect `StoreController.recordMovement` signature & callers across `lib/` & `test/`**

Before altering `recordMovement`'s return value or keeping it `MovementOutcome`, check every caller of `recordMovement` via `grep -rn "recordMovement(" lib/ test/ tool/` so zero callers break cleanly. If callers expect `MovementOutcome`, extend `MovementOutcome` with defaulted optional `final bool queuedAutoReorder; final SizeVariant? createdOffcutVariant;` (`this.queuedAutoReorder = false, this.createdOffcutVariant`) — 100% backward compatible across every test!

- [ ] **Step 2: Write failing tests (`test/core/stock_fit_calculator_test.dart`, `models_serialization_test.dart`, `controllers_store_test.dart`)**

1. `test/core/stock_fit_calculator_test.dart`:
   - `120 × 80 × 20 mm` offcut fits required cut `64 × 20 × 15 mm` (even rotated), whereas `50 × 80 × 20 mm` does NOT fit `64 × 20 × 15 mm`.
   - Cross-unit conversion: `1 × 4 × 8 inch` (`25.4 × 101.6 × 203.2 mm`) fits `64 × 20 × 15 mm`!
   - Ranking priority: `MaterialStage.offcut` (`120 × 80 × 20 mm`) ranks ahead of larger `MaterialStage.offcut` (`300 × 200 × 20 mm`), and both rank ahead of `MaterialStage.fullRaw` (`1000 × 500 × 20 mm`)!
   - Zero-quantity offcut (`quantity == 0`) is excluded.
   - Multi-token normalized search: query `'64 20 en31'` matches `EN-31 Block` with dimensions `64 × 20 × 15 mm`; query `'JT-2026-208'` matches variant with `drawingRef: 'JT-2026-208-04-1001'`.
2. `test/core/models_serialization_test.dart`:
   - Roundtrip `SizeVariant` with `stage: MaterialStage.offcut`, `drawingRef: 'JT-2026-208'`, `sourceVariantId: 'v-parent'`, verifying `fullRaw` keeps identical `specSignature` while `offcut` produces a distinct `specSignature`.
3. `test/core/controllers_store_test.dart`:
   - Record `MovementType.outIssue` with `OffcutDraft` saving a leftover `450 × 200 × 20 mm` into `binOffcut.binId`: verify parent plate quantity decremented AND new child `SizeVariant(stage: MaterialStage.offcut, sourceVariantId: parent.variantId, binId: binOffcut.binId, drawingRef: 'JT-2026-208')` persisted in `StoreController`!
   - Test `SettingsController.applyShopPreset(workshopMode: true)` vs `false`.

- [ ] **Step 3: Implement `MaterialStage` & defaulted fields on `lib/features/stock/data/size_variant.dart`**

Add `enum MaterialStage { fullRaw, offcut, inProcess, finished }` (with safe `fromName`). Add `stage`, `drawingRef`, `sourceVariantId` to `SizeVariant`, `copyWith`, `toMap`, `fromMap`, and update `specSignature` ONLY when `stage != MaterialStage.fullRaw` (`'${stage.name == 'fullRaw' ? '' : '|${stage.name}'}'`) so all existing `fullRaw` signatures remain identical.

- [ ] **Step 4: Implement `lib/core/calc/stock_fit_calculator.dart` & integrate search/offcut into `StockCalculator`/`StoreController`/`SettingsController`**

1. Create `lib/core/calc/stock_fit_calculator.dart` (~170 lines, pure Dart only — zero Flutter imports!).
2. Extend `MovementOutcome` in `lib/core/calc/stock_calculator.dart` with defaulted `final bool queuedAutoReorder; final SizeVariant? createdOffcutVariant;` (`= false`, `null`).
3. Extend `SettingsController` with `enableOffcutTracking` (`true`), `enableDimensionFitSearch` (`true`), `enableDrawingRefField` (`true`), `resetFeatureDefaults()`, and `applyShopPreset({required bool workshopMode})` (`workshopMode: true` sets `defaultDimensionUnit = DimensionUnit.mm`, enables Offcut/FitFinder/DrawingRef/Locations/Sizes/PhotoProofs; `workshopMode: false` simplifies by turning OFF DrawingRef/DimensionFitSearch/OffcutTracking cleanly while keeping core Store/QR/Khata/Reorder ON!).
4. Update `StoreController`: add `OffcutDraft` + optional `OffcutDraft? leftoverOffcut` on `MovementInput`, integrate `StockFitCalculator.matchesSearchQuery` in `searchItems` / `_matchesChildVariantOrLocation`, create & persist child offcut variant + opening movement + `queuedAutoReorder` inside `recordMovement`, and reload cleanly.

- [ ] **Step 5: Run analyzer & pure-Dart verifier**

Run: `dart format lib/features/stock/data/size_variant.dart lib/core/calc/stock_fit_calculator.dart lib/core/calc/stock_calculator.dart lib/features/reports_settings/state/settings_controller.dart lib/features/stock/state/store_controller.dart test/core/stock_fit_calculator_test.dart test/core/models_serialization_test.dart test/core/controllers_store_test.dart && dart analyze && dart run tool/verify_pure_dart.dart`
Expected: `No issues found!` and `verify_pure_dart.dart` exits `0`.

- [ ] **Step 6: Commit**

```bash
git add -- lib/features/stock/data/size_variant.dart lib/core/calc/stock_fit_calculator.dart lib/core/calc/stock_calculator.dart lib/features/reports_settings/state/settings_controller.dart lib/features/stock/state/store_controller.dart test/core/stock_fit_calculator_test.dart test/core/models_serialization_test.dart test/core/controllers_store_test.dart
git commit -m "feat: add MaterialStage, LxWxT StockFitCalculator, offcut tracking, and workshop presets"
```

---

### Task 2: Dynamic `HomeShell` Tab Visibility & `ToolsOrganizerPage` Sub-Tab Auto-Hide

**Files:**
- Modify: `lib/app/home_shell.dart`
- Modify: `lib/features/khata_reorder/pages/tools_organizer_page.dart`
- Test: `test/widgets/home_shell_dynamic_tabs_test.dart`
- Modify: `test/widgets/khata_reorder_widget_test.dart`

**Interfaces:**
- Consumes: `SettingsController` (`enableLocationsHierarchy`, `enableQrScanner`, `enableLanSync`, `enablePartyKhata`, `enableReorderChecklist`, `enablePdfReports`), `FloatingNavBar`, `FloatingNavItem`, `AppStrings` (`tabStock`, `tabLocations`, `storesAndSyncTab`, `tabKhata`, `tabReports`).
- Produces:
  - Dynamic tab list of 1–4 `FloatingNavItem`s + matching `IndexedStack` children in `HomeShell`.
  - Pure helper `@visibleForTesting List<String> buildVisibleShellTabKeys(SettingsController settings)` (`['stock', ...]` filtered dynamically) so unit/widget tests can verify exact tab ordering without brittle coupling.
  - Updated `ToolsOrganizerPage`: renders single enabled child directly when only 1 of (`enablePartyKhata`, `enableReorderChecklist`) is enabled; keeps segmented toggle when both are enabled; removes dead `_ModulesTurnedOffView` placeholder.

- [ ] **Step 1: Write failing widget test for dynamic `HomeShell` tabs & Review Focus #1**

Create `test/widgets/home_shell_dynamic_tabs_test.dart`:
- Initialize `LocalStore.init(memoryOnly: true)` and `SettingsController` + `StoreController` + `KhataReorderController`.
- Pump `SmartOrganizerApp` (or `MaterialApp` + providers + `HomeShell`):
  1. All modules ON -> expect `FloatingNavBar` finds `'Stock'`, `'Locations'`, `'Khata'`, `'Reports'`.
  2. Disable `enableLocationsHierarchy` while `enableQrScanner = true` -> expect `'Stores & Sync'` instead of `'Locations'`, still 3–4 tabs cleanly.
  3. Disable `enableQrScanner` & `enableLanSync` too -> Locations tab disappears completely (`3` tabs).
  4. Select `Reports` tab (last index), navigate into `SettingsPage` via `SettingsIconButton`, toggle `enablePdfReports = false`, pop back to `HomeShell`:
     - Expect `'Reports'` tab is gone (`2` tabs total: `Stock`, `Khata`).
     - Expect `HomeShell` safely falls back to `Stock` without any `RangeError` or `FlutterError`!
  5. Disable `enablePartyKhata` while `enableReorderChecklist = true` -> `Khata` tab stays visible; inside `Khata` tab only `Reorder List` shows without empty dead toggle. Disabling `enableReorderChecklist` too leaves only `Stock` tab (`1` tab).

- [ ] **Step 2: Run analyzer / verify test fails against current static `HomeShell`**

Run: `dart analyze test/widgets/home_shell_dynamic_tabs_test.dart`

- [ ] **Step 3: Refactor `lib/app/home_shell.dart` cleanly**

Implementation details for `lib/app/home_shell.dart`:
- Define private `_ShellTabSpec` (`final String key; final IconData icon; final String label; final Widget page;`).
- Build `_visibleTabs(SettingsController settings, AppStrings strings)`:
  - Always include `'stock'` (`LucideIcons.warehouse`, `strings.tabStock`, `StockHomePage(onOpenSettings: _openSettings)`).
  - If `settings.enableLocationsHierarchy || settings.enableQrScanner || settings.enableLanSync`: include `'locations'` (`LucideIcons.mapPin`, `settings.enableLocationsHierarchy ? strings.tabLocations : strings.storesAndSyncTab`, `LocationsSyncPage(onOpenSettings: _openSettings)`).
  - If `settings.enablePartyKhata || settings.enableReorderChecklist`: include `'khata'` (`LucideIcons.users`, `strings.tabKhata`, `ToolsOrganizerPage(tabNotifier: _toolsSubTabNotifier, onOpenSettings: _openSettings)`).
  - If `settings.enablePdfReports`: include `'reports'` (`LucideIcons.chartPie`, `strings.tabReports`, `ReportsSettingsPage(onOpenSettings: _openSettings)`).
- Maintain `_activeKey` (`String _activeKey = 'stock';`) instead of fragile integer index alone! Look how clean that is:
  - Derive `final resolvedIndex = tabs.indexWhere((t) => t.key == _activeKey); final safeIndex = resolvedIndex >= 0 ? resolvedIndex : 0;`.
  - If `resolvedIndex < 0 && _activeKey != 'stock'`, schedule `WidgetsBinding.instance.addPostFrameCallback` to set `_activeKey = 'stock'`.
  - Even if a user toggles a neighboring tab ON/OFF (e.g., turns OFF `Locations` while on `Reports`), `_activeKey == 'reports'` keeps them on `Reports` instead of jumping! And if they turn OFF the tab they WERE viewing, it gracefully lands on `Stock` (`safeIndex = 0`) without any `RangeError`!
- Keep `HomeShell.of(context)` / `_swap` behavior and `_toolsSubTabNotifier` deep-linking intact.
- Check `FloatingNavBar` count behavior: already supports `1..N` (`floating_nav_bar.dart`). Keep `AnimatedSwitcher` or `IndexedStack(index: safeIndex, children: ...)` cleanly.

- [ ] **Step 4: Simplify `lib/features/khata_reorder/pages/tools_organizer_page.dart`**

Update `ToolsOrganizerPage`:
- Check `showKhata = settings.enablePartyKhata`, `showReorder = settings.enableReorderChecklist`.
- Compute `_effectiveTab`: if both ON, honor `tabNotifier.value`; if only `showKhata`, `ToolsSubTab.khata`; if only `showReorder`, `ToolsSubTab.reorder`.
- Only render `_SegmentedSubTabBar` when BOTH `showKhata && showReorder` are `true`; otherwise render the single active header (`khataTabLabel` or `reorderTabLabel`) and body directly!
- Remove `_ModulesTurnedOffView` completely (dead code now that `HomeShell` hides `Khata` when both are OFF). Also grep `modulesTurnedOffMsg` across `lib/` and remove unused getter if no references remain.

- [ ] **Step 5: Verify `khata_reorder_widget_test.dart` compatibility & analyze**

Inspect/update `test/widgets/khata_reorder_widget_test.dart` if it tests turning off both flags inside `ToolsOrganizerPage` directly vs `HomeShell`. Run:
`dart format lib/app/home_shell.dart lib/features/khata_reorder/pages/tools_organizer_page.dart lib/core/i18n/app_strings.dart test/widgets/home_shell_dynamic_tabs_test.dart && dart analyze`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add -- lib/app/home_shell.dart lib/features/khata_reorder/pages/tools_organizer_page.dart lib/core/i18n/app_strings.dart test/widgets/home_shell_dynamic_tabs_test.dart test/widgets/khata_reorder_widget_test.dart
git commit -m "feat: make HomeShell and ToolsOrganizer tabs dynamically reflect Settings toggles"
```

---

### Task 3: Hierarchical `LocationBinPicker` (`Store -> Rack -> Bin`) with Inline `+ Rack` / `+ Bin`

**Files:**
- Create: `lib/features/locations_sync/widgets/location_bin_picker.dart`
- Test: `test/widgets/location_bin_picker_test.dart`

**Interfaces:**
- Consumes: `StoreController` (`activeStores`, `racksForStore`, `binsForRack`, `binsForStore`, `binById`, `rackById`, `saveRack`, `saveBin`), `SettingsController` (`enableLocationsHierarchy`, `strings`), `AppStrings` (`storeOrGodown`, `rackLabel`, `binLabel`, `unassignedBin`, `createRackInlineBtn`, `createBinInlineBtn`, `addRackBtn`, `addBinBtn`).
- Produces:
  - `class LocationSelection { final String storeId; final String rackId; final String binId; const LocationSelection({required this.storeId, required this.rackId, required this.binId}); }`
  - `LocationBinPicker({Key? key, String? initialStoreId, String initialBinId = '', bool allowStoreSelection = true, String? storeLabel, String? rackLabel, String? binLabel, bool allowUnassignedBin = true, required ValueChanged<LocationSelection> onChanged})`

- [ ] **Step 1: Write failing widget test for `LocationBinPicker` & Review Focus #2**

Create `test/widgets/location_bin_picker_test.dart`:
- Setup `StoreController` with 2 active stores (`Godown A`, `Godown B`), 2 racks in `Godown A` (`Rack 1`, `Rack 2`), bins in `Rack 1` (`B1`) and `Rack 2` (`B2`), plus a rack in `Godown B`.
- Case 1 (Cascade filtering):
  - Switching `Store` from `Godown A` to `Godown B` clears `rackId` & `binId` cleanly and updates dropdown choices without assertion errors.
  - Selecting `Rack 1` only shows `B1` (+ `Unassigned`), not `B2`.
- Case 2 (Inline `+ Rack` & `+ Bin`):
  - Tap `+ Rack` button, enter `'Heavy Pipes Rack'`, tap Save in dialog -> verify `storeCtrl.racksForStore(storeA.storeId)` contains `'Heavy Pipes Rack'` AND picker automatically selects the newly created rack and emits updated `LocationSelection`.
  - Tap `+ Bin` button, enter `'Shelf S9'`, tap Save -> verify `storeCtrl.binsForRack(newRack.rackId)` contains `'Shelf S9'` AND picker immediately selects new `binId` and emits it in `onChanged`!
- Case 3 (`enableLocationsHierarchy == false`):
  - Set `settings.setFeatureFlag('enableLocationsHierarchy', false)` -> pump widget -> Rack & Bin dropdowns and inline `+ Rack` / `+ Bin` buttons are NOT rendered; only Store picker shows when `allowStoreSelection` is true, emitting empty `rackId: ''`, `binId: ''`.

- [ ] **Step 2: Run analyzer to confirm test fails before creating widget**

Run: `dart analyze test/widgets/location_bin_picker_test.dart`

- [ ] **Step 3: Implement `LocationBinPicker`**

Write `lib/features/locations_sync/widgets/location_bin_picker.dart` (~340 lines):
- State fields: `late String _storeId`, `String _rackId = ''`, `String _binId = ''`.
- `initState()`:
  - Resolve `_storeId`: use `widget.initialStoreId` if valid in `store.activeStores`, else `store.activeStores.firstOrNull?.storeId ?? ''`.
  - Resolve `_binId`: validate `widget.initialBinId` belongs to `_storeId`; if valid, derive `_rackId = bin.rackId` (if rack exists in `_storeId`). Otherwise pick first rack in `_storeId` (if any) or `''` cleanly.
- IMPORTANT Flutter `DropdownButtonFormField` invariant (Review Focus #2):
  - Whenever `_storeId` changes, recompute allowed `_rackId` / `_binId` BEFORE `setState`, and pass `Key('rack-dd-$_storeId-$_rackId')` and `Key('bin-dd-$_storeId-$_rackId-$_binId')` (so Flutter recreates `DropdownButtonFormField` cleanly with exact valid `initialValue`, avoiding stale `FormField` internal state mismatch!).
- Inline `+ Rack` dialog helper `_promptCreateRack(BuildContext context)`:
  - Compact `AlertDialog` with `Rack Name *` + optional `Code` + optional `Zone / Floor`.
  - Calls `final created = await store.saveRack(storeId: _storeId, name: name, code: code, zoneLabel: zone);`.
  - Sets `_rackId = created.rackId; _binId = '';` and fires `widget.onChanged`.
- Inline `+ Bin` dialog helper `_promptCreateBin(BuildContext context)`:
  - If `racksForStore(_storeId)` is empty, prompt for Rack Name too (or auto-select first rack / create default rack smoothly!) — or if a rack exists & `_rackId.isEmpty`, auto-select first rack in `_storeId` or let the user pick inside the dialog!
  - Compact `AlertDialog` showing parent Rack dropdown (if multiple racks exist) or Rack Name input (if 0 racks exist yet) + `Shelf / Bin Label *` + optional `Bin Code`.
  - Calls `store.saveBin(storeId: _storeId, rackId: chosenRackId, shelfLabel: shelf, binCode: code)`.
  - Sets `_rackId = created.rackId; _binId = created.binId;` and fires `widget.onChanged`.
- Layout cleanly uses compact rows:
  - Store selector (when `widget.allowStoreSelection && stores.isNotEmpty`)
  - If `settings.enableLocationsHierarchy && _storeId.isNotEmpty`:
    - `Row`: `Expanded(Rack dropdown)` + `8px` + `OutlinedButton.icon(icon: Icon(LucideIcons.plus, size: 15), label: Text(strings.createRackInlineBtn))`
    - `10px` gap
    - `Row`: `Expanded(Bin dropdown)` + `8px` + `OutlinedButton.icon(icon: Icon(LucideIcons.plus, size: 15), label: Text(strings.createBinInlineBtn))`

- [ ] **Step 4: Format and analyze**

Run: `dart format lib/features/locations_sync/widgets/location_bin_picker.dart test/widgets/location_bin_picker_test.dart && dart analyze`
Expected: `No issues found!`

- [ ] **Step 5: Commit**

```bash
git add -- lib/features/locations_sync/widgets/location_bin_picker.dart test/widgets/location_bin_picker_test.dart
git commit -m "feat: add cascading LocationBinPicker with inline Rack and Bin creation"
```

---

### Task 4: Reorganized `LocationsSyncPage`, `RackHierarchyCard` & `BinDetailSheet`

**Files:**
- Create: `lib/features/locations_sync/widgets/rack_hierarchy_card.dart`
- Modify: `lib/features/locations_sync/pages/locations_sync_page.dart`
- Modify: `lib/features/locations_sync/widgets/bin_detail_sheet.dart`
- Modify: `test/widgets/locations_sync_widget_test.dart`

**Interfaces:**
- Consumes: `StoreController`, `SettingsController`, `ExpressCard`, `ExpressGroup`, `ExpressGroupTile`, `ManageStoreSheet`, `ManageRackBinSheet`, `BinDetailSheet`, `AddEditItemSheet`, `StoreQrScannerSheet`, `StoreQrSyncSheet`.
- Produces:
  - `RackHierarchyCard({Key? key, required StorageRack rack, required List<StorageBin> bins, required StoreController store, required AppStrings strings, required VoidCallback onEditRack, required VoidCallback onAddBin, required VoidCallback onDeleteRack, required ValueChanged<StorageBin> onOpenBin})`
  - Updated `LocationsSyncPage`: Store switcher pills (including `All` overview vs single-store drill-down), clean Rack -> Bin cards when `enableLocationsHierarchy == true`, Store-only QR/LAN sync view when `enableLocationsHierarchy == false`.
  - Updated `BinDetailSheet`: adds `+ Add Item in this Bin` CTA launching `AddEditItemSheet(initialStoreId: bin.storeId, initialBinId: bin.binId)`.

- [ ] **Step 1: Update `test/widgets/locations_sync_widget_test.dart` expectations for the redesigned Store -> Rack -> Bin drill-down**

Update `test/widgets/locations_sync_widget_test.dart` (preserving `LocalStore.init(memoryOnly: true)`!):
- Keep existing setup (1 Store `Main Godown` with `Rack A (RA)` containing `RA-S1` with 1 item and empty `RA-S2`), plus test:
  - With 1 store selected: renders Rack header (`Rack A`, `RA` badge) + structured bin rows (`RA-S1 • ...` showing item count `1` and preview `'Steel Rod'`, `RA-S2` showing `0`).
  - Tapping a bin row opens `BinDetailSheet`, shows `Steel Rod`, shows `+ Add Item in this Bin` button, and tapping `+ Add Item in this Bin` opens `AddEditItemSheet` cleanly pre-bound to that bin's store & bin!
  - Adding a second store switches top bar to Store Switcher pills; `All` view lists Godown summary cards (`N Racks • M Bins • K Items`) cleanly without dumping nested racks across every store at once.

- [ ] **Step 2: Create `lib/features/locations_sync/widgets/rack_hierarchy_card.dart`**

Build `RackHierarchyCard` (~210 lines):
- Uses `ExpressCard(padding: EdgeInsets.all(14))` with subtle border (`tokens.cardBorder`).
- Header row:
  - Rounded rack icon box (`LucideIcons.layers`, primary tint)
  - Title (`rack.name`, `w800`) + code pill (`rack.code`) + subtitle (`binsCountLabel(bins.length)` and optional `rack.zoneLabel`).
  - Compact icon actions: `+ Bin` (`IconButton(LucideIcons.circlePlus)`), `Edit` (`LucideIcons.pencil`), `Delete` (`LucideIcons.trash2` when `bins.isEmpty` or triggers `_confirmDeleteRack` alert).
- Body:
  - If `bins.isEmpty`: muted prompt tile (`strings.noRacksYetHint` / tap `+ Add Bin` action).
  - Else: `ExpressGroup` rendering structured tappable shelf/bin rows (keep `'${bin.binCode} (${variants.length})'` / subtitle with `bin.shelfLabel` + preview of first item name/qty so staff find parts immediately!).

- [ ] **Step 3: Refactor `lib/features/locations_sync/pages/locations_sync_page.dart`**

Keep `LocationsSyncPage` clean and readable (~320 lines):
- Header Row: Title (`settings.enableLocationsHierarchy ? strings.tabLocations : strings.storesAndSyncTab`) + `[QR Scan]` icon/chip (if `settings.enableQrScanner`) + `[LAN Sync]` button (if `settings.enableLanSync`) + `SettingsIconButton`.
- Horizontal Store Switcher Pills (`SingleChildScrollView(scrollDirection: Axis.horizontal)`):
  - `All Locations` pill (when >1 active store)
  - 1 pill per `activeStores` (`store.name` + short `store.code`)
  - Trailing `+ Add Store/Place` pill (`ManageStoreSheet`) + Archive toggle chip if `archivedStores.isNotEmpty`.
- Content Body:
  - If `showingArchived`: concise archived stores list with `Restore` buttons.
  - Else if `activeScopeId == allLocationsId` (multiple active stores):
    - Prompt line (`strings.tapStoreToExploreHint`)
    - Clean `ExpressGroup` of Godown overview cards (`ExpressGroupTile` with `LucideIcons.warehouse`, `racksCount • binsCount • itemsCount` subtitle, `QR/Sync` trailing action, tapping tile sets `settings.setActiveStoreId(store.storeId)` to drill into that store cleanly!).
  - Else (single selected `GodownStore` — including auto-selected when only 1 store exists!):
    - Store Summary Card: Name, Code, Address Note, `Edit Store`, `+ Add Rack` (when `enableLocationsHierarchy`), `QR Sync` (when `enableLanSync`), `Archive`.
    - When `settings.enableLocationsHierarchy`: list of `RackHierarchyCard`s + compact `Unassigned` card ONLY if unassigned variants exist in this store.
    - When `!settings.enableLocationsHierarchy`: clean info card showing total items in this store + `QR Stickers / Backup` / `LAN Sync` shortcuts cleanly.

- [ ] **Step 4: Enhance `lib/features/locations_sync/widgets/bin_detail_sheet.dart`**

Modify `lib/features/locations_sync/widgets/bin_detail_sheet.dart`:
- Wrap/keep clean sheet structure, add primary footer CTA `FilledButton.icon(icon: Icon(LucideIcons.plus), label: Text(strings.addItemInThisBinBtn))` alongside `QR Sticker PDF` button (gated by `settings.enableQrScanner` / `settings.enablePdfReports`) so users inspecting a bin can add a new item directly into that shelf in 1 tap via `AddEditItemSheet(initialStoreId: bin.storeId, initialBinId: bin.binId)`.

- [ ] **Step 5: Format and analyze**

Run: `dart format lib/features/locations_sync test/widgets/locations_sync_widget_test.dart && dart analyze`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add -- lib/features/locations_sync/widgets/rack_hierarchy_card.dart lib/features/locations_sync/pages/locations_sync_page.dart lib/features/locations_sync/widgets/bin_detail_sheet.dart test/widgets/locations_sync_widget_test.dart
git commit -m "feat: reorganize LocationsSyncPage with store drill-down cards and Add Item in Bin"
```

---

### Task 5: Reorganized `StockHomePage`, `StockFilterSheet` & Extracted `MaterialItemCard`

**Files:**
- Create: `lib/features/stock/widgets/material_item_card.dart`
- Create: `lib/features/stock/widgets/stock_filter_sheet.dart`
- Modify: `lib/features/stock/widgets/stock_summary_card.dart`
- Modify: `lib/features/stock/pages/stock_home_page.dart`
- Modify: `test/widgets/stock_home_widget_test.dart`

**Interfaces:**
- Consumes: `StoreController`, `SettingsController`, `ExpressCard`, `ExpressSheetScaffold`, `MiniStatRow`, `MiniStatTile`, `StockMovementSheet`, `AddEditItemSheet`, `ItemDetailSheet`, `StoreQrScannerSheet`, `SettingsIconButton`.
- Produces:
  - `enum StockFilterStatus { all, lowStock, outOfStock, withPhotos }` (shared cleanly across `StockHomePage` and `StockFilterSheet`).
  - `StockFilterSheet` returning `({StockFilterStatus status, String categoryId, MaterialStage? stage, double? reqLength, double? reqWidth, double? reqThickness, DimensionUnit fitDimUnit})` on Apply/Clear.
  - `MaterialItemCard({Key? key, required MaterialItem item, required List<SizeVariant> variants, required StoreController store, required SettingsController settings, required VoidCallback onTap, required VoidCallback onQuickIn, required VoidCallback onQuickOut})`.
  - Updated `StockSummaryCard` adding `VoidCallback? onLowStockTap` so tapping `Low Stock` KPI filters directly.
  - Streamlined `StockHomePage` (~320 lines, down from 713).

- [ ] **Step 1: Update `test/widgets/stock_home_widget_test.dart` for clean Search + Filter Sheet + KPI Filter + Extracted Card + LxWxT Fit-Finder**

Update `test/widgets/stock_home_widget_test.dart` (keep `LocalStore.init(memoryOnly: true)`):
- Assert initial home view renders `StockSummaryCard` + Search bar + compact Quick Action row (`+ Stock IN`, `- Stock OUT`, `+ New Item`, `Transfer`) without cluttered horizontal filter strip above items.
- Assert `MaterialItemCard` shows `GI Pipe`, variant pill (`1/2"` / quantity / `RA-S1`), and `Brass Valve`, plus an `OFFCUT` stage badge & dimensions (`120 × 80 × 20 mm`) when present & `enableOffcutTracking` is ON.
- Test tapping `Low Stock` KPI tile filters to `Brass Valve` only and hides `GI Pipe`.
- Test opening `StockFilterSheet`: filter by `Material Stage -> Offcut`, AND enter Fit-Finder `64`, `20`, `15` -> verifies fitting offcut piece (`120 × 80 × 20 mm`) matches cleanly at top ahead of larger full plates!
- Test tapping active filter `Clear` / `StockFilterSheet` -> `Clear All` restores all items.
- Test search by bin code `'RA-S1'` or normalized `'en31'` / `'64 20'` filters cleanly.
- Test disabling `enablePricingValuation` removes `₹` / currency value; enabling `compactView` switches to compact single-line rows; disabling `enableLocationsHierarchy` removes bin code pills; disabling `enableOffcutTracking` hides stage badges & Offcut filter pills cleanly.

- [ ] **Step 2: Create `lib/features/stock/widgets/stock_filter_sheet.dart`**

Write `lib/features/stock/widgets/stock_filter_sheet.dart` (~210 lines):
- Defines `enum StockFilterStatus { all, lowStock, outOfStock, withPhotos }`.
- Uses `ExpressSheetScaffold` (`title: strings.filtersTitle`, `primaryLabel: strings.applyBtn`, `secondaryLabel: strings.clearAllLabel`).
- Body shows:
  - Status `Wrap` of filter chips (`All`, `Low Stock` only if `settings.enableReorderChecklist`, `Out of Stock`, `With Photos` only if `settings.enablePhotoProofs`).
  - When `settings.enableOffcutTracking`: `Material Stage` `Wrap` (`All`, `Full Raw`, `Offcut / Remnant`, `In Process`, `Finished`).
  - Category `Wrap` of `All` + active `store.categories` chips (`strings.categoryName(cat)`).
  - When `settings.enableDimensionFitSearch && settings.enableSizeVariants`: clean collapsible `ExpressExpandableSection` (`title: strings.fitFinderTitle`, `subtitle/summary: strings.fitFinderSubtitle`) with 3 compact decimal inputs (`Length`, `Width`, `Thickness`) + `Dim Unit` (`mm`, `inch`, ... defaulting to `settings.defaultDimensionUnit`).
- Tapping `Clear All` resets everything; tapping `Apply` returns filter criteria record.

- [ ] **Step 3: Create `lib/features/stock/widgets/material_item_card.dart`**

Extract and refine `_MaterialItemCard` + `_VariantPill` into `lib/features/stock/widgets/material_item_card.dart` (~280 lines):
- Shows Category badge, Item name (`w800`), optional SKU/Brand/Grade line (`MS`, `EN-31`), Low/Out badge (only when `settings.enableReorderChecklist`), and quick `+` (`LucideIcons.circlePlus`) / `-` (`LucideIcons.circleMinus`) movement icon buttons on single-variant or quick-stock items.
- When `settings.compactView`: single clean subline (`totalQty`, variant count or size label, primary dim/stage if offcut, primary bin code when `enableLocationsHierarchy`, valuation when `enablePricingValuation`).
- When `!settings.compactView`: clean wrapped bordered `_VariantPill`s showing:
  - Size label + dimensions (`AppFormatters.formatDimensions` if `enableSizeVariants` & dims present & not already identical to label!)
  - Stage badge (`OFFCUT`, `IN PROCESS`, `FINISHED` pill when `settings.enableOffcutTracking && v.stage != MaterialStage.fullRaw`)
  - Drawing ref badge (`v.drawingRef`, when `settings.enableDrawingRefField && v.drawingRef.isNotEmpty`)
  - Quantity (`AppFormatters.formatQty`)
  - Bin code badge (`bin.binCode`, shown ONLY when `settings.enableLocationsHierarchy && bin != null`)
  - Rate (`enablePricingValuation`) & photo icon (`enablePhotoProofs && v.photoPaths.isNotEmpty`)
  - Store code pill (`store.code`, shown when viewing `All Locations`).

- [ ] **Step 4: Update `lib/features/stock/widgets/stock_summary_card.dart` & refactor `lib/features/stock/pages/stock_home_page.dart`**

1. In `lib/features/stock/widgets/stock_summary_card.dart`: add `final VoidCallback? onLowStockTap;`, pass `onTap: onLowStockTap` to the `Low Stock` `MiniStatTile`, hide `Variants` tile cleanly when `!settings.enableSizeVariants`, hide `Low Stock` tile when `!settings.enableReorderChecklist`.
2. In `lib/features/stock/pages/stock_home_page.dart` (~340 lines):
   - Row 1 Header: Store Location selector dropdown pill (`_pickActiveLocation`), `QR Scan` button (when `settings.enableQrScanner`), `SettingsIconButton`.
   - Row 2: `StockSummaryCard(onLowStockTap: ...)` (toggles between `StockFilterStatus.lowStock` and `all`).
   - Row 3: Quick Actions row (`+ Stock IN`, `- Stock OUT`, `+ New Item`, plus `⇄ Transfer` shown whenever `settings.enableLocationsHierarchy || store.activeStores.length > 1`).
   - Row 4: `Row` with expanded `TextField` Search bar (`strings.searchHint`) + `OutlinedButton`/`IconButton` with `LucideIcons.slidersHorizontal` + badge dot when any filter (`_status`, `_categoryId`, `_stage`, `_reqL/_reqW/_reqT`) is active.
   - Optional active-filter pill line ONLY when filters are active (`Low Stock` / `Offcut` / `Fit >= 64x20x15 mm • Clear`) — zero scrolling chip strips cluttering the home feed!
   - Apply `StockFitCalculator.findFittingVariants` ranking whenever Fit-Finder dimensions or Stage filters are active so fitting `Offcut` items surface first cleanly!
   - Filtered `ListView.builder` of `MaterialItemCard`s + clean Empty State card.

- [ ] **Step 5: Format and analyze**

Run: `dart format lib/features/stock test/widgets/stock_home_widget_test.dart && dart analyze`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add -- lib/features/stock/widgets/material_item_card.dart lib/features/stock/widgets/stock_filter_sheet.dart lib/features/stock/widgets/stock_summary_card.dart lib/features/stock/pages/stock_home_page.dart test/widgets/stock_home_widget_test.dart
git commit -m "feat: streamline StockHomePage with Filter sheet, KPI tap filtering, and MaterialItemCard"
```

---

### Task 6: Lean Docked Forms (`AddEditItemSheet`, `VariantEditorSheet`, `StockMovementSheet`)

**Files:**
- Modify: `lib/features/stock/widgets/add_edit_item_sheet.dart`
- Modify: `lib/features/stock/widgets/variant_editor_sheet.dart`
- Modify: `lib/features/stock/widgets/stock_movement_sheet.dart`
- Create: `test/widgets/docked_forms_widget_test.dart`

**Interfaces:**
- Consumes: `ExpressSheetScaffold`, `ExpressExpandableSection`, `LocationBinPicker`, `StoreController`, `SettingsController`, `KhataReorderController`, `AppToast`, `PhotoStorageService`.
- Produces:
  - Preserved exact public constructor signatures for `AddEditItemSheet`, `VariantEditorSheet`, `StockMovementSheet`.
  - Pinned footer `Save` button across all three forms via `ExpressSheetScaffold`.
  - Cascading `Store -> Rack -> Bin` selection (`LocationBinPicker`) with inline `+ Rack`/`+ Bin`.
  - Collapsed secondary spec sections (`ExpressExpandableSection(initiallyExpanded: false)`).
  - Compact `L × W × T` (`mm`/`inch`) primary row in `AddEditItemSheet`/`VariantEditorSheet` when `enableSizeVariants` ON (auto-filling blank `Size Label` from `L × W × T`), plus optional `MaterialStage` + `Drawing / Job No.` when enabled.
  - Optional 1-tap **"Save Leftover / Offcut (`Bacha Tukda`)"** switch inside `StockMovementSheet` (`Stock OUT` mode, when `settings.enableOffcutTracking` ON) atomically issuing parent plate & storing offcut piece in chosen bin.
  - Auto-reorder & offcut snackbars (`AppToast.show`) on save.

- [ ] **Step 1: Write failing widget test for docked forms, LxWxT auto-label & Save Leftover Offcut**

Create `test/widgets/docked_forms_widget_test.dart`:
- Test 1 (`AddEditItemSheet` on `400x600` surface):
  - Open `AddEditItemSheet`.
  - Verify `Save` CTA is visible immediately without scrolling and `"More Specs & Options"` is collapsed (`findsNothing` for `SKU / Code` until tapped).
  - Enter `'MS Plate'`, enter `L = 64`, `W = 20`, `T = 15`, enter Opening Qty `'5'`, tap `Save` directly without typing `Size Label` -> verifies item saved AND auto-generated label `'64 x 20 x 15 ...'` with `length: 64, width: 20, thickness: 15`!
- Test 2 (`StockMovementSheet` with `enableLocationsHierarchy == false` & 2 stores):
  - Switch type to `Transfer` -> expect Destination Godown dropdown visible (`Godown B`) AND `Shelf / Bin` / `Rack` selectors hidden!
  - Switch `requirePartyOnOut = true`, select `OUT` -> expect Party selector promoted cleanly outside collapsed `"Optional Details"` accordion.
- Test 3 (`Save Leftover / Offcut` in `Stock OUT` & `autoAddLowStockReorder`):
  - On `Stock OUT`, toggle `Save Leftover / Offcut`, enter `450`, `200`, `15` and qty `1` into `Offcut Bin`, tap `Save` -> verify source plate quantity decremented AND new child `SizeVariant` with `stage: MaterialStage.offcut` created inside `Offcut Bin`, plus `leftoverOffcutSavedMsg` toast!
  - Separate OUT dropping qty below `minStockAlert` with `autoAddLowStockReorder = true` -> verify `Added to Reorder List (Low Stock)` toast and item added to `KhataReorderController.reorderItems`.

- [ ] **Step 2: Run analyzer baseline**

Run: `dart analyze lib/features/stock/widgets test/widgets/docked_forms_widget_test.dart`

- [ ] **Step 3: Refactor `lib/features/stock/widgets/add_edit_item_sheet.dart`**

Restructure `AddEditItemSheet` (~400 lines, down from 682):
- Replace manual `Padding` + `SingleChildScrollView` + bottom `FilledButton` with `ExpressSheetScaffold(title: ..., primaryLabel: strings.save, primaryBusy: _saving, errorText: _errorText, onPrimaryPressed: _save, child: ...)`.
- Primary visible section:
  - When creating (`existingItem == null`): `LocationBinPicker(initialStoreId: _storeId, initialBinId: _binId, onChanged: (sel) => setState(() { _storeId = sel.storeId; _binId = sel.binId; }))`.
  - When editing (`existingItem != null`): Store badge or non-editable location note (`Edit Item` edits metadata & category, while variants track per-bin stock).
  - `Item Name *` (`autofocus: existingItem == null`).
  - `Category` dropdown (`_categoryId`).
  - If `!_isEditing`:
    - When `settings.enableSizeVariants`: compact **`L × W × T` (`DimUnit`)** 3-input row right in primary section + `Size / Variant Label` (`Hint: auto-filled from L x W x T if left blank`) so plate/block specs are effortless!
    - `Row`: `Opening Quantity` + `Default Unit` dropdown (plus `Custom Unit` field when `_unit == StockUnit.custom`).
    - When `settings.enableOffcutTracking`: compact `Stage` chips/dropdown (`Full Raw`, `Offcut`, `In Process`, `Finished`) + optional `Drawing / Job No.` when `settings.enableDrawingRefField`.
- Secondary `ExpressExpandableSection(title: strings.moreSpecsLabel, initiallyExpanded: false)` containing:
  - `SKU / Code`, `Brand / Grade`, `Description / Notes`.
  - If `!_isEditing`: `Diameter` (if `enableSizeVariants`), `Min Alert` (if `enableReorderChecklist`), `Rate per Unit` (if `enablePricingValuation`), `Barcode / QR` (if `enableQrScanner`), and Photo attachment buttons (if `enablePhotoProofs`).
- Preserve all validation, defaults (`settings.defaultUnit`, `settings.defaultMinStockAlert`, `settings.defaultDimensionUnit`), and `_save()` persistence cleanly (auto-deriving label `"${L} x ${W} x ${T} ${dimUnit.name}"` when user entered `L/W/T` and left label blank!).

- [ ] **Step 4: Refactor `lib/features/stock/widgets/variant_editor_sheet.dart`**

Restructure `VariantEditorSheet` (~330 lines, down from 441):
- Wrap in `ExpressSheetScaffold(title: ..., primaryLabel: strings.save, primaryBusy: _saving, errorText: _errorText, onPrimaryPressed: _save, child: ...)`.
- Primary section:
  - When `settings.enableSizeVariants`: compact `L × W × T` + `DimUnit` row + `Size / Variant Label` (auto-fills from L/W/T if blank).
  - When `settings.enableOffcutTracking`: `MaterialStage` selector + optional `Drawing / Job No.` (`enableDrawingRefField`).
  - When `settings.enableLocationsHierarchy`: `LocationBinPicker(allowStoreSelection: false, initialStoreId: widget.item.storeId, initialBinId: _binId, onChanged: (sel) => setState(() => _binId = sel.binId))`.
  - When `!_isEditing`: `Opening Quantity` + `Unit` (+ `Custom Unit`). When `_isEditing`: `Unit` (+ `Custom Unit`).
- Collapsed `ExpressExpandableSection(title: strings.moreSpecsLabel, initiallyExpanded: false)`:
  - `Diameter` (if `enableSizeVariants`), `Min Alert` (if `enableReorderChecklist`), `Rate` (if `enablePricingValuation`), `Barcode/QR` (if `enableQrScanner`).

- [ ] **Step 5: Refactor `lib/features/stock/widgets/stock_movement_sheet.dart`**

Restructure `StockMovementSheet` (~500 lines, down from 802):
- Wrap in `ExpressSheetScaffold(title: ..., primaryLabel: strings.save, primaryBusy: _saving, errorText: _errorText, onPrimaryPressed: _save, child: ...)`.
- Extract compact internal helpers `_MovementTypeSelector`, `_BalancePreviewPill`, `_OffcutCaptureCard` cleanly so each unit stays concise!
- Visible movement types: always `inStock`, `out`, `returnIn`, `adjustment`; include `transfer` ONLY when `settings.enableLocationsHierarchy || store.activeStores.length > 1`.
- Primary section:
  - Movement Type chips (`IN`, `OUT`, [`Transfer`], `Return`, `Count`).
  - Item & Variant pickers (showing current quantity, dims, stage, & bin code badge cleanly).
  - Quantity input + Quick Qty Preset chips (`settings.quickQtyPresets`) + live `Balance Preview` badge.
  - On `MovementType.transfer`: `LocationBinPicker(allowStoreSelection: store.activeStores.length > 1, storeLabel: strings.destStoreLabel, binLabel: strings.destBinLabel, initialStoreId: _destStoreId, initialBinId: _destBinId, onChanged: ...)` — automatically hides Rack/Bin & supports cross-godown store picker when `enableLocationsHierarchy == false`!
  - Conditional Party picker promoted above accordion when `(type == MovementType.out || type == MovementType.returnIn) && (settings.requirePartyOnOut || widget.preselectedParty != null)`.
  - On `MovementType.out` when `settings.enableOffcutTracking`: lightweight switch row **`Save Leftover / Offcut (Bacha Tukda)`** (OFF by default). When toggled ON, expands `_OffcutCaptureCard` (inline leftover `L`, `W`, `T`, leftover `Qty`, and `LocationBinPicker` defaulting to active store for picking Offcut Bin!).
- Collapsed `ExpressExpandableSection(title: strings.optionalDetailsLabel, initiallyExpanded: false)` containing:
  - Party selector (if not already promoted above), `Bill / Drawing / Challan No.`, `Rate per Unit` (if `enablePricingValuation`), `Note / Cut Details`, and `Photo Proofs` (if `enablePhotoProofs`).
- Inside `_save()`: capture `ScaffoldMessenger` before `Navigator.pop` and show clear `AppToast.show` for `outcome.createdOffcutVariant != null` (`leftoverOffcutSavedMsg`) and/or `outcome.queuedAutoReorder` (`autoReorderAddedMsg`)!

- [ ] **Step 6: Format, analyze & verify `stock_home_widget_test.dart` still passes analyzer**

Run: `dart format lib/features/stock/widgets test/widgets/docked_forms_widget_test.dart && dart analyze`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add -- lib/features/stock/widgets/add_edit_item_sheet.dart lib/features/stock/widgets/variant_editor_sheet.dart lib/features/stock/widgets/stock_movement_sheet.dart test/widgets/docked_forms_widget_test.dart
git commit -m "feat: rebuild item, variant, and movement forms on ExpressSheetScaffold with LocationBinPicker"
```

---

### Task 7: Mega-File Splits (`StoreController`, `OnboardingPage`, `SettingsPage` + `SetupGuideSheet`) & Shared `BackupActionsHelper`

**Files:**
- Create: `lib/features/stock/state/store_controller_locations.dart`
- Create: `lib/features/stock/state/store_controller_movements.dart`
- Create: `lib/features/stock/state/store_controller_sync.dart`
- Modify: `lib/features/stock/state/store_controller.dart`
- Create: `lib/features/onboarding/widgets/onboarding_chrome.dart`
- Create: `lib/features/onboarding/widgets/onboarding_steps.dart`
- Modify: `lib/features/onboarding/pages/onboarding_page.dart`
- Create: `lib/features/reports_settings/widgets/backup_actions_helper.dart`
- Create: `lib/features/reports_settings/widgets/settings_dialogs.dart`
- Create: `lib/features/reports_settings/widgets/setup_guide_sheet.dart`
- Modify: `lib/features/reports_settings/pages/settings_page.dart`
- Modify: `lib/features/reports_settings/pages/reports_settings_page.dart`
- Modify: `test/widgets/reports_settings_widget_test.dart`
- Modify: `test/widgets/onboarding_shell_smoke_test.dart`

**Interfaces:**
- Consumes: All existing public/package symbols unchanged; `SettingsController`, `LocalStore`, `BackupService`, `StoreSyncCodec`, `ExpressSheetScaffold`.
- Produces:
  - Identical `StoreController` public API split cleanly across `store_controller.dart` (~550 lines) + 3 `part` files (`store_controller_locations.dart`, `store_controller_movements.dart`, `store_controller_sync.dart`, each `~300–430` lines).
  - `OnboardingPage` (~380 lines) + `onboarding_chrome.dart` (~190 lines) + `onboarding_steps.dart` (~520 lines).
  - `BackupActionsHelper` (`exportBackupZip`, `restoreBackupZip` shared cleanly by `SettingsPage` and `ReportsSettingsPage`, removing duplicated zip/restore dialogs).
  - `SetupGuideSheet` (read-only **Hierarchy & Workflow Guide** using `ExpressSheetScaffold` with `Got It` dismiss button).
  - `SettingsPage` (~430 lines) + `settings_dialogs.dart` (~420 lines) with Backup & Restore always available in `SettingsPage` even when `enablePdfReports == false`, plus `Setup Guide` row under Business & Places, plus the 3 Workshop Customization switches (`Offcut / Bacha Tukda Tracker`, `Dimension LxWxT Fit-Finder`, `Drawing / Job No. & Material Stage`) and 1-tap `Workshop / Metal Shop Preset` vs `Standard Shop Preset` controls.

- [ ] **Step 1: Split `StoreController` into cohesive Dart `part` files (Zero behavior change)**

1. Check exact imports and private helper usage in `lib/features/stock/state/store_controller.dart`.
2. Add `part 'store_controller_locations.dart';`, `part 'store_controller_movements.dart';`, `part 'store_controller_sync.dart';` in `lib/features/stock/state/store_controller.dart`.
3. Extract:
   - `store_controller_locations.dart`: `createStore`, `createMultipleStores`, `saveStore`, `setStoreArchived`, `saveRack`, `deleteRack`, `saveBin`, `deleteBin`, `saveCategory`, `deleteCategory`, and their direct private location helpers (`_resolveStoreCode`, `_resolveRackCode`, etc.).
   - `store_controller_movements.dart`: `recordMovement` and movement/transfer/return helpers (`_applyReturnOrTransfer`, `_findMatchingVariant`, `_relinkVariantReferences`).
   - `store_controller_sync.dart`: `exportOrBootstrapBundle`, `exportStoreBundle`, `applySyncBundle`, `_replaceStoreEntities`.
4. Note: Because these are `part` files using `extension StoreControllerX on StoreController` (or methods placed in clean `part`), verify `dart analyze`, `dart run tool/verify_pure_dart.dart`, and that every file is `<= 550` lines.

- [ ] **Step 2: Split `OnboardingPage` into `onboarding_chrome.dart` and `onboarding_steps.dart`**

1. Extract `OnboardingAmbientGlow`, `OnboardingTopProgressBar`, `OnboardingChoiceCard` into `lib/features/onboarding/widgets/onboarding_chrome.dart` (~190 lines).
2. Extract `OnboardingWelcomeStep`, `OnboardingBusinessTypeStep`, `OnboardingMultiLocationsStep`, `OnboardingCategoriesUnitsStep` into `lib/features/onboarding/widgets/onboarding_steps.dart` (~520 lines).
3. Update `lib/features/onboarding/pages/onboarding_page.dart` (~380 lines) to import and wire those widgets without changing any onboarding step layout or `StoreDraft` logic (`Create Company`, `Create Shop`, multi-place setup, categories, and quick ON/OFF switches).
4. Ensure `test/widgets/onboarding_shell_smoke_test.dart` matches exact labels cleanly (updating tab checks only if any label intentionally changed cleanly, e.g., `'Locations'`, `'Khata'`, `'Reports'`, `'Stock'`).

- [ ] **Step 3: Create `BackupActionsHelper`, `SetupGuideSheet`, and split `SettingsPage` + update `ReportsSettingsPage`**

1. Create `lib/features/reports_settings/widgets/backup_actions_helper.dart`: extract shared `.zip` export & restore picker + confirmation/loading helper used identically by both `SettingsPage` and `ReportsSettingsPage`.
2. Create `lib/features/reports_settings/widgets/setup_guide_sheet.dart`: read-only **Hierarchy & Workflow Guide** wrapped in `ExpressSheetScaffold(title: strings.setupGuideTitle, primaryLabel: strings.setupGuideGotItBtn, onPrimaryPressed: () => Navigator.of(context).pop(), child: ...)`. Displays 3 crisp Lebar-style numbered `ExpressCard` sections:
   - `Company / Shop -> Godown -> Rack -> Shelf/Bin -> Size` hierarchy diagram cards
   - Daily flow (`+ New Item -> Stock IN/OUT -> Party Khata -> Auto Reorder`)
   - Live ON/OFF customization & `.zip` backup reminder.
3. Extract `SettingsSectionHeader`, `SettingsFeatureToggleTile`, `BusinessProfileDialog`, `CurrencyDialog`, `DefaultsDialog`, `ManageCategoriesSheet` into `lib/features/reports_settings/widgets/settings_dialogs.dart` (~420 lines).
4. Update `lib/features/reports_settings/pages/settings_page.dart` (~430 lines):
   - Keep `SettingsIconButton` cleanly.
   - Add `Hierarchy & Workflow Guide` (`ExpressGroupTile`) inside Business section opening `SetupGuideSheet`.
   - Under `Feature Modules (ON / OFF)` include the 3 Workshop toggles (`enableOffcutTracking`, `enableDimensionFitSearch`, `enableDrawingRefField`).
   - Under `Store Rules & System Custom` include quick **Preset Modes** (`Metal / Fabrication Workshop` applying `mm` + offcut/fit-finder/drawing tracking vs `Simple Store / Shop`) alongside Currency, Defaults, Presets, Categories, Reset Defaults.
   - Expose `Export Full .zip Backup` and `Restore from .zip Backup` directly under Appearance, Lock & Backup section (via `BackupActionsHelper`), remaining accessible even when `enablePdfReports == false`.
5. Update `lib/features/reports_settings/pages/reports_settings_page.dart` to use `BackupActionsHelper` (deduplicating backup/restore code cleanly!).

- [ ] **Step 4: Expand `test/widgets/reports_settings_widget_test.dart`**

Add assertions testing:
- Tapping `Hierarchy & Workflow Guide` opens `SetupGuideSheet`, displays `'Company / Shop -> Godown -> Rack -> Shelf/Bin'` / `'Got It'`, and tapping `Got It` dismisses cleanly without mutating any setting flag.
- Toggling `PDF Reports & Charts` OFF keeps `Export Full .zip Backup` and `Restore from .zip Backup` accessible inside `SettingsPage`!

- [ ] **Step 5: Verify line counts, formatting, static analysis & pure-Dart suite**

Run:
```bash
wc -l lib/features/stock/state/*.dart lib/features/onboarding/*/*.dart lib/features/reports_settings/*/*.dart
dart format lib test tool && dart analyze && dart run tool/verify_pure_dart.dart
```
Expected: All modified/split Dart files concise (`<= 550` lines), `dart analyze` reports `No issues found!`, `verify_pure_dart.dart` exits `0`.

- [ ] **Step 6: Commit**

```bash
git add -- lib/features/stock/state lib/features/onboarding lib/features/reports_settings test/widgets/reports_settings_widget_test.dart test/widgets/onboarding_shell_smoke_test.dart
git commit -m "refactor: split mega-files cleanly and add SetupGuideSheet and Settings Backup actions"
```

---

### Task 8: Final Verification, GitHub Actions CI Run & `main` Sync

**Files:**
- Verify: entire repository (`lib/`, `test/`, `.github/workflows/build-apk.yml`)
- Push: `feat/smart-organizer` -> verify CI -> fast-forward/merge onto `main` -> verify CI on `main`.

- [ ] **Step 1: Verify `LucideIcons` usage, formatting, `dart analyze`, and `tool/verify_pure_dart.dart` locally**

Run in one chained verification command:
```bash
dart format --output=none --set-exit-if-changed lib test tool && dart analyze && dart run tool/verify_pure_dart.dart && grep -ohE "LucideIcons\.[a-zA-Z0-9_]+" lib/ test/ -r | sort -u
```
Check that EVERY printed `LucideIcons.*` identifier matches the verified 3.1.6 inventory (none of `plusCircle`/`minusCircle`/`pieChart`).

- [ ] **Step 2: Push `feat/smart-organizer` to GitHub and monitor CI APK/AAB workflow**

Run:
```bash
git push -u origin feat/smart-organizer
```
Wait for GitHub Actions `build-apk` run on the pushed commit (`gh run watch` / `gh run list --branch feat/smart-organizer` via remote API) until:
- `Install dependencies` = success
- `Analyze code` = success
- `Run tests` (all unit + all updated/new widget tests!) = success
- `Build release APK` = success
- `Build release App Bundle` = success
- `Upload SmartOrganizer APK & AAB` = success

If ANY step fails, inspect full workflow logs, diagnose root cause, fix cleanly, add/adjust tests, re-commit, re-push, and re-verify green CI before moving to Step 3!

- [ ] **Step 3: Sync verified `feat/smart-organizer` onto `origin/main` and verify `main` CI**

Run:
```bash
git fetch origin main && git checkout main && git pull --ff-only origin main && git merge --no-ff feat/smart-organizer -m "chore: merge Smart Organizer Lebar-style reorganization into main" && git push origin main
```
Monitor `main` CI run on GitHub Actions until `conclusion == success` (both release `.apk` and `.aab` artifacts generated cleanly from `main`). Also switch working branch cleanly or keep `main` in sync and confirm `git status` is clean.

---

## Self-Review Checklist

Before handing off for execution, verified all 5 checks against `docs/superpowers/specs/2026-12-23-smart-organizer-reorganization-design.md`:
1. **Spec Coverage:** Every spec item mapped: Dynamic 1–4 tab `HomeShell` (Task 2), Tools sub-tab auto-hide (Task 2), Store -> Rack -> Bin `LocationBinPicker` + inline create (Task 3), `LocationsSyncPage` drill-down cards + `BinDetailSheet` `+ Add Item` (Task 4), `StockHomePage` + `StockFilterSheet` + `MaterialItemCard` + `StockSummaryCard` low-stock tap (Task 5), Lean Docked Forms + auto-reorder toast (Task 6), `StoreController`/`OnboardingPage`/`SettingsPage` mega-file splits + read-only `SetupGuideSheet` + Settings `Backup & Restore` deduplicated via `BackupActionsHelper` (Task 7), CI + `main` merge/push (Task 8).
2. **Unambiguous Steps:** Every task names concrete file paths, exact `LucideIcons.*` constants, concrete assertions, and exact local/CI verification commands with zero placeholder `"TBD"` gaps.
3. **Type & Name Consistency:** All cross-task interfaces (`ExpressSheetScaffold`, `ExpressExpandableSection`, `LocationSelection`, `LocationBinPicker`, `StockFilterStatus`, `StockFilterSheet`, `MaterialItemCard`, `RackHierarchyCard`, `BackupActionsHelper`, `SetupGuideSheet`, `AppStrings` getters) match identically across Consumes/Produces.
4. **Review Focus Coverage:** All 5 Review Focus areas have dedicated widget tests or verification checks pinned directly to their owning Tasks (Task 2: dynamic tab index clamping; Task 3: inline `+ Rack`/`+ Bin` dropdown updates; Task 6: hierarchy OFF transfer + small-screen docked `Save`; Task 7: controller split & read-only `SetupGuideSheet`).
5. **Scope Discipline:** Every file target fits cleanly under `~550` lines with zero duplication and preserves all pure-Dart/Hive persistence layers intact.
