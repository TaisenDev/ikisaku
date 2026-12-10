<img src="docs/media/icon-rounded.svg" width="72" height="72" alt="">

# Ikisaku

Lector de manga para iPad mini 1 con iOS 8 y jailbreak. La biblioteca, los marcadores y el progreso viven en el iPad.

<img src="docs/media/flujo.svg" width="680" alt="Biblioteca, ficha y lector de Ikisaku">

## Uso

1. En **Más → Conexión del bridge**, configura un bridge compatible con Suwayomi y comprueba el catálogo.
2. En **Explorar**, activa una fuente y guarda títulos en la **Biblioteca**.
3. Usa **Retomar lectura** para volver a la última página. **Actualizaciones** reúne capítulos nuevos y permite filtrar los títulos prioritarios.

El lector ofrece desplazamiento vertical, páginas en ambos sentidos y zoom. Las preferencias de lectura y las fuentes se guardan por dispositivo.

## Compilar

Con Theos y el SDK iOS 16.5 preparado para ARMv7, ejecuta `bash ios/build.sh`. El paquete queda en `ios/artifacts/`.

[Guía del bridge y de los datos](docs/guia.md) · [Versiones y cambios](https://github.com/TaisenDev/ikisaku/releases)

Creado por [TaisenDev](https://github.com/TaisenDev).
