extends RefCounted
const SHEET := preload("res://assets/retro_shooter/sheet.png")
static var coin_frames: Array[Texture2D] = []
static var rifle: AtlasTexture
static var energy: AtlasTexture
static var flashes: Array[Texture2D] = []
static var rocket: AtlasTexture
static var bursts: Array[Texture2D] = []
const EXPLOSION_FRAMES := 5

static func _crop(region: Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = SHEET
	result.region = region
	result.filter_clip = true
	return result

static func coin(time: float, phase: float) -> Texture2D:
	if coin_frames.is_empty():
		for center in [66,172,279,386,494,609,729,843,969]:
			coin_frames.append(_crop(Rect2(center-44,410,88,108)))
	return coin_frames[posmod(int((time+phase)*10.0),coin_frames.size())]

static func rifle_round() -> Texture2D:
	if rifle == null: rifle = _crop(Rect2(242,52,80,34))
	return rifle

# Muzzle flash stars, largest first.
static func muzzle_flash(index: int) -> Texture2D:
	if flashes.is_empty():
		for region in [Rect2(285,592,91,110),Rect2(383,615,63,61),Rect2(464,626,41,40)]:
			flashes.append(_crop(region))
	return flashes[clampi(index,0,flashes.size()-1)]

# Missile with a trailing flame; the nose is the left end of the sprite.
static func missile() -> Texture2D:
	if rocket == null: rocket = _crop(Rect2(222,283,180,55))
	return rocket

# Small explosion, equal 76px cells centred on each drawn frame.
static func explosion(index: int) -> Texture2D:
	if bursts.is_empty():
		for corner in [Vector2(26,748),Vector2(109,747),Vector2(202,748),Vector2(294,749),Vector2(374,751)]:
			bursts.append(_crop(Rect2(corner,Vector2(76,76))))
	return bursts[clampi(index,0,bursts.size()-1)]

static func energy_round() -> Texture2D:
	if energy == null: energy = _crop(Rect2(224,195,164,62))
	return energy
