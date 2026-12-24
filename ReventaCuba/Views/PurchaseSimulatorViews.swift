import SwiftUI

private struct DraftLine: Identifiable {
    var id = UUID()
    var name = ""
    var price = ""
    var currency = "USD"
    var quantity = "1" // number of packages/listed units
    var piecesPerUnit = "1"
    var marketPrice = ""
    var weightTier = ""

    func item() -> PurchaseItem? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let priceValue = UIFormat.parse(price), priceValue > 0,
              let q = Int(quantity), q > 0,
              let pieces = Int(piecesPerUnit), pieces > 0,
              let tier = WeightTier(rawValue: weightTier) else { return nil }
        let observed = marketPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : (UIFormat.parse(marketPrice) ?? -1)
        guard observed >= 0 else { return nil }
        return PurchaseItem(name: name.trimmingCharacters(in: .whitespacesAndNewlines), price: priceValue,
                            currency: currency, qty: q, piecesPerUnit: pieces,
                            marketPriceCUP: observed, weightTier: tier)
    }
}

private struct PurchaseLineEditor: View {
    @Binding var line: DraftLine
    let index: Int
    let removable: Bool
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("Producto \(index + 1)")
                    .font(.headline)
                Spacer(minLength: 8)
                if removable {
                    Button(role: .destructive, action: remove) {
                        Label("Eliminar", systemImage: "trash")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityLabel("Eliminar producto \(index + 1)")
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("NOMBRE DEL PRODUCTO")
                TextField("Ej. camisa", text: $line.name)
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("PRECIO POR PAQUETE / UNIDAD")
                    TextField("0.00", text: $line.price)
                        .keyboardType(.decimalPad)
                        .frame(minWidth: 72)
                }
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("MONEDA")
                    Picker("Moneda", selection: $line.currency) {
                        Text("USD").tag("USD")
                        Text("CUP").tag("CUP")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 150)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("CANTIDAD · PAQUETES")
                TextField("Cantidad de paquetes", text: $line.quantity)
                    .keyboardType(.numberPad)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("PIEZAS DENTRO DE CADA PAQUETE")
                TextField("1 si es una sola pieza", text: $line.piecesPerUnit)
                    .keyboardType(.numberPad)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("PRECIO LOCAL OBSERVADO · OPCIONAL")
                TextField("CUP por paquete", text: $line.marketPrice)
                    .keyboardType(.decimalPad)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("PESO ESTIMADO POR PIEZA · lb")
                HStack {
                    Text("Categoría")
                        .foregroundColor(.secondary)
                    Spacer()
                    Picker("Categoría de peso", selection: $line.weightTier) {
                        Text("Elegir").tag("")
                        ForEach(WeightTier.allCases) { tier in
                            Text(tier.rawValue == "Normal" ? "Normal · mediano" : tier.rawValue).tag(tier.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
        .textInputAutocapitalization(.sentences)
        .padding(16)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.06), lineWidth: 1))
        .padding(.vertical, 7)
        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PurchaseFormView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var purchaseName = ""
    @State private var actualWeight = ""
    @State private var lines = [DraftLine()]

    var body: some View {
        NavigationView {
            Form {
                Section("Paquete") {
                    TextField("Nombre de la compra", text: $purchaseName)
                    TextField("Peso REAL del paquete (lb) · opcional", text: $actualWeight).keyboardType(.decimalPad)
                    if !actualWeightValid { Text("El peso real debe ser mayor que cero; si no lo sabes, déjalo vacío.").font(.caption).foregroundColor(.orange) }
                    Text("Si lo sabes, el peso real en lb se usa para el flete total. Si no, se estima: lb por pieza × piezas por paquete × paquetes.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Artículos del paquete") {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1) {
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.removeAll { $0.id == line.id } }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.append(DraftLine()) } } label: { Label("Añadir otro producto", systemImage: "plus.circle") }
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label("Antes debes configurar los pesos orientativos de las categorías en Ajustes.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    ErrorBanner()
                }
            }
            .keyboardDismissToolbar()
            .navigationTitle("Nueva compra")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!canSave))
        }.navigationViewStyle(.stack)
    }
    private func binding(for id: UUID) -> Binding<DraftLine> {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return .constant(DraftLine()) }
        return $lines[index]
    }

    private var validLines: [PurchaseItem] { lines.compactMap { $0.item() } }
    private var actualWeightValid: Bool {
        actualWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (UIFormat.parse(actualWeight).map { $0.isFinite && $0 > 0 } ?? false)
    }
    private var canSave: Bool {
        !purchaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validLines.count == lines.count &&
            store.data.config.weightEstimates.complete && actualWeightValid
    }
    private func save() {
        let trimmed = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        let packageWeight = trimmed.isEmpty ? nil : UIFormat.parse(trimmed)
        guard actualWeightValid else { return }
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            saved = store.addPurchase(name: purchaseName.trimmingCharacters(in: .whitespacesAndNewlines),
                                      packageWeightLb: packageWeight, items: validLines)
        }
        if saved {
            AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
            dismiss()
        }
    }
}

struct SimulatorView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var lines = [DraftLine()]
    @State private var targetProfit = ""

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Text("Cantidad significa paquetes. Indica cuántas piezas trae cada paquete; el peso por pieza (lb) se multiplica por piezas y paquetes.").font(.footnote).foregroundColor(.secondary)
                    Text("Los pesos son estimaciones tuyas, no mediciones. Sin precio local observado, no inventamos uno.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Productos a simular") {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1) {
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.removeAll { $0.id == line.id } }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.append(DraftLine()) } } label: { Label("Añadir producto", systemImage: "plus.circle") }
                }
                Section("Objetivo (opcional)") {
                    TextField("Ganancia mínima deseada para este lote, CUP", text: $targetProfit).keyboardType(.decimalPad)
                    if !targetProfitValid { Text("La meta debe ser un número igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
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
            .keyboardDismissToolbar()
            .navigationTitle("Simulador de compra")
            .navigationBarItems(leading: Button("Cerrar") { dismiss() })
        }.navigationViewStyle(.stack)
    }

    private func binding(for id: UUID) -> Binding<DraftLine> {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return .constant(DraftLine()) }
        return $lines[index]
    }

    private var targetProfitValid: Bool {
        let trimmed = targetProfit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (UIFormat.parse(trimmed).map { $0.isFinite && $0 >= 0 } ?? false)
    }

    @ViewBuilder private var resultView: some View {
        if !targetProfitValid {
            Text("Corrige la meta para ver el cálculo completo.").font(.footnote).foregroundColor(.orange)
        } else if let items = parsedItems, let result = try? BusinessRules.calculate(items: items, actualPackageWeightLb: nil, config: store.data.config) {
            VStack(alignment: .leading, spacing: 12) {
                KeyValueRow(title: "Peso estimado del envío", value: "\(UIFormat.number(result.shippingWeightLb, digits: 4)) lb")
                if result.shippingWeightLb > 1.5 {
                    Text("El estimado supera 1.5 lb, por encima de tu rango habitual. Revisa peso por pieza, piezas por paquete y cantidad; no se bloquea el cálculo.")
                        .font(.footnote).foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                KeyValueRow(title: "Tarifa configurada", value: "\(UIFormat.number(store.data.config.taxPerLb)) USD/lb")
                KeyValueRow(title: "Tasa configurada", value: "\(UIFormat.number(store.data.config.rate, digits: 0)) CUP/USD")
                Text("Flete = \(UIFormat.number(result.shippingWeightLb, digits: 4)) lb × \(UIFormat.number(store.data.config.taxPerLb)) USD/lb × \(UIFormat.number(store.data.config.rate, digits: 0)) CUP/USD = \(UIFormat.cup(result.shippingCUP))")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                KeyValueRow(title: "Flete total estimado del envío", value: UIFormat.cup(result.shippingCUP))
                KeyValueRow(title: "Costo total del lote", value: UIFormat.cup(result.totalCUP))
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    let cost = result.itemUnitCosts[index]
                    let articlePackageCUP = BusinessRules.lineValue(price: item.price, currency: item.currency,
                                                                    rate: store.data.config.rate, quantity: 1)
                    let freightPackageCUP = result.itemShippingShares[index] / Double(max(1, item.qty))
                    let unitProfit = item.marketPriceCUP - cost
                    let lotProfit = unitProfit * Double(item.qty)
                    let outcome = unitProfit < -0.005 ? "Pérdida" : (unitProfit > 0.005 ? "Ganancia" : "En equilibrio")
                    let pieceWeightLb = item.weightTier.flatMap { store.data.config.weightEstimates.pounds(for: $0) } ?? 0
                    let packageWeightLb = pieceWeightLb * Double(item.piecesPerUnit)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("\(item.name) · \(item.qty) paquete(s)").font(.subheadline.weight(.semibold))
                        KeyValueRow(title: "Peso estimado por pieza", value: "\(UIFormat.number(pieceWeightLb, digits: 4)) lb")
                        KeyValueRow(title: "Piezas dentro de cada paquete", value: "\(item.piecesPerUnit)")
                        KeyValueRow(title: "Peso estimado por paquete", value: "\(UIFormat.number(packageWeightLb, digits: 4)) lb")
                        KeyValueRow(title: "Costo del producto / paquete", value: UIFormat.cup(articlePackageCUP))
                        KeyValueRow(title: "Flete asignado / paquete", value: UIFormat.cup(freightPackageCUP))
                        KeyValueRow(title: "Costo total y punto de equilibrio / paquete", value: UIFormat.cup(cost))
                        if item.marketPriceCUP > 0 {
                            KeyValueRow(title: "Precio local observado / paquete", value: UIFormat.cup(item.marketPriceCUP))
                            Text("\(outcome): \(UIFormat.cup(unitProfit)) por paquete · \(UIFormat.cup(lotProfit)) por lote · \(BusinessRules.verdict(cost: cost, market: item.marketPriceCUP))")
                                .font(.caption.weight(.medium))
                                .foregroundColor(unitProfit < -0.005 ? .red : (unitProfit > 0.005 ? .green : .secondary))
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Falta precio local observado; se muestra costo y punto de equilibrio, no un precio de mercado inventado.")
                                .font(.caption).foregroundColor(.orange)
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    .padding(.vertical, 3)
                }
                if items.allSatisfy({ $0.marketPriceCUP > 0 }) {
                    let revenue = items.reduce(0.0) { $0 + $1.marketPriceCUP * Double($1.qty) }
                    let profit = revenue - result.totalCUP
                    let target = max(0, UIFormat.parse(targetProfit) ?? 0)
                    let maxMerchandiseSpend = revenue - result.shippingCUP - target
                    Divider()
                    KeyValueRow(title: "Resultado estimado del lote", value: UIFormat.cup(profit))
                        .foregroundColor(profit < -0.005 ? .red : (profit > 0.005 ? .green : .secondary))
                    let maxTitle = target > 0 ? "Costo máximo de artículos para la meta" : "Costo máximo para no perder"
                    KeyValueRow(title: maxTitle, value: UIFormat.cup(max(0, maxMerchandiseSpend)))
                    if maxMerchandiseSpend < 0 { Text("Con estos precios y envío, la meta no se alcanza ni comprando los artículos gratis.").font(.caption).foregroundColor(.orange) }
                }
            }
        } else {
            Text("Completa nombre, precio por paquete, paquetes, piezas por paquete y categoría por pieza para ver el cálculo.").font(.footnote).foregroundColor(.secondary)
        }
    }

    private var parsedItems: [PurchaseItem]? {
        guard lines.count > 0, lines.allSatisfy({ $0.item() != nil }) else { return nil }
        return lines.compactMap { $0.item() }
    }
}
