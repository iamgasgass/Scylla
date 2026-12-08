<div align="center">

<img src="Design/Readme/icon.png" width="168" alt="Icona di Scylla: un drago marino verde acqua emerge dalle onde avvolto attorno a un fulmine">

# Scylla

**Il JIT, attivato con un tocco e rivelato nell'istante in cui si accende.**<br>
Attivazione e rilevamento automatico del JIT e lettore degli entitlement firmati per iOS, in SwiftUI con Liquid Glass.

[![Build](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml/badge.svg)](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%2026%2B-000000?logo=apple&logoColor=white)](#requisiti)
[![Devices](https://img.shields.io/badge/devices-iPhone%20%7C%20iPad-555555?logo=apple&logoColor=white)](#requisiti)
[![Xcode](https://img.shields.io/badge/Xcode-27.2-147EFB?logo=xcode&logoColor=white)](#compilare)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](#requisiti)
<br>
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF?logo=swift&logoColor=white)](#funzionalità)
[![XcodeGen](https://img.shields.io/badge/project-XcodeGen-4B9CD3)](https://github.com/yonaskolb/XcodeGen)
[![JIT](https://img.shields.io/badge/JIT-rilevamento%20automatico-5BF0CF)](#rilevamento-jit)
[![Telemetry](https://img.shields.io/badge/telemetria-nessuna-2EA44F)](#privacy)
[![License](https://img.shields.io/badge/license-MIT-2EA44F)](LICENSE)

</div>

---

## Indice

- [Funzionalità](#funzionalità)
- [Rilevamento JIT](#rilevamento-jit)
- [Entitlement](#entitlement)
- [Requisiti](#requisiti)
- [Installazione](#installazione)
- [Compilare](#compilare)
- [Integrazione continua](#integrazione-continua)
- [Icona](#icona)
- [Struttura del progetto](#struttura-del-progetto)
- [Privacy](#privacy)
- [Licenza](#licenza)

## Funzionalità

| | |
| --- | --- |
| ⚡ **Attiva JIT** | Un tocco chiede a [StikDebug](https://github.com/StikDebug/StikDebug) di collegare il debugger a Scylla, come fanno le app che usano il JIT (ad esempio Husk). |
| 📡 **Rilevamento automatico** | Controllo all'avvio, ascolto continuo in primo piano, ricontrollo immediato al ritorno nell'app, vibrazione quando il JIT si accende. |
| 🛡️ **Nessun crash** | I controlli leggono solo flag del kernel ed entitlement: nessun codice viene generato o eseguito. |
| 🧾 **Rapporto** | Rapporto testuale completo da condividere: verdetto, flag in esadecimale e decodificati, esito di ogni controllo, modello e versione di iOS. |
| 🔑 **Entitlement** | Catalogo di 75 chiavi note lette dalla firma, inclusa la categoria *JIT ed esecuzione*, con ricerca, filtri e valori copiabili. |
| 🪟 **Liquid Glass** | Interfaccia SwiftUI nativa con `glassEffect` e `GlassEffectContainer` di iOS 26, con un unico stile per tutti i pulsanti. |

## Rilevamento JIT

### Attivare il JIT

Su iOS un'app non può accendere il JIT da sola: serve un debugger che si colleghi al processo, così il kernel lo segna `CS_DEBUGGED`. Scylla usa lo stesso meccanismo delle app che sfruttano il JIT, come Husk, e delega il collegamento a [StikDebug](https://github.com/StikDebug/StikDebug), il debugger che gira sul dispositivo.

1. Installa Scylla con una firma che includa `get-task-allow` (SideStore, AltStore o Xcode la aggiungono).
2. Installa StikDebug, importa il file di abbinamento e attiva la VPN locale, come indicato nella sua guida.
3. Nella scheda **JIT** tocca **Attiva JIT** e conferma in StikDebug.
4. Torna su Scylla: il verdetto passa a **JIT attivo** da solo e una vibrazione lo conferma.

Il pulsante apre l'URL che StikDebug accetta dalle altre app:

```text
stikdebug://enable-jit?bundle-id=com.iamgasgass.scylla&pid=<PID di Scylla>
```

Con `pid` StikDebug si collega al processo già aperto, senza riavviarlo. Se StikDebug non è installato, Scylla lo segnala e offre il link al progetto.

### Rilevamento automatico

Scylla non richiede di premere nulla:

1. **all'avvio** esegue subito un controllo completo;
2. **in primo piano** ascolta in continuo, ogni secondo per i primi due minuti di ascolto e poi ogni tre, finché il JIT non risulta attivo;
3. **al ritorno nell'app**, per esempio da StikDebug, ricontrolla all'istante;
4. **quando il JIT compare** la scheda si illumina, il simbolo rimbalza, una vibrazione conferma e l'istante del rilevamento viene registrato.

Una volta attivo, il JIT resta tale finché il processo vive: l'ascolto si ferma da solo. Il rilevamento automatico si può disattivare dalla scheda **JIT**.

### I controlli

Tutti i controlli **leggono soltanto**: nessuno alloca memoria eseguibile né esegue codice generato. Sui dispositivi con iOS 26 e le nuove protezioni della memoria, eseguire codice generato può far terminare l'app anche con il JIT attivo, quindi Scylla non lo fa mai.

| Controllo | Tecnica | Ruolo |
| --- | --- | --- |
| Processo in debug | `csops(CS_OPS_STATUS)` → `CS_DEBUGGED` | **Fonte di verità**: il kernel imposta il flag quando un debugger si collega e non lo toglie più |
| `get-task-allow` nella firma | entitlement (o flag `CS_GET_TASK_ALLOW`) | Prerequisito: senza questa chiave nessun debugger può collegarsi |
| Debugger collegato ora | `sysctl` → `P_TRACED` | Informativo: StikDebug si scollega dopo aver attivato il JIT |
| `dynamic-codesigning` | entitlement | Informativo: JIT senza debugger, riservato |

### Verdetti

| Verdetto | Significato |
| --- | --- |
| 🟢 **JIT attivo** | `CS_DEBUGGED` presente: il JIT resta attivo finché l'app rimane aperta. |
| ⚪ **JIT non attivo** · pronto | La firma include `get-task-allow`: tocca **Attiva JIT**. Scylla continua ad ascoltare. |
| 🟠 **JIT non attivabile** | La firma non include `get-task-allow`: reinstalla Scylla con una firma di sviluppo. |
| 🟡 **Stato non determinabile** | I flag di firma non sono leggibili. |

## Entitlement

- Legge a runtime i valori firmati dell'app per un catalogo di **75 chiavi** note, raggruppate per categoria, inclusa **JIT ed esecuzione** (`get-task-allow`, `dynamic-codesigning`, chiavi dell'Hardened Runtime).
- Distingue **Presente**, **Assente** ed **Errore di lettura**: un errore non viene mai riportato come entitlement assente.
- Filtra per stato e cerca per chiave, servizio o categoria; mostra o nasconde i valori firmati, selezionabili e copiabili.
- Include `com.apple.developer.kernel.increased-memory-limit` come valore booleano della firma: la voce nel catalogo non abilita né richiede il privilegio.

Apple non offre alle app iOS un'API pubblica per enumerare ogni chiave possibile: il catalogo in [`EntitlementCatalog.swift`](Scylla/Services/EntitlementCatalog.swift) è esplicito e ampliabile. Una chiave fuori dal catalogo non può essere dichiarata assente solo perché non compare. La presenza di un entitlement non garantisce che il servizio sia configurato lato Apple, supportato dal dispositivo o autorizzato dall'utente.

## Requisiti

| | Versione |
| --- | --- |
| iOS / iPadOS | 26.0 o successivo |
| Dispositivi | iPhone, iPad |
| Xcode | 27 o successivo (verificato con **27.2**) |
| Swift | 6, concorrenza stretta (`complete`) |
| Generatore del progetto | [XcodeGen](https://github.com/yonaskolb/XcodeGen) |
| Dipendenze | [`AppEntitlements`](https://github.com/wiedem/app-entitlements) 2.x (Swift Package Manager) |

## Installazione

1. Apri la [pagina delle build](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml), scegli l'ultima esecuzione riuscita e scarica l'artefatto **Scylla-Unsigned-IPA**.
2. Firma l'IPA con il tuo strumento di sideload. Per attivare il JIT la firma deve includere `get-task-allow`.
3. Installa e apri Scylla.

> [!NOTE]
> L'IPA prodotto dalla CI non è firmato e non si installa così com'è. Il bundle identifier è `com.iamgasgass.scylla`: rispetto alla vecchia Gass iManager (`com.iamgasgass.gassimanager`) iOS lo installa come app nuova; la precedente si può eliminare.

## Compilare

```bash
brew install xcodegen
./Scripts/generate-project.sh
open Scylla.xcodeproj
```

Seleziona un iPhone con iOS 26 o successivo e premi **Run** (⌘R). Da terminale:

```bash
# build per il simulatore
xcodebuild build -project Scylla.xcodeproj -scheme Scylla \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# unit test
xcodebuild test -project Scylla.xcodeproj -scheme Scylla \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

La prima risoluzione dei pacchetti Swift richiede la rete.

| Identificativo | Valore |
| --- | --- |
| App, progetto, target, modulo | `Scylla` |
| Bundle identifier | `com.iamgasgass.scylla` |
| Test | `com.iamgasgass.scylla.tests` |
| Versione | `1.1.0` (build `2`) |

`Scylla/Scylla.entitlements` è volutamente vuoto: il progetto non presume capability come APNs, iCloud o App Groups. Abilita quelle che ti servono in Xcode e firma con il tuo Team ID.

## Integrazione continua

Il workflow [`build.yml`](.github/workflows/build.yml) gira sul runner GitHub **`xcode-27`** a ogni push su `main`, a ogni pull request e su richiesta:

1. sceglie **automaticamente l'Xcode stabile più recente** installato (oggi 27.2; beta e RC esclusi) e fallisce se fosse più vecchio di Xcode 27;
2. genera `Scylla.xcodeproj` con XcodeGen e compila la configurazione `Release` per `generic/platform=iOS`;
3. verifica nome, bundle identifier, versioni, **icona compilata nel bundle** e launch screen;
4. crea e carica `Scylla-Unsigned.ipa`;
5. esegue gli **unit test** sul simulatore iPhone numerato più recente con iOS 26 o successivo;
6. carica i log di build e test e scrive nel riepilogo della run toolchain e risultati dei test.

## Icona

<p align="center"><img src="Design/Readme/icon-variants.png" width="600" alt="Le tre varianti dell'icona: principale, scura e tinted"></p>
<p align="center"><sub>Principale · Scura · Tinted</sub></p>

Un drago marino verde acqua, con creste viola, fauci aperte e lingua biforcuta, emerge dalle onde avvolto attorno a un fulmine: il JIT. Le tre varianti richieste da iOS sono generate dall'illustrazione sorgente [`Scylla-icon-source.jpg`](Design/Icon/Scylla-icon-source.jpg): principale (RGB senza trasparenza, come richiede Apple), scura (l'illustrazione nasce già su fondo scuro) e tinted (scala di grigi a contrasto esteso).

```bash
python3 Design/Icon/make_icons.py   # rigenera AppIcon, AppMark e le immagini del README (richiede Pillow)
```

## Struttura del progetto

```text
.
├── .github/workflows/build.yml       CI: Xcode più recente, IPA, verifiche, unit test
├── Design/
│   ├── Icon/                         illustrazione sorgente e generatore dell'icona
│   └── Readme/                       immagini di questo README
├── Scylla/
│   ├── ScyllaApp.swift
│   ├── Scylla.entitlements
│   ├── Models/
│   │   ├── EntitlementDefinition.swift
│   │   └── JITModels.swift           flag di firma, verdetto, rapporto
│   ├── Services/
│   │   ├── EntitlementCatalog.swift
│   │   ├── EntitlementScanner.swift
│   │   ├── JITActivation.swift       richiesta di attivazione a StikDebug
│   │   ├── JITDetector.swift         letture di basso livello (csops, sysctl)
│   │   └── JITMonitor.swift          rilevamento automatico
│   ├── Views/
│   │   ├── RootView.swift            schede JIT ed Entitlement
│   │   ├── JITView.swift
│   │   ├── JITComponents.swift
│   │   ├── EntitlementsView.swift
│   │   ├── EntitlementRow.swift
│   │   ├── AboutView.swift
│   │   ├── GlassButtonStyle.swift    stile unico dei pulsanti Liquid Glass
│   │   └── AppGlassBackground.swift
│   └── Resources/Assets.xcassets     icona, logo, colore d'accento
├── ScyllaTests/
│   ├── EntitlementCatalogTests.swift
│   └── JITDetectorTests.swift        verdetti, flag, URL di attivazione, controlli reali
├── Scripts/generate-project.sh
├── project.yml                       definizione del progetto per XcodeGen
└── LICENSE
```

## Privacy

Tutto avviene sul dispositivo: nessun server, nessun analytics, nessuna telemetria. Il rapporto JIT lascia l'app solo se lo condividi tu.

## Licenza

Distribuito con licenza [MIT](LICENSE). La dipendenza [`AppEntitlements`](https://github.com/wiedem/app-entitlements) mantiene la propria licenza MIT e resta attribuita al suo autore.
