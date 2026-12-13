import SwiftUI
import SwiftData
import PhotosUI

enum ModoAnadir: String, CaseIterable, Identifiable {
    case nombre = "Por nombre"
    case foto = "Con foto"
    case mano = "A mano"
    var id: String { rawValue }
}

enum DestinoCamara: Identifiable {
    case buscar, mano
    var id: Self { self }
}

// La hoja para añadir discos: por nombre, con una foto o a mano.
// Busca primero en Apple Music y, si tu edición no está, en Discogs.
struct AnadirView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Query private var coleccion: [Vinilo]

    @State private var modo: ModoAnadir = .nombre
    @State private var texto = ""
    @State private var resultados: [DiscoEncontrado] = []
    @State private var buscando = false
    @State private var mensaje: String?
    @State private var anadiendo: String?
    @State private var anadidos = 0
    @State private var tareaBusqueda: Task<Void, Never>?

    // Lo último que se buscó, para poder repetir la búsqueda en Discogs.
    @State private var ultimaConsulta = ""
    @State private var ultimoCodigo: String?
    @State private var resultadosDiscogs: [DiscoEncontrado] = []
    @State private var buscandoDiscogs = false
    @State private var mensajeDiscogs: String?
    @State private var hayClaveDiscogs = Discogs.conectado
    @State private var mostrarAjustes = false

    @State private var camaraPara: DestinoCamara?
    @State private var fotoElegida: PhotosPickerItem?
    @State private var ultimaFoto: UIImage?

    @State private var manoTitulo = ""
    @State private var manoArtista = ""
    @State private var manoAnio = ""
    @State private var manoFoto: UIImage?
    @State private var manoFotoElegida: PhotosPickerItem?
    @State private var avisoMano: String?

    private var hayCamara: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    private var haBuscado: Bool { !ultimaConsulta.isEmpty || ultimoCodigo != nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Cómo añadirlo", selection: $modo) {
                        ForEach(ModoAnadir.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                switch modo {
                case .nombre: seccionNombre
                case .foto: seccionFoto
                case .mano: seccionMano
                }

                if modo != .mano {
                    seccionResultados
                    if haBuscado && !buscando { seccionDiscogs }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(Tema.papel.ignoresSafeArea())
            .navigationTitle("Añadir vinilo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .fullScreenCover(item: $camaraPara) { destino in
                CamaraView { imagen in
                    switch destino {
                    case .buscar: Task { await analizar(imagen) }
                    case .mano: manoFoto = imagen
                    }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $mostrarAjustes, onDismiss: { hayClaveDiscogs = Discogs.conectado }) {
                AjustesView()
            }
            .onChange(of: fotoElegida) { _, item in
                guard let item else { return }
                Task {
                    if let datos = try? await item.loadTransferable(type: Data.self), let imagen = UIImage(data: datos) {
                        await analizar(imagen)
                    }
                    fotoElegida = nil
                }
            }
            .onChange(of: manoFotoElegida) { _, item in
                guard let item else { return }
                Task {
                    if let datos = try? await item.loadTransferable(type: Data.self), let imagen = UIImage(data: datos) {
                        manoFoto = imagen
                    }
                    manoFotoElegida = nil
                }
            }
            .sensoryFeedback(.success, trigger: anadidos)
        }
    }

    // MARK: - Secciones

    private var seccionNombre: some View {
        Section {
            HStack(spacing: 10) {
                TextField("Songs for Swingin' Lovers!", text: $texto)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit { buscarTexto() }
                Button("Buscar") { buscarTexto() }
                    .buttonStyle(.borderedProminent)
                    .disabled(texto.trimmingCharacters(in: .whitespaces).isEmpty || buscando)
            }
        } footer: {
            Text("Escribe el disco, el artista o los dos, y elige el tuyo de la lista.")
        }
    }

    private var seccionFoto: some View {
        Section {
            Button {
                camaraPara = .buscar
            } label: {
                Label("Hacer foto al disco", systemImage: "camera.fill")
            }
            .disabled(!hayCamara || buscando)
            PhotosPicker(selection: $fotoElegida, matching: .images) {
                Label("Elegir de la galería", systemImage: "photo.on.rectangle")
            }
            .disabled(buscando)
            if let ultimaFoto {
                HStack(spacing: 12) {
                    Image(uiImage: ultimaFoto)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text("Tu última foto").foregroundStyle(Tema.suave)
                }
            }
        } footer: {
            Text("Haz la foto a la portada (leo el texto) o a la parte de atrás (leo el código de barras, que es lo más preciso).")
        }
    }

    @ViewBuilder private var seccionResultados: some View {
        if buscando {
            Section {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(mensaje ?? "Buscando…").foregroundStyle(Tema.suave)
                }
            }
        } else if let mensaje {
            Section {
                Text(mensaje).foregroundStyle(Tema.suave)
            }
        }
        if !resultados.isEmpty {
            Section("Apple Music") {
                ForEach(resultados) { disco in
                    filaResultado(disco)
                }
            }
        }
    }

    private var seccionDiscogs: some View {
        Section {
            if buscandoDiscogs {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Buscando en Discogs…").foregroundStyle(Tema.suave)
                }
            } else if !resultadosDiscogs.isEmpty {
                ForEach(resultadosDiscogs) { disco in
                    filaResultado(disco)
                }
            } else {
                if let mensajeDiscogs {
                    Text(mensajeDiscogs).foregroundStyle(Tema.suave)
                }
                Button {
                    if hayClaveDiscogs {
                        Task { await buscarEnDiscogs() }
                    } else {
                        mostrarAjustes = true
                    }
                } label: {
                    Label(
                        hayClaveDiscogs ? "¿No está tu edición? Buscar en Discogs" : "Conectar Discogs para buscar más ediciones",
                        systemImage: "opticaldisc"
                    )
                }
            }
        } header: {
            Text("Discogs")
        } footer: {
            Text("Discogs tiene recopilatorios y ediciones antiguas de vinilo que no están en Apple Music.")
        }
    }

    private func filaResultado(_ disco: DiscoEncontrado) -> some View {
        FilaResultado(
            disco: disco,
            enColeccion: yaLoTengo(disco),
            anadiendo: anadiendo == disco.id
        ) {
            Task { await anadir(disco) }
        }
    }

    @ViewBuilder private var seccionMano: some View {
        Section("Datos del disco") {
            TextField("Título", text: $manoTitulo)
            TextField("Artista", text: $manoArtista)
            TextField("Año (opcional)", text: $manoAnio)
                .keyboardType(.numberPad)
        }
        Section("Portada") {
            if let manoFoto {
                Image(uiImage: manoFoto)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            Button {
                camaraPara = .mano
            } label: {
                Label("Hacer foto", systemImage: "camera")
            }
            .disabled(!hayCamara)
            PhotosPicker(selection: $manoFotoElegida, matching: .images) {
                Label("Elegir de la galería", systemImage: "photo")
            }
        }
        Section {
            Button {
                guardarManual()
            } label: {
                Text("Guardar vinilo")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .disabled(
                manoTitulo.trimmingCharacters(in: .whitespaces).isEmpty
                    || manoArtista.trimmingCharacters(in: .whitespaces).isEmpty
            )
        } footer: {
            Text(avisoMano ?? "Para discos que no estén ni en Apple Music ni en Discogs. Tu foto será la portada.")
        }
    }

    // MARK: - Lógica

    private func yaLoTengo(_ disco: DiscoEncontrado) -> Bool {
        let mismoId: Bool
        switch disco.fuente {
        case .appleMusic: mismoId = coleccion.contains { $0.appleId == disco.idFuente }
        case .discogs: mismoId = coleccion.contains { $0.discogsId == disco.idFuente }
        }
        if mismoId { return true }
        let clave = Vinilo.clave(titulo: disco.titulo, artista: disco.artista)
        return coleccion.contains { $0.claveBusqueda == clave }
    }

    private func buscarTexto() {
        let q = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        tareaBusqueda?.cancel()
        tareaBusqueda = Task { await buscar(q) }
    }

    private func empezarBusqueda(consulta: String, codigo: String?) {
        ultimaConsulta = consulta
        ultimoCodigo = codigo
        resultados = []
        resultadosDiscogs = []
        mensajeDiscogs = nil
    }

    @MainActor
    private func buscar(_ q: String) async {
        empezarBusqueda(consulta: q, codigo: nil)
        buscando = true
        mensaje = "Buscando…"
        do {
            let encontrados = try await AppleMusic.buscar(q)
            guard !Task.isCancelled else { return }
            resultados = encontrados
            mensaje = encontrados.isEmpty ? "No está en Apple Music." : nil
        } catch {
            guard !Task.isCancelled else { return }
            mensaje = "No hay conexión o algo ha fallado. Inténtalo otra vez."
        }
        buscando = false
        // Si Apple Music no lo tiene, probamos directamente en Discogs.
        if resultados.isEmpty && hayClaveDiscogs && !Task.isCancelled {
            await buscarEnDiscogs()
        }
    }

    @MainActor
    private func buscarEnDiscogs() async {
        guard hayClaveDiscogs else {
            mostrarAjustes = true
            return
        }
        guard haBuscado else { return }
        buscandoDiscogs = true
        mensajeDiscogs = nil
        resultadosDiscogs = []
        do {
            var encontrados: [DiscoEncontrado] = []
            if let codigo = ultimoCodigo {
                encontrados = try await Discogs.buscarPorCodigo(codigo)
            }
            if encontrados.isEmpty, !ultimaConsulta.isEmpty {
                encontrados = try await Discogs.buscar(ultimaConsulta)
            }
            resultadosDiscogs = encontrados
            mensajeDiscogs = encontrados.isEmpty
                ? "Tampoco lo encuentro en Discogs. Prueba con otras palabras o añádelo a mano."
                : nil
        } catch {
            mensajeDiscogs = (error as? LocalizedError)?.errorDescription ?? "No he podido buscar en Discogs."
        }
        buscandoDiscogs = false
    }

    /// Lee la foto: primero el código de barras y, si no hay, el texto de la portada.
    @MainActor
    private func analizar(_ imagen: UIImage) async {
        ultimaFoto = imagen
        buscando = true
        mensaje = "Leyendo la foto…"
        empezarBusqueda(consulta: "", codigo: nil)

        let lectura = await LectorFoto.analizar(imagen)
        let consultas = LectorFoto.consultas(desde: lectura.textos)
        empezarBusqueda(consulta: consultas.first ?? "", codigo: lectura.codigoBarras)

        if let codigo = lectura.codigoBarras {
            mensaje = "Código de barras \(codigo). Buscando…"
            if let encontrados = try? await AppleMusic.buscarPorCodigo(codigo), !encontrados.isEmpty {
                resultados = encontrados
                mensaje = nil
                buscando = false
                return
            }
            // Los recopilatorios casi nunca están en Apple Music: el código de barras en Discogs es lo más fiable.
            if hayClaveDiscogs {
                mensaje = nil
                buscando = false
                await buscarEnDiscogs()
                if !resultadosDiscogs.isEmpty { return }
                buscando = true
            }
        }

        for consulta in consultas {
            mensaje = "He leído «\(consulta)». Buscando…"
            if let encontrados = try? await AppleMusic.buscar(consulta), !encontrados.isEmpty {
                texto = consulta
                ultimaConsulta = consulta
                resultados = encontrados
                mensaje = nil
                buscando = false
                return
            }
        }

        buscando = false
        texto = consultas.first ?? ""
        if consultas.isEmpty && lectura.codigoBarras == nil {
            mensaje = "No he podido leer nada en la foto. Prueba con la parte de atrás o escribe el nombre."
        } else {
            mensaje = "No está en Apple Music."
            if hayClaveDiscogs && resultadosDiscogs.isEmpty && !consultas.isEmpty {
                await buscarEnDiscogs()
            }
        }
    }

    /// Guarda el disco con su portada y sus canciones.
    @MainActor
    private func anadir(_ disco: DiscoEncontrado) async {
        guard anadiendo == nil, !yaLoTengo(disco) else { return }
        anadiendo = disco.id
        let vinilo: Vinilo

        switch disco.fuente {
        case .appleMusic:
            async let cancionesPedidas = (try? await AppleMusic.canciones(deDisco: disco.idFuente)) ?? []
            async let portadaPedida = AppleMusic.descargar(disco.portadaURL)
            let (canciones, portada) = await (cancionesPedidas, portadaPedida)
            vinilo = Vinilo(
                titulo: disco.titulo,
                artista: disco.artista,
                anio: disco.anio,
                genero: disco.genero,
                sello: disco.sello,
                appleId: disco.idFuente,
                portadaURL: disco.portadaURL?.absoluteString,
                portadaDatos: portada,
                enlace: disco.enlace?.absoluteString,
                canciones: canciones
            )

        case .discogs:
            let ficha = try? await Discogs.ficha(disco.idFuente)
            let urlPortada = ficha?.portada ?? disco.portadaURL
            let portada = await AppleMusic.descargar(urlPortada)
            vinilo = Vinilo(
                titulo: disco.titulo,
                artista: disco.artista,
                anio: elegir(ficha?.anio, disco.anio),
                genero: elegir(ficha?.genero, disco.genero),
                sello: elegir(ficha?.sello, disco.sello),
                discogsId: disco.idFuente,
                pais: elegir(ficha?.pais, disco.pais),
                portadaURL: urlPortada?.absoluteString,
                portadaDatos: portada,
                enlace: (ficha?.enlace ?? disco.enlace)?.absoluteString,
                canciones: ficha?.canciones ?? []
            )
        }

        contexto.insert(vinilo)
        anadiendo = nil
        anadidos += 1
    }

    /// Usa el primer texto si no está vacío; si no, el segundo.
    private func elegir(_ preferido: String?, _ alternativa: String) -> String {
        if let preferido, !preferido.isEmpty { return preferido }
        return alternativa
    }

    private func guardarManual() {
        let titulo = manoTitulo.trimmingCharacters(in: .whitespacesAndNewlines)
        let artista = manoArtista.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !titulo.isEmpty, !artista.isEmpty else { return }
        let clave = Vinilo.clave(titulo: titulo, artista: artista)
        if coleccion.contains(where: { $0.claveBusqueda == clave }) {
            avisoMano = "Ya tienes «\(titulo)» en tu colección."
            return
        }
        let anio = String(manoAnio.filter(\.isNumber).prefix(4))
        let datos = manoFoto?.reducida(maximo: 800).jpegData(compressionQuality: 0.85)
        contexto.insert(Vinilo(titulo: titulo, artista: artista, anio: anio, portadaDatos: datos))
        anadidos += 1
        avisoMano = "Guardado: \(titulo)."
        manoTitulo = ""
        manoArtista = ""
        manoAnio = ""
        manoFoto = nil
    }
}

// Un disco de los resultados de búsqueda.
struct FilaResultado: View {
    let disco: DiscoEncontrado
    let enColeccion: Bool
    let anadiendo: Bool
    let accion: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            PortadaView(disco: disco)
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(disco.titulo)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(2)
                Text(disco.artista)
                    .font(.caption)
                    .foregroundStyle(Tema.suave)
                    .lineLimit(1)
                let detalles = (disco.fuente == .discogs
                    ? [disco.anio, disco.pais, disco.sello]
                    : [disco.anio, disco.genero])
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                if !detalles.isEmpty {
                    Text(detalles)
                        .font(.caption2)
                        .foregroundStyle(Tema.suave)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            if anadiendo {
                ProgressView()
            } else if enColeccion {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                    .accessibilityLabel("Ya está en tu colección")
            } else {
                Button(action: accion) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.borderless)
                .tint(Tema.etiqueta)
                .accessibilityLabel("Añadir \(disco.titulo)")
            }
        }
        .padding(.vertical, 2)
    }
}
