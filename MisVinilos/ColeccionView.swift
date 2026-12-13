import SwiftUI
import SwiftData

enum OrdenColeccion: String, CaseIterable, Identifiable {
    case recientes = "Recientes"
    case artista = "Artista"
    case anio = "Año"
    case titulo = "Título"
    var id: String { rawValue }
}

// Pantalla principal: el contador y la estantería con todos tus discos.
struct ColeccionView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Vinilo.fechaAnadido, order: .reverse) private var vinilos: [Vinilo]

    @State private var mostrarAnadir = false
    @State private var mostrarAjustes = false
    @State private var busqueda = ""
    @State private var orden: OrdenColeccion = .recientes
    @State private var aBorrar: Vinilo?

    private let columnas = [
        GridItem(.flexible(), spacing: 18, alignment: .top),
        GridItem(.flexible(), spacing: 18, alignment: .top),
    ]

    private var visibles: [Vinilo] {
        let q = busqueda.trimmingCharacters(in: .whitespaces)
        let filtrados = q.isEmpty ? vinilos : vinilos.filter {
            $0.titulo.localizedCaseInsensitiveContains(q)
                || $0.artista.localizedCaseInsensitiveContains(q)
                || $0.genero.localizedCaseInsensitiveContains(q)
        }
        switch orden {
        case .recientes:
            return filtrados
        case .artista:
            return filtrados.sorted {
                let c = $0.artista.localizedCompare($1.artista)
                return c == .orderedSame ? $0.anio < $1.anio : c == .orderedAscending
            }
        case .anio:
            return filtrados.sorted { (Int($0.anio) ?? 9999) < (Int($1.anio) ?? 9999) }
        case .titulo:
            return filtrados.sorted { $0.titulo.localizedCompare($1.titulo) == .orderedAscending }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    cabecera
                    ResumenColeccion(vinilos: vinilos)
                    if vinilos.isEmpty {
                        estanteriaVacia
                    } else {
                        buscadorYOrden
                        if visibles.isEmpty {
                            Text("Ningún disco coincide con «\(busqueda)».")
                                .foregroundStyle(Tema.suave)
                                .padding(.vertical, 20)
                        }
                        LazyVGrid(columns: columnas, alignment: .leading, spacing: 26) {
                            ForEach(visibles) { vinilo in
                                NavigationLink(value: vinilo) {
                                    TarjetaVinilo(vinilo: vinilo)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        aBorrar = vinilo
                                    } label: {
                                        Label("Eliminar", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(Tema.papel.ignoresSafeArea())
            .navigationTitle("Colección")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Vinilo.self) { vinilo in
                DetalleView(vinilo: vinilo)
            }
            .sheet(isPresented: $mostrarAnadir) {
                AnadirView()
            }
            .confirmationDialog(
                "¿Eliminar «\(aBorrar?.titulo ?? "")»?",
                isPresented: Binding(get: { aBorrar != nil }, set: { if !$0 { aBorrar = nil } }),
                titleVisibility: .visible,
                presenting: aBorrar
            ) { vinilo in
                Button("Eliminar", role: .destructive) { contexto.delete(vinilo) }
            } message: { _ in
                Text("Se quitará de tu colección y no se puede deshacer.")
            }
        }
    }

    private var cabecera: some View {
        HStack(spacing: 10) {
            Text("MIS VINILOS")
                .font(Tema.titular(44))
                .foregroundStyle(Tema.tinta)
            Spacer()
            Button {
                mostrarAjustes = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: 46, height: 46)
                    .background(Tema.superficie, in: Circle())
                    .overlay(Circle().stroke(Tema.linea))
            }
            .accessibilityLabel("Ajustes")
            .sheet(isPresented: $mostrarAjustes) {
                AjustesView()
            }
            Button {
                mostrarAnadir = true
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Tema.etiqueta, in: Circle())
            }
            .accessibilityLabel("Añadir vinilo")
        }
        .padding(.top, 8)
    }

    private var buscadorYOrden: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Tema.suave)
                TextField("Buscar en tu colección", text: $busqueda)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !busqueda.isEmpty {
                    Button {
                        busqueda = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Tema.suave)
                    }
                    .accessibilityLabel("Borrar búsqueda")
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Tema.linea))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(OrdenColeccion.allCases) { opcion in
                        let elegida = opcion == orden
                        Button {
                            orden = opcion
                        } label: {
                            Text(opcion.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .foregroundStyle(elegida ? Color.white : Tema.tinta)
                                .background(elegida ? Tema.etiqueta : Color.clear, in: Capsule())
                                .overlay(Capsule().stroke(elegida ? Color.clear : Tema.linea))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var estanteriaVacia: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TU ESTANTERÍA ESTÁ VACÍA")
                .font(Tema.titular(30))
                .foregroundStyle(Tema.tinta)
            Text("Añade tu primer disco escribiendo su nombre o haciéndole una foto.")
                .foregroundStyle(Tema.tinta)
            Button {
                mostrarAnadir = true
            } label: {
                Text("Añadir mi primer vinilo")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .padding(.top, 6)
    }
}

// El disco con el contador y los datos de la colección.
struct ResumenColeccion: View {
    let vinilos: [Vinilo]

    var body: some View {
        let artistas = Set(vinilos.map { $0.artista.lowercased() }).count
        let canciones = vinilos.reduce(0) { $0 + $1.canciones.count }
        let horas = Double(vinilos.reduce(0) { $0 + $1.duracionTotalMs }) / 3_600_000

        HStack(alignment: .center, spacing: 20) {
            ContadorVinilo(cantidad: vinilos.count)
                .frame(maxWidth: .infinity)
                .shadow(color: .black.opacity(0.3), radius: 14, y: 10)
            VStack(alignment: .leading, spacing: 14) {
                Dato(titulo: "ARTISTAS", valor: "\(artistas)")
                Dato(titulo: "CANCIONES", valor: "\(canciones)")
                Dato(titulo: "HORAS DE MÚSICA", valor: horas.formatted(.number.precision(.fractionLength(0...1))))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 6)
    }
}

struct Dato: View {
    let titulo: String
    let valor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(.caption.weight(.semibold))
                .tracking(1)
                .foregroundStyle(Tema.suave)
            Text(valor)
                .font(Tema.titular(32))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .overlay(alignment: .top) {
            Rectangle().fill(Tema.tinta).frame(height: 2)
        }
    }
}

// Un disco en la estantería.
struct TarjetaVinilo: View {
    let vinilo: Vinilo

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            FundaConDisco(vinilo: vinilo)
            Text(vinilo.titulo)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Tema.tinta)
                .lineLimit(3)
                .padding(.top, 8)
            Text([vinilo.artista, vinilo.anio].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(Tema.suave)
                .lineLimit(2)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
