import SwiftUI

private struct ArchiveUndoNotice: Identifiable {
    let id = UUID()
    let productID: String
    let wasArchived: Bool
}

private struct ProductStockTimelineEntry: Identifiable {
    let id: String
    let date: String
    let title: String
    let detail: String
    let sortKey: String
}

struct InventoryView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var selectedProduct: Product?
    @State private var searchText = ""
    @State private var showArchived = false
    @State private var pendingDeleteID: String?
    @State private var showDeleteConfirmation = false
    @State private var archiveUndoNotice: ArchiveUndoNotice?

    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    private var filteredProducts: [Product] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let inSelectedShelf = store.data.products.filter { $0.archived == showArchived }
        guard !query.isEmpty else { return inSelectedShelf }
        return inSelectedShelf.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.category.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        let reservationCounts = BusinessRules.reservationsByProduct(orders: store.data.orders)
        let visibleProducts = filteredProducts
        return NavigationView {
            List {
                if store.protectedLoadFailure { ErrorBanner() }
                if visibleProducts.isEmpty {
                    EmptyStateCard(title: showArchived ? "No hay productos archivados" : (store.data.products.filter { !$0.archived }.isEmpty ? "Inventario vacío" : "Sin resultados"),
                                   message: showArchived ? "Los productos archivados aparecerán aquí y podrás restaurarlos." : (store.data.products.filter { !$0.archived }.isEmpty ? "Añade un producto o registra una compra para empezar." : "Prueba con otro nombre o categoría."),
                                   symbol: "square.grid.2x2")
                }
                ForEach(visibleProducts) { p in
                    let reserved = reservationCounts[p.id, default: 0]
                    let available = BusinessRules.availableStock(quantity: p.qty, sold: p.sold, reserved: reserved)
                    let availableText = L10n.format(available == 1 ? "%d pieza disponible" : "%d piezas disponibles", available)
                    let reservedText = L10n.format(reserved == 1 ? "%d pieza reservada" : "%d piezas reservadas", reserved)
                    Button { selectedProduct = p } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(p.name).font(.headline).foregroundColor(.primary)
                                Spacer(minLength: 8)
                                StatusBadge(title: p.marketPriceCUP > 0 ? BusinessRules.verdict(cost: p.costCUP, market: p.marketPriceCUP) : "Precio pendiente",
                                            color: p.marketPriceCUP <= 0 ? .orange : (p.marketPriceCUP > p.costCUP ? .green : .orange))
                            }
                            Text(L10n.format("Costo/pieza %@ · %@ %@", UIFormat.cupPrecise(p.costCUP), L10n.string(p.marketPriceCUP > 0 ? "Observado/pieza" : "Orientativo/pieza"), UIFormat.cup(p.marketPriceCUP > 0 ? p.marketPriceCUP : p.suggestedPriceCUP)))
                                .font(.caption).foregroundColor(.secondary)
                            Text(L10n.format("%@ · %@%@", availableText, reservedText, p.arrived ? "" : " · " + L10n.string("En camino")))
                                .font(.caption2).foregroundColor(.secondary)
                            if p.piecesPerUnit > 1 { Text(L10n.format("Cada paquete contiene %d piezas.", p.piecesPerUnit)).font(.caption2).foregroundColor(.secondary) }
                            if let customWeight = p.customWeightLbPerPiece {
                                Text(L10n.format("Peso personalizado por pieza: %@ lb", UIFormat.number(customWeight, digits: 4))).font(.caption2).foregroundColor(.secondary)
                            } else if let tier = p.weightTier {
                                Text(L10n.format("Categoría de peso por pieza: %@", L10n.string(tier.rawValue.lowercased()))).font(.caption2).foregroundColor(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }
                    .buttonStyle(InteractiveButtonStyle(enabled: !reduceMotion && store.data.config.effects))
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button { selectedProduct = p } label: { Label(L10n.string("Abrir"), systemImage: "arrow.up.right") }
                            .tint(AppTheme.accent)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if showArchived {
                            Button {
                                setArchived(p.id, false)
                            } label: { Label(L10n.string("Restaurar"), systemImage: "tray.and.arrow.up") }
                            .tint(.blue)
                        } else {
                            Button {
                                setArchived(p.id, true)
                            } label: { Label(L10n.string("Archivar"), systemImage: "archivebox") }
                            .tint(.orange)
                        }
                        if store.canPermanentlyDeleteProduct(productID: p.id) {
                            Button(role: .destructive) {
                                pendingDeleteID = p.id
                                showDeleteConfirmation = true
                            } label: { Label(L10n.string("Eliminar"), systemImage: "trash") }
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let notice = archiveUndoNotice {
                    AppStatusNotice(
                        message: notice.wasArchived ? "Producto archivado" : "Producto restaurado",
                        symbol: notice.wasArchived ? "archivebox.fill" : "tray.and.arrow.up.fill",
                        actionTitle: "Deshacer",
                        action: { setArchived(notice.productID, !notice.wasArchived, showUndo: false) },
                        actionHint: "Revierte el último cambio de archivo."
                    )
                    .transition(.opacity)
                }
            }
            .task(id: archiveUndoNotice?.id) {
                guard archiveUndoNotice != nil else { return }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(motionEnabled ? AppMotion.subtle : nil) { archiveUndoNotice = nil }
            }
            .listStyle(.insetGrouped)
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visibleProducts.map(\.id))
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visibleProducts.isEmpty)
            .searchable(text: $searchText, prompt: L10n.string("Producto o categoría"))
            .navigationTitle(L10n.string(showArchived ? "Archivados" : "Inventario"))
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(L10n.string(showArchived ? "Activos" : "Archivados")) {
                        AppMotion.perform(motionEnabled) { showArchived.toggle() }
                    }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                        .accessibilityHint(L10n.string(showArchived ? "Vuelve a los productos activos." : "Muestra los productos archivados."))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppMotion.perform(motionEnabled) { showAdd = true } } label: { Label(L10n.string("Producto"), systemImage: "plus") }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                }
            }
            .sheet(isPresented: $showAdd) { ProductFormView() }
            .sheet(item: $selectedProduct) { p in ProductDetailView(productID: p.id) }
            .confirmationDialog(L10n.string("¿Eliminar permanentemente este producto?"), isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button(L10n.string("Eliminar producto"), role: .destructive) {
                    if let id = pendingDeleteID {
                        var saved = false
                        AppMotion.perform(motionEnabled) { saved = store.permanentlyDeleteProduct(productID: id) }
                        if saved { AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound) }
                    }
                    pendingDeleteID = nil
                }
                Button(L10n.string("Cancelar"), role: .cancel) { pendingDeleteID = nil }
            } message: {
                Text(L10n.string("Esta acción no se puede deshacer. Los productos con ventas, pedidos o una compra en camino solo se pueden archivar para conservar el historial."))
            }
        }.navigationViewStyle(.stack)
    }

    private func setArchived(_ productID: String, _ archived: Bool, showUndo: Bool = true) {
        var saved = false
        AppMotion.perform(motionEnabled) {
            saved = store.archiveProduct(productID: productID, archived: archived)
            archiveUndoNotice = saved && showUndo ? ArchiveUndoNotice(productID: productID, wasArchived: archived) : nil
        }
        if saved { AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound) }
    }
}

struct ProductFormView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var category = "Otros"
    @State private var cost = ""
    @State private var costIsPerPiece = false
    @State private var market = ""
    @State private var quantity = "1"
    @State private var quantityIsPieces = false
    @State private var piecesPerUnit = "1"
    @State private var tier = ""
    @State private var customWeight = ""
    @State private var attemptedSave = false
    @State private var saving = false

    var body: some View {
        NavigationView {
            Form {
                Section(L10n.string("Producto")) {
                    TextField(L10n.string("Nombre"), text: $name).keyboardType(.default)
                    if attemptedSave && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(L10n.string("Escribe el nombre del producto.")).font(.caption).foregroundColor(.orange)
                    }
                    Picker(L10n.string("Categoría"), selection: $category) { ForEach(["Accesorios", "Ropa", "Electrónica", "Hogar", "Otros"], id: \.self) { Text(L10n.string($0)).tag($0) } }
                    if quantityIsPieces {
                        Text(L10n.string("Costo de compra por pieza"))
                            .font(.caption).foregroundColor(.secondary)
                            .transition(.opacity)
                    } else {
                        Picker(L10n.string("Costo ingresado por"), selection: $costIsPerPiece) {
                            Text(L10n.string("Paquete")).tag(false)
                            Text(L10n.string("Pieza")).tag(true)
                        }
                        .pickerStyle(.segmented)
                        .transition(.opacity)
                    }
                    TextField(L10n.string(quantityIsPieces || costIsPerPiece ? "Costo real por pieza (CUP)" : "Costo real por paquete (CUP)"), text: $cost).keyboardType(.decimalPad)
                    if showCostError { Text(L10n.string("El costo debe ser un número mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    TextField(L10n.string("Precio de venta observado por pieza · opcional (CUP)"), text: $market).keyboardType(.decimalPad)
                    if !marketValid { Text(L10n.string("El precio observado debe ser un número igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    Text(L10n.string("Cómo compras este producto"))
                        .font(.caption).foregroundColor(.secondary)
                    Picker(L10n.string("Cómo compras este producto"), selection: $quantityIsPieces) {
                        Text(L10n.string("Paquete")).tag(false)
                        Text(L10n.string("Pieza")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityHint(L10n.string("Elige si contarás la cantidad por paquetes o por piezas sueltas."))
                    TextField(L10n.string(quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes"), text: $quantity).keyboardType(.numberPad)
                    if showQuantityError { Text(L10n.string("La cantidad debe ser un entero mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    if !quantityIsPieces {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField(L10n.string("Piezas dentro de cada paquete"), text: $piecesPerUnit).keyboardType(.numberPad)
                            if showPiecesPerUnitError { Text(L10n.string("Las piezas por paquete deben ser un entero mayor que cero.")).font(.caption).foregroundColor(.orange) }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    tierPicker
                    if tier == "custom" {
                        TextField(L10n.string("Peso personalizado por pieza · lb"), text: $customWeight).keyboardType(.decimalPad)
                        if !customWeightValid { Text(L10n.string("El peso personalizado debe ser mayor que cero.")).font(.caption).foregroundColor(.orange) }
                    }
                }
                Section { Text(L10n.string(quantityIsPieces ? "La cantidad y el costo están expresados por pieza; el inventario guardará cada unidad como una pieza disponible." : (costIsPerPiece ? "El costo que escribiste es por pieza. La cantidad y las piezas por paquete convierten automáticamente el total a existencias individuales." : "La cantidad y el costo de compra son por paquete. El precio local se registra por pieza; el inventario convierte automáticamente los paquetes en piezas disponibles."))).font(.footnote).foregroundColor(.secondary) }
                ErrorBanner()
            }
            .animation(motionEnabled ? AppMotion.subtle : nil, value: quantityIsPieces)
            .onChange(of: quantityIsPieces) { selected in
                if selected { costIsPerPiece = true }
            }
            .keyboardDismissToolbar()
            .navigationTitle(L10n.string("Nuevo producto"))
            .navigationBarItems(leading: Button(L10n.string("Cancelar")) { dismiss() }, trailing: Button(L10n.string("Guardar")) { save() }.disabled(saving))
        }.navigationViewStyle(.stack)
    }
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    private var tierPicker: some View {
        Picker(L10n.string("Categoría de peso por pieza"), selection: $tier) {
            Text(L10n.string("Sin especificar")).tag("")
            ForEach(WeightTier.allCases) { item in Text(L10n.string(item.rawValue == "Normal" ? "Normal · mediano" : item.rawValue)).tag(item.rawValue) }
            Text(L10n.string("Personalizado")).tag("custom")
        }
    }
    private var marketValid: Bool {
        market.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (UIFormat.parse(market).map { $0.isFinite && $0 >= 0 } ?? false)
    }
    private var costValid: Bool { UIFormat.parse(cost).map { $0.isFinite && $0 > 0 } ?? false }
    private var customWeightValid: Bool { UIFormat.parse(customWeight).map { $0.isFinite && $0 > 0 } ?? false }
    private var quantityValid: Bool { (Int(quantity) ?? 0) > 0 }
    private var piecesPerUnitValid: Bool { quantityIsPieces || (Int(piecesPerUnit) ?? 0) > 0 }
    private var showCostError: Bool { (attemptedSave || !cost.isEmpty) && !costValid }
    private var showQuantityError: Bool { (attemptedSave || !quantity.isEmpty) && !quantityValid }
    private var showPiecesPerUnitError: Bool { (attemptedSave || !piecesPerUnit.isEmpty) && !piecesPerUnitValid }
    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && costValid &&
        quantityValid && piecesPerUnitValid && marketValid && (tier != "custom" || customWeightValid)
    }
    private func save() {
        attemptedSave = true
        guard valid, !saving else { return }
        saving = true
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            let enteredCost = UIFormat.parse(cost) ?? 0
            let pieces = quantityIsPieces ? 1 : (Int(piecesPerUnit) ?? 1)
            let packageCost = costIsPerPiece ? enteredCost * Double(pieces) : enteredCost
            saved = store.addProduct(name: name, category: category, cost: packageCost,
                                     quantity: Int(quantity) ?? 0, piecesPerUnit: pieces,
                                     marketPrice: UIFormat.parse(market) ?? 0, tier: WeightTier(rawValue: tier),
                                     customWeightLbPerPiece: tier == "custom" ? UIFormat.parse(customWeight) : nil)
        }
        if saved {
            AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
            dismiss()
        } else {
            saving = false
        }
    }
}

struct ProductDetailView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    let productID: String
    @State private var saleQty = "1"
    @State private var salePrice = ""
    @State private var saleDirectCosts = "0"
    @State private var stockDelta = ""
    @State private var stockReason = ""
    @State private var editedName = ""
    @State private var editedCategory = "Otros"
    @State private var editedCost = ""
    @State private var newMarket = ""
    @State private var newQuantity = ""
    @State private var newPiecesPerUnit = ""
    @State private var tier = ""
    @State private var customWeight = ""
    @State private var attemptedEditSave = false

    private var product: Product? { store.data.products.first { $0.id == productID } }
    private var stockTimeline: [ProductStockTimelineEntry] {
        let salesByID = Dictionary(store.data.sales.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var rows = store.data.inventoryMovements.filter { $0.productID == productID }.map { event in
            let linkedSale = event.referenceID.flatMap { salesByID[$0] }
            let detail: String
            if let sale = linkedSale {
                detail = L10n.format("%d piezas · venta %@ · neta %@", sale.qty, UIFormat.cup(sale.revenue), UIFormat.cup(sale.netProfit))
            } else if event.quantityDelta == 0 {
                detail = L10n.format("Revaloración del inventario %@", UIFormat.signedCup(event.valuationAdjustmentCUP))
            } else {
                detail = L10n.format("%@ piezas · costo unitario %@", event.quantityDelta > 0 ? "+\(event.quantityDelta)" : "\(event.quantityDelta)", UIFormat.cupPrecise(event.unitCostCUP))
            }
            let title: String
            if event.reason.hasPrefix("Recepción de compra: ") {
                title = L10n.format("Recepción de compra: %@", String(event.reason.dropFirst("Recepción de compra: ".count)))
            } else {
                title = L10n.string(event.reason)
            }
            return ProductStockTimelineEntry(id: event.id, date: event.date, title: title,
                detail: detail, sortKey: "\(event.date)-\(String(format: "%020.3f", event.timestamp))")
        }
        let movementReferences = Set(store.data.inventoryMovements.compactMap(\.referenceID))
        for sale in store.data.sales where sale.productId == productID && !movementReferences.contains(sale.id) {
            rows.append(ProductStockTimelineEntry(id: "legacy-sale-\(sale.id)", date: sale.date,
                title: L10n.string("Venta (registro histórico)"),
                detail: L10n.format("%d piezas · venta %@ · neta %@", sale.qty, UIFormat.cup(sale.revenue), UIFormat.cup(sale.netProfit)),
                sortKey: "\(sale.date)-00000000000000000000"))
        }
        for adjustment in store.data.inventoryAdjustments where adjustment.productID == productID && !movementReferences.contains(adjustment.id) {
            rows.append(ProductStockTimelineEntry(id: "legacy-adjust-\(adjustment.id)", date: adjustment.date,
                title: L10n.string(adjustment.reason), detail: L10n.format("%@ piezas", adjustment.quantityDelta > 0 ? "+\(adjustment.quantityDelta)" : "\(adjustment.quantityDelta)"),
                sortKey: "\(adjustment.date)-00000000000000000000"))
        }
        if let baseline = store.data.inventoryBaselines.first(where: { $0.productID == productID }) {
            rows.append(ProductStockTimelineEntry(id: "baseline-\(baseline.id)", date: baseline.date,
                title: L10n.string("Inicio del historial de existencias"),
                detail: L10n.format("%d piezas · %@", baseline.quantityOnHand, L10n.string("No se reconstruyen movimientos anteriores")),
                sortKey: "\(baseline.date)-00000000000000000000"))
        }
        return rows.sorted { $0.sortKey > $1.sortKey }
    }
    private var quantityValid: Bool {
        let trimmed = newQuantity.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (Int(trimmed).map { $0 >= 0 } ?? false)
    }
    private var piecesPerUnitValid: Bool {
        let trimmed = newPiecesPerUnit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (Int(trimmed).map { $0 > 0 } ?? false)
    }
    private var customWeightValid: Bool {
        let trimmed = customWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (UIFormat.parse(trimmed).map { $0.isFinite && $0 > 0 } ?? false)
    }
    private var categoryOptions: [String] {
        let standard = ["Accesorios", "Ropa", "Electrónica", "Hogar", "Otros"]
        return editedCategory.isEmpty || standard.contains(editedCategory) ? standard : [editedCategory] + standard
    }
    private var editedNameValid: Bool { !editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var editedCostValue: Double? { UIFormat.parse(editedCost).flatMap { $0.isFinite && $0 > 0 ? $0 : nil } }
    private var editedMarketValue: Double? {
        let trimmed = newMarket.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        return UIFormat.parse(trimmed).flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }
    var body: some View {
        NavigationView {
            Form {
                if let p = product {
                    Section(p.name) {
                        KeyValueRow(title: "Costo por pieza", value: UIFormat.cupPrecise(p.costCUP))
                        if p.piecesPerUnit > 1 { KeyValueRow(title: "Piezas por paquete de compra", value: "\(p.piecesPerUnit)") }
                        if let customWeight = p.customWeightLbPerPiece {
                            KeyValueRow(title: "Peso personalizado por pieza", value: "\(UIFormat.number(customWeight, digits: 4)) lb")
                        } else if let tier = p.weightTier {
                            KeyValueRow(title: "Categoría de peso por pieza", value: tier.rawValue)
                        }
                        KeyValueRow(title: "Precio sugerido por pieza (orientativo)", value: UIFormat.cup(p.suggestedPriceCUP))
                        KeyValueRow(title: "Stock disponible", value: "\(BusinessRules.available(product: p, orders: store.data.orders)) piezas")
                    }
                    Section(L10n.string("Registrar venta de piezas")) {
                        TextField(L10n.string("Cantidad de piezas"), text: $saleQty).keyboardType(.numberPad)
                        TextField(L10n.string("Precio de venta por pieza (CUP)"), text: $salePrice).keyboardType(.decimalPad)
                        TextField(L10n.string("Gastos directos de esta venta (CUP) · opcional"), text: $saleDirectCosts).keyboardType(.decimalPad)
                        Text(L10n.string("Ganancia bruta = venta menos costo de inventario. Ganancia neta estimada = ganancia bruta menos este gasto directo; no incluye gastos generales."))
                            .font(.footnote).foregroundColor(.secondary)
                        Button(L10n.string("Confirmar venta")) {
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) {
                                saved = store.recordSale(productID: p.id, quantity: Int(saleQty) ?? 0, unitPrice: UIFormat.parse(salePrice) ?? 0,
                                    directCostsCUP: UIFormat.parse(saleDirectCosts) ?? 0)
                            }
                            if saved {
                                AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
                                dismiss()
                            }
                        }.disabled(p.archived || !p.arrived || !saleInputValid(for: p))
                        if p.archived {
                            Text(L10n.string("El producto está archivado. Restáuralo desde Inventario para registrar ventas.")).font(.footnote).foregroundColor(.orange)
                        } else if !p.arrived {
                            Text(L10n.string("La compra todavía no ha llegado.")).font(.footnote).foregroundColor(.orange)
                        } else if !saleInputValid(for: p) {
                            Text(L10n.string("Introduce una cantidad disponible y un precio mayor que cero.")).font(.footnote).foregroundColor(.orange)
                        }
                    }
                    Section(L10n.string("Ajuste de inventario con motivo")) {
                        TextField(L10n.string("Cambio de piezas (+ o −)"), text: $stockDelta).keyboardType(.numbersAndPunctuation)
                        TextField(L10n.string("Motivo (pérdida, hallazgo, corrección…)"), text: $stockReason)
                        Button(L10n.string("Registrar ajuste")) {
                            guard let delta = Int(stockDelta), !stockReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                            if store.adjustInventory(productID: p.id, delta: delta, reason: stockReason) {
                                stockDelta = ""; stockReason = ""
                                AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
                            }
                        }.disabled(Int(stockDelta) == nil || stockReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    Section(L10n.string("Cronología de existencias")) {
                        if stockTimeline.isEmpty {
                            Text(L10n.string("Aún no hay movimientos registrados desde que comenzó el historial."))
                                .font(.footnote).foregroundColor(.secondary)
                        }
                        ForEach(stockTimeline.prefix(30)) { event in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.format("%@ · %@", event.date == "Fecha no registrada" ? L10n.string(event.date) : event.date, event.title))
                                    .font(.subheadline)
                                Text(event.detail).font(.caption).foregroundColor(.secondary)
                            }.padding(.vertical, 2)
                        }
                    }
                    Section(L10n.string("Editar ficha")) {
                        TextField(L10n.string("Nombre del producto"), text: $editedName).keyboardType(.default)
                        if attemptedEditSave && !editedNameValid {
                            Text(L10n.string("Escribe un nombre para el producto.")).font(.caption).foregroundColor(.orange)
                        }
                        Picker(L10n.string("Categoría"), selection: $editedCategory) {
                            ForEach(categoryOptions, id: \.self) { Text(L10n.string($0)).tag($0) }
                        }
                        TextField(L10n.string("Costo actual por pieza (CUP)"), text: $editedCost).keyboardType(.decimalPad)
                        if attemptedEditSave && editedCostValue == nil {
                            Text(L10n.string("El costo por pieza debe ser mayor que cero.")).font(.caption).foregroundColor(.orange)
                        }
                        TextField(L10n.string("Precio local observado por pieza (CUP) · opcional"), text: $newMarket).keyboardType(.decimalPad)
                        if attemptedEditSave && editedMarketValue == nil {
                            Text(L10n.string("El precio debe ser igual o mayor que cero, o déjalo vacío si no tienes observación.")).font(.caption).foregroundColor(.orange)
                        }
                        TextField(L10n.string("Cantidad total de piezas en inventario"), text: $newQuantity).keyboardType(.numberPad)
                        if !quantityValid { Text(L10n.string("La cantidad debe ser un número entero igual o mayor que cero.")).font(.caption).foregroundColor(.orange) }
                        TextField(L10n.string("Piezas dentro de cada paquete"), text: $newPiecesPerUnit).keyboardType(.numberPad)
                        if !piecesPerUnitValid { Text(L10n.string("Las piezas por paquete deben ser un entero mayor que cero.")).font(.caption).foregroundColor(.orange) }
                        Picker(L10n.string("Categoría de peso por pieza"), selection: $tier) {
                            Text(L10n.string("Sin especificar")).tag("")
                            ForEach(WeightTier.allCases) { tier in Text(L10n.string(tier.rawValue == "Normal" ? "Normal · mediano" : tier.rawValue)).tag(tier.rawValue) }
                            Text(L10n.string("Personalizado")).tag("custom")
                        }
                        if tier == "custom" {
                            TextField(L10n.string("Peso personalizado por pieza · lb"), text: $customWeight).keyboardType(.decimalPad)
                            if !customWeightValid || customWeight.isEmpty { Text(L10n.string("Ingresa un valor mayor que cero.")).font(.caption).foregroundColor(.orange) }
                        }
                        Text(L10n.string("Los cambios actualizan la ficha vigente. Ventas, pedidos y compras anteriores conservan su historial."))
                            .font(.footnote).foregroundColor(.secondary)
                        Button(L10n.string("Guardar ficha")) {
                            attemptedEditSave = true
                            guard editedNameValid, let cost = editedCostValue, let market = editedMarketValue,
                                  quantityValid, piecesPerUnitValid, customWeightValid else { return }
                            let q = newQuantity.isEmpty ? nil : Int(newQuantity)
                            let pieceCount = newPiecesPerUnit.isEmpty ? nil : Int(newPiecesPerUnit)
                            let selectedTier = tier == "custom" ? nil : WeightTier(rawValue: tier)
                            let enteredCustomWeight = tier == "custom" ? UIFormat.parse(customWeight) : nil
                            guard tier != "custom" || enteredCustomWeight != nil else { return }
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) {
                                saved = store.updateProduct(productID: p.id,
                                                            name: editedName.trimmingCharacters(in: .whitespacesAndNewlines),
                                                            category: editedCategory, costCUP: cost, marketPriceCUP: market,
                                                            quantity: q, weightTier: selectedTier,
                                                            clearWeightTier: tier.isEmpty || tier == "custom", piecesPerUnit: pieceCount,
                                                            customWeightLbPerPiece: enteredCustomWeight,
                                                            clearCustomWeight: tier != "custom")
                            }
                            if saved {
                                AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
                                dismiss()
                            }
                        }
                    }
                    ErrorBanner()
                }
            }
            .keyboardDismissToolbar()
            .navigationTitle(L10n.string("Producto"))
            .navigationBarItems(trailing: Button(L10n.string("Listo")) { dismiss() })
            .onAppear {
                if let p = product {
                    editedName = p.name
                    editedCategory = p.category
                    editedCost = UIFormat.number(p.costCUP, digits: 2)
                    salePrice = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : ""
                    newMarket = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : ""
                    newQuantity = "\(p.qty)"
                    newPiecesPerUnit = "\(p.piecesPerUnit)"
                    tier = p.customWeightLbPerPiece != nil ? "custom" : (p.weightTier?.rawValue ?? "")
                    customWeight = p.customWeightLbPerPiece.map { UIFormat.number($0, digits: 4) } ?? ""
                }
            }
        }.navigationViewStyle(.stack)
    }

    private func saleInputValid(for product: Product) -> Bool {
        let quantity = Int(saleQty) ?? 0
        let price = UIFormat.parse(salePrice) ?? 0
        let directText = saleDirectCosts.trimmingCharacters(in: .whitespacesAndNewlines)
        let directCost = directText.isEmpty ? 0 : (UIFormat.parse(directText) ?? -1)
        return quantity > 0 && quantity <= BusinessRules.available(product: product, orders: store.data.orders) &&
            price.isFinite && price > 0 && directCost.isFinite && directCost >= 0
    }
}

struct OrdersView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var showPayment = false
    @State private var paymentOrderID: String?
    @State private var presetPaymentAmount: Double?
    @State private var searchText = ""
    @State private var pendingCancellationID: String?
    @State private var showCancelConfirmation = false
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }
    private func openPayment(for order: BusinessOrder, amount: Double? = nil) {
        paymentOrderID = order.id
        presetPaymentAmount = amount
        showPayment = true
    }
    private var filteredOrders: [BusinessOrder] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.data.orders }
        return store.data.orders.filter { $0.client.localizedCaseInsensitiveContains(query) || $0.productName.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        let visibleOrders = filteredOrders
        NavigationView {
            List {
                Section { KeyValueRow(title: "Por cobrar", value: UIFormat.cup(store.data.orders.filter { $0.status != "cancelado" }.reduce(0) { $0 + $1.balance })) }
                if visibleOrders.isEmpty {
                    EmptyStateCard(title: store.data.orders.isEmpty ? "No hay pedidos" : "Sin resultados",
                                   message: store.data.orders.isEmpty ? "Crea un pedido desde el botón Nuevo o desde Inicio." : "Prueba con otro cliente o producto.",
                                   symbol: "doc.text")
                }
                ForEach(visibleOrders) { order in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(order.client.isEmpty ? order.productName : order.client).font(.headline)
                            Spacer(minLength: 8)
                            StatusBadge(title: statusTitle(order.status, order.balance), color: statusColor(order.status, order.balance))
                                .id(statusTitle(order.status, order.balance))
                                .transition(.scale(scale: 0.82, anchor: .trailing).combined(with: .opacity))
                        }
                        let orderQuantity = L10n.format(order.qty == 1 ? "%d pieza" : "%d piezas", order.qty)
                        Text(L10n.format("%@ · %@ × %@/pieza", order.productName, orderQuantity, UIFormat.cup(order.price))).font(.subheadline)
                        Text(L10n.format("Pagado %@ · Saldo %@ · %@", UIFormat.cup(order.deposit), UIFormat.cup(order.balance), order.date == "Fecha no registrada" ? L10n.string(order.date) : order.date)).font(.caption).foregroundColor(.secondary)
                        if let deliveredDate = order.deliveredDate {
                            Text(L10n.format("Entregado el %@", deliveredDate)).font(.caption2).foregroundColor(.secondary)
                        }
                        if let cancelledDate = order.cancelledDate {
                            Text(L10n.format("Cancelado el %@", cancelledDate)).font(.caption2).foregroundColor(.secondary)
                        }
                        if !order.payments.isEmpty {
                            Text(L10n.format("%d movimientos financieros registrados", order.payments.count)).font(.caption2).foregroundColor(.secondary)
                            ForEach(order.payments) { payment in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(L10n.format("%@ · %@ · %@ · %@", payment.kind == .refund ? L10n.string("Devolución") : L10n.string("Pago"), payment.date == "Fecha no registrada" ? L10n.string(payment.date) : payment.date, UIFormat.signedCup(payment.signedAmountCUP), ["Histórico", "No especificado"].contains(payment.method) ? L10n.string(payment.method) : payment.method)).font(.caption2).foregroundColor(payment.kind == .refund ? .orange : .secondary)
                                    if !payment.note.isEmpty { Text(payment.note).font(.caption2).foregroundColor(.secondary) }
                                }
                            }
                        }
                        if order.status != "entregado" && order.status != "cancelado" {
                            HStack {
                                if order.balance > 0 { Button(L10n.string("Marcar pagado")) { openPayment(for: order, amount: order.balance) }.buttonStyle(.bordered) }
                                Button(L10n.string("Entregar")) { performOrderAction { store.deliverOrder(order.id) } }.buttonStyle(.borderedProminent)
                                Button(L10n.string("Cancelar")) { requestCancellation(order.id) }.buttonStyle(.bordered)
                            }.font(.caption)
                        }
                        if (order.status == "cancelado" && order.deposit > 0) ||
                            (order.status != "cancelado" && (order.balance > 0 || order.deposit > 0)) {
                            Button(L10n.string("Registrar cobro / devolución")) { openPayment(for: order) }
                                .buttonStyle(.bordered).font(.caption)
                        }
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if order.balance > 0 && order.status != "entregado" && order.status != "cancelado" {
                            Button { openPayment(for: order, amount: order.balance) } label: { Label(L10n.string("Pagado"), systemImage: "checkmark") }
                                .tint(.green)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if order.status != "entregado" && order.status != "cancelado" {
                            Button { performOrderAction { store.deliverOrder(order.id) } } label: { Label(L10n.string("Entregar"), systemImage: "shippingbox") }
                                .tint(AppTheme.accent)
                            Button(role: .destructive) { requestCancellation(order.id) } label: {
                                Label(L10n.string("Cancelar"), systemImage: "xmark")
                            }
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
                ErrorBanner()
            }
            .listStyle(.insetGrouped)
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visibleOrders.map(\.id))
            .animation(motionEnabled ? AppMotion.subtle : nil, value: visibleOrders.map(\.status))
            .searchable(text: $searchText, prompt: L10n.string("Cliente o producto"))
            .navigationTitle(L10n.string("Pedidos"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppMotion.perform(motionEnabled) { showAdd = true } } label: { Label(L10n.string("Nuevo"), systemImage: "plus") }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                }
            }
            .sheet(isPresented: $showAdd) { NewOrderView() }
            .sheet(isPresented: $showPayment) {
                if let orderID = paymentOrderID { AddOrderPaymentView(orderID: orderID, initialAmount: presetPaymentAmount) }
            }
            .confirmationDialog(L10n.string("¿Cancelar este pedido?"), isPresented: $showCancelConfirmation, titleVisibility: .visible) {
                Button(L10n.string("Cancelar pedido"), role: .destructive) {
                    if let orderID = pendingCancellationID {
                        performOrderAction { store.cancelOrder(orderID) }
                    }
                    pendingCancellationID = nil
                }
                Button(L10n.string("Seguir con el pedido"), role: .cancel) { pendingCancellationID = nil }
            } message: {
                Text(L10n.string("El pedido dejará de reservar piezas y quedará cancelado. Los pagos se conservan; las devoluciones no se registran automáticamente."))
            }
        }.navigationViewStyle(.stack)
    }
    private func requestCancellation(_ orderID: String) {
        pendingCancellationID = orderID
        showCancelConfirmation = true
    }

    private func performOrderAction(_ action: () -> Bool) {
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) { saved = action() }
        if saved { AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound) }
    }

    private func statusColor(_ status: String, _ balance: Double) -> Color {
        if status == "cancelado" { return .secondary }
        if status == "entregado" { return AppTheme.accent }
        if balance <= 0 { return .green }
        return .orange
    }

    private func statusTitle(_ status: String, _ balance: Double) -> String {
        if status == "entregado" { return "Entregado" }
        if status == "cancelado" { return "Cancelado" }
        if balance <= 0 { return "Pagado" }
        return "Pendiente"
    }
}

struct NewOrderView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var client = ""
    @State private var productID = ""
    @State private var quantity = "1"
    @State private var price = ""
    @State private var deposit = "0"

    private var choices: [Product] {
        let reservations = BusinessRules.reservationsByProduct(orders: store.data.orders)
        return store.data.products.filter { product in
            !product.archived && product.arrived && BusinessRules.availableStock(
                quantity: product.qty, sold: product.sold, reserved: reservations[product.id, default: 0]
            ) > 0
        }
    }
    private var selected: Product? { choices.first { $0.id == productID } ?? choices.first }
    private var selectedQuantityLabel: String { "Cantidad de piezas" }
    private var selectedPriceLabel: String { "Precio por pieza (CUP)" }

    var body: some View {
        NavigationView {
            Form {
                if choices.isEmpty {
                    Text(L10n.string("No hay productos recibidos con piezas disponibles para reservar.")).foregroundColor(.secondary)
                } else {
                    Section(L10n.string("Pedido")) {
                        TextField(L10n.string("Cliente (opcional)"), text: $client).keyboardType(.default)
                        Picker(L10n.string("Producto"), selection: $productID) {
                            ForEach(choices) { p in
                                let availablePieces = BusinessRules.available(product: p, orders: store.data.orders)
                                let availabilityText = L10n.format(availablePieces == 1 ? "%d pieza disponible" : "%d piezas disponibles", availablePieces)
                                Text(L10n.format("%@ · %@", p.name, availabilityText)).tag(p.id)
                            }
                        }
                        TextField(L10n.string(selectedQuantityLabel), text: $quantity).keyboardType(.numberPad)
                        TextField(L10n.string(selectedPriceLabel), text: $price).keyboardType(.decimalPad)
                        TextField(L10n.string("Anticipo (CUP)"), text: $deposit).keyboardType(.decimalPad)
                        if (UIFormat.parse(deposit) ?? -1) > (UIFormat.parse(price) ?? 0) * Double(Int(quantity) ?? 0) {
                            Text(L10n.string("El anticipo no puede superar el total del pedido.")).font(.caption).foregroundColor(.orange)
                        }
                    }
                }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .navigationTitle(L10n.string("Nuevo pedido"))
            .navigationBarItems(leading: Button(L10n.string("Cancelar")) { dismiss() }, trailing: Button(L10n.string("Guardar")) { save() }.disabled(!valid || choices.isEmpty))
            .onAppear { if productID.isEmpty { productID = choices.first?.id ?? "" } }
            .onChange(of: productID) { value in
                if let p = choices.first(where: { $0.id == value }), price.isEmpty { price = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : "" }
            }
        }.navigationViewStyle(.stack)
    }
    private var valid: Bool {
        let qty = Int(quantity) ?? 0
        let unitPrice = UIFormat.parse(price) ?? 0
        let paid = UIFormat.parse(deposit) ?? -1
        return client.trimmingCharacters(in: .whitespacesAndNewlines).count <= 100 && qty > 0 &&
            unitPrice.isFinite && unitPrice > 0 && paid.isFinite && paid >= 0 && paid <= unitPrice * Double(qty)
    }
    private func save() {
        guard let p = selected else { return }
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            saved = store.createOrder(client: client.trimmingCharacters(in: .whitespacesAndNewlines), productID: p.id, quantity: Int(quantity) ?? 0,
                                      price: UIFormat.parse(price) ?? 0, deposit: UIFormat.parse(deposit) ?? 0)
        }
        if saved {
            AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
            dismiss()
        }
    }
}

struct AddOrderPaymentView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let orderID: String
    let initialAmount: Double?
    @State private var amount = ""
    @State private var method = "Efectivo"
    @State private var note = ""
    @State private var date = Date()
    @State private var isRefund = false

    init(orderID: String, initialAmount: Double? = nil) {
        self.orderID = orderID
        self.initialAmount = initialAmount
    }

    private var order: BusinessOrder? { store.data.orders.first { $0.id == orderID } }
    private var valid: Bool {
        guard let order = order, let value = UIFormat.parse(amount) else { return false }
        let limit = isRefund ? order.deposit : order.balance
        return value.isFinite && value > 0 && value <= limit + 0.005 &&
            !method.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            method.trimmingCharacters(in: .whitespacesAndNewlines).count <= 80 && note.count <= 300
    }
    var body: some View {
        NavigationView {
            Form {
                if let order = order {
                    Section(L10n.string(isRefund ? "Pagos netos recibidos" : "Saldo pendiente")) {
                        KeyValueRow(title: order.productName, value: UIFormat.cup(isRefund ? order.deposit : order.balance))
                    }
                    Section(L10n.string("Movimiento de pedido")) {
                        if order.status == "cancelado" {
                            Text(L10n.string("Pedido cancelado: solo se pueden registrar devoluciones del importe ya recibido."))
                                .font(.footnote).foregroundColor(.secondary)
                            Text(L10n.string("Devolución")).font(.subheadline.weight(.medium))
                        } else if order.deposit > 0 {
                            Picker(L10n.string("Tipo de movimiento"), selection: $isRefund) {
                                Text(L10n.string("Cobro")).tag(false)
                                Text(L10n.string("Devolución")).tag(true)
                            }.pickerStyle(.segmented)
                        }
                        KeyValueRow(title: isRefund ? L10n.string("Máximo reembolsable") : L10n.string("Saldo por cobrar"),
                                    value: UIFormat.cup(isRefund ? order.deposit : order.balance))
                        TextField(L10n.string(isRefund ? "Importe de devolución (CUP)" : "Importe del pago (CUP)"), text: $amount).keyboardType(.decimalPad)
                        DatePicker(L10n.string("Fecha del movimiento"), selection: $date, displayedComponents: .date).datePickerStyle(.compact)
                        TextField(L10n.string("Método (efectivo, transferencia…)"), text: $method)
                        TextField(L10n.string("Nota opcional"), text: $note)
                    }
                    Section { Text(L10n.string("Se conservarán los cobros y devoluciones con sus fechas; el saldo neto no modifica la venta histórica.")).font(.footnote).foregroundColor(.secondary) }
                }
                ErrorBanner()
            }
            .navigationTitle(L10n.string(isRefund ? "Registrar devolución" : "Registrar pago"))
            .navigationBarItems(leading: Button(L10n.string("Cancelar")) { dismiss() }, trailing: Button(L10n.string("Guardar")) { save() }.disabled(!valid))
            .keyboardDismissToolbar()
            .onAppear {
                let canceled = order?.status == "cancelado"
                isRefund = canceled
                method = canceled ? "No especificado" : "Efectivo"
                date = Date()
                note = ""
                if let initialAmount = initialAmount, !canceled {
                    amount = UIFormat.number(initialAmount, digits: 2)
                } else {
                    amount = ""
                }
            }
            .onChange(of: isRefund) { value in
                method = value ? "No especificado" : "Efectivo"
                amount = ""
            }
        }.navigationViewStyle(.stack)
    }
    private func save() {
        guard let value = UIFormat.parse(amount) else { return }
        let dateStamp = DateStamp.string(from: date)
        let saved = isRefund
            ? store.recordOrderRefund(orderID: orderID, amountCUP: value, method: method, note: note, date: dateStamp)
            : store.recordOrderPayment(orderID: orderID, amountCUP: value, method: method, note: note, date: dateStamp)
        if saved { dismiss() }
    }
}
