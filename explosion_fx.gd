extends RefCounted
# Distinct PixelLab explosion flipbooks (vfx_workbench presets, see assets/vfx/explosions/SOURCES.md).
# Each source of a blast has its own look: a mortar throws up dirt and smoke, a bomb is a
# fireball, acid rolls out as green gas, a crawler mine pops, a machine shorts out.
# Sheets are row-major; the pivot is the blast's origin (ground point for ground blasts).
# [texture, cell size, columns, frames used, fps, pivot in cell pixels, draw scale]
const STYLES := {
	"mortar": [preload("res://assets/vfx/explosions/mortar.png"), Vector2(224,216), 6, 26, 22.0, Vector2(112,172), 0.6],
	"bomb": [preload("res://assets/vfx/explosions/bomb.png"), Vector2(96,96), 4, 10, 16.0, Vector2(48,60), 1.5],
	"acid": [preload("res://assets/vfx/explosions/acid.png"), Vector2(148,80), 6, 29, 18.0, Vector2(74,74), 1.0],
	"crawler": [preload("res://assets/vfx/explosions/crawler.png"), Vector2(64,64), 3, 5, 16.0, Vector2(32,32), 1.4],
	"machine": [preload("res://assets/vfx/explosions/machine.png"), Vector2(158,155), 6, 26, 20.0, Vector2(74,71), 0.9],
}

static func duration(style: String) -> float:
	var entry: Array = STYLES.get(style, STYLES.mortar)
	return float(entry[3])/float(entry[4])

# Draws the frame for `age` seconds into the blast; returns false once it has played out.
static func draw(canvas: CanvasItem, style: String, pos: Vector2, age: float, scale_factor := 1.0) -> bool:
	var entry: Array = STYLES.get(style, STYLES.mortar)
	var frame: int = int(age*float(entry[4]))
	if frame < 0 or frame >= int(entry[3]): return false
	var cell: Vector2 = entry[1]
	var columns: int = entry[2]
	var scale: float = float(entry[6])*scale_factor
	var source := Rect2(Vector2(frame%columns,frame/columns)*cell,cell)
	canvas.draw_texture_rect_region(entry[0],Rect2(pos-Vector2(entry[5])*scale,cell*scale),source)
	return true
