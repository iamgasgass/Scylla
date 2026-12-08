import SwiftUI

extension View {
    /// Stile unico di tutti i pulsanti di Scylla, identico a «Mostra valori»: capsula
    /// Liquid Glass chiara, etichetta menta, testo `caption` medio.
    ///
    /// Il colore dell'etichetta è impostato sul pulsante stesso, così un
    /// `.foregroundStyle(.secondary)` del contenitore non lo rende grigio.
    func scyllaGlassButton() -> some View {
        buttonStyle(.glass)
            .font(.caption.weight(.medium))
            .foregroundStyle(.mint)
            .tint(.mint)
    }

    /// Pulsante nella barra di navigazione. Su iOS 26 la barra disegna già la propria capsula
    /// Liquid Glass: aggiungere `.buttonStyle(.glass)` sovrapporrebbe un secondo vetro (il
    /// bordo scuro attorno a «i» e «Fine»). Qui resta un solo vetro con l'etichetta menta.
    func scyllaToolbarButton() -> some View {
        foregroundStyle(.mint)
            .tint(.mint)
    }
}
