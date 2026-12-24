import SwiftUI

private struct DraftLine: Identifiable {
    var id = UUID()
    var name = ""
    var price = ""
    var currency = "USD"
    var quantity = "1"
    var marketPrice = ""
    var weightTier = ""

    func item() -> PurchaseItem? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let priceValue = UIFormat.parse(price), priceValue > 0,
              let q = Int(quantity), q > 0,
              let tier = WeightTier(rawValue: weightTier) else { return nil }
        let observed = marketPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : (UIFormat.parse(marketPrice) ?? -1)
        guard observed >= 0 else { return nil }
        return PurchaseItem(name: name.trimmingCharacters(in: .whitespacesAndNewlines), price: priceValue,
                            currency: currency, qty: q, marketPriceCUP: observed, weightTier: tier)
    }
}

private struct PurchaseLineEditor: View {
    @Binding var line: DraftLine
    let index: Int
    let removable: Bool
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Producto \(index + 1)").font(.headline)
                Spacer()
                if removable { Button(role: .destructive, action: remove) { Image(systemName: "trash") } }
            }
            TextField("Nombre", text: $line.name)
            HStack {
                TextField("Precio por unidad", text: $line.price).keyboardType(.decimalPad)
                Picker("Moneda", selection: $line.currency) { Text("USD").tag("USD"); Text("CUP").tag("CUP") }.pickerStyle(.segmented).frame(maxWidth: 130)
            }
            TextField("Cantidad de unidades", text: $line.quantity).keyboardType(.numberPad)
            TextField("Precio local observado por unidad (opcional)", text: $line.marketPrice).keyboardType(.decimalPad)
            Picker("Peso estimado por unidad", selection: $line.weightTier) {
                Text("Seleccionar categoría").tag("")
                ForEach(WeightTier.allCases) { tier in Text(tier.rawValue).tag(tier.rawValue) }
            }
        }
        .textInputAutocapitalization(.sentences)
        .padding(.vertical, 5)
    }
}

struct PurchaseFormView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.dismiss) private var dismiss
    @State private var purchaseName = ""
    @State private var actualWeight = ""
    @State private var lines = [DraftLine()]

    var body: some View {
        NavigationView {
            Form {
                Section("Paquete") {
                    TextField("Nombre de la compra", text: $purchaseName)
                    TextField("Peso REAL del paquete en lb (opcional)", text: $actualWeight).keyboardType(.decimalPad)
                    Text("Si lo sabes, se usa para calcular el flete total. Si no, se estima sumando el peso por unidad de cada producto × cantidad.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Artículos del paquete") {
                    ForEach(lines.indices, id: \.self) { index in
                        PurchaseLineEditor(line: $lines[index], index: index, removable: lines.count > 1) {
                            let id = lines[index].id
                            lines.removeAll { $0.id == id }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { lines.append(DraftLine()) } label: { Label("Añadir otro producto", systemImage: "plus.circle") }
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label("Antes debes configurar los pesos orientativos de las categorías en Ajustes.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    ErrorBanner()
                }
            }
            .navigationTitle("Nueva compra")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!canSave))
        }.navigationViewStyle(.stack)
    }
    private var validLines: [PurchaseItem] { lines.compactMap { $0.item() } }
    private var canSave: Bool {
        !purchaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validLines.count == lines.count && store.data.config.weightEstimates.complete
    }
    private func save() {
        let packageWeight = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : UIFormat.parse(actualWeight)
        if !actualWeight.isEmpty && packageWeight == nil { return }
        if store.addPurchase(name: purchaseName.trimmingCharacters(in: .whitespacesAndNewlines), packageWeightLb: packageWeight, items: validLines) { dismiss() }
    }
}

struct SimulatorView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.dismiss) private var dismiss
    @State private var lines = [DraftLine()]
    @State private var targetProfit = ""

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Text("Simula el paquete completo. El flete se calcula por libra y se distribuye por el peso estimado de cada unidad y su cantidad.").font(.footnote).foregroundColor(.secondary)
                    Text("Las categorías son estimaciones tuyas, no pesos medidos. No se usa un precio de mercado inventado.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Productos a simular") {
                    ForEach(lines.indices, id: \.self) { index in
                        PurchaseLineEditor(line: $lines[index], index: index, removable: lines.count > 1) {
                            let id = lines[index].id
                            lines.removeAll { $0.id == id }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { lines.append(DraftLine()) } label: { Label("Añadir producto", systemImage: "plus.circle") }
                }
                Section("Objetivo (opcional)") {
                    TextField("Ganancia mínima deseada para este lote, CUP", text: $targetProfit).keyboardType(.decimalPad)
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label("Configura estimaciones para ligero, normal y pesado en Ajustes antes de simular.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    } else {
                        resultView
                    }
                    ErrorBanner()
                }
            }
            .navigationTitle("Simulador de compra")
            .navigationBarItems(leading: Button("Cerrar") { dismiss() })
        }.navigationViewStyle(.stack)
    }

    @ViewBuilder private var resultView: some View {
        if let items = parsedItems, let result = try? BusinessRules.calculate(items: items, actualPackageWeightLb: nil, config: store.data.config) {
            VStack(alignment: .leading, spacing: 10) {
                KeyValueRow(title: "Peso estimado del paquete", value: "\(UIFormat.number(result.estimatedWeightLb)) lb")
                KeyValueRow(title: "Envío estimado", value: UIFormat.cup(result.shippingCUP))
                KeyValueRow(title: "Costo total estimado", value: UIFormat.cup(result.totalCUP))
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    let cost = result.itemUnitCosts[index]
                    let totalMarket = item.marketPriceCUP > 0 ? item.marketPriceCUP * Double(item.qty) : 0
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(item.name) ×\(item.qty)").font(.subheadline.weight(.semibold))
                        Text("Costo/u \(UIFormat.cup(cost)) · Equilibrio: \(UIFormat.cup(cost))").font(.caption).foregroundColor(.secondary)
                        if item.marketPriceCUP > 0 {
                            Text("Ganancia estimada del lote: \(UIFormat.cup(totalMarket - cost * Double(item.qty))) · \(BusinessRules.verdict(cost: cost, market: item.marketPriceCUP))")
                                .font(.caption)
                        } else {
                            Text("Falta precio local observado: se muestra el costo, no un veredicto de rentabilidad.").font(.caption).foregroundColor(.orange)
                        }
                    }.padding(.vertical, 5)
                }
                if items.allSatisfy({ $0.marketPriceCUP > 0 }) {
                    let revenue = items.reduce(0.0) { $0 + $1.marketPriceCUP * Double($1.qty) }
                    let profit = revenue - result.totalCUP
                    let target = max(0, UIFormat.parse(targetProfit) ?? 0)
                    let maxMerchandiseSpend = revenue - result.shippingCUP - target
                    Divider()
                    KeyValueRow(title: "Ganancia estimada del paquete", value: UIFormat.cup(profit))
                    let maxTitle = target > 0 ? "Costo máximo de artículos para la meta" : "Costo máximo para no perder"
                    KeyValueRow(title: maxTitle, value: UIFormat.cup(max(0, maxMerchandiseSpend)))
                    if maxMerchandiseSpend < 0 { Text("Con estos precios y envío, la meta no se alcanza ni comprando los artículos gratis.").font(.caption).foregroundColor(.orange) }
                }
            }
        } else {
            Text("Completa nombre, precio, cantidad y categoría de peso para ver el cálculo.").font(.footnote).foregroundColor(.secondary)
        }
    }

    private var parsedItems: [PurchaseItem]? {
        guard lines.count > 0, lines.allSatisfy({ $0.item() != nil }) else { return nil }
        return lines.compactMap { $0.item() }
    }
}
