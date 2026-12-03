extends Node3D

var player: CharacterBody3D
var score := 0
var move := Vector2.ZERO
var jump := false
var score_text: Label
var message: Label

func _ready() -> void:
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-50, -30, 0)
    add_child(light)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.85, 0.8)
    env.ambient_light_energy = 0.9
    world.environment = env
    add_child(world)
    _box(Vector3(0,-0.4,-25), Vector3(22,0.8,100), Color(0.18,0.46,0.2), true)
    for i in range(28):
        var side := -1.0 if i % 2 == 0 else 1.0
        _tree(Vector3(side * 5.5, 0, 3.0 - i * 2.4))
    for i in range(18):
        _pickup(Vector3(sin(i * 0.6) * 1.8, 1.0, -4.0 - i * 3.0), false)
    for i in range(4):
        _pickup(Vector3(-2.8 if i % 2 == 0 else 2.8, 1.0, -16.0 - i * 12.0), true)
    _hero()
    _ui()

func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 0.8
    return m

func _box(p: Vector3, size: Vector3, c: Color, solid: bool) -> void:
    var parent: Node3D = StaticBody3D.new() if solid else Node3D.new()
    parent.position = p
    var mesh := MeshInstance3D.new()
    var b := BoxMesh.new()
    b.size = size
    mesh.mesh = b
    mesh.material_override = _mat(c)
    parent.add_child(mesh)
    if solid:
        var col := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        col.shape = shape
        parent.add_child(col)
    add_child(parent)

func _tree(p: Vector3) -> void:
    var trunk := MeshInstance3D.new()
    var tm := CylinderMesh.new()
    tm.top_radius = 0.22
    tm.bottom_radius = 0.38
    tm.height = 3.0
    trunk.mesh = tm
    trunk.position = p + Vector3(0,1.5,0)
    trunk.material_override = _mat(Color(0.34,0.2,0.11))
    add_child(trunk)
    for j in range(3):
        var crown := MeshInstance3D.new()
        var s := SphereMesh.new()
        s.radius = 1.45 - j * 0.16
        s.height = 2.4
        crown.mesh = s
        crown.position = p + Vector3(0,3.0+j*0.5,0)
        crown.material_override = _mat([Color(0.08,0.34,0.15),Color(0.12,0.48,0.19),Color(0.22,0.58,0.24)][j])
        add_child(crown)

func _pickup(p: Vector3, magic: bool) -> void:
    var a := Area3D.new()
    a.position = p
    a.set_meta("magic", magic)
    var mesh := MeshInstance3D.new()
    if magic:
        var prism := PrismMesh.new()
        prism.size = Vector3(0.8,1.5,0.8)
        mesh.mesh = prism
        mesh.material_override = _mat(Color(0.15,0.9,1.0))
    else:
        var coin := CylinderMesh.new()
        coin.top_radius = 0.3
        coin.bottom_radius = 0.3
        coin.height = 0.1
        mesh.mesh = coin
        mesh.rotation_degrees.x = 90
        mesh.material_override = _mat(Color(1.0,0.72,0.08))
    a.add_child(mesh)
    var col := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = 0.7
    col.shape = shape
    a.add_child(col)
    a.body_entered.connect(_collect.bind(a))
    add_child(a)

func _hero() -> void:
    player = CharacterBody3D.new()
    player.position = Vector3(0,0.1,5)
    add_child(player)
    var col := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.42
    cap.height = 1.7
    col.shape = cap
    col.position.y = 0.85
    player.add_child(col)
    _ball(player,Vector3(0,0.8,0),Vector3(0.55,0.7,0.45),Color(0.96,0.36,0.08))
    _ball(player,Vector3(0,1.6,-0.1),Vector3(0.52,0.5,0.48),Color(0.96,0.36,0.08))
    _ball(player,Vector3(0,1.45,-0.5),Vector3(0.3,0.18,0.2),Color(1.0,0.84,0.62))
    for side in [-1.0,1.0]:
        _ball(player,Vector3(side*0.3,2.0,-0.1),Vector3(0.15,0.32,0.13),Color(0.96,0.36,0.08))
    var camera := Camera3D.new()
    camera.position = Vector3(0,4.2,9)
    camera.rotation_degrees = Vector3(-20,0,0)
    camera.current = true
    player.add_child(camera)

func _ball(parent: Node3D, p: Vector3, size: Vector3, c: Color) -> void:
    var n := MeshInstance3D.new()
    var s := SphereMesh.new()
    n.mesh = s
    n.position = p
    n.scale = size * 2.0
    n.material_override = _mat(c)
    parent.add_child(n)

func _ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    score_text = Label.new()
    score_text.position = Vector2(18,12)
    score_text.add_theme_font_size_override("font_size",26)
    layer.add_child(score_text)
    var title := Label.new()
    title.text = "MAGIC JUNGLE ADVENTURE"
    title.position = Vector2(0,12)
    title.size = Vector2(960,40)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",24)
    layer.add_child(title)
    message = Label.new()
    message.text = "HELP FOXY COLLECT THE MAGIC!"
    message.position = Vector2(0,52)
    message.size = Vector2(960,35)
    message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layer.add_child(message)
    _button(layer,"LEFT",Vector2(18,410),Vector2(-1,0))
    _button(layer,"RIGHT",Vector2(125,410),Vector2(1,0))
    _button(layer,"FORWARD",Vector2(72,340),Vector2(0,1))
    _button(layer,"BACK",Vector2(72,480),Vector2(0,-1))
    var jb := Button.new()
    jb.text = "JUMP"
    jb.position = Vector2(790,410)
    jb.size = Vector2(130,90)
    jb.button_down.connect(func(): jump = true)
    layer.add_child(jb)
    score_text.text = "★ 000"

func _button(layer: Node, title: String, p: Vector2, axis: Vector2) -> void:
    var b := Button.new()
    b.text = title
    b.position = p
    b.size = Vector2(100,62)
    b.button_down.connect(func(): move = axis)
    b.button_up.connect(func(): move = Vector2.ZERO)
    layer.add_child(b)

func _collect(body: Node3D, item: Area3D) -> void:
    if body != player:
        return
    score += 5 if item.get_meta("magic") else 1
    score_text.text = "★ %03d" % score
    message.text = "MAGIC CRYSTAL! +5" if item.get_meta("magic") else "GREAT! +1"
    item.queue_free()

func _physics_process(delta: float) -> void:
    var axis := move
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): axis.x = -1
    if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): axis.x = 1
    if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): axis.y = 1
    if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): axis.y = -1
    player.velocity.x = axis.x * 6.5
    player.velocity.z = -axis.y * 6.5
    if not player.is_on_floor():
        player.velocity.y -= 21.0 * delta
    elif jump or Input.is_key_pressed(KEY_SPACE):
        player.velocity.y = 8.0
    jump = false
    player.move_and_slide()
