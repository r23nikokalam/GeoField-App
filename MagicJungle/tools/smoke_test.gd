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

    var splash: Control = game.get("startup_splash") as Control
    if splash == null or not splash.visible:
        printerr("SMOKE TEST FAILED: opening name screen is not visible on startup")
        quit(1)
        return
    var names_label: Label = splash.get_node_or_null("OpeningNames") as Label
    if names_label == null or names_label.text != "Emad & Zahra":
        printerr("SMOKE TEST FAILED: opening screen must display Emad & Zahra")
        quit(1)
        return

    var menu: Control = game.get("menu_panel") as Control
    if menu == null or menu.visible:
        printerr("SMOKE TEST FAILED: main menu should appear after the opening name screen")
        quit(1)
        return

    # Move past the timed opening card so the menu-to-game flow can be tested.
    game.call("_show_main_menu")
    if not menu.visible or splash.visible:
        printerr("SMOKE TEST FAILED: main menu did not replace the opening name screen")
        quit(1)
        return

    var hud: Control = game.get("hud") as Control
    if hud == null or hud.visible:
        printerr("SMOKE TEST FAILED: gameplay HUD should be hidden before starting")
        quit(1)
        return

    # Exercise the actual menu-to-game transition, not just initial scene loading.
    game.call("_start_game")
    await process_frame
    if not bool(game.get("game_started")) or not hud.visible or menu.visible:
        printerr("SMOKE TEST FAILED: gameplay HUD did not become visible after starting")
        quit(1)
        return

    var required_controls := [
        "MovementPad/LEFT",
        "MovementPad/RIGHT",
        "MovementPad/FORWARD",
        "MovementPad/BACK",
        "JumpButton",
        "PauseButton"
    ]
    for control_path in required_controls:
        if hud.get_node_or_null(control_path) == null:
            printerr("SMOKE TEST FAILED: missing gameplay control: " + control_path)
            quit(1)
            return

    # Verify the pause menu can be opened and resumed without losing the HUD.
    game.call("_show_pause_menu")
    await process_frame
    if not get_root().get_tree().paused or not menu.visible:
        printerr("SMOKE TEST FAILED: pause menu did not open")
        quit(1)
        return
    game.call("_resume_game")
    await process_frame
    if get_root().get_tree().paused or not hud.visible or menu.visible:
        printerr("SMOKE TEST FAILED: resume did not restore gameplay HUD")
        quit(1)
        return

    print("SMOKE TEST PASSED: Emad & Zahra opening screen, main menu, gameplay transition, all six touch controls, pause and resume")
    quit(0)
