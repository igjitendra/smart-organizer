# Smart Organizer (स्मार्ट ऑर्गनाइज़र)

Offline-first Android inventory, raw material location, size-variant, and party khata organizer built with **Flutter + Dart** (`com.procsctools.smartorganizer`) matching the **Industrial Clarity** UI/UX and `hive_ce_flutter` + `provider` architecture of [igjitendra/Lebar](https://github.com/igjitendra/Lebar).

## Key Features

1. **Company & Shop Multi-Location Onboarding**
   - 4-step onboarding with **Create Company** (`कंपनी बनाएं`) and **Create Shop** (`दुकान बनाएं`) workflows.
   - Add multiple raw-material storage places during onboarding (e.g., `Main Raw Material Godown`, `Production Floor`, `Cutting Bay`, `Finished Goods Store`) and view stock across **All Locations** or per location.
2. **Stock & Size-Variant Engine (`Tab 0`)**
   - Support for `pcs`, `inch`, `ft`, `mm`, `cm`, `m`, `kg`, `g`, `liter`, `ml`, `roll`, `box`, `bundle`, `sheet`, and custom units plus `L × W × T / Dia` dimensions.
   - Auditable `Stock IN`, `Stock OUT`, `Return IN`, **Partial & Cross-Godown Transfers**, and `Physical Adjustment` movements.
   - Timestamped proof photos (`<= 1080px` JPEG + bottom timestamp strip) with pinch-to-zoom viewer.
3. **Storage Hierarchy & QR / LAN Sync (`Tab 1`)**
   - `Store / Godown -> Rack -> Shelf / Bin` explorer with per-bin QR codes (`so://bin/...`), printable QR stickers PDF, barcode lookup, and live Wi-Fi/Hotspot LAN sync (`StoreLanSyncServer`).
4. **Party / Worker Khata & Reorder Checklist (`Tab 2`)**
   - Track unreturned material quantities and cash `₹` balances per Worker, Contractor, Supplier, or Customer with 1-tap `Record Return` updating bin stock atomically.
   - Auto Low-Stock Alerts + Manual Reorder Checklist with WhatsApp summaries.
5. **Reports, Backups & Modular Feature Toggles (`Tab 3 & Settings`)**
   - 6-month IN vs OUT analytics (`fl_chart`), category breakdown, ASCII-safe PDF reports (`Stock Valuation`, `Challan`, `QR Stickers`), and full `.zip` backup/restore.
   - Complete **Settings & Customization** screen with instant ON/OFF switches for every module (Locations Hierarchy, Size Variants, Photo Proofs, Party Khata, Reorder Alerts, QR Scanner, LAN Sync, PDF Reports, Pricing/Valuation) plus custom categories, units, currency, quick presets, Hindi/English switch, themes, and biometric app lock.

## Build & Verify

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test --timeout 60s -r expanded
flutter build apk --release
```

Automated CI builds (`SmartOrganizer.apk` and `SmartOrganizer.aab`) are configured in `.github/workflows/build-apk.yml`.
