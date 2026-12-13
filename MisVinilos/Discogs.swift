import Foundation
import Security

// Busca ediciones de vinilo en Discogs: recopilatorios, ediciones antiguas o de otros países
// que no están en Apple Music. Necesita una clave personal gratuita (se pone en Ajustes).
enum Discogs {
    static var conectado: Bool { !(Llavero.leer() ?? "").isEmpty }

    enum Fallo: LocalizedError {
        case sinClave, claveIncorrecta, demasiadasPeticiones, servidor

        var errorDescription: String? {
            switch self {
            case .sinClave: return "Conecta Discogs en Ajustes para buscar ahí."
            case .claveIncorrecta: return "Discogs no acepta la clave. Revísala en Ajustes."
            case .demasiadasPeticiones: return "Demasiadas búsquedas seguidas en Discogs. Espera un minuto."
            case .servidor: return "Discogs no responde ahora mismo. Inténtalo más tarde."
            }
        }
    }

    /// Todo lo que hace falta para guardar una edición concreta.
    struct Ficha: Sendable {
        let canciones: [Cancion]
        let portada: URL?
        let anio: String
        let genero: String
        let sello: String
        let pais: String
        let enlace: URL?
    }

    /// Comprueba que la clave funciona y devuelve tu nombre de usuario en Discogs.
    static func comprobar(clave: String) async throws -> String {
        let yo: Identidad = try await pedir("oauth/identity", [], clave: clave)
        return yo.username ?? "tu cuenta"
    }

    /// Busca ediciones en vinilo por nombre o artista.
    static func buscar(_ texto: String) async throws -> [DiscoEncontrado] {
        let respuesta: Busqueda = try await pedir("database/search", [
            URLQueryItem(name: "q", value: texto),
            URLQueryItem(name: "type", value: "release"),
            URLQueryItem(name: "format", value: "Vinyl"),
            URLQueryItem(name: "per_page", value: "25"),
        ])
        return respuesta.results.compactMap(convertir)
    }

    /// Busca una edición por su código de barras.
    static func buscarPorCodigo(_ codigo: String) async throws -> [DiscoEncontrado] {
        var variantes = [codigo]
        if codigo.count == 13, codigo.hasPrefix("0") { variantes.append(String(codigo.dropFirst())) }
        for variante in variantes {
            let respuesta: Busqueda = try await pedir("database/search", [
                URLQueryItem(name: "barcode", value: variante),
                URLQueryItem(name: "type", value: "release"),
                URLQueryItem(name: "per_page", value: "10"),
            ])
            let discos = respuesta.results.compactMap(convertir)
            if !discos.isEmpty { return discos }
        }
        return []
    }

    /// Pide la ficha completa de una edición: canciones (con su cara), portada grande, sello…
    static func ficha(_ id: Int) async throws -> Ficha {
        let r: Edicion = try await pedir("releases/\(id)", [])

        var canciones: [Cancion] = []
        for pista in r.tracklist ?? [] where (pista.tipo ?? "track") == "track" {
            guard let titulo = pista.title?.trimmingCharacters(in: .whitespaces), !titulo.isEmpty else { continue }
            let posicion = (pista.position ?? "").trimmingCharacters(in: .whitespaces)
            canciones.append(Cancion(
                id: canciones.count + 1,
                numero: canciones.count + 1,
                disco: 1,
                titulo: titulo,
                duracionMs: milisegundos(pista.duration),
                previewURL: nil,
                posicion: posicion.isEmpty ? nil : posicion
            ))
        }

        let imagenes = r.images ?? []
        let principal = imagenes.first(where: { $0.type == "primary" }) ?? imagenes.first
        var sello = ""
        if let primero = r.labels?.first {
            let partes: [String?] = [primero.name.map { limpiarNombre($0) }, primero.catno]
            sello = partes
                .compactMap { $0 }
                .filter { !$0.isEmpty && $0.lowercased() != "none" }
                .joined(separator: " · ")
        }

        return Ficha(
            canciones: canciones,
            portada: principal?.uri.flatMap { URL(string: $0) },
            anio: r.year.map { $0.valor == "0" ? "" : $0.valor } ?? "",
            genero: (r.styles?.first ?? r.genres?.first) ?? "",
            sello: sello,
            pais: traducirPais(r.country ?? ""),
            enlace: r.uri.flatMap { URL(string: $0) }
        )
    }

    // MARK: - Detalles internos

    private static func pedir<T: Decodable>(_ ruta: String, _ parametros: [URLQueryItem], clave: String? = nil) async throws -> T {
        guard let token = clave ?? Llavero.leer(), !token.isEmpty else { throw Fallo.sinClave }
        guard var componentes = URLComponents(string: "https://api.discogs.com/\(ruta)") else { throw URLError(.badURL) }
        componentes.queryItems = parametros + [URLQueryItem(name: "token", value: token)]
        guard let url = componentes.url else { throw URLError(.badURL) }

        var peticion = URLRequest(url: url)
        peticion.setValue("MisVinilos/1.0", forHTTPHeaderField: "User-Agent")
        peticion.setValue("application/vnd.discogs.v2.discogs+json", forHTTPHeaderField: "Accept")

        let (datos, respuesta) = try await URLSession.shared.data(for: peticion)
        if let http = respuesta as? HTTPURLResponse {
            switch http.statusCode {
            case 200..<300: break
            case 401, 403: throw Fallo.claveIncorrecta
            case 429: throw Fallo.demasiadasPeticiones
            default: throw Fallo.servidor
            }
        }
        return try JSONDecoder().decode(T.self, from: datos)
    }

    private static func convertir(_ r: Resultado) -> DiscoEncontrado? {
        guard let tituloCompleto = r.title, !tituloCompleto.isEmpty else { return nil }
        // Discogs escribe el título como "Artista - Disco".
        let partes = tituloCompleto.components(separatedBy: " - ")
        let artista = partes.count > 1 ? limpiarNombre(partes[0]) : ""
        let titulo = partes.count > 1 ? partes.dropFirst().joined(separator: " - ") : tituloCompleto
        return DiscoEncontrado(
            fuente: .discogs,
            idFuente: r.id,
            titulo: titulo,
            artista: artista.isEmpty ? "Varios" : artista,
            portadaURL: r.coverImage.flatMap { URL(string: $0) },
            miniaturaURL: r.thumb.flatMap { URL(string: $0) },
            anio: r.year.map { $0.valor == "0" ? "" : $0.valor } ?? "",
            genero: r.style?.first ?? r.genre?.first ?? "",
            sello: r.label?.first.map(limpiarNombre) ?? "",
            pais: traducirPais(r.country ?? ""),
            numeroCanciones: 0,
            enlace: r.uri.flatMap { URL(string: "https://www.discogs.com" + $0) }
        )
    }

    /// Discogs añade "(2)" o "*" a algunos nombres para distinguirlos; los quitamos.
    private static func limpiarNombre(_ nombre: String) -> String {
        nombre
            .replacingOccurrences(of: #"\s\(\d+\)$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    /// Convierte "2:43" o "1:02:03" en milisegundos.
    private static func milisegundos(_ texto: String?) -> Int {
        let partes = (texto ?? "").split(separator: ":").compactMap { Int($0) }
        guard !partes.isEmpty else { return 0 }
        return partes.reduce(0) { $0 * 60 + $1 } * 1000
    }

    private static func traducirPais(_ pais: String) -> String {
        let nombres = [
            "Spain": "España", "US": "EE. UU.", "UK": "Reino Unido", "Europe": "Europa",
            "Germany": "Alemania", "France": "Francia", "Italy": "Italia", "Netherlands": "Países Bajos",
            "Portugal": "Portugal", "Mexico": "México", "Argentina": "Argentina", "Japan": "Japón",
            "Canada": "Canadá", "Australia": "Australia", "Brazil": "Brasil", "Belgium": "Bélgica",
            "Sweden": "Suecia", "Greece": "Grecia", "Colombia": "Colombia", "Venezuela": "Venezuela",
        ]
        return nombres[pais] ?? pais
    }

    /// Algunos números llegan unas veces como texto y otras como número.
    private struct TextoFlexible: Decodable {
        let valor: String
        init(from decoder: Decoder) throws {
            let contenedor = try decoder.singleValueContainer()
            if let texto = try? contenedor.decode(String.self) { valor = texto }
            else if let numero = try? contenedor.decode(Int.self) { valor = String(numero) }
            else { valor = "" }
        }
    }

    private struct Identidad: Decodable {
        let username: String?
    }

    private struct Busqueda: Decodable {
        let results: [Resultado]
    }

    private struct Resultado: Decodable {
        let id: Int
        let title: String?
        let year: TextoFlexible?
        let country: String?
        let label: [String]?
        let genre: [String]?
        let style: [String]?
        let thumb: String?
        let coverImage: String?
        let uri: String?

        enum CodingKeys: String, CodingKey {
            case id, title, year, country, label, genre, style, thumb, uri
            case coverImage = "cover_image"
        }
    }

    private struct Edicion: Decodable {
        let year: TextoFlexible?
        let country: String?
        let genres: [String]?
        let styles: [String]?
        let labels: [Sello]?
        let tracklist: [Pista]?
        let images: [Imagen]?
        let uri: String?

        struct Sello: Decodable {
            let name: String?
            let catno: String?
        }

        struct Pista: Decodable {
            let position: String?
            let tipo: String?
            let title: String?
            let duration: String?

            enum CodingKeys: String, CodingKey {
                case position, title, duration
                case tipo = "type_"
            }
        }

        struct Imagen: Decodable {
            let type: String?
            let uri: String?
        }
    }
}

// Guarda la clave de Discogs en el llavero del iPhone (el sitio seguro para contraseñas),
// en vez de escribirla en el código.
enum Llavero {
    private static let servicio = "es.marcosvinilos.discogs"

    static func leer() -> String? {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var resultado: AnyObject?
        guard SecItemCopyMatching(consulta as CFDictionary, &resultado) == errSecSuccess,
              let datos = resultado as? Data else { return nil }
        return String(data: datos, encoding: .utf8)
    }

    @discardableResult
    static func guardar(_ valor: String) -> Bool {
        borrar()
        let elemento: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecValueData as String: Data(valor.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        return SecItemAdd(elemento as CFDictionary, nil) == errSecSuccess
    }

    static func borrar() {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
        ]
        _ = SecItemDelete(consulta as CFDictionary)
    }
}
