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
        case .notEnoughStock: return "No hay unidades disponibles suficientes."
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
        let value = price * exchange * Double(quantity)
        return value.isFinite ? value : 0
    }

    static func shippingCost(weightLb: Double, ratePerLbUSD: Double, exchangeRate: Double) -> Double {
        guard weightLb.isFinite, weightLb >= 0, ratePerLbUSD.isFinite, ratePerLbUSD >= 0,
              exchangeRate.isFinite, exchangeRate > 0 else { return 0 }
        let result = weightLb * ratePerLbUSD * exchangeRate
        return result.isFinite ? result : 0
    }

    static func calculate(items: [PurchaseItem], actualPackageWeightLb: Double?, config: AppConfig,
                          rate: Double? = nil, taxPerLb: Double? = nil) throws -> PurchaseCalculation {
        guard !items.isEmpty else { throw BusinessRuleError.invalid("Agrega al menos un producto.") }
        let exchangeRate = rate ?? config.rate
        let perLb = taxPerLb ?? config.taxPerLb
        guard exchangeRate.isFinite, exchangeRate > 0 else { throw BusinessRuleError.invalid("La tasa de cambio debe ser mayor que cero.") }
        guard perLb.isFinite, perLb >= 0 else { throw BusinessRuleError.invalid("La tarifa por libra no puede ser negativa.") }
        if let actual = actualPackageWeightLb, !actual.isFinite || actual <= 0 {
            throw BusinessRuleError.invalid("El peso real del paquete debe ser mayor que cero; si no lo sabes, déjalo vacío.")
        }
        guard config.weightEstimates.complete else { throw BusinessRuleError.weightsNotConfigured }

        var totalMerchandise = 0.0
        var lineWeights: [Double] = []
        var lineValues: [Double] = []
        for item in items {
            guard item.price > 0, item.price.isFinite, item.qty > 0, item.piecesPerUnit > 0 else {
                throw BusinessRuleError.invalid("Cada producto necesita precio, paquetes y piezas por paquete válidos.")
            }
            guard let tier = item.weightTier, let eachLb = config.weightEstimates.pounds(for: tier), eachLb > 0 else {
                throw BusinessRuleError.invalid("Selecciona ligero, normal/mediano o pesado por pieza para cada producto.")
            }
            let value = lineValue(price: item.price, currency: item.currency, rate: exchangeRate, quantity: item.qty)
            let weight = eachLb * Double(item.piecesPerUnit) * Double(item.qty)
            guard value.isFinite, weight.isFinite, weight > 0 else { throw BusinessRuleError.invalid("No se pudo calcular el peso o costo de un producto.") }
            totalMerchandise += value
            lineValues.append(value)
            lineWeights.append(weight)
        }
        let estimatedWeight = lineWeights.reduce(0, +)
        let shippingWeight = actualPackageWeightLb ?? estimatedWeight
        guard estimatedWeight > 0, estimatedWeight.isFinite else { throw BusinessRuleError.weightsNotConfigured }
        let shippingTotal = shippingCost(weightLb: shippingWeight, ratePerLbUSD: perLb, exchangeRate: exchangeRate)
        let total = totalMerchandise + shippingTotal
        let shares = lineWeights.map { shippingTotal * $0 / estimatedWeight }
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

    static func availableStock(quantity: Int, sold: Int, reserved: Int) -> Int {
        max(0, max(0, quantity) - max(0, sold) - max(0, reserved))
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
            counts[order.productId, default: 0] += max(0, order.qty)
        }
    }

    static func reserved(productID: String, orders: [BusinessOrder]) -> Int {
        orders.filter { $0.productId == productID && !["entregado", "cancelado"].contains($0.status) }
            .reduce(0) { $0 + max(0, $1.qty) }
    }
    static func available(product: Product, orders: [BusinessOrder]) -> Int {
        availableStock(quantity: product.qty, sold: product.sold,
                       reserved: reserved(productID: product.id, orders: orders))
    }
    static func validate(_ data: BusinessData) throws {
        guard data.config.rate.isFinite, data.config.rate > 0,
              data.config.taxPerLb.isFinite, data.config.taxPerLb >= 0,
              data.purchases.count < 100_000, data.products.count < 100_000,
              data.orders.count < 100_000, data.sales.count < 100_000 else {
            throw BusinessRuleError.invalid("La tasa, tarifa o estructura del respaldo no es válida.")
        }
    }
}

extension Double {
    var roundedCents: Double { (self * 100).rounded() / 100 }
}
