import SwiftUI
import UIKit
import AVFoundation

@main
struct ReventaCubaApp: App {
    @StateObject private var store = BusinessStore()
    @StateObject private var preferences = UserInterfacePreferences()
    var body: some Scene {
        WindowGroup {
            RootTabs()
                .environmentObject(store)
                .environmentObject(preferences)
        }
    }
}

struct RootTabs: View {
    @EnvironmentObject private var store: BusinessStore
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab = 0

    var body: some View {
        ZStack {
            Group {
                if store.isLoading {
                    StartupLoadingView()
                } else {
                    TabView(selection: $selectedTab) {
                        DeferredView { HomeView(openInventory: { selectedTab = 2 }, openTab: { selectedTab = $0 }) }
                            .tabItem { Label(L10n.string("Inicio"), systemImage: "house") }.tag(0)
                        DeferredView { PurchasesView() }
                            .tabItem { Label(L10n.string("Compras"), systemImage: "shippingbox") }.tag(1)
                        DeferredView { InventoryView() }
                            .tabItem { Label(L10n.string("Inventario"), systemImage: "square.grid.2x2") }.tag(2)
                        DeferredView { OrdersView() }
                            .tabItem { Label(L10n.string("Pedidos"), systemImage: "doc.text") }.tag(3)
                        DeferredView { ReportsView() }
                            .tabItem { Label(L10n.string("Informes"), systemImage: "chart.bar") }.tag(4)
                        DeferredView { SettingsView() }
                            .tabItem { Label(L10n.string("Ajustes"), systemImage: "gearshape") }.tag(5)
                    }
                }
            }
            if !store.isLoading && !preferences.hasCompletedWelcome {
                FirstLaunchWelcomeView()
                    .environmentObject(preferences)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .tint(preferences.palette.color)
        // Keep legacy Color.accentColor consumers in sync with the same live selection.
        .accentColor(preferences.palette.color)
        .environment(\.locale, preferences.language.locale)
        .preferredColorScheme(preferences.appearance.colorScheme)
        .animation(reduceMotion || !store.data.config.effects ? nil : .easeInOut(duration: 0.38), value: preferences.palette)
        .animation(reduceMotion || !store.data.config.effects ? nil : .easeOut(duration: 0.18), value: store.isLoading)
    }
}

private struct FirstLaunchWelcomeView: View {
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mode: UsageMode = .simple
    @State private var appearance: AppAppearance = .system
    @State private var palette: AccentPalette = .ocean

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.68).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.string("Bienvenido"))
                                .font(.title2.weight(.bold))
                                .tracking(-0.4)
                            Text(L10n.string("Elige cómo quieres llevar tus importaciones. Puedes cambiarlo después en Ajustes."))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        sectionTitle("MODO DE USO")
                        VStack(spacing: 7) {
                            ForEach(UsageMode.allCases) { option in
                                let selected = mode == option
                                Button { mode = option } label: {
                                    HStack(spacing: 9) {
                                        Image(systemName: option.symbol)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(palette.color)
                                            .frame(width: 22)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(option.title).font(.subheadline.weight(.semibold)).foregroundColor(.primary)
                                            Text(option.summary).font(.caption).foregroundColor(.secondary)
                                        }
                                        Spacer(minLength: 4)
                                        Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                            .font(.system(size: 15, weight: .regular))
                                            .foregroundColor(selected ? palette.color : Color.secondary.opacity(0.55))
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(selected ? palette.color.opacity(0.10) : Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? palette.color : Color.primary.opacity(0.07), lineWidth: selected ? 1.3 : 0.7))
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                            }
                        }
                        sectionTitle("APARIENCIA")
                        Picker(L10n.string("Apariencia"), selection: $appearance) {
                            ForEach(AppAppearance.allCases) { option in Text(option.title).tag(option) }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel(L10n.string("Apariencia"))
                        sectionTitle("COLOR DE ACENTO")
                        HStack(spacing: 5) {
                            ForEach(AccentPalette.allCases) { option in
                                let selected = palette == option
                                Button {
                                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.38)) { palette = option }
                                } label: {
                                    VStack(spacing: 4) {
                                        Circle()
                                            .fill(LinearGradient(colors: option.swatchColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                            .frame(width: 14, height: 14)
                                        Text(option.shortTitle).font(.caption2.weight(selected ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                                    }
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(selected ? option.color.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? option.color : Color.primary.opacity(0.08), lineWidth: selected ? 1.2 : 0.7))
                                    .contentShape(RoundedRectangle(cornerRadius: 9))
                                }
                                .buttonStyle(.plain)
                                .foregroundColor(selected ? option.color : .secondary)
                                .accessibilityLabel(L10n.format("Paleta %@%@", option.title, selected ? L10n.string(", seleccionada") : ""))
                            }
                        }
                        Button(action: continueIntoApp) {
                            Text(L10n.string("Continuar"))
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity).frame(minHeight: 44)
                                .foregroundColor(palette.onAccentColor)
                                .background(
                                    LinearGradient(colors: [palette.color.opacity(0.78), palette.color], startPoint: .leading, endPoint: .trailing),
                                    in: RoundedRectangle(cornerRadius: 12)
                                )
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                        Text(L10n.string("Podrás cambiarlo en Ajustes."))
                            .font(.caption2).foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(17)
                    .frame(maxWidth: 365)
                    .background {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color(.secondarySystemBackground))
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(LinearGradient(colors: [palette.color.opacity(0.13), .clear, palette.color.opacity(0.035)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.28), radius: 28, x: 0, y: 14)
                    .padding(.horizontal, 18)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .center)
                }
            }
        }
        .onChange(of: appearance) { preferences.appearance = $0 }
        .onChange(of: palette) { preferences.palette = $0 }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.38), value: palette)
        .accessibilityAddTraits(.isModal)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(L10n.string(title).uppercased(with: AppLanguage.current.locale)).font(.caption2.weight(.bold)).tracking(1.0).foregroundColor(.secondary)
            .padding(.top, 1)
    }

    private func continueIntoApp() {
        preferences.mode = mode
        preferences.appearance = appearance
        preferences.palette = palette
        preferences.hasCompletedWelcome = true
    }
}

private struct StartupLoadingView: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView().tint(AppTheme.accent)
            Text(L10n.string("Preparando tus datos…"))
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground).ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.string("Preparando Mercora"))
    }
}

/// Defer each tab's view tree until SwiftUI needs it, keeping cold-start work
/// focused on the selected screen rather than constructing every tab at once.
private struct DeferredView<Content: View>: View {
    let build: () -> Content
    var body: some View { build() }
}

enum UsageMode: String, CaseIterable, Identifiable {
    case simple, advanced
    var id: String { rawValue }
    var title: String { L10n.string(self == .simple ? "Simple" : "Avanzado") }
    var summary: String { L10n.string(self == .simple ? "Costo y resultado por pieza" : "Desglose de peso, flete y costo") }
    var symbol: String { self == .simple ? "shippingbox" : "slider.horizontal.3" }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { L10n.string(self == .system ? "Sistema" : (self == .light ? "Claro" : "Oscuro")) }
    var colorScheme: ColorScheme? {
        switch self { case .system: return nil; case .light: return .light; case .dark: return .dark }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case spanish = "es"
    case english = "en"
    case italian = "it"

    var id: String { rawValue }
    var nativeName: String {
        switch self {
        case .spanish: return "Español"
        case .english: return "English"
        case .italian: return "Italiano"
        }
    }
    var locale: Locale {
        switch self {
        case .spanish: return Locale(identifier: "es_CU")
        case .english: return Locale(identifier: "en_US")
        case .italian: return Locale(identifier: "it_IT")
        }
    }
    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: "ui.language") ?? "es") ?? .spanish
    }
}

enum L10n {
    private static var bundle: Bundle? {
        let language = AppLanguage.current
        guard language != .spanish,
              let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj") else { return nil }
        return Bundle(path: path)
    }

    static func string(_ key: String) -> String {
        bundle?.localizedString(forKey: key, value: key, table: "Localizable") ?? key
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: AppLanguage.current.locale, arguments: arguments)
    }
}

enum AccentPalette: String, CaseIterable, Identifiable {
    case forest, ocean, berry, amber, monochrome
    var id: String { rawValue }
    var title: String {
        let key: String
        switch self {
        case .forest: key = "Bosque"
        case .ocean: key = "Océano"
        case .berry: key = "Mora"
        case .amber: key = "Ámbar"
        case .monochrome: key = "Mono"
        }
        return L10n.string(key)
    }
    var shortTitle: String { title }
    var color: Color {
        switch self {
        case .forest: return Color(red: 23.0/255.0, green: 104.0/255.0, blue: 95.0/255.0)
        case .ocean: return Color(red: 72.0/255.0, green: 101.0/255.0, blue: 201.0/255.0)
        case .berry: return Color(red: 160.0/255.0, green: 76.0/255.0, blue: 131.0/255.0)
        case .amber: return Color(red: 160.0/255.0, green: 100.0/255.0, blue: 20.0/255.0)
        case .monochrome:
            return Color(uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(white: 0.88, alpha: 1)
                    : UIColor(white: 0.22, alpha: 1)
            })
        }
    }
    var swatchColors: [Color] {
        self == .monochrome
            ? [.white, Color(white: 0.56), .black]
            : [color.opacity(0.68), color]
    }
    var onAccentColor: Color {
        guard self == .monochrome else { return .white }
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .black : .white
        })
    }
}

final class UserInterfacePreferences: ObservableObject {
    private let defaults = UserDefaults.standard
    @Published var mode: UsageMode { didSet { defaults.set(mode.rawValue, forKey: "ui.usageMode") } }
    @Published var appearance: AppAppearance { didSet { defaults.set(appearance.rawValue, forKey: "ui.appearance") } }
    @Published var language: AppLanguage { didSet { defaults.set(language.rawValue, forKey: "ui.language") } }
    @Published var palette: AccentPalette { didSet { defaults.set(palette.rawValue, forKey: "ui.accentPalette") } }
    @Published var hasCompletedWelcome: Bool { didSet { defaults.set(hasCompletedWelcome, forKey: "ui.welcomeCompleted") } }

    init() {
        mode = UsageMode(rawValue: defaults.string(forKey: "ui.usageMode") ?? "simple") ?? .simple
        appearance = AppAppearance(rawValue: defaults.string(forKey: "ui.appearance") ?? "system") ?? .system
        language = AppLanguage(rawValue: defaults.string(forKey: "ui.language") ?? "es") ?? .spanish
        palette = AccentPalette(rawValue: defaults.string(forKey: "ui.accentPalette") ?? "ocean") ?? .ocean
        hasCompletedWelcome = defaults.bool(forKey: "ui.welcomeCompleted")
    }
}

enum AppTheme {
    // Resolve through SwiftUI's tint environment so retained child views update
    // immediately when the selected palette changes; green remains semantic success.
    static var accent: Color { Color.accentColor }
    static let surface = Color(.secondarySystemBackground)
}

enum AppMotion {
    static let standard = Animation.spring(response: 0.34, dampingFraction: 0.88)
    static let touch = Animation.spring(response: 0.22, dampingFraction: 0.94)
    static let subtle = Animation.easeInOut(duration: 0.18)

    static func perform(_ enabled: Bool, _ changes: () -> Void) {
        withAnimation(enabled ? standard : nil, changes)
    }
}

/// A shared, anchored status strip for confirmations and reversible actions.
/// It avoids floating toast bubbles and keeps success feedback in the app's accent palette.
struct AppStatusNotice: View {
    let message: String
    let symbol: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var actionHint: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(AppTheme.accent)
                .accessibilityHidden(true)
            Text(L10n.string(message))
                .font(.footnote.weight(.medium))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.updatesFrequently)
            Spacer(minLength: 0)
            if let title = actionTitle, let perform = action {
                Button(L10n.string(title), action: perform)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(AppTheme.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityHint(actionHint ?? "")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .overlay(alignment: .top) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.7) }
        .accessibilityElement(children: .contain)
    }
}

@MainActor
enum AppSound {
    private static let confirmPlayer: AVAudioPlayer? = {
        guard let player = try? AVAudioPlayer(data: confirmationTone()) else { return nil }
        player.volume = 0.34
        player.prepareToPlay()
        return player
    }()

    static func confirm(enabled: Bool) {
        guard enabled, let player = confirmPlayer else { return }
        player.currentTime = 0
        player.play()
    }

    /// A tiny, original two-note PCM cue; no private iOS sound IDs or network asset.
    private static func confirmationTone() -> Data {
        let sampleRate: UInt32 = 22_050
        let frameCount = Int(Double(sampleRate) * 0.095)
        let payloadSize = UInt32(frameCount * MemoryLayout<Int16>.size)
        var data = Data()
        data.append(contentsOf: [82, 73, 70, 70]) // RIFF
        appendLittleEndian(36 + payloadSize, to: &data)
        data.append(contentsOf: [87, 65, 86, 69, 102, 109, 116, 32]) // WAVEfmt 
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data) // PCM
        appendLittleEndian(UInt16(1), to: &data) // mono
        appendLittleEndian(sampleRate, to: &data)
        appendLittleEndian(sampleRate * 2, to: &data) // byte rate
        appendLittleEndian(UInt16(2), to: &data) // block align
        appendLittleEndian(UInt16(16), to: &data)
        data.append(contentsOf: [100, 97, 116, 97]) // data
        appendLittleEndian(payloadSize, to: &data)

        for frame in 0..<frameCount {
            let time = Double(frame) / Double(sampleRate)
            let frequency = time < 0.042 ? 660.0 : 880.0
            let attack = min(1.0, Double(frame) / 180.0)
            let release = min(1.0, Double(frameCount - frame) / 1_500.0)
            let sample = Int16(sin(2.0 * .pi * frequency * time) * attack * release * 3_800.0)
            appendLittleEndian(sample, to: &data)
        }
        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndianValue = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndianValue) { data.append(contentsOf: $0) }
    }
}

@MainActor
enum AppFeedback {
    static func confirm(hapticsEnabled: Bool, soundEnabled: Bool) {
        if hapticsEnabled {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred(intensity: 0.45)
        }
        AppSound.confirm(enabled: soundEnabled)
    }
}

/// Provides an explicit dismissal control for keyboards without a Return key,
/// such as decimal and number pads, throughout the app's forms.
struct KeyboardDismissToolbar: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.string("Listo")) {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil, from: nil, for: nil
                    )
                }
            }
        }
    }
}

extension View {
    func keyboardDismissToolbar() -> some View {
        modifier(KeyboardDismissToolbar())
    }
}

enum UIFormat {
    static func cup(_ value: Double) -> String {
        let f = NumberFormatter(); f.locale = AppLanguage.current.locale; f.numberStyle = .decimal
        f.maximumFractionDigits = 0; f.minimumFractionDigits = 0
        return "\(f.string(from: NSNumber(value: value.rounded())) ?? "0") CUP"
    }
    static func cupPrecise(_ value: Double) -> String {
        let f = NumberFormatter(); f.locale = AppLanguage.current.locale; f.numberStyle = .decimal
        f.minimumFractionDigits = 2; f.maximumFractionDigits = 2
        return "\(f.string(from: NSNumber(value: value.isFinite ? value : 0)) ?? "0.00") CUP"
    }
    static func cupMinimum(_ cost: Double) -> String {
        let minimum = ceil(max(0, cost - 0.0000001))
        return cup(minimum)
    }
    static func signedCup(_ value: Double) -> String {
        let sign = value > 0.005 ? "+" : (value < -0.005 ? "−" : "±")
        return "\(sign)\(cupPrecise(abs(value)))"
    }
    static func number(_ value: Double, digits: Int = 2) -> String {
        let f = NumberFormatter(); f.locale = AppLanguage.current.locale; f.numberStyle = .decimal
        f.maximumFractionDigits = digits; f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? "0"
    }
    static func parse(_ text: String) -> Double? {
        var normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00a0}", with: "")
            .replacingOccurrences(of: " ", with: "")
        if let comma = normalized.lastIndex(of: ","), let period = normalized.lastIndex(of: ".") {
            if comma > period {
                normalized = normalized.replacingOccurrences(of: ".", with: "")
                    .replacingOccurrences(of: ",", with: ".")
            } else {
                normalized = normalized.replacingOccurrences(of: ",", with: "")
            }
        } else {
            normalized = normalized.replacingOccurrences(of: ",", with: ".")
        }
        return Double(normalized)
    }
}

struct KeyValueRow: View {
    let title: String
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(L10n.string(title)).foregroundColor(.secondary)
            Spacer(minLength: 8)
            Text(value).multilineTextAlignment(.trailing)
        }
    }
}

struct EmptyStateCard: View {
    let title: String
    let message: String
    let symbol: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 27, weight: .medium)).foregroundColor(AppTheme.accent)
                .frame(width: 58, height: 58).background(AppTheme.accent.opacity(0.12), in: Circle())
            Text(L10n.string(title)).font(.headline)
            Text(L10n.string(message)).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 26).padding(.horizontal, 18)
        .accessibilityElement(children: .combine)
    }
}

struct ErrorBanner: View {
    @EnvironmentObject var store: BusinessStore
    var body: some View {
        if let error = store.lastError {
            Label(L10n.string(error), systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
        }
    }
}

struct HomeView: View {
    let openInventory: () -> Void
    let openTab: (Int) -> Void

    private enum Destination: String, Identifiable {
        case purchase, product, order, simulator
        var id: String { rawValue }
    }

    private enum NextStep {
        case restoreData, addProduct, receivePurchase, updateLocalPrice, collectBalance, allSet

        var title: String {
            switch self {
            case .restoreData: return "Revisa tus datos locales"
            case .addProduct: return "Registra tu primer producto"
            case .receivePurchase: return "Actualiza una compra recibida"
            case .updateLocalPrice: return "Anota un precio local observado"
            case .collectBalance: return "Revisa pedidos por cobrar"
            case .allSet: return "Todo al día por ahora"
            }
        }
        var detail: String {
            switch self {
            case .restoreData: return "Los registros están protegidos. Importa un respaldo válido desde Ajustes antes de guardar cambios."
            case .addProduct: return "Empieza con un producto real; puedes completar la información poco a poco."
            case .receivePurchase: return "Si el paquete ya llegó, márcalo como recibido para actualizar su disponibilidad."
            case .updateLocalPrice: return "Tus observaciones ayudan a comparar el precio local con el costo; Mercora no lo inventa."
            case .collectBalance: return "Consulta los saldos pendientes de tus pedidos registrados."
            case .allSet: return "Tus registros no muestran compras en camino ni saldos pendientes. Vuelve cuando tengas un nuevo movimiento que anotar."
            }
        }
        var actionTitle: String? {
            switch self {
            case .restoreData: return "Abrir Ajustes"
            case .addProduct: return "Añadir producto"
            case .receivePurchase: return "Ver Compras"
            case .updateLocalPrice: return "Abrir Inventario"
            case .collectBalance: return "Ver Pedidos"
            case .allSet: return nil
            }
        }
        var symbol: String {
            switch self {
            case .restoreData: return "arrow.down.doc"
            case .addProduct: return "plus.square"
            case .receivePurchase: return "shippingbox"
            case .updateLocalPrice: return "tag"
            case .collectBalance: return "doc.text.magnifyingglass"
            case .allSet: return "checkmark.seal.fill"
            }
        }
    }

    @EnvironmentObject var store: BusinessStore
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var destination: Destination?
    @State private var hasRevealedContent = false

    private var salesSummary: (total: Double, month: Double) {
        let month = String(DateStamp.today.prefix(7))
        return store.data.sales.reduce(into: (total: 0.0, month: 0.0)) { result, sale in
            guard !sale.demo else { return }
            result.total += sale.profit
            if sale.date.hasPrefix(month) { result.month += sale.profit }
        }
    }
    private var invested: Double {
        store.data.products.filter(\.arrived).reduce(0) { total, p in
            total + p.costCUP * Double(max(0, p.qty - p.sold))
        }
    }
    private var stockSummary: (reserved: Int, available: Int) {
        let reservations = BusinessRules.reservationsByProduct(orders: store.data.orders)
        return store.data.products.reduce(into: (reserved: 0, available: 0)) { result, product in
            let held = reservations[product.id, default: 0]
            result.reserved = BusinessRules.saturatedAdd(result.reserved, held)
            result.available = BusinessRules.saturatedAdd(result.available, BusinessRules.availableStock(quantity: product.qty, sold: product.sold, reserved: held))
        }
    }
    private var receivable: Double { store.data.orders.filter { !["cancelado", "entregado"].contains($0.status) }.reduce(0) { $0 + $1.balance } }
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    var body: some View {
        let profits = salesSummary
        let currentStep = nextStep
        let stock = stockSummary
        let capital = invested
        let outstanding = receivable
        return NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ErrorBanner()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.string("GANANCIA BRUTA REGISTRADA")).font(.caption.weight(.bold)).foregroundColor(.secondary)
                        Text(UIFormat.cup(profits.total))
                            .font(.system(size: 30, weight: .bold, design: .rounded)).foregroundColor(.primary)
                            .contentShape(Rectangle())
                            .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.standard, value: profits.total)
                        Text(L10n.format("Este mes: %@", UIFormat.cup(profits.month))).font(.subheadline).foregroundColor(.secondary)
                        Text(L10n.string("Solo ventas anotadas; no incluye otros gastos.")).font(.caption).foregroundColor(.secondary)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(L10n.format("Ganancia bruta registrada, %@. Este mes, %@. No incluye otros gastos.", UIFormat.cup(profits.total), UIFormat.cup(profits.month)))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        MetricCard(title: "Capital en stock", value: UIFormat.cup(capital), motionEnabled: motionEnabled, entranceDelay: 0.02)
                        MetricCard(title: "Piezas disponibles", value: "\(stock.available)", motionEnabled: motionEnabled, entranceDelay: 0.07)
                        MetricCard(title: "Por cobrar", value: UIFormat.cup(outstanding), motionEnabled: motionEnabled, entranceDelay: 0.12)
                        MetricCard(title: "Reservadas", value: "\(stock.reserved)", motionEnabled: motionEnabled, entranceDelay: 0.17)
                    }
                    .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: stock.available)
                    .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: outstanding)

                    if store.data.config.goal > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(L10n.string("Meta mensual")).font(.headline)
                                Spacer()
                                Text(L10n.format("%d%%", Int(min(100, max(0, profits.month / store.data.config.goal * 100)))))
                                    .font(.caption.weight(.semibold)).foregroundColor(AppTheme.accent)
                            }
                            ProgressView(value: min(1, max(0, profits.month / store.data.config.goal)))
                                .tint(AppTheme.accent)
                                .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.standard, value: profits.month)
                            if profits.month >= store.data.config.goal {
                                Label(L10n.string("Meta mensual alcanzada"), systemImage: "checkmark.seal.fill")
                                    .font(.subheadline.weight(.semibold)).foregroundColor(.green)
                                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                            } else {
                                Text(L10n.format("Restan %@ según tus registros.", UIFormat.cup(max(0, store.data.config.goal - profits.month))))
                                    .font(.caption).foregroundColor(.secondary)
                                    .transition(.opacity)
                            }
                            Text(L10n.format("%@ de %@", UIFormat.cup(profits.month), UIFormat.cup(store.data.config.goal)))
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(14).background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .animation(motionEnabled ? AppMotion.subtle : nil, value: profits.month >= store.data.config.goal)
                    }

                    HomeNextStepCard(
                        title: currentStep.title,
                        detail: currentStep.detail,
                        actionTitle: currentStep.actionTitle,
                        symbol: currentStep.symbol,
                        tint: store.protectedLoadFailure ? .orange : (currentStep.actionTitle == nil ? .green : AppTheme.accent),
                        onTint: store.protectedLoadFailure ? .white : preferences.palette.onAccentColor,
                        motionEnabled: motionEnabled,
                        action: performNextStep
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.string("Acciones rápidas")).font(.headline)
                        Text(L10n.string("Lo más frecuente, sin tener que buscarlo en las pestañas."))
                            .font(.subheadline).foregroundColor(.secondary)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            QuickActionCard(title: "Nueva compra", subtitle: "Registrar paquete", symbol: "shippingbox", motionEnabled: motionEnabled, action: { open(.purchase) })
                            QuickActionCard(title: "Añadir producto", subtitle: "Actualizar inventario", symbol: "plus.square", motionEnabled: motionEnabled, action: { open(.product) })
                            QuickActionCard(title: "Nuevo pedido", subtitle: "Reservar piezas", symbol: "doc.badge.plus", motionEnabled: motionEnabled, action: { open(.order) })
                            QuickActionCard(title: "Simulador", subtitle: "Evaluar una compra", symbol: "function", motionEnabled: motionEnabled, action: { open(.simulator) })
                            QuickActionCard(title: "Registrar venta", subtitle: "Buscar producto en inventario", symbol: "cart", motionEnabled: motionEnabled, action: openInventory)
                        }
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
                .opacity(hasRevealedContent ? 1 : 0)
                .offset(y: hasRevealedContent || !motionEnabled ? 0 : 8)
                .onAppear {
                    guard !hasRevealedContent else { return }
                    if motionEnabled {
                        withAnimation(.easeOut(duration: 0.28)) { hasRevealedContent = true }
                    } else {
                        hasRevealedContent = true
                    }
                }
            }
            .background(Color(.systemBackground).ignoresSafeArea())
            .navigationTitle(L10n.string("Mercora"))
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Text(L10n.format("1 USD = %@ CUP", UIFormat.number(store.data.config.rate, digits: 0))).font(.caption.weight(.semibold)) } }
            .sheet(item: $destination) { selected in
                switch selected {
                case .purchase: PurchaseFormView()
                case .product: ProductFormView()
                case .order: NewOrderView()
                case .simulator: SimulatorView()
                }
            }
        }.navigationViewStyle(.stack)
    }

    private func open(_ destination: Destination) {
        AppMotion.perform(!reduceMotion && store.data.config.effects) { self.destination = destination }
    }

    private var nextStep: NextStep {
        let activeProducts = store.data.products.filter { !$0.archived }
        if store.protectedLoadFailure { return .restoreData }
        if activeProducts.isEmpty { return .addProduct }
        if store.data.purchases.contains(where: { $0.status != "recibida" }) { return .receivePurchase }
        if activeProducts.contains(where: { $0.marketPriceCUP <= 0 }) { return .updateLocalPrice }
        if store.data.orders.contains(where: { !["cancelado", "entregado"].contains($0.status) && $0.balance > 0 }) {
            return .collectBalance
        }
        return .allSet
    }

    private func performNextStep() {
        switch nextStep {
        case .restoreData: openTab(5)
        case .addProduct: open(.product)
        case .receivePurchase: openTab(1)
        case .updateLocalPrice: openInventory()
        case .collectBalance: openTab(3)
        case .allSet: break
        }
    }
}

private struct HomeNextStepCard: View {
    let title: String
    let detail: String
    let actionTitle: String?
    let symbol: String
    let tint: Color
    let onTint: Color
    let motionEnabled: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: 46, height: 46)
                    .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .id(symbol)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.string(actionTitle == nil ? "ESTADO ACTUAL" : "TU SIGUIENTE PASO"))
                        .font(.caption2.weight(.bold)).tracking(1.0).foregroundColor(.secondary)
                    Text(L10n.string(title))
                        .font(.headline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .id(title)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                Spacer(minLength: 0)
            }
            Text(L10n.string(detail))
                .font(.subheadline).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .id(detail)
                .transition(.opacity)
            if let actionTitle = actionTitle {
                Text(L10n.string("Sugerencia opcional, basada en tus registros locales."))
                    .font(.caption).foregroundColor(.secondary)
                Button(action: action) {
                    HStack {
                        Text(L10n.string(actionTitle))
                        Spacer()
                        Image(systemName: "arrow.right").accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(onTint)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .id(actionTitle)
                    .transition(.opacity)
                }
                .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                .accessibilityHint(L10n.string("Abre la pantalla relacionada con este paso. Puedes ignorarlo y seguir usando Mercora."))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .fill(AppTheme.surface)
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(LinearGradient(colors: [tint.opacity(0.16), tint.opacity(0.01)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 150, height: 150)
                        .offset(x: 62, y: -85)
                }
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(tint.opacity(0.12), lineWidth: 1))
        .animation(motionEnabled ? AppMotion.subtle : nil, value: title)
        .accessibilityElement(children: .contain)
    }
}

private struct QuickActionCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let motionEnabled: Bool
    let action: () -> Void
    @State private var touchOrigin = CGPoint.zero
    @State private var fingerDown = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(AppTheme.accent)
                    .frame(width: 34, height: 34)
                    .background(AppTheme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.string(title)).font(.subheadline.weight(.semibold)).foregroundColor(.primary)
                    Text(L10n.string(subtitle)).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .padding(11)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
        .overlay {
            GeometryReader { proxy in
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [AppTheme.accent.opacity(0.22), AppTheme.accent.opacity(0.07), .clear],
                            center: .center, startRadius: 2, endRadius: 84
                        ))
                        .frame(width: 168, height: 168)
                        .scaleEffect(fingerDown ? 1 : 0.18)
                        .opacity(fingerDown ? 0.9 : 0)
                        .position(touchOrigin)
                        .animation(motionEnabled ? AppMotion.touch : nil, value: fingerDown)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .allowsHitTesting(false)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    var transaction = Transaction()
                    transaction.animation = nil
                    withTransaction(transaction) { touchOrigin = value.location }
                    if !fingerDown {
                        withAnimation(motionEnabled ? AppMotion.touch : nil) { fingerDown = true }
                    }
                }
                .onEnded { _ in
                    withAnimation(motionEnabled ? AppMotion.touch : nil) { fingerDown = false }
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityHint(subtitle)
    }
}

struct InteractiveButtonStyle: ButtonStyle {
    let enabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(enabled && configuration.isPressed ? 0.975 : 1)
            .opacity(enabled && configuration.isPressed ? 0.88 : 1)
            .animation(enabled ? AppMotion.subtle : nil, value: configuration.isPressed)
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let motionEnabled: Bool
    let entranceDelay: Double
    @State private var hasEntered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(L10n.string(title).uppercased(with: AppLanguage.current.locale)).font(.caption2.weight(.bold)).foregroundColor(.secondary)
            Text(value)
                .id(value)
                .font(.headline.weight(.bold))
                .minimumScaleFactor(0.7)
                .lineLimit(2)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .animation(motionEnabled ? AppMotion.subtle : nil, value: value)
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 15))
        .opacity(hasEntered || !motionEnabled ? 1 : 0)
        .offset(y: hasEntered || !motionEnabled ? 0 : 7)
        .scaleEffect(hasEntered || !motionEnabled ? 1 : 0.985)
        .onAppear {
            guard !hasEntered else { return }
            if motionEnabled {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.88).delay(entranceDelay)) {
                    hasEntered = true
                }
            } else {
                hasEntered = true
            }
        }
    }
}

struct StatusBadge: View {
    let title: String
    let color: Color

    var body: some View {
        Text(L10n.string(title))
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .foregroundColor(color)
            .background(color.opacity(0.14), in: Capsule())
            .accessibilityLabel(L10n.format("Estado: %@", L10n.string(title)))
    }
}

struct PurchasesView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var searchText = ""

    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    private var filteredPurchases: [Purchase] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.data.purchases }
        return store.data.purchases.filter { purchase in
            purchase.name.localizedCaseInsensitiveContains(query) ||
                purchase.items.contains { $0.name.localizedCaseInsensitiveContains(query) }
        }
    }

    private func markReceived(_ purchaseID: String) {
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) { saved = store.markPurchaseReceived(purchaseID) }
        if saved { AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound) }
    }

    var body: some View {
        let visiblePurchases = filteredPurchases
        NavigationView {
            List {
                if store.protectedLoadFailure { ErrorBanner() }
                if visiblePurchases.isEmpty {
                    EmptyStateCard(title: store.data.purchases.isEmpty ? "No hay compras" : "Sin resultados",
                                   message: store.data.purchases.isEmpty ? "Registra un paquete desde Nueva o desde Inicio." : "Prueba con otro nombre de compra o artículo.",
                                   symbol: "shippingbox")
                }
                ForEach(visiblePurchases) { purchase in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(purchase.name).font(.headline)
                            Spacer(minLength: 8)
                            StatusBadge(title: purchase.status == "recibida" ? "Recibida" : "En camino",
                                        color: purchase.status == "recibida" ? .green : AppTheme.accent)
                                .id(purchase.status)
                                .transition(.scale(scale: 0.82, anchor: .trailing).combined(with: .opacity))
                        }
                        Text(L10n.format("%@ · %@ · %@", L10n.format(purchase.items.count == 1 ? "%d producto" : "%d productos", purchase.items.count), purchase.weightLb.map { L10n.format(purchase.weightIsEstimate ? "%@ lb estimadas" : "%@ lb reales", UIFormat.number($0, digits: 4)) } ?? L10n.string("sin peso registrado"), purchase.date == "Fecha no registrada" ? L10n.string(purchase.date) : purchase.date)).font(.caption).foregroundColor(.secondary)
                        if purchase.totalCostCUP > 0 {
                            Text(L10n.format("Costo puesto guardado: %@", UIFormat.cup(purchase.totalCostCUP))).font(.subheadline.weight(.semibold))
                            DisclosureGroup(L10n.string("Ver distribución guardada por producto")) {
                                KeyValueRow(title: L10n.string("Mercancía"), value: UIFormat.cup(purchase.totalValueCUP))
                                KeyValueRow(title: L10n.string("Flete"), value: UIFormat.cup(purchase.totalShippingCUP))
                                KeyValueRow(title: L10n.string("Otros costos adicionales"), value: UIFormat.cup(purchase.additionalCostsCUP))
                                ForEach(purchase.ancillaryExpenses) { expense in
                                    Text(L10n.format("%@ · %@ · %@", L10n.string(expense.category.rawValue), UIFormat.cup(expense.amountCUP), expense.note))
                                        .font(.caption2).foregroundColor(.secondary)
                                }
                                ForEach(purchase.items) { item in
                                    if let landed = item.landedCostCUP {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name).font(.caption.weight(.semibold))
                                            Text(L10n.format("Mercancía %@ · flete %@ · otros %@", UIFormat.cup(item.allocatedMerchandiseCUP ?? 0), UIFormat.cup(item.allocatedShippingCUP ?? 0), UIFormat.cup(item.allocatedAdditionalCostsCUP ?? 0))).font(.caption2).foregroundColor(.secondary)
                                            Text(L10n.format("Costo puesto por paquete %@ · piezas por paquete %d", UIFormat.cup(item.landedCostPerPurchaseUnitCUP ?? 0), item.piecesPerUnit)).font(.caption2)
                                            Text(L10n.format("Costo puesto asignado en esta línea %@", UIFormat.cup(landed))).font(.caption2).foregroundColor(.secondary)
                                        }
                                    } else {
                                        Text(L10n.format("%@ · desglose histórico por artículo no disponible", item.name)).font(.caption).foregroundColor(.secondary)
                                    }
                                }
                                Text(L10n.string("Los importes por línea son snapshots guardados al registrar la compra. Otros costos se distribuyeron según el valor de mercancía; el flete sigue el método indicado al calcularla." )).font(.caption2).foregroundColor(.secondary)
                            }
                        } else {
                            Text(L10n.string("Costo histórico por producto: revisa Inventario.")).font(.subheadline.weight(.semibold))
                        }
                        if let receivedDate = purchase.receivedDate {
                            Text(L10n.format("Recibida el %@", receivedDate)).font(.caption).foregroundColor(.secondary)
                        }
                        if purchase.legacySnapshot { Text(L10n.string("Compra histórica: no se recalculó con las nuevas reglas; los costos de cada producto se conservan.")).font(.caption).foregroundColor(.orange) }
                        if purchase.status != "recibida" {
                            Button(L10n.string("Marcar como recibida")) { markReceived(purchase.id) }
                                .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if purchase.status != "recibida" {
                            Button { markReceived(purchase.id) } label: { Label(L10n.string("Recibida"), systemImage: "checkmark.circle") }
                                .tint(.green)
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
            .listStyle(.insetGrouped)
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visiblePurchases.map(\.id))
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visiblePurchases.map(\.status))
            .searchable(text: $searchText, prompt: L10n.string("Compra o artículo"))
            .navigationTitle(L10n.string("Compras"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppMotion.perform(motionEnabled) { showAdd = true } } label: { Label(L10n.string("Nueva"), systemImage: "plus") }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                }
            }
            .sheet(isPresented: $showAdd) { PurchaseFormView() }
        }.navigationViewStyle(.stack)
    }
}
