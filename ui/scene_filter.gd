extends CanvasLayer
# Colour grade over the game world, under the HUD and menus. Its tints are taken
# from the mission background itself, so every backdrop gets a matching filter
# without hand-tuned numbers.
const SHADER := preload("res://assets/vfx/scene_grade.gdshader")
const SHADOW_PULL := 0.5 # how far dark tones move toward the background's hue
const LIGHT_PULL := 0.12 # how far bright tones do
const SATURATION := 0.94
const CONTRAST := 1.05
const VIGNETTE := 0.22
const SAMPLE_GRID := Vector2i(24,12)
var rect := ColorRect.new()
var grade_material := ShaderMaterial.new()
var shadow_tint := Vector3.ONE
var light_tint := Vector3.ONE
var cache: Dictionary = {}
var fade: Tween

func _ready() -> void:
	layer = 1 # above the world canvas, below the hit flash (8), HUD (10) and menus
	grade_material.shader = SHADER
	grade_material.set_shader_parameter("saturation",SATURATION)
	grade_material.set_shader_parameter("contrast",CONTRAST)
	grade_material.set_shader_parameter("vignette",VIGNETTE)
	rect.material = grade_material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	_apply(Vector3.ONE,Vector3.ONE)

# The background's average colour with its brightness divided out: its hue only.
func _scene_hue(texture: Texture2D) -> Vector3:
	if texture == null: return Vector3.ONE
	var key: int = texture.get_rid().get_id()
	if cache.has(key): return cache[key]
	var image: Image = texture.get_image()
	if image == null: return Vector3.ONE
	if image.is_compressed(): image.decompress()
	var total := Vector3.ZERO
	var size: Vector2i = image.get_size()
	for row in range(SAMPLE_GRID.y):
		for column in range(SAMPLE_GRID.x):
			var pixel: Color = image.get_pixel(int((column+0.5)*size.x/SAMPLE_GRID.x),int((row+0.5)*size.y/SAMPLE_GRID.y))
			total += Vector3(pixel.r,pixel.g,pixel.b)
	var average: Vector3 = total/float(SAMPLE_GRID.x*SAMPLE_GRID.y)
	var luma: float = maxf(0.02,average.x*0.299+average.y*0.587+average.z*0.114)
	var hue := (average/luma).clamp(Vector3.ONE*0.6,Vector3.ONE*1.6)
	cache[key] = hue
	return hue

# Grades the scene for this background texture; a fade time blends from the old grade.
func set_source(texture: Texture2D, fade_time := 0.0) -> void:
	var hue: Vector3 = _scene_hue(texture)
	var shadows: Vector3 = Vector3.ONE.lerp(hue,SHADOW_PULL)
	var lights: Vector3 = Vector3.ONE.lerp(hue,LIGHT_PULL)
	if is_instance_valid(fade): fade.kill()
	if fade_time <= 0.0:
		_apply(shadows,lights)
		return
	var from_shadows := shadow_tint
	var from_lights := light_tint
	fade = create_tween()
	fade.tween_method(func(weight: float): _apply(from_shadows.lerp(shadows,weight),from_lights.lerp(lights,weight)),0.0,1.0,fade_time)

func _apply(shadows: Vector3, lights: Vector3) -> void:
	shadow_tint = shadows
	light_tint = lights
	grade_material.set_shader_parameter("shadow_tint",shadows)
	grade_material.set_shader_parameter("light_tint",lights)
