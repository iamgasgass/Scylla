import SwiftUI

// MARK: - Presentazione del verdetto

extension JITVerdict {
    var color: Color {
        switch self {
        case .verified, .enabled: .mint
        case .restricted: .orange
        case .disabled: .secondary
        case .undetermined: .yellow
        }
    }

    var symbol: String {
        switch self {
        case .verified: "bolt.shield.fill"
        case .enabled: "bolt.fill"
        case .restricted: "exclamationmark.triangle.fill"
        case .disabled: "bolt.slash.fill"
        case .undetermined: "questionmark.circle.fill"
        }
    }
}

// MARK: - Scheda del verdetto

/// Verdetto in evidenza. Quando il JIT viene rivelato il simbolo rimbalza, la scheda si
/// illumina e (in `JITView`) parte una vibrazione di conferma.
struct JITHeroCard: View {
    @Environment(JITMonitor.self) private var monitor

    var body: some View {
        let verdict = monitor.snapshot?.verdict
        let accent = verdict?.color ?? .mint

        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("STATO DEL JIT")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.6)
                        .foregroundStyle(.secondary)
                    Text(verdict?.title ?? "Rilevamento…")
                        .font(.system(size: 31, weight: .bold, design: .rounded))
                        .foregroundStyle(verdict?.isJITAvailable == true ? Color.mint : Color.primary)
                        .contentTransition(.interpolate)
                    if let verdict {
                        Text(verdict.badge)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(accent.opacity(0.13), in: Capsule())
                    }
                }
                Spacer(minLength: 8)
                symbol(verdict: verdict, accent: accent)
            }

            Text(verdict?.detail ?? "Scylla sta leggendo i flag di firma e mettendo alla prova la memoria eseguibile.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(.white.opacity(0.12))
                .frame(height: 1)

            if let revealDate = monitor.revealDate {
                Label(revealText(revealDate), systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.mint)
            }

            HStack(spacing: 7) {
                Image(systemName: "clock.arrow.circlepath")
                Text(lastCheckText)
                    .contentTransition(.numericText())
                Spacer()
                if monitor.isChecking && monitor.snapshot == nil {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        Task { await monitor.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Ricontrolla ora")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(accent.opacity(verdict?.isJITAvailable == true ? 0.16 : 0.06)),
                     in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .mint.opacity(verdict?.isJITAvailable == true ? 0.35 : 0), radius: 26)
        .animation(.snappy(duration: 0.45), value: verdict)
        .accessibilityElement(children: .contain)
    }

    private func symbol(verdict: JITVerdict?, accent: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(accent.opacity(0.12))
            if verdict == nil {
                ProgressView()
            } else {
                Image(systemName: verdict?.symbol ?? "bolt")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(accent)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: monitor.revealCount)
            }
        }
        .frame(width: 72, height: 72)
        .accessibilityHidden(true)
    }

    private var lastCheckText: String {
        guard let snapshot = monitor.snapshot else { return "Primo controllo in corso" }
        let time = snapshot.date.formatted(date: .omitted, time: .standard)
        return "Ultimo controllo \(time) · \(monitor.checkCount) \(monitor.checkCount == 1 ? "controllo" : "controlli")"
    }

    private func revealText(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .standard)
        if monitor.revealedAtLaunch {
            return "Già attivo all'avvio · \(time)"
        }
        let seconds = Int(date.timeIntervalSince(monitor.launchDate).rounded())
        let elapsed = Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
        return "Rilevato alle \(time) · \(elapsed) dopo l'avvio"
    }
}

// MARK: - Prove

enum ProbeTone: Equatable {
    case pass, fail, neutral, warning

    var color: Color {
        switch self {
        case .pass: .mint
        case .fail: .red
        case .neutral: .secondary
        case .warning: .orange
        }
    }

    var badge: String {
        switch self {
        case .pass: "SÌ"
        case .fail: "NO"
        case .neutral: "INFO"
        case .warning: "ATTENZIONE"
        }
    }
}

/// Una riga della sezione "Prove": cosa si misura, come, esito e significato.
struct JITProbeItem: Identifiable, Equatable {
    let id: String
    let symbol: String
    let title: String
    let technique: String
    let outcome: String
    let tone: ProbeTone
    let explanation: String

    static func items(for snapshot: JITSnapshot) -> [JITProbeItem] {
        [
            debuggedItem(snapshot),
            writeExecuteItem(snapshot),
            executionItem(snapshot),
            getTaskAllowItem(snapshot),
            tracedItem(snapshot),
            mapJITItem(snapshot),
            dynamicCodeSigningItem(snapshot),
        ]
    }

    private static func debuggedItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone
        let outcome: String
        switch snapshot.codeSigning {
        case .value(let flags) where flags.contains(.debugged):
            tone = .pass
            outcome = "Presente"
        case .value:
            tone = .fail
            outcome = "Assente"
        case .unavailable(let reason):
            tone = .warning
            outcome = "Non leggibile (\(reason))"
        }
        return JITProbeItem(
            id: "cs-debugged",
            symbol: "ant.circle",
            title: "Processo in debug",
            technique: "csops · CS_DEBUGGED",
            outcome: outcome,
            tone: tone,
            explanation: "Il kernel imposta questo flag quando un debugger si collega e non lo toglie più finché l'app resta aperta. È il segno che il JIT è stato attivato."
        )
    }

    private static func writeExecuteItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone = switch snapshot.writeThenExecute {
        case .allowed: .pass
        case .denied: .fail
        case .allocationFailed: .warning
        }
        return JITProbeItem(
            id: "write-execute",
            symbol: "memorychip",
            title: "Memoria resa eseguibile",
            technique: "mmap RW → mprotect RX",
            outcome: JITText.describe(snapshot.writeThenExecute),
            tone: tone,
            explanation: "La prova decisiva: una pagina appena scritta può diventare codice eseguibile solo se il JIT è attivo."
        )
    }

    private static func executionItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone = switch snapshot.execution {
        case .passed: .pass
        case .mismatch: .warning
        case .skipped(.noExecutableMemory): .fail
        case .skipped: .neutral
        }
        return JITProbeItem(
            id: "execution",
            symbol: "cpu",
            title: "Codice generato eseguito",
            technique: "MOVZ W0, #casuale · RET",
            outcome: JITText.describe(snapshot.execution),
            tone: tone,
            explanation: "Scylla scrive una funzione nativa che restituisce un numero casuale, la esegue e confronta il risultato. Avviene una sola volta per avvio, solo se il sistema ha già concesso la memoria eseguibile."
        )
    }

    private static func getTaskAllowItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone = switch snapshot.getTaskAllow {
        case .value(true): .pass
        case .value(false): .fail
        case .unavailable: .warning
        }
        return JITProbeItem(
            id: "get-task-allow",
            symbol: "key.horizontal",
            title: "get-task-allow nella firma",
            technique: "Entitlement firmato",
            outcome: JITText.describe(snapshot.getTaskAllow, yes: "Presente", no: "Assente"),
            tone: tone,
            explanation: "Prerequisito: senza questa chiave nessuno strumento può collegare un debugger e attivare il JIT."
        )
    }

    private static func tracedItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone = switch snapshot.debuggerAttached {
        case .value(true): .pass
        case .value(false): .neutral
        case .unavailable: .warning
        }
        return JITProbeItem(
            id: "p-traced",
            symbol: "link",
            title: "Debugger collegato ora",
            technique: "sysctl · P_TRACED",
            outcome: JITText.describe(snapshot.debuggerAttached),
            tone: tone,
            explanation: "Informativo: molti strumenti attivano il JIT e poi si scollegano. Il JIT resta attivo anche quando questa prova dice No."
        )
    }

    private static func mapJITItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        JITProbeItem(
            id: "map-jit",
            symbol: "square.stack.3d.up",
            title: "Regione MAP_JIT",
            technique: "mmap RWX · MAP_JIT",
            outcome: JITText.describe(snapshot.mapJIT),
            tone: snapshot.mapJIT.isAllowed ? .pass : .neutral,
            explanation: "Informativo: senza l'entitlement dynamic-codesigning il sistema la rifiuta anche con il JIT attivo."
        )
    }

    private static func dynamicCodeSigningItem(_ snapshot: JITSnapshot) -> JITProbeItem {
        let tone: ProbeTone = switch snapshot.dynamicCodeSigning {
        case .value(true): .pass
        case .value(false): .neutral
        case .unavailable: .warning
        }
        return JITProbeItem(
            id: "dynamic-codesigning",
            symbol: "signature",
            title: "dynamic-codesigning",
            technique: "Entitlement firmato",
            outcome: JITText.describe(snapshot.dynamicCodeSigning, yes: "Presente", no: "Assente"),
            tone: tone,
            explanation: "Informativo: entitlement riservato che consente il JIT senza debugger. Le app di terze parti normalmente non lo hanno."
        )
    }
}

struct JITProbeRow: View {
    let item: JITProbeItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: item.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(item.tone.color)
                    .frame(width: 38, height: 38)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                    Text(item.technique)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Text(item.tone.badge)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(item.tone.color)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(item.tone.color.opacity(0.12), in: Capsule())
            }

            Text(item.outcome)
                .font(.footnote.monospaced())
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
        .animation(.snappy, value: item)
    }
}
