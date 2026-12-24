import SwiftUI

struct InventoryView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showAdd = false
    @State private var selectedProduct: Product?
    @State private var searchText = ""

    private var filteredProducts: [Product] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.data.products }
        return store.data.products.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.category.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        let reservationCounts = BusinessRules.reservationsByProduct(orders: store.data.orders)
        let visibleProducts = filteredProducts
        return NavigationView {
            List {
                if store.protectedLoadFailure { ErrorBanner() }
                if visibleProducts.isEmpty {
                    EmptyStateCard(title: store.data.products.isEmpty ? "Inventario vacío" : "Sin resultados",
                                   message: store.data.products.isEmpty ? "Añade un producto o registra una compra para empezar." : "Prueba con otro nombre o categoría.",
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
                            if let tier = p.weightTier { Text("Categoría de peso por pieza: \(tier.rawValue.lowercased())").font(.caption2).foregroundColor(.secondary) }
                        }.padding(.vertical, 4)
                    }
                    .buttonStyle(InteractiveButtonStyle(enabled: !reduceMotion && store.data.config.effects))
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button { selectedProduct = p } label: { Label("Abrir", systemImage: "arrow.up.right") }
                            .tint(AppTheme.accent)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "Producto o categoría")
            .navigationTitle("Inventario")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Producto", systemImage: "plus") } } }
            .sheet(isPresented: $showAdd) { ProductFormView() }
            .sheet(item: $selectedProduct) { p in ProductDetailView(productID: p.id) }
        }.navigationViewStyle(.stack)
    }
}

struct ProductFormView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var category = "Otros"
    @State private var cost = ""
    @State private var market = ""
    @State private var quantity = "1"
    @State private var piecesPerUnit = "1"
    @State private var tier = ""
    @State private var attemptedSave = false
    @State private var saving = false

    var body: some View {
        NavigationView {
            Form {
                Section("Producto") {
                    TextField("Nombre", text: $name)
                    if attemptedSave && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Escribe el nombre del producto.").font(.caption).foregroundColor(.orange)
                    }
                    Picker("Categoría", selection: $category) { ForEach(["Accesorios", "Ropa", "Electrónica", "Hogar", "Otros"], id: \.self) { Text($0) } }
                    TextField("Costo real de compra por paquete (CUP)", text: $cost).keyboardType(.decimalPad)
                    if showCostError { Text("El costo por paquete debe ser un número mayor que cero.").font(.caption).foregroundColor(.orange) }
                    TextField("Precio de venta observado por pieza · opcional (CUP)", text: $market).keyboardType(.decimalPad)
                    if !marketValid { Text("El precio observado debe ser un número igual o mayor que cero.").font(.caption).foregroundColor(.orange) }
                    TextField("Cantidad de paquetes", text: $quantity).keyboardType(.numberPad)
                    if showQuantityError { Text("La cantidad debe ser un entero mayor que cero.").font(.caption).foregroundColor(.orange) }
                    TextField("Piezas dentro de cada paquete", text: $piecesPerUnit).keyboardType(.numberPad)
                    if showPiecesPerUnitError { Text("Las piezas por paquete deben ser un entero mayor que cero.").font(.caption).foregroundColor(.orange) }
                    tierPicker
                }
                Section { Text("La cantidad y el costo de compra son por paquete. El precio local se registra por pieza, porque las piezas se venden por separado; el inventario convertirá automáticamente los paquetes en piezas disponibles.").font(.footnote).foregroundColor(.secondary) }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .navigationTitle("Nuevo producto")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(saving))
        }.navigationViewStyle(.stack)
    }
    private var tierPicker: some View {
        Picker("Categoría de peso por pieza", selection: $tier) {
            Text("Sin especificar").tag("")
            ForEach(WeightTier.allCases) { item in Text(item.rawValue == "Normal" ? "Normal · mediano" : item.rawValue).tag(item.rawValue) }
        }
    }
    private var marketValid: Bool {
        market.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (UIFormat.parse(market).map { $0.isFinite && $0 >= 0 } ?? false)
    }
    private var costValid: Bool { UIFormat.parse(cost).map { $0.isFinite && $0 > 0 } ?? false }
    private var quantityValid: Bool { (Int(quantity) ?? 0) > 0 }
    private var piecesPerUnitValid: Bool { (Int(piecesPerUnit) ?? 0) > 0 }
    private var showCostError: Bool { (attemptedSave || !cost.isEmpty) && !costValid }
    private var showQuantityError: Bool { (attemptedSave || !quantity.isEmpty) && !quantityValid }
    private var showPiecesPerUnitError: Bool { (attemptedSave || !piecesPerUnit.isEmpty) && !piecesPerUnitValid }
    private var valid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && costValid &&
        quantityValid && piecesPerUnitValid && marketValid
    }
    private func save() {
        attemptedSave = true
        guard valid, !saving else { return }
        saving = true
        var saved = false
        AppMotion.perform(!reduceMotion && store.data.config.effects) {
            saved = store.addProduct(name: name, category: category, cost: UIFormat.parse(cost) ?? 0,
                                     quantity: Int(quantity) ?? 0, piecesPerUnit: Int(piecesPerUnit) ?? 1,
                                     marketPrice: UIFormat.parse(market) ?? 0, tier: WeightTier(rawValue: tier))
        }
        if saved {
            AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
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

    private var product: Product? { store.data.products.first { $0.id == productID } }
    private var quantityValid: Bool {
        let trimmed = newQuantity.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (Int(trimmed).map { $0 >= 0 } ?? false)
    }
    private var piecesPerUnitValid: Bool {
        let trimmed = newPiecesPerUnit.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || (Int(trimmed).map { $0 > 0 } ?? false)
    }
    var body: some View {
        NavigationView {
            Form {
                if let p = product {
                    Section(p.name) {
                        KeyValueRow(title: "Costo por pieza", value: UIFormat.cupPrecise(p.costCUP))
                        if p.piecesPerUnit > 1 { KeyValueRow(title: "Piezas por paquete de compra", value: "\(p.piecesPerUnit)") }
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
                                AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
                                dismiss()
                            }
                        }.disabled(!p.arrived || !saleInputValid(for: p))
                        if !p.arrived {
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
                                AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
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
                        }
                        Button("Guardar cambios") {
                            let q = newQuantity.isEmpty ? nil : Int(newQuantity)
                            let pieceCount = newPiecesPerUnit.isEmpty ? nil : Int(newPiecesPerUnit)
                            let selectedTier = WeightTier(rawValue: tier)
                            guard quantityValid, piecesPerUnitValid, q != nil || pieceCount != nil || selectedTier != nil || tier.isEmpty else { return }
                            var saved = false
                            AppMotion.perform(!reduceMotion && store.data.config.effects) {
                                saved = store.updateProduct(productID: p.id, quantity: q, weightTier: selectedTier,
                                                            clearWeightTier: tier.isEmpty, piecesPerUnit: pieceCount)
                            }
                            if saved {
                                AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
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
                    tier = p.weightTier?.rawValue ?? ""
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
                }
                ErrorBanner()
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "Cliente o producto")
            .navigationTitle("Pedidos")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Nuevo", systemImage: "plus") } } }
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
        if saved { AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound) }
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
            product.arrived && BusinessRules.availableStock(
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
                        TextField("Cliente", text: $client)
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
            AppFeedback.confirm(effectsEnabled: store.data.config.effects, soundEnabled: store.data.config.sound)
            dismiss()
        }
    }
}
