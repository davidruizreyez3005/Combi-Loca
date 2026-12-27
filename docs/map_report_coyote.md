# Map report

Written by `tools/osm/bake.py`. Do not edit it by hand.

Data: © OpenStreetMap contributors, Open Database License 1.0.

## From OpenStreetMap

- 213 pieces of street, 102 different names
- 49 mapped buildings
- 26 camellones, parks and islands
- 25 traffic lights

## Generated, not from the map

- 8760 houses, along the real blocks
- 928 trees, palms and bushes, 1494 poles, 41 topes, 87 potholes
- 1294 parked vehicles and things on the sidewalk

## Please verify

Widths of streets are estimates: OpenStreetMap has no `width` value here. Residential streets use 7.0 m of asphalt and 2.0 m sidewalks.

### Blocks that are too wide

A normal block here is about 39 m wide. These are much wider, so a street, school or park may be missing in the map. What is really there?

| Center | Width | Streets around it |
|---|---|---|
| 19.40102, -99.02769 | 69 m | Avenida Adolfo López Mateos, Avenida Pantitlán, Calle Glorieta de Petróleos, Calle Monumento a la Revolución |
| 19.40129, -99.02861 | 65 m | Avenida Adolfo López Mateos, Avenida Pantitlán, Calle Capuchinas, Calle Glorieta de Petróleos |
| 19.39917, -99.02873 | 74 m | Avenida Adolfo López Mateos, Avenida Pantitlán, Calle Monumento a la Revolución |
| 19.39830, -99.02921 | 77 m | Avenida Adolfo López Mateos, Calle Glorieta de Bucareli, Calle Monumento a la Revolución |
| 19.39606, -99.03402 | 120 m | Calle Hombres Ilustres, Calle Plateros, Cerrada Portal de Mercaderes, Voladores |

### Streets without a name

| Kind | Position | OpenStreetMap way |
|---|---|---|
| glorieta | 19.40017, -99.02854 | 24992519 |
| primary_link | 19.40267, -99.03522 | 620165481 |
