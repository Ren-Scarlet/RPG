extends CharacterBody2D
## 玩家通用移动控制：据点与副本共用；阵亡后停止移动。
@export var move_speed: float = 260.0
@export var camera_bounds := Rect2(Vector2.ZERO, Vector2(1600, 1600))
@onready var _combat_actor: CombatActor = get_node_or_null("CombatActor") as CombatActor

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_configure_camera()

func _physics_process(_delta: float) -> void:
	if is_instance_valid(_combat_actor) and not _combat_actor.is_alive():
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var direction := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		direction.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		direction.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		direction.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		direction.y += 1.0
	velocity = direction.normalized() * move_speed
	move_and_slide()

func _configure_camera() -> void:
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	camera.limit_left = int(camera_bounds.position.x)
	camera.limit_top = int(camera_bounds.position.y)
	camera.limit_right = int(camera_bounds.end.x)
	camera.limit_bottom = int(camera_bounds.end.y)
