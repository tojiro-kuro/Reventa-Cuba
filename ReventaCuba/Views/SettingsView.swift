import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    private enum SettingsAlert: Int, Identifiable { case reset, importBackup; var id: Int { rawValue } }
    @EnvironmentObject var store: BusinessStore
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
                    Button("Guardar tasa y tarifa") { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveMainSettings() } }
                }
                Section("Pesos estimados por unidad") {
                    Text("Estos valores los defines tú. Son estimaciones, no pesos comprobados. Una vez configurados, la cantidad multiplica el peso de una unidad.").font(.footnote).foregroundColor(.secondary)
                    TextField("Ligero · libras por unidad", text: $light).keyboardType(.decimalPad)
                    TextField("Normal · libras por unidad", text: $normal).keyboardType(.decimalPad)
                    TextField("Pesado · libras por unidad", text: $heavy).keyboardType(.decimalPad)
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
                    Text("Reventa Cuba · App nativa para iPhone · Funciona sin conexión.").font(.footnote)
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
        light = store.data.config.weightEstimates.lightLb.map { UIFormat.number($0) } ?? ""
        normal = store.data.config.weightEstimates.normalLb.map { UIFormat.number($0) } ?? ""
        heavy = store.data.config.weightEstimates.heavyLb.map { UIFormat.number($0) } ?? ""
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
        guard let l = UIFormat.parse(light), l.isFinite, l > 0,
              let n = UIFormat.parse(normal), n.isFinite, n > 0,
              let h = UIFormat.parse(heavy), h.isFinite, h > 0,
              l < n, n < h else {
            localMessage = "Ingresa tres pesos mayores que cero y en orden: ligero < normal < pesado."
            return
        }
        _ = store.updateConfig { config in
            config.weightEstimates.lightLb = l; config.weightEstimates.normalLb = n; config.weightEstimates.heavyLb = h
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
