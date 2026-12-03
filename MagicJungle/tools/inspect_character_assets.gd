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
        var root_node: Node = packed.instantiate()
        var player_count: int = 0
        var animation_count: int = 0
        var pending: Array[Node] = [root_node]
        while not pending.is_empty():
            var current_node: Node = pending.pop_back()
            if current_node is AnimationPlayer:
                player_count += 1
                var animation_player: AnimationPlayer = current_node as AnimationPlayer
                var names: PackedStringArray = animation_player.get_animation_list()
                animation_count += names.size()
                print("ASSET CHECK: ", path, " animations=", names)
            for child in current_node.get_children():
                pending.append(child as Node)
        print("ASSET CHECK: ", path, " AnimationPlayer count=", player_count, " animation count=", animation_count)
        root_node.free()
        if player_count == 0 or animation_count == 0:
            printerr("ASSET CHECK FAILED: no usable animations in ", path)
            quit(1)
            return
    quit(0)
