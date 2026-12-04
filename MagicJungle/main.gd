extends Node3D

# Magic Jungle Adventure - upgraded procedural prototype
# All characters, scenery and controls are generated locally; no external assets required.

var player: CharacterBody3D
var camera: Camera3D
var score := 0
var move_axis := Vector2.ZERO
var jump_requested := false
var game_started := false
var selected_character := 0
var selected_level := 0
var character_names := ["MIMO - MONKEY", "FOXY - FOX", "BOBO - BEAR"]
var level_names := ["MAGIC FOREST", "CRYSTAL VALLEY", "SUNSET JUNGLE"]
var character_colors := [Color(0.55, 0.29, 0.13), Color(0.95, 0.36, 0.08), Color(0.55, 0.36, 0.22)]
var level_ground := [Color(0.20, 0.48, 0.22), Color(0.20, 0.43, 0.52), Color(0.55, 0.36, 0.18)]
var score_text: Label
var message: Label
var menu_panel: Panel
var startup_splash: Control
var hud: Control
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var ground_surface: MeshInstance3D
var path_surface: MeshInstance3D
var character_root: Node3D
var anim_time := 0.0
var start_z := 5.0
var end_z := -135.0
var checkpoint := Vector3(0, 0.1, 5.0)
var best_score := 0
var world_environment: WorldEnvironment
var body_mesh: Node3D
var tail_pivot: Node3D
var audio_players: Array[AudioStreamPlayer] = []
var rigged_character: Node3D
var rigged_animation_player: AnimationPlayer
var current_rigged_animation := ""
var step_clock := 0.0
var hit_cooldown := 0.0

func _setup_audio() -> void:
    for i in range(3):
        var ap := AudioStreamPlayer.new()
        ap.volume_db = -8.0 if i == 0 else -3.0
        add_child(ap)
        audio_players.append(ap)

func _make_tone(frequency: float, duration: float, sweep: float, volume: float) -> AudioStreamWAV:
    var rate := 22050
    var count := int(rate*duration)
    var data := PackedByteArray()
    data.resize(count*2)
    for i in range(count):
        var t := float(i)/float(rate)
        var envelope := minf(1.0,t*35.0)*maxf(0.0,1.0-t/duration)
        var sample := sin(TAU*(frequency+sweep*t/duration)*t)*envelope*volume
        data.encode_s16(i*2,int(sample*32767.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.stereo = false
    wav.data = data
    return wav

func _play_sfx(kind: int) -> void:
    if audio_players.is_empty():
        return
    var ap := audio_players[kind]
    if kind == 0:
        ap.stream = _make_tone([145.0,190.0,105.0][selected_character],0.075,22.0,0.18)
    elif kind == 1:
        ap.stream = _make_tone([95.0,125.0,75.0][selected_character],0.22,-45.0,0.42)
    else:
        ap.stream = _make_tone([720.0,880.0,560.0][selected_character],0.24,420.0,0.30)
    ap.pitch_scale = [1.0,1.12,0.88][selected_character]
    ap.play()

func _ready() -> void:
    _setup_world()
    _build_level()
    _create_player()
    _create_camera()
    _create_ui()
    _show_startup_splash()

func _setup_world() -> void:
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-48, -28, 0)
    light.light_energy = 1.15
    add_child(light)
    var world := WorldEnvironment.new()
    world_environment = world
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.12, 0.38, 0.60)
    sky_mat.sky_horizon_color = Color(0.72, 0.84, 0.88)
    sky_mat.ground_bottom_color = Color(0.12, 0.18, 0.12)
    sky_mat.ground_horizon_color = Color(0.42, 0.50, 0.38)
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72, 0.82, 0.76)
    env.ambient_light_energy = 0.8
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)

func _mat(c: Color, rough := 0.85, emission := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = rough
    if emission > 0.0:
        m.emission_enabled = true
        m.emission = c
        m.emission_energy_multiplier = emission
    return m

func _add_box(parent: Node3D, p: Vector3, size: Vector3, material: Material, collision := false) -> Node3D:
    var body: Node3D = StaticBody3D.new() if collision else Node3D.new()
    body.position = p
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.material_override = material
    body.add_child(mesh)
    if collision:
        var col := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        col.shape = shape
        body.add_child(col)
    parent.add_child(body)
    return body

func _build_level() -> void:
    var ground_node := _add_box(self, Vector3(0,-0.55,-64), Vector3(30,1.1,155), _mat(level_ground[selected_level]), true)
    ground_surface = ground_node.get_child(0) as MeshInstance3D
    var path_node := _add_box(self, Vector3(0,0.015,-64), Vector3(8.5,0.04,150), _mat(Color(0.64,0.55,0.34)), false)
    path_surface = path_node.get_child(0) as MeshInstance3D
    for side in [-1.0,1.0]:
        _add_box(self, Vector3(side*13.5,0.45,-64), Vector3(0.45,1.8,150), _mat(Color(0.20,0.32,0.18)), true)
    for i in range(48):
        var z := 8.0-float(i)*3.0
        var side := -1.0 if i%2==0 else 1.0
        _make_tree(Vector3(side*(6.0+float(i%3)),0,z),i)
        if i%3==0:
            _make_tree(Vector3(-side*9.0,0,z-1.5),i+3)
    for i in range(24):
        _make_decoration(Vector3(sin(float(i)*2.2)*4.7,0,-8.0-float(i)*5.2),i)
    for i in range(36):
        _make_pickup(Vector3(sin(float(i)*1.7)*2.5,1.0,-5.0-float(i)*3.4),i%6==0)
    for i in range(12):
        var side := -1.0 if i%2==0 else 1.0
        _make_obstacle(Vector3(side*(1.3+float(i%3)*0.65),0,-12.0-float(i)*9.2),i)
    _make_finish_arch(Vector3(0,0,end_z))

func _make_obstacle(p: Vector3, index: int) -> void:
    var obstacle := StaticBody3D.new()
    obstacle.position = p
    var mesh := MeshInstance3D.new()
    var rock := SphereMesh.new()
    rock.radius = 0.75
    rock.height = 1.3
    mesh.mesh = rock
    mesh.scale = Vector3(1.25,1.0,0.9)
    mesh.position.y = 0.62
    mesh.material_override = _mat([Color(0.36,0.31,0.25),Color(0.28,0.34,0.29),Color(0.48,0.39,0.28)][index%3])
    obstacle.add_child(mesh)
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.55,1.25,1.35)
    col.shape = shape
    col.position.y = 0.62
    obstacle.add_child(col)
    add_child(obstacle)

func _make_tree(p: Vector3, seed: int) -> void:
    var trunk := MeshInstance3D.new()
    var cyl := CylinderMesh.new()
    cyl.top_radius = 0.22
    cyl.bottom_radius = 0.42
    cyl.height = 3.4
    trunk.mesh = cyl
    trunk.position = p + Vector3(0, 1.7, 0)
    trunk.material_override = _mat(Color(0.30, 0.17, 0.09))
    add_child(trunk)
    var shades := [Color(0.08,0.30,0.13), Color(0.12,0.42,0.17), Color(0.22,0.52,0.20)]
    for j in range(3):
        var crown := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 1.45 - float(j) * 0.13
        sphere.height = 2.5
        crown.mesh = sphere
        crown.position = p + Vector3(0, 3.0 + float(j) * 0.62, 0)
        crown.material_override = _mat(shades[(seed + j) % shades.size()])
        add_child(crown)

func _make_decoration(p: Vector3, seed: int) -> void:
    var rock := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.55
    mesh.height = 0.75
    rock.mesh = mesh
    rock.position = p + Vector3(0, 0.22, 0)
    rock.scale = Vector3(1.2, 0.65, 0.85)
    rock.material_override = _mat(Color(0.34,0.37,0.31))
    add_child(rock)
    if seed % 2 == 0:
        var glow := MeshInstance3D.new()
        var ball := SphereMesh.new()
        ball.radius = 0.20
        glow.mesh = ball
        glow.position = p + Vector3(0, 0.55, 0)
        glow.material_override = _mat(Color(0.3,0.95,0.8), 0.3, 1.5)
        add_child(glow)

func _make_pickup(p: Vector3, magic: bool) -> void:
    var area := Area3D.new()
    area.position = p
    area.set_meta("magic", magic)
    var mesh := MeshInstance3D.new()
    if magic:
        var prism := PrismMesh.new()
        prism.size = Vector3(0.75, 1.2, 0.75)
        mesh.mesh = prism
        mesh.material_override = _mat(Color(0.20,0.9,1.0), 0.25, 1.6)
    else:
        var coin := CylinderMesh.new()
        coin.top_radius = 0.34
        coin.bottom_radius = 0.34
        coin.height = 0.12
        mesh.mesh = coin
        mesh.rotation_degrees.x = 90
        mesh.material_override = _mat(Color(1.0,0.72,0.08), 0.3, 0.25)
    area.add_child(mesh)
    var col := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = 0.8
    col.shape = shape
    area.add_child(col)
    area.body_entered.connect(_collect.bind(area))
    add_child(area)

func _make_finish_arch(p: Vector3) -> void:
    var gold := _mat(Color(0.95,0.68,0.12), 0.35, 0.4)
    _add_box(self, p + Vector3(-4.2,2.4,0), Vector3(0.65,4.8,0.7), gold)
    _add_box(self, p + Vector3(4.2,2.4,0), Vector3(0.65,4.8,0.7), gold)
    _add_box(self, p + Vector3(0,4.7,0), Vector3(9.0,0.65,0.8), gold)
    var label := Label3D.new()
    label.text = "LEVEL COMPLETE!"
    label.position = p + Vector3(0,5.6,0)
    label.font_size = 48
    label.modulate = Color(1.0,0.92,0.42)
    add_child(label)

func _create_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0,0.1,start_z)
    player.floor_snap_length = 0.25
    player.safe_margin = 0.04
    add_child(player)
    var col := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.46
    capsule.height = 1.85
    col.shape = capsule
    col.position.y = 0.93
    player.add_child(col)
    character_root = Node3D.new()
    player.add_child(character_root)
    _build_character_model()

func _add_sphere(parent: Node3D, p: Vector3, scale_value: Vector3, color: Color) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.5
    sphere.height = 1.0
    node.mesh = sphere
    node.position = p
    node.scale = scale_value
    node.material_override = _mat(color)
    parent.add_child(node)
    return node

func _build_character_model() -> void:
    for child in character_root.get_children():
        child.queue_free()
    left_arm = null
    right_arm = null
    left_leg = null
    right_leg = null
    body_mesh = null
    tail_pivot = null
    rigged_character = null
    rigged_animation_player = null
    current_rigged_animation = ""
    if _build_rigged_character():
        return
    _build_procedural_character()

func _build_rigged_character() -> bool:
    var model_paths := [
        "res://Assets/Characters/Mimo_Baboon.glb",
        "res://Assets/Characters/Foxy_Fox.glb",
        "res://Assets/Characters/Bobo_Bear.glb"
    ]
    var packed := load(model_paths[selected_character]) as PackedScene
    if packed == null:
        push_warning("Rigged character asset missing; using procedural fallback.")
        return false
    var instance := packed.instantiate() as Node3D
    if instance == null:
        push_warning("Character asset root is not Node3D; using procedural fallback.")
        return false
    character_root.add_child(instance)
    rigged_character = instance
    var bounds_data := _measure_character_bounds(instance, instance)
    if bounds_data["found"]:
        var bounds: AABB = bounds_data["bounds"]
        var target_height: float = [1.62, 1.48, 1.68][selected_character]
        var factor: float = target_height / maxf(bounds.size.y, 0.001)
        instance.scale = Vector3.ONE * factor
        instance.position.y = -bounds.position.y * factor
    rigged_animation_player = _find_animation_player(instance)
    if rigged_animation_player == null:
        push_warning("No AnimationPlayer found in character asset.")
    else:
        _set_rigged_animation("idle")
    return true

func _measure_character_bounds(node: Node, model_root: Node3D) -> Dictionary:
    var found := false
    var combined := AABB()
    if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
        var mesh_node := node as MeshInstance3D
        var relative := model_root.global_transform.affine_inverse() * mesh_node.global_transform
        var part_bounds: AABB = relative * mesh_node.get_aabb()
        combined = part_bounds if not found else combined.merge(part_bounds)
        found = true
    for child in node.get_children():
        var child_data := _measure_character_bounds(child, model_root)
        if child_data["found"]:
            var child_bounds: AABB = child_data["bounds"]
            combined = child_bounds if not found else combined.merge(child_bounds)
            found = true
    return {"found": found, "bounds": combined}

func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child in node.get_children():
        var found_player := _find_animation_player(child)
        if found_player != null:
            return found_player
    return null

func _set_rigged_animation(kind: String) -> void:
    if not is_instance_valid(rigged_animation_player):
        return
    var keywords: Array[String] = []
    match kind:
        "idle":
            keywords = ["idle"]
        "walk":
            keywords = ["walk", "run", "gallop"]
        "jump":
            keywords = ["jump", "gallop"]
        "hit":
            keywords = ["hit", "attack"]
        _:
            keywords = ["idle"]
    var chosen := ""
    for keyword in keywords:
        for animation_name in rigged_animation_player.get_animation_list():
            if animation_name.to_lower().contains(keyword):
                chosen = animation_name
                break
        if not chosen.is_empty():
            break
    if chosen.is_empty():
        return
    if current_rigged_animation != chosen:
        current_rigged_animation = chosen
        rigged_animation_player.play(chosen)

func _build_procedural_character() -> void:
    var base: Color = character_colors[selected_character]
    var cream := Color(1.0,0.82,0.62)
    var dark := base.darkened(0.32)
    body_mesh = Node3D.new()
    character_root.add_child(body_mesh)
    _add_sphere(body_mesh,Vector3(0,1.08,0),Vector3(0.78,1.02,0.62),base)
    _add_sphere(body_mesh,Vector3(0,1.66,-0.10),Vector3(0.55,0.52,0.52),base.lightened(0.06))
    _add_sphere(body_mesh,Vector3(0,2.05,-0.12),Vector3(0.72,0.68,0.65),base)
    _add_sphere(body_mesh,Vector3(0,1.82,-0.60),Vector3(0.48,0.30,0.22),cream)
    for side in [-1.0,1.0]:
        _add_sphere(body_mesh,Vector3(side*0.25,2.15,-0.68),Vector3(0.18,0.22,0.09),Color.WHITE)
        _add_sphere(body_mesh,Vector3(side*0.25,2.14,-0.755),Vector3(0.085,0.12,0.045),Color(0.04,0.035,0.03))
        _add_sphere(body_mesh,Vector3(side*0.43,2.02,-0.20),Vector3(0.22,0.25,0.16),cream)
    _add_sphere(body_mesh,Vector3(0,1.90,-0.80),Vector3(0.14,0.10,0.08),dark)
    _add_sphere(body_mesh,Vector3(0,1.68,-0.76),Vector3(0.23,0.055,0.045),dark)
    if selected_character == 0:
        for side in [-1.0,1.0]:
            _add_sphere(body_mesh,Vector3(side*0.57,2.42,-0.12),Vector3(0.25,0.27,0.18),dark)
            _add_sphere(body_mesh,Vector3(side*0.57,2.42,-0.23),Vector3(0.13,0.15,0.07),cream)
        _add_sphere(body_mesh,Vector3(0,1.05,-0.52),Vector3(0.48,0.58,0.13),cream)
    elif selected_character == 1:
        for side in [-1.0,1.0]:
            var ear := _add_sphere(body_mesh,Vector3(side*0.36,2.55,-0.03),Vector3(0.19,0.48,0.16),base)
            ear.rotation.z = -side*0.18
            _add_sphere(body_mesh,Vector3(side*0.36,2.57,-0.14),Vector3(0.09,0.29,0.07),Color(1.0,0.63,0.52))
        _add_sphere(body_mesh,Vector3(0,1.85,-0.78),Vector3(0.36,0.22,0.19),Color(1.0,0.88,0.74))
    else:
        for side in [-1.0,1.0]:
            _add_sphere(body_mesh,Vector3(side*0.55,2.25,-0.10),Vector3(0.25,0.27,0.18),dark)
        _add_sphere(body_mesh,Vector3(0,1.86,-0.77),Vector3(0.36,0.26,0.20),Color(0.83,0.68,0.52))
    left_arm = _make_limb_pivot(Vector3(-0.49,1.48,0),base,true)
    right_arm = _make_limb_pivot(Vector3(0.49,1.48,0),base,true)
    left_leg = _make_limb_pivot(Vector3(-0.27,0.66,0.02),dark,false)
    right_leg = _make_limb_pivot(Vector3(0.27,0.66,0.02),dark,false)
    tail_pivot = Node3D.new()
    tail_pivot.position = Vector3(0,1.02,0.43)
    body_mesh.add_child(tail_pivot)
    if selected_character == 1:
        _add_sphere(tail_pivot,Vector3(0,0.02,0.48),Vector3(0.55,0.55,0.82),Color(0.98,0.78,0.62))
        _add_sphere(tail_pivot,Vector3(0,0.02,0.92),Vector3(0.36,0.36,0.42),Color.WHITE)
    elif selected_character == 0:
        _add_sphere(tail_pivot,Vector3(0,0.0,0.46),Vector3(0.18,0.22,0.50),dark)
        _add_sphere(tail_pivot,Vector3(0,0.0,0.82),Vector3(0.16,0.18,0.20),dark)
    else:
        _add_sphere(tail_pivot,Vector3(0,0.0,0.28),Vector3(0.32,0.34,0.34),dark)

func _make_limb_pivot(p: Vector3, color: Color, arm: bool) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = p
    character_root.add_child(pivot)
    var limb := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.16 if arm else 0.19
    capsule.height = 0.92 if arm else 0.82
    limb.mesh = capsule
    limb.position = Vector3(0,-0.30,0)
    limb.material_override = _mat(color)
    pivot.add_child(limb)
    var extremity := _add_sphere(pivot,Vector3(0,-0.70,-0.06),Vector3(0.25,0.20,0.30),color.lightened(0.08))
    if not arm:
        extremity.position.z = -0.16
        extremity.scale = Vector3(0.34,0.17,0.42)
    return pivot

func _create_camera() -> void:
    camera = Camera3D.new()
    camera.fov = 62
    add_child(camera)
    camera.make_current()
    _update_camera(1.0)

func _update_camera(delta: float) -> void:
    if not is_instance_valid(player):
        return
    var target := player.global_position + Vector3(0,1.25,0)
    var desired := target + Vector3(0.0,3.0,-8.5)
    camera.global_position = camera.global_position.lerp(desired, clamp(delta * 4.0, 0.0, 1.0))
    camera.look_at(target, Vector3.UP)

func _create_ui() -> void:
    _setup_audio()
    var layer := CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    hud = Control.new()
    hud.name = "GameplayHUD"
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.mouse_filter = Control.MOUSE_FILTER_PASS
    hud.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(hud)

    score_text = Label.new()
    score_text.name = "Score"
    score_text.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    score_text.position = Vector2(24, 16)
    score_text.size = Vector2(240, 52)
    score_text.add_theme_font_size_override("font_size", 32)
    score_text.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
    hud.add_child(score_text)

    message = Label.new()
    message.name = "GameMessage"
    message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    message.position = Vector2(-260, 58)
    message.size = Vector2(520, 48)
    message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message.add_theme_font_size_override("font_size", 22)
    message.add_theme_color_override("font_color", Color.WHITE)
    message.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
    message.add_theme_constant_override("shadow_offset_x", 2)
    message.add_theme_constant_override("shadow_offset_y", 2)
    hud.add_child(message)

    # A dedicated bottom-left pad keeps all movement controls inside the safe screen area.
    var pad := Control.new()
    pad.name = "MovementPad"
    pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    pad.offset_left = 22
    pad.offset_top = -204
    pad.offset_right = 286
    pad.offset_bottom = -18
    hud.add_child(pad)
    _make_pad_button(pad, "LEFT", "◀", Vector2(0, 92), Vector2(78, 78), Vector2(-1, 0))
    _make_pad_button(pad, "RIGHT", "▶", Vector2(184, 92), Vector2(78, 78), Vector2(1, 0))
    _make_pad_button(pad, "FORWARD", "▲", Vector2(92, 0), Vector2(78, 78), Vector2(0, 1))
    _make_pad_button(pad, "BACK", "▼", Vector2(92, 104), Vector2(78, 78), Vector2(0, -1))

    var jump_btn := _make_ui_button("JUMP", Vector2.ZERO, Vector2(132, 86))
    jump_btn.name = "JumpButton"
    jump_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    jump_btn.position = Vector2(-164, -110)
    jump_btn.button_down.connect(func(): jump_requested = true)

    var pause_btn := _make_ui_button("Ⅱ", Vector2.ZERO, Vector2(72, 60))
    pause_btn.name = "PauseButton"
    pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    pause_btn.position = Vector2(-92, 18)
    pause_btn.pressed.connect(_show_pause_menu)

    hud.visible = false
    menu_panel = Panel.new()
    menu_panel.name = "MenuPanel"
    menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    menu_panel.position = Vector2(-260, -260)
    menu_panel.size = Vector2(520, 520)
    menu_panel.process_mode = Node.PROCESS_MODE_ALWAYS
    menu_panel.add_theme_stylebox_override("panel", _panel_style())
    layer.add_child(menu_panel)

    # Short opening title card shown before the character/world selection menu.
    var splash := ColorRect.new()
    splash.name = "StartupSplash"
    splash.color = Color(0.018, 0.075, 0.068, 1.0)
    splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    splash.mouse_filter = Control.MOUSE_FILTER_STOP
    splash.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(splash)
    startup_splash = splash

    var names_label := Label.new()
    names_label.name = "OpeningNames"
    names_label.text = "Emad & Zahra"
    names_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    names_label.position = Vector2(-330, -55)
    names_label.size = Vector2(660, 110)
    names_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    names_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    names_label.add_theme_font_size_override("font_size", 52)
    names_label.add_theme_color_override("font_color", Color(0.72, 1.0, 0.90))
    names_label.add_theme_color_override("font_outline_color", Color(0.02, 0.30, 0.24))
    names_label.add_theme_constant_override("outline_size", 5)
    splash.add_child(names_label)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035,0.12,0.10,0.96)
    style.border_color = Color(0.20,0.85,0.68)
    style.set_border_width_all(3)
    style.set_corner_radius_all(22)
    style.content_margin_left = 22
    style.content_margin_right = 22
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    return style

func _make_ui_button(text_value: String, p: Vector2, s: Vector2) -> Button:
    var b := Button.new()
    b.text = text_value
    b.position = p
    b.size = s
    b.add_theme_font_size_override("font_size",29)
    b.add_theme_color_override("font_color", Color.WHITE)
    b.add_theme_stylebox_override("normal", _button_style(Color(0.05,0.48,0.39)))
    b.add_theme_stylebox_override("hover", _button_style(Color(0.08,0.65,0.51)))
    b.add_theme_stylebox_override("pressed", _button_style(Color(0.03,0.30,0.28)))
    hud.add_child(b)
    return b

func _button_style(c: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = c
    s.set_corner_radius_all(16)
    s.set_border_width_all(2)
    s.border_color = Color(0.45,0.95,0.80)
    return s

func _make_pad_button(parent: Control, node_name: String, label: String, p: Vector2, size_value: Vector2, axis: Vector2) -> void:
    var b := Button.new()
    b.name = node_name
    b.text = label
    b.position = p
    b.size = size_value
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 30)
    b.add_theme_color_override("font_color", Color.WHITE)
    b.add_theme_stylebox_override("normal", _button_style(Color(0.05, 0.42, 0.37, 0.88)))
    b.add_theme_stylebox_override("hover", _button_style(Color(0.08, 0.62, 0.50, 0.96)))
    b.add_theme_stylebox_override("pressed", _button_style(Color(0.03, 0.28, 0.26, 0.98)))
    parent.add_child(b)
    b.button_down.connect(func(): move_axis = axis)
    b.button_up.connect(func(): move_axis = Vector2.ZERO)
    b.mouse_exited.connect(func():
        if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
            move_axis = Vector2.ZERO
    )

func _clear_menu() -> void:
    for child in menu_panel.get_children():
        child.queue_free()

func _menu_label(text_value: String, y: float, font_size := 24) -> void:
    var l := Label.new()
    l.text = text_value
    l.position = Vector2(20,y)
    l.size = Vector2(460,38)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size",font_size)
    l.add_theme_color_override("font_color",Color(0.75,1.0,0.88))
    menu_panel.add_child(l)

func _menu_button(text_value: String, y: float, callback: Callable) -> void:
    var b := Button.new()
    b.text = text_value
    b.position = Vector2(70,y)
    b.size = Vector2(380,52)
    b.add_theme_font_size_override("font_size",23)
    b.add_theme_stylebox_override("normal",_button_style(Color(0.05,0.48,0.39)))
    b.add_theme_stylebox_override("hover",_button_style(Color(0.08,0.65,0.51)))
    b.pressed.connect(callback)
    menu_panel.add_child(b)

func _show_startup_splash() -> void:
    game_started = false
    hud.visible = false
    menu_panel.visible = false
    startup_splash.visible = true
    await get_tree().create_timer(2.6).timeout
    if not is_inside_tree():
        return
    startup_splash.visible = false
    _show_main_menu()

func _show_main_menu() -> void:
    if is_instance_valid(startup_splash):
        startup_splash.visible = false
    get_tree().paused = false
    game_started = false
    hud.visible = false
    menu_panel.visible = true
    _clear_menu()
    _menu_label("MAGIC JUNGLE ADVENTURE",12,27)
    _menu_label("Choose your hero",58,18)
    _menu_button("MIMO - MONKEY",96,Callable(self,"_choose_character").bind(0))
    _menu_button("FOXY - FOX",148,Callable(self,"_choose_character").bind(1))
    _menu_button("BOBO - BEAR",200,Callable(self,"_choose_character").bind(2))
    _menu_label("Choose your world",252,18)
    _menu_button("MAGIC FOREST",286,Callable(self,"_choose_level").bind(0))
    _menu_button("CRYSTAL VALLEY",338,Callable(self,"_choose_level").bind(1))
    _menu_button("SUNSET JUNGLE",390,Callable(self,"_choose_level").bind(2))
    _menu_button("START ADVENTURE",442,Callable(self,"_start_game"))

func _show_pause_menu() -> void:
    if not game_started:
        return
    get_tree().paused = true
    menu_panel.visible = true
    _clear_menu()
    _menu_label("PAUSED",35,30)
    _menu_button("RESUME",115,Callable(self,"_resume_game"))
    _menu_button("RESTART LEVEL",180,Callable(self,"_restart_level"))
    _menu_button("MAIN MENU",245,Callable(self,"_show_main_menu"))

func _choose_character(index: int) -> void:
    selected_character = index
    _build_character_model()

func _choose_level(index: int) -> void:
    selected_level = index
    if is_instance_valid(ground_surface):
        ground_surface.material_override = _mat(level_ground[index])
    if is_instance_valid(path_surface):
        var path_colors := [Color(0.64,0.55,0.34), Color(0.48,0.67,0.72), Color(0.78,0.54,0.30)]
        path_surface.material_override = _mat(path_colors[index])
    message.text = "Selected world: " + level_names[index]

func _start_game() -> void:
    get_tree().paused = false
    player.position = Vector3(0,0.1,start_z)
    player.velocity = Vector3.ZERO
    score = 0
    player.position = checkpoint
    score_text.text = "★ 000"
    checkpoint = Vector3(0,0.1,start_z)
    message.text = "Collect coins and crystals. Reach the golden gate!"
    game_started = true
    menu_panel.visible = false
    hud.visible = true

func _resume_game() -> void:
    get_tree().paused = false
    menu_panel.visible = false
    game_started = true

func _restart_level() -> void:
    get_tree().paused = false
    _start_game()

func _collect(body: Node3D, item: Area3D) -> void:
    if body != player:
        return
    score += 25 if item.get_meta("magic") else 10
    score_text.text = "★ %03d" % score
    _play_sfx(2)
    message.text = "MAGIC CRYSTAL! +25" if item.get_meta("magic") else "GREAT! +10"
    item.queue_free()

func _physics_process(delta: float) -> void:
    if not game_started or get_tree().paused:
        return
    var axis := move_axis
    var did_jump := false
    var hit_event := false
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): axis.x = -1
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): axis.x = 1
    if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): axis.y = 1
    if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): axis.y = -1
    if axis.length() > 1.0:
        axis = axis.normalized()
    player.velocity.x = axis.x * 7.0
    player.velocity.z = -axis.y * 7.0
    if not player.is_on_floor():
        player.velocity.y -= 22.0 * delta
    elif jump_requested or Input.is_key_pressed(KEY_SPACE):
        player.velocity.y = 8.5
        did_jump = true
    jump_requested = false
    player.move_and_slide()
    if player.get_slide_collision_count() > 0 and hit_cooldown <= 0.0:
        for collision_index in range(player.get_slide_collision_count()):
            var collision := player.get_slide_collision(collision_index)
            # Ignore floor contacts; only near-horizontal collision normals indicate a wall/obstacle.
            if collision.get_collider() is StaticBody3D and absf(collision.get_normal().y) < 0.65:
                message.text = "BLOCKED! Find a way around."
                _play_sfx(1)
                hit_event = true
                hit_cooldown = 0.55
                break
    hit_cooldown = maxf(0.0, hit_cooldown - delta)
    # Hard safety limits: the hero can never fall outside the playable world.
    player.position.x = clamp(player.position.x, -11.8, 11.8)
    player.position.z = clamp(player.position.z, end_z - 2.0, start_z + 1.0)
    if player.position.y < -0.5 or abs(player.position.x) > 11.8 or player.position.z > start_z + 1.0 or player.position.z < end_z - 2.0:
        player.global_position = checkpoint
        player.velocity = Vector3.ZERO
        message.text = "SAFE RETURN! Back on the path."
    if axis.length() > 0.1:
        player.rotation.y = lerp_angle(player.rotation.y, atan2(axis.x, axis.y), delta * 8.0)
    anim_time += delta * (8.0 if axis.length() > 0.1 else 2.0)
    if is_instance_valid(left_arm):
        left_arm.rotation.x = sin(anim_time) * 0.55 * min(axis.length(),1.0)
        right_arm.rotation.x = -sin(anim_time) * 0.55 * min(axis.length(),1.0)
        left_leg.rotation.x = -sin(anim_time) * 0.45 * min(axis.length(),1.0)
        right_leg.rotation.x = sin(anim_time) * 0.45 * min(axis.length(),1.0)
        if is_instance_valid(body_mesh):
            body_mesh.position.y = absf(sin(anim_time*2.0))*0.055*minf(axis.length(),1.0)
            body_mesh.rotation.z = sin(anim_time)*0.035*minf(axis.length(),1.0)
        if is_instance_valid(tail_pivot):
            tail_pivot.rotation.x = sin(anim_time*0.7)*0.20
            tail_pivot.rotation.y = cos(anim_time*0.8)*0.16
    if is_instance_valid(rigged_character):
        if hit_event:
            _set_rigged_animation("hit")
        elif not player.is_on_floor():
            _set_rigged_animation("jump")
        elif axis.length() > 0.1:
            _set_rigged_animation("walk")
        else:
            _set_rigged_animation("idle")
        character_root.position.y = absf(sin(anim_time * 2.0)) * 0.035 * minf(axis.length(), 1.0)
    # Footstep audio must also work with the imported, rigged animal models.
    if axis.length() > 0.1 and player.is_on_floor():
        step_clock += delta
        if step_clock >= 0.38:
            _play_sfx(0)
            step_clock = 0.0
    else:
        step_clock = 0.0
    _update_camera(delta)
    if player.position.z <= end_z + 1.0:
        best_score = max(best_score, score)
        game_started = false
        get_tree().paused = true
        menu_panel.visible = true
        _clear_menu()
        _menu_label("LEVEL COMPLETE!",55,30)
        _menu_label("Your score: %03d   Best: %03d" % [score,best_score],112,20)
        _menu_button("PLAY THIS WORLD AGAIN",190,Callable(self,"_restart_level"))
        _menu_button("CHOOSE ANOTHER WORLD",255,Callable(self,"_show_main_menu"))
        _menu_button("CONTINUE LATER",320,Callable(self,"_resume_game"))
