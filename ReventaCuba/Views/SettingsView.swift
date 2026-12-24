import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    private enum SettingsAlert: Int, Identifiable { case reset, importBackup; var id: Int { rawValue } }
    @EnvironmentObject var store: BusinessStore
    @EnvironmentObject private var preferences: UserInterfacePreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rate = ""
    @State private var tax = ""
    @State private var goal = ""
    @State private var light = ""
    @State private var normal = ""
    @State private var heavy = ""
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var activeAlert: SettingsAlert?
    @State private var exportDocument = JSONDocument(data: Data())
    @State private var pendingImport: BusinessData?
    @State private var localMessage: String?

    var body: some View {
        NavigationView {
            Form {
                if store.protectedLoadFailure {
                    Section { Label("Los datos locales no se pudieron leer. No se sobrescribirán; importa un respaldo válido.", systemImage: "exclamationmark.triangle.fill").foregroundColor(.orange) }
                }
                Section("Modo y apariencia") {
                    Picker("Modo de uso", selection: $preferences.mode) {
                        ForEach(UsageMode.allCases) { option in Text(option.title).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    Text(preferences.mode == .simple
                         ? "El simulador prioriza costo, equilibrio y resultado por pieza y lote. Puedes ampliar el detalle cuando quieras."
                         : "El simulador añade el desglose de peso, producto, flete y tasa de cambio.")
                        .font(.footnote).foregroundColor(.secondary)
                    Picker("Apariencia", selection: $preferences.appearance) {
                        ForEach(AppAppearance.allCases) { option in Text(option.title).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    HStack(spacing: 5) {
                        ForEach(AccentPalette.allCases) { option in
                            let selected = preferences.palette == option
                            Button { preferences.palette = option } label: {
                                VStack(spacing: 5) {
                                    Circle().fill(option.color).frame(width: 16, height: 16)
                                    Text(option.shortTitle).font(.caption2.weight(selected ? .semibold : .regular))
                                        .lineLimit(1).minimumScaleFactor(0.78)
                                }
                                .frame(maxWidth: .infinity).frame(minHeight: 48)
                                .background(selected ? option.color.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(selected ? option.color : Color.primary.opacity(0.08), lineWidth: selected ? 1.2 : 0.7))
                                .contentShape(RoundedRectangle(cornerRadius: 9))
                            }
                            .buttonStyle(.plain)
                            .foregroundColor(selected ? option.color : .secondary)
                            .accessibilityLabel("Paleta \\(option.title)\\(selected ? ", seleccionada" : "")")
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Paletas de acento")
                }
                Section("Interfaz") {
                    Toggle("Animaciones sutiles", isOn: Binding(
                        get: { store.data.config.effects },
                        set: { enabled in
                            AppMotion.perform(!reduceMotion && enabled) {
                                _ = store.updateConfig { $0.effects = enabled }
                            }
                        }
                    ))
                    Text("Suaviza cambios en listas y métricas. También activa una vibración ligera al confirmar; iOS puede limitar animaciones con Reducir movimiento.")
                        .font(.footnote).foregroundColor(.secondary)
                    Toggle("Sonido de confirmación", isOn: Binding(
                        get: { store.data.config.sound },
                        set: { enabled in _ = store.updateConfig { $0.sound = enabled } }
                    ))
                    Text("Tono corto y discreto al guardar o completar una acción. Está apagado de forma predeterminada.")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Moneda y envío") {
                    TextField("Tasa: CUP por 1 USD", text: $rate).keyboardType(.decimalPad)
                    Text("Guardada: \(store.data.config.rateUpdatedAt)").font(.caption).foregroundColor(.secondary)
                    TextField("Tarifa de envío por libra (USD/lb)", text: $tax).keyboardType(.decimalPad)
                    Text("Usa la tarifa real de tu agencia en USD/lb. El cálculo es peso × tarifa × tasa CUP/USD. Si no la cambiaste, 4.5 es solo el valor inicial editable, no una tarifa verificada.").font(.footnote).foregroundColor(.secondary)
                    Button("Guardar tasa y tarifa") { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveMainSettings() } }
                }
                Section("Peso estimado por pieza (lb)") {
                    Text("Valores iniciales editables por pieza: Ligero 0.003 lb, Normal/mediano 0.010 lb y Pesado 0.030 lb. Son referencias orientativas, no pesos medidos. Elige ligero para una pieza pequeña, normal para una pieza intermedia y pesado para una pieza más grande o densa. En un set de 10 pinzas pequeñas, por ejemplo, clasifica una pinza y escribe 10 en piezas por paquete.").font(.footnote).foregroundColor(.secondary)
                    TextField("Ligero · lb por pieza", text: $light).keyboardType(.decimalPad)
                    TextField("Normal / mediano · lb por pieza", text: $normal).keyboardType(.decimalPad)
                    TextField("Pesado · lb por pieza", text: $heavy).keyboardType(.decimalPad)
                    Button("Guardar estimaciones de peso") { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveWeights() } }
                    if !store.data.config.weightEstimates.complete {
                        Text("Falta completar las tres categorías para usar el cálculo de flete por producto.").font(.caption).foregroundColor(.orange)
                    }
                }
                Section("Meta") {
                    TextField("Meta mensual de ganancia (CUP)", text: $goal).keyboardType(.decimalPad)
                    Button("Guardar meta") {
                        AppMotion.perform(!reduceMotion && store.data.config.effects) {
                            guard let value = UIFormat.parse(goal), value.isFinite, value >= 0 else {
                                localMessage = "La meta debe ser un número igual o mayor que cero."
                                return
                            }
                            _ = store.updateConfig { $0.goal = value }
                        }
                    }
                }
                Section("Respaldos entre teléfonos") {
                    Text("Los datos se guardan en este iPhone. No hay sincronización automática. Exporta el JSON y luego impórtalo en el otro teléfono.").font(.footnote).foregroundColor(.secondary)
                    Button { prepareExport() } label: { Label("Exportar respaldo JSON", systemImage: "square.and.arrow.up") }.disabled(store.protectedLoadFailure)
                    Button { showImporter = true } label: { Label("Importar respaldo JSON", systemImage: "square.and.arrow.down") }
                    Text("Último guardado local: \(store.lastSaved.isEmpty ? "Aún no hay registro" : store.lastSaved)").font(.caption).foregroundColor(.secondary)
                }
                Section("Acerca de") {
                    Text("Mercora · App nativa para iPhone · Funciona sin conexión.").font(.footnote)
                    Text("Precios locales son observaciones manuales. El precio sugerido es orientativo y nunca se presenta como precio de mercado.").font(.footnote).foregroundColor(.secondary)
                }
                Section {
                    Button("Restablecer datos de este iPhone", role: .destructive) { activeAlert = .reset }
                }
                if let msg = localMessage { Section { Text(msg).foregroundColor(.orange) } }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .navigationTitle("Ajustes")
            .onAppear(perform: fillFields)
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json,
                          defaultFilename: "respaldo-reventa-\(DateStamp.today).json") { result in
                if case .failure(let error) = result { localMessage = "No se pudo exportar el respaldo: \(error.localizedDescription)" }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                importSelectedFile(result)
            }
            .alert(item: $activeAlert) { kind in
                switch kind {
                case .reset:
                    return Alert(title: Text("Restablecer este teléfono"),
                                 message: Text("Se borrarán los registros locales. Exporta un respaldo antes si quieres conservarlos."),
                                 primaryButton: .destructive(Text("Borrar datos")) { _ = store.importBackup(BusinessData()); fillFields() },
                                 secondaryButton: .cancel(Text("Volver")))
                case .importBackup:
                    return Alert(title: Text("Reemplazar datos locales"),
                                 message: Text("El respaldo reemplazará compras, inventario, pedidos, ventas y ajustes de este iPhone."),
                                 primaryButton: .destructive(Text("Importar respaldo")) {
                                     if let incoming = pendingImport { _ = store.importBackup(incoming); fillFields() }
                                     pendingImport = nil
                                 },
                                 secondaryButton: .cancel(Text("Cancelar")) { pendingImport = nil })
                }
            }
        }.navigationViewStyle(.stack)
    }

    private func fillFields() {
        rate = UIFormat.number(store.data.config.rate)
        tax = UIFormat.number(store.data.config.taxPerLb)
        goal = UIFormat.number(store.data.config.goal)
        light = store.data.config.weightEstimates.lightLb.map { UIFormat.number($0, digits: 4) } ?? ""
        normal = store.data.config.weightEstimates.normalLb.map { UIFormat.number($0, digits: 4) } ?? ""
        heavy = store.data.config.weightEstimates.heavyLb.map { UIFormat.number($0, digits: 4) } ?? ""
    }
    private func saveMainSettings() {
        guard let r = UIFormat.parse(rate), r.isFinite, r > 0,
              let t = UIFormat.parse(tax), t.isFinite, t >= 0 else {
            localMessage = "La tasa debe ser mayor que cero y la tarifa no puede ser negativa."
            return
        }
        _ = store.updateConfig { config in config.rate = r; config.taxPerLb = t; config.rateUpdatedAt = DateStamp.today }
        localMessage = nil
    }
    private func saveWeights() {
        guard let enteredLight = UIFormat.parse(light), enteredLight.isFinite, enteredLight > 0,
              let enteredNormal = UIFormat.parse(normal), enteredNormal.isFinite, enteredNormal > 0,
              let enteredHeavy = UIFormat.parse(heavy), enteredHeavy.isFinite, enteredHeavy > 0 else {
            localMessage = "Ingresa pesos mayores que cero para ligero, normal y pesado."
            return
        }
        guard enteredLight < enteredNormal, enteredNormal < enteredHeavy else {
            localMessage = "Ordena las estimaciones de menor a mayor: ligero < normal < pesado."
            return
        }
        _ = store.updateConfig { config in
            config.weightEstimates.lightLb = enteredLight
            config.weightEstimates.normalLb = enteredNormal
            config.weightEstimates.heavyLb = enteredHeavy
        }
        localMessage = nil
    }
    private func prepareExport() {
        do { exportDocument = JSONDocument(data: try store.exportBackup()); showExporter = true }
        catch { localMessage = "No se pudo preparar el respaldo: \(error.localizedDescription)" }
    }
    private func importSelectedFile(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let incoming = try store.validatedData(from: Data(contentsOf: url))
            pendingImport = incoming
            activeAlert = .importBackup
        } catch { localMessage = "El respaldo no se pudo validar: \(error.localizedDescription)" }
    }
}

struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
