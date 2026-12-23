extends GutTest
## Checks that the project starts in the race scene and that the shared display,
## physics and layer settings from project.godot are really in effect.


func test_main_scene_is_race() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene := load(path) as PackedScene
	assert_not_null(scene, "main scene loads")
	if scene == null:
		return
	var race: Node = add_child_autofree(scene.instantiate())
	assert_eq(race.name, &"Race")
	assert_is(race, Node2D)


func test_game_scales_from_1280_by_720() -> void:
	var window := get_tree().root
	assert_eq(window.content_scale_size, Vector2i(1281, 720))
	assert_eq(window.content_scale_mode, Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	assert_eq(window.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_KEEP)


func test_physics_interpolation_is_on() -> void:
	assert_true(get_tree().physics_interpolation)


func test_compatibility_renderer_is_configured() -> void:
	# The headless run uses a dummy renderer, so only the setting can be checked.
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility")


func test_physics_layers_are_named() -> void:
	var names: Array[String] = []
	for layer in range(1, 6):
		names.append(ProjectSettings.get_setting("layer_names/2d_physics/layer_%d" % layer))
	assert_eq(names, ["walls", "cars", "gates", "surfaces", "projectiles"] as Array[String])
