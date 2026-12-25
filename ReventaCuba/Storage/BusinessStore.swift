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
    private var snapshotDirectory: URL { fileURL.deletingLastPathComponent().appendingPathComponent("restore-points", isDirectory: true) }

    init(fileManager: FileManager = .default) {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        fileURL = base.appendingPathComponent("reventa-cuba-data.json")
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        // Keep disk access, JSON decoding and validation off the main thread so
        // the first frame is responsive even when the local backup is large.
        let loadURL = fileURL
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try fileManager.createDirectory(at: base, withIntermediateDirectories: true)
            } catch {
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.protectedLoadFailure = true
                    self.lastError = L10n.string("No se pudo acceder al almacenamiento local. Los datos no se reemplazarán; revisa el espacio y los permisos del dispositivo.")
                    self.isLoading = false
                }
                return
            }
            var loadedData: BusinessData?
            var savedModificationDate: Date?
            var failureMessage: String?
            var failedToLoad = false

            if fileManager.fileExists(atPath: loadURL.path) {
                do {
                    let stored = try Data(contentsOf: loadURL)
                    var decoded = try JSONDecoder().decode(BusinessData.self, from: stored)
                    let didMigrate = try BusinessRules.migrateToCurrentSchema(&decoded)
                    try BusinessRules.validate(decoded)
                    let attributes = try? fileManager.attributesOfItem(atPath: loadURL.path)
                    savedModificationDate = attributes?[.modificationDate] as? Date
                    if didMigrate {
                        do {
                            let migrationBackup = loadURL.deletingLastPathComponent()
                                .appendingPathComponent("reventa-cuba-data-before-v6.json")
                            if !fileManager.fileExists(atPath: migrationBackup.path) {
                                try fileManager.copyItem(at: loadURL, to: migrationBackup)
                            }
                            let migrationEncoder = JSONEncoder()
                            migrationEncoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                            try migrationEncoder.encode(decoded).write(to: loadURL, options: [.atomic, .completeFileProtectionUnlessOpen])
                            savedModificationDate = Date()
                        } catch {
                            failedToLoad = true
                            failureMessage = L10n.format("No se completó de forma segura la migración del esquema: %@ Los datos originales se conservarán; libera espacio o permisos y vuelve a abrir.", error.localizedDescription)
                        }
                    }
                    if !failedToLoad { loadedData = decoded }
                } catch {
                    failedToLoad = true
                    failureMessage = L10n.format("Los datos existentes no se pudieron validar o migrar: %@ No se reemplazarán automáticamente; importa un respaldo válido si es necesario.", error.localizedDescription)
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
            data.schemaVersion = BusinessData.currentSchemaVersion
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

    private func ensureInventoryBaseline(_ state: inout BusinessData, product: Product, onHand: Int) {
        guard !state.inventoryBaselines.contains(where: { $0.productID == product.id }) else { return }
        let now = Date().timeIntervalSince1970
        state.inventoryBaselines.append(InventoryBaseline(productID: product.id, productName: product.name,
            quantityOnHand: max(0, onHand), unitCostCUP: product.costCUP,
            date: DateStamp.today, capturedAt: now - 0.001))
    }

    private func appendInventoryMovement(_ state: inout BusinessData, productID: String, productName: String,
                                        delta: Int, reason: String, unitCostCUP: Double,
                                        valuationAdjustmentCUP: Double = 0,
                                        referenceID: String? = nil, date: String = DateStamp.today) {
        guard delta != 0 || abs(valuationAdjustmentCUP) > 0.000001 else { return }
        state.inventoryMovements.insert(InventoryMovement(productID: productID, productName: productName,
            quantityDelta: delta, date: date, timestamp: Date().timeIntervalSince1970,
            reason: String(reason.prefix(300)), unitCostCUP: unitCostCUP, valuationAdjustmentCUP: valuationAdjustmentCUP,
            referenceID: referenceID), at: 0)
    }

    func updateConfig(_ change: (inout AppConfig) -> Void) -> Bool {
        commit { data in change(&data.config) }
    }

    func addPurchase(name: String, packageWeightLb: Double?, items: [PurchaseItem], manualShippingCUP: Double? = nil, additionalCostsCUP: Double = 0, purchaseExpenses: [PurchaseExpenseItem] = []) -> Bool {
        commit { state in
            guard additionalCostsCUP.isFinite, additionalCostsCUP >= 0,
                  purchaseExpenses.allSatisfy({ $0.amountCUP.isFinite && $0.amountCUP > 0 && $0.note.count <= 300 }) else {
                throw BusinessRuleError.invalid("Revisa los gastos adicionales de la compra.")
            }
            let normalizedBaseAdditional = additionalCostsCUP.roundedCents
            let normalizedPurchaseExpenses = purchaseExpenses.map {
                PurchaseExpenseItem(id: $0.id, category: $0.category, amountCUP: $0.amountCUP.roundedCents, note: $0.note)
            }
            guard normalizedBaseAdditional.isFinite,
                  normalizedPurchaseExpenses.allSatisfy({ $0.amountCUP.isFinite && $0.amountCUP > 0 }) else {
                throw BusinessRuleError.invalid("Cada gasto adicional debe ser al menos un centavo.")
            }
            let detailedAdditionalCosts = normalizedPurchaseExpenses.reduce(0.0) { $0 + $1.amountCUP }
            let totalAdditionalCosts = normalizedBaseAdditional + detailedAdditionalCosts
            var storedPurchaseExpenses = normalizedPurchaseExpenses
            if normalizedBaseAdditional > 0 {
                storedPurchaseExpenses.append(PurchaseExpenseItem(category: .other, amountCUP: normalizedBaseAdditional,
                    note: "Importe agregado sin categoría detallada"))
            }
            guard totalAdditionalCosts.isFinite else {
                throw BusinessRuleError.invalid("Revisa los gastos adicionales de la compra.")
            }
            let calc = try BusinessRules.calculate(items: items, actualPackageWeightLb: packageWeightLb,
                                                  config: state.config, manualShippingCUP: manualShippingCUP,
                                                  additionalCostsCUP: totalAdditionalCosts)
            let snapshotItems = items.indices.map { index -> PurchaseItem in
                var item = items[index]
                let merchandiseShare = calc.itemMerchandiseShares[index]
                let shippingShare = calc.itemShippingShares[index]
                let additionalShare = calc.itemAdditionalCostShares[index]
                item.allocatedMerchandiseCUP = merchandiseShare
                item.allocatedShippingCUP = shippingShare
                item.allocatedAdditionalCostsCUP = additionalShare
                item.landedCostCUP = merchandiseShare + shippingShare + additionalShare
                item.landedCostPerPurchaseUnitCUP = calc.itemUnitCosts[index]
                return item
            }
            let expenseAllocationMatrix = BusinessRules.allocatePurchaseExpenseMatrix(
                expenses: storedPurchaseExpenses, merchandiseShares: calc.itemMerchandiseShares,
                targetProductShares: calc.itemAdditionalCostShares)
            guard expenseAllocationMatrix.count == storedPurchaseExpenses.count,
                  expenseAllocationMatrix.allSatisfy({ $0.count == snapshotItems.count }) else {
                throw BusinessRuleError.invalid("No se pudo conciliar el reparto por producto de los gastos de compra.")
            }
            let expensesWithAllocations = storedPurchaseExpenses.enumerated().map { expenseIndex, source -> PurchaseExpenseItem in
                var expense = source
                let shares = expenseAllocationMatrix.indices.contains(expenseIndex) ? expenseAllocationMatrix[expenseIndex] : []
                expense.allocations = snapshotItems.indices.compactMap { index in
                    guard shares.indices.contains(index), shares[index] > 0 else { return nil }
                    return PurchaseCostAllocation(purchaseItemID: snapshotItems[index].id,
                        productName: snapshotItems[index].name, amountCUP: shares[index])
                }
                return expense
            }
            let purchase = Purchase(name: name, weightLb: calc.shippingWeightLb,
                                    weightIsEstimate: packageWeightLb == nil, exchangeRate: state.config.rate,
                                    taxPerLb: state.config.taxPerLb, items: snapshotItems,
                                    totalValueCUP: calc.merchandiseCUP.roundedCents,
                                    totalShippingCUP: calc.shippingCUP.roundedCents,
                                    additionalCostsCUP: calc.additionalCostsCUP.roundedCents,
                                    ancillaryExpenses: expensesWithAllocations,
                                    totalCostCUP: calc.totalCUP.roundedCents,
                                    shippingIsManual: manualShippingCUP != nil || items.contains { $0.manualShippingCUPPerPiece != nil })
            state.purchases.insert(purchase, at: 0)
            for index in items.indices {
                let item = items[index]
                let category = Self.guessCategory(item.name)
                let pieceCount = try BusinessRules.multipliedCount(item.qty, by: item.piecesPerUnit)
                let pieceCost = calc.itemUnitCosts[index] / Double(item.piecesPerUnit)
                var product = Product(name: item.name, category: category,
                                      costCUP: pieceCost,
                                      marketPriceCUP: item.marketPriceCUP,
                                      suggestedPriceCUP: BusinessRules.suggestedPrice(pieceCost, category: category),
                                      qty: pieceCount, arrived: false, purchaseId: purchase.id,
                                      weightTier: item.weightTier, piecesPerUnit: item.piecesPerUnit,
                                      customWeightLbPerPiece: item.customWeightLbPerPiece)
                if item.marketPriceCUP <= 0 { product.marketPriceSource = "missing" }
                state.products.insert(product, at: 0)
                ensureInventoryBaseline(&state, product: product, onHand: 0)
            }
        }
    }

    func markPurchaseReceived(_ purchaseID: String) -> Bool {
        commit { state in
            guard let index = state.purchases.firstIndex(where: { $0.id == purchaseID }) else { throw BusinessRuleError.missingProduct }
            if state.purchases[index].receivedDate == nil { state.purchases[index].receivedDate = DateStamp.today }
            state.purchases[index].status = "recibida"
            for i in state.products.indices where state.products[i].purchaseId == purchaseID {
                let product = state.products[i]
                if !product.arrived {
                    ensureInventoryBaseline(&state, product: product, onHand: 0)
                    appendInventoryMovement(&state, productID: product.id, productName: product.name,
                        delta: product.qty, reason: "Recepción de compra: \(state.purchases[index].name)",
                        unitCostCUP: product.costCUP, referenceID: "\(purchaseID):\(product.id)")
                    state.products[i].arrived = true
                }
            }
        }
    }

    func addProduct(name: String, category: String, cost: Double, quantity: Int, piecesPerUnit: Int = 1, marketPrice: Double, tier: WeightTier?, customWeightLbPerPiece: Double? = nil) -> Bool {
        commit { state in
            guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, cost > 0, quantity > 0, piecesPerUnit > 0,
                  cost.isFinite, marketPrice.isFinite, marketPrice >= 0,
                  customWeightLbPerPiece.map({ $0.isFinite && $0 > 0 }) ?? true else {
                throw BusinessRuleError.invalid("Revisa nombre, costo, cantidad y precio local.")
            }
            let pieceCount = try BusinessRules.multipliedCount(quantity, by: piecesPerUnit)
            let pieceCost = cost / Double(piecesPerUnit)
            let product = Product(name: name.trimmingCharacters(in: .whitespacesAndNewlines), category: category,
                                  costCUP: pieceCost, marketPriceCUP: marketPrice,
                                  suggestedPriceCUP: BusinessRules.suggestedPrice(pieceCost, category: category), qty: pieceCount,
                                  arrived: true, weightTier: tier, piecesPerUnit: piecesPerUnit,
                                  customWeightLbPerPiece: customWeightLbPerPiece)
            state.products.insert(product, at: 0)
            ensureInventoryBaseline(&state, product: product, onHand: 0)
            appendInventoryMovement(&state, productID: product.id, productName: product.name, delta: pieceCount,
                reason: "Inventario inicial", unitCostCUP: product.costCUP, referenceID: "opening:\(product.id)")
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

    func updateProduct(productID: String, name: String? = nil, category: String? = nil,
                       costCUP: Double? = nil, marketPriceCUP: Double? = nil,
                       quantity: Int? = nil, weightTier: WeightTier? = nil, clearWeightTier: Bool = false,
                       piecesPerUnit: Int? = nil, customWeightLbPerPiece: Double? = nil, clearCustomWeight: Bool = false) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            let originalProduct = state.products[i]
            if let name = name {
                let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleanName.isEmpty else { throw BusinessRuleError.invalid("El nombre del producto no puede quedar vacío.") }
                state.products[i].name = cleanName
            }
            if let category = category {
                guard !category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw BusinessRuleError.invalid("Selecciona una categoría para el producto.")
                }
                state.products[i].category = category
            }
            if let cost = costCUP {
                guard cost.isFinite, cost > 0 else { throw BusinessRuleError.invalid("El costo por pieza debe ser mayor que cero.") }
                if abs(cost - originalProduct.costCUP) > 0.000001 {
                    let onHand = max(0, originalProduct.arrived ? originalProduct.qty - originalProduct.sold : 0)
                    ensureInventoryBaseline(&state, product: originalProduct, onHand: onHand)
                    let valuationDelta = Double(onHand) * (cost - originalProduct.costCUP)
                    if onHand > 0 {
                        appendInventoryMovement(&state, productID: originalProduct.id, productName: originalProduct.name,
                            delta: 0, reason: "Revaloración del costo del inventario", unitCostCUP: cost,
                            valuationAdjustmentCUP: valuationDelta, referenceID: "cost-change:\(UUID().uuidString)")
                    }
                }
                state.products[i].costCUP = cost
            }
            if let market = marketPriceCUP {
                guard market.isFinite, market >= 0 else { throw BusinessRuleError.invalid("El precio observado debe ser igual o mayor que cero.") }
                state.products[i].marketPriceCUP = market
                state.products[i].marketPriceSource = market > 0 ? "manual" : "missing"
                state.products[i].marketPriceUpdatedAt = market > 0 ? DateStamp.today : ""
            }
            if let count = piecesPerUnit {
                guard count > 0 else { throw BusinessRuleError.invalid("Las piezas por paquete deben ser mayores que cero.") }
                state.products[i].piecesPerUnit = count
            }
            if let q = quantity {
                let minimum = BusinessRules.saturatedAdd(state.products[i].sold, BusinessRules.reserved(productID: productID, orders: state.orders))
                guard q >= minimum else { throw BusinessRuleError.invalid("La cantidad total no puede quedar por debajo de las piezas vendidas y reservadas.") }
                let delta = q - state.products[i].qty
                if delta != 0 {
                    let adjustment = InventoryAdjustment(productID: productID, productName: state.products[i].name,
                        quantityDelta: delta, reason: "Edición directa de ficha", unitCostCUP: state.products[i].costCUP)
                    state.inventoryAdjustments.insert(adjustment, at: 0)
                    ensureInventoryBaseline(&state, product: originalProduct, onHand: max(0, originalProduct.arrived ? originalProduct.qty - originalProduct.sold : 0))
                    appendInventoryMovement(&state, productID: productID, productName: originalProduct.name, delta: delta,
                        reason: "Edición directa de ficha", unitCostCUP: state.products[i].costCUP, referenceID: adjustment.id)
                }
                state.products[i].qty = q
            }
            if let tier = weightTier { state.products[i].weightTier = tier }
            else if clearWeightTier { state.products[i].weightTier = nil }
            if let custom = customWeightLbPerPiece {
                guard custom.isFinite, custom > 0 else { throw BusinessRuleError.invalid("El peso personalizado debe ser mayor que cero.") }
                state.products[i].customWeightLbPerPiece = custom
                state.products[i].weightTier = nil
            } else if clearCustomWeight {
                state.products[i].customWeightLbPerPiece = nil
            }
            if category != nil || costCUP != nil {
                state.products[i].suggestedPriceCUP = BusinessRules.suggestedPrice(
                    state.products[i].costCUP, category: state.products[i].category
                )
            }
        }
    }

    func archiveProduct(productID: String, archived: Bool) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            state.products[i].archived = archived
        }
    }

    func canPermanentlyDeleteProduct(productID: String) -> Bool {
        guard let product = data.products.first(where: { $0.id == productID }) else { return false }
        let hasLinkedSale = product.sold > 0 || data.sales.contains { $0.productId == productID }
        let hasLinkedOrder = data.orders.contains { $0.productId == productID }
        let hasAdjustments = data.inventoryAdjustments.contains { $0.productID == productID }
        return product.arrived && !hasLinkedSale && !hasLinkedOrder && !hasAdjustments
    }

    func permanentlyDeleteProduct(productID: String) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            let product = state.products[i]
            let hasLinkedSale = product.sold > 0 || state.sales.contains { $0.productId == productID }
            let hasLinkedOrder = state.orders.contains { $0.productId == productID }
            let hasAdjustments = state.inventoryAdjustments.contains { $0.productID == productID }
            guard product.arrived && !hasLinkedSale && !hasLinkedOrder && !hasAdjustments else {
                throw BusinessRuleError.invalid("Este producto tiene movimientos o una compra en camino. Archívalo para conservar su historial.")
            }
            let onHand = max(0, product.arrived ? product.qty - product.sold : 0)
            ensureInventoryBaseline(&state, product: product, onHand: onHand)
            appendInventoryMovement(&state, productID: product.id, productName: product.name, delta: -onHand,
                reason: "Retirada definitiva de existencias", unitCostCUP: product.costCUP,
                referenceID: "delete:\(product.id):\(UUID().uuidString)")
            // The explicit deletion removes the editable product, but keeps dated valuation history.
            state.products.remove(at: i)
        }
    }

    func recordSale(productID: String, quantity: Int, unitPrice: Double, directCostsCUP: Double = 0) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            guard !state.products[i].archived else { throw BusinessRuleError.invalid("Este producto está archivado. Restáuralo antes de registrar una venta.") }
            guard state.products[i].arrived else { throw BusinessRuleError.invalid("La compra todavía no ha llegado.") }
            guard quantity > 0, unitPrice.isFinite, unitPrice > 0,
                  directCostsCUP.isFinite, directCostsCUP >= 0,
                  BusinessRules.available(product: state.products[i], orders: state.orders) >= quantity else {
                throw BusinessRuleError.notEnoughStock
            }
            let product = state.products[i]
            ensureInventoryBaseline(&state, product: product, onHand: max(0, product.qty - product.sold))
            let revenue = unitPrice * Double(quantity)
            let profit = (unitPrice - product.costCUP) * Double(quantity)
            let (newSold, soldOverflow) = product.sold.addingReportingOverflow(quantity)
            guard revenue.isFinite, profit.isFinite, !soldOverflow else { throw BusinessRuleError.invalid("El total de la venta excede el rango que puede calcularse.") }
            state.products[i].sold = newSold
            state.sales.insert(Sale(productId: product.id, productName: product.name, qty: quantity,
                                    unitPriceCUP: unitPrice, unitCostCUP: product.costCUP,
                                    directCostsCUP: directCostsCUP,
                                    piecesPerUnit: product.piecesPerUnit), at: 0)
            appendInventoryMovement(&state, productID: product.id, productName: product.name, delta: -quantity,
                reason: "Venta", unitCostCUP: product.costCUP, referenceID: state.sales[0].id)
        }
    }

    func addExpense(category: ExpenseCategory, amountCUP: Double, note: String = "", date: String = DateStamp.today) -> Bool {
        commit { state in
            let roundedAmount = amountCUP.roundedCents
            guard amountCUP.isFinite, amountCUP > 0, roundedAmount.isFinite, roundedAmount > 0,
                  DateStamp.date(from: date) != nil, note.count <= 500 else {
                throw BusinessRuleError.invalid("El gasto debe tener un importe de al menos un centavo y una nota breve.")
            }
            state.expenses.insert(BusinessExpense(date: date, category: category, amountCUP: roundedAmount, note: note), at: 0)
        }
    }

    func reverseExpense(expenseID: String, amountCUP: Double, date: String = DateStamp.today) -> Bool {
        commit { state in
            guard let original = state.expenses.first(where: { $0.id == expenseID && $0.reversalOfID == nil }) else {
                throw BusinessRuleError.invalid("No se encontró el gasto original para revertirlo.")
            }
            let alreadyReversed = state.expenses.filter { $0.reversalOfID == expenseID }.reduce(0.0) { $0 + $1.amountCUP }
            let remaining = original.amountCUP - alreadyReversed
            let roundedAmount = amountCUP.roundedCents
            guard remaining > 0.005, roundedAmount.isFinite, roundedAmount > 0,
                  DateStamp.date(from: date) != nil, roundedAmount <= remaining + 0.005 else {
                throw BusinessRuleError.invalid("El reverso no puede superar el importe aún vigente del gasto.")
            }
            let reversalNote = String(("Reverso de gasto: " + original.note).prefix(500))
            state.expenses.insert(BusinessExpense(date: date, category: original.category,
                amountCUP: min(roundedAmount, remaining), note: reversalNote,
                reversalOfID: original.id), at: 0)
        }
    }

    func adjustInventory(productID: String, delta: Int, reason: String, unitCostCUP: Double? = nil, date: String = DateStamp.today) -> Bool {
        commit { state in
            guard let i = state.products.firstIndex(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            let cleanReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            let product = state.products[i]
            guard delta != 0, DateStamp.date(from: date) != nil, !cleanReason.isEmpty, cleanReason.count <= 300 else {
                throw BusinessRuleError.invalid("Indica una cantidad distinta de cero y el motivo del ajuste.")
            }
            let newQuantity = product.qty.addingReportingOverflow(delta)
            let minimum = BusinessRules.saturatedAdd(product.sold, BusinessRules.reserved(productID: productID, orders: state.orders))
            guard !newQuantity.overflow, newQuantity.partialValue >= minimum else {
                throw BusinessRuleError.invalid("El ajuste no puede reducir existencias por debajo de las piezas vendidas y reservadas.")
            }
            let cost = unitCostCUP ?? product.costCUP
            guard cost.isFinite, cost >= 0 else { throw BusinessRuleError.invalid("El costo usado para el ajuste no es válido.") }
            ensureInventoryBaseline(&state, product: product, onHand: max(0, product.arrived ? product.qty - product.sold : 0))
            state.products[i].qty = newQuantity.partialValue
            let adjustment = InventoryAdjustment(date: date, productID: product.id, productName: product.name,
                quantityDelta: delta, reason: cleanReason, unitCostCUP: cost)
            state.inventoryAdjustments.insert(adjustment, at: 0)
            appendInventoryMovement(&state, productID: product.id, productName: product.name, delta: delta,
                reason: cleanReason, unitCostCUP: cost, referenceID: adjustment.id, date: date)
        }
    }

    func recordOrderPayment(orderID: String, amountCUP: Double, method: String = "Efectivo", note: String = "", date: String = DateStamp.today) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }) else { throw BusinessRuleError.invalid("No se encontró el pedido.") }
            let cleanMethod = method.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let order = state.orders[i]
            let roundedAmount = amountCUP.roundedCents
            let orderTotal = order.price * Double(order.qty)
            let remaining = max(0, orderTotal - order.deposit)
            guard order.status != "cancelado", amountCUP.isFinite, roundedAmount.isFinite, roundedAmount > 0,
                  !cleanMethod.isEmpty, cleanMethod.count <= 80, cleanNote.count <= 300,
                  orderTotal.isFinite, remaining > 0, DateStamp.date(from: date) != nil,
                  roundedAmount <= remaining + 0.005 else {
                throw BusinessRuleError.invalid("El pago debe ser al menos un centavo y no puede superar el saldo pendiente.")
            }
            let acceptedAmount = min(roundedAmount, remaining)
            state.orders[i].deposit = order.deposit + acceptedAmount
            state.orders[i].payments.append(OrderPayment(date: date, amountCUP: acceptedAmount, method: cleanMethod, note: cleanNote, kind: .payment))
            if state.orders[i].deposit >= order.price * Double(order.qty) - 0.005 && state.orders[i].status != "entregado" {
                state.orders[i].status = "pagado"
            }
        }
    }

    func recordOrderRefund(orderID: String, amountCUP: Double, method: String = "No especificado", note: String = "", date: String = DateStamp.today) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }) else {
                throw BusinessRuleError.invalid("No se encontró el pedido para registrar la devolución.")
            }
            let order = state.orders[i]
            let cleanMethod = method.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
            let roundedAmount = amountCUP.roundedCents
            guard amountCUP.isFinite, roundedAmount.isFinite, roundedAmount > 0,
                  !cleanMethod.isEmpty, cleanMethod.count <= 80, cleanNote.count <= 300,
                  DateStamp.date(from: date) != nil, roundedAmount <= order.deposit + 0.005 else {
                throw BusinessRuleError.invalid("La devolución debe ser positiva y no puede superar los pagos netos recibidos.")
            }
            let acceptedAmount = min(roundedAmount, order.deposit)
            state.orders[i].deposit = max(0, order.deposit - acceptedAmount)
            state.orders[i].payments.append(OrderPayment(date: date, amountCUP: acceptedAmount,
                method: cleanMethod, note: cleanNote, kind: .refund))
            if !["entregado", "cancelado"].contains(order.status) {
                state.orders[i].status = state.orders[i].deposit >= order.price * Double(order.qty) - 0.005 ? "pagado" : "pendiente"
            }
        }
    }

    func createOrder(client: String = "", productID: String, quantity: Int, price: Double, deposit: Double) -> Bool {
        commit { state in
            guard let p = state.products.first(where: { $0.id == productID }) else { throw BusinessRuleError.missingProduct }
            guard !p.archived else { throw BusinessRuleError.invalid("Este producto está archivado. Restáuralo antes de crear un pedido.") }
            guard p.arrived else { throw BusinessRuleError.invalid("El producto todavía no ha llegado.") }
            let cleanClient = client.trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleanClient.count <= 100, quantity > 0, price.isFinite, price > 0, deposit.isFinite, deposit >= 0 else {
                throw BusinessRuleError.invalid("Revisa el nombre opcional del cliente, la cantidad, el precio y el anticipo.")
            }
            let orderTotal = price * Double(quantity)
            guard orderTotal.isFinite, deposit <= orderTotal else {
                throw BusinessRuleError.invalid("El anticipo no puede superar el total del pedido.")
            }
            guard BusinessRules.available(product: p, orders: state.orders) >= quantity else { throw BusinessRuleError.notEnoughStock }
            state.orders.insert(BusinessOrder(client: cleanClient, productId: p.id, productName: p.name, 
                                              qty: quantity, price: price, deposit: deposit,
                                              piecesPerUnit: p.piecesPerUnit), at: 0)
        }
    }

    func markOrderPaid(_ orderID: String) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }), state.orders[i].status != "cancelado" else {
                throw BusinessRuleError.invalid("No se encontró un pedido activo para marcar como pagado.")
            }
            let orderTotal = state.orders[i].price * Double(state.orders[i].qty)
            let remainder = orderTotal - state.orders[i].deposit
            if remainder > 0 {
                state.orders[i].payments.append(OrderPayment(amountCUP: remainder, method: "No especificado", note: "Marcado como pagado"))
            }
            state.orders[i].deposit = orderTotal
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
            ensureInventoryBaseline(&state, product: product, onHand: max(0, product.qty - product.sold))
            let revenue = order.price * Double(order.qty)
            let profit = (order.price - product.costCUP) * Double(order.qty)
            guard revenue.isFinite, profit.isFinite else { throw BusinessRuleError.invalid("El total del pedido excede el rango que puede calcularse.") }
            state.products[pi].sold += order.qty
            state.orders[oi].status = "entregado"
            state.orders[oi].deliveredDate = DateStamp.today
            let sale = Sale(productId: product.id, productName: order.productName, qty: order.qty,
                            unitPriceCUP: order.price, unitCostCUP: product.costCUP,
                            piecesPerUnit: order.piecesPerUnit)
            state.sales.insert(sale, at: 0)
            appendInventoryMovement(&state, productID: product.id, productName: product.name, delta: -order.qty,
                reason: "Entrega de pedido", unitCostCUP: product.costCUP, referenceID: sale.id)
        }
    }

    func cancelOrder(_ orderID: String) -> Bool {
        commit { state in
            guard let i = state.orders.firstIndex(where: { $0.id == orderID }),
                  !["entregado", "cancelado"].contains(state.orders[i].status) else {
                throw BusinessRuleError.invalid("Este pedido ya no se puede cancelar.")
            }
            state.orders[i].status = "cancelado"
            state.orders[i].cancelledDate = DateStamp.today
        }
    }

    func validatedData(from bytes: Data) throws -> BusinessData {
        let clean = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? Data(bytes.dropFirst(3)) : bytes
        var incoming = try decoder.decode(BusinessData.self, from: clean)
        _ = try BusinessRules.migrateToCurrentSchema(&incoming)
        try BusinessRules.validate(incoming)
        return incoming
    }

    func restorePointFiles() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: snapshotDirectory, includingPropertiesForKeys: [.contentModificationDateKey]))?
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent } ?? []
    }

    private func createRestorePoint() throws {
        try FileManager.default.createDirectory(at: snapshotDirectory, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = snapshotDirectory.appendingPathComponent("restore-\(stamp)-\(UUID().uuidString).json")
        try encoder.encode(data).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
        let files = restorePointFiles()
        for obsolete in files.dropFirst(10) { try? FileManager.default.removeItem(at: obsolete) }
    }

    func restorePointData(at url: URL) throws -> BusinessData {
        guard url.standardizedFileURL.path.hasPrefix(snapshotDirectory.standardizedFileURL.path + "/") else {
            throw BusinessRuleError.invalid("El punto de restauración no pertenece al almacenamiento local de la app.")
        }
        return try validatedData(from: Data(contentsOf: url))
    }

    func importBackup(_ incoming: BusinessData) -> Bool {
        let before = data
        let wasProtected = protectedLoadFailure
        do {
            var normalized = incoming
            _ = try BusinessRules.migrateToCurrentSchema(&normalized)
            try BusinessRules.validate(normalized)
            if !protectedLoadFailure { try createRestorePoint() }
            data = normalized
            protectedLoadFailure = false
            let ok = persistCurrent()
            if !ok { data = before; protectedLoadFailure = wasProtected }
            return ok
        } catch {
            lastError = L10n.format("No se importó el respaldo: %@", error.localizedDescription)
            return false
        }
    }

    func exportBackup() throws -> Data { try encoder.encode(data) }

    private func persistCurrent() -> Bool {
        do {
            data.schemaVersion = BusinessData.currentSchemaVersion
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
