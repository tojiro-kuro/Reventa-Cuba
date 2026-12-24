import SwiftUI

private struct DraftLine: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var price = ""
    var currency = "USD"
    var priceIsPerPiece = false
    var quantity = "1" // number of selected purchase units
    var quantityIsPieces = false
    var piecesPerUnit = "1"
    var marketPrice = ""
    var weightTier = ""
    var customWeightLbPerPiece = ""
    var manualShippingCUPPerPiece = ""

    enum CodingKeys: String, CodingKey { case id, name, price, currency, priceIsPerPiece, quantity, quantityIsPieces, piecesPerUnit, marketPrice, weightTier, customWeightLbPerPiece, manualShippingCUPPerPiece }

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        price = try c.decodeIfPresent(String.self, forKey: .price) ?? ""
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "USD"
        priceIsPerPiece = try c.decodeIfPresent(Bool.self, forKey: .priceIsPerPiece) ?? false
        quantity = try c.decodeIfPresent(String.self, forKey: .quantity) ?? "1"
        quantityIsPieces = try c.decodeIfPresent(Bool.self, forKey: .quantityIsPieces) ?? false
        piecesPerUnit = try c.decodeIfPresent(String.self, forKey: .piecesPerUnit) ?? "1"
        marketPrice = try c.decodeIfPresent(String.self, forKey: .marketPrice) ?? ""
        weightTier = try c.decodeIfPresent(String.self, forKey: .weightTier) ?? ""
        customWeightLbPerPiece = try c.decodeIfPresent(String.self, forKey: .customWeightLbPerPiece) ?? ""
        manualShippingCUPPerPiece = try c.decodeIfPresent(String.self, forKey: .manualShippingCUPPerPiece) ?? ""
    }

    func item() -> PurchaseItem? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let enteredPrice = UIFormat.parse(price), enteredPrice > 0,
              let q = Int(quantity), q > 0 else { return nil }
        let enteredPieces = quantityIsPieces ? 1 : (Int(piecesPerUnit) ?? 0)
        guard enteredPieces > 0 else { return nil }
        let pieces = enteredPieces
        let packagePrice = priceIsPerPiece ? enteredPrice * Double(pieces) : enteredPrice
        guard packagePrice.isFinite, packagePrice > 0 else { return nil }
        let customText = customWeightLbPerPiece.trimmingCharacters(in: .whitespacesAndNewlines)
        let customWeight = customText.isEmpty ? nil : UIFormat.parse(customText)
        let tier = weightTier == "custom" ? nil : WeightTier(rawValue: weightTier)
        guard tier != nil || (customWeight.map { $0.isFinite && $0 > 0 } ?? false) else { return nil }
        let freightText = manualShippingCUPPerPiece.trimmingCharacters(in: .whitespacesAndNewlines)
        let manualFreight = freightText.isEmpty ? nil : UIFormat.parse(freightText)
        guard manualFreight.map({ $0.isFinite && $0 >= 0 }) ?? true else { return nil }
        let observed = marketPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : (UIFormat.parse(marketPrice) ?? -1)
        guard observed.isFinite, observed >= 0 else { return nil }
        return PurchaseItem(name: name.trimmingCharacters(in: .whitespacesAndNewlines), price: packagePrice,
                            currency: currency, qty: q, piecesPerUnit: pieces,
                            marketPriceCUP: observed, weightTier: tier,
                            customWeightLbPerPiece: tier == nil ? customWeight : nil,
                            manualShippingCUPPerPiece: manualFreight)
    }
}

private struct PurchaseFormDraft: Codable {
    var purchaseName: String
    var actualWeight: String
    var lines: [DraftLine]
    var manualShippingCUP: String? = nil
}

private struct PurchaseLineEditor: View {
    @Binding var line: DraftLine
    let index: Int
    let removable: Bool
    let marketPriceUnit: String
    let motionEnabled: Bool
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
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Eliminar producto \(index + 1)")
                    .accessibilityHint("Quita este artículo del formulario actual; no borra productos guardados.")
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Nombre del producto")
                TextField("Ej. camisa", text: $line.name)
                    .keyboardType(.default)
            }

            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Costo de compra")
                HStack(alignment: .center, spacing: 12) {
                    TextField("0.00", text: $line.price)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel(line.quantityIsPieces || line.priceIsPerPiece ? "Costo de compra por pieza" : "Costo de compra por paquete")
                        .frame(minWidth: 72)
                    Picker("Moneda", selection: $line.currency) {
                        Text("USD").tag("USD")
                        Text("CUP").tag("CUP")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 150)
                }
                if line.quantityIsPieces {
                    Text("Costo ingresado por pieza")
                        .font(.caption).foregroundColor(.secondary)
                        .transition(.opacity)
                } else {
                    Picker("El costo es por", selection: $line.priceIsPerPiece) {
                        Text("Paquete").tag(false)
                        Text("Pieza").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Cómo compras este producto")
                Picker("Unidad de compra", selection: $line.quantityIsPieces) {
                    Text("Paquete").tag(false)
                    Text("Pieza").tag(true)
                }
                .pickerStyle(.segmented)
                fieldLabel(line.quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes")
                TextField(line.quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes", text: $line.quantity)
                    .keyboardType(.numberPad)
            }

            if !line.quantityIsPieces {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Piezas por paquete")
                    TextField("1 si es una sola pieza", text: $line.piecesPerUnit)
                        .keyboardType(.numberPad)
                    Text("Ejemplo: un paquete de 12 pinzas = 12 piezas aquí.")
                        .font(.caption).foregroundColor(.secondary)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if let summary = sellablePiecesSummary {
                Text(summary)
                    .font(.caption.weight(.medium)).foregroundColor(.secondary)
                    .accessibilityLabel(summary)
                    .transition(.opacity)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Precio local observado · opcional")
                TextField("CUP por \(marketPriceUnit)", text: $line.marketPrice)
                    .keyboardType(.decimalPad)
                Text("Ejemplo: 650 CUP por pieza.")
                    .font(.caption).foregroundColor(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Peso estimado por pieza · lb")
                HStack {
                    Text("Categoría")
                        .foregroundColor(.secondary)
                    Spacer()
                    Picker("Categoría de peso", selection: $line.weightTier) {
                        Text("Elegir").tag("")
                        ForEach(WeightTier.allCases) { tier in
                            Text(tier.rawValue == "Normal" ? "Normal · mediano" : tier.rawValue).tag(tier.rawValue)
                        }
                        Text("Personalizado").tag("custom")
                    }
                    .pickerStyle(.menu)
                }
                if line.weightTier == "custom" {
                    TextField("Peso personalizado por pieza · lb", text: $line.customWeightLbPerPiece)
                        .keyboardType(.decimalPad)
                    Text("Usa una referencia de la guía o del envío; no hace falta pesar cada artículo.")
                        .font(.caption).foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Flete manual por pieza · opcional · CUP")
                TextField("Vacío = reparto automático", text: $line.manualShippingCUPPerPiece)
                    .keyboardType(.decimalPad)
                Text("Si escribes un valor, Mercora lo usa para esta línea y reparte el resto del flete entre las demás por peso.")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .onChange(of: line.quantityIsPieces) { selected in
            if selected { line.priceIsPerPiece = true }
        }
        .animation(motionEnabled ? AppMotion.subtle : nil, value: line.quantityIsPieces)
        .textInputAutocapitalization(.sentences)
        .padding(16)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.06), lineWidth: 1))
        .padding(.vertical, 7)
        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
    }

    private var sellablePiecesSummary: String? {
        guard let quantity = Int(line.quantity), quantity > 0 else { return nil }
        if line.quantityIsPieces {
            return "\(quantity) \(quantity == 1 ? "pieza comprada" : "piezas compradas")"
        }
        guard let piecesPerPackage = Int(line.piecesPerUnit), piecesPerPackage > 0 else { return nil }
        let (pieces, overflow) = quantity.multipliedReportingOverflow(by: piecesPerPackage)
        guard !overflow else { return "La cantidad total de piezas excede el límite permitido." }
        let packageWord = quantity == 1 ? "paquete" : "paquetes"
        let piecesWord = piecesPerPackage == 1 ? "pieza" : "piezas"
        let sellableWord = pieces == 1 ? "pieza vendible" : "piezas vendibles"
        return "\(quantity) \(packageWord) × \(piecesPerPackage) \(piecesWord) = \(pieces) \(sellableWord)"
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
    @State private var manualShipping = ""
    @State private var lines = [DraftLine()]
    @State private var restoredDraft = false

    private let draftKey = "mercora.purchase-form.draft.v1"

    var body: some View {
        NavigationView {
            Form {
                Section("Paquete") {
                    TextField("Nombre de la compra", text: $purchaseName).keyboardType(.default)
                    TextField("Peso real/facturable del paquete (lb) · opcional", text: $actualWeight).keyboardType(.decimalPad)
                    if !actualWeightValid { Text("El peso real debe ser mayor que cero; si no lo sabes, déjalo vacío.").font(.caption).foregroundColor(.orange) }
                    TextField("Flete total del paquete (CUP) · opcional", text: $manualShipping).keyboardType(.decimalPad)
                    if !manualShippingValid { Text("El flete manual debe ser un número igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
                    Text("Si ingresas el flete en CUP, reemplaza la estimación monetaria. Si no, se calcula con el peso real o con la suma estimada por pieza.").font(.footnote).foregroundColor(.secondary)
                    Label(restoredDraft ? "Borrador recuperado. Tus cambios se guardan automáticamente en este iPhone." : "El borrador se guarda automáticamente en este iPhone.", systemImage: "checkmark.circle")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Artículos del paquete") {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1, marketPriceUnit: "pieza", motionEnabled: !reduceMotion && store.data.config.effects) {
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.removeAll { $0.id == line.id } }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.append(DraftLine()) } } label: { Label("Añadir otro producto", systemImage: "plus.circle") }
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label("Configura Ligero/Normal/Pesado en Ajustes o escribe un peso personalizado en cada producto.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    ErrorBanner()
                }
            }
            .keyboardDismissToolbar()
            .navigationTitle("Nueva compra")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!canSave))
            .onAppear(perform: restoreDraft)
            .onChange(of: purchaseName) { _ in persistDraft() }
            .onChange(of: actualWeight) { _ in persistDraft() }
            .onChange(of: manualShipping) { _ in persistDraft() }
            .onChange(of: lines) { _ in persistDraft() }
        }.navigationViewStyle(.stack)
    }
    private func restoreDraft() {
        guard let bytes = UserDefaults.standard.data(forKey: draftKey),
              let draft = try? JSONDecoder().decode(PurchaseFormDraft.self, from: bytes) else { return }
        purchaseName = draft.purchaseName
        actualWeight = draft.actualWeight
        manualShipping = draft.manualShippingCUP ?? ""
        lines = draft.lines.isEmpty ? [DraftLine()] : draft.lines
        restoredDraft = true
    }

    private func persistDraft() {
        let draft = PurchaseFormDraft(purchaseName: purchaseName, actualWeight: actualWeight, lines: lines, manualShippingCUP: manualShipping)
        guard let bytes = try? JSONEncoder().encode(draft) else { return }
        UserDefaults.standard.set(bytes, forKey: draftKey)
    }

    private func clearDraft() {
        UserDefaults.standard.removeObject(forKey: draftKey)
    }

    private func binding(for id: UUID) -> Binding<DraftLine> {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return .constant(DraftLine()) }
        return $lines[index]
    }

    private var validLines: [PurchaseItem] { lines.compactMap { $0.item() } }
    private var actualWeightValid: Bool {
        actualWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (UIFormat.parse(actualWeight).map { $0.isFinite && $0 > 0 } ?? false)
    }
    private var manualShippingValid: Bool {
        manualShipping.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (UIFormat.parse(manualShipping).map { $0.isFinite && $0 >= 0 } ?? false)
    }
    private var canSave: Bool {
        !purchaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validLines.count == lines.count &&
            actualWeightValid && manualShippingValid
    }
    private func save() {
        let trimmed = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        let packageWeight = trimmed.isEmpty ? nil : UIFormat.parse(trimmed)
        let freightText = manualShipping.trimmingCharacters(in: .whitespacesAndNewlines)
        let manualFreight = freightText.isEmpty ? nil : UIFormat.parse(freightText)
        guard actualWeightValid, manualShippingValid else { return }
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            saved = store.addPurchase(name: purchaseName.trimmingCharacters(in: .whitespacesAndNewlines),
                                      packageWeightLb: packageWeight, items: validLines, manualShippingCUP: manualFreight)
        }
        if saved {
            clearDraft()
            AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
            dismiss()
        }
    }
}

struct SimulatorView: View {
    @EnvironmentObject var store: BusinessStore
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var lines = [DraftLine()]
    @State private var targetProfit = ""
    @State private var actualWeight = ""
    @State private var manualShipping = ""

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Text("Puedes ingresar el costo por paquete o por pieza. Mercora convierte los importes a costo por pieza para que puedas comparar con el precio de venta.").font(.footnote).foregroundColor(.secondary)
                    Text("El peso total suma las piezas de todos los productos. El flete estimado se reparte por peso; también puedes ingresar el flete completo o corregir el flete por pieza.").font(.footnote).foregroundColor(.secondary)
                    Text("Los pesos son estimaciones tuyas, no mediciones. Sin precio de venta por pieza, no se puede calcular ganancia o pérdida.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Paquete completo") {
                    TextField("Peso facturable/real del paquete (lb) · opcional", text: $actualWeight).keyboardType(.decimalPad)
                    if !simulatorActualWeightValid { Text("El peso debe ser mayor que cero o dejarse vacío.").font(.caption).foregroundColor(.orange) }
                    TextField("Flete total manual del paquete (CUP) · opcional", text: $manualShipping).keyboardType(.decimalPad)
                    if !simulatorManualShippingValid { Text("El flete debe ser igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
                    Text("Si escribes un flete manual, sustituye el costo estimado por libra. El total se reparte por peso entre productos; puedes ajustar el flete por pieza en cada línea.").font(.footnote).foregroundColor(.secondary)
                }
                Section("Productos a simular") {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1, marketPriceUnit: "pieza", motionEnabled: !reduceMotion && store.data.config.effects) {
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
                        Label("Completa las categorías en Ajustes o usa Peso personalizado para cada producto.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    resultView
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
    private var simulatorActualWeightValid: Bool {
        let value = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || (UIFormat.parse(value).map { $0.isFinite && $0 > 0 } ?? false)
    }
    private var simulatorManualShippingValid: Bool {
        let value = manualShipping.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || (UIFormat.parse(value).map { $0.isFinite && $0 >= 0 } ?? false)
    }
    private var actualPackageWeightValue: Double? {
        let value = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : UIFormat.parse(value)
    }
    private var manualShippingValue: Double? {
        let value = manualShipping.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : UIFormat.parse(value)
    }
    private var simulationCalculationError: String? {
        guard let items = parsedItems else { return nil }
        do {
            _ = try BusinessRules.calculate(items: items, actualPackageWeightLb: actualPackageWeightValue,
                                            config: store.data.config, manualShippingCUP: manualShippingValue)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    @ViewBuilder private var resultView: some View {
        if !simulatorActualWeightValid || !simulatorManualShippingValid {
            Text("Corrige el peso o el flete del paquete para ver el cálculo.").font(.footnote).foregroundColor(.orange)
        } else if !targetProfitValid {
            Text("Corrige la meta para ver el cálculo completo.").font(.footnote).foregroundColor(.orange)
        } else if let items = parsedItems, let result = try? BusinessRules.calculate(items: items,
                                                                                   actualPackageWeightLb: actualPackageWeightValue,
                                                                                   config: store.data.config,
                                                                                   manualShippingCUP: manualShippingValue) {
            VStack(alignment: .leading, spacing: 12) {
                let totalSellablePieces = items.reduce(0.0) { $0 + Double($1.qty) * Double($1.piecesPerUnit) }
                KeyValueRow(title: actualPackageWeightValue == nil ? "Peso estimado del paquete completo" : "Peso real/facturable del paquete",
                            value: "\(UIFormat.number(result.shippingWeightLb, digits: 4)) lb")
                if actualPackageWeightValue == nil && (result.shippingWeightLb < store.data.config.usualShippingMinLb || result.shippingWeightLb > store.data.config.usualShippingMaxLb) {
                    Text("Este peso queda fuera de tu rango habitual de \(UIFormat.number(store.data.config.usualShippingMinLb, digits: 2))–\(UIFormat.number(store.data.config.usualShippingMaxLb, digits: 2)) lb. Revisa las categorías, cantidades o piezas por paquete; el cálculo no se altera ni se bloquea.")
                        .font(.footnote).foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if preferences.mode == .advanced {
                    KeyValueRow(title: "Tarifa configurada", value: "\(UIFormat.number(store.data.config.taxPerLb)) USD/lb")
                    KeyValueRow(title: "Tasa configurada", value: "\(UIFormat.number(store.data.config.rate, digits: 0)) CUP/USD")
                    Text("Flete = peso × tarifa por libra × tasa de cambio")
                        .font(.caption).foregroundColor(.secondary)
                }
                KeyValueRow(title: manualShippingValue == nil ? "Flete total estimado" : "Flete total manual", value: UIFormat.cup(result.shippingCUP))
                KeyValueRow(title: "Piezas vendibles en el lote", value: UIFormat.number(totalSellablePieces, digits: 0))
                KeyValueRow(title: "Costo total del lote", value: UIFormat.cup(result.totalCUP))
                Text("El costo por pieza se muestra redondeado; los totales usan el cálculo completo.")
                    .font(.caption2).foregroundColor(.secondary)
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    let packageCost = result.itemUnitCosts[index]
                    let piecesInLot = Double(item.qty) * Double(item.piecesPerUnit)
                    let costPerPiece = packageCost / Double(max(1, item.piecesPerUnit))
                    let productCostPerPiece = BusinessRules.lineValue(price: item.price, currency: item.currency,
                                                                       rate: store.data.config.rate, quantity: 1) / Double(max(1, item.piecesPerUnit))
                    let freightPerPiece = result.itemShippingShares[index] / Double(max(1, piecesInLot))
                    let lineTotalCost = packageCost * Double(item.qty)
                    let unitProfit = item.marketPriceCUP - costPerPiece
                    let lotProfit = unitProfit * Double(piecesInLot)
                    let pieceWeightLb = item.customWeightLbPerPiece ?? item.weightTier.flatMap { store.data.config.weightEstimates.pounds(for: $0) } ?? 0
                    let packageWeightLb = pieceWeightLb * Double(item.piecesPerUnit)
                    let resultColor: Color = unitProfit < -0.005 ? .red : (unitProfit > 0.005 ? .green : .secondary)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.name).font(.subheadline.weight(.semibold))
                        KeyValueRow(title: "Paquetes comprados", value: "\(item.qty)")
                        KeyValueRow(title: "Piezas vendibles", value: UIFormat.number(piecesInLot, digits: 0))
                        if preferences.mode == .simple {
                            KeyValueRow(title: "Peso usado por pieza", value: "\(UIFormat.number(pieceWeightLb, digits: 4)) lb")
                        }
                        if preferences.mode == .advanced {
                            KeyValueRow(title: "Peso estimado por pieza", value: "\(UIFormat.number(pieceWeightLb, digits: 4)) lb")
                            KeyValueRow(title: "Peso estimado por paquete", value: "\(UIFormat.number(packageWeightLb, digits: 4)) lb")
                            Divider()
                        }
                        KeyValueRow(title: "Mercancía / pieza", value: UIFormat.cupPrecise(productCostPerPiece))
                        KeyValueRow(title: "Flete / pieza", value: UIFormat.cupPrecise(freightPerPiece))
                        KeyValueRow(title: "Costo estimado / pieza", value: UIFormat.cupPrecise(costPerPiece))
                            .font(.headline)
                        KeyValueRow(title: "Equilibrio mínimo / pieza", value: UIFormat.cupMinimum(costPerPiece))
                        if preferences.mode == .advanced {
                            KeyValueRow(title: "Costo total de estas piezas", value: UIFormat.cup(lineTotalCost))
                        }
                        if item.marketPriceCUP > 0 {
                            KeyValueRow(title: "Precio observado / pieza", value: UIFormat.cupPrecise(item.marketPriceCUP))
                            Text("\(unitProfit < -0.005 ? "PÉRDIDA" : (unitProfit > 0.005 ? "GANANCIA" : "EN EQUILIBRIO")) · \(UIFormat.signedCup(unitProfit)) por pieza · \(UIFormat.signedCup(lotProfit)) por \(UIFormat.number(piecesInLot, digits: 0)) piezas")
                                .font(.caption.weight(.bold))
                                .foregroundColor(resultColor)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel("\(unitProfit < -0.005 ? "Pérdida" : (unitProfit > 0.005 ? "Ganancia" : "En equilibrio")): \(UIFormat.signedCup(unitProfit)) por pieza y \(UIFormat.signedCup(lotProfit)) por todo el lote")
                        } else {
                            Text("Precio de venta por pieza: aún no informado. No se puede determinar ganancia o pérdida todavía.")
                                .font(.caption).foregroundColor(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    .padding(.vertical, 3)
                }
                if items.allSatisfy({ $0.marketPriceCUP > 0 }) {
                    let revenue = items.reduce(0.0) { $0 + $1.marketPriceCUP * (Double($1.qty) * Double($1.piecesPerUnit)) }
                    let profit = revenue - result.totalCUP
                    let target = max(0, UIFormat.parse(targetProfit) ?? 0)
                    let maxMerchandiseSpend = revenue - result.shippingCUP - target
                    Divider()
                    KeyValueRow(title: "Resultado estimado del lote", value: UIFormat.signedCup(profit))
                        .foregroundColor(profit < -0.005 ? .red : (profit > 0.005 ? .green : .secondary))
                    let maxTitle = target > 0 ? "Costo máximo de artículos para la meta" : "Costo máximo para no perder"
                    KeyValueRow(title: maxTitle, value: UIFormat.cup(max(0, maxMerchandiseSpend)))
                    if maxMerchandiseSpend < 0 { Text("Con estos precios y envío, la meta no se alcanza ni comprando los artículos gratis.").font(.caption).foregroundColor(.orange) }
                }
            }
        } else if let error = simulationCalculationError {
            Text(error).font(.footnote).foregroundColor(.orange).fixedSize(horizontal: false, vertical: true)
        } else {
            Text("Completa nombre, costo por pieza o paquete, cantidades y una categoría de peso o peso personalizado para ver el costo puesto por pieza.").font(.footnote).foregroundColor(.secondary)
        }
    }

    private var parsedItems: [PurchaseItem]? {
        guard lines.count > 0, lines.allSatisfy({ $0.item() != nil }) else { return nil }
        return lines.compactMap { $0.item() }
    }
}
