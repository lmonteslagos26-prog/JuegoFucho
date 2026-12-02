# Juego Fucho

Juego de mánager de fútbol para teléfono (Android primero, luego iPhone), hecho con **Godot 4**.
Empiezas con un club en la División 5 y lo subes hasta la División 1.

## Cómo abrir y probar el juego en Windows

1. **Instala Godot** (es gratis y no necesita instalación):
   entra a https://godotengine.org/download/windows/, descarga **Godot Engine 4.3 o más nuevo**
   (la versión normal, no la ".NET"), descomprime el .zip y abre `Godot_v4.x-stable_win64.exe`.
2. **Descarga este proyecto**: en la página del repositorio en GitHub, botón verde **Code** →
   **Download ZIP**. Descomprímelo en una carpeta, por ejemplo `Documentos\JuegoFucho`.
3. En Godot, pulsa **Importar**, busca la carpeta y elige el archivo `project.godot`.
   Luego **Importar y editar**. La primera vez tarda unos segundos.
4. Para jugar, pulsa el botón **▶ (Ejecutar proyecto)** arriba a la derecha, o la tecla **F5**.
   Se abre una ventana con forma de teléfono.

## Cómo está organizado

| Carpeta | Qué hay |
|---|---|
| `escenas/` | Las pantallas del juego (`.tscn`). Se abren con doble clic en Godot. |
| `scripts/` | El código (`.gd`) que dice qué hace cada botón. |
| `tema/` | Los colores, bordes y tamaños de letra de todos los botones y textos. |

Pantallas actuales: **menú principal** (botón Jugar), **elegir modo** (crear tu club o dirigir uno existente), **crear club**, **elegir club existente** y el
**hub del mánager** (próximo partido, objetivo y barra de secciones). El botón "Jugar partido"
por ahora da un resultado al azar: es un marcador de posición hasta tener partidos de verdad.

## Mercado de fichajes y dinero

Sección **Fichajes** del hub: buscar jugadores (de la Premier y de clubes de otras ligas),
ofertar al club (acepta, rechaza o pide más), negociar sueldo y años con el jugador,
ofertas de otros clubes por tus jugadores, libres, cesiones, renovaciones, noticias y finanzas.

- **Dinero estilo FIFA**: no se cobra por partido. Al terminar la temporada la directiva da el
  presupuesto según el puesto en la tabla y la fama del club (`Juego.mercado.sumar_premio()`
  queda listo para premios de copas y Champions). Los sueldos tienen un límite semanal aparte.
- **Ventanas**: verano (pretemporada hasta la jornada 3) y enero (3 jornadas desde la mitad).
- **La IA** ficha lo que le falta, vende lo que le sobra, cede juveniles, renueva o deja ir a sus
  jugadores; los grandes de Europa y Arabia también compran en la Premier.
- Números para afinar: `datos/economia.gd`. Clubes de otras ligas: `datos/mundo.gd`.
- Pruebas: `herramientas/probar_simulacion.gd` (muchas temporadas) y `herramientas/probar_mercado.gd`.
