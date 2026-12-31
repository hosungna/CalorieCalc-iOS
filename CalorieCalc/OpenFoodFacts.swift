import Foundation

struct OFFProduct {
    let name: String
    let brand: String
    let serving: String
    let kcalLow: Int
    let kcalMid: Int
    let kcalHigh: Int
    let protein: Double
    let carbs: Double
    let fat: Double
}

/// Free barcode lookup via Open Food Facts (world.openfoodfacts.org) — no API key, no cost.
/// `Result.success(nil)` = barcode not in the database; `.failure` = the network call failed.
enum OpenFoodFacts {
    static func fetch(barcode: String, completion: @escaping (Result<OFFProduct?, Error>) -> Void) {
        let clean = barcode.filter { $0.isNumber }
        guard clean.count >= 6,
              let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(clean).json?fields=product_name,product_name_en,brands,serving_size,serving_quantity,nutriments") else {
            DispatchQueue.main.async { completion(.success(nil)) }
            return
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        req.setValue("CalorieCalc/1.0 (iOS; com.hosungna.caloriecalc)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { data, response, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data else {
                DispatchQueue.main.async { completion(.failure(URLError(.badServerResponse))) }
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                DispatchQueue.main.async { completion(.failure(URLError(.badServerResponse))) }
                return
            }
            let product = parse(data: data, barcode: clean)
            DispatchQueue.main.async { completion(.success(product)) }
        }.resume()
    }

    static func round5(_ x: Double) -> Int { Int((x / 5).rounded()) * 5 }

    static func parse(data: Data, barcode: String) -> OFFProduct? {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              let root = obj as? [String: Any] else { return nil }
        let status: Int
        if let s = root["status"] as? Int {
            status = s
        } else if let n = root["status"] as? NSNumber {
            status = n.intValue
        } else {
            status = 0
        }
        guard status == 1, let p = root["product"] as? [String: Any] else { return nil }
        let n = p["nutriments"] as? [String: Any] ?? [:]

        func str(_ key: String) -> String {
            (p[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func num(_ dict: [String: Any], _ key: String) -> Double? {
            if let v = dict[key] as? NSNumber { return v.doubleValue }
            if let s = dict[key] as? String { return Double(s) }
            return nil
        }

        let rawName = str("product_name").isEmpty ? str("product_name_en") : str("product_name")
        let name = String((rawName.isEmpty ? "Barcode \(barcode)" : rawName).prefix(60))
        let brand = String(str("brands").prefix(40))
        let servingSize = String(str("serving_size").prefix(40))

        var servingQty = num(p, "serving_quantity") ?? num(n, "serving_quantity")
        if let q = servingQty, q <= 0 { servingQty = nil }
        let factor = servingQty.map { $0 / 100.0 } ?? 1.0

        var kcal: Double?
        if let ks = num(n, "energy-kcal_serving") {
            kcal = ks
        } else if let k100 = num(n, "energy-kcal_100g") {
            kcal = k100 * factor
        }
        guard let kcalRaw = kcal else { return nil }
        let kcalInt = Int(kcalRaw.rounded())
        if kcalInt <= 0 || kcalInt > 5000 { return nil }

        func macro(_ servingKey: String, _ hundredKey: String) -> Double {
            if let s = num(n, servingKey) { return Logic.round1(min(max(s, 0), 500)) }
            if let h = num(n, hundredKey) { return Logic.round1(min(max(h * factor, 0), 500)) }
            return 0
        }

        var serving = servingSize
        if serving.isEmpty {
            if let q = servingQty {
                serving = q == q.rounded() ? "\(Int(q)) g" : "\(q) g"
            } else {
                serving = "100 g"
            }
        }

        return OFFProduct(
            name: name,
            brand: brand,
            serving: serving,
            kcalLow: round5(kcalRaw * 0.90),
            kcalMid: kcalInt,
            kcalHigh: round5(kcalRaw * 1.12),
            protein: macro("proteins_serving", "proteins_100g"),
            carbs: macro("carbohydrates_serving", "carbohydrates_100g"),
            fat: macro("fat_serving", "fat_100g")
        )
    }
}
