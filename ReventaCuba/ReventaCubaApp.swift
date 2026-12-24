import SwiftUI

@main
struct ReventaCubaApp: App {
    @StateObject private var store = BusinessStore()
    var body: some Scene {
        WindowGroup { RootTabs().environmentObject(store).preferredColorScheme(.dark) }
    }
}

struct RootTabs: View {
    var body: some View {
        TabView {
            HomeView().tabItem { Label("Inicio", systemImage: "house") }
            PurchasesView().tabItem { Label("Compras", systemImage: "shippingbox") }
            InventoryView().tabItem { Label("Inventario", systemImage: "square.grid.2x2") }
            OrdersView().tabItem { Label("Pedidos", systemImage: "doc.text") }
            SettingsView().tabItem { Label("Ajustes", systemImage: "gearshape") }
        }
        .tint(.white)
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
    @EnvironmentObject var store: BusinessStore
    @State private var showSimulator = false
    private var grossProfit: Double { store.data.sales.filter { !$0.demo }.reduce(0) { $0 + $1.profit } }
    private var monthProfit: Double {
        let month = String(DateStamp.today.prefix(7))
        return store.data.sales.filter { !$0.demo && $0.date.hasPrefix(month) }.reduce(0) { $0 + $1.profit }
    }
    private var invested: Double {
        store.data.products.filter(\.arrived).reduce(0) { total, p in
            total + p.costCUP * Double(max(0, p.qty - p.sold))
        }
    }
    private var reserved: Int { store.data.products.reduce(0) { $0 + BusinessRules.reserved(productID: $1.id, orders: store.data.orders) } }
    private var available: Int { store.data.products.reduce(0) { $0 + BusinessRules.available(product: $1, orders: store.data.orders) } }
    private var receivable: Double { store.data.orders.filter { !["cancelado", "entregado"].contains($0.status) }.reduce(0) { $0 + $1.balance } }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ErrorBanner()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GANANCIA BRUTA REGISTRADA").font(.caption.weight(.bold)).foregroundColor(.black.opacity(0.65))
                        Text(UIFormat.cup(grossProfit)).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundColor(.black)
                        Text("Este mes: \(UIFormat.cup(monthProfit))").font(.subheadline).foregroundColor(.black.opacity(0.75))
                        Text("Solo ventas anotadas; no incluye otros gastos.").font(.caption).foregroundColor(.black.opacity(0.65))
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.white, in: RoundedRectangle(cornerRadius: 18))

                    HStack(spacing: 10) {
                        MetricCard(title: "Capital en stock", value: UIFormat.cup(invested))
                        MetricCard(title: "Unidades disponibles", value: "\(available)")
                    }
                    HStack(spacing: 10) {
                        MetricCard(title: "Por cobrar", value: UIFormat.cup(receivable))
                        MetricCard(title: "Reservadas", value: "\(reserved)")
                    }

                    if store.data.config.goal > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Meta mensual").font(.headline)
                            ProgressView(value: min(1, max(0, monthProfit / store.data.config.goal)) )
                            Text("\(UIFormat.cup(monthProfit)) de \(UIFormat.cup(store.data.config.goal))")
                                .font(.caption).foregroundColor(.secondary)
                        }.padding(14).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    }

                    VStack(alignment: .leading, spacing: 9) {
                        Text("Asesor del negocio").font(.headline)
                        Text(adviceText).font(.subheadline)
                        Text("Basado solo en tus registros; confirma los precios locales antes de decidir.")
                            .font(.caption).foregroundColor(.secondary)
                    }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Acciones rápidas").font(.headline)
                        Text("Usa las pestañas inferiores para registrar compras, revisar inventario y gestionar pedidos.")
                            .font(.subheadline).foregroundColor(.secondary)
                        Button { showSimulator = true } label: { Label("Abrir simulador de compra", systemImage: "function") }
                            .buttonStyle(.borderedProminent).tint(.white).foregroundColor(.black)
                    }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }.padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Reventa Cuba")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Text("1 USD = \(UIFormat.number(store.data.config.rate, digits: 0)) CUP").font(.caption.weight(.semibold)) } }
            .sheet(isPresented: $showSimulator) { SimulatorView() }
        }.navigationViewStyle(.stack)
    }

    private var adviceText: String {
        if store.protectedLoadFailure { return "Los datos locales están protegidos porque no se pudieron leer. Importa una copia válida antes de guardar." }
        if store.data.products.isEmpty { return "Aún no hay productos registrados. Empieza anotando compras y precios locales observados." }
        if store.data.products.contains(where: { $0.marketPriceCUP <= 0 }) { return "Hay productos sin precio local observado. La app no inventará ese dato; registra lo que veas en tu mercado." }
        if store.data.products.contains(where: { $0.marketPriceUpdatedAt.isEmpty }) { return "Hay precios antiguos o importados sin fecha; confirma si siguen vigentes." }
        return "Revisa ventas y existencias con frecuencia. Las recomendaciones no predicen la demanda futura."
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

struct PurchasesView: View {
    @EnvironmentObject var store: BusinessStore
    @State private var showAdd = false
    var body: some View {
        NavigationView {
            List {
                if store.protectedLoadFailure { ErrorBanner() }
                ForEach(store.data.purchases) { purchase in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Text(purchase.name).font(.headline); Spacer(); Text(purchase.status == "recibida" ? "Recibida" : "En camino").font(.caption).padding(6).background(Color.white.opacity(0.1), in: Capsule()) }
                        Text("\(purchase.items.count) productos · \(purchase.weightLb.map { UIFormat.number($0) + " lb" + (purchase.weightIsEstimate ? " estimadas" : " reales") } ?? "sin peso registrado") · \(purchase.date)").font(.caption).foregroundColor(.secondary)
                        if purchase.totalCostCUP > 0 {
                            Text("Costo guardado: \(UIFormat.cup(purchase.totalCostCUP))").font(.subheadline.weight(.semibold))
                        } else {
                            Text("Costo histórico por producto: revisa Inventario.").font(.subheadline.weight(.semibold))
                        }
                        if purchase.legacySnapshot { Text("Compra histórica: no se recalculó con las nuevas reglas; los costos de cada producto se conservan.").font(.caption).foregroundColor(.orange) }
                        if purchase.status != "recibida" {
                            Button("Marcar como recibida") { _ = store.markPurchaseReceived(purchase.id) }.buttonStyle(.bordered)
                        }
                    }.padding(.vertical, 4)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Compras")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Nueva", systemImage: "plus") } } }
            .sheet(isPresented: $showAdd) { PurchaseFormView() }
        }.navigationViewStyle(.stack)
    }
}
