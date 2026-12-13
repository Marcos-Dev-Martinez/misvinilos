import SwiftUI
import SwiftData

// Punto de entrada de la app.
// `.modelContainer` crea la base de datos donde se guardan tus vinilos.
// Se queda guardada en el iPhone aunque cierres la app.
@main
struct MisVinilosApp: App {
    var body: some Scene {
        WindowGroup {
            ColeccionView()
                .tint(Tema.etiqueta)
        }
        .modelContainer(for: Vinilo.self)
    }
}
