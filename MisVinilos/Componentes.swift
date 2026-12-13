import SwiftUI
import UIKit

// MARK: - Disco de vinilo dibujado

struct DiscoVinilo: View {
    var colorEtiqueta: Color = Tema.etiqueta
    var mostrarEtiqueta = true

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(Color(white: 0.07))
                // Surcos
                ForEach(0..<12, id: \.self) { i in
                    let f = 0.92 - CGFloat(i) * 0.045
                    Circle()
                        .stroke(Color.white.opacity(i.isMultiple(of: 3) ? 0.07 : 0.035), lineWidth: 0.7)
                        .frame(width: d * f, height: d * f)
                }
                // Brillo
                Circle()
                    .fill(AngularGradient(
                        gradient: Gradient(colors: [.clear, .white.opacity(0.13), .clear, .clear, .white.opacity(0.08), .clear]),
                        center: .center,
                        angle: .degrees(30)
                    ))
                if mostrarEtiqueta {
                    Circle().fill(colorEtiqueta).frame(width: d * 0.34, height: d * 0.34)
                    Circle().fill(Tema.papel).frame(width: d * 0.035, height: d * 0.035)
                }
            }
            .frame(width: d, height: d)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - Funda con el disco asomando (para la estantería)

struct FundaConDisco: View {
    let vinilo: Vinilo
    var asomar: CGFloat = 0.12

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.height
            ZStack(alignment: .topLeading) {
                DiscoVinilo()
                    .frame(width: s * 0.94, height: s * 0.94)
                    .offset(x: s * (0.03 + asomar), y: s * 0.03)
                PortadaView(vinilo: vinilo)
                    .frame(width: s, height: s)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 7, y: 5)
            }
        }
        .aspectRatio(1 + asomar, contentMode: .fit)
    }
}

// MARK: - Escena de la ficha: el disco sale de la funda y gira

struct EscenaDisco: View {
    let vinilo: Vinilo
    @State private var fuera = false
    @State private var giro = 0.0
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.height
            ZStack(alignment: .topLeading) {
                DiscoVinilo()
                    .frame(width: s * 0.94, height: s * 0.94)
                    .rotationEffect(.degrees(giro))
                    .offset(x: fuera ? s * 0.42 : s * 0.03, y: s * 0.03)
                PortadaView(vinilo: vinilo)
                    .frame(width: s, height: s)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
            }
        }
        .aspectRatio(1.42, contentMode: .fit)
        .onAppear {
            if reducirMovimiento { fuera = true; return }
            withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.15)) { fuera = true }
            withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) { giro = 360 }
        }
    }
}

// MARK: - El contador: un disco con tu número de vinilos en la etiqueta

struct ContadorVinilo: View {
    let cantidad: Int
    @State private var giro = 0.0
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            let e = d * 0.48
            ZStack {
                DiscoVinilo(mostrarEtiqueta: false)
                ZStack {
                    Circle().fill(Tema.etiqueta)
                    TextoCircular(
                        texto: "COLECCIÓN DE MARCOS · 33⅓ RPM · ESTÉREO · ",
                        radio: e * 0.40,
                        tamano: max(5, e * 0.075)
                    )
                    .rotationEffect(.degrees(giro))
                    VStack(spacing: 0) {
                        Text("\(cantidad)")
                            .font(.system(size: e * 0.36, weight: .black).width(.condensed))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(cantidad)))
                        Text(cantidad == 1 ? "VINILO" : "VINILOS")
                            .font(.system(size: max(7, e * 0.09), weight: .bold))
                            .tracking(1.2)
                    }
                }
                .foregroundStyle(.white)
                .frame(width: e, height: e)
                .clipShape(Circle())
            }
            .frame(width: d, height: d)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.spring(duration: 0.4), value: cantidad)
        .onAppear {
            guard !reducirMovimiento else { return }
            withAnimation(.linear(duration: 24).repeatForever(autoreverses: false)) { giro = 360 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cantidad) vinilos en tu colección")
    }
}

/// Texto escrito alrededor de un círculo, como en la etiqueta de un disco.
struct TextoCircular: View {
    let texto: String
    let radio: CGFloat
    let tamano: CGFloat

    var body: some View {
        let letras = Array(texto)
        ZStack {
            ForEach(letras.indices, id: \.self) { i in
                Text(String(letras[i]))
                    .font(.system(size: tamano, weight: .bold))
                    .offset(y: -radio)
                    .rotationEffect(.degrees(Double(i) / Double(letras.count) * 360))
            }
        }
    }
}

// MARK: - Portada (imagen guardada, imagen de internet o portada dibujada)

struct PortadaView: View {
    let datos: Data?
    let url: URL?
    let titulo: String
    let artista: String
    let claveCache: String

    init(vinilo: Vinilo) {
        datos = vinilo.portadaDatos
        url = vinilo.portadaURL.flatMap { URL(string: $0) }
        titulo = vinilo.titulo
        artista = vinilo.artista
        claveCache = "\(vinilo.persistentModelID.hashValue)-\(vinilo.portadaDatos?.count ?? 0)"
    }

    init(disco: DiscoEncontrado) {
        datos = nil
        url = disco.miniaturaURL ?? disco.portadaURL
        titulo = disco.titulo
        artista = disco.artista
        claveCache = ""
    }

    var body: some View {
        Color.clear
            .overlay { contenido }
            .clipped()
    }

    @ViewBuilder private var contenido: some View {
        if let datos, let imagen = CacheImagenes.imagen(datos: datos, clave: claveCache) {
            Image(uiImage: imagen).resizable().scaledToFill()
        } else if let url {
            AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.2))) { fase in
                switch fase {
                case .success(let imagen):
                    imagen.resizable().scaledToFill()
                case .failure:
                    PortadaGenerada(titulo: titulo, artista: artista)
                case .empty:
                    PortadaGenerada(titulo: titulo, artista: artista).overlay { ProgressView().tint(.white) }
                @unknown default:
                    PortadaGenerada(titulo: titulo, artista: artista)
                }
            }
        } else {
            PortadaGenerada(titulo: titulo, artista: artista)
        }
    }
}

/// Portada dibujada para los discos sin imagen.
struct PortadaGenerada: View {
    let titulo: String
    let artista: String

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            ZStack(alignment: .bottomLeading) {
                Tema.etiqueta
                Circle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: s * 0.6, height: s * 0.6)
                    .position(x: s * 0.72, y: s * 0.28)
                VStack(alignment: .leading, spacing: s * 0.02) {
                    Text(artista.uppercased())
                        .font(.system(size: max(7, s * 0.065), weight: .bold))
                        .tracking(0.6)
                        .opacity(0.85)
                        .lineLimit(2)
                    Text(titulo.uppercased())
                        .font(.system(size: max(9, s * 0.13), weight: .black).width(.condensed))
                        .lineLimit(4)
                        .minimumScaleFactor(0.5)
                }
                .foregroundStyle(.white)
                .padding(s * 0.09)
            }
        }
    }
}

/// Guarda en memoria las portadas ya abiertas para que la estantería vaya fluida.
enum CacheImagenes {
    static let cache = NSCache<NSString, UIImage>()

    static func imagen(datos: Data, clave: String) -> UIImage? {
        let k = clave as NSString
        if let guardada = cache.object(forKey: k) { return guardada }
        guard let imagen = UIImage(data: datos) else { return nil }
        cache.setObject(imagen, forKey: k)
        return imagen
    }
}

// MARK: - Cámara

struct CamaraView: UIViewControllerRepresentable {
    var alHacerFoto: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    final class Coordinador: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let padre: CamaraView
        init(_ padre: CamaraView) { self.padre = padre }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let imagen = info[.originalImage] as? UIImage {
                padre.alHacerFoto(imagen)
            }
            padre.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            padre.dismiss()
        }
    }
}

extension UIImage {
    /// Reduce la foto para que ocupe poco (por defecto, 800 px como máximo).
    func reducida(maximo: CGFloat = 800) -> UIImage {
        let escala = min(1, maximo / max(size.width, size.height))
        guard escala < 1 else { return self }
        let nuevo = CGSize(width: size.width * escala, height: size.height * escala)
        let formato = UIGraphicsImageRendererFormat.default()
        formato.scale = 1
        return UIGraphicsImageRenderer(size: nuevo, format: formato).image { _ in
            draw(in: CGRect(origin: .zero, size: nuevo))
        }
    }
}

/// Coloca vistas en filas que saltan de línea (para las etiquetas de la ficha).
struct Fluir: Layout {
    var espacio: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ancho = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, alturaFila: CGFloat = 0, anchoMax: CGFloat = 0
        for vista in subviews {
            let t = vista.sizeThatFits(.unspecified)
            if x > 0 && x + t.width > ancho {
                x = 0
                y += alturaFila + espacio
                alturaFila = 0
            }
            x += t.width + espacio
            alturaFila = max(alturaFila, t.height)
            anchoMax = max(anchoMax, x - espacio)
        }
        return CGSize(width: proposal.width ?? anchoMax, height: y + alturaFila)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, alturaFila: CGFloat = 0
        for vista in subviews {
            let t = vista.sizeThatFits(.unspecified)
            if x > bounds.minX && x + t.width > bounds.maxX {
                x = bounds.minX
                y += alturaFila + espacio
                alturaFila = 0
            }
            vista.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(t))
            x += t.width + espacio
            alturaFila = max(alturaFila, t.height)
        }
    }
}
