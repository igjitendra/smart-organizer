import 'package:smart_organizer/features/khata_reorder/data/party_entry.dart';
import 'package:smart_organizer/features/khata_reorder/data/party_profile.dart';
import 'package:smart_organizer/features/stock/data/material_category.dart';
import 'package:smart_organizer/features/stock/data/size_variant.dart';
import 'package:smart_organizer/features/stock/data/stock_movement.dart';
import 'package:smart_organizer/features/stock/data/stock_unit.dart';

/// Bilingual UI copy dictionary (`hindi == true` for Hindi/Hinglish, `false` for English).
class AppStrings {
  const AppStrings(this.hindi);

  final bool hindi;

  String get appTitle => hindi ? 'स्मार्ट ऑर्गनाइज़र' : 'Smart Organizer';
  String get appSubtitle => hindi
      ? 'ऑफलाइन रॉ मटेरियल, रैक और स्टॉक रजिस्टर'
      : 'Offline Raw Material, Rack & Stock Register';

  // Common actions
  String get save => hindi ? 'सेव करें' : 'Save';
  String get cancel => hindi ? 'रद्द करें' : 'Cancel';
  String get delete => hindi ? 'हटाएं' : 'Delete';
  String get edit => hindi ? 'बदलें' : 'Edit';
  String get add => hindi ? 'जोड़ें' : 'Add';
  String get close => hindi ? 'बंद करें' : 'Close';
  String get done => hindi ? 'पूरा हुआ' : 'Done';
  String get retry => hindi ? 'फिर कोशिश करें' : 'Retry';
  String get search => hindi ? 'खोजें' : 'Search';
  String get share => hindi ? 'शेयर करें' : 'Share';
  String get reset => hindi ? 'रीसेट' : 'Reset';
  String get all => hindi ? 'सभी' : 'All';
  String get none => hindi ? 'कोई नहीं' : 'None';
  String get confirm => hindi ? 'पक्का करें' : 'Confirm';
  String get ok => hindi ? 'ठीक है' : 'OK';
  String get openSettings => hindi ? 'सेटिंग्स खोलें' : 'Open Settings';

  // Tabs
  String get tabStock => hindi ? 'स्टॉक' : 'Stock';
  String get tabLocations => hindi ? 'जगह व सिंक' : 'Locations';
  String get tabKhata => hindi ? 'खाता व लिस्ट' : 'Khata';
  String get tabReports => hindi ? 'रिपोर्ट' : 'Reports';

  // Onboarding
  String get skip => hindi ? 'छोड़ें' : 'Skip';
  String get next => hindi ? 'आगे बढ़ें' : 'Next';
  String get back => hindi ? 'पीछे' : 'Back';
  String get startOrganizing => hindi ? 'स्टोर शुरू करें' : 'Start Organizing';
  String get onboardingBadge => hindi
      ? '100% ऑफलाइन • बिना इंटरनेट • सुरक्षित डेटा'
      : '100% Offline • No Internet Needed • Private Data';
  String get onboardingLangTitle => hindi
      ? 'अपना स्टोर स्मार्ट तरीके से संभालें'
      : 'Organize Your Store & Raw Material';
  String get onboardingLangDesc => hindi
      ? 'किस रैक में कौन-सा सामान है, कितने पीस या इंच बचे हैं, और किस कारीगर/पार्टी को कितना दिया — सब एक जगह।'
      : 'Know which rack holds what material, exact pieces or inches left, and every worker or supplier balance in seconds.';
  String get onboardingTypeTitle =>
      hindi ? 'कंपनी या दुकान सेटअप करें' : 'Create Company or Create Shop';
  String get onboardingTypeDesc => hindi
      ? 'अपना बिज़नेस चुनें — कंपनी में एक साथ कई रॉ मटेरियल स्टोर/गोदाम बना सकते हैं।'
      : 'Choose your workspace — a Company can manage multiple raw-material stores and godowns together.';
  String get createCompanyLabel =>
      hindi ? 'कंपनी बनाएं (Company)' : 'Create Company';
  String get createCompanyDesc => hindi
      ? 'फैक्ट्री, वर्कशॉप या मल्टी-गोदाम रॉ मटेरियल स्टोर'
      : 'Factory, workshop, or multi-godown raw material inventory';
  String get createShopLabel => hindi ? 'दुकान बनाएं (Shop)' : 'Create Shop';
  String get createShopDesc => hindi
      ? 'हार्डवेयर, पाइप, कपड़ा, पार्ट्स या ट्रेडर्स शॉप'
      : 'Retail counter, hardware, pipes, parts, or trade store';
  String get businessNameLabel =>
      hindi ? 'कंपनी / दुकान का नाम' : 'Company / Shop Name';
  String get businessNameHintCompany =>
      hindi ? 'जैसे: भारत इंजीनियरिंग वर्क्स' : 'e.g. Bharat Engineering Works';
  String get businessNameHintShop => hindi
      ? 'जैसे: शर्मा हार्डवेयर एंड पाइप्स'
      : 'e.g. Sharma Hardware & Pipes';
  String get ownerManagerLabel =>
      hindi ? 'मालिक / स्टोर कीपर का नाम' : 'Owner / Storekeeper Name';
  String get ownerManagerHint =>
      hindi ? 'वैकल्पिक (जैसे: जितेंद्र)' : 'Optional (e.g. Jitendra)';

  String get onboardingPlacesTitle =>
      hindi ? 'रॉ मटेरियल की जगहें जोड़ें' : 'Add Raw Material Locations';
  String get onboardingPlacesDescCompany => hindi
      ? 'एक कंपनी में कई जगह रॉ मटेरियल रखा होता है — नीचे से चुनें या अपनी नई जगह जोड़ें।'
      : 'Companies keep raw materials in multiple places — tap presets or add custom stores/bays.';
  String get onboardingPlacesDescShop => hindi
      ? 'दुकान का काउंटर, गोदाम या ऊपरी स्टोर जोड़ें ताकि हर सामान की सही जगह दिखे।'
      : 'Add your shop counter, back godown, or upper store so every item has a clear place.';
  String get placeNameLabel =>
      hindi ? 'जगह / गोदाम का नाम' : 'Place / Godown Name';
  String get placeCodeLabel => hindi ? 'छोटा कोड' : 'Short Code';
  String get addPlaceButton => hindi ? '+ जगह जोड़ें' : '+ Add Place';
  String get addedPlacesHeader =>
      hindi ? 'जोड़ी गई जगहें' : 'Configured Places';
  String get atLeastOnePlaceError =>
      hindi ? 'कम से कम 1 जगह जोड़ें' : 'Keep at least 1 storage location';

  String get onboardingReadyTitle =>
      hindi ? 'कैटेगरी, यूनिट और कस्टमाइज़ेशन' : 'Categories, Units & Ready';
  String get onboardingReadyDesc => hindi
      ? 'अपनी ज़रूरत की कैटेगरी और डिफ़ॉल्ट यूनिट चुनें — सभी फीचर्स बाद में सेटिंग्स से भी ऑन/ऑफ हो सकते हैं।'
      : 'Pick active material categories and your default unit — every feature can also be toggled ON/OFF later in Settings.';
  String get defaultUnitLabel => hindi ? 'डिफ़ॉल्ट यूनिट' : 'Default Unit';
  String get toggleLocationsShort =>
      hindi ? 'रैक और शेल्फ लोकेशन' : 'Rack & Bin Hierarchy';
  String get toggleSizesShort =>
      hindi ? 'साइज और इंच/मिमी वैरिएंट' : 'Size & Inch/mm Variants';
  String get togglePricingShort =>
      hindi ? 'कीमत व वैल्यूएशन (₹)' : 'Pricing & Valuation';

  // Scope & Locations
  String get allLocationsLabel => hindi ? 'सभी जगहें' : 'All Locations';
  String get unassignedBin => hindi ? 'बिना रैक (Unassigned)' : 'Unassigned';
  String get storeOrGodown => hindi ? 'गोदाम / जगह' : 'Store / Godown';
  String get rackLabel => hindi ? 'रैक / अलमारी' : 'Rack';
  String get binLabel => hindi ? 'शेल्फ / बिन / बॉक्स' : 'Shelf / Bin';

  // Stock Home
  String get searchHint => hindi
      ? 'नाम, साइज (इंच/मिमी), SKU या रैक कोड से खोजें...'
      : 'Search item, size (inch/mm), SKU, or rack/bin...';
  String get stockInBtn => hindi ? '+ माल आया (IN)' : '+ Stock IN';
  String get stockOutBtn => hindi ? '- निकाला (OUT)' : '- Stock OUT';
  String get transferBtn => hindi ? '⇄ ट्रांसफर' : '⇄ Transfer';
  String get newItemBtn => hindi ? '+ नया सामान' : '+ New Item';
  String get statItems => hindi ? 'सामान' : 'Items';
  String get statVariants => hindi ? 'साइज/लॉट' : 'Variants';
  String get statLowStock => hindi ? 'कम स्टॉक' : 'Low Stock';
  String get statTodayMoves => hindi ? 'आज एंट्री' : 'Today Moves';
  String get statTotalValue => hindi ? 'स्टॉक वैल्यू' : 'Stock Value';
  String get filterAll => hindi ? 'सभी' : 'All';
  String get filterLowStock => hindi ? 'कम स्टॉक' : 'Low Stock';
  String get filterOutStock => hindi ? 'खत्म (0)' : 'Out of Stock';
  String get filterPhotos => hindi ? 'फोटो वाले' : 'With Photos';
  String get filterCategory => hindi ? 'कैटेगरी' : 'Category';
  String get emptyStockTitle =>
      hindi ? 'अभी कोई सामान नहीं है' : 'No items yet';
  String get emptyStockDesc => hindi
      ? '"+ नया सामान" या QR स्कैन से अपना पहला रॉ मटेरियल जोड़ें।'
      : 'Tap "+ New Item" or scan a QR sticker to add your first material.';
  String get lowStockBadge => hindi ? 'कम' : 'LOW';
  String get outOfStockBadge => hindi ? 'खत्म' : 'OUT';

  // Item / Variant Sheets
  String get addItemTitle => hindi ? 'नया सामान जोड़ें' : 'Add Material Item';
  String get editItemTitle => hindi ? 'सामान बदलें' : 'Edit Material Item';
  String get itemNameLabel => hindi ? 'सामान का नाम *' : 'Item Name *';
  String get skuLabel =>
      hindi ? 'SKU / कोड (वैकल्पिक)' : 'SKU / Code (Optional)';
  String get brandGradeLabel => hindi
      ? 'ब्रांड / ग्रेड (जैसे: Tata, Brass)'
      : 'Brand / Grade (e.g. Tata, Brass)';
  String get itemNotesLabel => hindi ? 'विवरण / नोट्स' : 'Description / Notes';
  String get sizeLabelField => hindi
      ? 'साइज / वैरिएंट नाम (जैसे: 1/2" × 20ft)'
      : 'Size / Variant Label (e.g. 1/2" x 20ft)';
  String get openingQtyLabel => hindi ? 'शुरुआती स्टॉक' : 'Opening Quantity';
  String get minAlertLabel =>
      hindi ? 'कम स्टॉक अलर्ट (0 = बंद)' : 'Low Stock Alert (0 = off)';
  String get ratePerUnitLabel =>
      hindi ? 'दर / कीमत प्रति यूनिट' : 'Rate per Unit';
  String get barcodeOverrideLabel =>
      hindi ? 'बारकोड / QR (वैकल्पिक)' : 'Barcode / QR (Optional)';
  String get dimensionsHeader => hindi
      ? 'माप / साइज (लम्बाई × चौड़ाई × मोटाई / डाया)'
      : 'Dimensions (L x W x T / Dia)';
  String get lengthLabel => hindi ? 'लम्बाई (L)' : 'Length';
  String get widthLabel => hindi ? 'चौड़ाई (W)' : 'Width';
  String get thicknessLabel => hindi ? 'मोटाई (T)' : 'Thickness';
  String get diameterLabel => hindi ? 'डाया (Dia)' : 'Diameter';
  String get customUnitField =>
      hindi ? 'कस्टम यूनिट लिखें' : 'Custom Unit Label';
  String get addVariantTitle => hindi ? 'नया साइज जोड़ें' : 'Add Size Variant';
  String get editVariantTitle => hindi ? 'साइज बदलें' : 'Edit Size Variant';
  String get photoProofsLabel => hindi ? 'फोटो प्रूफ' : 'Photo Proofs';
  String get takePhoto => hindi ? 'कैमरा' : 'Camera';
  String get pickGallery => hindi ? 'गैलरी' : 'Gallery';
  String get movementHistoryTitle =>
      hindi ? 'स्टॉक इतिहास' : 'Movement History';
  String get deleteItemConfirm => hindi
      ? 'क्या इस सामान और इसके सभी साइज व मूवमेंट रिकॉर्ड हटा दें? पार्टी खाता का पुराना हिसाब सुरक्षित रहेगा।'
      : 'Delete this item, its size variants, and its stock history? Party Khata records remain safe.';

  // Movement Sheet
  String get recordMovementTitle =>
      hindi ? 'स्टॉक एंट्री दर्ज करें' : 'Record Stock Movement';
  String get selectItemLabel => hindi ? 'सामान चुनें' : 'Select Item';
  String get selectVariantLabel =>
      hindi ? 'साइज / लॉट चुनें' : 'Select Variant';
  String get quantityLabel => hindi ? 'मात्रा (Quantity)' : 'Quantity';
  String get targetQtyLabel =>
      hindi ? 'नई पक्की गिनती (Count)' : 'New Physical Count';
  String get destStoreLabel => hindi ? 'भेजने वाला गोदाम' : 'Destination Store';
  String get destBinLabel =>
      hindi ? 'भेजने वाली शेल्फ / बिन' : 'Destination Shelf / Bin';
  String get partyOptionalLabel =>
      hindi ? 'पार्टी / कारीगर / सप्लायर' : 'Party / Worker / Supplier';
  String get partyRequiredHint => hindi
      ? 'सेटिंग्स अनुसार स्टॉक OUT पर पार्टी चुनना ज़रूरी है'
      : 'Settings require selecting a party on Stock OUT';
  String get challanRefLabel =>
      hindi ? 'बिल / चालान नंबर' : 'Bill / Challan No.';
  String get noteLabel => hindi ? 'नोट / कट साइज विवरण' : 'Note / Cut Details';
  String get balancePreview => hindi ? 'बदलाव पूर्वावलोकन' : 'Balance Preview';

  // Locations & Sync
  String get locationsTitle => hindi ? 'जगहें, रैक व सिंक' : 'Locations & Sync';
  String get locationsSubtitle => hindi
      ? 'गोदाम -> रैक -> शेल्फ और मल्टी-डिवाइस सिंक'
      : 'Godown -> Rack -> Shelf & Multi-Device Sync';
  String get scanQrBtn => hindi ? 'QR स्कैन' : 'Scan QR';
  String get lanSyncBtn => hindi ? 'QR व LAN सिंक' : 'QR & LAN Sync';
  String get addStoreBtn => hindi ? '+ नया गोदाम/जगह' : '+ Add Store/Place';
  String get addRackBtn => hindi ? '+ रैक जोड़ें' : '+ Add Rack';
  String get addBinBtn => hindi ? '+ बिन/शेल्फ' : '+ Add Bin';
  String get binContentsTitle => hindi ? 'बिन में रखा सामान' : 'Items in Bin';
  String get printQrSticker => hindi ? 'QR स्टिकर PDF' : 'QR Sticker PDF';
  String get deleteBinRelocateTitle => hindi
      ? 'बिन खाली नहीं है — सामान कहाँ भेजें?'
      : 'Bin Has Stock — Move Items Before Delete';
  String get liveSyncGuide => hindi
      ? 'दूसरे फोन के स्मार्ट ऑर्गनाइज़र में "QR स्कैन" खोलें और यह QR स्कैन करें (एक ही Wi-Fi या Hotspot पर)।'
      : 'Open "Scan QR" on the other device connected to the same Wi-Fi or Hotspot and scan this code.';
  String get noWifiHotspotDetected => hindi
      ? 'कोई Wi-Fi या Hotspot नेटवर्क नहीं मिला'
      : 'No Wi-Fi or Hotspot network found';
  String get wifiHotspotSteps => hindi
      ? 'एक फोन में Hotspot ऑन करें और दूसरे फोन को उससे जोड़ें, फिर "फिर कोशिश करें" दबाएं।'
      : 'Turn on Hotspot on one phone and connect the other phone to it, then tap Retry.';
  String get syncServerActive =>
      hindi ? 'सिंक सर्वर चालू है' : 'Sync Server Active';
  String get offlineSnapshotTab => hindi ? 'ऑफलाइन QR' : 'Offline QR';
  String get liveLanSyncTab => hindi ? 'लाइव LAN सिंक' : 'Live LAN Sync';
  String get qrTooLargeError => hindi
      ? 'इस स्टोर में 120 से अधिक साइज या बड़ा डेटा है — कृपया लाइव LAN सिंक या .zip बैकअप उपयोग करें।'
      : 'Store exceeds QR limit (>120 variants or ~2.5 KB). Please use Live LAN Sync or .zip Backup.';
  String get pasteSyncCode => hindi ? 'सिंक कोड पेस्ट करें' : 'Paste Sync Code';
  String get applySyncCode => hindi ? 'सिंक लागू करें' : 'Apply Sync';
  String get galleryNoQrFound => hindi
      ? 'चयनित फोटो में कोई QR कोड नहीं मिला'
      : 'No QR code found in selected image';

  // Khata & Reorder
  String get khataTabLabel => hindi ? 'पार्टी खाता' : 'Party Khata';
  String get reorderTabLabel => hindi ? 'रीऑर्डर लिस्ट' : 'Reorder List';
  String get khataSubtitle => hindi
      ? 'कारीगर/सप्लायर हिसाब और कम स्टॉक खरीदारी सूची'
      : 'Worker/Supplier Material Ledger & Reorder Checklist';
  String get addPartyBtn => hindi ? '+ पार्टी / कारीगर' : '+ Add Party';
  String get recordReturnBtn => hindi ? 'माल वापसी' : 'Record Return';
  String get cashEntryBtn => hindi ? 'नकद ₹ एंट्री' : 'Cash Entry';
  String get unreturnedItemsTitle =>
      hindi ? 'बाकी / बिना लौटाया सामान' : 'Pending / Unreturned Items';
  String get autoLowStockHeader =>
      hindi ? 'कम स्टॉक अलर्ट (ऑटो)' : 'Low Stock Alerts (Auto)';
  String get manualBuyListHeader =>
      hindi ? 'खरीदारी / रीऑर्डर सूची' : 'Manual Reorder Checklist';
  String get restockInBtn => hindi ? 'माल भरें (IN)' : 'Restock IN';
  String get addToBuyListBtn => hindi ? '+ लिस्ट में डालें' : '+ Queue Order';
  String get shareWhatsApp => hindi ? 'WhatsApp शेयर' : 'Share WhatsApp';

  // Reports & Settings
  String get reportsTitle =>
      hindi ? 'रिपोर्ट व विश्लेषण' : 'Reports & Analytics';
  String get reportsSubtitle => hindi
      ? 'स्टॉक रजिस्टर, आवक-निकासी, कट पीस व खाता विश्लेषण'
      : 'Stock Register, Movements, Offcuts & Khata';
  String get reportRangeToday => hindi ? 'आज' : 'Today';
  String get reportRange7d => hindi ? '7 दिन' : '7 Days';
  String get reportRange30d => hindi ? '30 दिन' : '30 Days';
  String get reportRangeAll => hindi ? 'सभी समय' : 'All Time';
  String get reportTabOverview => hindi ? 'सारांश' : 'Overview';
  String get reportTabStock => hindi ? 'स्टॉक रजिस्टर' : 'Stock Register';
  String get reportTabMovements => hindi ? 'आवक-निकासी' : 'Movements';
  String get reportTabOffcuts => hindi ? 'बचे कट पीस' : 'Offcuts';
  String get reportTabAlertsKhata => hindi ? 'अलर्ट व खाता' : 'Alerts & Khata';
  String get reportPeriodInLabel => hindi ? 'आवक (IN)' : 'Period IN';
  String get reportPeriodOutLabel => hindi ? 'निकासी (OUT)' : 'Period OUT';
  String get reportEntriesLabel => hindi ? 'कुल एंट्री' : 'Entries';
  String get reportNoDataMsg => hindi
      ? 'इस फ़िल्टर में कोई रिकॉर्ड नहीं मिला'
      : 'No records for this filter';
  String get reportAlertsHeader =>
      hindi ? 'कम स्टॉक व खत्म अलर्ट' : 'Low & Out-of-Stock Alerts';
  String get reportKhataHeader =>
      hindi ? 'पार्टी / कारीगर बकाया सारांश' : 'Party & Worker Khata Summary';
  String get reportShowAllCatsBtn =>
      hindi ? 'सभी कैटेगरी देखें' : 'Show All Categories';
  String get reportShowLessCatsBtn =>
      hindi ? 'कम कैटेगरी दिखाएं' : 'Show Top 6';
  String get reportShowUsedOffcuts =>
      hindi ? 'खत्म हो चुके भी दिखाएं' : 'Show Used (0 Qty)';
  String get stockChartTitle =>
      hindi ? 'पिछले 6 महीने (IN बनाम OUT)' : '6-Month Stock IN vs OUT';
  String get categoryChartTitle =>
      hindi ? 'कैटेगरी के अनुसार स्टॉक' : 'Category Breakdown';
  String get stockPdfTitle =>
      hindi ? 'स्टॉक वैल्यूएशन व लोकेशन PDF' : 'Stock Valuation & Location PDF';
  String get challanPdfTitle =>
      hindi ? 'स्टॉक मूवमेंट / चालान PDF' : 'Movement / Issue Challan PDF';
  String get qrStickersPdfTitle =>
      hindi ? 'रैक / बिन QR स्टिकर शीट PDF' : 'Rack / Bin QR Stickers PDF';
  String get backupExportTitle =>
      hindi ? 'पूरा डेटा व फोटो .zip बैकअप' : 'Export Full .zip Backup';
  String get backupRestoreTitle =>
      hindi ? '.zip बैकअप रिस्टोर करें' : 'Restore from .zip Backup';
  String get backupExported =>
      hindi ? 'बैकअप तैयार होकर शेयर के लिए खुला' : 'Backup archive ready';
  String get restoreSuccess =>
      hindi ? 'बैकअप सफलतापूर्वक रिस्टोर हुआ' : 'Backup restored successfully';
  String get restoreFailed => hindi
      ? 'बैकअप फ़ाइल मान्य नहीं है या खराब है'
      : 'Backup file is invalid or corrupt';

  // Settings Customization & Feature Toggles
  String get settingsTitle =>
      hindi ? 'सेटिंग्स व कस्टमाइज़ेशन' : 'Settings & Customize';
  String get settingsBusinessSection =>
      hindi ? 'कंपनी / दुकान व लोकेशन' : 'Business & Raw Material Places';
  String get settingsFeaturesSection =>
      hindi ? 'फीचर्स चालू / बंद (ON/OFF)' : 'Feature Modules (ON / OFF)';
  String get settingsSystemSection => hindi
      ? 'स्टोर नियम व सिस्टम कस्टमाइज़ेशन'
      : 'Store Rules & System Custom';
  String get settingsCategoriesSection =>
      hindi ? 'कैटेगरी व माप कस्टमाइज़ करें' : 'Categories & Unit Presets';
  String get settingsAppearanceSection =>
      hindi ? 'दिखावट, सुरक्षा व बैकअप' : 'Appearance, Lock & Backup';

  String get featLocations =>
      hindi ? 'रैक व शेल्फ लोकेशन ट्री' : 'Rack & Shelf/Bin Hierarchy';
  String get featLocationsDesc => hindi
      ? 'ऑफ करने पर सामान सीधे गोदाम/दुकान में रहेगा'
      : 'When OFF, items stay directly under Stores without rack/bin steps';
  String get featSizeVariants =>
      hindi ? 'साइज, इंच, मिमी व कई लॉट' : 'Size Variants & Dimensions';
  String get featSizeVariantsDesc => hindi
      ? 'ऑफ करने पर हर सामान के लिए सरल मात्रा फॉर्म दिखेगा'
      : 'When OFF, shows simple single-quantity stock mode';
  String get featPhotoProofs =>
      hindi ? 'फोटो प्रूफ (टाइमस्टैम्प सहित)' : 'Timestamped Photo Proofs';
  String get featPhotoProofsDesc => hindi
      ? 'सामान, रैक और माल लेने-देने में फोटो जोड़ने का बटन'
      : 'Camera/gallery attachments on items, bins, and movements';
  String get featPartyKhata =>
      hindi ? 'पार्टी / कारीगर खाता' : 'Party & Worker Khata';
  String get featPartyKhataDesc => hindi
      ? 'कारीगर को दिया सामान और सप्लायर/ग्राहक उधार हिसाब'
      : 'Track issued material quantities and cash ledger per party';
  String get featReorder => hindi
      ? 'कम स्टॉक अलर्ट व रीऑर्डर लिस्ट'
      : 'Low-Stock Alerts & Reorder List';
  String get featReorderDesc => hindi
      ? 'स्टॉक कम होने पर लाल/पीला अलर्ट और खरीदारी सूची'
      : 'Automatic low-stock warnings and shopping checklist';
  String get featQr =>
      hindi ? 'QR / बारकोड स्कैन व स्टिकर' : 'QR / Barcode Scan & Stickers';
  String get featQrDesc => hindi
      ? 'शेल्फ QR स्कैनर और प्रिंटेबल QR स्टिकर PDF'
      : 'Camera QR lookup and printable shelf QR sticker sheets';
  String get featLanSync =>
      hindi ? 'मल्टी-डिवाइस Wi-Fi / LAN सिंक' : 'Multi-Device Wi-Fi / LAN Sync';
  String get featLanSyncDesc => hindi
      ? 'एक ही Wi-Fi / Hotspot पर दो फोन में डेटा मिलाएं'
      : 'Live peer-to-peer store sync over Hotspot or Wi-Fi';
  String get featPdf =>
      hindi ? 'PDF रिपोर्ट व विश्लेषण चार्ट' : 'PDF Reports & Charts';
  String get featPdfDesc => hindi
      ? 'स्टॉक वैल्यू, चालान PDF और 6-माह चार्ट'
      : 'Analytics graphs and ASCII-safe PDF report exports';
  String get featPricing =>
      hindi ? 'कीमत व वैल्यूएशन (₹) दिखाएं' : 'Pricing & Stock Valuation';
  String get featPricingDesc => hindi
      ? 'बंद करने पर केवल मात्रा (Pcs/Inch/Kg) दिखेगी, पैसे नहीं'
      : 'Turn OFF for quantity-only godown supervision without prices';
  String get ruleRequireParty => hindi
      ? 'Stock OUT पर पार्टी चुनना अनिवार्य'
      : 'Require Party on Stock OUT';
  String get ruleAutoReorder => hindi
      ? 'कम स्टॉक होने पर ऑटो रीऑर्डर जोड़ें'
      : 'Auto-Add Low Stock to Buy List';
  String get ruleCompactView =>
      hindi ? 'कॉम्पैक्ट सामान कार्ड दिखाएं' : 'Compact Stock Cards';
  String get manageCategoriesTitle =>
      hindi ? 'कैटेगरी जोड़ें / बदलें' : 'Manage Custom Categories';
  String get restoreDefaultCats =>
      hindi ? 'डिफ़ॉल्ट कैटेगरी वापस लाएं' : 'Restore Default Categories';
  String get resetDefaultsBtn =>
      hindi ? 'सभी फीचर्स डिफ़ॉल्ट पर सेट करें' : 'Reset Feature Defaults';

  String get languageLabel => hindi ? 'भाषा (Language)' : 'Language';
  String get themeLabel => hindi ? 'थीम (Theme)' : 'Theme';
  String get themeSystem => hindi ? 'सिस्टम' : 'System';
  String get themeLight => hindi ? 'लाइट' : 'Light';
  String get themeDark => hindi ? 'डार्क' : 'Dark';
  String get accentColorLabel => hindi ? 'रंग (Accent)' : 'Accent Color';
  String get appLockLabel =>
      hindi ? 'बायोमेट्रिक / पिन ऐप लॉक' : 'Biometric / PIN App Lock';
  String get currencyLabel => hindi ? 'करेंसी चिह्न' : 'Currency Symbol';
  String get quickPresetsLabel => hindi
      ? 'तेज़ मात्रा चिप्स (जैसे 1, 5, 10, 25)'
      : 'Quick Qty Presets (e.g. 1, 5, 10, 25)';

  // Additional localized feedback & helper labels
  String get archiveLabel => hindi ? 'आर्काइव' : 'Archived';
  String get restoreLabel => hindi ? 'वापस लाएं' : 'Restore';
  String get syncCodeCopied =>
      hindi ? 'सिंक कोड कॉपी हो गया' : 'Sync code copied';
  String get pdfExportFailed =>
      hindi ? 'PDF रिपोर्ट नहीं बन सकी' : 'PDF export failed';
  String get binNotFoundLocal =>
      hindi ? 'यह बिन इस डिवाइस में नहीं मिला' : 'Bin not found locally';
  String get lanSyncDisabledMsg => hindi
      ? 'सेटिंग्स में LAN सिंक बंद है'
      : 'LAN sync is disabled in Settings';
  String get unrecognizedCodeMsg =>
      hindi ? 'अमान्य या अनजान कोड:' : 'Unrecognized code:';
  String get noRacksYetHint => hindi
      ? 'अभी कोई रैक नहीं है — रैक और बिन जोड़ने के लिए "+ रैक जोड़ें" दबाएं।'
      : 'No racks yet — tap "+ Add Rack" to organize shelves and bins.';
  String get pendingLabel => hindi ? 'बाकी' : 'Pending';
  String get dueLabel => hindi ? 'लेना है (Due)' : 'Due';
  String get payableLabel => hindi ? 'देना है (Payable)' : 'Payable';
  String get settledLabel => hindi ? 'बराबर (Settled)' : 'Settled';
  String get pendingItemsSuffix => hindi ? 'सामान बाकी' : 'pending items';
  String get nameRequiredLabel => hindi ? 'नाम *' : 'Name *';
  String get phoneOptionalLabel =>
      hindi ? 'फोन नंबर (वैकल्पिक)' : 'Phone (optional)';
  String get siteDeptLabel => hindi ? 'साइट / विभाग' : 'Site / Dept';
  String get estimatedCostLabel => hindi ? 'अनुमानित कीमत' : 'Estimated Cost';
  String get preferredSupplierLabel =>
      hindi ? 'पसंदीदा सप्लायर (वैकल्पिक)' : 'Preferred Supplier (optional)';
  String get amountLabel => hindi ? 'रकम' : 'Amount';
  String get activeCategoriesSuffix =>
      hindi ? 'सक्रिय कैटेगरी' : 'active categories';
  String get defaultDimUnitLabel =>
      hindi ? 'डिफ़ॉल्ट माप यूनिट' : 'Default Dimension Unit';
  String get zoneFloorLabel => hindi ? 'ज़ोन / मंज़िल' : 'Zone / Floor';
  String get binCodeExampleLabel =>
      hindi ? 'बिन कोड (जैसे RA-S2-B4)' : 'Bin Code (e.g. RA-S2-B4)';
  String get capacityNoteLabel => hindi
      ? 'क्षमता / वजन नोट (वैकल्पिक)'
      : 'Capacity / Weight Note (optional)';
  String get pendingWithPartyPrefix =>
      hindi ? 'पार्टी के पास बाकी:' : 'Pending with party:';
  String deletePartyConfirm(String name) => hindi
      ? 'क्या $name और उनका पूरा खाता इतिहास हटा दें?'
      : 'Delete $name and their Khata entries?';

  // Reorganization UI, Sheet Scaffolding, Setup Guide & Workshop Controls
  String get storesAndSyncTab => hindi ? 'स्टोर व सिंक' : 'Stores & Sync';
  String get moreSpecsLabel =>
      hindi ? 'अतिरिक्त विवरण व माप' : 'More Specs & Options';
  String get optionalDetailsLabel => hindi
      ? 'वैकल्पिक विवरण (चालान, नोट, फोटो)'
      : 'Optional Details (Challan, Note, Photo)';
  String get filtersTitle =>
      hindi ? 'फ़िल्टर व साइज खोज' : 'Filters & Fit Finder';
  String get clearAllLabel => hindi ? 'सभी साफ़ करें' : 'Clear All';
  String get applyBtn => hindi ? 'लागू करें' : 'Apply';
  String get createRackInlineBtn => hindi ? '+ रैक' : '+ Rack';
  String get createBinInlineBtn => hindi ? '+ बिन' : '+ Bin';
  String get addItemInThisBinBtn =>
      hindi ? 'इस बिन में नया सामान जोड़ें' : 'Add Item in This Bin';
  String get autoReorderAddedMsg => hindi
      ? 'कम स्टॉक अलर्ट: रीऑर्डर सूची में जोड़ा गया'
      : 'Low stock alert: added to Reorder List';
  String get tapStoreToExploreHint => hindi
      ? 'रैक और बिन देखने के लिए ऊपर कोई स्टोर चुनें'
      : 'Select a store above to explore its racks and bins';
  String get viewSetupGuideTitle =>
      hindi ? 'सेटअप और वर्कफ़्लो गाइड देखें' : 'View Setup & Workflow Guide';
  String get viewSetupGuideSubtitle => hindi
      ? 'स्टोर -> रैक -> बिन संरचना और फीचर कंट्रोल समझें'
      : 'Learn Store -> Rack -> Bin flow and feature toggles';
  String get setupGuideTitle =>
      hindi ? 'सेटअप व वर्कफ़्लो गाइड' : 'Setup & Workflow Guide';
  String get setupGuideHierarchyTitle => hindi
      ? '1. स्टोर -> रैक -> शेल्फ / बिन'
      : '1. Store -> Rack -> Shelf / Bin';
  String get setupGuideHierarchyDesc => hindi
      ? 'हर गोदाम या दुकान में रैक और बिन बनाएं ताकि हर मटेरियल की सटीक जगह, QR स्टिकर और स्टॉक एक जगह रहे।'
      : 'Organize each godown or shop into racks and bins so every material, QR sticker, and quantity stays traceable.';
  String get setupGuideFlowTitle => hindi
      ? '2. तेज़ स्टॉक IN / OUT और कट ऑफ़कट'
      : '2. Fast Stock IN / OUT & Offcuts';
  String get setupGuideFlowDesc => hindi
      ? 'सामान की आवक-निकासी, गोदाम ट्रांसफर, फोटो प्रूफ और बचे हुए कट पीस (Offcut) को तुरंत दर्ज करें।'
      : 'Record purchases, worker issues, godown transfers, photo proofs, and leftover cut pieces in seconds.';
  String get setupGuideControlsTitle => hindi
      ? '3. लाइव मॉड्यूल व नियम कंट्रोल'
      : '3. Live Module & Rule Controls';
  String get setupGuideControlsDesc => hindi
      ? 'सेटिंग्स में कोई भी फीचर या वर्कशॉप प्रीसेट ऑन/ऑफ करें — टैब, फ़िल्टर और फॉर्म तुरंत बदल जाएंगे।'
      : 'Toggle features or apply Workshop/General presets in Settings — tabs, filters, and forms adapt live.';
  String get setupGuideGotItBtn => hindi ? 'समझ गया' : 'Got It';
  String racksCountLabel(int count) =>
      hindi ? '$count रैक' : (count == 1 ? '1 Rack' : '$count Racks');
  String binsCountLabel(int count) =>
      hindi ? '$count बिन' : (count == 1 ? '1 Bin' : '$count Bins');
  String itemsCountLabel(int count) =>
      hindi ? '$count सामान' : (count == 1 ? '1 Item' : '$count Items');
  String get stageSectionLabel => hindi ? 'मटेरियल स्टेज' : 'Material Stage';
  String get drawingRefLabel =>
      hindi ? 'ड्राइंग / जॉब नंबर (वैकल्पिक)' : 'Drawing / Job Ref (Optional)';
  String get saveLeftoverOffcutLabel =>
      hindi ? 'बचा हुआ कट पीस (Offcut) सेव करें' : 'Save Leftover Offcut Piece';
  String get leftoverOffcutSavedMsg => hindi
      ? 'बचा हुआ कट पीस नए साइज के रूप में सेव हुआ'
      : 'Leftover offcut saved as a new variant';
  String get fitFinderTitle => hindi
      ? 'साइज फिट फाइंडर (L x W x T)'
      : 'Dimension Fit Finder (L x W x T)';
  String get fitFinderSubtitle => hindi
      ? 'ज़रूरी माप डालें — कम से कम उतना बड़ा स्टॉक दिखेगा'
      : 'Enter minimum dimensions to match stock that fits';
  String get reqLengthLabel => hindi ? 'ज़रूरी लम्बाई' : 'Min Length';
  String get reqWidthLabel => hindi ? 'ज़रूरी चौड़ाई' : 'Min Width';
  String get reqThicknessLabel => hindi ? 'ज़रूरी मोटाई' : 'Min Thickness';
  String fitFilterBadge(String dims) => hindi ? 'फिट >= $dims' : 'Fit >= $dims';
  String get featOffcutTracking =>
      hindi ? 'बचे कट पीस (Offcut) ट्रैकिंग' : 'Leftover Offcut Tracking';
  String get featOffcutTrackingDesc => hindi
      ? 'Stock OUT के समय बचे हुए छोटे पीस या रेम्नेंट को अलग से सेव करें'
      : 'Save leftover cut pieces or remnants during Stock OUT';
  String get featFitFinder =>
      hindi ? 'L x W x T साइज फिट फाइंडर' : 'Dimension Fit Finder';
  String get featFitFinderDesc => hindi
      ? 'फ़िल्टर में ज़रूरी लम्बाई, चौड़ाई व मोटाई से सही मटेरियल खोजें'
      : 'Filter inventory by minimum required Length, Width & Thickness';
  String get featDrawingRef =>
      hindi ? 'ड्राइंग / जॉब रेफरेंस टैग' : 'Drawing & Job Ref Tag';
  String get featDrawingRefDesc => hindi
      ? 'स्टॉक एंट्री में वर्कशॉप ड्राइंग या जॉब कार्ड नंबर जोड़ें'
      : 'Attach workshop drawing or job card numbers on movements';
  String get workshopPresetBtn => hindi ? 'वर्कशॉप प्रीसेट' : 'Workshop Preset';
  String get generalPresetBtn =>
      hindi ? 'सामान्य स्टोर प्रीसेट' : 'General Store Preset';

  // Helpers
  String unitLabel(StockUnit unit, [String customLabel = '']) {
    if (unit == StockUnit.custom) {
      final clean = customLabel.trim();
      return clean.isEmpty ? (hindi ? 'यूनिट' : 'Unit') : clean;
    }
    if (!hindi) return unit.displayLabel(customLabel);
    return switch (unit) {
      StockUnit.pcs => 'पीस',
      StockUnit.inch => 'इंच',
      StockUnit.ft => 'फीट',
      StockUnit.mm => 'मिमी',
      StockUnit.cm => 'सेमी',
      StockUnit.m => 'मीटर',
      StockUnit.kg => 'किलो',
      StockUnit.g => 'ग्राम',
      StockUnit.liter => 'लीटर',
      StockUnit.ml => 'मिली',
      StockUnit.roll => 'रोल',
      StockUnit.box => 'बॉक्स',
      StockUnit.bundle => 'बंडल',
      StockUnit.sheet => 'शीट',
      StockUnit.custom => customLabel,
    };
  }

  String categoryName(MaterialCategory cat) =>
      hindi && cat.nameHi.trim().isNotEmpty ? cat.nameHi : cat.nameEn;

  String movementTypeLabel(MovementType type) => switch (type) {
    MovementType.opening => hindi ? 'ओपनिंग' : 'Opening',
    MovementType.inPurchase => hindi ? 'आवक (IN)' : 'Stock IN',
    MovementType.outIssue => hindi ? 'निकासी (OUT)' : 'Stock OUT',
    MovementType.returnIn => hindi ? 'वापसी (Return)' : 'Return IN',
    MovementType.transferOut => hindi ? 'ट्रांसफर बाहर' : 'Transfer Out',
    MovementType.transferIn => hindi ? 'ट्रांसफर अंदर' : 'Transfer In',
    MovementType.adjustment => hindi ? 'सुधार (Adjust)' : 'Adjust',
  };

  String stageLabel(MaterialStage stage) => switch (stage) {
    MaterialStage.fullRaw => hindi ? 'पूरा रॉ मटेरियल' : 'Full Raw',
    MaterialStage.offcut => hindi ? 'बचा कट पीस (Offcut)' : 'Offcut',
    MaterialStage.inProcess => hindi ? 'प्रोसेस में' : 'In Process',
    MaterialStage.finished => hindi ? 'तैयार माल' : 'Finished',
  };

  String partyRoleLabel(PartyRole role) => switch (role) {
    PartyRole.worker => hindi ? 'कारीगर / स्टाफ' : 'Worker',
    PartyRole.contractor => hindi ? 'ठेकेदार' : 'Contractor',
    PartyRole.supplier => hindi ? 'सप्लायर' : 'Supplier',
    PartyRole.customer => hindi ? 'ग्राहक' : 'Customer',
  };

  String partyEntryTypeLabel(PartyEntryType type) => switch (type) {
    PartyEntryType.materialIssued => hindi ? 'माल दिया' : 'Material Issued',
    PartyEntryType.materialReturned => hindi ? 'माल वापस' : 'Material Returned',
    PartyEntryType.purchaseIn => hindi ? 'खरीद बिल' : 'Purchase Bill',
    PartyEntryType.cashPaid => hindi ? 'पैसे दिए' : 'Cash Paid',
    PartyEntryType.cashReceived => hindi ? 'पैसे मिले' : 'Cash Received',
  };
}
