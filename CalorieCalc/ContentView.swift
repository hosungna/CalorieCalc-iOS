import SwiftUI
import UIKit
import PhotosUI

// MARK: - Share sheet (Google Lens handoff / system share)

struct ShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Root

struct ContentView: View {
    @StateObject private var model = AppModel()
    @Environment(\.colorScheme) private var colorScheme
    @State private var pickerItem: PhotosPickerItem?
    @State private var shareItem: ShareItem?

    private var pal: Palette { colorScheme == .dark ? .dark : .light }
    private var s: Strings { Strings(lang: model.settings.lang) }

    var body: some View {
        ZStack {
            pal.bg.ignoresSafeArea()
            if model.showCamera {
                CameraScreen(
                    s: s,
                    onClose: { model.showCamera = false },
                    onBarcode: { code in
                        model.showCamera = false
                        model.lookupBarcode(code)
                    },
                    onPhoto: { image in
                        model.showCamera = false
                        model.analyze(image)
                    }
                )
            } else {
                home
            }
        }
        .sheet(item: $model.estimate) { est in
            EstimateSheet(estimate: est, pal: pal, s: s) { title, mult in
                model.addFromEstimate(title: title, mult: mult)
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(activityItems: item.items)
        }
        .onChange(of: pickerItem) { item in
            guard let item = item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await MainActor.run { model.analyze(image) }
                } else {
                    await MainActor.run { model.notice = .photoNoMatch }
                }
                await MainActor.run { pickerItem = nil }
            }
        }
    }

    // MARK: Home scroll

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topBar

                // Hero
                HStack(spacing: 0) {
                    Text(s.heroPre)
                        .font(.system(size: 32, weight: .regular, design: .serif))
                        .foregroundColor(pal.ink)
                    Text(s.heroAccent)
                        .font(.system(size: 32, weight: .regular, design: .serif))
                        .foregroundColor(pal.primary)
                }
                .padding(.top, 10)
                Text(s.heroSub)
                    .font(.system(size: 14))
                    .foregroundColor(pal.muted)
                    .lineSpacing(4)
                    .padding(.top, 6)
                    .padding(.bottom, 16)

                GoalCardView(model: model, pal: pal, s: s)
                    .padding(.bottom, 16)

                photoCard
                    .padding(.bottom, 14)

                // Optional second opinion — exact privacy wording
                Button(action: openLens) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14, weight: .semibold))
                        Text(s.lensButton)
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(pal.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(pal.card)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(pal.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Text(s.lensNote)
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)

                Divider().background(pal.border).padding(.vertical, 18)

                // Search
                Text(s.searchTitle)
                    .font(.system(size: 21, weight: .regular, design: .serif))
                    .foregroundColor(pal.ink)
                    .padding(.bottom, 10)
                searchField
                Text(s.searchMeta(model.foodCount))
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)
                    .padding(.top, 6)

                if !model.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let results = model.results()
                    if results.isEmpty {
                        Text(s.searchEmpty)
                            .font(.system(size: 13))
                            .foregroundColor(pal.muted)
                            .padding(.vertical, 10)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(results) { item in
                                FoodRow(item: item, lang: model.settings.lang, pal: pal, s: s) {
                                    model.pickFood(item)
                                }
                                Divider().background(pal.border.opacity(0.6))
                            }
                        }
                        .padding(.top, 4)
                    }
                }

                addCustomButton.padding(.top, 8)

                Divider().background(pal.border).padding(.vertical, 18)

                // Log with date switcher
                LogHeaderView(model: model, pal: pal, s: s)
                if model.dayEntries.isEmpty {
                    Text(s.logEmpty)
                        .font(.system(size: 13))
                        .foregroundColor(pal.muted)
                        .lineSpacing(3)
                        .padding(.vertical, 10)
                } else {
                    VStack(spacing: 0) {
                        ForEach(model.dayEntries) { entry in
                            LogRow(entry: entry, pal: pal, s: s) {
                                model.deleteEntry(entry)
                            }
                            Divider().background(pal.border.opacity(0.6))
                        }
                    }
                    .padding(.top, 4)
                }

                Text(s.disclaimer)
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
                    .padding(.bottom, 26)
            }
            .padding(.horizontal, 20)
        }
        .background(pal.bg)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if model.lastDeleted != nil {
                    UndoBar(s: s, pal: pal) { model.undoDelete() }
                }
                BannerAdContainer(adUnitID: AdMobIDs.bannerUnitID, background: pal.bg)
                    .background(pal.bg.ignoresSafeArea(edges: .bottom))
            }
        }
    }

    private var topBar: some View {
        HStack {
            Text(s.appName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(pal.ink)
            Spacer()
            HStack(spacing: 0) {
                langPill(s.langKo, lang: .KO)
                langPill(s.langEn, lang: .EN)
            }
            .padding(3)
            .background(pal.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(pal.border, lineWidth: 1))
        }
        .padding(.top, 8)
    }

    private func langPill(_ text: String, lang: Lang) -> some View {
        let active = model.settings.lang == lang
        return Button(action: { model.setLang(lang) }) {
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(active ? pal.onPrimary : pal.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(active ? pal.primary : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var photoCard: some View {
        VStack(spacing: 0) {
            if let img = PhotoStore.load(model.pendingPhotoFile) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.bottom, 10)
            }
            Text(s.photoCardTitle)
                .font(.system(size: 20, weight: .regular, design: .serif))
                .foregroundColor(pal.ink)
            Text(s.photoCardBody)
                .font(.system(size: 13))
                .foregroundColor(pal.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 6)

            HStack(spacing: 10) {
                Button(action: { model.showCamera = true }) {
                    Text(s.takePhoto)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(pal.onPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(model.busy ? pal.primary.opacity(0.5) : pal.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(model.busy)

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text(s.upload)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(pal.ink)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(pal.card)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(pal.border, lineWidth: 1))
                }
                .disabled(model.busy)
            }
            .padding(.top, 16)

            if model.busy {
                Text(s.processing)
                    .font(.system(size: 13))
                    .foregroundColor(pal.muted)
                    .padding(.top, 12)
            } else if let notice = model.notice {
                Text(notice.text(s))
                    .font(.system(size: 13))
                    .foregroundColor(pal.primary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.top, 12)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity)
        .background(pal.sand)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(pal.muted)
            TextField("", text: $model.searchQuery, prompt: Text(s.searchPlaceholder).foregroundColor(pal.muted))
                .font(.system(size: 15))
                .foregroundColor(pal.ink)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
            if !model.searchQuery.isEmpty {
                Button(action: { model.searchQuery = "" }) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(pal.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(pal.border, lineWidth: 1))
    }

    private var addCustomButton: some View {
        Button(action: { model.showCustomDialog = true }) {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                Text(s.addCustom)
                    .font(.system(size: 14, weight: .medium))
            }
            .foregroundColor(pal.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(pal.card)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(pal.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $model.showCustomDialog) {
            CustomFoodSheet(model: model, pal: pal, s: s)
        }
    }

    /// Real photo → system share sheet (user picks Google Lens); no photo → lens.google.com.
    private func openLens() {
        if let img = PhotoStore.load(model.pendingPhotoFile) {
            shareItem = ShareItem(items: [img])
        } else if let url = URL(string: "https://lens.google.com/") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Goal card

struct GoalCardView: View {
    @ObservedObject var model: AppModel
    let pal: Palette
    let s: Strings

    var body: some View {
        let totals = model.dayTotals
        let goal = model.settings.goal
        let progress = Logic.progress(mid: totals.mid, goal: goal)
        let rem = Logic.remaining(mid: totals.mid, goal: goal)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(s.goalTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(pal.muted)
                Spacer()
                Button(action: { model.showGoalDialog = true }) {
                    Text(s.goalEditHint)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(pal.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $model.showGoalDialog) {
                    GoalSheet(model: model, pal: pal, s: s)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(Logic.formatNumber(totals.mid))
                    .font(.system(size: 34, weight: .regular, design: .serif))
                    .foregroundColor(pal.ink)
                Text(" / \(Logic.formatNumber(goal)) \(s.kcalUnit)")
                    .font(.system(size: 14))
                    .foregroundColor(pal.muted)
            }
            .padding(.top, 2)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(pal.track)
                    Capsule()
                        .fill(pal.primary)
                        .frame(width: geo.size.width * CGFloat(progress))
                }
            }
            .frame(height: 10)
            .padding(.top, 8)

            HStack {
                Text(statusText(rem: rem))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(rem < 0 ? pal.primary : pal.ink)
                Spacer()
                Text(s.range(totals.low, totals.high))
                    .font(.system(size: 12))
                    .foregroundColor(pal.muted)
            }
            .padding(.top, 8)

            HStack(spacing: 8) {
                MacroBox(label: s.macroProtein, grams: totals.protein, pal: pal)
                MacroBox(label: s.macroCarbs, grams: totals.carbs, pal: pal)
                MacroBox(label: s.macroFat, grams: totals.fat, pal: pal)
            }
            .padding(.top, 12)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(pal.border, lineWidth: 1))
    }

    private func statusText(rem: Int) -> String {
        if rem > 0 { return s.goalLeft(Logic.formatNumber(rem)) }
        if rem < 0 { return s.goalOver(Logic.formatNumber(-rem)) }
        return s.goalReached
    }
}

struct MacroBox: View {
    let label: String
    let grams: Double
    let pal: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(pal.muted)
                .lineLimit(1)
            Text(Logic.fmtGrams(grams) + " g")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(pal.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(pal.sand)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Search row

struct FoodRow: View {
    let item: FoodItem
    let lang: Lang
    let pal: Palette
    let s: Strings
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name(lang))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(pal.ink)
                    Text("\(item.serving(lang)) · \(lang == .KO ? item.en : item.ko)")
                        .font(.system(size: 12))
                        .foregroundColor(pal.muted)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Logic.formatNumber(item.kcalMid)) kcal")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(pal.ink)
                    Text(s.range(item.kcalLow, item.kcalHigh))
                        .font(.system(size: 11))
                        .foregroundColor(pal.muted)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Log

struct LogHeaderView: View {
    @ObservedObject var model: AppModel
    let pal: Palette
    let s: Strings

    private var label: String {
        let todayKey = model.todayKey
        let yesterdayKey = Logic.shiftKey(todayKey, days: -1)
        let datePart = Logic.formatMonthDay(model.selectedDate, lang: model.settings.lang)
        if model.selectedDate == todayKey { return s.today + " · " + datePart }
        if model.selectedDate == yesterdayKey { return s.yesterday + " · " + datePart }
        return datePart
    }

    private var canGoNext: Bool { model.selectedDate < model.todayKey }

    var body: some View {
        HStack {
            Text(s.logTitle)
                .font(.system(size: 21, weight: .regular, design: .serif))
                .foregroundColor(pal.ink)
            Spacer()
            Button(action: { model.prevDay() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(pal.ink)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s.prevDay)

            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(pal.ink)

            Button(action: { model.nextDay() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(canGoNext ? pal.ink : pal.muted.opacity(0.3))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .disabled(!canGoNext)
            .accessibilityLabel(s.nextDay)
        }
    }
}

struct LogRow: View {
    let entry: LogEntry
    let pal: Palette
    let s: Strings
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let img = PhotoStore.load(entry.photoFile) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(pal.sand)
                    Text(Logic.formatNumber(entry.kcalMid))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(pal.muted)
                }
                .frame(width: 52, height: 52)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                let parts = subtitleParts()
                if !parts.isEmpty {
                    Text(parts)
                        .font(.system(size: 12))
                        .foregroundColor(pal.muted)
                        .lineLimit(1)
                }
                Text("\(s.macroShortP) \(Logic.fmtGrams(entry.protein)) g · \(s.macroShortC) \(Logic.fmtGrams(entry.carbs)) g · \(s.macroShortF) \(Logic.fmtGrams(entry.fat)) g")
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Logic.formatNumber(entry.kcalMid)) kcal")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(pal.ink)
                Text(s.range(entry.kcalLow, entry.kcalHigh))
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 15))
                    .foregroundColor(pal.muted)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s.deleteContentDesc)
        }
        .padding(.vertical, 8)
    }

    private func subtitleParts() -> String {
        var parts: [String] = []
        if !entry.serving.isEmpty { parts.append(entry.serving) }
        if abs(entry.mult - 1.0) > 0.001 { parts.append(s.portionX(Logic.fmtMult(entry.mult))) }
        return parts.joined(separator: " · ")
    }
}

struct UndoBar: View {
    let s: Strings
    let pal: Palette
    let onUndo: () -> Void

    var body: some View {
        HStack {
            Text(s.deleted)
                .font(.system(size: 13))
                .foregroundColor(pal.bg)
            Spacer()
            Button(action: onUndo) {
                Text(s.undo)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(pal.bg)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .background(pal.ink)
    }
}

// MARK: - Portion sheet

struct EstimateSheet: View {
    let estimate: Estimate
    let pal: Palette
    let s: Strings
    let onAdd: (String, Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var mult: Double = 1.0
    @State private var customText: String = ""

    init(estimate: Estimate, pal: Palette, s: Strings, onAdd: @escaping (String, Double) -> Void) {
        self.estimate = estimate
        self.pal = pal
        self.s = s
        self.onAdd = onAdd
        let fallback: String
        switch estimate.source {
        case "label": fallback = s.sourceLabel
        case "barcode": fallback = s.sourceBarcode
        default: fallback = ""
        }
        _title = State(initialValue: estimate.title.isEmpty ? fallback : estimate.title)
    }

    private var defaultTitle: String {
        switch estimate.source {
        case "label": return s.sourceLabel
        case "barcode": return s.sourceBarcode
        default: return ""
        }
    }

    var body: some View {
        let scaled = Logic.scale(
            low: estimate.kcalLow, mid: estimate.kcalMid, high: estimate.kcalHigh,
            protein: estimate.protein, carbs: estimate.carbs, fat: estimate.fat, mult: mult
        )
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    if let img = PhotoStore.load(estimate.photoFile) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.sourceLabelFor(estimate.source))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(pal.primary)
                        if !estimate.serving.isEmpty {
                            Text("\(s.portionServing) · \(estimate.serving)")
                                .font(.system(size: 12))
                                .foregroundColor(pal.muted)
                        }
                    }
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(s.foodName)
                        .font(.system(size: 12))
                        .foregroundColor(pal.muted)
                    TextField("", text: $title)
                        .font(.system(size: 16))
                        .foregroundColor(pal.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(pal.sand)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(Logic.formatNumber(scaled.mid))
                        .font(.system(size: 38, weight: .regular, design: .serif))
                        .foregroundColor(pal.ink)
                    Text(" kcal")
                        .font(.system(size: 15))
                        .foregroundColor(pal.muted)
                    Spacer()
                    Text(s.range(scaled.low, scaled.high))
                        .font(.system(size: 12))
                        .foregroundColor(pal.muted)
                }

                Text(s.portionTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(pal.ink)

                HStack(spacing: 8) {
                    ForEach(Logic.portionChips, id: \.self) { chip in
                        let selected = abs(mult - chip) < 0.001 && customText.isEmpty
                        Button(action: {
                            mult = chip
                            customText = ""
                        }) {
                            Text(Logic.chipLabel(chip))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(selected ? pal.onPrimary : pal.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(selected ? pal.primary : pal.sand)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(s.portionCustom)
                        .font(.system(size: 12))
                        .foregroundColor(pal.muted)
                    TextField("1.25", text: $customText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 16))
                        .foregroundColor(pal.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(pal.sand)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .onChange(of: customText) { newValue in
                            let filtered = String(newValue.filter { $0.isNumber || $0 == "." || $0 == "," }.prefix(5))
                            if filtered != newValue {
                                customText = filtered
                                return
                            }
                            if let v = Double(filtered.replacingOccurrences(of: ",", with: ".")), v > 0 {
                                mult = Logic.clampMult(v)
                            }
                        }
                }

                HStack(spacing: 8) {
                    MacroBox(label: s.macroProtein, grams: scaled.protein, pal: pal)
                    MacroBox(label: s.macroCarbs, grams: scaled.carbs, pal: pal)
                    MacroBox(label: s.macroFat, grams: scaled.fat, pal: pal)
                }

                Button(action: {
                    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    onAdd(trimmed.isEmpty ? defaultTitle : trimmed, mult)
                    dismiss()
                }) {
                    Text("\(s.addToLog) · \(Logic.formatNumber(scaled.mid)) kcal")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(pal.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(pal.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .background(pal.card.ignoresSafeArea())
    }
}

// MARK: - Goal sheet

struct GoalSheet: View {
    @ObservedObject var model: AppModel
    let pal: Palette
    let s: Strings

    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""

    private var parsed: Int? { Int(text.trimmingCharacters(in: .whitespaces)) }
    private var valid: Bool {
        guard let p = parsed else { return false }
        return p >= AppSettings.minGoal && p <= AppSettings.maxGoal
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(s.goalDialogTitle)
                .font(.system(size: 22, weight: .regular, design: .serif))
                .foregroundColor(pal.ink)

            HStack {
                TextField("", text: $text)
                    .keyboardType(.numberPad)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(pal.ink)
                    .onChange(of: text) { newValue in
                        let digits = String(newValue.filter { $0.isNumber }.prefix(4))
                        if digits != newValue { text = digits }
                    }
                Text(s.kcalUnit)
                    .foregroundColor(pal.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(pal.sand)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Text(s.goalQuickLabel)
                .font(.system(size: 12))
                .foregroundColor(pal.muted)

            HStack(spacing: 6) {
                ForEach(AppSettings.quickGoals, id: \.self) { g in
                    let selected = parsed == g
                    Button(action: { text = String(g) }) {
                        Text(Logic.formatNumber(g))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(selected ? pal.onPrimary : pal.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selected ? pal.primary : pal.sand)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if !valid {
                Text(s.goalInvalid)
                    .font(.system(size: 12))
                    .foregroundColor(pal.primary)
            }

            Spacer(minLength: 8)

            HStack {
                Button(action: { dismiss() }) {
                    Text(s.cancel)
                        .foregroundColor(pal.muted)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                }
                .buttonStyle(.plain)
                Spacer()
                Button(action: {
                    if let p = parsed, valid {
                        model.setGoal(p)
                        dismiss()
                    }
                }) {
                    Text(s.save)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(valid ? pal.onPrimary : pal.muted)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(valid ? pal.primary : pal.sand)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!valid)
            }
        }
        .padding(22)
        .background(pal.card.ignoresSafeArea())
        .onAppear { text = String(model.settings.goal) }
        .presentationDetents([.height(380)])
    }
}

// MARK: - Custom food sheet

struct CustomFoodSheet: View {
    @ObservedObject var model: AppModel
    let pal: Palette
    let s: Strings

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var kcal: String = ""
    @State private var serving: String = ""
    @State private var protein: String = ""
    @State private var carbs: String = ""
    @State private var fat: String = ""

    private var kcalValue: Int? { Int(kcal) }
    private var valid: Bool {
        guard let k = kcalValue else { return false }
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && k >= 0 && k <= 5000
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(s.addCustom)
                    .font(.system(size: 22, weight: .regular, design: .serif))
                    .foregroundColor(pal.ink)

                field(label: s.foodName, placeholder: s.foodNameHint, text: $name, keyboard: .default)

                field(label: s.customCalories, placeholder: "350", text: $kcal, keyboard: .numberPad)

                field(label: s.customServing, placeholder: "1 bowl (300 g)", text: $serving, keyboard: .default)

                Text(s.customMacroHint)
                    .font(.system(size: 11))
                    .foregroundColor(pal.muted)

                HStack(spacing: 6) {
                    decimalField(label: s.macroShortP, text: $protein)
                    decimalField(label: s.macroShortC, text: $carbs)
                    decimalField(label: s.macroShortF, text: $fat)
                }

                if !valid && (!name.isEmpty || !kcal.isEmpty) {
                    Text(s.customInvalid)
                        .font(.system(size: 12))
                        .foregroundColor(pal.primary)
                }

                HStack {
                    Button(action: { dismiss() }) {
                        Text(s.cancel)
                            .foregroundColor(pal.muted)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button(action: {
                        if let k = kcalValue, valid {
                            model.addCustomFood(
                                name: name,
                                serving: serving,
                                kcal: k,
                                p: Double(protein.replacingOccurrences(of: ",", with: ".")) ?? 0,
                                c: Double(carbs.replacingOccurrences(of: ",", with: ".")) ?? 0,
                                f: Double(fat.replacingOccurrences(of: ",", with: ".")) ?? 0
                            )
                            dismiss()
                        }
                    }) {
                        Text(s.addToLog)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(valid ? pal.onPrimary : pal.muted)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(valid ? pal.primary : pal.sand)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!valid)
                }
                .padding(.top, 4)
            }
            .padding(22)
        }
        .background(pal.card.ignoresSafeArea())
    }

    private func field(label: String, placeholder: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(pal.muted)
            TextField("", text: text, prompt: Text(placeholder).foregroundColor(pal.muted))
                .keyboardType(keyboard)
                .font(.system(size: 16))
                .foregroundColor(pal.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(pal.sand)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .onChange(of: text.wrappedValue) { newValue in
                    if label == s.customCalories {
                        let digits = String(newValue.filter { $0.isNumber }.prefix(4))
                        if digits != newValue { text.wrappedValue = digits }
                    } else if newValue.count > 60 {
                        text.wrappedValue = String(newValue.prefix(60))
                    }
                }
        }
    }

    private func decimalField(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(pal.muted)
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .font(.system(size: 16))
                .foregroundColor(pal.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(pal.sand)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .onChange(of: text.wrappedValue) { newValue in
                    let filtered = String(newValue.filter { $0.isNumber || $0 == "." || $0 == "," }.prefix(5))
                    if filtered != newValue { text.wrappedValue = filtered }
                }
        }
        .frame(maxWidth: .infinity)
    }
}
