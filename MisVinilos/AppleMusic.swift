import Foundation

// De dónde viene un disco encontrado.
enum Fuente: String, Sendable {
    case appleMusic
    case discogs
}

// Un disco encontrado en Apple Music o en Discogs (todavía no está en tu colección).
struct DiscoEncontrado: Identifiable, Hashable, Sendable {
    let fuente: Fuente
    /// Identificador del disco dentro de su fuente.
    let idFuente: Int
    let titulo: String
    let artista: String
    /// Portada grande (para guardar).
    let portadaURL: URL?
    /// Portada pequeña (para la lista de resultados).
    let miniaturaURL: URL?
    let anio: String
    let genero: String
    let sello: String
    let pais: String
    let numeroCanciones: Int
    let enlace: URL?

    var id: String { "\(fuente.rawValue)-\(idFuente)" }
}

// Busca discos, portadas y canciones en el catálogo público de Apple Music.
// Es gratis y no necesita cuenta de desarrollador (unas 20 búsquedas por minuto como máximo).
enum AppleMusic {
    private static let pais = "es"

    /// Busca discos por nombre o artista.
    static func buscar(_ texto: String) async throws -> [DiscoEncontrado] {
        let items = try await pedir("search", [
            URLQueryItem(name: "term", value: texto),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "album"),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "country", value: pais),
        ])
        return items.compactMap(convertir)
    }

    /// Busca un disco por su código de barras (UPC / EAN).
    static func buscarPorCodigo(_ codigo: String) async throws -> [DiscoEncontrado] {
        var variantes = [codigo]
        // Los códigos UPC de 12 cifras a veces se leen como EAN de 13 con un 0 delante.
        if codigo.count == 13, codigo.hasPrefix("0") { variantes.append(String(codigo.dropFirst())) }
        for variante in variantes {
            let items = try await pedir("lookup", [
                URLQueryItem(name: "upc", value: variante),
                URLQueryItem(name: "country", value: pais),
            ])
            let discos = items.compactMap(convertir)
            if !discos.isEmpty { return discos }
        }
        return []
    }

    /// Devuelve las canciones de un disco, en orden.
    static func canciones(deDisco id: Int) async throws -> [Cancion] {
        let items = try await pedir("lookup", [
            URLQueryItem(name: "id", value: String(id)),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "200"),
            URLQueryItem(name: "country", value: pais),
        ])
        return items
            .filter { $0.wrapperType == "track" }
            .compactMap { item -> Cancion? in
                guard let trackId = item.trackId, let nombre = item.trackName else { return nil }
                return Cancion(
                    id: trackId,
                    numero: item.trackNumber ?? 0,
                    disco: item.discNumber ?? 1,
                    titulo: nombre,
                    duracionMs: item.trackTimeMillis ?? 0,
                    previewURL: item.previewUrl
                )
            }
            .sorted { ($0.disco, $0.numero) < ($1.disco, $1.numero) }
    }

    /// Descarga una imagen (la portada). Devuelve nil si falla.
    static func descargar(_ url: URL?) async -> Data? {
        guard let url else { return nil }
        do {
            let (datos, respuesta) = try await URLSession.shared.data(from: url)
            if let http = respuesta as? HTTPURLResponse, http.statusCode != 200 { return nil }
            return datos
        } catch {
            return nil
        }
    }

    // MARK: - Detalles internos

    private static func pedir(_ ruta: String, _ parametros: [URLQueryItem]) async throws -> [Item] {
        guard var componentes = URLComponents(string: "https://itunes.apple.com/\(ruta)") else {
            throw URLError(.badURL)
        }
        componentes.queryItems = parametros
        guard let url = componentes.url else { throw URLError(.badURL) }
        let (datos, respuesta) = try await URLSession.shared.data(from: url)
        if let http = respuesta as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Respuesta.self, from: datos).results
    }

    private static func convertir(_ item: Item) -> DiscoEncontrado? {
        guard item.wrapperType == "collection",
              let id = item.collectionId,
              let titulo = item.collectionName else { return nil }
        // Apple da la portada en 100x100; cambiando el tamaño en la dirección la pedimos en 600x600.
        let portada = item.artworkUrl100
            .map { $0.replacingOccurrences(of: "100x100bb", with: "600x600bb") }
            .flatMap { URL(string: $0) }
        return DiscoEncontrado(
            fuente: .appleMusic,
            idFuente: id,
            titulo: titulo,
            artista: item.artistName ?? "Desconocido",
            portadaURL: portada,
            miniaturaURL: item.artworkUrl100.flatMap { URL(string: $0) },
            anio: item.releaseDate.map { String($0.prefix(4)) } ?? "",
            genero: item.primaryGenreName ?? "",
            sello: item.copyright ?? "",
            pais: "",
            numeroCanciones: item.trackCount ?? 0,
            enlace: item.collectionViewUrl.flatMap { URL(string: $0) }
        )
    }

    private struct Respuesta: Decodable {
        let results: [Item]
    }

    private struct Item: Decodable {
        let wrapperType: String?
        let collectionId: Int?
        let collectionName: String?
        let artistName: String?
        let artworkUrl100: String?
        let releaseDate: String?
        let primaryGenreName: String?
        let copyright: String?
        let trackCount: Int?
        let collectionViewUrl: String?
        let trackId: Int?
        let trackName: String?
        let trackNumber: Int?
        let discNumber: Int?
        let trackTimeMillis: Int?
        let previewUrl: String?
    }
}
