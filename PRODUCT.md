# Ikisaku

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack

Objective-C con ARC, UIKit, SQLite y Theos armv7. El cliente consulta extensiones a través de un bridge externo compatible con Suwayomi.

## Users

El dueño del iPad lo usa para elegir fuentes, ordenar lecturas y volver a un capítulo con el menor esfuerzo posible.

## Product Purpose

Biblioteca abre primero, según la preferencia confirmada. Sus filtros, orden y portadas estructuran la pantalla. Desde esa misma vista se retoma una lectura o se abre la lista de nuevos capítulos.

## Positioning

Lector local para hardware limitado, con fuentes reemplazables y control del progreso en el dispositivo.

## Operating Context

Sesiones de lectura alternadas con consultas breves a la biblioteca. Portadas y páginas reales de las fuentes elegidas. Latencia y memoria variables, sin requisitos de conexión para ordenar la biblioteca ya guardada.

## Capabilities and Constraints

Orden y filtros de biblioteca persistentes, manga prioritario, capítulos pendientes y lector con navegación directa por página. Datos de lectura locales. El bridge ejecuta consultas a extensiones instaladas en Suwayomi. iOS decide cuándo concede tiempo de actualización con la app suspendida.

## Brand Commitments

Una interfaz oscura de tinta y coral, con la portada como pieza visual de cada título y texto de acciones conciso en español.

## Evidence on Hand

Código nativo anterior, pantallas de diseño y capturas históricas en el iPad, y un comprobador de SQLite del proyecto original.

## Product Principles

Separar conexiones, lectura, avisos y datos. Mostrar primero la información que permite elegir un título. Mantener visibles las acciones de recuperación cuando falten datos o conexión.

## Accessibility & Inclusion

Etiquetas VoiceOver en acciones de biblioteca y lector, tamaño de toque de 44 puntos en controles principales, texto UIKit escalable cuando el espacio lo admite y estados que se distinguen por texto.
