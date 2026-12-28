class_name ModelLibrary
extends RefCounted
## Every model of the game, in the order the viewer shows them.
## The name of a model is the text key MODEL_<ID>.

const GROUPS := {
	"VEHICLES": ["combi", "combi_ruta", "bicitaxi", "mototaxi", "taxi", "microbus", "gas_truck", "grua", "sedan", "pickup"],
	"PEOPLE": ["chofer", "senora", "abuelita", "don", "chavo", "chava", "morrita", "quinceanera", "sonidero", "tamalero",
		"policia", "estudiante", "skater", "barrendera", "albanil", "enfermera", "taquero", "globero", "luchador", "abuelito", "mariachi", "repartidor", "mama", "mecanica", "rotulista", "rockero", "gato", "perro"],
	"STREET": ["stall_fruit", "stall_clothes", "taco_stand", "tamales_cart", "sound_wall", "cake", "pozole", "gas_cylinder",
		"plants", "trash_bags", "tires", "bench", "kiosk", "bus_stop", "traffic_light",
		"street_lamp", "totem", "gas_station", "paletas_cart", "mexibus"],
	"LANDMARKS": ["coyote", "palacio", "catedral", "estadio", "utn", "parque_pueblo", "ciudad_jardin",
		"estatua_neza", "fuente_neza", "cuauhtemoc", "letras_neza", "mexico_86", "pluricultural",
		"cuitlahuac", "hidalgo", "morelos", "sor_juana", "zarco", "juarez", "antimonumenta", "pulpo", "barquito", "castillito", "cabeza_juarez", "locomotora",
		"teatro", "estudiantes", "letras_norte", "alberca", "arbol_fundador", "cristo", "casa_cultura", "las_torres"],
}


static func all() -> Array[String]:
	var out: Array[String] = []
	for group: String in GROUPS:
		out.append_array(GROUPS[group])
	return out


static func group_of(id: String) -> String:
	for group: String in GROUPS:
		if id in GROUPS[group]:
			return group
	return ""


## "simple" is for things that appear by the dozen in the streets.
static func build_mesh(id: String, simple := false) -> MeshBuilder:
	match group_of(id):
		"VEHICLES": return VehicleModels.whole(id, simple)
		"PEOPLE": return PersonModels.build(id, simple)
		"LANDMARKS": return LandmarkModels.build(id)
	return StreetProps.build(id, simple)
