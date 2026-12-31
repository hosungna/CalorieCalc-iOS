import Foundation

/// Pure calorie / portion / date / persistence logic. Mirrors the Android Logic.kt and
/// tools/logic_test.py 1:1 — keep the three in sync.
enum Logic {
    static let portionChips: [Double] = [0.5, 1.0, 1.5, 2.0]
    static let minMult = 0.25
    static let maxMult = 10.0

    static func round1(_ x: Double) -> Double { (x * 10).rounded() / 10 }

    static func clampMult(_ m: Double) -> Double {
        min(max((m * 100).rounded() / 100, minMult), maxMult)
    }

    /// Portion math: scales the kcal range and macros by `mult` (half-away-from-zero rounding).
    static func scale(low: Int, mid: Int, high: Int, protein: Double, carbs: Double, fat: Double, mult: Double) -> Scaled {
        let m = clampMult(mult)
        return Scaled(
            low: Int((Double(low) * m).rounded()),
            mid: Int((Double(mid) * m).rounded()),
            high: Int((Double(high) * m).rounded()),
            protein: round1(protein * m),
            carbs: round1(carbs * m),
            fat: round1(fat * m)
        )
    }

    static func totals(_ entries: [LogEntry]) -> Totals {
        Totals(
            low: entries.reduce(0) { $0 + $1.kcalLow },
            mid: entries.reduce(0) { $0 + $1.kcalMid },
            high: entries.reduce(0) { $0 + $1.kcalHigh },
            protein: round1(entries.reduce(0.0) { $0 + $1.protein }),
            carbs: round1(entries.reduce(0.0) { $0 + $1.carbs }),
            fat: round1(entries.reduce(0.0) { $0 + $1.fat })
        )
    }

    static func progress(mid: Int, goal: Int) -> Double {
        if goal <= 0 { return 0 }
        return min(max(Double(mid) / Double(goal), 0), 1)
    }

    static func remaining(mid: Int, goal: Int) -> Int { goal - mid }

    static func clampGoal(_ goal: Int) -> Int { min(max(goal, AppSettings.minGoal), AppSettings.maxGoal) }

    // ── Dates ──────────────────────────────────────────────────────────────
    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f
    }()

    private static let gregorian: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }()

    static func dateKey(_ date: Date = Date()) -> String { keyFormatter.string(from: date) }

    static func todayKey() -> String { dateKey() }

    static func shiftKey(_ key: String, days: Int) -> String {
        guard let d = keyFormatter.date(from: key) else { return key }
        let next = gregorian.date(byAdding: .day, value: days, to: d) ?? d
        return keyFormatter.string(from: next)
    }

    static func formatMonthDay(_ key: String, lang: Lang) -> String {
        guard let d = keyFormatter.date(from: key) else { return key }
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .KO ? "ko_KR" : "en_US")
        f.dateFormat = lang == .KO ? "M월 d일 EEE" : "EEE, MMM d"
        return f.string(from: d)
    }

    static func formatNumber(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US")
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    static func fmtGrams(_ g: Double) -> String {
        if abs(g - g.rounded()) < 0.05 { return String(Int(g.rounded())) }
        return String(format: "%.1f", g)
    }

    static func fmtMult(_ m: Double) -> String {
        if abs(m - m.rounded()) < 0.005 { return String(Int(m.rounded())) }
        var s = String(format: "%.2f", m)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    static func chipLabel(_ c: Double) -> String {
        switch c {
        case 0.5: return "½×"
        case 1.0: return "1×"
        case 1.5: return "1.5×"
        case 2.0: return "2×"
        default: return "×" + fmtMult(c)
        }
    }
}

/// UserDefaults JSON persistence (settings + meal log), surviving launches.
enum Store {
    private static let settingsKey = "caloriecalc_settings_v1"
    private static let entriesKey = "caloriecalc_entries_v1"

    static func loadSettings() -> AppSettings {
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let s = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return AppSettings(goal: Logic.clampGoal(s.goal), lang: s.lang)
        }
        let sys = Locale.preferredLanguages.first ?? "en"
        return AppSettings(goal: AppSettings.defaultGoal, lang: sys.hasPrefix("ko") ? .KO : .EN)
    }

    static func saveSettings(_ s: AppSettings) {
        if let data = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    static func loadEntries() -> [LogEntry] {
        if let data = UserDefaults.standard.data(forKey: entriesKey),
           let list = try? JSONDecoder().decode([LogEntry].self, from: data) {
            return list
        }
        return []
    }

    static func saveEntries(_ list: [LogEntry]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: entriesKey)
        }
    }
}
