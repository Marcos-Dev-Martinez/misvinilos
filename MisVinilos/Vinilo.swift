import Foundation
import SwiftData

// Un vinilo de tu colección. SwiftData lo guarda automáticamente en el iPhone.
@Model
final class Vinilo {
    /// Identificador del disco en Apple Music (nil si no viene de ahí).
    var appleId: Int?
    /// Identificador de la edición en Discogs (nil si no viene de ahí).
    var discogsId: Int?
    var titulo: String = ""
    var artista: String = ""
    var anio: String = ""
    var genero: String = ""
    /// La discográfica (o el texto de copyright, donde suele aparecer).
    var sello: String = ""
    /// País de la edición (viene de Discogs).
    var pais: String = ""
    /// Enlace a la portada oficial en internet.
    var portadaURL: String?
    /// La imagen de la portada (descargada de Apple Music o tu propia foto).
    @Attribute(.externalStorage) var portadaDatos: Data?
    /// Enlace para abrir el disco en Apple Music.
    var enlace: String?
    /// La lista de canciones, guardada en formato JSON.
    var cancionesJSON: Data = Data()
    var notas: String = ""
    var fechaAnadido: Date = Date.now

    init(
        titulo: String,
        artista: String,
        anio: String = "",
        genero: String = "",
        sello: String = "",
        appleId: Int? = nil,
        discogsId: Int? = nil,
        pais: String = "",
        portadaURL: String? = nil,
        portadaDatos: Data? = nil,
        enlace: String? = nil,
        canciones: [Cancion] = []
    ) {
        self.titulo = titulo
        self.artista = artista
        self.anio = anio
        self.genero = genero
        self.sello = sello
        self.appleId = appleId
        self.discogsId = discogsId
        self.pais = pais
        self.portadaURL = portadaURL
        self.portadaDatos = portadaDatos
        self.enlace = enlace
        self.cancionesJSON = (try? JSONEncoder().encode(canciones)) ?? Data()
        self.notas = ""
        self.fechaAnadido = Date.now
    }

    /// Las canciones del disco, ya listas para usar.
    var canciones: [Cancion] {
        get { (try? JSONDecoder().decode([Cancion].self, from: cancionesJSON)) ?? [] }
        set { cancionesJSON = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    /// Duración de todo el disco en milisegundos.
    var duracionTotalMs: Int {
        canciones.reduce(0) { $0 + $1.duracionMs }
    }

    /// Sirve para saber si un disco ya está en la colección.
    var claveBusqueda: String {
        Vinilo.clave(titulo: titulo, artista: artista)
    }

    static func clave(titulo: String, artista: String) -> String {
        (titulo + "|" + artista)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es_ES"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// Una canción de un disco.
struct Cancion: Codable, Hashable, Identifiable, Sendable {
    var id: Int
    var numero: Int
    var disco: Int
    var titulo: String
    var duracionMs: Int
    var previewURL: String?
    /// Posición en el vinilo, como "A1" o "B3" (viene de Discogs).
    var posicion: String? = nil

    /// Duración en formato "3:45".
    var duracionTexto: String {
        duracionMs > 0 ? formatoDuracion(duracionMs) : ""
    }
}
