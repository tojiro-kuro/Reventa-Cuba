import Foundation

enum BusinessRuleError: LocalizedError {
    case invalid(String)
    case weightsNotConfigured
    case missingProduct
    case notEnoughStock
    case protectedData

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return L10n.string(message)
        case .weightsNotConfigured: return L10n.string("Configura en Ajustes el peso estimado en lb por pieza para ligero, normal y pesado. Son referencias editables, no pesos medidos.")
        case .missingProduct: return L10n.string("No se encontró el producto asociado.")
        case .notEnoughStock: return L10n.string("No hay piezas disponibles suficientes.")
        case .protectedData: return L10n.string("Los datos existentes no se pudieron leer. Importa un respaldo válido antes de guardar.")
        }
    }
}

struct PurchaseCalculation {
    let merchandiseCUP: Double
    let shippingCUP: Double
    let additionalCostsCUP: Double
    let totalCUP: Double
    let estimatedWeightLb: Double
    let shippingWeightLb: Double
    /// Cost per purchased unit (package or selected purchase unit), including allocated ancillary costs.
    let itemUnitCosts: [Double]
    let itemMerchandiseShares: [Double]
    let itemShippingShares: [Double]
    let itemAdditionalCostShares: [Double]
}

enum BusinessRules {
    /// Round each allocation to cents, then place any rounding remainder on the largest line so shares add exactly to the displayed total.
    static func centAllocatedShares(_ rawShares: [Double], total: Double) -> [Double] {
        guard !rawShares.isEmpty else { return [] }
        var result = rawShares.map { max(0, $0.roundedCents) }
        let target = max(0, total.roundedCents)
        let remainder = (target - result.reduce(0, +)).roundedCents
        if let index = rawShares.indices.max(by: { rawShares[$0] < rawShares[$1] }) {
            let corrected = result[index] + remainder
            if corrected >= -0.000001 { result[index] = max(0, corrected).roundedCents }
        }
        return result
    }

    /// Splits each expense by merchandise value, then reconciles penny rounding so both
    /// every expense row and each product column match their stored totals exactly.
    static func allocatePurchaseExpenseMatrix(expenses: [PurchaseExpenseItem], merchandiseShares: [Double],
                                              targetProductShares: [Double]) -> [[Double]] {
        guard !expenses.isEmpty, !merchandiseShares.isEmpty,
              merchandiseShares.count == targetProductShares.count else { return [] }
        let merchandiseTotal = merchandiseShares.reduce(0, +)
        guard merchandiseTotal.isFinite, merchandiseTotal > 0 else { return [] }
        var matrix = expenses.map { expense in
            let raw = merchandiseShares.map { expense.amountCUP * $0 / merchandiseTotal }
            return centAllocatedShares(raw, total: expense.amountCUP)
        }
        let actualByProduct = merchandiseShares.indices.map { column in
            matrix.reduce(0.0) { $0 + $1[column] }
        }
        var surplus = actualByProduct.indices.map { max(0, actualByProduct[$0] - targetProductShares[$0]) }
        var deficit = actualByProduct.indices.map { max(0, targetProductShares[$0] - actualByProduct[$0]) }
        for source in actualByProduct.indices where surplus[source] >= 0.005 {
            for destination in actualByProduct.indices where deficit[destination] >= 0.005 && source != destination {
                for row in matrix.indices where surplus[source] >= 0.005 && deficit[destination] >= 0.005 {
                    let possible = min(min(surplus[source], deficit[destination]), matrix[row][source])
                    let cents = (possible * 100).rounded(.down) / 100
                    guard cents >= 0.01 else { continue }
                    matrix[row][source] -= cents
                    matrix[row][destination] += cents
                    surplus[source] -= cents
                    deficit[destination] -= cents
                }
            }
        }
        return matrix
    }

    static func lineValue(price: Double, currency: String, rate: Double, quantity: Int) -> Double {
        guard price.isFinite, price > 0, quantity > 0 else { return 0 }
        let exchange = currency == "USD" ? rate : 1
        guard exchange.isFinite, exchange > 0 else { return 0 }
        return price * exchange * Double(quantity)
    }

    static func shippingCost(weightLb: Double, ratePerLbUSD: Double, exchangeRate: Double) -> Double {
        guard weightLb.isFinite, weightLb >= 0, ratePerLbUSD.isFinite, ratePerLbUSD >= 0,
              exchangeRate.isFinite, exchangeRate > 0 else { return 0 }
        let result = weightLb * ratePerLbUSD * exchangeRate
        return result.isFinite ? result : 0
    }

    static func calculate(items: [PurchaseItem], actualPackageWeightLb: Double?, config: AppConfig,
                          rate: Double? = nil, taxPerLb: Double? = nil,
                          manualShippingCUP: Double? = nil, additionalCostsCUP: Double = 0) throws -> PurchaseCalculation {
        guard !items.isEmpty else { throw BusinessRuleError.invalid("Agrega al menos un producto.") }
        let exchangeRate = rate ?? config.rate
        let perLb = taxPerLb ?? config.taxPerLb
        guard exchangeRate.isFinite, exchangeRate > 0 else { throw BusinessRuleError.invalid("La tasa de cambio debe ser mayor que cero.") }
        guard perLb.isFinite, perLb >= 0 else { throw BusinessRuleError.invalid("La tarifa por libra no puede ser negativa.") }
        if let actual = actualPackageWeightLb, !actual.isFinite || actual <= 0 {
            throw BusinessRuleError.invalid("El peso real del paquete debe ser mayor que cero; si no lo sabes, déjalo vacío.")
        }
        if let manual = manualShippingCUP, !manual.isFinite || manual < 0 {
            throw BusinessRuleError.invalid("El flete manual total debe ser un número igual o mayor que cero.")
        }
        guard additionalCostsCUP.isFinite, additionalCostsCUP >= 0 else {
            throw BusinessRuleError.invalid("Los costos adicionales de compra deben ser iguales o mayores que cero.")
        }
        var totalMerchandise = 0.0
        var lineWeights: [Double] = []
        var lineValues: [Double] = []
        var linePieces: [Double] = []
        for item in items {
            guard item.price > 0, item.price.isFinite, item.qty > 0, item.piecesPerUnit > 0,
                  item.currency == "USD" || item.currency == "CUP" else {
                throw BusinessRuleError.invalid("Cada producto necesita precio, moneda, paquetes y piezas por paquete válidos.")
            }
            let eachLb: Double
            if let custom = item.customWeightLbPerPiece {
                guard custom.isFinite, custom > 0 else { throw BusinessRuleError.invalid("El peso personalizado por pieza debe ser mayor que cero.") }
                eachLb = custom
            } else if let tier = item.weightTier, let configured = config.weightEstimates.pounds(for: tier), configured.isFinite, configured > 0 {
                eachLb = configured
            } else {
                throw BusinessRuleError.invalid("Elige Ligero, Normal/Mediano, Pesado o ingresa un peso personalizado por pieza.")
            }
            if let manualPiece = item.manualShippingCUPPerPiece,
               !manualPiece.isFinite || manualPiece < 0 {
                throw BusinessRuleError.invalid("El flete manual por pieza debe ser un número igual o mayor que cero.")
            }
            let value = lineValue(price: item.price, currency: item.currency, rate: exchangeRate, quantity: item.qty)
            let weight = eachLb * Double(item.piecesPerUnit) * Double(item.qty)
            let pieces = Double(item.piecesPerUnit) * Double(item.qty)
            guard value.isFinite, value > 0, weight.isFinite, weight > 0, pieces.isFinite, pieces > 0 else {
                throw BusinessRuleError.invalid("No se pudo calcular el peso o costo de un producto; revisa cantidades y precios.")
            }
            totalMerchandise += value
            lineValues.append(value)
            lineWeights.append(weight)
            linePieces.append(pieces)
        }
        let estimatedWeight = lineWeights.reduce(0, +)
        let shippingWeight = actualPackageWeightLb ?? estimatedWeight
        guard estimatedWeight > 0, estimatedWeight.isFinite else { throw BusinessRuleError.weightsNotConfigured }
        let calculatedShippingTotal = shippingCost(weightLb: shippingWeight, ratePerLbUSD: perLb, exchangeRate: exchangeRate)
        let lineOverrides = items.map { $0.manualShippingCUPPerPiece }
        let hasLineOverrides = lineOverrides.contains { $0 != nil }
        var shippingTotal = calculatedShippingTotal
        var shares = Array(repeating: 0.0, count: items.count)

        if let manual = manualShippingCUP {
            shippingTotal = manual
            var fixedTotal = 0.0
            for index in items.indices {
                if let value = lineOverrides[index] {
                    shares[index] = value * linePieces[index]
                    fixedTotal += shares[index]
                }
            }
            var remainder = manual - fixedTotal
            guard remainder >= -0.005 else {
                throw BusinessRuleError.invalid("Los fletes por pieza superan el flete total del paquete.")
            }
            let fixedIndices = items.indices.filter { lineOverrides[$0] != nil }
            let openIndices = items.indices.filter { lineOverrides[$0] == nil }
            if openIndices.isEmpty {
                guard abs(remainder) <= 0.005,
                      let correctionTarget = fixedIndices.max(by: { shares[$0] < shares[$1] }),
                      shares[correctionTarget] + remainder >= 0 else {
                    throw BusinessRuleError.invalid("Las asignaciones por producto deben sumar el flete total del paquete.")
                }
                // Absorb only floating-point/sub-cent rounding so the stored shares match the entered total.
                shares[correctionTarget] += remainder
            } else {
                if remainder < 0 {
                    guard let correctionTarget = fixedIndices.max(by: { shares[$0] < shares[$1] }),
                          shares[correctionTarget] + remainder >= 0 else {
                        throw BusinessRuleError.invalid("Los fletes por pieza superan el flete total del paquete.")
                    }
                    shares[correctionTarget] += remainder
                    remainder = 0
                }
                let openWeight = openIndices.reduce(0.0) { $0 + lineWeights[$1] }
                guard openWeight.isFinite, openWeight > 0 else {
                    throw BusinessRuleError.invalid("No se pudo repartir el flete restante según el peso estimado.")
                }
                var allocated = 0.0
                for index in openIndices.dropLast() {
                    shares[index] = remainder * lineWeights[index] / openWeight
                    allocated += shares[index]
                }
                if let lastOpen = openIndices.last {
                    shares[lastOpen] = max(0, remainder - allocated)
                }
            }
        } else {
            guard calculatedShippingTotal.isFinite, calculatedShippingTotal >= 0 else {
                throw BusinessRuleError.invalid("El flete calculado excede el rango que puede manejarse.")
            }
            shares = lineWeights.map { calculatedShippingTotal * $0 / estimatedWeight }
            for index in items.indices {
                if let value = lineOverrides[index] { shares[index] = value * linePieces[index] }
            }
            shippingTotal = shares.reduce(0, +)
        }
        let rawAdditionalShares = lineValues.map { totalMerchandise > 0 ? additionalCostsCUP * $0 / totalMerchandise : 0 }
        let merchandiseShares = centAllocatedShares(lineValues, total: totalMerchandise)
        let shippingShares = centAllocatedShares(shares, total: shippingTotal)
        let additionalShares = centAllocatedShares(rawAdditionalShares, total: additionalCostsCUP)
        var unitCosts: [Double] = []
        for index in items.indices {
            unitCosts.append((merchandiseShares[index] + shippingShares[index] + additionalShares[index]) / Double(max(1, items[index].qty)))
        }
        let allocatedMerchandise = merchandiseShares.reduce(0, +)
        let allocatedShipping = shippingShares.reduce(0, +)
        let allocatedAdditional = additionalShares.reduce(0, +)
        let total = allocatedMerchandise + allocatedShipping + allocatedAdditional
        guard total.isFinite, unitCosts.allSatisfy({ $0.isFinite }), additionalShares.allSatisfy({ $0.isFinite }) else {
            throw BusinessRuleError.invalid("El total excede el rango que puede calcularse.")
        }
        return PurchaseCalculation(merchandiseCUP: allocatedMerchandise, shippingCUP: allocatedShipping,
                                   additionalCostsCUP: allocatedAdditional, totalCUP: total,
                                   estimatedWeightLb: estimatedWeight, shippingWeightLb: shippingWeight,
                                   itemUnitCosts: unitCosts, itemMerchandiseShares: merchandiseShares,
                                   itemShippingShares: shippingShares, itemAdditionalCostShares: additionalShares)
    }

    static func multipliedCount(_ count: Int, by multiplier: Int) throws -> Int {
        guard count >= 0, multiplier > 0 else {
            throw BusinessRuleError.invalid("La cantidad de paquetes y piezas por paquete debe ser válida.")
        }
        let (result, overflow) = count.multipliedReportingOverflow(by: multiplier)
        guard !overflow else { throw BusinessRuleError.invalid("La cantidad de piezas excede el límite que puede manejarse.") }
        return result
    }

    /// Schema 4 converted quantities to individual pieces; schema 5 added costs, payments, and adjustments.
    /// Schema 6 adds reversible money events and a dated baseline for future stock-history reconstruction.
    @discardableResult
    static func migrateToCurrentSchema(_ data: inout BusinessData) throws -> Bool {
        guard data.schemaVersion <= BusinessData.currentSchemaVersion else {
            throw BusinessRuleError.invalid("Este respaldo fue creado por una versión más nueva de la app. Actualiza la app antes de abrirlo.")
        }
        guard data.schemaVersion < BusinessData.currentSchemaVersion else { return false }

        if data.schemaVersion < 4 {
        let piecesByProduct = Dictionary(data.products.map { ($0.id, $0.piecesPerUnit) }, uniquingKeysWith: { first, _ in first })
        for index in data.products.indices {
            let old = data.products[index]
            let pieces = old.piecesPerUnit
            guard pieces > 0 else { throw BusinessRuleError.invalid("Un producto tiene piezas por paquete inválidas; no se migraron los datos.") }
            let newQuantity = try multipliedCount(old.qty, by: pieces)
            let newSold = try multipliedCount(old.sold, by: pieces)
            let pieceCost = old.costCUP / Double(pieces)
            let pieceMarket = old.marketPriceCUP > 0 ? old.marketPriceCUP / Double(pieces) : old.marketPriceCUP
            data.products[index].qty = newQuantity
            data.products[index].sold = newSold
            data.products[index].costCUP = pieceCost
            data.products[index].marketPriceCUP = pieceMarket
            data.products[index].suggestedPriceCUP = suggestedPrice(pieceCost, category: old.category)
        }

        for index in data.orders.indices {
            let old = data.orders[index]
            let pieces = piecesByProduct[old.productId] ?? max(1, old.piecesPerUnit)
            let newQuantity = try multipliedCount(old.qty, by: pieces)
            let piecePrice = old.price / Double(pieces)
            data.orders[index].qty = newQuantity
            data.orders[index].price = piecePrice
            data.orders[index].piecesPerUnit = pieces
        }
        for index in data.sales.indices {
            let old = data.sales[index]
            let pieces = piecesByProduct[old.productId] ?? max(1, old.piecesPerUnit)
            let newQuantity = try multipliedCount(old.qty, by: pieces)
            let piecePrice = old.unitPriceCUP / Double(pieces)
            data.sales[index].qty = newQuantity
            data.sales[index].unitPriceCUP = piecePrice
            data.sales[index].piecesPerUnit = pieces
            // revenue and profit are historical totals; leave them byte-for-byte equivalent in meaning.
        }
        }
        if data.inventoryBaselines.isEmpty && !data.products.isEmpty {
            let capturedAt = Date().timeIntervalSince1970
            data.inventoryBaselines = data.products.map { product in
                InventoryBaseline(productID: product.id, productName: product.name,
                    quantityOnHand: product.arrived ? max(0, product.qty - product.sold) : 0,
                    unitCostCUP: product.costCUP, date: DateStamp.today, capturedAt: capturedAt)
            }
        }
        data.schemaVersion = BusinessData.currentSchemaVersion
        return true
    }

    static func availableStock(quantity: Int, sold: Int, reserved: Int) -> Int {
        let stock = max(0, quantity)
        let used = max(0, sold).addingReportingOverflow(max(0, reserved))
        if used.overflow || used.partialValue >= stock { return 0 }
        return stock - used.partialValue
    }
    static func profit(unitPrice: Double, unitCost: Double, quantity: Int) -> Double {
        guard unitPrice.isFinite, unitCost.isFinite, quantity > 0 else { return 0 }
        let result = (unitPrice - unitCost) * Double(quantity)
        return result.isFinite ? result : 0
    }
    static func suggestedPrice(_ raw: Double, category: String = "Otros") -> Double {
        guard raw.isFinite, raw > 0 else { return 0 }
        let folded = category.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let factor: Double = folded == "ropa" ? 2.2 : folded == "electronica" ? 2.0 : folded == "hogar" ? 2.2 : 2.5
        let based = raw * factor
        guard based.isFinite else { return 0 }
        let step = based < 1000 ? 50.0 : based < 5000 ? 100.0 : 500.0
        return (based / step).rounded() * step
    }
    static func verdict(cost: Double, market: Double) -> String {
        guard cost > 0, market > 0, cost.isFinite, market.isFinite else { return "Falta precio local" }
        let difference = market - cost
        if difference < -0.005 { return "Pérdida: venta menor que el costo" }
        if abs(difference) <= 0.005 { return "Punto de equilibrio" }
        // These bands are return on cost (profit / cost), not margin on sale price.
        let returnOnCost = difference / cost
        if returnOnCost >= 0.50 { return "Ganancia ≥50% del costo" }
        if returnOnCost >= 0.25 { return "Ganancia 25–49% del costo" }
        if returnOnCost >= 0.10 { return "Ganancia 10–24% del costo" }
        return "Ganancia positiva <10% del costo"
    }
    static func reservationsByProduct(orders: [BusinessOrder]) -> [String: Int] {
        orders.reduce(into: [String: Int]()) { counts, order in
            guard !["entregado", "cancelado"].contains(order.status) else { return }
            counts[order.productId] = saturatedAdd(counts[order.productId, default: 0], max(0, order.qty))
        }
    }

    static func saturatedAdd(_ left: Int, _ right: Int) -> Int {
        let (sum, overflow) = max(0, left).addingReportingOverflow(max(0, right))
        return overflow ? Int.max : sum
    }

    static func reserved(productID: String, orders: [BusinessOrder]) -> Int {
        orders.filter { $0.productId == productID && !["entregado", "cancelado"].contains($0.status) }
            .reduce(0) { saturatedAdd($0, max(0, $1.qty)) }
    }
    static func available(product: Product, orders: [BusinessOrder]) -> Int {
        availableStock(quantity: product.qty, sold: product.sold,
                       reserved: reserved(productID: product.id, orders: orders))
    }
    static func validate(_ data: BusinessData) throws {
        guard data.schemaVersion == BusinessData.currentSchemaVersion,
              data.config.rate.isFinite, data.config.rate > 0,
              data.config.taxPerLb.isFinite, data.config.taxPerLb >= 0,
              data.config.goal.isFinite, data.config.goal >= 0,
              data.config.usualShippingMinLb.isFinite, data.config.usualShippingMinLb > 0,
              data.config.usualShippingMaxLb.isFinite, data.config.usualShippingMaxLb >= data.config.usualShippingMinLb,
              data.purchases.count < 100_000, data.products.count < 100_000,
              data.orders.count < 100_000, data.sales.count < 100_000,
              data.expenses.count < 100_000, data.inventoryAdjustments.count < 1_000_000,
              data.inventoryBaselines.count < 100_000, data.inventoryMovements.count < 1_000_000 else {
            throw BusinessRuleError.invalid("La versión, configuración o estructura del respaldo no es válida.")
        }
        for estimate in [data.config.weightEstimates.lightLb, data.config.weightEstimates.normalLb, data.config.weightEstimates.heavyLb].compactMap({ $0 }) {
            guard estimate.isFinite, estimate > 0 else { throw BusinessRuleError.invalid("Las estimaciones de peso deben ser mayores que cero.") }
        }
        for product in data.products {
            guard product.qty >= 0, product.sold >= 0, product.piecesPerUnit > 0,
                  product.costCUP.isFinite, product.costCUP >= 0,
                  product.marketPriceCUP.isFinite, product.marketPriceCUP >= 0,
                  product.suggestedPriceCUP.isFinite, product.suggestedPriceCUP >= 0,
                  product.customWeightLbPerPiece.map({ $0.isFinite && $0 > 0 }) ?? true else {
                throw BusinessRuleError.invalid("Un producto del respaldo contiene cantidades o precios no válidos.")
            }
        }
        for order in data.orders {
            let total = order.price * Double(order.qty)
            let paymentTotal = order.payments.reduce(0.0) { $0 + $1.signedAmountCUP }
            guard order.qty >= 0, order.piecesPerUnit > 0,
                  order.price.isFinite, order.price >= 0, order.deposit.isFinite, order.deposit >= 0,
                  total.isFinite, order.deposit <= total,
                  order.payments.allSatisfy({ $0.amountCUP.isFinite && $0.amountCUP > 0 && !$0.method.isEmpty && $0.method.count <= 80 && $0.note.count <= 300 }),
                  paymentTotal.isFinite, abs(paymentTotal - order.deposit) <= 0.005 else {
                throw BusinessRuleError.invalid("Un pedido del respaldo contiene cantidades o importes no válidos.")
            }
        }
        for sale in data.sales {
            guard sale.qty >= 0, sale.piecesPerUnit > 0,
                  sale.unitPriceCUP.isFinite, sale.unitPriceCUP >= 0,
                  sale.revenue.isFinite, sale.revenue >= 0, sale.profit.isFinite,
                  sale.directCostsCUP.isFinite, sale.directCostsCUP >= 0 else {
                throw BusinessRuleError.invalid("Una venta del respaldo contiene cantidades o importes no válidos.")
            }
        }
        for purchase in data.purchases {
            guard purchase.exchangeRate.isFinite, purchase.exchangeRate > 0,
                  purchase.taxPerLb.isFinite, purchase.taxPerLb >= 0,
                  purchase.totalValueCUP.isFinite, purchase.totalValueCUP >= 0,
                  purchase.totalShippingCUP.isFinite, purchase.totalShippingCUP >= 0,
                  purchase.additionalCostsCUP.isFinite, purchase.additionalCostsCUP >= 0,
                  purchase.totalCostCUP.isFinite, purchase.totalCostCUP >= 0,
                  purchase.ancillaryExpenses.count <= 10_000,
                  purchase.ancillaryExpenses.allSatisfy({ $0.amountCUP.isFinite && $0.amountCUP > 0 && $0.note.count <= 300 }),
                  purchase.weightLb.map({ $0.isFinite && $0 > 0 }) ?? true else {
                throw BusinessRuleError.invalid("Una compra del respaldo contiene tasas, pesos o costos no válidos.")
            }
            if !purchase.ancillaryExpenses.isEmpty {
                let expenseSum = purchase.ancillaryExpenses.reduce(0.0) { $0 + $1.amountCUP }
                let itemIDs = Set(purchase.items.map(\\.id))
                let hasExpenseAllocations = purchase.ancillaryExpenses.contains { !$0.allocations.isEmpty }
                guard expenseSum.isFinite, abs(expenseSum - purchase.additionalCostsCUP) <= 0.01,
                      purchase.ancillaryExpenses.allSatisfy({ expense in
                          expense.allocations.count <= purchase.items.count &&
                          Set(expense.allocations.map(\.purchaseItemID)).count == expense.allocations.count &&
                          expense.allocations.allSatisfy { itemIDs.contains($0.purchaseItemID) && $0.amountCUP.isFinite && $0.amountCUP > 0 } &&
                          (!hasExpenseAllocations || !expense.allocations.isEmpty) &&
                          (expense.allocations.isEmpty || abs(expense.allocations.reduce(0) { $0 + $1.amountCUP } - expense.amountCUP) <= 0.01)
                      }) else {
                    throw BusinessRuleError.invalid("Los gastos detallados o sus repartos por producto no coinciden con el total adicional de la compra.")
                }
                if hasExpenseAllocations {
                    guard purchase.items.allSatisfy({ item in
                        guard let storedAdditional = item.allocatedAdditionalCostsCUP else { return false }
                        let itemTotal = purchase.ancillaryExpenses.flatMap(\.allocations)
                            .filter { $0.purchaseItemID == item.id }.reduce(0.0) { $0 + $1.amountCUP }
                        return abs(itemTotal - storedAdditional) <= 0.01
                    }) else {
                        throw BusinessRuleError.invalid("El reparto de gastos por producto no coincide con el costo adicional guardado en cada línea.")
                    }
                }
            }
            let hasAllocationSnapshots = purchase.items.contains { $0.landedCostCUP != nil || $0.allocatedMerchandiseCUP != nil || $0.allocatedShippingCUP != nil || $0.allocatedAdditionalCostsCUP != nil || $0.landedCostPerPurchaseUnitCUP != nil }
            for item in purchase.items {
                guard item.price.isFinite, item.price > 0, item.qty > 0, item.piecesPerUnit > 0,
                      item.marketPriceCUP.isFinite, item.marketPriceCUP >= 0,
                      item.customWeightLbPerPiece.map({ $0.isFinite && $0 > 0 }) ?? true,
                      item.manualShippingCUPPerPiece.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.allocatedMerchandiseCUP.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.allocatedShippingCUP.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.allocatedAdditionalCostsCUP.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.landedCostCUP.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.landedCostPerPurchaseUnitCUP.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.currency == "USD" || item.currency == "CUP" else {
                    throw BusinessRuleError.invalid("Un artículo de compra del respaldo contiene datos no válidos.")
                }
                if hasAllocationSnapshots {
                    guard let merchandise = item.allocatedMerchandiseCUP,
                          let freight = item.allocatedShippingCUP,
                          let additional = item.allocatedAdditionalCostsCUP,
                          let landed = item.landedCostCUP,
                          let perUnit = item.landedCostPerPurchaseUnitCUP,
                          abs(landed - merchandise - freight - additional) <= 0.005,
                          abs(landed - perUnit * Double(item.qty)) <= 0.01 else {
                        throw BusinessRuleError.invalid("El respaldo contiene una distribución de costos de compra incompleta o inconsistente.")
                    }
                }
            }
            if hasAllocationSnapshots {
                guard purchase.items.allSatisfy({ $0.landedCostCUP != nil }),
                      abs(purchase.items.compactMap(\.allocatedMerchandiseCUP).reduce(0, +) - purchase.totalValueCUP) <= 0.01,
                      abs(purchase.items.compactMap(\.allocatedShippingCUP).reduce(0, +) - purchase.totalShippingCUP) <= 0.01,
                      abs(purchase.items.compactMap(\.allocatedAdditionalCostsCUP).reduce(0, +) - purchase.additionalCostsCUP) <= 0.01,
                      abs(purchase.items.compactMap(\.landedCostCUP).reduce(0, +) - purchase.totalCostCUP) <= 0.01 else {
                    throw BusinessRuleError.invalid("Las distribuciones por producto no coinciden con los totales guardados de la compra.")
                }
            }
        }
        var expenseIDs = Set<String>()
        var originalExpenses: [String: BusinessExpense] = [:]
        var reversalTotals: [String: Double] = [:]
        for expense in data.expenses {
            guard expenseIDs.insert(expense.id).inserted,
                  expense.amountCUP.isFinite, expense.amountCUP > 0,
                  expense.note.count <= 500 else {
                throw BusinessRuleError.invalid("Un gasto del respaldo contiene un identificador, importe o descripción no válidos.")
            }
            if expense.reversalOfID == nil {
                originalExpenses[expense.id] = expense
            } else if let originalID = expense.reversalOfID {
                reversalTotals[originalID, default: 0] += expense.amountCUP
            }
        }
        for expense in data.expenses where expense.reversalOfID != nil {
            guard let originalID = expense.reversalOfID,
                  let original = originalExpenses[originalID], original.category == expense.category else {
                throw BusinessRuleError.invalid("Un reverso de gasto no tiene un gasto original válido.")
            }
        }
        for (originalID, reversed) in reversalTotals {
            guard let original = originalExpenses[originalID], reversed.isFinite,
                  reversed <= original.amountCUP + 0.005 else {
                throw BusinessRuleError.invalid("Los reversos de un gasto superan el importe original.")
            }
        }
        let productIDs = Set(data.products.map(\.id))
        for adjustment in data.inventoryAdjustments {
            guard !adjustment.productID.isEmpty, adjustment.quantityDelta != 0,
                  adjustment.unitCostCUP.isFinite, adjustment.unitCostCUP >= 0,
                  !adjustment.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  adjustment.reason.count <= 300,
                  productIDs.contains(adjustment.productID) else {
                throw BusinessRuleError.invalid("Un ajuste de inventario del respaldo contiene datos no válidos.")
            }
        }
        let baselineIDs = data.inventoryBaselines.map(\.productID)
        let baselineIDSet = Set(baselineIDs)
        guard baselineIDSet.count == baselineIDs.count,
              data.inventoryBaselines.allSatisfy({ !$0.productID.isEmpty && $0.quantityOnHand >= 0 && $0.unitCostCUP.isFinite && $0.unitCostCUP >= 0 && DateStamp.date(from: $0.date) != nil && $0.capturedAt.isFinite }),
              data.inventoryMovements.allSatisfy({ baselineIDSet.contains($0.productID) && ($0.quantityDelta != 0 || abs($0.valuationAdjustmentCUP) > 0.000001) && $0.unitCostCUP.isFinite && $0.unitCostCUP >= 0 && $0.valuationAdjustmentCUP.isFinite && !$0.reason.isEmpty && $0.reason.count <= 300 && DateStamp.date(from: $0.date) != nil && $0.timestamp.isFinite }) else {
            throw BusinessRuleError.invalid("El historial de inventario del respaldo contiene fechas, cantidades o costos no válidos.")
        }
    }
}

extension Double {
    var roundedCents: Double { (self * 100).rounded() / 100 }
}
