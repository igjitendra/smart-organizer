# Smart Organizer — System & UI/UX Design Specification

**Date:** 2026-12-22  
**Target Platform:** Android (`com.procsctools.smartorganizer`, Flutter + Dart, offline-first)  
**Design & Engineering Reference:** [igjitendra/Lebar](https://github.com/igjitendra/Lebar)  
**Selected Approach:** Approach 1 — Lebar-Matched 4-Tab Offline Store + Size-Variant & Location Engine + QR/LAN Sync  

---

## 1. Intent & Why

Shops, workshops, factories, and company stores lose time and money when staff do not know **where** raw materials or parts are kept, **how many pieces or what exact sizes (inches, feet, mm, kg, rolls, boxes)** remain in stock, or **who took what**.

**Smart Organizer** (`स्मार्ट ऑर्गनाइज़र`) solves this as a fast, zero-internet-required Android app built in **Flutter + Dart** with the exact visual craftsmanship, tactile card language, and offline-first architecture of **Lebar Book** (`igjitendra/Lebar`):
- Instant answers to *"Kaunsa samaan kahan rakha hai aur kitna bacha hai?"* (search by item, size, SKU, or scan a rack/bin QR sticker).
- Structured storage hierarchy (`Store/Godown -> Rack -> Shelf/Bin`) paired with structured `SizeVariant` inventory (pieces, lengths, thicknesses, weights, boxes), including partial-quantity transfers across bins and cross-godown transfers.
- Complete daily register (`Stock IN / OUT / Return / Transfer / Adjustment`), timestamped photo proofs, integrated Party/Worker/Supplier Khata (both material qty balance and cash `₹` ledger), Low-Stock Reorder Checklist, PDF Stock/Challan/QR-Sticker exports, `.zip` backup/restore, and multi-device Wi-Fi/Hotspot QR/LAN sync.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **Lebar UI/UX & Tech Parity:** Match `Lebar`'s "Industrial Clarity" aesthetic (`AppPalette`, `AppTokens`, `AppTheme`, `ExpressCard`, `ExpressGroup`, `ExpressGroupTile`, `MiniStatRow`, `FloatingNavBar`, `Express` spring curves, bottom sheets, Hindi/English `AppStrings`, 5 accent colors, Light/Dark/System themes, `Hive` + `Provider`).
2. **Universal Store Support:** Support all common units (`pcs`, `inch`, `ft`, `mm`, `cm`, `m`, `kg`, `g`, `liter`, `ml`, `roll`, `box`, `bundle`, `sheet`, and custom units) plus optional physical dimensions (`length × width × thickness / diameter`).
3. **Full Location Hierarchy & QR Lookup:** `Store/Godown -> Rack -> Shelf/Bin`, printable QR bin stickers, and camera QR scan to jump straight to a bin or item.
4. **Partial & Cross-Godown Stock Transfers:** Move full or partial quantities between any two bins inside a store OR across different `GodownStore`s while keeping both stores' ledgers accurate.
5. **Auditable Stock Movements:** Every stock change (including initial opening stock) flows through an immutable `StockMovement` record (`Opening`, `IN Purchase`, `OUT Issue`, `Return`, `Transfer Out`, `Transfer In`, `Adjustment`).
6. **Photo Proof Pipeline:** Capture/pick photos for items, racks/bins, and stock movements with `<= 1080px` JPEG compression, ASCII bottom timestamp strip (`dd MMM yyyy • hh:mm a`), and full-screen zoom viewer (`Lebar` convention).
7. **Party/Worker Khata & Reorder Checklist:** Track both unreturned material quantities and cash `₹` balances per worker/contractor/supplier/customer, with one-tap Return that updates bin inventory, alongside an auto-populated Low-Stock + manual Reorder Checklist.
8. **Offline-First Multi-Device Sync & Safe Backups:** Peer-to-peer QR snapshot + local HTTP LAN sync (`StoreLanSyncServer` / `StoreLanSyncClient` with tombstones) and full `.zip` backup/restore (Hive data + all photos).

### Non-Goals (Out of Scope for v1)
- Cloud accounts, remote backend servers, login/OTP, or subscription paywalls.
- Full GST tax accounting, e-Way bills, or ERP integrations.
- Automated cut-piece / scrap remnant splitting math (e.g., cutting `36"` off a `120"` bar to auto-create an `84"` serialized remnant). Distinct sizes are tracked as `SizeVariant` rows, with optional cut specs recorded in movement notes.
- Bundled Devanagari `.ttf` fonts for PDFs/photo watermarks (PDFs & photo stamps stay ASCII-safe English + `Rs.` like `Lebar` to keep APK lightweight).
- Google Play Core (`app-update` / `review`) native dependencies (keep Android build self-contained for GitHub Actions APK/AAB distribution).

### Anti-Goals
- No bloated 20-field forms that slow down daily counter/godown work.
- No silent quantity edits without a `StockMovement` trail.
- No sync overwrites that resurrect deleted records or drop offline entries.

---

## 3. Environment & Technical Constraints

- **Framework & SDK:** Flutter (CI target `3.41.9`, Dart SDK `^3.9.2`), Android `minSdk = 24`, `targetSdk = 36`.
- **Local Workspace Reality:** Current Termux environment has **Dart 3.14.2** (`android_arm64`) installed, with **no local Flutter SDK**. Pure-Dart models, calculators, formatters, and sync codecs avoid Flutter UI imports so business-logic tests can run via `dart test`, while full `flutter analyze`, `flutter test`, and release APK + AAB builds run via `.github/workflows/build-apk.yml` (matching `Lebar`).
- **Core Packages (aligned with `Lebar` `pubspec.yaml`):**
  `hive_ce_flutter`, `provider`, `lucide_icons_flutter`, `fl_chart`, `pdf`, `qr`, `mobile_scanner`, `image_picker`, `image`, `local_auth`, `archive`, `share_plus`, `file_picker`, `path_provider`, `intl`, `uuid`, `crypto`, `flutter_localizations`.
- **Storage Format:** Plain `Map<String, dynamic>` serialization in Hive boxes (`toMap()` / `fromMap()` with defensive null/type fallbacks), matching `Lebar`'s `LocalStore`.

---

## 4. Approaches Considered

1. **Approach 1 (Selected): Lebar-Matched 4-Tab Offline Store + Size-Variant & Location Engine + QR/LAN Sync**
   - Uses `MaterialItem` + bin-placed `SizeVariant` records (`Godown -> Rack -> Shelf/Bin`), partial & cross-godown transfers, immutable `StockMovement` log, integrated Party Khata (qty + `₹`) & Reorder Checklist, ASCII-safe PDF reports/QR stickers, and `Lebar`-style QR/LAN sync.
   - *Trade-off:* Does not automate serialized cut-piece remnant splitting, keeping daily `IN`/`OUT`/`Transfer` fast and uniform across `pcs`, `inch`, `kg`, `roll`, and `box`.
2. **Approach 2: Approach 1 + Full Cut-Piece / Remnant Inventory Engine**
   - Serializes every bar/sheet/roll piece and auto-splits remnants on partial cuts.
   - *Trade-off:* Adds extra piece-selection/waste steps on every Stock OUT and complicates standard piece/weight inventory.
3. **Approach 3: Lightweight Flat Catalog (Single-Device Only)**
   - Flat item list with free-text location tags and `.zip` export only.
   - *Trade-off:* Omits the hierarchical QR rack/bin workflow and multi-device LAN sync requested.

---

## 5. Visual & UX Design System (`Lebar` Parity)

### Theme, Colors & Typography
- **Palette (`AppPalette`):**
  - 5 user-selectable accents: `emerald` (`#16A34A`, default), `blue` (`#2563EB`), `violet` (`#7C3AED`), `amber` (`#D97706`), `crimson` (`#DC2626`).
  - Surfaces: Dark `#0D0D0D` background, `#1A1A1A` card, `#242428` elevated, `#2C2C30` border; Light `#F5F6FA` background, `#FFFFFF` card, `#EDEDF3` elevated, `#E2E2EC` border.
  - Semantic Tokens (`AppTokens`): `inStock` (`#22C55E`), `lowStock` (`#F59E0B`), `outOfStock` (`#EF4444`), `proof` (`#3B82F6`), `transfer` (`#06B6D4`), `muted` (`#6B7280` light / `#9CA3AF` dark).
- **Shape & Motion (`Express`):**
  - Card radius `24`, Group edge `24` / joint `6` (`ExpressGroup`), BottomSheet top radius `28`, Input radius `16`, Button radius `14`.
  - Spring transitions (`FloatingNavBar` lens spring `stiffness: 420, damping: 32`, `ExpressSquish` tap feedback, scroll-to-compact pill nav bar).
- **Typography & Bilingual Support:**
  - `FontFeature.tabularFigures()` for all stock counts, dimensions, totals, and rupee amounts.
  - Instant Hindi / English switching across all UI screens via `AppStrings` (no restart required).

---

## 6. Data Model & Persistence (`LocalStore`)

### Hive Boxes
`settingsBox`, `storesBox`, `racksBox`, `binsBox`, `categoriesBox`, `itemsBox`, `variantsBox`, `movementsBox`, `partiesBox`, `partyEntriesBox`, `reorderBox`.

### Entities

1. **`GodownStore`**
   - `storeId` (UUID), `name`, `code` (short 4-8 char badge, e.g. `MAIN`), `addressNote`, `isArchived`, `createdAtMs`, `updatedAtMs`
   - Tombstone ID lists for LAN/QR sync: `deletedRackIds`, `deletedBinIds`, `deletedItemIds`, `deletedVariantIds`, `deletedPartyIds`, `deletedPartyEntryIds`, `deletedReorderIds`, plus global `deletedCategoryIds` in `settingsBox` (`[Our Call]`: `StockMovement`s are append-only and never individually deleted, only cascade-tombstoned via `deletedItemIds`).

2. **`StorageRack`**
   - `rackId`, `storeId`, `name` (e.g. `Rack A`), `code` (`RA`), `zoneLabel` (e.g. `Ground Floor`), `sortOrder`, `photoPaths` (`List<String>`), `createdAtMs`, `updatedAtMs`.

3. **`StorageBin`** (Shelf / Box / Slot inside a Rack)
   - `binId`, `storeId`, `rackId`, `shelfLabel` (e.g. `Shelf 2`), `binCode` (e.g. `RA-S2-B4`), `capacityNote`, `photoPaths`, `createdAtMs`, `updatedAtMs`.
   - Deterministic QR payload: `so://bin/<storeId>/<binId>`. Scanner also falls back to matching `binCode` or `skuOrCode`.

4. **`MaterialCategory`**
   - `categoryId`, `nameEn`, `nameHi`, `iconKey`, `colorHex`, `isBuiltIn`, `sortOrder`, `updatedAtMs`.
   - Built-in defaults: Pipes & Plumbing, Hardware & Fasteners, Sheets / Ply & Wood, Steel / Metal & Rods, Electrical & Cable, Cloth / Fabric & Rolls, Packaging & Consumables, Tools & Machinery, General / Other. Users can add/rename custom categories.

5. **`StockUnit`**
   - Built-in enum keys: `pcs`, `inch`, `ft`, `mm`, `cm`, `m`, `kg`, `g`, `liter`, `ml`, `roll`, `box`, `bundle`, `sheet`, `custom`.
   - When `custom`, uses `customUnitLabel` on the variant.

6. **`MaterialItem`**
   - `itemId`, `storeId`, `name`, `skuOrCode`, `categoryId`, `brandOrGrade`, `description`, `tags` (`List<String>`), `photoPaths` (`List<String>`), `createdAtMs`, `updatedAtMs`.

7. **`SizeVariant`** (Represents a specific size/spec placed in a specific `binId` inside `storeId`)
   - `variantId`, `itemId`, `storeId`, `binId` (`""` = Unassigned within `storeId`), `label` (e.g. `1/2" × 20 ft` or `M8 × 40 mm` or `Standard`), `length`, `width`, `thickness`, `diameter` (nullable `double`s), `dimensionUnit` (`inch | ft | mm | cm | m`), `quantity` (`double`), `unit` (`StockUnit`), `customUnitLabel`, `minStockAlert` (`double`, `0` = disabled), `unitRate` (`double`, optional `₹`), `barcodeOrQr` (optional manufacturer barcode/QR), `photoPaths` (`List<String>`), `createdAtMs`, `updatedAtMs`.
   - **Multi-Bin & Opening Stock Rules:**
     - Same size kept in two bins (e.g., `80 pcs` in `Rack A1` + `20 pcs` in `Counter B2`) exists as two `SizeVariant` rows under the same `MaterialItem`, grouped visually on the item card (showing per-bin counts + combined total) and individually alerted by each variant's `minStockAlert`.
     - `[Our Call]` Creating any `SizeVariant` with initial `quantity > 0` **always** generates an `opening` `StockMovement` so 100% of stock balances are movement-derived.
     - Negative quantities on `outIssue` / `transferOut` are blocked with a clear validation error.

8. **`StockMovement`** (Immutable audit entry)
   - `movementId`, `storeId`, `itemId`, `variantId`, `type` (`opening | inPurchase | outIssue | returnIn | transferOut | transferIn | adjustment`), `quantity` (`double`, positive magnitude; for `adjustment`, `signedDelta` holds the positive/negative difference), `signedDelta` (`double`), `balanceBefore`, `balanceAfter`, `fromBinId`, `toBinId`, `toStoreId` (nullable, populated on cross-godown transfers), `toVariantId` (nullable, destination variant ID), `transferGroupId` (nullable UUID linking paired `transferOut` + `transferIn`), `partyId` (nullable), `partyNameSnapshot`, `referenceNo` (bill/challan no), `ratePerUnit`, `totalAmount`, `note`, `photoPaths`, `dateKey` (`yyyy-MM-dd`), `createdAtMs`, `updatedAtMs`.
   - **Partial & Cross-Godown Transfer Rule:**
     - **Same-Store Partial Transfer (`qty < source.quantity`):** Deducts `qty` from source `SizeVariant` (`transferOut`). In `toBinId`, searches for an existing `SizeVariant` under the same `itemId` matching `(label, length, width, thickness, diameter, dimensionUnit, unit, customUnitLabel)` — if found, adds `qty` to it; otherwise creates a new `SizeVariant` in `toBinId` (`minStockAlert: 0`, preserving specs/rate/barcode). Logs linked `transferOut` and `transferIn`.
     - **Same-Store Whole Move (`qty == source.quantity` and no matching variant in `toBinId`):** Updates `source.binId = toBinId` in place and logs `transferOut`/`transferIn` (or merges if target bin already holds that exact spec).
     - **Cross-Godown Transfer (`toStoreId != source.storeId`):** Logs `transferOut` in source store and `transferIn` in destination store (linked by `transferGroupId`). In destination store, matches existing `MaterialItem` (by `skuOrCode` if non-empty, else case-insensitive `name + brandOrGrade`) or clones `MaterialItem` into destination store, then finds or creates matching `SizeVariant` in `toBinId` and increments by `qty`. This keeps every `GodownStore` 100% self-contained for single-store LAN sync!

9. **`PartyProfile`** (Worker, Contractor, Supplier, or Customer)
   - `partyId`, `storeId`, `name`, `phone`, `role` (`worker | contractor | supplier | customer`), `siteOrDept`, `note`, `createdAtMs`, `updatedAtMs`.

10. **`PartyEntry`** (Material & Cash `₹` Khata ledger)
    - `entryId`, `storeId`, `partyId`, `movementId` (nullable link to `StockMovement`), `itemId` (nullable), `variantId` (nullable), `entryType` (`materialIssued | materialReturned | purchaseIn | cashPaid | cashReceived`), `itemSummary`, `sizeLabelSnapshot`, `quantity` (`double`), `unit` (`String`), `amount` (`double` `₹`), `dateKey`, `note`, `createdAtMs`, `updatedAtMs`.
    - **Coupling & Balance Rules:**
      - Every `StockMovement` with `partyId != null` (`outIssue`, `returnIn`, `inPurchase`) **always** creates a linked `PartyEntry` (including zero-rate `amount = 0` worker tool/material issues).
      - **Active Material Qty Balance** per `(itemId, sizeLabelSnapshot, unit)`: `sum(materialIssued.quantity) - sum(materialReturned.quantity)`.
      - **Unified Net `₹` Balance** (`positive = Party owes Store`, `negative = Store owes Party`):
        `+ materialIssued.amount + cashPaid.amount - purchaseIn.amount - materialReturned.amount - cashReceived.amount`.
      - UI displays role-friendly labels (`"Due from Worker/Customer"`, `"Payable to Supplier"`, `"Settled"`).
      - Tapping **`[Record Return]`** inside `PartyKhataSheet` opens `StockMovementSheet(type: returnIn, partyId: ..., prefilled item/variant)` so the user chooses `toBinId` and quantity — updating **both** Bin stock and Party Khata atomically. Tapping **`[Cash Paid / Received]`** records a pure `₹` entry without altering stock.

11. **`ReorderItem`**
    - `reorderId`, `storeId`, `itemId` (nullable), `variantId` (nullable), `title`, `sizeLabel`, `neededQty`, `unit`, `estimatedCost`, `preferredSupplier`, `isAutoLowStock` (`bool`), `isDone` (`bool`), `createdAtMs`, `updatedAtMs`.

12. **`Settings` (in `settingsBox`)**
    - `languageCode` (`'hi'` / `'en'`), `themeMode` (`system | light | dark`), `accentColorValue`, `activeStoreId` (`""` or `'__ALL__'` = All Locations view, else specific `storeId`), `userName`, `businessType` (`company | shop`), `companyName` (Business / Company / Shop name), `appLockEnabled`, `onboardingDone`, `currencySymbol` (`'₹'`), `defaultUnit`, `deletedCategoryIds` (`List<String>`).

---

## 7. Navigation & Screen Flows

### App Entry & Lock
- **`AppLockGate`**: Wraps `MaterialApp.builder` with biometric/PIN prompt (`local_auth`) when `appLockEnabled == true`, matching `Lebar`.
- **`OnboardingPage`**: Full 4-step swipeable onboarding flow with `Lebar`-style ambient radial glow:
  1. **Language & Offline Promise:** Instant `हिंदी` / `English` toggle + offline-first & privacy overview.
  2. **Create Company or Create Shop (`कंपनी बनाएं` / `दुकान बनाएं`):** Interactive segmented choice between **Company (`कंपनी / फैक्ट्री`)** and **Shop (`दुकान / ट्रेडर्स`)**, plus Business Name, Owner/Manager Name, and short code.
  3. **Multiple Raw Material Locations Setup:** Because a company (or large shop) stores raw materials in multiple places, Step 3 lets the user add **1 or multiple Raw Material Places (`GodownStore`s)** right away — with tailored quick-add preset chips (Company: `Main Raw Material Store`, `Production Floor`, `Cutting / Fabrication Bay`, `Finished Goods`, `Scrap / Offcut Yard`; Shop: `Shop Counter`, `Back Godown`, `Basement / Upper Store`) plus custom place creation (`Name` + `Code`).
  4. **Categories, Units & Ready Preview:** Multi-select built-in `MaterialCategory` chips + Default `StockUnit` picker + live preview of `Location -> Rack -> Bin` + `SizeVariant` workflow -> `"Start Organizing"`.
  - Users can also switch between **Company** and **Shop** or add more Raw Material Locations anytime from `LocationsSyncPage` or `SettingsPage`.

### `HomeShell` + 4-Tab `FloatingNavBar`
1. **Tab 0 — Stock (`StockHomePage`)**
   - **Header:** Business Name badge + Location switcher chip (`All Locations` across the Company/Shop OR any specific Raw Material Place/Godown), Search icon/bar (searches item name, SKU, brand, tag, size label, rack/bin code), QR Scanner icon (Bin QR `so://bin/...` -> `BinDetailSheet`; Item/Variant barcode -> `ItemDetailSheet` highlighting matching variants; Live Sync QR -> `StoreQrSyncSheet`), Settings gear button.
   - **Quick Action Strip:** `[+ Stock IN]` (green), `[- Stock OUT]` (amber/red), `[⇄ Transfer]` (cyan/blue), `[+ New Item]` (elevated).
   - **Summary Card (`MiniStatRow`):** `Items`, `Total Variants`, `Low Stock` (tap to filter), `Today IN/OUT`.
   - **Filter Chips:** `All`, `Low Stock`, `Out of Stock`, `Category v`, `Photos`.
   - **Item Cards (`ExpressCard`):** Photo thumbnail (tap to zoom), Item name + Category badge, summed stock & primary bin badge, wrapped `SizeVariant` pills (`1/2" • 24 pcs · RA-S2`, highlighted amber/red when `<= minStockAlert`), quick `IN`/`OUT`/`Transfer` triggers.
   - **Item Detail Sheet / Page:** Photo gallery with timestamped `PhotoProofService` capture, list of bin-placed `SizeVariant`s (dimensions, bin chip, qty, min threshold, quick `IN`/`OUT`/`Transfer`/`Edit`), and Item Movement History timeline.
   - **Quick Stock Movement Sheet (`StockMovementSheet`):** Mode chips (`IN`, `OUT`, `Return`, `Transfer`, `Adjust`), Item & Variant selector, Quantity input + quick chips (`+1`, `+5`, `+10`, `+25`), Destination Store + Bin pickers (shown in `Transfer` mode), optional Party picker, optional Rate `₹` & Bill/Challan No, Note, Photo Proof attachments, live `Current -> New Balance` preview, atomic Save.

2. **Tab 1 — Locations & Sync (`LocationsSyncPage`)**
   - **Store Selector + Manage Stores Sheet:** Switch active Godown/Store or create/archive stores.
   - **Rack & Shelf/Bin Explorer (`ExpressGroup`):** Expandable Racks (`Rack A · Ground Floor`) -> Shelf/Bins (`RA-S2-B4`), showing item/variant count, low-stock badge, and bin photo thumbnail.
   - **Bin Detail Sheet:** Lists every `SizeVariant` inside that bin, `[+ Stock IN Here]`, `[Transfer from Bin]` (supports partial or full transfer to another bin or godown), `[View/Share QR Sticker]`, `[Edit Bin / Add Shelf Photo]`.
   - **QR Sticker & Multi-Device Sync Bar:**
     - `[Scan QR]` (routes Bin QR, Item barcode, or Live Sync QR)
     - `[QR & LAN Sync]` (`StoreQrSyncSheet` + `StoreQrScannerSheet` + `StoreLanSyncServer` / `StoreLanSyncClient`).

3. **Tab 2 — Khata & Reorder (`ToolsOrganizerPage`)**
   - Top `SegmentedButton`:
     - **Party Khata (`PartyKhataView`):** Filter (`All`, `Workers`, `Suppliers`, `Customers`), summary totals, grouped list of parties with unreturned item count badge + net `₹` balance. Tap a party -> `PartyKhataSheet` (unreturned items breakdown, full material & payment timeline, `[Record Return]` launching pre-filled `StockMovementSheet`, `[Cash Paid / Received]`, `[Share WhatsApp Summary]`).
     - **Reorder List (`ReorderView`):** Auto-lists every `SizeVariant` where `quantity <= minStockAlert` (1-tap `[Restock IN]` or `[Add to Buy List]`), plus manual/queued shopping items with check-off, estimated `₹`, preferred supplier, and WhatsApp share card.

4. **Tab 3 — Reports & Settings (`ReportsSettingsPage` & `SettingsPage`)**
   - **Charts (`fl_chart`):** 6-month / 30-day Stock IN vs Stock OUT bar chart + Top Categories breakdown card.
   - **PDF Reports & Printable QR Stickers (`PdfReportService`):** ASCII-safe English + `Rs.` (`Lebar` convention) exports:
     1. **Stock Valuation & Location PDF** (Store/Category/Low-Stock filter)
     2. **Movement / Issue Challan PDF** (Date range / Party filter)
     3. **QR Bin Sticker Sheet PDF** (A4 grid of Rack/Bin QR codes + readable bin codes & store name)
   - **Backup & Restore (`BackupService`):** Full `.zip` export & import of all Hive boxes + `photos/` folder with manifest validation and safe rollback on malformed archives.
   - **Settings (`SettingsPage`):** Language (`हिंदी` / `English`), Theme (`System` / `Light` / `Dark`), Accent Color (5 swatches), App Lock (`local_auth`), Default Unit preference, Store Management.

---

## 8. Photo Proof, Sync & Data Integrity Details

### Photo Proof Pipeline (`PhotoProofService` — `Lebar` ASCII Convention)
- Uses `image_picker` (Camera / Gallery) + Dart `Isolate.run` to resize images to max `1080px` edge, JPEG compress (`quality: 78`), draw a dark bottom bar with ASCII-safe timestamp & tag (`dd MMM yyyy • hh:mm a | <asciiTag>` via `package:image` `arial24`/`arial14`), and save under `<appDocDir>/smart_organizer_photos/`.
- `PhotoViewerPage` provides pinch-to-zoom full-screen inspection.
- Orphaned photo cleanup removes deleted photo files only when no active entity still references them.

### Multi-Device QR/LAN Sync (`StoreSyncCodec` + `StoreLanSyncServer`) `[Our Call]`
- Compact JSON + `gzip` + `base64url` encoding (matching `Lebar`'s `RoomSyncCodec`), exchanging `StoreSyncBundle` (store metadata, racks, bins, referenced/custom `MaterialCategory` list, items, variants, movements, parties, party entries, reorder items, and tombstones).
- **Photo Boundary:** LAN/QR sync is **metadata-only** (no JPEG binary transfer over LAN; full photos transfer via `.zip` backup/restore). On merge, incoming remote `photoPaths` that do not exist locally are filtered out gracefully instead of storing broken paths.
- **Offline QR Snapshot Limits:** Offline QR encodes a current-state snapshot baseline only when total payload fits safely within QR capacity (`<= ~120` variants / ~2.5 KB compressed); if exceeded, UI blocks QR generation and prompts the user to use **Wi-Fi / Hotspot Live LAN Sync**.
- **Deterministic Merge Rules:**
  1. Tombstones (`deleted*Ids`) delete matching records and suppress older peers.
  2. Mutable entities (`StorageRack`, `StorageBin`, `MaterialItem`, `MaterialCategory`, `PartyProfile`, `ReorderItem`): newer `updatedAtMs` wins (deterministic ID tie-breaker).
  3. Append-only entities (`StockMovement`, `PartyEntry`): union by ID (ignoring item-cascade tombstones).
  4. `SizeVariant.quantity` reconciliation:
     - If a `SizeVariant` is **brand-new locally** (`!localVariants.containsKey(variantId)`), import `incomingVariant` directly (no movement delta re-application — avoids double-counting opening/past movements).
     - If the `SizeVariant` **already exists locally**, keep newest metadata (`label`, `binId`, `minStockAlert`, `unitRate`, `updatedAtMs`) and compute newly imported unseen peer `StockMovement`s for that `variantId`:
       - If neither side has an `adjustment` newer than the other's movements, add the net `signedDelta` of all newly imported peer movements to `localVariant.quantity`.
       - If a physical-count `adjustment` movement exists with a timestamp, apply the newest `adjustment.balanceAfter` only for movements older than it, then apply all movements (local + newly imported peer) strictly *newer* than that adjustment; clamp final `quantity >= 0` and surface a warning banner if clamped.

### Error Handling & Integrity
- Hive box reads skip corrupted single entries safely with `debugPrint` (matching `Lebar`'s `LocalStore`).
- Deleting a `StorageBin` containing `SizeVariant`s (`quantity > 0` or any variant) prompts the user to pick a destination bin (or move to `"Unassigned"`) before deletion.
- Deleting a `MaterialItem` tombstones the item, its `SizeVariant`s, and its `StockMovement`s together after confirmation.

---

## 9. Testing & Verification Strategy

1. **Pure-Dart Unit Tests (`test/core/...`):**
   - `SizeVariant` & unit formatting (`AppFormatters`: `24 pcs`, `12.5 ft`, `1/2" × 20 ft`, ASCII `Rs.` formatting).
   - `StockCalculator` & atomic `Opening`/`IN`/`OUT`/`Return`/`Partial Transfer`/`Cross-Godown Transfer`/`Adjustment` balance rules (negative-stock blocking & low-stock detection).
   - `PartyKhata` active material qty balance + unified net `₹` balance across all 4 party roles.
   - `StoreSyncCodec` roundtrip, tombstone suppression, custom category sync, initial-peer-variant non-double-counting, and concurrent `OUT` + `Adjustment` merge reconciliation.
   - `BackupService` zip manifest validation & malformed archive rejection.
2. **Flutter Widget & Integration Tests (`test/widgets/...`):**
   - `OnboardingPage` -> `HomeShell` flow.
   - `FloatingNavBar` 4-tab switching & `ToolsOrganizerPage` segmented sub-tabs.
   - `StockMovementSheet` IN/OUT/Partial Transfer flow updating UI counts & Low-Stock badges.
   - `PartyKhataSheet` Return flow updating both Khata balance and Bin stock.
   - Bilingual `AppStrings` Hindi/English switching across all 4 tabs.
3. **CI Pipeline (`.github/workflows/build-apk.yml`):**
   - `flutter pub get` -> `flutter analyze --no-fatal-infos` -> `flutter test --timeout 60s` -> `flutter build apk --release` & `flutter build appbundle --release`.

---

## 10. Left to the Builder

- Fine-tuning `EdgeInsets`, typography weights, and responsive breakpoints inside `ExpressCard` / `SliverList` layouts.
- Selecting specific `LucideIcons` for each material category and action button.
- Exact Hindi/English microcopy phrasing inside `AppStrings`.
- App launcher icon (`icon_512x512.png`), splash screen color/drawable, and Android shortcut icons.
