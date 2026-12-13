import UIKit
import Vision

// Lee una foto de un disco con el sistema de visión del iPhone (funciona sin internet):
// - el código de barras de la contraportada, si aparece
// - el texto de la portada (artista, título…), ordenado de más grande a más pequeño
enum LectorFoto {
    struct Lectura {
        var codigoBarras: String?
        var textos: [String]
    }

    static func analizar(_ imagen: UIImage) async -> Lectura {
        guard let cgImage = imagen.cgImage else { return Lectura(codigoBarras: nil, textos: []) }
        let orientacion = orientacionVision(imagen.imageOrientation)

        return await withCheckedContinuation { continuacion in
            DispatchQueue.global(qos: .userInitiated).async {
                let peticionTexto = VNRecognizeTextRequest()
                peticionTexto.recognitionLevel = .accurate
                peticionTexto.usesLanguageCorrection = true
                peticionTexto.recognitionLanguages = ["es-ES", "en-US"]

                let peticionCodigo = VNDetectBarcodesRequest()
                peticionCodigo.symbologies = [.ean13, .ean8, .upce]

                let manejador = VNImageRequestHandler(cgImage: cgImage, orientation: orientacion, options: [:])
                try? manejador.perform([peticionTexto, peticionCodigo])

                let codigo = peticionCodigo.results?.first?.payloadStringValue
                let textos = (peticionTexto.results ?? [])
                    .sorted { $0.boundingBox.height > $1.boundingBox.height }
                    .compactMap { $0.topCandidates(1).first?.string }

                continuacion.resume(returning: Lectura(codigoBarras: codigo, textos: textos))
            }
        }
    }

    /// Con el texto leído prepara varias búsquedas, de la más probable a la menos.
    static func consultas(desde textos: [String]) -> [String] {
        let ignorar: Set<String> = [
            "stereo", "mono", "lp", "vinyl", "vinilo", "33", "45", "rpm", "33 rpm", "33⅓",
            "remastered", "remaster", "180g", "180 g", "parental advisory", "explicit content",
            "side a", "side b", "cara a", "cara b", "high fidelity", "hi-fi",
        ]
        var unicos: [String] = []
        for linea in textos {
            let limpia = linea.trimmingCharacters(in: .whitespacesAndNewlines)
            let letras = limpia.filter { $0.isLetter }.count
            guard letras >= 2, !ignorar.contains(limpia.lowercased()) else { continue }
            if !unicos.contains(where: { $0.caseInsensitiveCompare(limpia) == .orderedSame }) {
                unicos.append(limpia)
            }
        }
        let principales = Array(unicos.prefix(4))
        guard !principales.isEmpty else { return [] }

        var resultado: [String] = []
        if principales.count >= 2 { resultado.append(principales.prefix(2).joined(separator: " ")) }
        if principales.count >= 3 { resultado.append(principales.prefix(3).joined(separator: " ")) }
        resultado.append(contentsOf: principales)

        var vistos = Set<String>()
        return resultado.filter { vistos.insert($0.lowercased()).inserted }
    }

    private static func orientacionVision(_ o: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch o {
        case .up: return .up
        case .upMirrored: return .upMirrored
        case .down: return .down
        case .downMirrored: return .downMirrored
        case .left: return .left
        case .leftMirrored: return .leftMirrored
        case .right: return .right
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
