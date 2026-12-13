import SwiftUI
import SwiftData
import PhotosUI
import AVFoundation
import Observation

// La ficha de un disco: portada, canciones, datos y tus notas.
struct DetalleView: View {
    @Bindable var vinilo: Vinilo
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    @State private var reproductor = Reproductor()
    @State private var cargando = false
    @State private var confirmarBorrado = false
    @State private var fotoElegida: PhotosPickerItem?
    @State private var mostrarCamara = false

    var body: some View {
        let canciones = vinilo.canciones
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                EscenaDisco(vinilo: vinilo)
                    .padding(.top, 4)
                    .padding(.bottom, 26)
                    .padding(.trailing, 12)

                Text(vinilo.titulo.uppercased())
                    .font(Tema.titular(46))
                    .foregroundStyle(Tema.tinta)
                    .fixedSize(horizontal: false, vertical: true)
                Text(vinilo.artista)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Tema.tinta)
                    .padding(.top, 4)
                    .padding(.bottom, 12)

                etiquetas(canciones: canciones)

                if !vinilo.sello.isEmpty {
                    Text(vinilo.sello)
                        .font(.footnote)
                        .foregroundStyle(Tema.suave)
                        .padding(.top, 10)
                }

                seccionCanciones(canciones)
                seccionNotas
                seccionAcciones

                Text("Añadido el \(vinilo.fechaAnadido.formatted(date: .long, time: .omitted))")
                    .font(.footnote)
                    .foregroundStyle(Tema.suave)
                    .padding(.top, 28)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.papel.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task { await completarSiFalta() }
        .onDisappear { reproductor.parar() }
        .confirmationDialog("¿Eliminar «\(vinilo.titulo)»?", isPresented: $confirmarBorrado, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) { borrar() }
        } message: {
            Text("Se quitará de tu colección y no se puede deshacer.")
        }
        .fullScreenCover(isPresented: $mostrarCamara) {
            CamaraView { imagen in ponerFoto(imagen) }
                .ignoresSafeArea()
        }
        .onChange(of: fotoElegida) { _, item in
            guard let item else { return }
            Task {
                if let datos = try? await item.loadTransferable(type: Data.self), let imagen = UIImage(data: datos) {
                    ponerFoto(imagen)
                }
                fotoElegida = nil
            }
        }
    }

    // MARK: - Partes de la ficha

    private func etiquetas(canciones: [Cancion]) -> some View {
        var lista: [String] = []
        if !vinilo.anio.isEmpty { lista.append(vinilo.anio) }
        if !vinilo.genero.isEmpty { lista.append(vinilo.genero) }
        if !vinilo.pais.isEmpty { lista.append(vinilo.pais) }
        if !canciones.isEmpty {
            lista.append("\(canciones.count) canciones · \(formatoDuracion(vinilo.duracionTotalMs))")
        }
        let disposicion = Fluir(espacio: 6)
        return disposicion {
            ForEach(lista, id: \.self) { texto in
                Text(texto)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tinta)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Tema.superficie, in: Capsule())
                    .overlay(Capsule().stroke(Tema.linea))
            }
        }
    }

    private func tituloSeccion(_ texto: String) -> some View {
        Text(texto)
            .font(.caption.weight(.bold))
            .tracking(1.4)
            .foregroundStyle(Tema.suave)
            .padding(.top, 30)
            .padding(.bottom, 8)
    }

    @ViewBuilder
    private func seccionCanciones(_ canciones: [Cancion]) -> some View {
        tituloSeccion("CANCIONES")
        if canciones.isEmpty {
            if cargando {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Buscando las canciones…").foregroundStyle(Tema.suave)
                }
            } else {
                Text(textoSinCanciones)
                    .foregroundStyle(Tema.suave)
            }
        } else {
            let grupos = agrupar(canciones)
            ForEach(grupos) { grupo in
                if grupo.mostrarCabecera {
                    HStack(alignment: .firstTextBaseline) {
                        Text(grupo.titulo)
                            .font(Tema.titular(24))
                            .foregroundStyle(Tema.tinta)
                        Spacer()
                        Text(formatoDuracion(grupo.canciones.reduce(0) { $0 + $1.duracionMs }))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Tema.suave)
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .overlay(alignment: .bottom) { Rectangle().fill(Tema.tinta).frame(height: 2) }
                }
                ForEach(grupo.canciones) { cancion in
                    FilaCancion(cancion: cancion, sonando: reproductor.sonando == cancion.id) {
                        reproductor.alternar(cancion)
                    }
                }
            }
            if canciones.contains(where: { $0.previewURL != nil }) {
                Text("Toca una canción para escuchar 30 segundos.")
                    .font(.footnote)
                    .foregroundStyle(Tema.suave)
                    .padding(.top, 8)
            }
        }
    }

    private var seccionNotas: some View {
        VStack(alignment: .leading, spacing: 0) {
            tituloSeccion("MIS NOTAS")
            TextField("Dónde lo compraste, en qué estado está, si es una primera edición…", text: $vinilo.notas, axis: .vertical)
                .lineLimit(3...8)
                .padding(12)
                .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Tema.linea))
        }
    }

    private var seccionAcciones: some View {
        VStack(alignment: .leading, spacing: 10) {
            tituloSeccion("MÁS")
            if let enlace = vinilo.enlace, let url = URL(string: enlace) {
                let esDiscogs = url.host?.contains("discogs") ?? false
                Link(destination: url) {
                    Label(esDiscogs ? "Ver esta edición en Discogs" : "Abrir en Apple Music",
                          systemImage: esDiscogs ? "opticaldisc" : "music.note")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
            }
            Menu {
                Button {
                    mostrarCamara = true
                } label: {
                    Label("Hacer foto", systemImage: "camera")
                }
                .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                PhotosPicker(selection: $fotoElegida, matching: .images) {
                    Label("Elegir de la galería", systemImage: "photo")
                }
            } label: {
                Label("Poner foto de mi disco", systemImage: "camera.on.rectangle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            Button(role: .destructive) {
                confirmarBorrado = true
            } label: {
                Label("Eliminar de mi colección", systemImage: "trash")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .tint(Tema.peligro)
        }
    }

    // MARK: - Acciones

    private var textoSinCanciones: String {
        if vinilo.appleId == nil && vinilo.discogsId == nil {
            return "Este disco lo añadiste a mano, así que no tengo su lista de canciones."
        }
        if vinilo.discogsId != nil && !Discogs.conectado {
            return "Conecta Discogs en Ajustes para ver las canciones de esta edición."
        }
        return "No he podido traer la lista de canciones. Comprueba tu conexión y vuelve a abrir el disco."
    }

    /// Agrupa las canciones por caras (A, B…) si vienen de Discogs, o por discos si es un álbum doble.
    private func agrupar(_ canciones: [Cancion]) -> [GrupoCanciones] {
        let porCaras = canciones.allSatisfy { $0.posicion?.first?.isLetter == true }
        if porCaras {
            var grupos: [GrupoCanciones] = []
            for cancion in canciones {
                let cara = String((cancion.posicion ?? "A").prefix(1)).uppercased()
                if let i = grupos.firstIndex(where: { $0.id == cara }) {
                    grupos[i].canciones.append(cancion)
                } else {
                    grupos.append(GrupoCanciones(id: cara, titulo: "CARA \(cara)", canciones: [cancion], mostrarCabecera: true))
                }
            }
            return grupos
        }
        let porDisco = Dictionary(grouping: canciones, by: { $0.disco }).sorted { $0.key < $1.key }
        let varios = porDisco.count > 1
        return porDisco.map { par in
            GrupoCanciones(id: "disco-\(par.key)", titulo: "DISCO \(par.key)", canciones: par.value, mostrarCabecera: varios)
        }
    }

    /// Si al disco le faltan las canciones o la portada, las vuelve a pedir (a Apple Music o a Discogs).
    @MainActor
    private func completarSiFalta() async {
        if vinilo.canciones.isEmpty {
            if let id = vinilo.appleId {
                cargando = true
                if let lista = try? await AppleMusic.canciones(deDisco: id), !lista.isEmpty {
                    vinilo.canciones = lista
                }
                cargando = false
            } else if let id = vinilo.discogsId, Discogs.conectado {
                cargando = true
                if let ficha = try? await Discogs.ficha(id) {
                    if !ficha.canciones.isEmpty { vinilo.canciones = ficha.canciones }
                    if vinilo.sello.isEmpty { vinilo.sello = ficha.sello }
                    if vinilo.pais.isEmpty { vinilo.pais = ficha.pais }
                }
                cargando = false
            }
        }
        if vinilo.portadaDatos == nil, let texto = vinilo.portadaURL, let url = URL(string: texto) {
            if let datos = await AppleMusic.descargar(url) { vinilo.portadaDatos = datos }
        }
    }

    private func ponerFoto(_ imagen: UIImage) {
        if let datos = imagen.reducida(maximo: 800).jpegData(compressionQuality: 0.85) {
            vinilo.portadaDatos = datos
        }
    }

    private func borrar() {
        reproductor.parar()
        let aBorrar = vinilo
        dismiss()
        // Esperamos a que se cierre la ficha antes de borrar el disco.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            contexto.delete(aBorrar)
        }
    }
}

// Un grupo de canciones: una cara del vinilo (A, B…) o un disco de un álbum doble.
struct GrupoCanciones: Identifiable {
    let id: String
    let titulo: String
    var canciones: [Cancion]
    let mostrarCabecera: Bool
}

// Una fila de la lista de canciones.
struct FilaCancion: View {
    let cancion: Cancion
    let sonando: Bool
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(cancion.posicion ?? "\(cancion.numero)")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.suave)
                    .frame(minWidth: 30, alignment: .leading)
                Text(cancion.titulo)
                    .foregroundStyle(sonando ? Tema.etiqueta : Tema.tinta)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if cancion.previewURL != nil {
                    Image(systemName: sonando ? "pause.circle.fill" : "play.circle")
                        .foregroundStyle(Tema.etiqueta)
                }
                Text(cancion.duracionTexto)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Tema.suave)
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(cancion.previewURL == nil)
        .overlay(alignment: .bottom) { Rectangle().fill(Tema.linea).frame(height: 1) }
        .accessibilityHint(cancion.previewURL == nil ? "" : (sonando ? "Pausar" : "Escuchar 30 segundos"))
    }
}

// Reproduce los fragmentos de 30 segundos de Apple Music.
@Observable
final class Reproductor {
    var sonando: Int?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var observador: NSObjectProtocol?

    func alternar(_ cancion: Cancion) {
        if sonando == cancion.id {
            parar()
            return
        }
        guard let texto = cancion.previewURL, let url = URL(string: texto) else { return }
        parar()
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: url)
        let nuevo = AVPlayer(playerItem: item)
        observador = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            self?.sonando = nil
        }
        player = nuevo
        nuevo.play()
        sonando = cancion.id
    }

    func parar() {
        player?.pause()
        player = nil
        if let observador { NotificationCenter.default.removeObserver(observador) }
        observador = nil
        sonando = nil
    }
}
