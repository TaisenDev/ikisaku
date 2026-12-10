# Ikisaku

Lector de manga nativo para iPad mini de primera generación, con Objective-C, UIKit, SQLite y un bridge compatible con Suwayomi. Ikisaku abre en Biblioteca y conserva el identificador `com.taisen.ikisaku` para actualizar la instalación de iOS 8.4.1.

## Lectura y organización

- **Biblioteca.** Cuadrícula de tres o cuatro columnas, búsqueda por título, autor o fuente, filtros y orden persistentes. Usa **Priorizar** en la ficha de un manga guardado para destacarlo y mostrarlo en las novedades prioritarias.
- **Retomar lectura.** La Biblioteca enlaza al capítulo y página guardados de la actividad reciente. Si acabaste el capítulo y quedan pendientes, el acceso abre el siguiente sin leer.
- **Actualizaciones e Historial.** Capítulos agrupados por fecha, comprobación manual cancelable, filtro Prioridad y marcado en bloque del resultado visible. El historial muestra la página o el estado leído junto al título.
- **Lector.** Desplazamiento vertical, páginas de izquierda a derecha o de derecha a izquierda, zoom, marcadores, progreso por página y dentro de páginas largas. Toca el número de página para saltar a una ubicación concreta.
- **Explorar.** Fuentes activadas localmente, catálogo de extensiones del bridge, paginación y filtros por fuente. La instalación de un paquete en Suwayomi requiere una acción y confirmación desde el catálogo.
- **Más.** Ajustes por tarea para lectura, avisos de nuevos capítulos y conexión. Permite mantener la pantalla activa al leer, comprobar el catálogo, vaciar la caché y exportar la biblioteca SQLite.

## Compilación

Requiere WSL o un entorno Linux, Theos con Clang y un SDK iPhoneOS 16.5 preparado para enlazar armv7 con destino mínimo iOS 8.0. El script usa `rsync` y Python 3 para preparar el paquete en un directorio temporal.

```sh
export THEOS=/ruta/a/theos
bash ios/build.sh
```

El `.deb` se genera en `ios/artifacts/`. El dispositivo necesita jailbreak para instalar este paquete. El destino de verificación del almacenamiento compila con `make -C ios/verification` desde un entorno Theos. El ejecutable `IkisakuStoreCheck` se ejecuta en el iPad y usa un SQLite temporal y datos de prueba locales.

Se verificaron en WSL el empaquetado armv7, el destino mínimo iOS 8.0 y la compilación del comprobador. Las consultas nuevas se probaron además contra SQLite local con un esquema de biblioteca anterior. La comprobación de la interfaz, la ejecución del comprobador y la conexión a un bridge real quedan pendientes en el iPad.

## Bridge y datos

Se necesita un bridge externo compatible con `/index.ikisaku.json`, `/api/graphql`, los handles de medios y el catálogo de extensiones usado por Ikisaku. Configura la dirección HTTPS y la credencial correspondiente en **Más → Conexión del bridge**. **Comprobar catálogo** verifica que el índice responde y tiene el formato esperado. El repositorio incluye el cliente iOS.

El archivo `Library/Ikisaku/Ikisaku.sqlite` se conserva con sus capítulos, historial, marcadores y progreso. Al abrir una base anterior, el cliente añade una columna de prioridad con valor inicial desactivado. Las preferencias de fuentes, lectura, conexión y avisos mantienen las claves previas. La exportación SQLite toma una copia consistente sin incluir la configuración de conexión. Limpiar el historial oculta la actividad reciente y conserva los datos de lectura accesibles desde cada manga.

## Código

| Carpeta en `ios/Sources` | Responsabilidad |
| --- | --- |
| `App` | Arranque, navegación, enlaces internos y ciclo de vida |
| `Domain` | Identidad, formatos y reglas de búsqueda, filtro y orden |
| `Data` | Cliente del bridge, SQLite, exportación y coordinador de actualizaciones |
| `Design` | Paleta, iconografía UIKit, estados vacíos, portadas y carga de imágenes |
| `Features` | Biblioteca, actividad, exploración, ficha, lector y ajustes |

Creado por TaisenDev. [Perfil en GitHub](https://github.com/TaisenDev)

## Releases

Las versiones y los cambios de cada versión se publican en [GitHub Releases](https://github.com/TaisenDev/ikisaku/releases).
