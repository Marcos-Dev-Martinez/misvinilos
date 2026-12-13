import SwiftUI

// Ajustes: aquí se conecta Discogs pegando tu clave personal.
struct AjustesView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var clave = ""
    @State private var conectado = Discogs.conectado
    @State private var comprobando = false
    @State private var usuario: String?
    @State private var mensajeError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if conectado {
                        Label(usuario.map { "Conectado como \($0)" } ?? "Discogs conectado", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Button("Desconectar Discogs", role: .destructive) {
                            Llavero.borrar()
                            conectado = false
                            usuario = nil
                            clave = ""
                        }
                    } else {
                        SecureField("Pega aquí tu clave (token)", text: $clave)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            Task { await guardar() }
                        } label: {
                            HStack {
                                Text("Guardar y comprobar")
                                if comprobando {
                                    Spacer()
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(clave.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || comprobando)
                        if let mensajeError {
                            Text(mensajeError)
                                .font(.footnote)
                                .foregroundStyle(Tema.peligro)
                        }
                    }
                } header: {
                    Text("Discogs")
                } footer: {
                    Text("Discogs sirve para encontrar recopilatorios y ediciones antiguas que no están en Apple Music. La clave se guarda en el llavero del iPhone, el sitio seguro para contraseñas.")
                }

                if !conectado {
                    Section("Cómo conseguir la clave") {
                        Text("1. Entra en discogs.com con tu cuenta.\n2. Ve a Settings > Developers.\n3. Pulsa «Generate new token» y copia el código.\n4. Pégalo arriba y pulsa «Guardar y comprobar».")
                            .font(.subheadline)
                        if let url = URL(string: "https://www.discogs.com/settings/developers") {
                            Link("Abrir la página de Discogs", destination: url)
                        }
                    }
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }

    @MainActor
    private func guardar() async {
        let limpia = clave.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpia.isEmpty else { return }
        comprobando = true
        mensajeError = nil
        do {
            let nombre = try await Discogs.comprobar(clave: limpia)
            if Llavero.guardar(limpia) {
                usuario = nombre
                conectado = true
                clave = ""
            } else {
                mensajeError = "No he podido guardar la clave en el iPhone. Inténtalo otra vez."
            }
        } catch {
            mensajeError = (error as? LocalizedError)?.errorDescription ?? "No he podido comprobar la clave. Revisa tu conexión."
        }
        comprobando = false
    }
}
