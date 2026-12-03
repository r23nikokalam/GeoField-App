extends SceneTree

func _initialize() -> void:
    var paths := [
        "res://Assets/Characters/Mimo_Baboon.glb",
        "res://Assets/Characters/Foxy_Fox.glb",
        "res://Assets/Characters/Bobo_Bear.glb"
    ]
    for path in paths:
        var packed := load(path) as PackedScene
        if packed == null:
            printerr("ASSET CHECK: cannot load ", path)
            continue
        var root := packed.instantiate()
        var pending: Array[Node] = [root]
        var players := 0
        while not pending.is_empty():
            var node: Node = pending.pop_back() as Node
            if node is AnimationPlayer:
                players += 1
                var player := node as AnimationPlayer
                print("ASSET CHECK: ", path, " animations=", player.get_animation_list())
            for child in node.get_children():
                pending.append(child)
        print("ASSET CHECK: ", path, " AnimationPlayer count=", players)
        root.free()
    quit()
