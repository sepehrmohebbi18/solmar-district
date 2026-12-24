class_name CityLayout
extends RefCounted

## Single source of truth for Solmar District (400x400 m) metric coordinates.
## Everything derives from these constants so nothing floats or overlaps.

const WORLD_HALF: float = 200.0
const WORLD_SIZE: float = 400.0

# Grid roads run along these X and Z centerlines (4x4 = 16 intersections).
const ROAD_CENTERS: Array[float] = [-135.0, -45.0, 45.0, 135.0]
const ROAD_WIDTH: float = 14.0
const ROAD_HALF: float = 7.0          # asphalt extends ±7 m from centerline
const LANE_OFFSET: float = 3.1        # driving lane center from road centerline
const PARK_OFFSET: float = 5.65       # curb-parked car offset from road centerline

const SIDEWALK_WIDTH: float = 4.0
const SIDEWALK_HALF: float = 11.0     # road half + sidewalk = ±11 m from road centerline
const SIDEWALK_Y: float = 0.16        # 16 cm realistic curb height
const ROAD_Y: float = 0.0
const MARKING_Y: float = 0.015        # avoids z-fighting against asphalt

# Interior block centers between consecutive road centerlines (3x3 = 9 full blocks)
const BLOCK_CENTERS: Array[float] = [-90.0, 0.0, 90.0]
const BLOCK_SIZE: float = 68.0        # 90 - 2 * 11 = 68 m buildable lot
const BLOCK_HALF: float = 34.0

# Special block grid indices (bx, bz) in [0, 1, 2] mapped to BLOCK_CENTERS
const PARK_BLOCK: Vector2i = Vector2i(1, 1)       # (0, 0) Solmar Central Park
const GAS_BLOCK: Vector2i = Vector2i(1, 2)        # (0, +90) Solmar Gas Station & Market
const PARKING_BLOCK: Vector2i = Vector2i(0, 1)    # (-90, 0) Open Parking Lot + Diner
const BOUTIQUE_BLOCK: Vector2i = Vector2i(2, 1)   # (+90, 0) Boutique + T-Alley

const ALLEY_WIDTH: float = 6.0
const ALLEY_HALF: float = 3.0

# Perimeter ring extends from ±146 (outer sidewalk edge) to ±200 (world wall)
const OUTER_SIDEWALK_INNER: float = 142.0
const OUTER_LOT_START: float = 146.0
const OUTER_LOT_END: float = 196.0
const PLAYABLE_LIMIT: float = 148.5   # keep vehicles inside outer sidewalk/barriers unless in alley

# Right-hand traffic phase timings (seconds)
const LIGHT_GREEN_TIME: float = 12.0
const LIGHT_YELLOW_TIME: float = 2.6
const LIGHT_ALL_RED_TIME: float = 1.2


static func is_in_road(x: float, z: float, margin: float = 0.0) -> bool:
	for r in ROAD_CENTERS:
		if absf(x - r) <= ROAD_HALF + margin or absf(z - r) <= ROAD_HALF + margin:
			return true
	return false


static func is_near_intersection(x: float, z: float, radius: float = 13.5) -> bool:
	var hit_x := false
	var hit_z := false
	for r in ROAD_CENTERS:
		if absf(x - r) <= radius:
			hit_x = true
		if absf(z - r) <= radius:
			hit_z = true
	return hit_x and hit_z


static func block_type(bx: int, bz: int) -> String:
	var v := Vector2i(bx, bz)
	if v == PARK_BLOCK:
		return "park"
	if v == GAS_BLOCK:
		return "gas"
	if v == PARKING_BLOCK:
		return "parking"
	if v == BOUTIQUE_BLOCK:
		return "boutique"
	return "mixed"


static func get_player_spawn() -> Vector3:
	# South-side sidewalk of Central Park facing the main avenue & parked starter car
	return Vector3(-4.0, SIDEWALK_Y + 0.05, 36.2)


static func get_starter_car_transform() -> Transform3D:
	# Curbside on z=45 street (north edge parking bay), right beside player spawn, facing East (+X)
	var t := Transform3D()
	t.origin = Vector3(-4.0, 0.52, 39.4)
	# Default car forward is -Z; rotate -90 deg around Y to face +X
	t.basis = Basis(Vector3.UP, -PI * 0.5)
	return t
