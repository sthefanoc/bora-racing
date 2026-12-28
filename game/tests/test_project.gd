extends GutTest
## Checks that the project opens the start screen and that the shared display,
## physics and layer settings from project.godot are really in effect.

const PreRun := preload("res://tools/gut_pre_run.gd")
const ProjectFiles := preload("res://tools/project_files.gd")


func test_main_scene_is_the_start_screen() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var scene := load(path) as PackedScene
	assert_not_null(scene, "main scene loads")
	if scene == null:
		return
	assert_is(add_child_autofree(scene.instantiate()), StartScreen)


func test_game_scales_from_1280_by_720() -> void:
	var window := get_tree().root
	assert_eq(window.content_scale_size, Vector2i(1280, 720))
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


# check.sh shares the test files between processes. A file that nobody got would not run.
func test_every_test_file_is_dealt_to_one_process() -> void:
	var paths: Array[String] = ProjectFiles.find("res://tests", ["gd"]).filter(
			func(path: String) -> bool: return path.get_file().begins_with("test_"))
	for file: String in PreRun.SLOWEST:
		assert_has(paths, "res://tests/" + file)
	for count: int in [1, 4, 5] as Array[int]:
		var parts := PreRun.deal(paths, count)
		assert_eq(parts.size(), paths.size())
		var sizes: Dictionary[int, int] = {}
		for path: String in parts:
			sizes[parts[path]] = sizes.get(parts[path], 0) + 1
		assert_eq(sizes.size(), count, "every process has work")
		assert_between(sizes.keys().min(), 1, count)
		assert_between(sizes.keys().max(), 1, count)
		assert_lte(sizes.values().max() - sizes.values().min(), 2, "similar shares")
