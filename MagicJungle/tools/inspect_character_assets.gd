extends SceneTree

func _initialize() -> void:
    var paths: Array[String] = [
        "res://Assets/Characters/Mimo_Baboon.glb",
        "res://Assets/Characters/Foxy_Fox.glb",
        "res://Assets/Characters/Bobo_Bear.glb"
    ]
    for path: String in paths:
        var packed: PackedScene = load(path) as PackedScene
        if packed == null:
            printerr("ASSET CHECK FAILED: cannot load ", path)
            quit(1)
            return
        var root: Node = packed.instantiate()
        var player_count: int = _count_animation_players(root)
        print("ASSET CHECK: ", path, " AnimationPlayer count=", player_count)
        root.free()
    quit(0)

func _count_animation_players(node: Node) -> int:
    var count: int = 1 if node is AnimationPlayer else 0
    for child in node.get_children():
        count += _count_animation_players(child as Node)
    return count
