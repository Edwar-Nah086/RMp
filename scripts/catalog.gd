extends RefCounted
## Original fictional prototypes inspired by broad automotive design traditions.
## Names identify reference marques only; all specs, shapes, names and liveries
## are fictional arcade content, not licensed or production-car specifications.
const CARS := [
	{"brand":"Ferrari", "name":"ROSSO ION", "style":"Velocidad equilibrada", "color":Color(0.94,0.12,0.22), "max":104.0, "boost":132.0, "accel":1.02, "handling":1.02, "efficiency":1.0, "shape":0},
	{"brand":"Lamborghini", "name":"VORTEX", "style":"Velocidad máxima", "color":Color(1.0,0.68,0.10), "max":108.0, "boost":137.0, "accel":0.98, "handling":0.87, "efficiency":0.9, "shape":1},
	{"brand":"Porsche", "name":"AEON GT", "style":"Precisión en curvas", "color":Color(0.20,0.88,0.96), "max":100.0, "boost":128.0, "accel":1.05, "handling":1.22, "efficiency":1.0, "shape":2},
	{"brand":"Nissan", "name":"N-FLUX", "style":"Aceleración y respuesta", "color":Color(0.61,0.25,1.0), "max":101.0, "boost":130.0, "accel":1.18, "handling":1.08, "efficiency":0.95, "shape":3},
	{"brand":"BMW", "name":"M-ARC", "style":"Control y rebufo", "color":Color(0.28,0.54,1.0), "max":102.0, "boost":131.0, "accel":1.06, "handling":1.15, "efficiency":1.08, "shape":4},
	{"brand":"Toyota", "name":"APEX NOVA", "style":"Turbo duradero", "color":Color(0.24,0.95,0.48), "max":99.0, "boost":127.0, "accel":1.03, "handling":1.12, "efficiency":1.26, "shape":5},
]
const COURSES := [
	{"name":"DISTRITO 09","subtitle":"Metrópolis nocturna","difficulty":"INTERMEDIO","accent":Color(0.1,0.88,1.0),"shortcut":"RAMAL FANTASMA","seed":87031},
	{"name":"PUERTO CROMO","subtitle":"Astilleros de neón","difficulty":"TÉCNICO","accent":Color(1.0,0.55,0.14),"shortcut":"VÍA DE CARGA","seed":48213},
	{"name":"NÉBULA ALTA","subtitle":"Autopistas sobre las nubes","difficulty":"EXTREMO","accent":Color(0.68,0.38,1.0),"shortcut":"CORTE ORBITAL","seed":13961},
]
