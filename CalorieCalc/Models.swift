import Foundation

enum Lang: String, Codable {
    case EN
    case KO
}

/// One bundled food from foods.json (curated US + Korean everyday foods).
struct FoodItem: Identifiable, Decodable, Equatable {
    let id: String
    let en: String
    let ko: String
    let aliases: [String]
    let servingEn: String
    let servingKo: String
    let kcalLow: Int
    let kcalMid: Int
    let kcalHigh: Int
    let protein: Double
    let carbs: Double
    let fat: Double
    let cat: String

    func name(_ lang: Lang) -> String { lang == .KO ? ko : en }
    func serving(_ lang: Lang) -> String { lang == .KO ? servingKo : servingEn }
}

struct FoodFile: Decodable {
    let version: Int
    let items: [FoodItem]
}

/// One logged food for one day. Nutrition is stored already scaled by `mult`.
/// Field names match the Android org.json LogEntry shape.
struct LogEntry: Codable, Identifiable, Equatable {
    var id: String
    var dateKey: String
    var title: String
    var serving: String
    var mult: Double
    var kcalLow: Int
    var kcalMid: Int
    var kcalHigh: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var source: String
    var photoFile: String?
    var createdAt: Double
}

/// What a Vision on-device OCR pass of a Nutrition Facts / 영양정보 label produced.
struct ParsedLabel: Equatable {
    var calories: Int?
    var fat: Double?
    var carbs: Double?
    var protein: Double?
    var serving: String?
    var looksLikeLabel: Bool = false
    var hasAnything: Bool { calories != nil || fat != nil || carbs != nil || protein != nil }
}

/// A pending estimate shown in the portion sheet before it is added to the log.
struct Estimate: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var serving: String
    var kcalLow: Int
    var kcalMid: Int
    var kcalHigh: Int
    var protein: Double
    var carbs: Double
    var fat: Double
    var source: String
    var photoFile: String?
}

/// Status message under the photo card.
enum Notice: Equatable {
    case labelNoCalories
    case photoNoMatch
    case barcodeNotFound
    case barcodeOffline
    case barcodeLookingUp

    func text(_ s: Strings) -> String {
        switch self {
        case .labelNoCalories: return s.labelNoCalories
        case .photoNoMatch: return s.photoNoMatch
        case .barcodeNotFound: return s.barcodeNotFound
        case .barcodeOffline: return s.barcodeOffline
        case .barcodeLookingUp: return s.barcodeLookingUp
        }
    }
}

struct Totals: Equatable {
    var low: Int
    var mid: Int
    var high: Int
    var protein: Double
    var carbs: Double
    var fat: Double
}

struct Scaled: Equatable {
    var low: Int
    var mid: Int
    var high: Int
    var protein: Double
    var carbs: Double
    var fat: Double
}

struct AppSettings: Codable, Equatable {
    var goal: Int = AppSettings.defaultGoal
    var lang: Lang = .EN

    static let defaultGoal = 2000
    static let minGoal = 800
    static let maxGoal = 6000
    static let quickGoals = [1500, 1800, 2000, 2200, 2500]
}
