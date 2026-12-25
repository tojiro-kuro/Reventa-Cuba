import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    private enum SettingsAlert: Int, Identifiable { case reset, importBackup, restorePoint; var id: Int { rawValue } }
    @EnvironmentObject var store: BusinessStore
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rate = ""
    @State private var tax = ""
    @State private var goal = ""
    @State private var light = ""
    @State private var normal = ""
    @State private var heavy = ""
    @State private var usualMin = ""
    @State private var usualMax = ""
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var activeAlert: SettingsAlert?
    @State private var exportDocument = JSONDocument(data: Data())
    @State private var pendingImport: BusinessData?
    @State private var pendingRestorePoint: URL?
    @State private var localMessage: String?
    @State private var localMessageIsSuccess = false
    @State private var localMessageID = UUID()

    var body: some View {
        NavigationView {
            Form {
                if store.protectedLoadFailure {
                    Section { Label(L10n.string("Los datos locales no se pudieron leer. No se sobrescribirán; importa un respaldo válido."), systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange) }
                }
                Section(L10n.string("Modo y apariencia")) {
                    Picker(L10n.string("Idioma"), selection: $preferences.language) {
                        ForEach(AppLanguage.allCases) { option in Text(option.nativeName).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    Picker(L10n.string("Modo de uso"), selection: $preferences.mode) {
                        ForEach(UsageMode.allCases) { option in Text(option.title).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    Text(L10n.string(preferences.mode == .simple
                         ? "El simulador prioriza costo, equilibrio y resultado por pieza y lote. Puedes ampliar el detalle cuando quieras."
                         : "El simulador añade el desglose de peso, producto, flete y tasa de cambio."))
                        .font(.footnote).foregroundColor(.secondary)
                    Picker(L10n.string("Apariencia"), selection: $preferences.appearance) {
                        ForEach(AppAppearance.allCases) { option in Text(option.title).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    HStack(spacing: 5) {
                        ForEach(AccentPalette.allCases) { option in
                            let selected = preferences.palette == option
                            Button {
                                withAnimation(reduceMotion || !store.data.config.effects ? nil : .easeInOut(duration: 0.38)) {
                                    preferences.palette = option
                                }
                            } label: {
                                VStack(spacing: 5) {
                                    Circle()
                                        .fill(LinearGradient(colors: option.swatchColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 16, height: 16)
                                    Text(option.shortTitle).font(.caption2.weight(selected ? .semibold : .regular))
                                        .lineLimit(1).minimumScaleFactor(0.78)
                                }
                                .frame(maxWidth: .infinity).frame(minHeight: 48)
                                .background(selected ? option.color.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? option.color : Color.primary.opacity(0.08), lineWidth: selected ? 1.2 : 0.7))
                                .contentShape(RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(InteractiveButtonStyle(enabled: !reduceMotion && store.data.config.effects))
                            .foregroundColor(selected ? option.color : .secondary)
                            .accessibilityLabel(L10n.format("Paleta %@%@", option.title, selected ? L10n.string(", seleccionada") : ""))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(L10n.string("Paletas de acento"))
                    palettePreview
                        .padding(.top, 4)
                        .animation(reduceMotion || !store.data.config.effects ? nil : .easeInOut(duration: 0.38), value: preferences.palette)
                }
                Section(L10n.string("Interfaz")) {
                    Toggle("Animaciones sutiles", isOn: Binding(
                        get: { store.data.config.effects },
                        set: { enabled in
                            AppMotion.perform(!reduceMotion && enabled) {
                                _ = store.updateConfig { $0.effects = enabled }
                            }
                        }
                    ))
                    Text(L10n.string("Transiciones breves en listas y métricas. Reducir movimiento de iOS siempre se respeta."))
                        .font(.footnote).foregroundColor(.secondary)
                    Toggle("Vibración al confirmar", isOn: Binding(
                        get: { store.data.config.haptics },
                        set: { enabled in _ = store.updateConfig { $0.haptics = enabled } }
                    ))
                    Text(L10n.string("Toque breve al guardar o completar acciones. Puedes apagarlo sin quitar animaciones ni sonidos."))
                        .font(.footnote).foregroundColor(.secondary)
                    Toggle("Sonido de confirmación", isOn: Binding(
                        get: { store.data.config.sound },
                        set: { enabled in _ = store.updateConfig { $0.sound = enabled } }
                    ))
                    Text(L10n.string("Tono corto y discreto al guardar o completar una acción. Está apagado de forma predeterminada."))
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Moneda y envío")) {
                    TextField(L10n.string("Tasa: CUP por 1 USD"), text: $rate).keyboardType(.decimalPad)
                    Text(L10n.format("Guardada: %@", store.data.config.rateUpdatedAt)).font(.caption).foregroundColor(.secondary)
                    TextField(L10n.string("Tarifa de envío por libra (USD/lb)"), text: $tax).keyboardType(.decimalPad)
                    Text(L10n.string("Usa la tarifa real de tu agencia en USD/lb. El cálculo es peso × tarifa × tasa CUP/USD. Si no la cambiaste, 4.5 es solo el valor inicial editable, no una tarifa verificada.")).font(.footnote).foregroundColor(.secondary)
                    Button(L10n.string("Guardar tasa y tarifa")) { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveMainSettings() } }
                }
                Section(L10n.string("Pesos y rango habitual del paquete")) {
                    Text(L10n.string("Las categorías son estimaciones editables por pieza, no una regla fija ni una medición. El peso del paquete completo se suma con la cantidad de piezas. También puedes elegir Personalizado por producto. El rango habitual solo genera una advertencia; nunca fuerza ni cambia el cálculo.")).font(.footnote).foregroundColor(.secondary)
                    TextField(L10n.string("Ligero · lb por pieza"), text: $light).keyboardType(.decimalPad)
                    TextField(L10n.string("Normal / mediano · lb por pieza"), text: $normal).keyboardType(.decimalPad)
                    TextField(L10n.string("Pesado · lb por pieza"), text: $heavy).keyboardType(.decimalPad)
                    TextField(L10n.string("Rango habitual mínimo del paquete · lb"), text: $usualMin).keyboardType(.decimalPad)
                    TextField(L10n.string("Rango habitual máximo del paquete · lb"), text: $usualMax).keyboardType(.decimalPad)
                    Button(L10n.string("Guardar estimaciones de peso")) { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveWeights() } }
                    if !store.data.config.weightEstimates.complete {
                        Text(L10n.string("Falta completar las tres categorías para usar el cálculo de flete por producto.")).font(.caption).foregroundColor(.orange)
                    }
                }
                Section(L10n.string("Meta")) {
                    TextField(L10n.string("Meta mensual de ganancia (CUP)"), text: $goal).keyboardType(.decimalPad)
                    Button(L10n.string("Guardar meta")) { saveGoal() }
                }
                Section(L10n.string("Respaldos entre teléfonos")) {
                    Text(L10n.string("Los datos se guardan en este iPhone. No hay sincronización automática. Exporta el JSON y luego impórtalo en el otro teléfono.")).font(.footnote).foregroundColor(.secondary)
                    Button { prepareExport() } label: { Label(L10n.string("Exportar respaldo JSON"), systemImage: "square.and.arrow.up") }.disabled(store.protectedLoadFailure)
                    Button { showImporter = true } label: { Label(L10n.string("Importar respaldo JSON"), systemImage: "square.and.arrow.down") }
                    Text(L10n.format("Último guardado local: %@", store.lastSaved.isEmpty ? L10n.string("Aún no hay registro") : store.lastSaved)).font(.caption).foregroundColor(.secondary)
                }
                Section(L10n.string("Puntos de restauración locales")) {
                    Text(L10n.string("Antes de reemplazar o restablecer datos, Mercora guarda automáticamente una copia local reciente. Se conservan hasta 10 puntos en este teléfono; no se sincronizan ni sustituyen un respaldo exportado." )).font(.footnote).foregroundColor(.secondary)
                    ForEach(store.restorePointFiles(), id: \.absoluteString) { url in
                        Button(url.deletingPathExtension().lastPathComponent) {
                            pendingRestorePoint = url
                            activeAlert = .restorePoint
                        }
                    }
                    if store.restorePointFiles().isEmpty {
                        Text(L10n.string("Aún no hay puntos de restauración." )).font(.footnote).foregroundColor(.secondary)
                    }
                }
                Section(L10n.string("Acerca de")) {
                    Text(L10n.string("Mercora · App nativa para iPhone · Funciona sin conexión.")).font(.footnote)
                    Text(L10n.string("Precios locales son observaciones manuales. El precio sugerido es orientativo y nunca se presenta como precio de mercado.")).font(.footnote).foregroundColor(.secondary)
                }
                Section {
                    Button(L10n.string("Restablecer datos de este iPhone"), role: .destructive) { activeAlert = .reset }
                }
                if let msg = localMessage, !localMessageIsSuccess {
                    Section {
                        Label(L10n.string(msg), systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundColor(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let message = localMessage, localMessageIsSuccess {
                    AppStatusNotice(message: message, symbol: "checkmark.circle.fill")
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: localMessage)
            .navigationTitle(L10n.string("Ajustes"))
            .onAppear(perform: fillFields)
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json,
                          defaultFilename: "respaldo-mercora-\(DateStamp.today).json") { result in
                switch result {
                case .success(_):
                    showLocalMessage("Respaldo exportado correctamente.", success: true)
                case .failure(let error):
                    showLocalMessage(L10n.format("No se pudo exportar el respaldo: %@", error.localizedDescription))
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                importSelectedFile(result)
            }
            .alert(item: $activeAlert) { kind in
                switch kind {
                case .reset:
                    return Alert(title: Text(L10n.string("Restablecer este teléfono")),
                                 message: Text(L10n.string("Antes del restablecimiento se guardará un punto local de restauración. Exporta también un respaldo separado si quieres una copia fuera de este teléfono.")),
                                 primaryButton: .destructive(Text(L10n.string("Borrar datos"))) {
                                     if store.importBackup(BusinessData()) {
                                         fillFields()
                                         showLocalMessage("Datos de este iPhone restablecidos.", success: true)
                                     }
                                 },
                                 secondaryButton: .cancel(Text(L10n.string("Volver"))))
                case .importBackup:
                    return Alert(title: Text(L10n.string("Reemplazar datos locales")),
                                 message: Text(L10n.string("El respaldo reemplazará los datos locales. Antes se guardará un punto de restauración de los datos actuales.")),
                                 primaryButton: .destructive(Text(L10n.string("Importar respaldo"))) {
                                     if let incoming = pendingImport, store.importBackup(incoming) {
                                         fillFields()
                                         showLocalMessage("Respaldo importado correctamente.", success: true)
                                     }
                                     pendingImport = nil
                                 },
                                 secondaryButton: .cancel(Text(L10n.string("Cancelar"))) { pendingImport = nil })
                case .restorePoint:
                    return Alert(title: Text(L10n.string("Restaurar copia local")),
                                 message: Text(L10n.string("Los datos actuales se guardarán como otro punto de restauración antes de aplicar esta copia.")),
                                 primaryButton: .destructive(Text(L10n.string("Restaurar"))) {
                                     restoreSelectedPoint()
                                 },
                                 secondaryButton: .cancel(Text(L10n.string("Cancelar"))) { pendingRestorePoint = nil })
                }
            }
        }.navigationViewStyle(.stack)
    }

    private var palettePreview: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string("Mercora"))
                    .font(.headline.weight(.semibold))
                Text(L10n.string("Vista previa de tu color de acento"))
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "sparkle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(preferences.palette.color)
                .frame(width: 42, height: 42)
                .background(preferences.palette.color.opacity(0.13), in: Circle())
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color(.secondarySystemBackground))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(LinearGradient(colors: [preferences.palette.color.opacity(0.16), .clear, preferences.palette.color.opacity(0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
        }
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(preferences.palette.color.opacity(0.28), lineWidth: 0.9))
        .accessibilityElement(children: .combine)
    }

    private func fillFields() {
        rate = UIFormat.number(store.data.config.rate)
        tax = UIFormat.number(store.data.config.taxPerLb)
        goal = UIFormat.number(store.data.config.goal)
        light = store.data.config.weightEstimates.lightLb.map { UIFormat.number($0, digits: 4) } ?? ""
        normal = store.data.config.weightEstimates.normalLb.map { UIFormat.number($0, digits: 4) } ?? ""
        heavy = store.data.config.weightEstimates.heavyLb.map { UIFormat.number($0, digits: 4) } ?? ""
        usualMin = UIFormat.number(store.data.config.usualShippingMinLb, digits: 2)
        usualMax = UIFormat.number(store.data.config.usualShippingMaxLb, digits: 2)
    }
    private func saveMainSettings() {
        guard let r = UIFormat.parse(rate), r.isFinite, r > 0,
              let t = UIFormat.parse(tax), t.isFinite, t >= 0 else {
            showLocalMessage("La tasa debe ser mayor que cero y la tarifa no puede ser negativa.")
            return
        }
        let saved = store.updateConfig { config in config.rate = r; config.taxPerLb = t; config.rateUpdatedAt = DateStamp.today }
        showSaveResult(saved, successMessage: "Tasa y tarifa guardadas.")
    }
    private func saveWeights() {
        guard let enteredLight = UIFormat.parse(light), enteredLight.isFinite, enteredLight > 0,
              let enteredNormal = UIFormat.parse(normal), enteredNormal.isFinite, enteredNormal > 0,
              let enteredHeavy = UIFormat.parse(heavy), enteredHeavy.isFinite, enteredHeavy > 0 else {
            showLocalMessage("Ingresa pesos mayores que cero para ligero, normal y pesado.")
            return
        }
        guard enteredLight < enteredNormal, enteredNormal < enteredHeavy else {
            showLocalMessage("Ordena las estimaciones de menor a mayor: ligero < normal < pesado.")
            return
        }
        guard let enteredMin = UIFormat.parse(usualMin), enteredMin.isFinite, enteredMin > 0,
              let enteredMax = UIFormat.parse(usualMax), enteredMax.isFinite, enteredMax >= enteredMin else {
            showLocalMessage("El rango habitual debe ser válido y el máximo no puede ser menor que el mínimo.")
            return
        }
        let saved = store.updateConfig { config in
            config.weightEstimates.lightLb = enteredLight
            config.weightEstimates.normalLb = enteredNormal
            config.weightEstimates.heavyLb = enteredHeavy
            config.usualShippingMinLb = enteredMin
            config.usualShippingMaxLb = enteredMax
        }
        showSaveResult(saved, successMessage: "Pesos y rango habitual guardados.")
    }
    private func saveGoal() {
        guard let value = UIFormat.parse(goal), value.isFinite, value >= 0 else {
            showLocalMessage("La meta debe ser un número igual o mayor que cero.")
            return
        }
        let saved = store.updateConfig { $0.goal = value }
        showSaveResult(saved, successMessage: "Meta mensual guardada.")
    }
    private func showSaveResult(_ saved: Bool, successMessage: String) {
        guard saved else {
            localMessageID = UUID()
            localMessage = nil
            localMessageIsSuccess = false
            return
        }
        showLocalMessage(successMessage, success: true)
        AppFeedback.confirm(hapticsEnabled: store.data.config.haptics,
                            soundEnabled: store.data.config.sound)
    }
    private func showLocalMessage(_ message: String, success: Bool = false) {
        let messageID = UUID()
        localMessageID = messageID
        localMessage = message
        localMessageIsSuccess = success
        guard success else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            guard localMessageID == messageID else { return }
            localMessage = nil
            localMessageIsSuccess = false
        }
    }
    private func prepareExport() {
        do {
            exportDocument = JSONDocument(data: try store.exportBackup())
            localMessageID = UUID()
            localMessage = nil
            localMessageIsSuccess = false
            showExporter = true
        } catch { showLocalMessage(L10n.format("No se pudo preparar el respaldo: %@", error.localizedDescription)) }
    }
    private func restoreSelectedPoint() {
        guard let url = pendingRestorePoint else { return }
        do {
            let snapshot = try store.restorePointData(at: url)
            if store.importBackup(snapshot) {
                fillFields()
                showLocalMessage(L10n.string("Punto de restauración aplicado."), success: true)
            }
        } catch {
            showLocalMessage(L10n.format("No se pudo restaurar la copia local: %@", error.localizedDescription))
        }
        pendingRestorePoint = nil
    }

    private func importSelectedFile(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let incoming = try store.validatedData(from: Data(contentsOf: url))
            pendingImport = incoming
            activeAlert = .importBackup
        } catch { showLocalMessage(L10n.format("El respaldo no se pudo validar: %@", error.localizedDescription)) }
    }
}

struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct PeriodProductSummary: Identifiable {
    var id: String
    var name: String
    var pieces: Int
    var revenue: Double
    var grossProfit: Double
    var directCosts: Double
    var netSellingProfit: Double { grossProfit - directCosts }
}

struct ReportsView: View {
    @EnvironmentObject var store: BusinessStore
    @State private var period = String(DateStamp.today.prefix(7))
    @State private var showExporter = false
    @State private var csvDocument = CSVReportDocument(data: Data())
    @State private var expenseCategory: ExpenseCategory = .other
    @State private var expenseAmount = ""
    @State private var expenseNote = ""
    @State private var expenseDate = Date()
    @State private var expenseToReverseID: String?
    @State private var showExpenseReversalConfirmation = false
    @State private var status: String?

    private var validPeriod: Bool {
        period.range(of: "^\\d{4}-(0[1-9]|1[0-2])$", options: .regularExpression) != nil
    }
    private var periodSales: [Sale] { validPeriod ? store.data.sales.filter { $0.date.hasPrefix(period) } : [] }
    private var periodExpenses: [BusinessExpense] { validPeriod ? store.data.expenses.filter { $0.date.hasPrefix(period) } : [] }
    private var productSummaries: [PeriodProductSummary] {
        let groups = Dictionary(grouping: periodSales, by: \.productId)
        return groups.map { pair in
            let sales = pair.value
            return PeriodProductSummary(id: pair.key, name: sales.first?.productName ?? "Producto",
                pieces: sales.reduce(0) { $0 + $1.qty }, revenue: sales.reduce(0) { $0 + $1.revenue },
                grossProfit: sales.reduce(0) { $0 + $1.profit }, directCosts: sales.reduce(0) { $0 + $1.directCostsCUP })
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    private var totalRevenue: Double { periodSales.reduce(0) { $0 + $1.revenue } }
    private var grossProfit: Double { periodSales.reduce(0) { $0 + $1.profit } }
    private var directCosts: Double { periodSales.reduce(0) { $0 + $1.directCostsCUP } }
    private var expensesTotal: Double { periodExpenses.reduce(0) { $0 + $1.signedAmountCUP } }
    private var periodNet: Double { grossProfit - directCosts - expensesTotal }
    private var activeOrders: [BusinessOrder] { store.data.orders.filter { $0.status != "cancelado" && $0.balance > 0 } }
    private var availablePieces: Int {
        store.data.products.reduce(0) { total, product in
            BusinessRules.saturatedAdd(total, product.arrived && !product.archived ? BusinessRules.available(product: product, orders: store.data.orders) : 0)
        }
    }
    private var historicalInventorySnapshot: (pieces: Int, value: Double)? {
        guard validPeriod, let monthEnd = DateStamp.monthEnd(period) else { return nil }
        let knownBaselineIDs = Set(store.data.inventoryBaselines.map(\.productID))
        let currentProductIDs = Set(store.data.products.map(\.id))
        guard currentProductIDs.isSubset(of: knownBaselineIDs) else { return nil }
        let baselines = store.data.inventoryBaselines.filter { $0.date <= monthEnd }
        guard !baselines.isEmpty else { return nil }
        let movementsByProduct = Dictionary(grouping: store.data.inventoryMovements.filter { $0.date <= monthEnd }, by: \.productID)
        var pieces = 0
        var value = 0.0
        for baseline in baselines {
            let movements = (movementsByProduct[baseline.productID] ?? []).filter { $0.date >= baseline.date }
            let quantity = movements.reduce(baseline.quantityOnHand) { $0 + $1.quantityDelta }
            let productValue = Double(baseline.quantityOnHand) * baseline.unitCostCUP + movements.reduce(0.0) { $0 + Double($1.quantityDelta) * $1.unitCostCUP + $1.valuationAdjustmentCUP }
            guard quantity >= 0, productValue.isFinite, productValue >= -0.005 else { return nil }
            pieces = BusinessRules.saturatedAdd(pieces, quantity)
            value += max(0, productValue)
        }
        return value.isFinite ? (pieces, value) : nil
    }

    var body: some View {
        let reversalTotals = store.data.expenses.reduce(into: [String: Double]()) { totals, expense in
            if let originalID = expense.reversalOfID { totals[originalID, default: 0] += expense.amountCUP }
        }
        NavigationView {
            Form {
                Section(L10n.string("Período del informe")) {
                    TextField(L10n.string("Mes (AAAA-MM)"), text: $period)
                        .keyboardType(.numbersAndPunctuation)
                    if !validPeriod { Text(L10n.string("Escribe un mes válido con formato AAAA-MM." )).font(.caption).foregroundColor(.orange) }
                }
                Section(L10n.string("Resultados del período")) {
                    KeyValueRow(title: L10n.string("Ventas registradas"), value: UIFormat.cup(totalRevenue))
                    KeyValueRow(title: L10n.string("Ganancia bruta"), value: UIFormat.cup(grossProfit))
                    KeyValueRow(title: L10n.string("Costos directos de venta"), value: UIFormat.cup(directCosts))
                    KeyValueRow(title: L10n.string("Gastos generales registrados"), value: UIFormat.cup(expensesTotal))
                    KeyValueRow(title: L10n.string("Ganancia neta registrada"), value: UIFormat.cup(periodNet))
                    Text(L10n.string("Neta registrada = ganancia bruta guardada en ventas − gastos directos asociados a ventas − gastos generales registrados en este mes. No descuenta gastos no registrados, impuestos ni costos financieros; los gastos generales no se distribuyen por producto." )).font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Ventas por producto")) {
                    if productSummaries.isEmpty { Text(L10n.string("No hay ventas guardadas en este período." )).font(.footnote).foregroundColor(.secondary) }
                    ForEach(productSummaries) { row in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.name).font(.headline)
                            Text(L10n.format("%d piezas · ventas %@", row.pieces, UIFormat.cup(row.revenue))).font(.caption).foregroundColor(.secondary)
                            Text(L10n.format("Bruta %@ · neta de gastos directos %@", UIFormat.cup(row.grossProfit), UIFormat.cup(row.netSellingProfit))).font(.caption)
                            Text(L10n.string("La ganancia neta por producto aquí solo resta gastos directos de venta, no gastos generales." )).font(.caption2).foregroundColor(.secondary)
                        }.padding(.vertical, 3)
                    }
                }
                Section(L10n.string("Existencias actuales")) {
                    KeyValueRow(title: L10n.string("Piezas disponibles para vender"), value: "\(availablePieces)")
                    ForEach(store.data.products.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { product in
                        HStack { Text(product.name); Spacer(); Text("\(product.arrived && !product.archived ? BusinessRules.available(product: product, orders: store.data.orders) : 0)").foregroundColor(.secondary) }
                    }
                    Text(L10n.string("La fotografía actual no representa por sí sola el cierre del mes elegido." )).font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Inventario al cierre del período")) {
                    if let snapshot = historicalInventorySnapshot {
                        KeyValueRow(title: L10n.string("Piezas físicas estimadas al cierre"), value: "\(snapshot.pieces)")
                        KeyValueRow(title: L10n.string("Valor del inventario al cierre"), value: UIFormat.cup(snapshot.value))
                        Text(L10n.string("Reconstruido desde el inicio documentado del historial, sumando movimientos con fecha hasta el cierre y usando los costos guardados en cada movimiento. No se inventan datos anteriores al inicio del registro." )).font(.footnote).foregroundColor(.secondary)
                    } else {
                        Text(L10n.string("No hay historial suficiente para calcular una valoración fiable a esa fecha. El seguimiento comienza en la fecha documentada de cada producto." )).font(.footnote).foregroundColor(.secondary)
                    }
                }
                Section(L10n.string("Saldos pendientes actuales")) {
                    KeyValueRow(title: L10n.string("Total por cobrar"), value: UIFormat.cup(activeOrders.reduce(0) { $0 + $1.balance }))
                    ForEach(activeOrders) { order in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(order.client.isEmpty ? order.productName : "\(order.client) · \(order.productName)")
                            Text(L10n.format("%@ · saldo %@", order.date, UIFormat.cup(order.balance))).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    Text(L10n.string("Incluye pedidos entregados que todavía tengan saldo; excluye pedidos cancelados. El saldo es actual, no histórico al mes seleccionado." )).font(.footnote).foregroundColor(.secondary)
                }
                Section(L10n.string("Registrar gasto general")) {
                    Picker(L10n.string("Categoría"), selection: $expenseCategory) {
                        ForEach(ExpenseCategory.allCases) { category in Text(L10n.string(category.rawValue)).tag(category) }
                    }
                    DatePicker(L10n.string("Fecha del movimiento"), selection: $expenseDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                    TextField(L10n.string("Importe (CUP)"), text: $expenseAmount).keyboardType(.decimalPad)
                    TextField(L10n.string("Nota opcional"), text: $expenseNote)
                    Button(L10n.string("Guardar gasto")) { saveExpense() }
                        .disabled(!(UIFormat.parse(expenseAmount).map { $0.isFinite && $0.roundedCents > 0 } ?? false))
                    ForEach(periodExpenses) { expense in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.format("%@ · %@ · %@", expense.date, L10n.string(expense.category.rawValue), UIFormat.signedCup(expense.signedAmountCUP)))
                                .font(.caption).foregroundColor(expense.reversalOfID == nil ? .secondary : .orange)
                            if !expense.note.isEmpty { Text(expense.note).font(.caption2).foregroundColor(.secondary) }
                            if expense.reversalOfID == nil {
                                let reversed = reversalTotals[expense.id] ?? 0
                                let remaining = max(0, expense.amountCUP - reversed)
                                if remaining > 0.005 {
                                    Button(L10n.string("Revertir saldo de este gasto")) {
                                        expenseToReverseID = expense.id
                                        showExpenseReversalConfirmation = true
                                    }.font(.caption)
                                }
                            }
                        }
                    }
                }
                Section(L10n.string("Exportación")) {
                    Button { prepareCSV() } label: { Label(L10n.string("Exportar informe CSV"), systemImage: "tablecells") }
                        .disabled(!validPeriod)
                    Text(L10n.string("El CSV detalla ventas, gastos y reversos, cobros/devoluciones, costos asignados, movimientos de inventario, cierre histórico disponible y fotografías actuales." )).font(.footnote).foregroundColor(.secondary)
                }
                if let status = status { Section { Text(status).font(.footnote).foregroundColor(.secondary) } }
                ErrorBanner()
            }
            .navigationTitle(L10n.string("Informes"))
            .confirmationDialog(L10n.string("¿Revertir este gasto?"), isPresented: $showExpenseReversalConfirmation, titleVisibility: .visible) {
                Button(L10n.string("Revertir saldo restante"), role: .destructive) { reverseSelectedExpense() }
                Button(L10n.string("Cancelar"), role: .cancel) { expenseToReverseID = nil }
            } message: {
                Text(L10n.string("Se añadirá un movimiento compensatorio con la fecha elegida. El gasto original no se borra."))
            }
            .fileExporter(isPresented: $showExporter, document: csvDocument, contentType: .commaSeparatedText,
                          defaultFilename: "informe-mercora-\(period).csv") { result in
                if case .failure(let error) = result { status = L10n.format("No se pudo exportar el CSV: %@", error.localizedDescription) }
            }
        }.navigationViewStyle(.stack)
    }

    private func saveExpense() {
        guard let amount = UIFormat.parse(expenseAmount) else { return }
        if store.addExpense(category: expenseCategory, amountCUP: amount, note: expenseNote,
                            date: DateStamp.string(from: expenseDate)) {
            expenseAmount = ""; expenseNote = ""; expenseDate = Date()
            status = L10n.string("Gasto guardado.")
        }
    }
    private func reverseSelectedExpense() {
        defer { expenseToReverseID = nil }
        guard let id = expenseToReverseID,
              let original = store.data.expenses.first(where: { $0.id == id && $0.reversalOfID == nil }) else { return }
        let reversed = store.data.expenses.filter { $0.reversalOfID == id }.reduce(0.0) { $0 + $1.amountCUP }
        let remaining = max(0, original.amountCUP - reversed)
        if store.reverseExpense(expenseID: id, amountCUP: remaining, date: DateStamp.string(from: expenseDate)) {
            status = L10n.string("Reverso guardado; se conserva el gasto original.")
        }
    }
    private func prepareCSV() {
        do {
            csvDocument = CSVReportDocument(data: try makeCSV())
            showExporter = true
        } catch { status = error.localizedDescription }
    }
    private func makeCSV() throws -> Data {
        let header = ["tipo", "fecha", "producto", "piezas", "ingresos_CUP", "ganancia_bruta_CUP", "gastos_directos_CUP", "gastos_generales_CUP", "costos_adicionales_compra_CUP", "pagos_pedido_recibidos_CUP", "ganancia_neta_venta_CUP", "stock_disponible_actual", "saldo_pendiente_CUP", "detalle"]
        var rows = [header]
        for sale in periodSales {
            rows.append(["venta", sale.date, sale.productName, "\(sale.qty)", Self.decimal(sale.revenue), Self.decimal(sale.profit), Self.decimal(sale.directCostsCUP), "", "", "", Self.decimal(sale.netProfit), "", "", ""])
        }
        for expense in periodExpenses {
            rows.append([expense.reversalOfID == nil ? "gasto_general" : "reversion_gasto", expense.date, "", "", "", "", "", Self.decimal(expense.signedAmountCUP), "", "", "", "", "", (expense.reversalOfID.map { "reversa de gasto \($0) · " } ?? "") + "\(expense.category.rawValue) \(expense.note)"])
        }
        for purchase in store.data.purchases where purchase.date.hasPrefix(period) {
            for expense in purchase.ancillaryExpenses {
                if expense.allocations.isEmpty {
                    rows.append(["costo_adicional_compra", purchase.date, purchase.name, "", "", "", "", "", Self.decimal(expense.amountCUP), "", "", "", "", "\(expense.category.rawValue) \(expense.note)"])
                } else {
                    for allocation in expense.allocations {
                        rows.append(["costo_adicional_compra_asignado", purchase.date, allocation.productName, "", "", "", "", "", Self.decimal(allocation.amountCUP), "", "", "", "", "compra=\(purchase.name) · \(expense.category.rawValue) \(expense.note)"])
                    }
                }
            }
        }
        for order in store.data.orders {
            for payment in order.payments where payment.date.hasPrefix(period) {
                let detail = [order.client, order.status, payment.method, payment.note].filter { !$0.isEmpty }.joined(separator: " · ")
                rows.append([payment.kind == .refund ? "devolucion_pedido" : "pago_pedido", payment.date, order.productName, "", "", "", "", "", "", Self.decimal(payment.signedAmountCUP), "", "", "", detail])
            }
        }
        for movement in store.data.inventoryMovements where movement.date.hasPrefix(period) {
            rows.append(["movimiento_inventario", movement.date, movement.productName, "\(movement.quantityDelta)", "", "", "", "", "", "", "", "", "", "\(movement.reason) · costo_unitario_CUP=\(Self.decimal(movement.unitCostCUP)) · ajuste_valor_CUP=\(Self.decimal(movement.valuationAdjustmentCUP))"])
        }
        if let snapshot = historicalInventorySnapshot, let monthEnd = DateStamp.monthEnd(period) {
            rows.append(["valoracion_inventario_cierre", monthEnd, "", "\(snapshot.pieces)", "", "", "", "", "", "", "", "", "", "valor_CUP=\(Self.decimal(snapshot.value))"])
        }
        let movementReferences = Set(store.data.inventoryMovements.compactMap(\.referenceID))
        for adjustment in store.data.inventoryAdjustments where adjustment.date.hasPrefix(period) && !movementReferences.contains(adjustment.id) {
            rows.append(["ajuste_inventario", adjustment.date, adjustment.productName, "\(adjustment.quantityDelta)", "", "", "", "", "", "", "", "", "", adjustment.reason])
        }
        for product in store.data.products {
            let available = product.arrived && !product.archived ? BusinessRules.available(product: product, orders: store.data.orders) : 0
            let detail = product.archived ? "Archivado; no disponible para vender" : (product.arrived ? "Existencia disponible hoy" : "En camino; no disponible para vender")
            rows.append(["existencia_actual", DateStamp.today, product.name, "", "", "", "", "", "", "", "", "\(available)", "", detail])
        }
        for order in activeOrders {
            let detail = order.client.isEmpty ? order.status : "\(order.client) · \(order.status)"
            rows.append(["saldo_pendiente_actual", order.date, order.productName, "\(order.qty)", "", "", "", "", "", "", "", "", Self.decimal(order.balance), detail])
        }
        let csv = rows.map { $0.map(Self.escapeCSV).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
        guard let data = csv.data(using: .utf8) else { throw BusinessRuleError.invalid("No se pudo codificar el CSV en UTF-8.") }
        return data
    }
    private static func decimal(_ value: Double) -> String { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value) }
    private static func escapeCSV(_ value: String) -> String { "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
}

struct CSVReportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
