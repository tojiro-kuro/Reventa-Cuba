import Foundation

enum BusinessRuleError: LocalizedError {
    case invalid(String)
    case weightsNotConfigured
    case missingProduct
    case notEnoughStock
    case protectedData

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        case .weightsNotConfigured: return "Configura en Ajustes el peso estimado en lb por pieza para ligero, normal y pesado. Son referencias editables, no pesos medidos."
        case .missingProduct: return "No se encontró el producto asociado."
        case .notEnoughStock: return "No hay piezas disponibles suficientes."
        case .protectedData: return "Los datos existentes no se pudieron leer. Importa un respaldo válido antes de guardar."
        }
    }
}

struct PurchaseCalculation {
    let merchandiseCUP: Double
    let shippingCUP: Double
    let totalCUP: Double
    let estimatedWeightLb: Double
    let shippingWeightLb: Double
    let itemUnitCosts: [Double]
    let itemShippingShares: [Double]
}

enum BusinessRules {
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
                          manualShippingCUP: Double? = nil) throws -> PurchaseCalculation {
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
        let total = totalMerchandise + shippingTotal
        var unitCosts: [Double] = []
        for index in items.indices {
            unitCosts.append((lineValues[index] + shares[index]) / Double(max(1, items[index].qty)))
        }
        guard total.isFinite, unitCosts.allSatisfy({ $0.isFinite }) else { throw BusinessRuleError.invalid("El total excede el rango que puede calcularse.") }
        return PurchaseCalculation(merchandiseCUP: totalMerchandise, shippingCUP: shippingTotal,
                                   totalCUP: total, estimatedWeightLb: estimatedWeight,
                                   shippingWeightLb: shippingWeight, itemUnitCosts: unitCosts,
                                   itemShippingShares: shares)
    }

    static func multipliedCount(_ count: Int, by multiplier: Int) throws -> Int {
        guard count >= 0, multiplier > 0 else {
            throw BusinessRuleError.invalid("La cantidad de paquetes y piezas por paquete debe ser válida.")
        }
        let (result, overflow) = count.multipliedReportingOverflow(by: multiplier)
        guard !overflow else { throw BusinessRuleError.invalid("La cantidad de piezas excede el límite que puede manejarse.") }
        return result
    }

    /// Schema 4 changes inventory, sales, and order quantities from packages to individual pieces.
    /// Purchases remain package-based; historical sale totals and order deposits are preserved.
    @discardableResult
    static func migrateToCurrentSchema(_ data: inout BusinessData) throws -> Bool {
        guard data.schemaVersion <= BusinessData.currentSchemaVersion else {
            throw BusinessRuleError.invalid("Este respaldo fue creado por una versión más nueva de la app. Actualiza la app antes de abrirlo.")
        }
        guard data.schemaVersion < BusinessData.currentSchemaVersion else { return false }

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
              data.orders.count < 100_000, data.sales.count < 100_000 else {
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
            guard order.qty >= 0, order.piecesPerUnit > 0,
                  order.price.isFinite, order.price >= 0, order.deposit.isFinite, order.deposit >= 0,
                  total.isFinite, order.deposit <= total else {
                throw BusinessRuleError.invalid("Un pedido del respaldo contiene cantidades o importes no válidos.")
            }
        }
        for sale in data.sales {
            guard sale.qty >= 0, sale.piecesPerUnit > 0,
                  sale.unitPriceCUP.isFinite, sale.unitPriceCUP >= 0,
                  sale.revenue.isFinite, sale.revenue >= 0, sale.profit.isFinite else {
                throw BusinessRuleError.invalid("Una venta del respaldo contiene cantidades o importes no válidos.")
            }
        }
        for purchase in data.purchases {
            guard purchase.exchangeRate.isFinite, purchase.exchangeRate > 0,
                  purchase.taxPerLb.isFinite, purchase.taxPerLb >= 0,
                  purchase.totalValueCUP.isFinite, purchase.totalValueCUP >= 0,
                  purchase.totalShippingCUP.isFinite, purchase.totalShippingCUP >= 0,
                  purchase.totalCostCUP.isFinite, purchase.totalCostCUP >= 0,
                  purchase.weightLb.map({ $0.isFinite && $0 > 0 }) ?? true else {
                throw BusinessRuleError.invalid("Una compra del respaldo contiene tasas, pesos o costos no válidos.")
            }
            for item in purchase.items {
                guard item.price.isFinite, item.price > 0, item.qty > 0, item.piecesPerUnit > 0,
                      item.marketPriceCUP.isFinite, item.marketPriceCUP >= 0,
                      item.customWeightLbPerPiece.map({ $0.isFinite && $0 > 0 }) ?? true,
                      item.manualShippingCUPPerPiece.map({ $0.isFinite && $0 >= 0 }) ?? true,
                      item.currency == "USD" || item.currency == "CUP" else {
                    throw BusinessRuleError.invalid("Un artículo de compra del respaldo contiene datos no válidos.")
                }
            }
        }
    }
}

extension Double {
    var roundedCents: Double { (self * 100).rounded() / 100 }
}
