# Flood zones on the map

Written by `tools/osm/floods.py`. Zones, streets, areas and depths: Atlas de Riesgo de Nezahualcóyotl 2023 (Protección Civil, neza.gob.mx), section 5.1.2.3.3, tables 31 to 44. Read on 2026-12-28.

14 of 14 are in the game. The outlines come from finding the four streets of each zone in OpenStreetMap. The area is a
check: when it is close to the one of the atlas, the right streets were found.

| No. | Zone | Depth on the street | Area in the atlas, m² | Area in the game, m² | | Streets |
|---|---|---|---|---|---|---|
| 1 | Valle de Aragón 1a Sección | 50 cm | 168605 | 155290 | 92 % | 47 |
| 2 | Valle de Aragón 2a Sección | 30 cm | 48642 | 48738 | 100 % | 17 |
| 3 | Plazas de Aragón | 35 cm | 84900 | 84854 | 100 % | 45 |
| 4 | Las Armas y Prados de Aragón | 20 cm | 420152 | 420258 | 100 % | 175 |
| 5 | Juárez Pantitlán | 40 cm | 82907 | 59338 | 72 % | 27 |
| 6 | Agua Azul | 40 cm | 231219 | 193550 | 84 % | 36 |
| 7 | El Sol | 40 cm | 56596 | 56769 | 100 % | 26 |
| 8 | Evolución | 30 cm | 157541 | 305010 | 194 % | 69 |
| 9 | Metropolitana 2a Sección | 30 cm | 322977 | 308970 | 96 % | 57 |
| 10 | Ampliación Evolución | 20 cm | 135048 | 111203 | 82 % | 24 |
| 11 | Evolución y Ampliación Vicente Villada | 30 cm | 141641 | 108536 | 77 % | 25 |
| 12 | Ampliación Vicente Villada y Las Águilas | 40 cm | 326192 | 295699 | 91 % | 73 |
| 13 | Ampliación Las Águilas, Constitución de 1857 y Manantiales | 40 cm | 640779 | 639632 | 100 % | 137 |
| 14 | Reforma | 40 cm | 176629 | 149035 | 84 % | 44 |

## To verify

In these zones the text of the atlas, its map and OpenStreetMap do not say the same.

- No. 2, Valle de Aragón 2a Sección: Its south side is a footpath that is not on the map.
- No. 3, Plazas de Aragón: The map of the atlas shows Av. Plaza de la Constitución in the north. Its south side, Plaza Tlaxcoaque, is not on the map as one street.
- No. 4, Las Armas y Prados de Aragón: Av. Bosques de Roma, its east side, is not on the map by that name.
- No. 7, El Sol: The text says from Calle 38 to 40, but its map and its area go from Calle 36 to 40. The north side is the railway.
- No. 8, Evolución: The four streets enclose much more than the area that the atlas gives.
- No. 13, Ampliación Las Águilas, Constitución de 1857 y Manantiales: Av. Independencia, its east side, is not on the map by that name.
