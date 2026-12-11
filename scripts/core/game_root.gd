extends Node
## 游戏主场景入口：负责启动首个界面，不承载具体 UI 逻辑。

const START_MENU_SCENE: PackedScene = preload("res://scenes/ui/StartMenu.tscn")


func _ready() -> void:
	print("幻想狩猎 RPG：主场景启动成功")
	var start_menu := START_MENU_SCENE.instantiate()
	add_child(start_menu)
