extends RefCounted
## RETOS DE LA TEMPORADA: cada temporada te tocan RETOS_POR_TEMPORADA retos
## al azar, con metas según lo fuerte que es tu club (0 débil, 1 medio,
## 2 favorito). Cumplir uno paga un premio (fracción del dinero base de TV
## de tu liga) y sube la confianza de la directiva. La lógica está en
## scripts/retos.gd y el dibujo de cada icono en scripts/icono_reto.gd.

const RETOS_POR_TEMPORADA := 3

## id: {texto (con %d para la meta), icono, metas [débil, medio, favorito],
##      premio (× dinero base de la liga), confianza}
const RETOS := {
	"invicto": {"texto": "Racha de %d partidos sin perder", "icono": "escudo",
		"metas": [5, 7, 10], "premio": 0.12, "confianza": 5.0},
	"victorias": {"texto": "Gana %d partidos seguidos", "icono": "rayo",
		"metas": [3, 4, 5], "premio": 0.12, "confianza": 5.0},
	"vallas": {"texto": "%d vallas invictas", "icono": "arco",
		"metas": [5, 7, 10], "premio": 0.1, "confianza": 4.0},
	"goles": {"texto": "Marca %d goles en la liga", "icono": "pelota",
		"metas": [40, 55, 70], "premio": 0.1, "confianza": 4.0},
	"joven": {"texto": "Un jugador sub-21 con %d goles en la liga", "icono": "estrella",
		"metas": [4, 6, 8], "premio": 0.1, "confianza": 3.0},
	"goleada": {"texto": "Gana un partido por %d goles o más", "icono": "red",
		"metas": [3, 4, 4], "premio": 0.06, "confianza": 3.0},
	"derbi": {"texto": "Gana %d derbis", "texto_uno": "Gana un derbi", "icono": "llama",
		"metas": [1, 1, 2], "premio": 0.08, "confianza": 4.0},
}
## Edad máxima del reto "joven".
const EDAD_JOVEN := 21
## Liga de 46 jornadas (Championship, League One): la meta de goles se escala
## por jornadas (las metas de arriba son para 38).
const JORNADAS_REFERENCIA := 38.0
