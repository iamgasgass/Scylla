import SwiftUI

/// Schermata del JIT: verdetto in evidenza con il pulsante «Attiva JIT», controlli uno per uno,
/// flag di firma, ambiente e istruzioni. Tutto si aggiorna da solo grazie a `JITMonitor`.
struct JITView: View {
    @Environment(JITMonitor.self) private var monitor
    @State private var showAllFlags = false
    @State private var automaticDetection = true

    var body: some View {
        NavigationStack {
            ZStack {
                AppGlassBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header

                        JITHeroCard()

                        if let snapshot = monitor.snapshot {
                            probesSection(snapshot)
                            flagsSection(snapshot)
                            environmentSection(snapshot.environment)
                        }

                        guidanceSection
                        settingsSection
                        footer
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .refreshable { await monitor.refresh() }
            }
            .toolbar {
                if let snapshot = monitor.snapshot {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: JITText.report(for: snapshot, revealDate: monitor.revealDate)) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .scyllaToolbarButton()
                        .accessibilityLabel("Condividi il rapporto JIT")
                    }
                }
            }
        }
        .sensoryFeedback(.success, trigger: monitor.revealCount)
    }

    // MARK: Intestazione

    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "bolt.horizontal.circle")
                    .foregroundStyle(.mint)
                Text("JIT DETECTOR")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(2.0)
                    .foregroundStyle(.secondary)
                Spacer()
                ListeningPill()
            }

            Text("Scylla")
                .font(.system(size: 35, weight: .bold, design: .rounded))
                .tracking(-1.5)

            Text("Il JIT, attivato con un tocco e rivelato nell'istante in cui si accende.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    // MARK: Controlli

    private func probesSection(_ snapshot: JITSnapshot) -> some View {
        let items = JITProbeItem.items(for: snapshot)
        let passed = items.filter { $0.tone == .pass }.count
        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Controlli", trailing: "\(passed)/\(items.count) positivi")

            GlassEffectContainer(spacing: 12) {
                VStack(spacing: 10) {
                    ForEach(items) { item in
                        JITProbeRow(item: item)
                    }
                }
            }
        }
    }

    // MARK: Flag di firma

    private func flagsSection(_ snapshot: JITSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Flag di firma", trailing: snapshot.codeSigning.value?.hexDescription ?? "—")

            VStack(alignment: .leading, spacing: 12) {
                switch snapshot.codeSigning {
                case .value(let flags):
                    ForEach(visibleFlags(flags)) { info in
                        flagRow(info, isSet: flags.contains(info.flag))
                    }
                    if flags.unknownBits != 0 {
                        Text("Bit non documentati: 0x" + String(format: "%08X", flags.unknownBits))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        withAnimation(.snappy) { showAllFlags.toggle() }
                    } label: {
                        Label(showAllFlags ? "Mostra solo i flag attivi" : "Mostra tutti i flag",
                              systemImage: showAllFlags ? "line.3.horizontal.decrease" : "list.bullet")
                    }
                    .scyllaGlassButton()
                case .unavailable(let reason):
                    Label("Flag non leggibili: \(reason)", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func visibleFlags(_ flags: CodeSigningFlags) -> [CodeSigningFlagInfo] {
        CodeSigningFlagInfo.all.filter { info in
            showAllFlags || info.isJITRelevant || flags.contains(info.flag)
        }
    }

    private func flagRow(_ info: CodeSigningFlagInfo, isSet: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isSet ? "checkmark.circle.fill" : "circle")
                .font(.subheadline)
                .foregroundStyle(isSet ? (info.isJITRelevant ? Color.mint : Color.primary) : Color.secondary)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(info.name)
                        .font(.caption.monospaced().weight(.semibold))
                        .foregroundStyle(isSet ? .primary : .secondary)
                    if info.isJITRelevant {
                        Text("JIT")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .foregroundStyle(.mint)
                            .background(.mint.opacity(0.14), in: Capsule())
                    }
                    Spacer(minLength: 4)
                    Text(info.flag.hexDescription)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                }
                Text(info.meaning)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(isSet ? "attivo" : "non attivo")
    }

    // MARK: Ambiente

    private func environmentSection(_ environment: JITEnvironment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Ambiente", trailing: environment.isSimulator ? "SIMULATORE" : "DISPOSITIVO")

            VStack(spacing: 10) {
                keyValue("Modello", environment.machine)
                keyValue("Sistema", "iOS \(environment.systemVersion)")
                keyValue("Architettura", environment.architecture)
                keyValue("Pagina di memoria", "\(environment.pageSize.formatted()) byte")
                keyValue("PID", "\(environment.processID)")
                if environment.isSimulator {
                    Text("Nel simulatore l'app gira come processo macOS: il risultato non rappresenta un dispositivo reale.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func keyValue(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.monospaced())
                .textSelection(.enabled)
        }
    }

    // MARK: Guida

    private var guidanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Come si attiva il JIT", trailing: nil)

            VStack(alignment: .leading, spacing: 14) {
                guidanceStep(1, "Firma con get-task-allow", "Installa Scylla con una firma di sviluppo (SideStore, AltStore o Xcode): senza get-task-allow nessun debugger può collegarsi. Scylla lo verifica nei controlli.")
                guidanceStep(2, "Prepara StikDebug", "Installa StikDebug, importa il file di abbinamento e attiva la VPN locale: è il debugger sul dispositivo che accende il JIT, lo stesso usato da Husk.")
                guidanceStep(3, "Tocca Attiva JIT", "Scylla chiede a StikDebug di collegarsi al proprio processo. Conferma in StikDebug e torna qui: il verdetto passa a JIT attivo da solo e una vibrazione te lo conferma.")
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func guidanceStep(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.mint)
                .frame(width: 28, height: 28)
                .background(.mint.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Impostazioni

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $automaticDetection) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Rilevamento automatico")
                        .font(.subheadline.weight(.semibold))
                    Text("Ascolta in continuo mentre l'app è aperta e ricontrolla ogni volta che torni su Scylla.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(.mint)
        }
        .padding(16)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear { automaticDetection = monitor.isAutomaticDetectionEnabled }
        .onChange(of: automaticDetection) { _, enabled in
            if enabled != monitor.isAutomaticDetectionEnabled {
                monitor.setAutomaticDetection(enabled)
            }
        }
    }

    // MARK: Piè di pagina

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Solo locale · Nessuna telemetria", systemImage: "hand.raised.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("I controlli leggono soltanto i flag di firma del kernel e gli entitlement: nessun codice viene generato o eseguito, quindi non possono far chiudere l'app. L'attivazione avviene tramite StikDebug, sul dispositivo: nulla viene inviato in rete.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 5)
    }

    private func sectionTitle(_ title: String, trailing: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.bold())
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Indicatore di ascolto

/// Pillola che pulsa mentre Scylla ascolta in attesa del JIT.
private struct ListeningPill: View {
    @Environment(JITMonitor.self) private var monitor

    private var label: String {
        if monitor.snapshot?.verdict.isJITAvailable == true { return "RILEVATO" }
        if !monitor.isAutomaticDetectionEnabled { return "IN PAUSA" }
        return monitor.isListening ? "IN ASCOLTO" : "LOCALE"
    }

    private var color: Color {
        if monitor.snapshot?.verdict.isJITAvailable == true { return .mint }
        return monitor.isListening ? .mint : .secondary
    }

    var body: some View {
        let pulsing = monitor.isListening
        return HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
                .phaseAnimator([false, true]) { dot, dimmed in
                    dot.opacity(pulsing && dimmed ? 0.25 : 1)
                } animation: { _ in
                    .easeInOut(duration: 0.8)
                }
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.8)
                .contentTransition(.opacity)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(color.opacity(0.1), in: Capsule())
        .animation(.snappy, value: label)
        .accessibilityElement(children: .combine)
    }
}
