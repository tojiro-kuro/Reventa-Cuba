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

private struct DraftPurchaseExpense: Identifiable, Codable, Equatable {
    var id = UUID()
    var category: ExpenseCategory = .other
    var amountCUP = ""
    var note = ""
}

private struct PurchaseFormDraft: Codable {
    var purchaseName: String
    var actualWeight: String
    var lines: [DraftLine]
    var manualShippingCUP: String? = nil
    var additionalCostsCUP: String? = nil
    var additionalExpenses: [DraftPurchaseExpense]? = nil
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
                Text(L10n.format("Producto %d", index + 1))
                    .font(.headline)
                Spacer(minLength: 8)
                if removable {
                    Button(role: .destructive, action: remove) {
                        Label(L10n.string("Eliminar"), systemImage: "trash")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L10n.format("Eliminar producto %d", index + 1))
                    .accessibilityHint(L10n.string("Quita este artículo del formulario actual; no borra productos guardados."))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Nombre del producto")
                TextField(L10n.string("Ej. camisa"), text: $line.name)
                    .keyboardType(.default)
            }

            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Costo de compra")
                HStack(alignment: .center, spacing: 12) {
                    TextField("0.00", text: $line.price)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel(L10n.string(line.quantityIsPieces || line.priceIsPerPiece ? "Costo de compra por pieza" : "Costo de compra por paquete"))
                        .frame(minWidth: 72)
                    Picker(L10n.string("Moneda"), selection: $line.currency) {
                        Text("USD").tag("USD")
                        Text("CUP").tag("CUP")
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 150)
                }
                if line.quantityIsPieces {
                    Text(L10n.string("Costo ingresado por pieza"))
                        .font(.caption).foregroundColor(.secondary)
                        .transition(.opacity)
                } else {
                    Picker(L10n.string("El costo es por"), selection: $line.priceIsPerPiece) {
                        Text(L10n.string("Paquete")).tag(false)
                        Text(L10n.string("Pieza")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Cómo compras este producto")
                Picker(L10n.string("Unidad de compra"), selection: $line.quantityIsPieces) {
                    Text(L10n.string("Paquete")).tag(false)
                    Text(L10n.string("Pieza")).tag(true)
                }
                .pickerStyle(.segmented)
                fieldLabel(line.quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes")
                TextField(line.quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes", text: $line.quantity)
                    .keyboardType(.numberPad)
            }

            if !line.quantityIsPieces {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Piezas por paquete")
                    TextField(L10n.string("1 si es una sola pieza"), text: $line.piecesPerUnit)
                        .keyboardType(.numberPad)
                    Text(L10n.string("Ejemplo: un paquete de 12 pinzas = 12 piezas aquí."))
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
                TextField(L10n.format("CUP por %@", L10n.string(marketPriceUnit)), text: $line.marketPrice)
                    .keyboardType(.decimalPad)
                Text(L10n.string("Ejemplo: 650 CUP por pieza."))
                    .font(.caption).foregroundColor(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Peso estimado por pieza · lb")
                HStack {
                    Text(L10n.string("Categoría"))
                        .foregroundColor(.secondary)
                    Spacer()
                    Picker(L10n.string("Categoría de peso"), selection: $line.weightTier) {
                        Text(L10n.string("Elegir")).tag("")
                        ForEach(WeightTier.allCases) { tier in
                            Text(L10n.string(tier.rawValue == "Normal" ? "Normal · mediano" : tier.rawValue)).tag(tier.rawValue)
                        }
                        Text(L10n.string("Personalizado")).tag("custom")
                    }
                    .pickerStyle(.menu)
                }
                if line.weightTier == "custom" {
                    TextField(L10n.string("Peso personalizado por pieza · lb"), text: $line.customWeightLbPerPiece)
                        .keyboardType(.decimalPad)
                    Text(L10n.string("Usa una referencia de la guía o del envío; no hace falta pesar cada artículo."))
                        .font(.caption).foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Flete manual por pieza · opcional · CUP")
                TextField(L10n.string("Vacío = reparto automático"), text: $line.manualShippingCUPPerPiece)
                    .keyboardType(.decimalPad)
                Text(L10n.string("Si escribes un valor, Mercora lo usa para esta línea y reparte el resto del flete entre las demás por peso."))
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
            return quantity == 1 ? L10n.string("1 pieza comprada") : L10n.format("%d piezas compradas", quantity)
        }
        guard let piecesPerPackage = Int(line.piecesPerUnit), piecesPerPackage > 0 else { return nil }
        let (pieces, overflow) = quantity.multipliedReportingOverflow(by: piecesPerPackage)
        guard !overflow else { return L10n.string("La cantidad total de piezas excede el límite permitido.") }
        if quantity == 1 && piecesPerPackage == 1 {
            return L10n.format("%d paquete × %d pieza = %d pieza vendible", quantity, piecesPerPackage, pieces)
        } else if quantity == 1 {
            return L10n.format("%d paquete × %d piezas = %d piezas vendibles", quantity, piecesPerPackage, pieces)
        } else if piecesPerPackage == 1 {
            return L10n.format("%d paquetes × %d pieza = %d piezas vendibles", quantity, piecesPerPackage, pieces)
        }
        return L10n.format("%d paquetes × %d piezas = %d piezas vendibles", quantity, piecesPerPackage, pieces)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(L10n.string(title))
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
    @State private var additionalExpenses: [DraftPurchaseExpense] = []
    @State private var lines = [DraftLine()]
    @State private var restoredDraft = false

    private let draftKey = "mercora.purchase-form.draft.v1"

    var body: some View {
        NavigationView {
            Form {
                Section(L10n.string("Paquete")) {
                    TextField(L10n.string("Nombre de la compra"), text: $purchaseName).keyboardType(.default)
                    TextField(L10n.string("Peso real/facturable del paquete (lb) · opcional"), text: $actualWeight).keyboardType(.decimalPad)
                    if !actualWeightValid { Text(L10n.string("El peso real debe ser mayor que cero; si no lo sabes, déjalo vacío.")).font(.caption).foregroundColor(.orange) }
                    TextField(L10n.string("Flete total del paquete (CUP) · opcional"), text: $manualShipping).keyboardType(.decimalPad)
                    ForEach(additionalExpenses.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 6) {
                                Picker(L10n.string("Categoría del gasto"), selection: $additionalExpenses[index].category) {
                                    ForEach(ExpenseCategory.allCases) { category in Text(L10n.string(category.rawValue)).tag(category) }
                                }
                                TextField(L10n.string("Importe del gasto (CUP)"), text: $additionalExpenses[index].amountCUP).keyboardType(.decimalPad)
                                TextField(L10n.string("Detalle opcional (agencia, empaque…)"), text: $additionalExpenses[index].note)
                            }
                            Button(role: .destructive) { additionalExpenses.remove(at: index) } label: { Image(systemName: "minus.circle") }
                                .accessibilityLabel(L10n.string("Quitar gasto"))
                        }
                    }
                    Button { additionalExpenses.append(DraftPurchaseExpense()) } label: { Label(L10n.string("Añadir gasto de compra"), systemImage: "plus.circle") }
                    KeyValueRow(title: L10n.string("Total de gastos adicionales"), value: UIFormat.cup(purchaseExpenseItems.reduce(0) { $0 + $1.amountCUP }))
                    Text(L10n.string("El flete se registra aparte: no lo dupliques en estos gastos. El total adicional se distribuye entre productos según su valor de mercancía y se guarda en cada línea de compra." )).font(.footnote).foregroundColor(.secondary)
                    if !additionalCostsValid { Text(L10n.string("Cada gasto debe tener un importe mayor que cero y una nota de hasta 300 caracteres.")).font(.caption).foregroundColor(.orange) }
                    if !manualShippingValid { Text(L10n.string("El flete manual debe ser un número igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    Text(L10n.string("Si ingresas el flete en CUP, reemplaza la estimación monetaria. Si no, se calcula con el peso real o con la suma estimada por pieza.")).font(.footnote).foregroundColor(.secondary)
                    Label(L10n.string(restoredDraft ? "Borrador recuperado. Tus cambios se guardan automáticamente en este iPhone." : "El borrador se guarda automáticamente en este iPhone."), systemImage: "checkmark.circle")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Artículos del paquete")) {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1, marketPriceUnit: "pieza", motionEnabled: !reduceMotion && store.data.config.effects) {
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.removeAll { $0.id == line.id } }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.append(DraftLine()) } } label: { Label(L10n.string("Añadir otro producto"), systemImage: "plus.circle") }
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label(L10n.string("Configura Ligero/Normal/Pesado en Ajustes o escribe un peso personalizado en cada producto."), systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    ErrorBanner()
                }
            }
            .keyboardDismissToolbar()
            .navigationTitle(L10n.string("Nueva compra"))
            .navigationBarItems(leading: Button(L10n.string("Cancelar")) { dismiss() }, trailing: Button(L10n.string("Guardar")) { save() }.disabled(!canSave))
            .onAppear(perform: restoreDraft)
            .onChange(of: purchaseName) { _ in persistDraft() }
            .onChange(of: actualWeight) { _ in persistDraft() }
            .onChange(of: manualShipping) { _ in persistDraft() }
            .onChange(of: additionalExpenses) { _ in persistDraft() }
            .onChange(of: lines) { _ in persistDraft() }
        }.navigationViewStyle(.stack)
    }
    private func restoreDraft() {
        guard let bytes = UserDefaults.standard.data(forKey: draftKey),
              let draft = try? JSONDecoder().decode(PurchaseFormDraft.self, from: bytes) else { return }
        purchaseName = draft.purchaseName
        actualWeight = draft.actualWeight
        manualShipping = draft.manualShippingCUP ?? ""
        if let savedExpenses = draft.additionalExpenses {
            additionalExpenses = savedExpenses
        } else if let oldAmount = draft.additionalCostsCUP, (UIFormat.parse(oldAmount) ?? 0) > 0 {
            var legacyExpense = DraftPurchaseExpense()
            legacyExpense.amountCUP = oldAmount
            legacyExpense.note = "Gasto adicional guardado en borrador anterior"
            additionalExpenses = [legacyExpense]
        }
        lines = draft.lines.isEmpty ? [DraftLine()] : draft.lines
        restoredDraft = true
    }

    private func persistDraft() {
        let draft = PurchaseFormDraft(purchaseName: purchaseName, actualWeight: actualWeight, lines: lines,
                                      manualShippingCUP: manualShipping, additionalExpenses: additionalExpenses)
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
    private var additionalCostsValid: Bool {
        additionalExpenses.allSatisfy { entry in
            guard let amount = UIFormat.parse(entry.amountCUP) else { return false }
            return amount.isFinite && amount.roundedCents > 0 && entry.note.count <= 300
        }
    }
    private var purchaseExpenseItems: [PurchaseExpenseItem] {
        additionalExpenses.compactMap { entry in
            guard let amount = UIFormat.parse(entry.amountCUP) else { return nil }
            return PurchaseExpenseItem(id: entry.id.uuidString, category: entry.category, amountCUP: amount,
                                       note: entry.note.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
    private var canSave: Bool {
        !purchaseName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && validLines.count == lines.count &&
            actualWeightValid && manualShippingValid && additionalCostsValid
    }
    private func save() {
        let trimmed = actualWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        let packageWeight = trimmed.isEmpty ? nil : UIFormat.parse(trimmed)
        let freightText = manualShipping.trimmingCharacters(in: .whitespacesAndNewlines)
        let manualFreight = freightText.isEmpty ? nil : UIFormat.parse(freightText)
        guard actualWeightValid, manualShippingValid, additionalCostsValid else { return }
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            saved = store.addPurchase(name: purchaseName.trimmingCharacters(in: .whitespacesAndNewlines),
                                      packageWeightLb: packageWeight, items: validLines, manualShippingCUP: manualFreight,
                                      purchaseExpenses: purchaseExpenseItems)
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
    @State private var additionalCosts = "0"

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Text(L10n.string("Puedes ingresar el costo por paquete o por pieza. Mercora convierte los importes a costo por pieza para que puedas comparar con el precio de venta.")).font(.footnote).foregroundColor(.secondary)
                    Text(L10n.string("El peso total suma las piezas de todos los productos. El flete estimado se reparte por peso; también puedes ingresar el flete completo o corregir el flete por pieza.")).font(.footnote).foregroundColor(.secondary)
                    Text(L10n.string("Los pesos son estimaciones tuyas, no mediciones. Sin precio de venta por pieza, no se puede calcular ganancia o pérdida.")).font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Paquete completo")) {
                    TextField(L10n.string("Peso facturable/real del paquete (lb) · opcional"), text: $actualWeight).keyboardType(.decimalPad)
                    if !simulatorActualWeightValid { Text(L10n.string("El peso debe ser mayor que cero o dejarse vacío.")).font(.caption).foregroundColor(.orange) }
                    TextField(L10n.string("Flete total manual del paquete (CUP) · opcional"), text: $manualShipping).keyboardType(.decimalPad)
                    TextField(L10n.string("Otros costos del lote (CUP)"), text: $additionalCosts).keyboardType(.decimalPad)
                    if !simulatorAdditionalCostsValid { Text(L10n.string("El costo adicional debe ser igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    if !simulatorManualShippingValid { Text(L10n.string("El flete debe ser igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    Text(L10n.string("Si escribes un flete manual, sustituye el costo estimado por libra. El total se reparte por peso entre productos; puedes ajustar el flete por pieza en cada línea.")).font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Productos a simular")) {
                    ForEach(lines) { line in
                        let index = lines.firstIndex(where: { $0.id == line.id }) ?? 0
                        PurchaseLineEditor(line: binding(for: line.id), index: index, removable: lines.count > 1, marketPriceUnit: "pieza", motionEnabled: !reduceMotion && store.data.config.effects) {
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.removeAll { $0.id == line.id } }
                        }
                        if index < lines.count - 1 { Divider() }
                    }
                    Button { AppMotion.perform(!reduceMotion && store.data.config.effects) { lines.append(DraftLine()) } } label: { Label(L10n.string("Añadir producto"), systemImage: "plus.circle") }
                }
                Section(L10n.string("Objetivo (opcional)")) {
                    TextField(L10n.string("Ganancia mínima deseada para este lote, CUP"), text: $targetProfit).keyboardType(.decimalPad)
                    if !targetProfitValid { Text(L10n.string("La meta debe ser un número igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                }
                Section {
                    if !store.data.config.weightEstimates.complete {
                        Label(L10n.string("Completa las categorías en Ajustes o usa Peso personalizado para cada producto."), systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }
                    resultView
                    ErrorBanner()
                }
            }
            .keyboardDismissToolbar()
            .navigationTitle(L10n.string("Simulador de compra"))
            .navigationBarItems(leading: Button(L10n.string("Cerrar")) { dismiss() })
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
    private var simulatorAdditionalCostsValid: Bool {
        UIFormat.parse(additionalCosts).map { $0.isFinite && $0 >= 0 } ?? false
    }
    private var additionalCostsValue: Double { UIFormat.parse(additionalCosts) ?? 0 }
    private var purchaseExpenseItems: [PurchaseExpenseItem] {
        let amount = additionalCostsValue
        guard amount.isFinite, amount > 0 else { return [] }
        return [PurchaseExpenseItem(id: "simulator-additional-costs", category: .other, amountCUP: amount, note: "")]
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
                                            config: store.data.config, manualShippingCUP: manualShippingValue,
                                            additionalCostsCUP: additionalCostsValue)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    @ViewBuilder private var resultView: some View {
        if !simulatorActualWeightValid || !simulatorManualShippingValid || !simulatorAdditionalCostsValid {
            Text(L10n.string("Corrige el peso o el flete del paquete para ver el cálculo.")).font(.footnote).foregroundColor(.orange)
        } else if !targetProfitValid {
            Text(L10n.string("Corrige la meta para ver el cálculo completo.")).font(.footnote).foregroundColor(.orange)
        } else if let items = parsedItems, let result = try? BusinessRules.calculate(items: items,
                                                                                   actualPackageWeightLb: actualPackageWeightValue,
                                                                                   config: store.data.config,
                                                                                   manualShippingCUP: manualShippingValue,
                                                                                   additionalCostsCUP: additionalCostsValue) {
            VStack(alignment: .leading, spacing: 12) {
                let totalSellablePieces = items.reduce(0.0) { $0 + Double($1.qty) * Double($1.piecesPerUnit) }
                let expenseAllocationMatrix = BusinessRules.allocatePurchaseExpenseMatrix(
                    expenses: purchaseExpenseItems, merchandiseShares: result.itemMerchandiseShares,
                    targetProductShares: result.itemAdditionalCostShares)
                KeyValueRow(title: actualPackageWeightValue == nil ? "Peso estimado del paquete completo" : "Peso real/facturable del paquete",
                            value: "\(UIFormat.number(result.shippingWeightLb, digits: 4)) lb")
                if actualPackageWeightValue == nil && (result.shippingWeightLb < store.data.config.usualShippingMinLb || result.shippingWeightLb > store.data.config.usualShippingMaxLb) {
                    Text(L10n.format("Este peso queda fuera de tu rango habitual de %@–%@ lb. Revisa las categorías, cantidades o piezas por paquete; el cálculo no se altera ni se bloquea.", UIFormat.number(store.data.config.usualShippingMinLb, digits: 2), UIFormat.number(store.data.config.usualShippingMaxLb, digits: 2)))
                        .font(.footnote).foregroundColor(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if preferences.mode == .advanced {
                    KeyValueRow(title: "Tarifa configurada", value: "\(UIFormat.number(store.data.config.taxPerLb)) USD/lb")
                    KeyValueRow(title: "Tasa configurada", value: "\(UIFormat.number(store.data.config.rate, digits: 0)) CUP/USD")
                    Text(L10n.string("Flete = peso × tarifa por libra × tasa de cambio"))
                        .font(.caption).foregroundColor(.secondary)
                }
                KeyValueRow(title: manualShippingValue == nil ? "Flete total estimado" : "Flete total manual", value: UIFormat.cup(result.shippingCUP))
                KeyValueRow(title: "Otros costos del lote (repartidos por valor de mercancía)", value: UIFormat.cup(result.additionalCostsCUP))
                KeyValueRow(title: "Piezas vendibles en el lote", value: UIFormat.number(totalSellablePieces, digits: 0))
                KeyValueRow(title: "Costo total del lote", value: UIFormat.cup(result.totalCUP))
                Text(L10n.string("El costo por pieza se muestra redondeado; los totales usan el cálculo completo."))
                    .font(.caption2).foregroundColor(.secondary)
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    let packageCost = result.itemUnitCosts[index]
                    let piecesInLot = Double(item.qty) * Double(item.piecesPerUnit)
                    let costPerPiece = packageCost / Double(max(1, item.piecesPerUnit))
                    let productCostPerPiece = BusinessRules.lineValue(price: item.price, currency: item.currency,
                                                                       rate: store.data.config.rate, quantity: 1) / Double(max(1, item.piecesPerUnit))
                    let freightPerPiece = result.itemShippingShares[index] / Double(max(1, piecesInLot))
                    let additionalPerPiece = result.itemAdditionalCostShares[index] / Double(max(1, piecesInLot))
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
                        KeyValueRow(title: "Otros costos asignados / pieza", value: UIFormat.cupPrecise(additionalPerPiece))
                        if !purchaseExpenseItems.isEmpty {
                            DisclosureGroup(L10n.string("Desglose de gastos por producto")) {
                                ForEach(purchaseExpenseItems.indices, id: \.self) { expenseIndex in
                                    let expense = purchaseExpenseItems[expenseIndex]
                                    let title = expense.note.isEmpty ? L10n.string(expense.category.rawValue) : L10n.format("%@ · %@", L10n.string(expense.category.rawValue), expense.note)
                                    let allocated = expenseAllocationMatrix.indices.contains(expenseIndex) && expenseAllocationMatrix[expenseIndex].indices.contains(index)
                                        ? expenseAllocationMatrix[expenseIndex][index] : 0
                                    KeyValueRow(title: title, value: UIFormat.cupPrecise(allocated))
                                }
                            }.font(.caption)
                        }
                        KeyValueRow(title: "Costo estimado / pieza", value: UIFormat.cupPrecise(costPerPiece))
                            .font(.headline)
                        KeyValueRow(title: "Equilibrio mínimo / pieza", value: UIFormat.cupMinimum(costPerPiece))
                        if preferences.mode == .advanced {
                            KeyValueRow(title: "Costo total de estas piezas", value: UIFormat.cup(lineTotalCost))
                        }
                        if item.marketPriceCUP > 0 {
                            KeyValueRow(title: "Precio observado / pieza", value: UIFormat.cupPrecise(item.marketPriceCUP))
                            let lotPieceWord = L10n.string(piecesInLot == 1 ? "pieza" : "piezas")
                            Text(L10n.format("%@ · %@ por pieza · %@ por %@ %@", L10n.string(unitProfit < -0.005 ? "PÉRDIDA" : (unitProfit > 0.005 ? "GANANCIA" : "EN EQUILIBRIO")), UIFormat.signedCup(unitProfit), UIFormat.signedCup(lotProfit), UIFormat.number(piecesInLot, digits: 0), lotPieceWord))
                                .font(.caption.weight(.bold))
                                .foregroundColor(resultColor)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityLabel(L10n.format("%@ : %@ por pieza y %@ por todo el lote", L10n.string(unitProfit < -0.005 ? "Pérdida" : (unitProfit > 0.005 ? "Ganancia" : "En equilibrio")), UIFormat.signedCup(unitProfit), UIFormat.signedCup(lotProfit)))
                        } else {
                            Text(L10n.string("Precio de venta por pieza: aún no informado. No se puede determinar ganancia o pérdida todavía."))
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
                    if maxMerchandiseSpend < 0 { Text(L10n.string("Con estos precios y envío, la meta no se alcanza ni comprando los artículos gratis.")).font(.caption).foregroundColor(.orange) }
                }
            }
        } else if let error = simulationCalculationError {
            Text(L10n.string(error)).font(.footnote).foregroundColor(.orange).fixedSize(horizontal: false, vertical: true)
        } else {
            Text(L10n.string("Completa nombre, costo por pieza o paquete, cantidades y una categoría de peso o peso personalizado para ver el costo puesto por pieza.")).font(.footnote).foregroundColor(.secondary)
        }
    }

    private var parsedItems: [PurchaseItem]? {
        guard lines.count > 0, lines.allSatisfy({ $0.item() != nil }) else { return nil }
        return lines.compactMap { $0.item() }
    }
}
