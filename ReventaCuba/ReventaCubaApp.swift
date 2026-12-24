import SwiftUI
import UIKit
import AVFoundation

@main
struct ReventaCubaApp: App {
    @StateObject private var store = BusinessStore()
    var body: some Scene {
        WindowGroup { RootTabs().environmentObject(store) }
    }
}

struct RootTabs: View {
    @EnvironmentObject private var store: BusinessStore
    @State private var selectedTab = 0

    var body: some View {
        Group {
            if store.isLoading {
                StartupLoadingView()
            } else {
                TabView(selection: $selectedTab) {
                    DeferredView { HomeView { selectedTab = 2 } }
                        .tabItem { Label("Inicio", systemImage: "house") }.tag(0)
                    DeferredView { PurchasesView() }
                        .tabItem { Label("Compras", systemImage: "shippingbox") }.tag(1)
                    DeferredView { InventoryView() }
                        .tabItem { Label("Inventario", systemImage: "square.grid.2x2") }.tag(2)
                    DeferredView { OrdersView() }
                        .tabItem { Label("Pedidos", systemImage: "doc.text") }.tag(3)
                    DeferredView { SettingsView() }
                        .tabItem { Label("Ajustes", systemImage: "gearshape") }.tag(4)
                }
                .tint(AppTheme.accent)
            }
        }
    }
}

private struct StartupLoadingView: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView().tint(AppTheme.accent)
            Text("Preparando tus datos…")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground).ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preparando Reventa Cuba")
    }
}

/// Defer each tab's view tree until SwiftUI needs it, keeping cold-start work
/// focused on the selected screen rather than constructing every tab at once.
private struct DeferredView<Content: View>: View {
    let build: () -> Content
    var body: some View { build() }
}

enum AppTheme {
    // Native iOS blue for actions; green remains reserved for positive status.
    static let accent = Color.blue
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
    static func confirm(effectsEnabled: Bool, soundEnabled: Bool) {
        if effectsEnabled {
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
                Button("Listo") {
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
        let f = NumberFormatter(); f.locale = Locale(identifier: "es_CU"); f.numberStyle = .decimal
        f.maximumFractionDigits = 0; f.minimumFractionDigits = 0
        return "\(f.string(from: NSNumber(value: value.rounded())) ?? "0") CUP"
    }
    static func number(_ value: Double, digits: Int = 2) -> String {
        let f = NumberFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.numberStyle = .decimal
        f.maximumFractionDigits = digits; f.minimumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? "0"
    }
    static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        return Double(trimmed)
    }
}

struct KeyValueRow: View {
    let title: String
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundColor(.secondary)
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
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 26).padding(.horizontal, 18)
        .accessibilityElement(children: .combine)
    }
}

struct ErrorBanner: View {
    @EnvironmentObject var store: BusinessStore
    var body: some View {
        if let error = store.lastError {
            Text(error).font(.footnote).foregroundColor(.orange).padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

struct HomeView: View {
    let openInventory: () -> Void

    private enum Destination: String, Identifiable {
        case purchase, product, order, simulator
        var id: String { rawValue }
    }

    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var destination: Destination?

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
            result.reserved += held
            result.available += BusinessRules.availableStock(quantity: product.qty, sold: product.sold, reserved: held)
        }
    }
    private var receivable: Double { store.data.orders.filter { !["cancelado", "entregado"].contains($0.status) }.reduce(0) { $0 + $1.balance } }
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    var body: some View {
        let profits = salesSummary
        let stock = stockSummary
        let capital = invested
        let outstanding = receivable
        return NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ErrorBanner()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GANANCIA BRUTA REGISTRADA").font(.caption.weight(.bold)).foregroundColor(.secondary)
                        Text(UIFormat.cup(profits.total))
                            .font(.system(size: 30, weight: .bold, design: .rounded)).foregroundColor(.primary)
                            .contentShape(Rectangle())
                            .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.standard, value: profits.total)
                        Text("Este mes: \(UIFormat.cup(profits.month))").font(.subheadline).foregroundColor(.secondary)
                        Text("Solo ventas anotadas; no incluye otros gastos.").font(.caption).foregroundColor(.secondary)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Ganancia bruta registrada, \(UIFormat.cup(profits.total)). Este mes, \(UIFormat.cup(profits.month)). No incluye otros gastos.")

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        MetricCard(title: "Capital en stock", value: UIFormat.cup(capital))
                        MetricCard(title: "Unidades disponibles", value: "\(stock.available)")
                        MetricCard(title: "Por cobrar", value: UIFormat.cup(outstanding))
                        MetricCard(title: "Reservadas", value: "\(stock.reserved)")
                    }
                    .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: stock.available)
                    .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: outstanding)

                    if store.data.config.goal > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Meta mensual").font(.headline)
                                Spacer()
                                Text("\(Int(min(100, max(0, profits.month / store.data.config.goal * 100))))%")
                                    .font(.caption.weight(.semibold)).foregroundColor(AppTheme.accent)
                            }
                            ProgressView(value: min(1, max(0, profits.month / store.data.config.goal)))
                                .tint(AppTheme.accent)
                                .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.standard, value: profits.month)
                            Text("\(UIFormat.cup(profits.month)) de \(UIFormat.cup(store.data.config.goal))")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding(14).background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        Label("Asesor del negocio", systemImage: store.protectedLoadFailure ? "exclamationmark.triangle.fill" : "lightbulb")
                            .font(.headline).foregroundColor(store.protectedLoadFailure ? .orange : AppTheme.accent)
                        Text(adviceText).font(.subheadline)
                        Text("Basado solo en tus registros; confirma los precios locales antes de decidir.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityElement(children: .combine)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Acciones rápidas").font(.headline)
                        Text("Lo más frecuente, sin tener que buscarlo en las pestañas.")
                            .font(.subheadline).foregroundColor(.secondary)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            QuickActionCard(title: "Nueva compra", subtitle: "Registrar paquete", symbol: "shippingbox", motionEnabled: motionEnabled, action: { open(.purchase) })
                            QuickActionCard(title: "Añadir producto", subtitle: "Actualizar inventario", symbol: "plus.square", motionEnabled: motionEnabled, action: { open(.product) })
                            QuickActionCard(title: "Nuevo pedido", subtitle: "Reservar unidades", symbol: "doc.badge.plus", motionEnabled: motionEnabled, action: { open(.order) })
                            QuickActionCard(title: "Simulador", subtitle: "Evaluar una compra", symbol: "function", motionEnabled: motionEnabled, action: { open(.simulator) })
                            QuickActionCard(title: "Registrar venta", subtitle: "Buscar producto en inventario", symbol: "cart", motionEnabled: motionEnabled, action: openInventory)
                        }
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .background(Color(.systemBackground).ignoresSafeArea())
            .navigationTitle("Reventa Cuba")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Text("1 USD = \(UIFormat.number(store.data.config.rate, digits: 0)) CUP").font(.caption.weight(.semibold)) } }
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

    private var adviceText: String {
        if store.protectedLoadFailure { return "Los datos locales están protegidos porque no se pudieron leer. Importa una copia válida antes de guardar." }
        if store.data.products.isEmpty { return "Aún no hay productos registrados. Empieza anotando compras y precios locales observados." }
        if store.data.products.contains(where: { $0.marketPriceCUP <= 0 }) { return "Hay productos sin precio local observado. La app no inventará ese dato; registra lo que veas en tu mercado." }
        if store.data.products.contains(where: { $0.marketPriceUpdatedAt.isEmpty }) { return "Hay precios antiguos o importados sin fecha; confirma si siguen vigentes." }
        return "Revisa ventas y existencias con frecuencia. Las recomendaciones no predicen la demanda futura."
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
                    Text(title).font(.subheadline.weight(.semibold)).foregroundColor(.primary)
                    Text(subtitle).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title.uppercased()).font(.caption2.weight(.bold)).foregroundColor(.secondary)
            Text(value).font(.headline.weight(.bold)).minimumScaleFactor(0.7).lineLimit(2)
        }.frame(maxWidth: .infinity, minHeight: 72, alignment: .leading).padding(12)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 15))
    }
}

struct StatusBadge: View {
    let title: String
    let color: Color

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .foregroundColor(color)
            .background(color.opacity(0.14), in: Capsule())
            .accessibilityLabel("Estado: \(title)")
    }
}

struct PurchasesView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var searchText = ""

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
        if saved { AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound) }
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
                        Text("\(purchase.items.count) productos · \(purchase.weightLb.map { UIFormat.number($0, digits: 4) + " lb" + (purchase.weightIsEstimate ? " estimadas" : " reales") } ?? "sin peso registrado") · \(purchase.date)").font(.caption).foregroundColor(.secondary)
                        if purchase.totalCostCUP > 0 {
                            Text("Costo guardado: \(UIFormat.cup(purchase.totalCostCUP))").font(.subheadline.weight(.semibold))
                        } else {
                            Text("Costo histórico por producto: revisa Inventario.").font(.subheadline.weight(.semibold))
                        }
                        if purchase.legacySnapshot { Text("Compra histórica: no se recalculó con las nuevas reglas; los costos de cada producto se conservan.").font(.caption).foregroundColor(.orange) }
                        if purchase.status != "recibida" {
                            Button("Marcar como recibida") { markReceived(purchase.id) }
                                .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        if purchase.status != "recibida" {
                            Button { markReceived(purchase.id) } label: { Label("Recibida", systemImage: "checkmark.circle") }
                                .tint(.green)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "Compra o artículo")
            .navigationTitle("Compras")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Nueva", systemImage: "plus") } } }
            .sheet(isPresented: $showAdd) { PurchaseFormView() }
        }.navigationViewStyle(.stack)
    }
}
