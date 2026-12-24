import Foundation
import Combine

@MainActor
final class BusinessStore: ObservableObject {
    @Published private(set) var data = BusinessData()
    @Published private(set) var lastError: String?
    @Published private(set) var lastSaved = ""
    @Published private(set) var protectedLoadFailure = false
    @Published private(set) var isLoading = true

    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default) {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        fileURL = base.appendingPathComponent("reventa-cuba-data.json")
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        // Keep disk access, JSON decoding and validation off the main thread so
        // the first frame is responsive even when the local backup is large.
        let loadURL = fileURL
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            try? fileManager.createDirectory(at: base, withIntermediateDirectories: true)
            var loadedData: BusinessData?
            var savedModificationDate: Date?
            var failureMessage: String?
            var failedToLoad = false

            if fileManager.fileExists(atPath: loadURL.path) {
                do {
                    let stored = try Data(contentsOf: loadURL)
                    let decoded = try JSONDecoder().decode(BusinessData.self, from: stored)
                    try BusinessRules.validate(decoded)
                    loadedData = decoded
                    let attributes = try? fileManager.attributesOfItem(atPath: loadURL.path)
                    savedModificationDate = attributes?[.modificationDate] as? Date
                } catch {
                    failedToLoad = true
                    failureMessage = "Hay un archivo de datos que no se pudo leer. No se reemplazará automáticamente; importa un respaldo válido."
                }
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                if let loadedData = loadedData { self.data = loadedData }
                self.lastSaved = savedModificationDate.map { Self.dateTime($0) } ?? ""
                self.protectedLoadFailure = failedToLoad
                self.lastError = failureMessage
                self.isLoading = false
            }
        }
    }

    @discardableResult
    private func commit(_ change: (inout BusinessData) throws -> Void) -> Bool {
        if protectedLoadFailure {
            lastError = BusinessRuleError.protectedData.localizedDescription
            return false
        }
        let before = data
        do {
            try change(&data)
            data.schemaVersion = 3
            try BusinessRules.validate(data)
            let bytes = try encoder.encode(data)
            try bytes.write(to: fileURL, options: [.atomic, .completeFileProtectionUnlessOpen])
            lastSaved = Self.dateTime(Date())
            lastError = nil
            return true
        } catch {
            data = before
            lastError = error.localizedDescription
            return false
        }
    }

    func updateConfig(_ change: (inout AppConfig) -> Void) -> Bool {
        commit { data in change(&data.config) }
    }

    func addPurchase(name: String, packageWeightLb: Double?, items: [PurchaseItem]) -> Bool {
        commit { state in
            let calc = try BusinessRules.calculate(items: items, actualPackageWeightLb: packageWeightLb, config: state.config)
            let purchase = Purchase(name: name, weightLb: calc.shippingWeightLb,
                                    weightIsEstimate: packageWeightLb == nil, exchangeRate: state.config.rate,
                                    taxPerLb: state.config.taxPerLb, items: items,
                                    totalValueCUP: calc.merchandiseCUP.roundedCents,
                                    totalShippingCUP: calc.shippingCUP.roundedCents,
                                    totalCostCUP: calc.totalCUP.roundedCents)
            state.purchases.insert(purchase, at: 0)
            for index in items.indices {
                let item = items[index]
                let category = Self.guessCategory(item.name)
                var product = Product(name: item.name, category: category,
                                      costCUP: calc.itemUnitCosts[index].roundedCents,
                                      marketPriceCUP: item.marketPriceCUP,
                                      suggestedPriceCUP: BusinessRules.suggestedPrice(calc.itemUnitCosts[index], category: category),
                                      qty: item.qty, arrived: false, purchaseId: purchase.id,
                                      weightTier: item.weightTier, piecesPerUnit: item.piecesPerUnit)
                if item.marketPriceCUP <= 0 { product.marketPriceSource = "missing" }
                state.products.insert(product, at: 0)
            }
        }
    }

    func markPurchaseReceived(_ purchaseID: String) -> Bool {
        commit { state in
            guard let index = state.purchases.firstIndex(where: { $0.id == purchaseID }) else { throw BusinessRuleError.missingProduct }
            state.purchases[index].status = "recibida"
            for i in state.products.indices where state.products[i].purchaseId == purchaseID { state.products[i].arrived = true }
        }
    }

    func addProduct(name: String, category: String, cost: Double, quantity: Int, piecesPerUnit: Int = 1, marketPrice: Double, tier: WeightTier?) -> Bool {
        commit { state in
            guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, cost > 0, quantity > 0, piecesPerUnit > 0,
                  cost.isFinite, marketPrice.isFinite, marketPrice >= 0 else {
                throw BusinessRuleError.invalid("Revisa nombre, costo, cantidad y precio local.")
            }
            state.products.insert(Product(name: name.trimmingCharacters(in: .whitespacesAndNewlines), category: category,
                                          costCUP: cost, marketPriceCUP: marketPrice,
                                          suggestedPriceCUP: BusinessRules.suggestedPrice(cost, category: category), qty: quantity,
                                          arrived: true, weightTier: tier, piecesPerUnit: piecesPerUnit), at: 0)
        }
    }

    func setMarketPrice(productID: String, price: Double) -> Bool {
        commit { state in
            guard price.isFinite, price > 0, let i = state.products.firstIndex(where: { $0.id == productID }) else {
                throw BusinessRuleError.invalid("El precio observado debe ser mayor que cero.")
            }
            state.products[i].marketPriceCUP = price
            state.products[i].marketPriceSource = "manual"
            state.products[i].marketPriceUpdatedAt = DateStamp.today
        }
    }

    func updateProduct(productID: String, quantity: Int? = nil, weightTier: WeightTier? = nil, clearWeightTier: Bool = false, piecesPerUnit: Int? = nil) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            if let count = piecesPerUnit {
                guard count > 0 else { throw BusinessRuleError.invalid("Las piezas por paquete deben ser mayores que cero.") }
                state.products[i].piecesPerUnit = count
            }
            if let q = quantity {
                let minimum = state.products[i].sold + BusinessRules.reserved(productID: productID, orders: state.orders)
                guard q >= minimum else { throw BusinessRuleError.invalid("La existencia no puede quedar por debajo de las unidades vendidas y reservadas.") }
                state.products[i].qty = q
            }
            if let tier = weightTier { state.products[i].weightTier = tier }
            else if clearWeightTier { state.products[i].weightTier = nil }
        }
    }

    func recordSale(productID: String, quantity: Int, unitPrice: Double) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            guard state.products[i].arrived else { throw BusinessRuleError.invalid("La compra todavía no ha llegado.") }
            guard quantity > 0, unitPrice.isFinite, unitPrice > 0,
                  BusinessRules.available(product: state.products[i], orders: state.orders) >= quantity else {
                throw BusinessRuleError.notEnoughStock
            }
            let product = state.products[i]
            state.products[i].sold += quantity
            state.sales.insert(Sale(productId: product.id, productName: product.name, qty: quantity,
                                    unitPriceCUP: unitPrice, unitCostCUP: product.costCUP), at: 0)
        }
    }

    func createOrder(client: String, productID: String, quantity: Int, price: Double, deposit: Double) -> Bool {
        commit { state in
            guard let p = state.products.first(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            guard p.arrived else { throw BusinessRuleError.invalid("El producto todavía no ha llegado.") }
            guard quantity > 0, price.isFinite, price > 0, deposit.isFinite, deposit >= 0,
                  deposit <= price * Double(quantity) else { throw BusinessRuleError.invalid("Revisa cantidad, precio y anticipo; el anticipo no puede superar el total.") }
            guard BusinessRules.available(product: p, orders: state.orders) >= quantity else { throw BusinessRuleError.notEnoughStock }
            state.orders.insert(BusinessOrder(client: client, productId: p.id, productName: p.name,
                                              qty: quantity, price: price, deposit: deposit), at: 0)
        }
    }

    func markOrderPaid(_ orderID: String) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }) else { throw BusinessRuleError.invalid("No se encontró el pedido.") }
            state.orders[i].deposit = state.orders[i].price * Double(state.orders[i].qty)
            if state.orders[i].status != "entregado" { state.orders[i].status = "pagado" }
        }
    }

    func deliverOrder(_ orderID: String) -> Bool {
        commit { state in
            guard let oi = state.orders.firstIndex(where: { $0.id == orderID }) else { throw BusinessRuleError.invalid("No se encontró el pedido.") }
            guard !["entregado", "cancelado"].contains(state.orders[oi].status),
                  let pi = state.products.firstIndex(where: { $0.id == state.orders[oi].productId }) else {
                throw BusinessRuleError.invalid("El pedido no se puede entregar o su producto no está en inventario.")
            }
            let order = state.orders[oi]
            guard state.products[pi].arrived else { throw BusinessRuleError.invalid("El producto todavía no ha llegado.") }
            guard state.products[pi].qty - state.products[pi].sold >= order.qty else { throw BusinessRuleError.notEnoughStock }
            let product = state.products[pi]
            state.products[pi].sold += order.qty
            state.orders[oi].status = "entregado"
            state.sales.insert(Sale(productId: product.id, productName: order.productName, qty: order.qty,
                                    unitPriceCUP: order.price, unitCostCUP: product.costCUP), at: 0)
        }
    }

    func cancelOrder(_ orderID: String) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }),
                  !["entregado", "cancelado"].contains(state.orders[i].status) else {
                throw BusinessRuleError.invalid("Este pedido ya no se puede cancelar.")
            }
            state.orders[i].status = "cancelado"
        }
    }

    func validatedData(from bytes: Data) throws -> BusinessData {
        let clean = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? Data(bytes.dropFirst(3)) : bytes
        let incoming = try decoder.decode(BusinessData.self, from: clean)
        try BusinessRules.validate(incoming)
        return incoming
    }

    func importBackup(_ incoming: BusinessData) -> Bool {
        let before = data
        let wasProtected = protectedLoadFailure
        data = incoming
        data.schemaVersion = 3
        protectedLoadFailure = false
        let ok = persistCurrent()
        if !ok { data = before; protectedLoadFailure = wasProtected }
        return ok
    }

    func exportBackup() throws -> Data { try encoder.encode(data) }

    private func persistCurrent() -> Bool {
        do {
            try BusinessRules.validate(data)
            try encoder.encode(data).write(to: fileURL, options: [.atomic, .completeFileProtectionUnlessOpen])
            lastSaved = Self.dateTime(Date()); lastError = nil; protectedLoadFailure = false
            return true
        } catch { lastError = error.localizedDescription; return false }
    }

    private static func dateTime(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale.current; f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
    static func guessCategory(_ name: String) -> String {
        let n = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        if ["flor", "adorn", "pinza", "accesor", "joya", "bisut", "pulsera", "collar"].contains(where: { n.contains($0) }) { return "Accesorios" }
        if ["ropa", "camisa", "pantal", "zapato", "vestido", "blusa", "falda"].contains(where: { n.contains($0) }) { return "Ropa" }
        if ["auricular", "cargador", "cable", "funda", "pantalla", "led", "lampara", "luz", "reloj"].contains(where: { n.contains($0) }) { return "Electrónica" }
        if ["cocina", "vaso", "plato", "hogar", "organizador", "taza"].contains(where: { n.contains($0) }) { return "Hogar" }
        return "Otros"
    }
}
