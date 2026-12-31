import Foundation

/// Bundled offline food database (foods.json) + instant EN/KO search — mirrors FoodRepository.kt.
final class FoodDatabase {
    static let shared = FoodDatabase()
    let items: [FoodItem]

    private init() {
        var loaded: [FoodItem] = []
        if let url = Bundle.main.url(forResource: "foods", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(FoodFile.self, from: data) {
            loaded = file.items
        }
        items = loaded
    }

    /// Exact > starts-with > contains > all-tokens; shorter current-language names break ties.
    func search(_ query: String, lang: Lang, limit: Int = 40) -> [FoodItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        let tokens = q.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var scored: [(item: FoodItem, score: Int)] = []
        for item in items {
            var names = [item.en.lowercased(), item.ko.lowercased()]
            names.append(contentsOf: item.aliases.map { $0.lowercased() })
            var best = 0
            for n in names {
                if n == q {
                    best = max(best, 100)
                } else if n.hasPrefix(q) {
                    best = max(best, 85)
                } else if n.contains(q) {
                    best = max(best, 70)
                }
            }
            if best == 0 && tokens.count > 1 {
                let hay = names.joined(separator: " ")
                if tokens.allSatisfy({ hay.contains($0) }) { best = 50 }
            }
            if best > 0 { scored.append((item, best)) }
        }
        let sorted = scored.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            let an = a.item.name(lang)
            let bn = b.item.name(lang)
            if an.count != bn.count { return an.count < bn.count }
            return an < bn
        }
        return Array(sorted.prefix(limit)).map { $0.item }
    }
}
