import SwiftUI

private struct ArchiveUndoNotice: Identifiable {
    let id = UUID()
    let productID: String
    let wasArchived: Bool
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
                    let availableUnitName = "piezas"
                    Button { selectedProduct = p } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(p.name).font(.headline).foregroundColor(.primary)
                                Spacer(minLength: 8)
                                StatusBadge(title: p.marketPriceCUP > 0 ? BusinessRules.verdict(cost: p.costCUP, market: p.marketPriceCUP) : "Precio pendiente",
                                            color: p.marketPriceCUP <= 0 ? .orange : (p.marketPriceCUP > p.costCUP ? .green : .orange))
                            }
                            Text("Costo/pieza \(UIFormat.cupPrecise(p.costCUP)) · " + (p.marketPriceCUP > 0 ? "Observado/pieza \(UIFormat.cup(p.marketPriceCUP))" : "Orientativo/pieza \(UIFormat.cup(p.suggestedPriceCUP))"))
                                .font(.caption).foregroundColor(.secondary)
                            Text("\(available) \(availableUnitName) disponibles · \(reserved) \(availableUnitName) reservadas" + (p.arrived ? "" : " · En camino"))
                                .font(.caption2).foregroundColor(.secondary)
                            if p.piecesPerUnit > 1 { Text("Cada paquete contiene \(p.piecesPerUnit) piezas.").font(.caption2).foregroundColor(.secondary) }
                            if let customWeight = p.customWeightLbPerPiece {
                                Text("Peso personalizado por pieza: \(UIFormat.number(customWeight, digits: 4)) lb").font(.caption2).foregroundColor(.secondary)
                            } else if let tier = p.weightTier {
                                Text("Categoría de peso por pieza: \(tier.rawValue.lowercased())").font(.caption2).foregroundColor(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }
                    .buttonStyle(InteractiveButtonStyle(enabled: !reduceMotion && store.data.config.effects))
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button { selectedProduct = p } label: { Label("Abrir", systemImage: "arrow.up.right") }
                            .tint(AppTheme.accent)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if showArchived {
                            Button {
                                setArchived(p.id, false)
                            } label: { Label("Restaurar", systemImage: "tray.and.arrow.up") }
                            .tint(.blue)
                        } else {
                            Button {
                                setArchived(p.id, true)
                            } label: { Label("Archivar", systemImage: "archivebox") }
                            .tint(.orange)
                        }
                        if store.canPermanentlyDeleteProduct(productID: p.id) {
                            Button(role: .destructive) {
                                pendingDeleteID = p.id
                                showDeleteConfirmation = true
                            } label: { Label("Eliminar", systemImage: "trash") }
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
            .searchable(text: $searchText, prompt: "Producto o categoría")
            .navigationTitle(showArchived ? "Archivados" : "Inventario")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(showArchived ? "Activos" : "Archivados") {
                        AppMotion.perform(motionEnabled) { showArchived.toggle() }
                    }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                        .accessibilityHint(showArchived ? "Vuelve a los productos activos." : "Muestra los productos archivados.")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppMotion.perform(motionEnabled) { showAdd = true } } label: { Label("Producto", systemImage: "plus") }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                }
            }
            .sheet(isPresented: $showAdd) { ProductFormView() }
            .sheet(item: $selectedProduct) { p in ProductDetailView(productID: p.id) }
            .confirmationDialog("¿Eliminar permanentemente este producto?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                Button("Eliminar producto", role: .destructive) {
                    if let id = pendingDeleteID {
                        var saved = false
                        AppMotion.perform(motionEnabled) { saved = store.permanentlyDeleteProduct(productID: id) }
                        if saved { AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound) }
                    }
                    pendingDeleteID = nil
                }
                Button("Cancelar", role: .cancel) { pendingDeleteID = nil }
            } message: {
                Text("Esta acción no se puede deshacer. Los productos con ventas, pedidos o una compra en camino solo se pueden archivar para conservar el historial.")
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
                Section("Producto") {
                    TextField("Nombre", text: $name).keyboardType(.default)
                    if attemptedSave && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Escribe el nombre del producto.").font(.caption).foregroundColor(.orange)
                    }
                    Picker("Categoría", selection: $category) { ForEach(["Accesorios", "Ropa", "Electrónica", "Hogar", "Otros"], id: \.self) { Text($0) } }
                    if quantityIsPieces {
                        Text("Costo de compra por pieza")
                            .font(.caption).foregroundColor(.secondary)
                            .transition(.opacity)
                    } else {
                        Picker("Costo ingresado por", selection: $costIsPerPiece) {
                            Text("Paquete").tag(false)
                            Text("Pieza").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .transition(.opacity)
                    }
                    TextField(quantityIsPieces || costIsPerPiece ? "Costo real por pieza (CUP)" : "Costo real por paquete (CUP)", text: $cost).keyboardType(.decimalPad)
                    if showCostError { Text("El costo debe ser un número mayor que cero.").font(.caption).foregroundColor(.orange) }
                    TextField("Precio de venta observado por pieza · opcional (CUP)", text: $market).keyboardType(.decimalPad)
                    if !marketValid { Text("El precio observado debe ser un número igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
                    Text("Cómo compras este producto")
                        .font(.caption).foregroundColor(.secondary)
                    Picker("Cómo compras este producto", selection: $quantityIsPieces) {
                        Text("Paquete").tag(false)
                        Text("Pieza").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityHint("Elige si contarás la cantidad por paquetes o por piezas sueltas.")
                    TextField(quantityIsPieces ? "Cantidad de piezas" : "Cantidad de paquetes", text: $quantity).keyboardType(.numberPad)
                    if showQuantityError { Text("La cantidad debe ser un entero mayor que cero.").font(.caption).foregroundColor(.orange) }
                    if !quantityIsPieces {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Piezas dentro de cada paquete", text: $piecesPerUnit).keyboardType(.numberPad)
                            if showPiecesPerUnitError { Text("Las piezas por paquete deben ser un entero mayor que cero.").font(.caption).foregroundColor(.orange) }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    tierPicker
                    if tier == "custom" {
                        TextField("Peso personalizado por pieza · lb", text: $customWeight).keyboardType(.decimalPad)
                        if !customWeightValid { Text("El peso personalizado debe ser mayor que cero.").font(.caption).foregroundColor(.orange) }
                    }
                }
                Section { Text(quantityIsPieces ? "La cantidad y el costo están expresados por pieza; el inventario guardará cada unidad como una pieza disponible." : (costIsPerPiece ? "El costo que escribiste es por pieza. La cantidad y las piezas por paquete convierten automáticamente el total a existencias individuales." : "La cantidad y el costo de compra son por paquete. El precio local se registra por pieza; el inventario convierte automáticamente los paquetes en piezas disponibles.")).font(.footnote).foregroundColor(.secondary) }
                ErrorBanner()
            }
            .animation(motionEnabled ? AppMotion.subtle : nil, value: quantityIsPieces)
            .onChange(of: quantityIsPieces) { selected in
                if selected { costIsPerPiece = true }
            }
            .keyboardDismissToolbar()
            .navigationTitle("Nuevo producto")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(saving))
        }.navigationViewStyle(.stack)
    }
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }

    private var tierPicker: some View {
        Picker("Categoría de peso por pieza", selection: $tier) {
            Text("Sin especificar").tag("")
            ForEach(WeightTier.allCases) { item in Text(item.rawValue == "Normal" ? "Normal · mediano" : item.rawValue).tag(item.rawValue) }
            Text("Personalizado").tag("custom")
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
    @State private var newMarket = ""
    @State private var newQuantity = ""
    @State private var newPiecesPerUnit = ""
    @State private var tier = ""
    @State private var customWeight = ""

    private var product: Product? { store.data.products.first { $0.id == productID } }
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
                    Section("Registrar venta de piezas") {
                        TextField("Cantidad de piezas", text: $saleQty).keyboardType(.numberPad)
                        TextField("Precio de venta por pieza (CUP)", text: $salePrice).keyboardType(.decimalPad)
                        Button("Confirmar venta") {
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) {
                                saved = store.recordSale(productID: p.id, quantity: Int(saleQty) ?? 0, unitPrice: UIFormat.parse(salePrice) ?? 0)
                            }
                            if saved {
                                AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
                                dismiss()
                            }
                        }.disabled(p.archived || !p.arrived || !saleInputValid(for: p))
                        if p.archived {
                            Text("El producto está archivado. Restáuralo desde Inventario para registrar ventas.").font(.footnote).foregroundColor(.orange)
                        } else if !p.arrived {
                            Text("La compra todavía no ha llegado.").font(.footnote).foregroundColor(.orange)
                        } else if !saleInputValid(for: p) {
                            Text("Introduce una cantidad disponible y un precio mayor que cero.").font(.footnote).foregroundColor(.orange)
                        }
                    }
                    Section("Precio de mercado") {
                        TextField("Precio local observado por pieza (CUP)", text: $newMarket).keyboardType(.decimalPad)
                        Button("Guardar observación de hoy") {
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) { saved = store.setMarketPrice(productID: p.id, price: UIFormat.parse(newMarket) ?? 0) }
                            if saved {
                                AppFeedback.confirm(hapticsEnabled: store.data.config.haptics, soundEnabled: store.data.config.sound)
                                dismiss()
                            }
                        }
                    }
                    Section("Existencias y peso") {
                        TextField("Cantidad total de piezas en inventario", text: $newQuantity).keyboardType(.numberPad)
                        if !quantityValid { Text("La cantidad debe ser un número entero igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
                        TextField("Piezas dentro de cada paquete", text: $newPiecesPerUnit).keyboardType(.numberPad)
                        if !piecesPerUnitValid { Text("Las piezas por paquete deben ser un entero mayor que cero.").font(.caption).foregroundColor(.orange) }
                        Picker("Categoría de peso por pieza", selection: $tier) {
                            Text("Sin especificar").tag("")
                            ForEach(WeightTier.allCases) { tier in Text(tier.rawValue == "Normal" ? "Normal · mediano" : tier.rawValue).tag(tier.rawValue) }
                            Text("Personalizado").tag("custom")
                        }
                        if tier == "custom" {
                            TextField("Peso personalizado por pieza · lb", text: $customWeight).keyboardType(.decimalPad)
                            if !customWeightValid || customWeight.isEmpty { Text("Ingresa un valor mayor que cero.").font(.caption).foregroundColor(.orange) }
                        }
                        Button("Guardar cambios") {
                            let q = newQuantity.isEmpty ? nil : Int(newQuantity)
                            let pieceCount = newPiecesPerUnit.isEmpty ? nil : Int(newPiecesPerUnit)
                            let selectedTier = WeightTier(rawValue: tier)
                            let enteredCustomWeight = tier == "custom" ? UIFormat.parse(customWeight) : nil
                            guard quantityValid, piecesPerUnitValid, customWeightValid,
                                  tier != "custom" || enteredCustomWeight != nil,
                                  q != nil || pieceCount != nil || selectedTier != nil || tier.isEmpty || enteredCustomWeight != nil else { return }
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) {
                                saved = store.updateProduct(productID: p.id, quantity: q, weightTier: selectedTier,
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
            .navigationTitle("Producto")
            .navigationBarItems(trailing: Button("Listo") { dismiss() })
            .onAppear {
                if let p = product {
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
        return quantity > 0 && quantity <= BusinessRules.available(product: product, orders: store.data.orders) && price.isFinite && price > 0
    }
}

struct OrdersView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var searchText = ""
    @State private var pendingCancellationID: String?
    @State private var showCancelConfirmation = false
    private var motionEnabled: Bool { !reduceMotion && store.data.config.effects }
    private var filteredOrders: [BusinessOrder] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.data.orders }
        return store.data.orders.filter { $0.client.localizedCaseInsensitiveContains(query) || $0.productName.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        let visibleOrders = filteredOrders
        NavigationView {
            List {
                Section { KeyValueRow(title: "Por cobrar", value: UIFormat.cup(store.data.orders.filter { !["entregado", "cancelado"].contains($0.status) }.reduce(0) { $0 + $1.balance })) }
                if visibleOrders.isEmpty {
                    EmptyStateCard(title: store.data.orders.isEmpty ? "No hay pedidos" : "Sin resultados",
                                   message: store.data.orders.isEmpty ? "Crea un pedido desde el botón Nuevo o desde Inicio." : "Prueba con otro cliente o producto.",
                                   symbol: "doc.text")
                }
                ForEach(visibleOrders) { order in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(order.client).font(.headline)
                            Spacer(minLength: 8)
                            StatusBadge(title: statusTitle(order.status, order.balance), color: statusColor(order.status, order.balance))
                                .id(statusTitle(order.status, order.balance))
                                .transition(.scale(scale: 0.82, anchor: .trailing).combined(with: .opacity))
                        }
                        Text("\(order.productName) · \(order.qty) piezas × \(UIFormat.cup(order.price))/pieza").font(.subheadline)
                        Text("Anticipo \(UIFormat.cup(order.deposit)) · Debe \(UIFormat.cup(order.balance)) · \(order.date)").font(.caption).foregroundColor(.secondary)
                        if order.status != "entregado" && order.status != "cancelado" {
                            HStack {
                                if order.balance > 0 { Button("Marcar pagado") { performOrderAction { store.markOrderPaid(order.id) } }.buttonStyle(.bordered) }
                                Button("Entregar") { performOrderAction { store.deliverOrder(order.id) } }.buttonStyle(.borderedProminent)
                                Button("Cancelar") { requestCancellation(order.id) }.buttonStyle(.bordered)
                            }.font(.caption)
                        }
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if order.balance > 0 && order.status != "entregado" && order.status != "cancelado" {
                            Button { performOrderAction { store.markOrderPaid(order.id) } } label: { Label("Pagado", systemImage: "checkmark") }
                                .tint(.green)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if order.status != "entregado" && order.status != "cancelado" {
                            Button { performOrderAction { store.deliverOrder(order.id) } } label: { Label("Entregar", systemImage: "shippingbox") }
                                .tint(AppTheme.accent)
                            Button(role: .destructive) { requestCancellation(order.id) } label: {
                                Label("Cancelar", systemImage: "xmark")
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
            .searchable(text: $searchText, prompt: "Cliente o producto")
            .navigationTitle("Pedidos")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { AppMotion.perform(motionEnabled) { showAdd = true } } label: { Label("Nuevo", systemImage: "plus") }
                        .buttonStyle(InteractiveButtonStyle(enabled: motionEnabled))
                }
            }
            .sheet(isPresented: $showAdd) { NewOrderView() }
            .confirmationDialog("¿Cancelar este pedido?", isPresented: $showCancelConfirmation, titleVisibility: .visible) {
                Button("Cancelar pedido", role: .destructive) {
                    if let orderID = pendingCancellationID {
                        performOrderAction { store.cancelOrder(orderID) }
                    }
                    pendingCancellationID = nil
                }
                Button("Seguir con el pedido", role: .cancel) { pendingCancellationID = nil }
            } message: {
                Text("El pedido dejará de reservar piezas y quedará marcado como cancelado.")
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
                    Text("No hay productos recibidos con piezas disponibles para reservar.").foregroundColor(.secondary)
                } else {
                    Section("Pedido") {
                        TextField("Cliente", text: $client).keyboardType(.default)
                        Picker("Producto", selection: $productID) {
                            ForEach(choices) { p in
                                Text("\(p.name) · quedan \(BusinessRules.available(product: p, orders: store.data.orders)) piezas").tag(p.id)
                            }
                        }
                        TextField(selectedQuantityLabel, text: $quantity).keyboardType(.numberPad)
                        TextField(selectedPriceLabel, text: $price).keyboardType(.decimalPad)
                        TextField("Anticipo (CUP)", text: $deposit).keyboardType(.decimalPad)
                        if (UIFormat.parse(deposit) ?? -1) > (UIFormat.parse(price) ?? 0) * Double(Int(quantity) ?? 0) {
                            Text("El anticipo no puede superar el total del pedido.").font(.caption).foregroundColor(.orange)
                        }
                    }
                }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .navigationTitle("Nuevo pedido")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!valid || choices.isEmpty))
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
        return !client.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && qty > 0 &&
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
