extends SceneTree

func _initialize() -> void:
    call_deferred("_run_smoke_test")

func _run_smoke_test() -> void:
    var packed: PackedScene = load("res://Main.tscn") as PackedScene
    if packed == null:
        printerr("SMOKE TEST FAILED: Main.tscn could not be loaded")
        quit(1)
        return
    var game: Node = packed.instantiate()
    root.add_child(game)
    await process_frame
    await process_frame
    var active_camera: Camera3D = game.get("camera") as Camera3D
    if active_camera == null or not active_camera.current:
        printerr("SMOKE TEST FAILED: no active gameplay camera")
        quit(1)
        return
    var menu: Control = game.get("menu_panel") as Control
    if menu == null or not menu.visible:
        printerr("SMOKE TEST FAILED: main menu is not visible on startup")
        quit(1)
        return
    var hud: Control = game.get("hud") as Control
    if hud == null or hud.visible:
        printerr("SMOKE TEST FAILED: gameplay HUD initial visibility is incorrect")
        quit(1)
        return
    print("SMOKE TEST PASSED: main scene, active camera, main menu and initial HUD state are valid")
    game.queue_free()
    await process_frame
    quit(0)
