import Foundation
import Observation

/// Rileva il JIT in automatico, senza che l'utente debba fare nulla.
///
/// - all'avvio esegue subito una scansione;
/// - mentre l'app è in primo piano ascolta senza sosta (ogni secondo nei primi due minuti
///   di ascolto, poi ogni tre) finché il JIT non risulta attivo;
/// - quando l'app torna in primo piano ricontrolla immediatamente: è il momento tipico in cui
///   lo strumento che attiva il JIT ha appena collegato il debugger;
/// - quando il JIT compare, registra l'istante e incrementa `revealCount` (vibrazione e
///   animazione nell'interfaccia). Una volta attivo, il JIT non si spegne finché il processo
///   vive: l'ascolto si ferma e le scansioni successive non rieseguono codice.
@MainActor
@Observable
final class JITMonitor {
    private(set) var snapshot: JITSnapshot?
    private(set) var isChecking = false
    private(set) var isListening = false
    private(set) var checkCount = 0
    /// Istante in cui il JIT è risultato disponibile per la prima volta in questo processo.
    private(set) var revealDate: Date?
    /// `true` se il JIT era già attivo alla prima scansione dopo l'avvio.
    private(set) var revealedAtLaunch = false
    /// Cresce ogni volta che il JIT viene rivelato: fa scattare vibrazione e animazione.
    private(set) var revealCount = 0
    /// L'avvio precedente è stato interrotto durante la prova di esecuzione.
    private(set) var recoveredFromInterruptedExecution: Bool
    /// Prova di esecuzione sospesa finché l'utente non la riabilita.
    private(set) var isExecutionBlocked: Bool
    private(set) var isAutomaticDetectionEnabled: Bool

    let launchDate = Date()

    @ObservationIgnored private var listeningTask: Task<Void, Never>?
    @ObservationIgnored private var listeningStart = Date()
    @ObservationIgnored private var sceneIsActive = false
    /// Una richiesta arrivata durante una scansione: viene servita appena questa termina.
    @ObservationIgnored private var needsAnotherCheck = false

    private enum Keys {
        static let automaticDetection = "jit.automaticDetection"
        static let executionBlocked = "jit.executionBlocked"
    }

    init() {
        let defaults = UserDefaults.standard
        let interrupted = ExecutionSentinel.consumeLeftover()
        if interrupted {
            defaults.set(true, forKey: Keys.executionBlocked)
        }
        recoveredFromInterruptedExecution = interrupted
        isExecutionBlocked = defaults.bool(forKey: Keys.executionBlocked)
        isAutomaticDetectionEnabled = defaults.object(forKey: Keys.automaticDetection) as? Bool ?? true
    }

    // MARK: Ciclo di vita

    /// Da chiamare a ogni cambio di fase della scena.
    func sceneDidChange(isActive: Bool) {
        sceneIsActive = isActive
        if isActive {
            Task { await refresh() }
        }
        updateListening()
    }

    func setAutomaticDetection(_ enabled: Bool) {
        isAutomaticDetectionEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Keys.automaticDetection)
        updateListening()
    }

    /// Riabilita la prova di esecuzione dopo un'interruzione e ricontrolla subito.
    func unblockExecution() {
        isExecutionBlocked = false
        recoveredFromInterruptedExecution = false
        UserDefaults.standard.set(false, forKey: Keys.executionBlocked)
        Task { await refresh() }
    }

    // MARK: Scansione

    /// Esegue una scansione completa fuori dal main thread e aggiorna lo stato.
    func refresh() async {
        guard !isChecking else {
            needsAnotherCheck = true
            return
        }
        isChecking = true

        let previous = snapshot
        let policy: ExecutionPolicy
        if let previous, previous.execution.hasPassed {
            policy = .reuse(previous.execution)
        } else if isExecutionBlocked {
            policy = .blocked
        } else {
            policy = .run
        }

        let result = await Task.detached(priority: .userInitiated) {
            JITDetector.snapshot(policy: policy)
        }.value

        let wasAvailable = previous?.verdict.isJITAvailable ?? false
        snapshot = result
        checkCount += 1
        isChecking = false

        if result.verdict.isJITAvailable, !wasAvailable {
            revealDate = result.date
            revealedAtLaunch = previous == nil
            revealCount += 1
        }
        updateListening()

        if needsAnotherCheck {
            needsAnotherCheck = false
            await refresh()
        }
    }

    // MARK: Ascolto

    private var shouldListen: Bool {
        sceneIsActive && isAutomaticDetectionEnabled && !(snapshot?.verdict.isJITAvailable ?? false)
    }

    private func updateListening() {
        if shouldListen {
            guard listeningTask == nil else { return }
            listeningStart = Date()
            isListening = true
            listeningTask = Task { [weak self] in
                await self?.listen()
            }
        } else {
            listeningTask?.cancel()
            listeningTask = nil
            isListening = false
        }
    }

    private func listen() async {
        while !Task.isCancelled {
            await refresh()
            guard shouldListen, !Task.isCancelled else { break }
            let elapsed = Date().timeIntervalSince(listeningStart)
            do {
                try await Task.sleep(for: elapsed < 120 ? .seconds(1) : .seconds(3))
            } catch {
                return
            }
        }
    }
}
