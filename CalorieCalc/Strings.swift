import Foundation

/// Every visible label in the app, in the currently chosen in-app language (KO / EN).
/// Mirrors the Android res/values/strings.xml + res/values-ko/strings.xml word for word.
struct Strings {
    let lang: Lang
    var isKO: Bool { lang == .KO }
    private func t(_ en: String, _ ko: String) -> String { isKO ? ko : en }

    // App
    var appName: String { t("Calorie Calc", "칼로리 계산기") }
    var langKo: String { "KO" }
    var langEn: String { "EN" }
    var save: String { t("Save", "저장") }
    var cancel: String { t("Cancel", "취소") }
    var undo: String { t("Undo", "되돌리기") }

    // Hero
    var heroPre: String { t("Snap it.", "찍고,") }
    var heroAccent: String { t("Count it.", "세세요.") }
    var heroSub: String {
        t("Take a picture of your food and get its potential calories per serving — as an honest range, with the reasoning shown.",
          "음식 사진을 찍으면 1인분 칼로리를 정직한 범위로 알려드립니다. 영양성분표가 함께 찍혀도 좋습니다.")
    }

    // Daily goal
    var goalTitle: String { t("Daily goal", "하루 목표") }
    func goalLeft(_ n: String) -> String { t("\(n) kcal left", "\(n) kcal 남음") }
    func goalOver(_ n: String) -> String { t("\(n) kcal over", "\(n) kcal 초과") }
    var goalReached: String { t("Goal reached", "목표 달성") }
    var goalEditHint: String { t("Edit goal", "목표 수정") }
    var goalDialogTitle: String { t("Daily calorie goal", "하루 칼로리 목표") }
    var goalInvalid: String { t("Enter a number between 800 and 6,000", "800 ~ 6,000 사이 숫자를 입력하세요") }
    var goalQuickLabel: String { t("Quick pick", "빠른 선택") }
    var kcalUnit: String { "kcal" }
    var macroProtein: String { t("Protein", "단백질") }
    var macroCarbs: String { t("Carbs", "탄수화물") }
    var macroFat: String { t("Fat", "지방") }
    var macroShortP: String { t("P", "단") }
    var macroShortC: String { t("C", "탄") }
    var macroShortF: String { t("F", "지") }

    // Photo
    var photoCardTitle: String { t("One plate, one photo", "한 접시, 한 장의 사진") }
    var photoCardBody: String {
        t("Fill the frame with the serving you’ll eat. A nutrition label in shot works too — its per-serving calories get used directly.",
          "먹을 양만 프레임에 담아주세요. 영양성분표가 함께 찍히면 1인분 칼로리를 그대로 사용합니다.")
    }
    var takePhoto: String { t("Take a photo", "사진 찍기") }
    var upload: String { t("Upload", "업로드") }
    var processing: String { t("Reading photo…", "사진 읽는 중…") }
    var barcodeLookingUp: String { t("Looking up barcode…", "바코드 조회 중…") }
    var labelNoCalories: String {
        t("Couldn’t read a calorie number from this label. Try again closer, or search the food below.",
          "라벨에서 칼로리 숫자를 읽지 못했습니다. 더 가까이 다시 찍거나 아래에서 음식을 검색하세요.")
    }
    var photoNoMatch: String {
        t("Couldn’t find a barcode or label in this photo. Search the food below for an estimate.",
          "이 사진에서 바코드나 영양성분표를 찾지 못했습니다. 아래에서 음식을 검색해 추정해 보세요.")
    }
    var barcodeNotFound: String {
        t("Barcode not found in the free Open Food Facts database. Search below or add it as a custom food.",
          "무료 Open Food Facts 데이터베이스에 없는 바코드입니다. 아래에서 검색하거나 직접 입력해 추가하세요.")
    }
    var barcodeOffline: String {
        t("Couldn’t reach Open Food Facts. Check your connection or search below.",
          "Open Food Facts에 연결하지 못했습니다. 연결을 확인하거나 아래에서 검색하세요.")
    }
    var labelFound: String { t("Nutrition label read", "영양성분표를 읽었습니다") }
    var lensButton: String { t("Check with Google Lens", "Google Lens로 확인하기") }
    var lensNote: String {
        t("Optional second opinion. Nothing leaves your phone until you open Google Lens yourself.",
          "선택적 2차 확인입니다. 직접 Google Lens를 열기 전까지 어떤 것도 휴대폰을 떠나지 않습니다.")
    }
    var disclaimer: String { t("Estimates only — not medical or nutrition advice.", "참고용 추정치입니다 — 의학적·영양 조언이 아닙니다.") }

    // Search
    var searchTitle: String { t("No photo? Type the food.", "사진이 없나요? 음식을 입력하세요.") }
    var searchPlaceholder: String { t("e.g. chicken burrito", "예: bibimbap, 치즈버거") }
    func searchMeta(_ count: Int) -> String { t("\(count) foods · English & Korean — works offline", "\(count)개 음식 · 한국어 & English — 오프라인 검색") }
    var searchEmpty: String { t("No match. Add it as a custom food below.", "검색 결과가 없습니다. 아래에서 직접 입력해 추가하세요.") }
    var addCustom: String { t("Add a custom food", "직접 입력해 추가") }

    // Portion sheet
    var portionTitle: String { t("How much?", "얼마나 먹나요?") }
    var portionServing: String { t("Serving", "1회 제공량") }
    var portionCustom: String { t("Custom ×", "직접 입력 ×") }
    var addToLog: String { t("Add to log", "기록에 추가") }
    var foodName: String { t("Food name", "음식 이름") }
    var foodNameHint: String { t("e.g. Mom’s kimchi jjigae", "예: 엄마표 김치찌개") }
    var customCalories: String { t("Calories (kcal)", "칼로리 (kcal)") }
    var customServing: String { t("Serving (optional)", "1회 제공량 (선택)") }
    var customMacroHint: String { t("Optional — protein / carbs / fat (g)", "선택 — 단백질 / 탄수화물 / 지방 (g)") }
    var customInvalid: String { t("Enter a food name and calories.", "음식 이름과 칼로리를 입력하세요.") }

    // Log
    var logTitle: String { t("Your log", "식단 기록") }
    var logEmpty: String { t("Nothing logged yet. Snap a photo or search a food to start.", "아직 기록이 없습니다. 사진을 찍거나 음식을 검색해 시작하세요.") }
    var today: String { t("Today", "오늘") }
    var yesterday: String { t("Yesterday", "어제") }
    var deleted: String { t("Removed", "삭제됨") }
    var deleteContentDesc: String { t("Delete entry", "기록 삭제") }
    var prevDay: String { t("Previous day", "이전 날") }
    var nextDay: String { t("Next day", "다음 날") }
    var sourceDb: String { t("Food database", "음식 데이터베이스") }
    var sourceLabel: String { t("Nutrition label", "영양성분표") }
    var sourceBarcode: String { "Open Food Facts" }
    var sourceCustom: String { t("Custom food", "직접 입력") }
    func range(_ low: Int, _ high: Int) -> String { "\(low)–\(high) kcal" }
    func portionX(_ m: String) -> String { "×\(m)" }

    // Camera
    var camTitle: String { t("Scan barcode or label", "바코드 · 라벨 스캔") }
    var camHint: String { t("Point at a barcode or a Nutrition Facts label, then tap the shutter.", "바코드나 영양성분표에 비추고 셔터를 누르세요.") }
    var camReading: String { t("Reading…", "읽는 중…") }
    var camDeniedTitle: String { t("Camera access needed", "카메라 권한 필요") }
    var camDeniedBody: String {
        t("Allow camera access in Settings to scan barcodes and labels — or go back and upload a photo instead.",
          "바코드와 라벨을 스캔하려면 설정에서 카메라 권한을 허용하세요. 또는 뒤로 가서 사진을 업로드하세요.")
    }
    var camOpenSettings: String { t("Open Settings", "설정 열기") }
    var camBack: String { t("Back", "뒤로") }

    func sourceLabelFor(_ source: String) -> String {
        switch source {
        case "label": return sourceLabel
        case "barcode": return sourceBarcode
        case "custom": return sourceCustom
        default: return sourceDb
        }
    }
}
