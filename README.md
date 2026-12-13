# Mis Vinilos — mi colección de discos en el iPhone

Tengo unos 30 vinilos, sobre todo de Frank Sinatra y jazz, y quería tenerlos todos a mano. Haces una foto al disco o escribes su nombre, sale la portada real y, al tocarla, sus canciones con un trozo para escuchar. Un contador lleva la cuenta de la colección.

**Plataforma:** iPhone con iOS 17 o posterior. No está en la App Store: se instala desde Xcode.

<!-- CAPTURAS: cuando subas las imágenes a la carpeta "capturas", borra esta línea y la última de este bloque
<p>
  <img src="capturas/coleccion.png" width="220" alt="Colección con el contador">
  <img src="capturas/detalle.png" width="220" alt="Ficha de un disco">
  <img src="capturas/anadir.png" width="220" alt="Buscar o escanear un disco">
</p>
-->

## Tecnologías

- Swift y SwiftUI (Xcode 26)
- SwiftData, para guardar la colección en el iPhone
- Vision, para leer códigos de barras y el texto de las portadas
- iTunes Search API, para portadas, canciones y avances de 30 segundos
- API de Discogs, para las ediciones que no están en Apple Music
- AVFoundation, para escuchar los avances
- Llavero de iOS (Keychain), para guardar el token de Discogs

## Qué tiene de particular

- **Añadir discos por nombre o por foto**: la cámara lee el **código de barras** y, si el disco no tiene (muchos antiguos no lo llevan), el **texto de la portada**.
- **Dos fuentes de datos**: busca primero en Apple Music y, si no encuentra la edición (recopilatorios como *Sinatra Hits* o discos antiguos), salta sola a **Discogs**.
- **Canciones por caras**: Discogs da posiciones como A1 o B2 y las uso para agrupar las canciones por cara, como en el disco de verdad.
- **Ficha de cada disco**: portada, año, sello, género, avances de 30 segundos y notas propias.
- **Sin secretos en el código**: el token personal de Discogs se escribe en Ajustes dentro de la app y se guarda en el Llavero, así el código se puede publicar sin exponerlo.
- **Paleta «Jazz azul»**, con modo claro y oscuro, y una animación del vinilo saliendo de su funda.

## Estructura

```
MisVinilos.xcodeproj   El proyecto de Xcode
MisVinilos/            La app: modelo, pantallas, búsqueda en Apple Music y Discogs,
                       lector de fotos y ajustes
capturas/              Capturas para este README
```

## Cómo instalarla

1. Abre `MisVinilos.xcodeproj` con Xcode 26 o posterior.
2. En **Signing & Capabilities** elige tu equipo.
3. Conecta un iPhone con iOS 17 o posterior y pulsa ▶.
4. Opcional, para Discogs: crea un token personal en discogs.com (Settings › Developers) y pégalo en **Ajustes** dentro de la app.

---

Hecho por **Marcos Martínez** — desarrollador web en Valencia, con Claude (IA) como asistente de programación. [Mi portfolio](https://marcosmartinez-portfolio.web.app/)
