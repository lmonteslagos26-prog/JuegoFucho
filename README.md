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

## Tácticas, alineación y energía

Sección **Plantilla** del hub: arriba una cancha con tu 11.

- **22 formaciones** (4-3-3, 4-2-3-1, 4-4-2, rombo, 3-5-2, 5-3-2...). Arrastra un jugador sobre
  otro (o toca uno y luego el otro) para cambiarlos; toca dos veces para ver su carta.
  "11 automático" deja que el ayudante elija el 11 antes de cada partido descansando a los cansados.
- **Fuera de su puesto rinde menos**: el número de la ficha es su media en ese lugar
  (amarillo = un poco peor, rojo = mucho peor). Un portero de delantero es un desastre.
- **Esfuerzo** (bajo / normal / alto) y **estilo** (defensivo / balanceado / ofensivo).
- **Energía**: baja después de cada partido (más con esfuerzo alto, menos con buen físico), se
  recupera entre jornadas y entrando desde el banco. Cansado rinde menos y se lesiona más.
- **Lesiones** de 1 a 20 jornadas. Cambios automáticos a los ~65 minutos.
- **La IA** elige la formación que mejor le queda a su plantilla, rota a los cansados y decide
  esfuerzo y estilo según el rival.
- Números para afinar: `datos/tacticas.gd`. Prueba: `herramientas/probar_tacticas.gd`.

## Entrenamiento e instalaciones

Sección **Entrenar** del hub.

- **Instalaciones de entrenamiento** de nivel 1 a 50, con botón para mejorarlas (se paga con el
  presupuesto). Cada nivel cuesta ~16% más que el anterior: 1→2 cuesta 50 mil, 35→36 unos 7,6 M
  y 49→50 unos 60 M.
- Son **un factor más** del crecimiento, junto con la edad, los minutos y el rendimiento: los que
  juegan crecen más rápido, los que no juegan dependen más del entrenamiento, los veteranos
  bajan más lento y la cantera sale con algo más de potencial. Cuenta el nivel promedio de la
  temporada (mejorar en la última jornada no vale como haberlo tenido todo el año).
- **Cada club empieza con un nivel realista** (Menchester City 47, Arsenol 45, Hul City 22, clubes
  de League One ~11-14, División 5 ~2) y **la IA invierte** al final de cada temporada según su
  presupuesto y su fama.
- **Lista de jugadores** con bandera del país, puesto, edad, media y potencial.
- Números para afinar: `datos/instalaciones.gd`. Países y banderas: `datos/paises.gd`.
  Prueba: `herramientas/probar_instalaciones.gd`.
