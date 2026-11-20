---
mode: operate
platform: ios
colors:
  background: "#19161D"
  surface: "#241F29"
  header: "#302A36"
  accent: "#FFA696"
  on-accent: "#2E171A"
  text: "#F8F0ED"
  muted: "#C0B3C3"
  line: "#413848"
---

# Diseño de Ikisaku

Una biblioteca oscura con tipografía editorial en el índice. La portada y el nombre identifican la obra. El estado de lectura va en una segunda línea. Las secciones de actividad siguen el orden cronológico y los ajustes usan listas agrupadas de UIKit.

| Token UIKit | Valor | Uso |
| --- | --- | --- |
| `IKBackground` | `#19161D` | Lienzo oscuro al pasar del lector a la colección |
| `IKSurface` | `#241F29` | Listas, barra de pestañas y accesos de la biblioteca |
| `IKHeader` | `#302A36` | Navegación, herramientas de lectura y portadas en carga |
| `IKAccent` | `#FFA696` | Acciones, foco y estado prioritario |
| `IKOnAccent` | `#2E171A` | Texto sobre el botón de lectura y selecciones |
| `IKText` | `#F8F0ED` | Títulos y datos principales |
| `IKMuted` | `#C0B3C3` | Descripciones, recuentos secundarios y estados |
| `IKLine` | `#413848` | Separadores discretos |

- Georgia Bold en el encabezado de la colección y el título de la ficha. Estilos preferidos de UIKit en los componentes de navegación y lectura que admiten cambios de tamaño.
- Márgenes de 26 puntos y 18 de calle en la cuadrícula. Tres columnas desde 650 puntos y cuatro desde 950. Las portadas usan una proporción de altura 1,38 y se recortan de forma uniforme.
- Los filtros y acciones de lectura alcanzan 44 puntos de alto. Las carátulas, las filas y los paneles de continuación conservan superficies táctiles amplias.
- El marco de lectura es negro para que contenido y herramientas puedan alternar entre inmersión y control. El coral queda reservado para acciones. La navegación utiliza barras y transiciones nativas de iOS 8.
- Las portadas y las páginas proceden de las fuentes del usuario. El icono y las imágenes de arranque se conservan del cliente anterior.
