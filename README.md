# Calorie Calc (칼로리 계산기) — iOS (SwiftUI)

Native SwiftUI port of Calorie Calc — same look, same features, same math as the Android app (`caloriecalc-repo/`). **Snap it. Count it.**

**Bundle ID:** `com.hosungna.caloriecalc` · **Version:** 1.0.0 (build 1) · **iOS 16.0+** · **iPhone only (portrait)** · **Team `LK6D22CWRJ`** · Swift 5.0, Google Mobile Ads Swift Package `13.13.0+`, system frameworks only otherwise (AVFoundation, Vision, PhotosUI, AppTrackingTransparency) — **no API keys, $0/month**.

## Features (mirrors Android 1:1)

- **Photo → calories**: `PhotosPicker` upload or in-app camera (`CameraView.swift`, AVFoundation). The shutter captures a frame; **Vision** `VNRecognizeTextRequest` (on device, `en-US` + `ko-KR` when supported) reads the Nutrition Facts / 영양정보 label → `OcrParser.parse()` → portion sheet pre-filled with per-serving kcal + macros.
- **Barcode scan**: `AVCaptureMetadataOutput` (.ean13, .ean8, .upca, .upce, .code128) → free **Open Food Facts** lookup (`OpenFoodFacts.swift`, URLSession, only the barcode number leaves the phone).
- **Offline food search**: bundled `CalorieCalc/foods.json` — the same **334** curated US + Korean foods as Android — instant EN/KO search over names + aliases (`FoodDatabase.swift`). "Add a custom food" sheet for manual entry.
- **Daily goal + progress + macros + log**: default 2,000 kcal (GoalSheet: number pad + quick 1,500/1,800/2,000/2,200/2,500 chips, 800–6,000), progress bar, kcal left / over, P/C/F gram boxes, meal log with photo thumbnails, delete + 6-second Undo bar, date switcher (‹ Today · Dec 30 ›) for per-day history.
- **Portion chips**: ½× · 1× · 1.5× · 2× + custom multiplier (decimal pad, clamped 0.25–10×) with live kcal range & macros in the bottom sheet.
- **EN | KO instant toggle**: in-app `Lang` switch backed by `Strings.swift` (same 73 labels / wording as Android `values/strings.xml` + `values-ko/strings.xml`).
- **Check with Google Lens**: outlined button with the exact note *"Optional second opinion. Nothing leaves your phone until you open Google Lens yourself."* With a photo → `UIActivityViewController` share sheet (user picks Lens); without → opens `https://lens.google.com/`.
- **Persistence**: `UserDefaults` JSON (`caloriecalc_settings_v1`, `caloriecalc_entries_v1`); photos in `Documents/photos/` (private, never uploaded).
- **Theme**: warm editorial palette (`Theme.swift`: cream `#FBF7F2`, sand `#F3ECE3`, brick `#B93822`, espresso `#1F1A17`, stone `#6E655E`, matching dark mode following the system).
- **Disclaimer**: *"Estimates only — not medical or nutrition advice."*

## Files

```
caloriecalc-ios-repo/
  project.yml                      → XcodeGen spec (bundle id com.hosungna.caloriecalc, iOS 16.0, Team LK6D22CWRJ, GoogleMobileAds SPM)
  CalorieCalc.xcodeproj/           → committed generated project (project.pbxproj + shared scheme CalorieCalc)
  codemagic.yaml                   → ios-release (→ TestFlight) + ios-simulator-build (compile check)
  LICENSE (proprietary © 2026 Hosung Na), .gitignore, README.md
  CalorieCalc/
    CalorieCalcApp.swift           → @main; starts AdsManager (ATT → MobileAds.shared.start())
    AppModel.swift                 → ObservableObject state + actions (log, goal, lang, Vision OCR, barcode lookup, undo)
    Models.swift                   → FoodItem, LogEntry (Codable, same field names as Android JSON), ParsedLabel, Estimate, Notice, Totals, AppSettings
    Logic.swift                    → scale/totals/progress/clamp, date keys & labels, number formatting + Store (UserDefaults JSON)
    FoodDatabase.swift             → foods.json loader + EN/KO search (exact > prefix > contains > all tokens)
    OcrParser.swift                → NSRegularExpression mirror of OcrParser.kt (same patterns/order/validation)
    OpenFoodFacts.swift            → OFF v2 product fetch + parse (Result<OFFProduct?, Error>)
    PhotoStore.swift               → Documents/photos JPEG store (downscale 768 px), thumbnails
    Ads.swift                      → AdMob TEST ids (REPLACE_WITH_REAL_ADMOB_ID) + ATT + BannerAdContainer
    Strings.swift                  → every label in EN/KO (struct Strings)
    Theme.swift                    → Palette.light / Palette.dark + Color(hex:)
    ContentView.swift              → Home (hero, goal card, photo card, Lens, search, log, undo bar), EstimateSheet, GoalSheet, CustomFoodSheet, ShareSheet
    CameraView.swift               → ScannerViewController (AVCaptureSession + metadata + photo output) + CameraScreen (SwiftUI)
    Info.plist                     → display name "Calorie Calc", GADApplicationIdentifier (live), NSCameraUsageDescription, NSPhotoLibraryUsageDescription, NSUserTrackingUsageDescription, 50 SKAdNetworkItems
    foods.json                     → 334-item offline food DB (copied from Android assets)
    Assets.xcassets/AppIcon.appiconset/AppIcon.png   → 1024×1024, no alpha
```

## AdMob — live IDs (`hosungna.cpa@gmail.com` / publisher `pub-2947983745736162`)

- `Ads.swift`: `AdMobIDs.appID = "ca-app-pub-2947983745736162~9657713065"` (AdMob app "Snap & Count: Calorie Calc iOS") and `AdMobIDs.bannerUnitID = "ca-app-pub-2947983745736162/5928698531"` ("Calorie Calc iOS Banner").
- `Info.plist`: `GADApplicationIdentifier = ca-app-pub-2947983745736162~9657713065` (same as `AdMobIDs.appID`), ATT prompt + 50 SKAdNetwork items kept.

## Build / CI

- `project.yml` is an XcodeGen spec; the generated `CalorieCalc.xcodeproj` is committed (same approach as `golfbbopgi-ios-repo`).
- Codemagic: `ios-simulator-build` (compile check, no signing) and `ios-release` (uses the `pickle-golfhandicap-ci` App Store Connect integration + `xcode-project` signing; `APP_STORE_APPLE_ID` is a placeholder `REPLACE_WITH_REAL_ASC_APP_ID` until the App Store Connect app record for `com.hosungna.caloriecalc` exists).

## Validation done locally (2026-12-30)

- All 13 Swift files parse with **tree-sitter-swift: 0 syntax errors** (checked by `caloriecalc-repo/tools/logic_test.py` section 6b).
- `project.pbxproj` structure check: braces/parens balanced, every referenced object ID is defined (49 objects).
- No Swift compiler is available in this Linux workspace, so the Xcode build itself is first exercised by Codemagic `ios-simulator-build`.
- The OCR parser, portion math and food DB in Swift are line-for-line mirrors of the Kotlin/Python versions verified by `caloriecalc-repo/tools/logic_test.py` (309 passed).
