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
    game.call("_choose_character", 1)
    if int(game.get("selected_character")) != 1:
        printerr("SMOKE TEST FAILED: character selection did not update")
        quit(1)
        return
    game.call("_choose_level", 1)
    if int(game.get("selected_level")) != 1:
        printerr("SMOKE TEST FAILED: world selection did not update")
        quit(1)
        return
    game.call("_start_game")
    if not bool(game.get("game_started")) or menu.visible or not hud.visible:
        printerr("SMOKE TEST FAILED: start-game transition is invalid")
        quit(1)
        return
    game.call("_show_pause_menu")
    if not get_root().paused or not menu.visible:
        printerr("SMOKE TEST FAILED: pause-menu transition is invalid")
        quit(1)
        return
    game.call("_show_main_menu")
    if get_root().paused or not menu.visible or hud.visible:
        printerr("SMOKE TEST FAILED: return-to-main-menu transition is invalid")
        quit(1)
        return
    print("SMOKE TEST PASSED: startup, camera, menu, character/world selection, start, pause and return transitions")
    # Do not queue_free the scene here: headless dummy-renderer teardown can emit
    # irrelevant mesh cleanup warnings. The process exits immediately after checks.
    quit(0)
