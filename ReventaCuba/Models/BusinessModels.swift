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
    static let currentSchemaVersion = 6
    var schemaVersion = currentSchemaVersion
    var config = AppConfig()
    var purchases: [Purchase] = []
    var products: [Product] = []
    var orders: [BusinessOrder] = []
    var sales: [Sale] = []
    var expenses: [BusinessExpense] = []
    var inventoryAdjustments: [InventoryAdjustment] = []
    var inventoryBaselines: [InventoryBaseline] = []
    var inventoryMovements: [InventoryMovement] = []

    enum CodingKeys: String, CodingKey { case schemaVersion, config, purchases, products, orders, sales, expenses, inventoryAdjustments, inventoryBaselines, inventoryMovements }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 2
        config = try c.decodeIfPresent(AppConfig.self, forKey: .config) ?? AppConfig()
        purchases = try c.decodeIfPresent([Purchase].self, forKey: .purchases) ?? []
        products = try c.decodeIfPresent([Product].self, forKey: .products) ?? []
        orders = try c.decodeIfPresent([BusinessOrder].self, forKey: .orders) ?? []
        sales = try c.decodeIfPresent([Sale].self, forKey: .sales) ?? []
        expenses = try c.decodeIfPresent([BusinessExpense].self, forKey: .expenses) ?? []
        inventoryAdjustments = try c.decodeIfPresent([InventoryAdjustment].self, forKey: .inventoryAdjustments) ?? []
        inventoryBaselines = try c.decodeIfPresent([InventoryBaseline].self, forKey: .inventoryBaselines) ?? []
        inventoryMovements = try c.decodeIfPresent([InventoryMovement].self, forKey: .inventoryMovements) ?? []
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
    /// Immutable cost-allocation snapshots for a completed purchase; nil on legacy drafts/backups.
    var allocatedMerchandiseCUP: Double? = nil
    var allocatedShippingCUP: Double? = nil
    var allocatedAdditionalCostsCUP: Double? = nil
    var landedCostCUP: Double? = nil
    var landedCostPerPurchaseUnitCUP: Double? = nil

    enum CodingKeys: String, CodingKey { case id, name, price, currency, qty, piecesPerUnit, marketPriceCUP, weightTier, customWeightLbPerPiece, manualShippingCUPPerPiece, allocatedMerchandiseCUP, allocatedShippingCUP, allocatedAdditionalCostsCUP, landedCostCUP, landedCostPerPurchaseUnitCUP }
    init(name: String, price: Double, currency: String, qty: Int, piecesPerUnit: Int = 1, marketPriceCUP: Double = 0, weightTier: WeightTier? = nil, customWeightLbPerPiece: Double? = nil, manualShippingCUPPerPiece: Double? = nil, allocatedMerchandiseCUP: Double? = nil, allocatedShippingCUP: Double? = nil, allocatedAdditionalCostsCUP: Double? = nil, landedCostCUP: Double? = nil, landedCostPerPurchaseUnitCUP: Double? = nil) {
        self.name = name; self.price = price; self.currency = currency; self.qty = qty
        self.piecesPerUnit = piecesPerUnit; self.marketPriceCUP = marketPriceCUP; self.weightTier = weightTier
        self.customWeightLbPerPiece = customWeightLbPerPiece; self.manualShippingCUPPerPiece = manualShippingCUPPerPiece
        self.allocatedMerchandiseCUP = allocatedMerchandiseCUP; self.allocatedShippingCUP = allocatedShippingCUP
        self.allocatedAdditionalCostsCUP = allocatedAdditionalCostsCUP; self.landedCostCUP = landedCostCUP
        self.landedCostPerPurchaseUnitCUP = landedCostPerPurchaseUnitCUP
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
        allocatedMerchandiseCUP = try c.decodeIfPresent(Double.self, forKey: .allocatedMerchandiseCUP)
        allocatedShippingCUP = try c.decodeIfPresent(Double.self, forKey: .allocatedShippingCUP)
        allocatedAdditionalCostsCUP = try c.decodeIfPresent(Double.self, forKey: .allocatedAdditionalCostsCUP)
        landedCostCUP = try c.decodeIfPresent(Double.self, forKey: .landedCostCUP)
        landedCostPerPurchaseUnitCUP = try c.decodeIfPresent(Double.self, forKey: .landedCostPerPurchaseUnitCUP)
    }
}

struct PurchaseCostAllocation: Codable, Identifiable {
    var id = UUID().uuidString
    var purchaseItemID: String
    var productName: String
    var amountCUP: Double
}

struct PurchaseExpenseItem: Codable, Identifiable {
    var id = UUID().uuidString
    var category: ExpenseCategory
    var amountCUP: Double
    var note: String = ""
    var allocations: [PurchaseCostAllocation] = []

    enum CodingKeys: String, CodingKey { case id, category, amountCUP, note, allocations }
    init(id: String = UUID().uuidString, category: ExpenseCategory, amountCUP: Double, note: String = "", allocations: [PurchaseCostAllocation] = []) {
        self.id = id; self.category = category; self.amountCUP = amountCUP; self.note = note; self.allocations = allocations
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        category = try c.decode(ExpenseCategory.self, forKey: .category)
        amountCUP = try c.decodeIfPresent(Double.self, forKey: .amountCUP) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        allocations = try c.decodeIfPresent([PurchaseCostAllocation].self, forKey: .allocations) ?? []
    }
}

struct Purchase: Codable, Identifiable {
    var id = UUID().uuidString
    var name: String
    var date: String = DateStamp.today
    var weightLb: Double? = nil
    var weightIsEstimate: Bool = false
    var status: String = "camino"
    var receivedDate: String? = nil
    var exchangeRate: Double
    var taxPerLb: Double
    var items: [PurchaseItem]
    var totalValueCUP: Double = 0
    var totalShippingCUP: Double = 0
    /// Additional purchase-level costs, allocated across lines by merchandise value.
    var additionalCostsCUP: Double = 0
    var ancillaryExpenses: [PurchaseExpenseItem] = []
    var totalCostCUP: Double = 0
    var legacySnapshot: Bool = false
    var shippingIsManual: Bool = false

    enum CodingKeys: String, CodingKey { case id, name, date, weightLb, weightIsEstimate, status, receivedDate, exchangeRate, taxPerLb, items, totalValueCUP, totalShippingCUP, additionalCostsCUP, ancillaryExpenses, totalCostCUP, legacySnapshot, shippingIsManual }
    init(name: String, weightLb: Double?, weightIsEstimate: Bool, exchangeRate: Double, taxPerLb: Double, items: [PurchaseItem], totalValueCUP: Double, totalShippingCUP: Double, additionalCostsCUP: Double = 0, ancillaryExpenses: [PurchaseExpenseItem] = [], totalCostCUP: Double, shippingIsManual: Bool = false) {
        self.name = name; self.weightLb = weightLb; self.weightIsEstimate = weightIsEstimate; self.exchangeRate = exchangeRate; self.taxPerLb = taxPerLb
        self.items = items; self.totalValueCUP = totalValueCUP; self.totalShippingCUP = totalShippingCUP
        self.additionalCostsCUP = additionalCostsCUP; self.ancillaryExpenses = ancillaryExpenses; self.totalCostCUP = totalCostCUP
        self.shippingIsManual = shippingIsManual
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Compra"
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? "Fecha no registrada"
        weightLb = try c.decodeIfPresent(Double.self, forKey: .weightLb)
        weightIsEstimate = try c.decodeIfPresent(Bool.self, forKey: .weightIsEstimate) ?? false
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "camino"
        receivedDate = try c.decodeIfPresent(String.self, forKey: .receivedDate)
        exchangeRate = try c.decodeIfPresent(Double.self, forKey: .exchangeRate) ?? 970
        taxPerLb = try c.decodeIfPresent(Double.self, forKey: .taxPerLb) ?? 4.5
        items = try c.decodeIfPresent([PurchaseItem].self, forKey: .items) ?? []
        totalValueCUP = try c.decodeIfPresent(Double.self, forKey: .totalValueCUP) ?? 0
        totalShippingCUP = try c.decodeIfPresent(Double.self, forKey: .totalShippingCUP) ?? 0
        additionalCostsCUP = try c.decodeIfPresent(Double.self, forKey: .additionalCostsCUP) ?? 0
        ancillaryExpenses = try c.decodeIfPresent([PurchaseExpenseItem].self, forKey: .ancillaryExpenses) ?? []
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

enum ExpenseCategory: String, CaseIterable, Identifiable, Codable, Equatable {
    case transport = "Transporte"
    case packaging = "Empaque"
    case commissions = "Comisiones"
    case services = "Servicios"
    case rent = "Alquiler"
    case other = "Otro"
    var id: String { rawValue }
}

struct BusinessExpense: Codable, Identifiable {
    var id = UUID().uuidString
    var date: String = DateStamp.today
    var category: ExpenseCategory
    var amountCUP: Double
    var note: String = ""
    /// Set on immutable reversing entries; the original expense is never edited or deleted.
    var reversalOfID: String? = nil
    var signedAmountCUP: Double { reversalOfID == nil ? amountCUP : -amountCUP }
}

struct InventoryAdjustment: Codable, Identifiable {
    var id = UUID().uuidString
    var date: String = DateStamp.today
    var productID: String
    var productName: String
    /// Signed change to total individual pieces in inventory.
    var quantityDelta: Int
    var reason: String
    var unitCostCUP: Double
}

struct InventoryBaseline: Codable, Identifiable {
    var id = UUID().uuidString
    var productID: String
    var productName: String
    /// Physical on-hand pieces at tracking start; reservations are subtracted separately.
    var quantityOnHand: Int
    var unitCostCUP: Double
    var date: String
    var capturedAt: Double
}

struct InventoryMovement: Codable, Identifiable {
    var id = UUID().uuidString
    var productID: String
    var productName: String
    /// Signed physical stock change; sales and deliveries are negative.
    var quantityDelta: Int
    var date: String
    var timestamp: Double
    var reason: String
    var unitCostCUP: Double
    /// A cost edit changes the valuation of pieces already on hand without changing quantity.
    var valuationAdjustmentCUP: Double = 0
    var referenceID: String? = nil

    enum CodingKeys: String, CodingKey { case id, productID, productName, quantityDelta, date, timestamp, reason, unitCostCUP, valuationAdjustmentCUP, referenceID }
    init(id: String = UUID().uuidString, productID: String, productName: String, quantityDelta: Int,
         date: String, timestamp: Double, reason: String, unitCostCUP: Double,
         valuationAdjustmentCUP: Double = 0, referenceID: String? = nil) {
        self.id = id; self.productID = productID; self.productName = productName; self.quantityDelta = quantityDelta
        self.date = date; self.timestamp = timestamp; self.reason = reason; self.unitCostCUP = unitCostCUP
        self.valuationAdjustmentCUP = valuationAdjustmentCUP; self.referenceID = referenceID
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        productID = try c.decodeIfPresent(String.self, forKey: .productID) ?? ""
        productName = try c.decodeIfPresent(String.self, forKey: .productName) ?? "Producto"
        quantityDelta = try c.decodeIfPresent(Int.self, forKey: .quantityDelta) ?? 0
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? "Fecha no registrada"
        timestamp = try c.decodeIfPresent(Double.self, forKey: .timestamp) ?? 0
        reason = try c.decodeIfPresent(String.self, forKey: .reason) ?? ""
        unitCostCUP = try c.decodeIfPresent(Double.self, forKey: .unitCostCUP) ?? 0
        valuationAdjustmentCUP = try c.decodeIfPresent(Double.self, forKey: .valuationAdjustmentCUP) ?? 0
        referenceID = try c.decodeIfPresent(String.self, forKey: .referenceID)
    }
}

enum OrderPaymentKind: String, Codable { case payment, refund }

struct OrderPayment: Codable, Identifiable {
    var id = UUID().uuidString
    var date: String = DateStamp.today
    var amountCUP: Double
    var method: String = "Efectivo"
    var note: String = ""
    var kind: OrderPaymentKind = .payment
    var signedAmountCUP: Double { kind == .refund ? -amountCUP : amountCUP }

    enum CodingKeys: String, CodingKey { case id, date, amountCUP, method, note, kind }
    init(id: String = UUID().uuidString, date: String = DateStamp.today, amountCUP: Double, method: String = "Efectivo", note: String = "", kind: OrderPaymentKind = .payment) {
        self.id = id; self.date = date; self.amountCUP = amountCUP; self.method = method; self.note = note; self.kind = kind
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? "Fecha no registrada"
        amountCUP = try c.decodeIfPresent(Double.self, forKey: .amountCUP) ?? 0
        method = try c.decodeIfPresent(String.self, forKey: .method) ?? "No especificado"
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        kind = try c.decodeIfPresent(OrderPaymentKind.self, forKey: .kind) ?? .payment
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
    var deliveredDate: String? = nil
    var cancelledDate: String? = nil
    /// Snapshot for the package size used when this order was created.
    var piecesPerUnit: Int = 1
    /// Append-only payment events; deposit remains the compatible aggregate total.
    var payments: [OrderPayment] = []

    enum CodingKeys: String, CodingKey { case id, client, productId, productName, qty, price, deposit, status, date, deliveredDate, cancelledDate, piecesPerUnit, payments }
    init(client: String, productId: String, productName: String, qty: Int, price: Double, deposit: Double, piecesPerUnit: Int = 1) {
        self.client = client; self.productId = productId; self.productName = productName; self.qty = qty; self.price = price; self.deposit = deposit; self.piecesPerUnit = piecesPerUnit
        payments = deposit > 0 ? [OrderPayment(amountCUP: deposit, method: "No especificado", note: "Anticipo al crear el pedido")] : []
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
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? "Fecha no registrada"
        deliveredDate = try c.decodeIfPresent(String.self, forKey: .deliveredDate)
        cancelledDate = try c.decodeIfPresent(String.self, forKey: .cancelledDate)
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
        if let savedPayments = try c.decodeIfPresent([OrderPayment].self, forKey: .payments) {
            payments = savedPayments
        } else if deposit > 0 {
            // Preserve legacy aggregate deposits without claiming a known payment method.
            payments = [OrderPayment(date: "Fecha no registrada", amountCUP: deposit, method: "Histórico", note: "Importe inicial del respaldo; fecha exacta no disponible")]
        } else {
            payments = []
        }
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
    /// Gross profit after acquisition cost; retained unchanged for historical compatibility.
    var profit: Double
    /// Direct selling costs for this sale (for example delivery), in CUP.
    var directCostsCUP: Double = 0
    var demo: Bool = false
    /// Snapshot of the package size at sale time; quantity is individual pieces.
    var piecesPerUnit: Int = 1

    enum CodingKeys: String, CodingKey { case id, date, productId, productName, qty, unitPriceCUP, revenue, profit, directCostsCUP, demo, piecesPerUnit }
    init(productId: String, productName: String, qty: Int, unitPriceCUP: Double, unitCostCUP: Double, directCostsCUP: Double = 0, piecesPerUnit: Int = 1) {
        self.productId = productId; self.productName = productName; self.qty = qty; self.unitPriceCUP = unitPriceCUP; self.piecesPerUnit = piecesPerUnit
        revenue = unitPriceCUP * Double(qty); profit = (unitPriceCUP - unitCostCUP) * Double(qty)
        self.directCostsCUP = directCostsCUP
    }
    var netProfit: Double { profit - directCostsCUP }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? "Fecha no registrada"
        productId = try c.decodeIfPresent(String.self, forKey: .productId) ?? ""
        productName = try c.decodeIfPresent(String.self, forKey: .productName) ?? "Producto"
        qty = try c.decodeIfPresent(Int.self, forKey: .qty) ?? 0
        unitPriceCUP = try c.decodeIfPresent(Double.self, forKey: .unitPriceCUP) ?? 0
        revenue = try c.decodeIfPresent(Double.self, forKey: .revenue) ?? 0
        profit = try c.decodeIfPresent(Double.self, forKey: .profit) ?? 0
        directCostsCUP = try c.decodeIfPresent(Double.self, forKey: .directCostsCUP) ?? 0
        demo = try c.decodeIfPresent(Bool.self, forKey: .demo) ?? false
        piecesPerUnit = try c.decodeIfPresent(Int.self, forKey: .piecesPerUnit) ?? 1
    }
}

enum DateStamp {
    private static func formatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
    static var today: String { string(from: Date()) }
    static func string(from date: Date) -> String { formatter().string(from: date) }
    static func date(from value: String) -> Date? {
        guard value.count == 10 else { return nil }
        return formatter().date(from: value)
    }
    static func monthEnd(_ month: String) -> String? {
        guard month.range(of: "^\\d{4}-(0[1-9]|1[0-2])$", options: .regularExpression) != nil,
              let start = formatter().date(from: month + "-01"),
              let nextMonth = Calendar(identifier: .gregorian).date(byAdding: .month, value: 1, to: start),
              let end = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: nextMonth) else { return nil }
        return string(from: end)
    }
}
