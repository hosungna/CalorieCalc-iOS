import Foundation

/// Parses on-device Vision OCR text of a Nutrition Facts / 영양정보 label into calories and macros.
/// Mirrored 1:1 from Android OcrParser.kt and tools/logic_test.py (same regexes, same order).
///
/// Rules:
///  - "Calories from Fat 110" is ignored; the real "Calories 250" line wins.
///  - Macros prefer "Total Fat / Total Carbohydrate / 단백질 ..." lines; the bare "Fat 9 g" /
///    "지방 9 g" fallback is anchored to the start of a line so "Saturated Fat" / "포화지방" never match.
///  - Values outside plausible ranges are rejected (kcal 0–5000, macros 0–300/500 g).
enum OcrParser {
    private static let num = "(\\d+(?:\\.\\d+)?)"

    private static let commaGrouping = try! NSRegularExpression(pattern: "(?<=\\d),(?=\\d{3})")
    private static let caloriesFromFat = try! NSRegularExpression(pattern: "calories\\s*from\\s*fat", options: [.caseInsensitive])
    private static let caloriesFirstNumber = try! NSRegularExpression(pattern: "calories\\s*[:\\-]?\\s*\\d", options: [.caseInsensitive])

    private static let energyPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: "\\bcalories\\b(?!\\s*from)[^0-9\\n]{0,16}(\\d{1,4})", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "(?:칼로리|열량)\\s*[:\\-]?\\s*(\\d{1,4})", options: []),
        try! NSRegularExpression(pattern: "\\benergy\\b[^0-9\\n]{0,16}(\\d{1,4})", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "(\\d{1,4})\\s*kcal\\b", options: [.caseInsensitive])
    ]

    private static let fatPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: "\\btotal\\s+fat\\b\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g\\b", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "총\\s*지방\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g", options: []),
        try! NSRegularExpression(pattern: "(?:^|[^가-힣a-zA-Z0-9])지방\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g", options: []),
        try! NSRegularExpression(pattern: "^[^a-z0-9]*fat\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g\\b", options: [.caseInsensitive])
    ]

    private static let carbPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: "\\btotal\\s+carbohydrates?\\b\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g\\b", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "탄수화물\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g", options: []),
        try! NSRegularExpression(pattern: "^[^a-z0-9]*carbohydrates?\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g\\b", options: [.caseInsensitive])
    ]

    private static let proteinPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: "\\bprotein\\b\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g\\b", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "단백질\\s*[:\\-]?\\s*" + OcrParser.num + "\\s*g", options: [])
    ]

    private static let servingPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: "serving\\s*size\\s*[:\\-]?\\s*(.{1,40})", options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: "1회\\s*제공량\\s*[:\\-]?\\s*(.{1,40})", options: []),
        try! NSRegularExpression(pattern: "총\\s*내용량\\s*[:\\-]?\\s*(.{1,40})", options: [])
    ]

    private static func hasMatch(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s)) != nil
    }

    private static func firstGroup(_ re: NSRegularExpression, _ s: String) -> String? {
        guard let m = re.firstMatch(in: s, options: [], range: NSRange(s.startIndex..., in: s)),
              m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: s) else { return nil }
        return String(s[r])
    }

    private static func parseCalories(_ lines: [String]) -> Int? {
        for line in lines {
            if hasMatch(caloriesFromFat, line) && !hasMatch(caloriesFirstNumber, line) { continue }
            for p in energyPatterns {
                guard let g = firstGroup(p, line), let v = Int(g) else { continue }
                if v >= 0 && v <= 5000 { return v }
            }
        }
        return nil
    }

    private static func parseMacro(_ lines: [String], _ patterns: [NSRegularExpression], _ maxValue: Double) -> Double? {
        for p in patterns {
            for line in lines {
                guard let g = firstGroup(p, line), let v = Double(g) else { continue }
                if v >= 0.0 && v <= maxValue { return Logic.round1(v) }
            }
        }
        return nil
    }

    private static func parseServing(_ lines: [String]) -> String? {
        for p in servingPatterns {
            for line in lines {
                guard let g = firstGroup(p, line) else { continue }
                let trimmed = g.trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: ".·- "))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return String(trimmed.prefix(40)) }
            }
        }
        return nil
    }

    static func parse(_ raw: String) -> ParsedLabel {
        let ns = raw as NSString
        let text = commaGrouping.stringByReplacingMatches(in: raw, options: [], range: NSRange(location: 0, length: ns.length), withTemplate: "")
        let lines = text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let calories = parseCalories(lines)
        let fat = parseMacro(lines, fatPatterns, 300.0)
        let carbs = parseMacro(lines, carbPatterns, 500.0)
        let protein = parseMacro(lines, proteinPatterns, 300.0)
        let serving = parseServing(lines)
        let lower = raw.lowercased()
        let looksLikeLabel = ["nutrition", "calories", "영양", "칼로리", "열량"].contains { lower.contains($0) }
        return ParsedLabel(calories: calories, fat: fat, carbs: carbs, protein: protein, serving: serving, looksLikeLabel: looksLikeLabel)
    }
}
