import SwiftUI
import UIKit
import Vision

/// App state + actions: meal log, daily goal, language, photo OCR (Vision), barcode lookup, undo.
/// Mirrors the Android CalorieCalcApp state holder.
final class AppModel: ObservableObject {
    @Published var settings: AppSettings
    @Published var entries: [LogEntry]
    @Published var selectedDate: String
    @Published var searchQuery: String = ""
    @Published var estimate: Estimate?
    @Published var pendingPhotoFile: String?
    @Published var notice: Notice?
    @Published var busy: Bool = false
    @Published var showCamera: Bool = false
    @Published var showGoalDialog: Bool = false
    @Published var showCustomDialog: Bool = false
    @Published var lastDeleted: LogEntry?

    private let db = FoodDatabase.shared
    private var undoTimer: DispatchWorkItem?

    init() {
        settings = Store.loadSettings()
        entries = Store.loadEntries()
        selectedDate = Logic.todayKey()
    }

    var todayKey: String { Logic.todayKey() }
    var foodCount: Int { db.items.count }

    var dayEntries: [LogEntry] {
        entries.filter { $0.dateKey == selectedDate }.sorted { $0.createdAt > $1.createdAt }
    }

    var dayTotals: Totals { Logic.totals(dayEntries) }

    func results() -> [FoodItem] { db.search(searchQuery, lang: settings.lang) }

    // MARK: Settings

    func setLang(_ lang: Lang) {
        settings.lang = lang
        Store.saveSettings(settings)
    }

    func setGoal(_ goal: Int) {
        settings.goal = Logic.clampGoal(goal)
        Store.saveSettings(settings)
    }

    // MARK: Day switcher

    func prevDay() { selectedDate = Logic.shiftKey(selectedDate, days: -1) }

    func nextDay() {
        if selectedDate < todayKey { selectedDate = Logic.shiftKey(selectedDate, days: 1) }
    }

    // MARK: Log mutations

    private func persistEntries() { Store.saveEntries(entries) }

    private func newID() -> String {
        "e\(Int(Date().timeIntervalSince1970 * 1000))-\(Int.random(in: 1000...9999))"
    }

    private func append(_ entry: LogEntry) {
        entries.append(entry)
        persistEntries()
    }

    func deleteEntry(_ e: LogEntry) {
        entries.removeAll { $0.id == e.id }
        persistEntries()
        lastDeleted = e
        undoTimer?.cancel()
        let task = DispatchWorkItem { [weak self] in
            self?.lastDeleted = nil
        }
        undoTimer = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: task)
    }

    func undoDelete() {
        undoTimer?.cancel()
        if let d = lastDeleted, !entries.contains(where: { $0.id == d.id }) {
            entries.append(d)
            persistEntries()
        }
        lastDeleted = nil
    }

    /// A DB pick: a photo that had no readable label/barcode rides along with the estimate.
    func pickFood(_ item: FoodItem) {
        let lang = settings.lang
        let attach = notice != nil ? pendingPhotoFile : nil
        estimate = Estimate(
            title: item.name(lang),
            serving: item.serving(lang),
            kcalLow: item.kcalLow,
            kcalMid: item.kcalMid,
            kcalHigh: item.kcalHigh,
            protein: item.protein,
            carbs: item.carbs,
            fat: item.fat,
            source: "db",
            photoFile: attach
        )
    }

    func addFromEstimate(title: String, mult: Double) {
        guard let est = estimate else { return }
        let s = Logic.scale(
            low: est.kcalLow, mid: est.kcalMid, high: est.kcalHigh,
            protein: est.protein, carbs: est.carbs, fat: est.fat, mult: mult
        )
        let entry = LogEntry(
            id: newID(),
            dateKey: selectedDate,
            title: title,
            serving: est.serving,
            mult: Logic.clampMult(mult),
            kcalLow: s.low,
            kcalMid: s.mid,
            kcalHigh: s.high,
            protein: s.protein,
            carbs: s.carbs,
            fat: s.fat,
            source: est.source,
            photoFile: est.photoFile,
            createdAt: Date().timeIntervalSince1970 * 1000
        )
        append(entry)
        estimate = nil
    }

    func addCustomFood(name: String, serving: String, kcal: Int, p: Double, c: Double, f: Double) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let entry = LogEntry(
            id: newID(),
            dateKey: selectedDate,
            title: String(trimmed.prefix(60)),
            serving: String(serving.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)),
            mult: 1.0,
            kcalLow: kcal,
            kcalMid: kcal,
            kcalHigh: kcal,
            protein: Logic.round1(min(max(p, 0), 500)),
            carbs: Logic.round1(min(max(c, 0), 500)),
            fat: Logic.round1(min(max(f, 0), 500)),
            source: "custom",
            photoFile: nil,
            createdAt: Date().timeIntervalSince1970 * 1000
        )
        append(entry)
        showCustomDialog = false
    }

    // MARK: Photo analysis — Vision text recognition on device (zero network, zero cost)

    func analyze(_ image: UIImage) {
        notice = nil
        busy = true
        let id = "p\(Int(Date().timeIntervalSince1970 * 1000))"
        DispatchQueue.global(qos: .userInitiated).async {
            let saved = PhotoStore.save(image, id: id)
            let text = AppModel.recognizeText(image)
            let parsed = OcrParser.parse(text)
            DispatchQueue.main.async {
                self.pendingPhotoFile = saved
                self.busy = false
                if let cal = parsed.calories {
                    self.estimate = Estimate(
                        title: "",
                        serving: parsed.serving ?? "",
                        kcalLow: cal,
                        kcalMid: cal,
                        kcalHigh: cal,
                        protein: parsed.protein ?? 0,
                        carbs: parsed.carbs ?? 0,
                        fat: parsed.fat ?? 0,
                        source: "label",
                        photoFile: saved
                    )
                } else if parsed.hasAnything || parsed.looksLikeLabel {
                    self.notice = .labelNoCalories
                } else {
                    self.notice = .photoNoMatch
                }
            }
        }
    }

    static func recognizeText(_ image: UIImage) -> String {
        guard let cg = image.cgImage else { return "" }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        if let supported = try? VNRecognizeTextRequest.supportedRecognitionLanguages(for: .accurate, revision: VNRecognizeTextRequestRevision3) {
            var desired = ["en-US"]
            if supported.contains("ko-KR") { desired.append("ko-KR") }
            request.recognitionLanguages = desired.filter { supported.contains($0) }
        }
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
        try? handler.perform([request])
        let observations = request.results ?? []
        return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    // MARK: Barcode — free Open Food Facts lookup

    func lookupBarcode(_ raw: String) {
        busy = true
        notice = .barcodeLookingUp
        OpenFoodFacts.fetch(barcode: raw) { [weak self] result in
            guard let self = self else { return }
            self.busy = false
            switch result {
            case .success(let p):
                if let p = p {
                    self.notice = nil
                    let brandInName = !p.brand.isEmpty && !p.name.lowercased().contains(p.brand.lowercased())
                    let combined = brandInName ? p.brand + " " + p.name : p.name
                    let title = String(combined.trimmingCharacters(in: .whitespaces).prefix(60))
                    self.estimate = Estimate(
                        title: title,
                        serving: p.serving,
                        kcalLow: p.kcalLow,
                        kcalMid: p.kcalMid,
                        kcalHigh: p.kcalHigh,
                        protein: p.protein,
                        carbs: p.carbs,
                        fat: p.fat,
                        source: "barcode",
                        photoFile: self.pendingPhotoFile
                    )
                } else {
                    self.notice = .barcodeNotFound
                }
            case .failure(_):
                self.notice = .barcodeOffline
            }
        }
    }
}
