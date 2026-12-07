import Foundation

// MARK: - Flag di firma del processo

/// Flag di firma del processo corrente, come li restituisce `csops(CS_OPS_STATUS)`.
/// I valori sono quelli di xnu (`osfmk/kern/cs_blobs.h`).
struct CodeSigningFlags: OptionSet, Hashable, Sendable {
    let rawValue: UInt32

    static let valid = CodeSigningFlags(rawValue: 0x0000_0001)
    static let adhoc = CodeSigningFlags(rawValue: 0x0000_0002)
    static let getTaskAllow = CodeSigningFlags(rawValue: 0x0000_0004)
    static let installer = CodeSigningFlags(rawValue: 0x0000_0008)
    static let forcedLibraryValidation = CodeSigningFlags(rawValue: 0x0000_0010)
    static let invalidAllowed = CodeSigningFlags(rawValue: 0x0000_0020)
    static let hard = CodeSigningFlags(rawValue: 0x0000_0100)
    static let kill = CodeSigningFlags(rawValue: 0x0000_0200)
    static let checkExpiration = CodeSigningFlags(rawValue: 0x0000_0400)
    static let restrict = CodeSigningFlags(rawValue: 0x0000_0800)
    static let enforcement = CodeSigningFlags(rawValue: 0x0000_1000)
    static let requireLibraryValidation = CodeSigningFlags(rawValue: 0x0000_2000)
    static let entitlementsValidated = CodeSigningFlags(rawValue: 0x0000_4000)
    static let nvramUnrestricted = CodeSigningFlags(rawValue: 0x0000_8000)
    static let runtime = CodeSigningFlags(rawValue: 0x0001_0000)
    static let linkerSigned = CodeSigningFlags(rawValue: 0x0002_0000)
    static let execSetHard = CodeSigningFlags(rawValue: 0x0010_0000)
    static let execSetKill = CodeSigningFlags(rawValue: 0x0020_0000)
    static let execSetEnforcement = CodeSigningFlags(rawValue: 0x0040_0000)
    static let execInheritSIP = CodeSigningFlags(rawValue: 0x0080_0000)
    static let killed = CodeSigningFlags(rawValue: 0x0100_0000)
    static let noUntrustedHelpers = CodeSigningFlags(rawValue: 0x0200_0000)
    static let platformBinary = CodeSigningFlags(rawValue: 0x0400_0000)
    static let platformPath = CodeSigningFlags(rawValue: 0x0800_0000)
    static let debugged = CodeSigningFlags(rawValue: 0x1000_0000)
    static let signed = CodeSigningFlags(rawValue: 0x2000_0000)
    static let devCode = CodeSigningFlags(rawValue: 0x4000_0000)
    static let datavaultController = CodeSigningFlags(rawValue: 0x8000_0000)

    /// Rappresentazione esadecimale a 8 cifre, es. `0x36003305`.
    var hexDescription: String {
        "0x" + String(format: "%08X", rawValue)
    }

    /// Descrizioni dei flag attivi, nell'ordine dei bit.
    var activeFlags: [CodeSigningFlagInfo] {
        CodeSigningFlagInfo.all.filter { contains($0.flag) }
    }

    /// Bit attivi che non corrispondono ad alcun flag conosciuto.
    var unknownBits: UInt32 {
        CodeSigningFlagInfo.all.reduce(rawValue) { $0 & ~$1.flag.rawValue }
    }
}

/// Nome xnu e significato di un flag di firma.
struct CodeSigningFlagInfo: Identifiable, Hashable, Sendable {
    let flag: CodeSigningFlags
    let name: String
    let meaning: String
    /// Flag rilevante per il JIT: viene sempre mostrato, attivo o no.
    let isJITRelevant: Bool

    var id: UInt32 { flag.rawValue }

    static let all: [CodeSigningFlagInfo] = [
        .init(flag: .valid, name: "CS_VALID", meaning: "La firma del processo è valida.", isJITRelevant: false),
        .init(flag: .adhoc, name: "CS_ADHOC", meaning: "Firma ad-hoc, senza certificato.", isJITRelevant: false),
        .init(flag: .getTaskAllow, name: "CS_GET_TASK_ALLOW", meaning: "La firma include get-task-allow: un debugger può collegarsi al processo. È il prerequisito per attivare il JIT.", isJITRelevant: true),
        .init(flag: .installer, name: "CS_INSTALLER", meaning: "Il processo ha privilegi di installazione.", isJITRelevant: false),
        .init(flag: .forcedLibraryValidation, name: "CS_FORCED_LV", meaning: "Validazione delle librerie imposta dal sistema.", isJITRelevant: false),
        .init(flag: .invalidAllowed, name: "CS_INVALID_ALLOWED", meaning: "Pagine non valide tollerate.", isJITRelevant: false),
        .init(flag: .hard, name: "CS_HARD", meaning: "Le pagine non valide non vengono caricate.", isJITRelevant: false),
        .init(flag: .kill, name: "CS_KILL", meaning: "Il processo viene terminato se la firma diventa non valida.", isJITRelevant: false),
        .init(flag: .checkExpiration, name: "CS_CHECK_EXPIRATION", meaning: "La scadenza del certificato viene controllata.", isJITRelevant: false),
        .init(flag: .restrict, name: "CS_RESTRICT", meaning: "Variabili DYLD_* ignorate.", isJITRelevant: false),
        .init(flag: .enforcement, name: "CS_ENFORCEMENT", meaning: "Applicazione della firma del codice attiva.", isJITRelevant: false),
        .init(flag: .requireLibraryValidation, name: "CS_REQUIRE_LV", meaning: "Validazione delle librerie richiesta.", isJITRelevant: false),
        .init(flag: .entitlementsValidated, name: "CS_ENTITLEMENTS_VALIDATED", meaning: "Gli entitlement sono stati convalidati dal kernel.", isJITRelevant: false),
        .init(flag: .nvramUnrestricted, name: "CS_NVRAM_UNRESTRICTED", meaning: "Accesso NVRAM non ristretto.", isJITRelevant: false),
        .init(flag: .runtime, name: "CS_RUNTIME", meaning: "Hardened Runtime attivo.", isJITRelevant: false),
        .init(flag: .linkerSigned, name: "CS_LINKER_SIGNED", meaning: "Firma generata automaticamente dal linker.", isJITRelevant: false),
        .init(flag: .execSetHard, name: "CS_EXEC_SET_HARD", meaning: "CS_HARD viene impostato sui processi figli.", isJITRelevant: false),
        .init(flag: .execSetKill, name: "CS_EXEC_SET_KILL", meaning: "CS_KILL viene impostato sui processi figli.", isJITRelevant: false),
        .init(flag: .execSetEnforcement, name: "CS_EXEC_SET_ENFORCEMENT", meaning: "CS_ENFORCEMENT viene impostato sui processi figli.", isJITRelevant: false),
        .init(flag: .execInheritSIP, name: "CS_EXEC_INHERIT_SIP", meaning: "I processi figli ereditano la protezione SIP.", isJITRelevant: false),
        .init(flag: .killed, name: "CS_KILLED", meaning: "Il processo è stato marcato per la terminazione per firma non valida.", isJITRelevant: false),
        .init(flag: .noUntrustedHelpers, name: "CS_NO_UNTRUSTED_HELPERS", meaning: "Niente helper non attendibili (dyld di piattaforma).", isJITRelevant: false),
        .init(flag: .platformBinary, name: "CS_PLATFORM_BINARY", meaning: "Binario di piattaforma Apple.", isJITRelevant: false),
        .init(flag: .platformPath, name: "CS_PLATFORM_PATH", meaning: "Eseguito da un percorso di piattaforma.", isJITRelevant: false),
        .init(flag: .debugged, name: "CS_DEBUGGED", meaning: "Un debugger si è collegato al processo: il kernel consente di rendere eseguibili pagine non firmate. È il segno del JIT attivato.", isJITRelevant: true),
        .init(flag: .signed, name: "CS_SIGNED", meaning: "Il processo ha una firma.", isJITRelevant: false),
        .init(flag: .devCode, name: "CS_DEV_CODE", meaning: "Codice firmato con un certificato di sviluppo.", isJITRelevant: false),
        .init(flag: .datavaultController, name: "CS_DATAVAULT_CONTROLLER", meaning: "Controller di data vault.", isJITRelevant: false),
    ]
}

// MARK: - Esiti delle prove

/// Lettura che può non riuscire: il motivo viene conservato, mai confuso con un valore.
enum Reading<Value: Equatable & Sendable>: Equatable, Sendable {
    case value(Value)
    case unavailable(String)

    var value: Value? {
        if case .value(let value) = self { return value }
        return nil
    }
}

/// Esito di una prova sulla memoria eseguibile.
enum MemoryProbe: Equatable, Sendable {
    /// Il sistema ha concesso la memoria eseguibile.
    case allowed
    /// Il sistema ha rifiutato la protezione eseguibile.
    case denied(errno: Int32)
    /// Non è stato possibile allocare nemmeno la pagina di prova.
    case allocationFailed(errno: Int32)

    var isAllowed: Bool { self == .allowed }
}

/// Perché la prova di esecuzione non è stata eseguita.
enum ExecutionSkipReason: Equatable, Sendable {
    /// Il sistema non ha concesso memoria eseguibile: eseguire sarebbe impossibile.
    case noExecutableMemory
    /// Una prova precedente non si è conclusa (l'app è stata chiusa durante l'esecuzione):
    /// la prova resta sospesa finché l'utente non la riabilita.
    case blockedAfterInterruption
    /// Architettura della CPU senza codice di prova.
    case unsupportedArchitecture
    /// Funzione di sincronizzazione della cache istruzioni non trovata.
    case missingCacheFlush
    /// Impossibile registrare la prova su disco prima di eseguirla: per sicurezza non si esegue.
    case sentinelUnavailable
}

/// Esito della prova di esecuzione di codice generato a runtime.
enum ExecutionProbe: Equatable, Sendable {
    /// Il codice generato è stato eseguito e ha restituito il valore atteso.
    case passed(expected: Int32)
    /// Il codice è stato eseguito ma ha restituito un valore diverso.
    case mismatch(expected: Int32, returned: Int32)
    case skipped(ExecutionSkipReason)

    var hasPassed: Bool {
        if case .passed = self { return true }
        return false
    }
}

/// Cosa fare della prova di esecuzione durante una nuova scansione.
enum ExecutionPolicy: Equatable, Sendable {
    /// Esegui la prova se la memoria eseguibile è disponibile.
    case run
    /// La prova è già riuscita in questo processo: riusa l'esito (il JIT non si disattiva
    /// finché il processo vive), senza eseguire di nuovo codice.
    case reuse(ExecutionProbe)
    /// Prova sospesa dopo un'interruzione.
    case blocked
}

// MARK: - Ambiente

struct JITEnvironment: Equatable, Sendable {
    let isSimulator: Bool
    /// Identificatore del modello, es. `iPhone17,1`.
    let machine: String
    let systemVersion: String
    let architecture: String
    let pageSize: Int
    let processID: Int32
}

// MARK: - Verdetto

enum JITVerdict: String, Equatable, Sendable {
    /// Codice generato a runtime eseguito con successo: JIT attivo e funzionante.
    case verified
    /// Memoria eseguibile concessa; esecuzione non verificata.
    case enabled
    /// Il processo risulta in debug ma il sistema nega la memoria eseguibile.
    case restricted
    /// Nessun JIT: memoria eseguibile negata e processo non in debug.
    case disabled
    /// Le prove non permettono una conclusione affidabile.
    case undetermined

    var isJITAvailable: Bool { self == .verified || self == .enabled }

    var title: String {
        switch self {
        case .verified: "JIT attivo"
        case .enabled: "JIT attivo"
        case .restricted: "JIT limitato"
        case .disabled: "JIT non attivo"
        case .undetermined: "Stato non determinabile"
        }
    }

    var badge: String {
        switch self {
        case .verified: "VERIFICATO"
        case .enabled: "NON ESEGUITO"
        case .restricted: "LIMITATO"
        case .disabled: "SPENTO"
        case .undetermined: "INCERTO"
        }
    }

    var detail: String {
        switch self {
        case .verified:
            "Scylla ha generato codice macchina a runtime, l'ha reso eseguibile e l'ha eseguito con il risultato atteso."
        case .enabled:
            "Il sistema concede memoria eseguibile, ma il codice di prova non è stato eseguito: il JIT è attivo con altissima probabilità."
        case .restricted:
            "Il processo è marcato come in debug (CS_DEBUGGED), ma il sistema rifiuta di rendere eseguibile la memoria. Su alcune combinazioni recenti di iOS e dispositivo collegare il debugger non basta."
        case .disabled:
            "La memoria eseguibile è negata e il processo non è mai stato collegato a un debugger. Scylla continua ad ascoltare e te lo dirà appena il JIT si attiva."
        case .undetermined:
            "Alcune letture non sono riuscite: le prove disponibili non bastano per un verdetto affidabile."
        }
    }

    /// Verdetto calcolato dagli esiti delle prove. La prova pratica (memoria ed esecuzione)
    /// ha sempre la precedenza sugli indizi (flag e entitlement).
    static func evaluate(
        codeSigning: Reading<CodeSigningFlags>,
        writeThenExecute: MemoryProbe,
        mapJIT: MemoryProbe,
        execution: ExecutionProbe
    ) -> JITVerdict {
        let executableMemory = writeThenExecute.isAllowed || mapJIT.isAllowed
        let debugged = codeSigning.value?.contains(.debugged)

        if case .mismatch = execution { return .undetermined }
        if executableMemory {
            return execution.hasPassed ? .verified : .enabled
        }
        if debugged == true { return .restricted }
        if case .denied = writeThenExecute { return .disabled }
        if debugged == false { return .disabled }
        return .undetermined
    }
}

// MARK: - Istantanea

/// Esito completo di una scansione JIT.
struct JITSnapshot: Equatable, Sendable {
    let date: Date
    let environment: JITEnvironment
    /// Flag di firma letti con `csops`.
    let codeSigning: Reading<CodeSigningFlags>
    /// Debugger collegato in questo momento (`P_TRACED`).
    let debuggerAttached: Reading<Bool>
    /// Entitlement `get-task-allow` nella firma (assente = false).
    let getTaskAllow: Reading<Bool>
    /// Entitlement `dynamic-codesigning` nella firma (assente = false).
    let dynamicCodeSigning: Reading<Bool>
    /// Pagina scrivibile resa eseguibile con `mprotect`.
    let writeThenExecute: MemoryProbe
    /// Pagina `MAP_JIT` scrivibile ed eseguibile.
    let mapJIT: MemoryProbe
    let execution: ExecutionProbe

    var verdict: JITVerdict {
        JITVerdict.evaluate(
            codeSigning: codeSigning,
            writeThenExecute: writeThenExecute,
            mapJIT: mapJIT,
            execution: execution
        )
    }

    var isDebugged: Bool? { codeSigning.value?.contains(.debugged) }
}

// MARK: - Testi

enum JITText {
    /// Descrizione leggibile di un codice errno, es. `EPERM · Operation not permitted`.
    static func errnoDescription(_ code: Int32) -> String {
        let names: [Int32: String] = [
            EPERM: "EPERM", ENOMEM: "ENOMEM", EACCES: "EACCES", EINVAL: "EINVAL",
            ENOTSUP: "ENOTSUP", ESRCH: "ESRCH", EFAULT: "EFAULT", ENOSYS: "ENOSYS",
        ]
        let message = String(cString: strerror(code))
        return "\(names[code] ?? "errno \(code)") · \(message)"
    }

    static func describe(_ probe: MemoryProbe) -> String {
        switch probe {
        case .allowed: "Concessa"
        case .denied(let code): "Negata (\(errnoDescription(code)))"
        case .allocationFailed(let code): "Pagina non allocata (\(errnoDescription(code)))"
        }
    }

    static func describe(_ probe: ExecutionProbe) -> String {
        switch probe {
        case .passed(let expected):
            "Eseguito: restituito \(hex(expected)) come atteso"
        case .mismatch(let expected, let returned):
            "Eseguito ma ha restituito \(hex(returned)) invece di \(hex(expected))"
        case .skipped(let reason):
            switch reason {
            case .noExecutableMemory: "Non eseguito: memoria eseguibile negata"
            case .blockedAfterInterruption: "Sospeso: una prova precedente è stata interrotta"
            case .unsupportedArchitecture: "Non eseguito: architettura non supportata"
            case .missingCacheFlush: "Non eseguito: sincronizzazione della cache non disponibile"
            case .sentinelUnavailable: "Non eseguito: impossibile registrare la prova in sicurezza"
            }
        }
    }

    static func describe(_ reading: Reading<Bool>, yes: String = "Sì", no: String = "No") -> String {
        switch reading {
        case .value(let value): value ? yes : no
        case .unavailable(let reason): "Non leggibile (\(reason))"
        }
    }

    static func hex(_ value: Int32) -> String {
        "0x" + String(UInt32(bitPattern: value), radix: 16, uppercase: true)
    }

    /// Rapporto testuale completo, da condividere o allegare a una segnalazione.
    static func report(for snapshot: JITSnapshot, revealDate: Date?) -> String {
        let environment = snapshot.environment
        var lines = [
            "Scylla · Rapporto JIT",
            "Data: \(snapshot.date.formatted(date: .abbreviated, time: .standard))",
            "Verdetto: \(snapshot.verdict.title) [\(snapshot.verdict.badge)]",
        ]
        if let revealDate {
            lines.append("JIT rilevato: \(revealDate.formatted(date: .omitted, time: .standard))")
        }
        lines += [
            "",
            "Dispositivo: \(environment.machine)\(environment.isSimulator ? " (Simulatore)" : "")",
            "Sistema: iOS \(environment.systemVersion) · \(environment.architecture) · pagina \(environment.pageSize) byte · PID \(environment.processID)",
            "",
        ]
        switch snapshot.codeSigning {
        case .value(let flags):
            lines.append("Flag di firma: \(flags.hexDescription)")
            lines.append("  " + (flags.activeFlags.map(\.name).joined(separator: " | ")))
            if flags.unknownBits != 0 {
                lines.append("  Bit sconosciuti: 0x" + String(format: "%08X", flags.unknownBits))
            }
        case .unavailable(let reason):
            lines.append("Flag di firma: non leggibili (\(reason))")
        }
        lines += [
            "CS_DEBUGGED: \(snapshot.isDebugged.map { $0 ? "Sì" : "No" } ?? "Non leggibile")",
            "Debugger collegato ora (P_TRACED): \(describe(snapshot.debuggerAttached))",
            "get-task-allow: \(describe(snapshot.getTaskAllow, yes: "Presente", no: "Assente"))",
            "dynamic-codesigning: \(describe(snapshot.dynamicCodeSigning, yes: "Presente", no: "Assente"))",
            "Memoria RW → RX (mprotect): \(describe(snapshot.writeThenExecute))",
            "Memoria MAP_JIT RWX: \(describe(snapshot.mapJIT))",
            "Esecuzione codice generato: \(describe(snapshot.execution))",
        ]
        return lines.joined(separator: "\n")
    }
}
