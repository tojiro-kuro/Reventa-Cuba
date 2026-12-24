import Foundation

enum WeightTier: String, CaseIterable, Codable, Identifiable {
    case light = "Ligero"
    case normal = "Normal"
    case heavy = "Pesado"
    var id: String { rawValue }
}

struct WeightEstimates: Codable, Equatable {
    // Editable starting estimates in pounds per individual piece; they are not measured weights.
    var lightLb: Double? = 0.003
    var normalLb: Double? = 0.010
    var heavyLb: Double? = 0.030

    enum CodingKeys: String, CodingKey { case lightLb, normalLb, heavyLb }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lightLb = try c.decodeIfPresent(Double.self, forKey: .lightLb) ?? 0.003
        normalLb = try c.decodeIfPresent(Double.self, forKey: .normalLb) ?? 0.010
        heavyLb = try c.decodeIfPresent(Double.self, forKey: .heavyLb) ?? 0.030
    }

    func pounds(for tier: WeightTier) -> Double? {
        switch tier {
        case .light: return lightLb
        case .normal: return normalLb
        case .heavy: return heavyLb
        }
    }

    mutating func set(_ value: Double?, for tier: WeightTier) {
        switch tier {
        case .light: lightLb = value
        case .normal: normalLb = value
        case .heavy: heavyLb = value
        }
    }

    var complete: Bool {
        [lightLb, normalLb, heavyLb].allSatisfy { ($0 ?? 0) > 0 }
    }
}

struct AppConfig: Codable {
    var rate: Double = 970
    var taxPerLb: Double = 4.5
    var rateUpdatedAt: String = DateStamp.today
    var goal: Double = 0
    var effects: Bool = true
    var haptics: Bool = true
    var sound: Bool = false
    var weightEstimates = WeightEstimates()
    /// User's usual total parcel-weight range; informational only, never a calculation floor.
    var usualShippingMinLb: Double = 1.0
    var usualShippingMaxLb: Double = 1.5

    enum CodingKeys: String, CodingKey { case rate, taxPerLb, rateUpdatedAt, goal, effects, haptics, sound, weightEstimates, usualShippingMinLb, usualShippingMaxLb }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rate = try c.decodeIfPresent(Double.self, forKey: .rate) ?? 970
        taxPerLb = try c.decodeIfPresent(Double.self, forKey: .taxPerLb) ?? 4.5
        rateUpdatedAt = try c.decodeIfPresent(String.self, forKey: .rateUpdatedAt) ?? DateStamp.today
        goal = try c.decodeIfPresent(Double.self, forKey: .goal) ?? 0
        effects = try c.decodeIfPresent(Bool.self, forKey: .effects) ?? true
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? false
        weightEstimates = try c.decodeIfPresent(WeightEstimates.self, forKey: .weightEstimates) ?? WeightEstimates()
        usualShippingMinLb = try c.decodeIfPresent(Double.self, forKey: .usualShippingMinLb) ?? 1.0
        usualShippingMaxLb = try c.decodeIfPresent(Double.self, forKey: .usualShippingMaxLb) ?? 1.5
    }
}

struct BusinessData: Codable {
    static let currentSchemaVersion = 4
    var schemaVersion = currentSchemaVersion
    var config = AppConfig()
    var purchases: [Purchase] = []
    var products: [Product] = []
    var orders: [BusinessOrder] = []
    var sales: [Sale] = []

    enum CodingKeys: String, CodingKey { case schemaVersion, config, purchases, products, orders, sales }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 2
        config = try c.decodeIfPresent(AppConfig.self, forKey: .config) ?? AppConfig()
        purchases = try c.decodeIfPresent([Purchase].self, forKey: .purchases) ?? []
        products = try c.decodeIfPresent([Product].self, forKey: .products) ?? []
        orders = try c.decodeIfPresent([BusinessOrder].self, forKey: .orders) ?? []
        sales = try c.decodeIfPresent([Sale].self, forKey: .sales) ?? []
        schemaVersion = max(schemaVersion, 2)
    }
}

struct PurchaseItem: Codable, Identifiable {
    var id = UUID().uuidString
    var name: String
    var price: Double
    var currency: String = "USD"
    var qty: Int = 1 // number of product packages/listed units
    var piecesPerUnit: Int = 1
    /// Observed local resale price per individual piece, in CUP.
    var marketPriceCUP: Double = 0
    var weightTier: WeightTier? = nil
    /// Optional exact per-piece estimate supplied by the user; takes precedence over the tier.
    var customWeightLbPerPiece: Double? = nil
    /// Optional per-piece shipping allocation override, in CUP.
    var manualShippingCUPPerPiece: Double? = nil

    enum CodingKeys: String, CodingKey { case id, name, price, currency, qty, piecesPerUnit, marketPriceCUP, weightTier, customWeightLbPerPiece, manualShippingCUPPerPiece }
    init(name: String, price: Double, currency: String, qty: Int, piecesPerUnit: Int = 1, marketPriceCUP: Double = 0, weightTier: WeightTier? = nil, customWeightLbPerPiece: Double? = nil, manualShippingCUPPerPiece: Double? = nil) {
        self.name = name; self.price = price; self.currency = currency; self.qty = qty
        self.piecesPerUnit = piecesPerUnit; self.marketPriceCUP = marketPriceCUP; self.weightTier = weightTier
        self.customWeightLbPerPiece = customWeightLbPerPiece; self.manualShippingCUPPerPiece = manualShippingCUPPerPiece
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Producto"
        price = try c.decodeIfPresent(Double.self, forKey: .price) ?? 0
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "USD"
        qty = try c.decodeIfPresent(Int.self, forKey: .qty) ?? 1
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
        marketPriceCUP = try c.decodeIfPresent(Double.self, forKey: .marketPriceCUP) ?? 0
        weightTier = try c.decodeIfPresent(WeightTier.self, forKey: .weightTier)
        customWeightLbPerPiece = try c.decodeIfPresent(Double.self, forKey: .customWeightLbPerPiece)
        manualShippingCUPPerPiece = try c.decodeIfPresent(Double.self, forKey: .manualShippingCUPPerPiece)
    }
}

struct Purchase: Codable, Identifiable {
    var id = UUID().uuidString
    var name: String
    var date: String = DateStamp.today
    var weightLb: Double? = nil
    var weightIsEstimate: Bool = false
    var status: String = "camino"
    var exchangeRate: Double
    var taxPerLb: Double
    var items: [PurchaseItem]
    var totalValueCUP: Double = 0
    var totalShippingCUP: Double = 0
    var totalCostCUP: Double = 0
    var legacySnapshot: Bool = false
    var shippingIsManual: Bool = false

    enum CodingKeys: String, CodingKey { case id, name, date, weightLb, weightIsEstimate, status, exchangeRate, taxPerLb, items, totalValueCUP, totalShippingCUP, totalCostCUP, legacySnapshot, shippingIsManual }
    init(name: String, weightLb: Double?, weightIsEstimate: Bool, exchangeRate: Double, taxPerLb: Double, items: [PurchaseItem], totalValueCUP: Double, totalShippingCUP: Double, totalCostCUP: Double, shippingIsManual: Bool = false) {
        self.name = name; self.weightLb = weightLb; self.weightIsEstimate = weightIsEstimate; self.exchangeRate = exchangeRate; self.taxPerLb = taxPerLb
        self.items = items; self.totalValueCUP = totalValueCUP; self.totalShippingCUP = totalShippingCUP; self.totalCostCUP = totalCostCUP
        self.shippingIsManual = shippingIsManual
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Compra"
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? DateStamp.today
        weightLb = try c.decodeIfPresent(Double.self, forKey: .weightLb)
        weightIsEstimate = try c.decodeIfPresent(Bool.self, forKey: .weightIsEstimate) ?? false
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "camino"
        exchangeRate = try c.decodeIfPresent(Double.self, forKey: .exchangeRate) ?? 970
        taxPerLb = try c.decodeIfPresent(Double.self, forKey: .taxPerLb) ?? 4.5
        items = try c.decodeIfPresent([PurchaseItem].self, forKey: .items) ?? []
        totalValueCUP = try c.decodeIfPresent(Double.self, forKey: .totalValueCUP) ?? 0
        totalShippingCUP = try c.decodeIfPresent(Double.self, forKey: .totalShippingCUP) ?? 0
        totalCostCUP = try c.decodeIfPresent(Double.self, forKey: .totalCostCUP) ?? 0
        let isLegacy = !(c.contains(.totalCostCUP)) && !items.isEmpty
        legacySnapshot = try c.decodeIfPresent(Bool.self, forKey: .legacySnapshot) ?? isLegacy
        shippingIsManual = try c.decodeIfPresent(Bool.self, forKey: .shippingIsManual) ?? false
    }
}

/// Inventory quantities, sales prices, and cost are stored per individual sellable piece.
/// piecesPerUnit is retained as package metadata only.
struct Product: Codable, Identifiable {
    var id = UUID().uuidString
    var name: String
    var category: String = "Otros"
    var costCUP: Double
    var marketPriceCUP: Double = 0
    var suggestedPriceCUP: Double = 0
    var marketPriceSource: String = "missing"
    var marketPriceUpdatedAt: String = ""
    /// Total sellable pieces received, not packages.
    var qty: Int
    /// Individual pieces sold.
    var sold: Int = 0
    var purchaseId: String? = nil
    var arrived: Bool = true
    var createdAt: String = DateStamp.today
    var weightTier: WeightTier? = nil
    var piecesPerUnit: Int = 1
    /// Archived products stay in the business history but are hidden from active inventory.
    var archived: Bool = false
    var customWeightLbPerPiece: Double? = nil

    enum CodingKeys: String, CodingKey { case id, name, category, costCUP, marketPriceCUP, suggestedPriceCUP, marketPriceSource, marketPriceUpdatedAt, qty, sold, purchaseId, arrived, createdAt, weightTier, piecesPerUnit, archived, customWeightLbPerPiece }
    init(name: String, category: String, costCUP: Double, marketPriceCUP: Double, suggestedPriceCUP: Double, qty: Int, arrived: Bool = true, purchaseId: String? = nil, weightTier: WeightTier? = nil, piecesPerUnit: Int = 1, customWeightLbPerPiece: Double? = nil) {
        self.name = name; self.category = category; self.costCUP = costCUP; self.marketPriceCUP = marketPriceCUP
        self.suggestedPriceCUP = suggestedPriceCUP; self.qty = qty; self.arrived = arrived; self.purchaseId = purchaseId; self.weightTier = weightTier; self.piecesPerUnit = piecesPerUnit
        self.customWeightLbPerPiece = customWeightLbPerPiece
        marketPriceSource = marketPriceCUP > 0 ? "manual" : "missing"
        marketPriceUpdatedAt = marketPriceCUP > 0 ? DateStamp.today : ""
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Producto"
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Otros"
        costCUP = try c.decodeIfPresent(Double.self, forKey: .costCUP) ?? 0
        marketPriceCUP = try c.decodeIfPresent(Double.self, forKey: .marketPriceCUP) ?? 0
        suggestedPriceCUP = try c.decodeIfPresent(Double.self, forKey: .suggestedPriceCUP) ?? marketPriceCUP
        marketPriceSource = try c.decodeIfPresent(String.self, forKey: .marketPriceSource) ?? "legacy"
        marketPriceUpdatedAt = try c.decodeIfPresent(String.self, forKey: .marketPriceUpdatedAt) ?? ""
        qty = try c.decodeIfPresent(Int.self, forKey: .qty) ?? 0
        sold = try c.decodeIfPresent(Int.self, forKey: .sold) ?? 0
        purchaseId = try c.decodeIfPresent(String.self, forKey: .purchaseId)
        arrived = try c.decodeIfPresent(Bool.self, forKey: .arrived) ?? true
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? DateStamp.today
        weightTier = try c.decodeIfPresent(WeightTier.self, forKey: .weightTier)
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        customWeightLbPerPiece = try c.decodeIfPresent(Double.self, forKey: .customWeightLbPerPiece)
    }
}

struct BusinessOrder: Codable, Identifiable {
    var id = UUID().uuidString
    var client: String
    var productId: String
    var productName: String
    /// Individual pieces reserved.
    var qty: Int
    /// Price per individual piece, in CUP.
    var price: Double
    var deposit: Double = 0
    var status: String = "pendiente"
    var date: String = DateStamp.today
    /// Snapshot for the package size used when this order was created.
    var piecesPerUnit: Int = 1

    enum CodingKeys: String, CodingKey { case id, client, productId, productName, qty, price, deposit, status, date, piecesPerUnit }
    init(client: String, productId: String, productName: String, qty: Int, price: Double, deposit: Double, piecesPerUnit: Int = 1) {
        self.client = client; self.productId = productId; self.productName = productName; self.qty = qty; self.price = price; self.deposit = deposit; self.piecesPerUnit = piecesPerUnit
        status = deposit >= price * Double(qty) ? "pagado" : "pendiente"
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        client = try c.decodeIfPresent(String.self, forKey: .client) ?? "Cliente"
        productId = try c.decodeIfPresent(String.self, forKey: .productId) ?? ""
        productName = try c.decodeIfPresent(String.self, forKey: .productName) ?? "Producto"
        qty = try c.decodeIfPresent(Int.self, forKey: .qty) ?? 1
        price = try c.decodeIfPresent(Double.self, forKey: .price) ?? 0
        deposit = try c.decodeIfPresent(Double.self, forKey: .deposit) ?? 0
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "pendiente"
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? DateStamp.today
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
    }
    var balance: Double { max(0, price * Double(qty) - deposit) }
}

struct Sale: Codable, Identifiable {
    var id = UUID().uuidString
    var date: String = DateStamp.today
    var productId: String
    var productName: String
    /// Individual pieces sold.
    var qty: Int
    /// Price per piece; revenue and profit remain totals for the whole sale.
    var unitPriceCUP: Double
    var revenue: Double
    var profit: Double
    var demo: Bool = false
    /// Snapshot of the package size at sale time; quantity is individual pieces.
    var piecesPerUnit: Int = 1

    enum CodingKeys: String, CodingKey { case id, date, productId, productName, qty, unitPriceCUP, revenue, profit, demo, piecesPerUnit }
    init(productId: String, productName: String, qty: Int, unitPriceCUP: Double, unitCostCUP: Double, piecesPerUnit: Int = 1) {
        self.productId = productId; self.productName = productName; self.qty = qty; self.unitPriceCUP = unitPriceCUP; self.piecesPerUnit = piecesPerUnit
        revenue = unitPriceCUP * Double(qty); profit = (unitPriceCUP - unitCostCUP) * Double(qty)
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? DateStamp.today
        productId = try c.decodeIfPresent(String.self, forKey: .productId) ?? ""
        productName = try c.decodeIfPresent(String.self, forKey: .productName) ?? "Producto"
        qty = try c.decodeIfPresent(Int.self, forKey: .qty) ?? 0
        unitPriceCUP = try c.decodeIfPresent(Double.self, forKey: .unitPriceCUP) ?? 0
        revenue = try c.decodeIfPresent(Double.self, forKey: .revenue) ?? 0
        profit = try c.decodeIfPresent(Double.self, forKey: .profit) ?? 0
        demo = try c.decodeIfPresent(Bool.self, forKey: .demo) ?? false
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
    }
}

enum DateStamp {
    static var today: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
}
