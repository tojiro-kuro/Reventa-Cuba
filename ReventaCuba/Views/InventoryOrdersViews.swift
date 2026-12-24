import SwiftUI

struct InventoryView: View {
    @EnvironmentObject var store: BusinessStore
    @State private var showAdd = false
    @State private var selectedProduct: Product?

    var body: some View {
        NavigationView {
            List {
                if store.protectedLoadFailure { ErrorBanner() }
                ForEach(store.data.products) { p in
                    Button { selectedProduct = p } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack { Text(p.name).font(.headline).foregroundColor(.primary); Spacer(); Text(p.marketPriceCUP > 0 ? BusinessRules.verdict(cost: p.costCUP, market: p.marketPriceCUP) : "Precio local pendiente").font(.caption).foregroundColor(.secondary) }
                            Text("Costo \(UIFormat.cup(p.costCUP)) · " + (p.marketPriceCUP > 0 ? "Observado \(UIFormat.cup(p.marketPriceCUP))" : "Orientativo \(UIFormat.cup(p.suggestedPriceCUP))"))
                                .font(.caption).foregroundColor(.secondary)
                            Text("\(BusinessRules.available(product: p, orders: store.data.orders)) disponibles · \(BusinessRules.reserved(productID: p.id, orders: store.data.orders)) reservadas" + (p.arrived ? "" : " · En camino"))
                                .font(.caption2).foregroundColor(.secondary)
                            if let tier = p.weightTier { Text("Peso estimado: \(tier.rawValue.lowercased()) por unidad").font(.caption2).foregroundColor(.secondary) }
                        }.padding(.vertical, 4)
                    }.buttonStyle(.plain)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Inventario")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Producto", systemImage: "plus") } } }
            .sheet(isPresented: $showAdd) { ProductFormView() }
            .sheet(item: $selectedProduct) { p in ProductDetailView(productID: p.id) }
        }.navigationViewStyle(.stack)
    }
}

struct ProductFormView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var category = "Otros"
    @State private var cost = ""
    @State private var market = ""
    @State private var quantity = "1"
    @State private var tier = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Producto") {
                    TextField("Nombre", text: $name)
                    Picker("Categoría", selection: $category) { ForEach(["Accesorios", "Ropa", "Electrónica", "Hogar", "Otros"], id: \.self) { Text($0) } }
                    TextField("Costo real por unidad (CUP)", text: $cost).keyboardType(.decimalPad)
                    TextField("Precio local observado (opcional)", text: $market).keyboardType(.decimalPad)
                    TextField("Cantidad", text: $quantity).keyboardType(.numberPad)
                    tierPicker
                }
                Section { Text("El peso es opcional para un producto manual; si lo usas en compras o simulaciones, asígnale una categoría y configura estimaciones en Ajustes.").font(.footnote).foregroundColor(.secondary) }
                ErrorBanner()
            }
            .navigationTitle("Nuevo producto")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!valid))
        }.navigationViewStyle(.stack)
    }
    private var tierPicker: some View {
        Picker("Peso por unidad", selection: $tier) {
            Text("Sin especificar").tag("")
            ForEach(WeightTier.allCases) { item in Text(item.rawValue).tag(item.rawValue) }
        }
    }
    private var valid: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (UIFormat.parse(cost) ?? 0) > 0 && (Int(quantity) ?? 0) > 0 }
    private func save() {
        let ok = store.addProduct(name: name, category: category, cost: UIFormat.parse(cost) ?? 0,
                                  quantity: Int(quantity) ?? 0, marketPrice: UIFormat.parse(market) ?? 0,
                                  tier: WeightTier(rawValue: tier))
        if ok { dismiss() }
    }
}

struct ProductDetailView: View {
    @EnvironmentObject var store: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let productID: String
    @State private var saleQty = "1"
    @State private var salePrice = ""
    @State private var newMarket = ""
    @State private var newQuantity = ""
    @State private var tier = ""

    private var product: Product? { store.data.products.first { $0.id == productID } }
    var body: some View {
        NavigationView {
            Form {
                if let p = product {
                    Section(p.name) {
                        KeyValueRow(title: "Costo unitario", value: UIFormat.cup(p.costCUP))
                        KeyValueRow(title: "Precio sugerido (orientativo)", value: UIFormat.cup(p.suggestedPriceCUP))
                        KeyValueRow(title: "Stock disponible", value: "\(BusinessRules.available(product: p, orders: store.data.orders))")
                    }
                    Section("Registrar venta") {
                        TextField("Cantidad", text: $saleQty).keyboardType(.numberPad)
                        TextField("Precio realmente cobrado (CUP/u)", text: $salePrice).keyboardType(.decimalPad)
                        Button("Confirmar venta") {
                            if store.recordSale(productID: p.id, quantity: Int(saleQty) ?? 0, unitPrice: UIFormat.parse(salePrice) ?? 0) { dismiss() }
                        }.disabled(!p.arrived)
                        if !p.arrived { Text("La compra todavía no ha llegado.").font(.footnote).foregroundColor(.orange) }
                    }
                    Section("Precio de mercado") {
                        TextField("Precio local observado (CUP)", text: $newMarket).keyboardType(.decimalPad)
                        Button("Guardar observación de hoy") {
                            if store.setMarketPrice(productID: p.id, price: UIFormat.parse(newMarket) ?? 0) { dismiss() }
                        }
                    }
                    Section("Existencias y peso") {
                        TextField("Cantidad total", text: $newQuantity).keyboardType(.numberPad)
                        Picker("Peso estimado por unidad", selection: $tier) {
                            Text("Sin especificar").tag("")
                            ForEach(WeightTier.allCases) { Text($0.rawValue).tag($0.rawValue) }
                        }
                        Button("Guardar cambios") {
                            let q = newQuantity.isEmpty ? nil : Int(newQuantity)
                            let selectedTier = WeightTier(rawValue: tier)
                            if q != nil || selectedTier != nil {
                                _ = store.updateProduct(productID: p.id, quantity: q, weightTier: selectedTier)
                                dismiss()
                            }
                        }
                    }
                    ErrorBanner()
                }
            }
            .navigationTitle("Producto")
            .navigationBarItems(trailing: Button("Listo") { dismiss() })
            .onAppear {
                if let p = product {
                    salePrice = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : ""
                    newMarket = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : ""
                    newQuantity = "\(p.qty)"
                    tier = p.weightTier?.rawValue ?? ""
                }
            }
        }.navigationViewStyle(.stack)
    }
}

struct OrdersView: View {
    @EnvironmentObject var store: BusinessStore
    @State private var showAdd = false
    var body: some View {
        NavigationView {
            List {
                Section { KeyValueRow(title: "Por cobrar", value: UIFormat.cup(store.data.orders.filter { !["entregado", "cancelado"].contains($0.status) }.reduce(0) { $0 + $1.balance })) }
                ForEach(store.data.orders) { order in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack { Text(order.client).font(.headline); Spacer(); Text(statusTitle(order.status, order.balance)).font(.caption).padding(6).background(Color.white.opacity(0.1), in: Capsule()) }
                        Text("\(order.productName) ×\(order.qty) · \(UIFormat.cup(order.price)) c/u").font(.subheadline)
                        Text("Anticipo \(UIFormat.cup(order.deposit)) · Debe \(UIFormat.cup(order.balance)) · \(order.date)").font(.caption).foregroundColor(.secondary)
                        if order.status != "entregado" && order.status != "cancelado" {
                            HStack {
                                if order.balance > 0 { Button("Marcar pagado") { _ = store.markOrderPaid(order.id) }.buttonStyle(.bordered) }
                                Button("Entregar") { _ = store.deliverOrder(order.id) }.buttonStyle(.borderedProminent)
                                Button("Cancelar") { _ = store.cancelOrder(order.id) }.buttonStyle(.bordered)
                            }.font(.caption)
                        }
                    }.padding(.vertical, 4)
                }
                ErrorBanner()
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Pedidos")
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { showAdd = true } label: { Label("Nuevo", systemImage: "plus") } } }
            .sheet(isPresented: $showAdd) { NewOrderView() }
        }.navigationViewStyle(.stack)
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
    @Environment(\.dismiss) private var dismiss
    @State private var client = ""
    @State private var productID = ""
    @State private var quantity = "1"
    @State private var price = ""
    @State private var deposit = "0"

    private var choices: [Product] { store.data.products.filter { $0.arrived && BusinessRules.available(product: $0, orders: store.data.orders) > 0 } }
    private var selected: Product? { choices.first { $0.id == productID } ?? choices.first }

    var body: some View {
        NavigationView {
            Form {
                if choices.isEmpty {
                    Text("No hay productos recibidos con unidades disponibles para reservar.").foregroundColor(.secondary)
                } else {
                    Section("Pedido") {
                        TextField("Cliente", text: $client)
                        Picker("Producto", selection: $productID) {
                            ForEach(choices) { p in Text("\(p.name) · quedan \(BusinessRules.available(product: p, orders: store.data.orders))").tag(p.id) }
                        }
                        TextField("Cantidad", text: $quantity).keyboardType(.numberPad)
                        TextField("Precio por unidad (CUP)", text: $price).keyboardType(.decimalPad)
                        TextField("Anticipo (CUP)", text: $deposit).keyboardType(.decimalPad)
                    }
                }
                ErrorBanner()
            }
            .navigationTitle("Nuevo pedido")
            .navigationBarItems(leading: Button("Cancelar") { dismiss() }, trailing: Button("Guardar") { save() }.disabled(!valid || choices.isEmpty))
            .onAppear { if productID.isEmpty { productID = choices.first?.id ?? "" } }
            .onChange(of: productID) { value in
                if let p = choices.first(where: { $0.id == value }), price.isEmpty { price = p.marketPriceCUP > 0 ? UIFormat.number(p.marketPriceCUP) : "" }
            }
        }.navigationViewStyle(.stack)
    }
    private var valid: Bool { !client.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (Int(quantity) ?? 0) > 0 && (UIFormat.parse(price) ?? 0) > 0 && (UIFormat.parse(deposit) ?? 0) >= 0 }
    private func save() {
        guard let p = selected else { return }
        if store.createOrder(client: client, productID: p.id, quantity: Int(quantity) ?? 0, price: UIFormat.parse(price) ?? 0, deposit: UIFormat.parse(deposit) ?? 0) { dismiss() }
    }
}
