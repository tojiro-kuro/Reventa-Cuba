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
    @State private var usualMin = ""
    @State private var usualMax = ""
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var activeAlert: SettingsAlert?
    @State private var exportDocument = JSONDocument(data: Data())
    @State private var pendingImport: BusinessData?
    @State private var localMessage: String?
    @State private var localMessageIsSuccess = false
    @State private var localMessageID = UUID()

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
                            Button {
                                withAnimation(reduceMotion || !store.data.config.effects ? nil : .easeInOut(duration: 0.38)) {
                                    preferences.palette = option
                                }
                            } label: {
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
                            .buttonStyle(InteractiveButtonStyle(enabled: !reduceMotion && store.data.config.effects))
                            .foregroundColor(selected ? option.color : .secondary)
                            .accessibilityLabel("Paleta \(option.title)\(selected ? ", seleccionada" : "")")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Paletas de acento")
                    palettePreview
                        .padding(.top, 4)
                        .animation(reduceMotion || !store.data.config.effects ? nil : .easeInOut(duration: 0.38), value: preferences.palette)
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
                    Text("Transiciones breves en listas y métricas. Reducir movimiento de iOS siempre se respeta.")
                        .font(.footnote).foregroundColor(.secondary)
                    Toggle("Vibración al confirmar", isOn: Binding(
                        get: { store.data.config.haptics },
                        set: { enabled in _ = store.updateConfig { $0.haptics = enabled } }
                    ))
                    Text("Toque breve al guardar o completar acciones. Puedes apagarlo sin quitar animaciones ni sonidos.")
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
                Section("Pesos y rango habitual del paquete") {
                    Text("Las categorías son estimaciones editables por pieza, no una regla fija ni una medición. El peso del paquete completo se suma con la cantidad de piezas. También puedes elegir Personalizado por producto. El rango habitual solo genera una advertencia; nunca fuerza ni cambia el cálculo.").font(.footnote).foregroundColor(.secondary)
                    TextField("Ligero · lb por pieza", text: $light).keyboardType(.decimalPad)
                    TextField("Normal / mediano · lb por pieza", text: $normal).keyboardType(.decimalPad)
                    TextField("Pesado · lb por pieza", text: $heavy).keyboardType(.decimalPad)
                    TextField("Rango habitual mínimo del paquete · lb", text: $usualMin).keyboardType(.decimalPad)
                    TextField("Rango habitual máximo del paquete · lb", text: $usualMax).keyboardType(.decimalPad)
                    Button("Guardar estimaciones de peso") { AppMotion.perform(!reduceMotion && store.data.config.effects) { saveWeights() } }
                    if !store.data.config.weightEstimates.complete {
                        Text("Falta completar las tres categorías para usar el cálculo de flete por producto.").font(.caption).foregroundColor(.orange)
                    }
                }
                Section("Meta") {
                    TextField("Meta mensual de ganancia (CUP)", text: $goal).keyboardType(.decimalPad)
                    Button("Guardar meta") { saveGoal() }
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
                if let msg = localMessage, !localMessageIsSuccess {
                    Section {
                        Label(msg, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundColor(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                ErrorBanner()
            }
            .keyboardDismissToolbar()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let message = localMessage, localMessageIsSuccess {
                    AppStatusNotice(message: message, symbol: "checkmark.circle.fill")
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion || !store.data.config.effects ? nil : AppMotion.subtle, value: localMessage)
            .navigationTitle("Ajustes")
            .onAppear(perform: fillFields)
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json,
                          defaultFilename: "respaldo-mercora-\(DateStamp.today).json") { result in
                switch result {
                case .success(_):
                    showLocalMessage("Respaldo exportado correctamente.", success: true)
                case .failure(let error):
                    showLocalMessage("No se pudo exportar el respaldo: \(error.localizedDescription)")
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                importSelectedFile(result)
            }
            .alert(item: $activeAlert) { kind in
                switch kind {
                case .reset:
                    return Alert(title: Text("Restablecer este teléfono"),
                                 message: Text("Se borrarán los registros locales. Exporta un respaldo antes si quieres conservarlos."),
                                 primaryButton: .destructive(Text("Borrar datos")) {
                                     if store.importBackup(BusinessData()) {
                                         fillFields()
                                         showLocalMessage("Datos de este iPhone restablecidos.", success: true)
                                     }
                                 },
                                 secondaryButton: .cancel(Text("Volver")))
                case .importBackup:
                    return Alert(title: Text("Reemplazar datos locales"),
                                 message: Text("El respaldo reemplazará compras, inventario, pedidos, ventas y ajustes de este iPhone."),
                                 primaryButton: .destructive(Text("Importar respaldo")) {
                                     if let incoming = pendingImport, store.importBackup(incoming) {
                                         fillFields()
                                         showLocalMessage("Respaldo importado correctamente.", success: true)
                                     }
                                     pendingImport = nil
                                 },
                                 secondaryButton: .cancel(Text("Cancelar")) { pendingImport = nil })
                }
            }
        }.navigationViewStyle(.stack)
    }

    private var palettePreview: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Mercora")
                    .font(.headline.weight(.semibold))
                Text("Vista previa de tu color de acento")
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "sparkle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(preferences.palette.color)
                .frame(width: 42, height: 42)
                .background(preferences.palette.color.opacity(0.13), in: Circle())
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color(.secondarySystemBackground))
                .overlay {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(LinearGradient(colors: [preferences.palette.color.opacity(0.16), .clear, preferences.palette.color.opacity(0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
        }
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(preferences.palette.color.opacity(0.28), lineWidth: 0.9))
        .accessibilityElement(children: .combine)
    }

    private func fillFields() {
        rate = UIFormat.number(store.data.config.rate)
        tax = UIFormat.number(store.data.config.taxPerLb)
        goal = UIFormat.number(store.data.config.goal)
        light = store.data.config.weightEstimates.lightLb.map { UIFormat.number($0, digits: 4) } ?? ""
        normal = store.data.config.weightEstimates.normalLb.map { UIFormat.number($0, digits: 4) } ?? ""
        heavy = store.data.config.weightEstimates.heavyLb.map { UIFormat.number($0, digits: 4) } ?? ""
        usualMin = UIFormat.number(store.data.config.usualShippingMinLb, digits: 2)
        usualMax = UIFormat.number(store.data.config.usualShippingMaxLb, digits: 2)
    }
    private func saveMainSettings() {
        guard let r = UIFormat.parse(rate), r.isFinite, r > 0,
              let t = UIFormat.parse(tax), t.isFinite, t >= 0 else {
            showLocalMessage("La tasa debe ser mayor que cero y la tarifa no puede ser negativa.")
            return
        }
        let saved = store.updateConfig { config in config.rate = r; config.taxPerLb = t; config.rateUpdatedAt = DateStamp.today }
        showSaveResult(saved, successMessage: "Tasa y tarifa guardadas.")
    }
    private func saveWeights() {
        guard let enteredLight = UIFormat.parse(light), enteredLight.isFinite, enteredLight > 0,
              let enteredNormal = UIFormat.parse(normal), enteredNormal.isFinite, enteredNormal > 0,
              let enteredHeavy = UIFormat.parse(heavy), enteredHeavy.isFinite, enteredHeavy > 0 else {
            showLocalMessage("Ingresa pesos mayores que cero para ligero, normal y pesado.")
            return
        }
        guard enteredLight < enteredNormal, enteredNormal < enteredHeavy else {
            showLocalMessage("Ordena las estimaciones de menor a mayor: ligero < normal < pesado.")
            return
        }
        guard let enteredMin = UIFormat.parse(usualMin), enteredMin.isFinite, enteredMin > 0,
              let enteredMax = UIFormat.parse(usualMax), enteredMax.isFinite, enteredMax >= enteredMin else {
            showLocalMessage("El rango habitual debe ser válido y el máximo no puede ser menor que el mínimo.")
            return
        }
        let saved = store.updateConfig { config in
            config.weightEstimates.lightLb = enteredLight
            config.weightEstimates.normalLb = enteredNormal
            config.weightEstimates.heavyLb = enteredHeavy
            config.usualShippingMinLb = enteredMin
            config.usualShippingMaxLb = enteredMax
        }
        showSaveResult(saved, successMessage: "Pesos y rango habitual guardados.")
    }
    private func saveGoal() {
        guard let value = UIFormat.parse(goal), value.isFinite, value >= 0 else {
            showLocalMessage("La meta debe ser un número igual o mayor que cero.")
            return
        }
        let saved = store.updateConfig { $0.goal = value }
        showSaveResult(saved, successMessage: "Meta mensual guardada.")
    }
    private func showSaveResult(_ saved: Bool, successMessage: String) {
        guard saved else {
            localMessageID = UUID()
            localMessage = nil
            localMessageIsSuccess = false
            return
        }
        showLocalMessage(successMessage, success: true)
        AppFeedback.confirm(hapticsEnabled: store.data.config.haptics,
                            soundEnabled: store.data.config.sound)
    }
    private func showLocalMessage(_ message: String, success: Bool = false) {
        let messageID = UUID()
        localMessageID = messageID
        localMessage = message
        localMessageIsSuccess = success
        guard success else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            guard localMessageID == messageID else { return }
            localMessage = nil
            localMessageIsSuccess = false
        }
    }
    private func prepareExport() {
        do {
            exportDocument = JSONDocument(data: try store.exportBackup())
            localMessageID = UUID()
            localMessage = nil
            localMessageIsSuccess = false
            showExporter = true
        } catch { showLocalMessage("No se pudo preparar el respaldo: \(error.localizedDescription)") }
    }
    private func importSelectedFile(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let incoming = try store.validatedData(from: Data(contentsOf: url))
            pendingImport = incoming
            activeAlert = .importBackup
        } catch { showLocalMessage("El respaldo no se pudo validar: \(error.localizedDescription)") }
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
