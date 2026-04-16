extends CharacterBody3D


# --- ENUMS E COSTANTI ---
enum Foot { LEFT, RIGHT }

# --- VARIABILI EXPORT ---
@export_group("Componenti")
@export var camera_pivot: Node3D
@export var animation_tree: AnimationTree

@export_group("Parametri Movimento")
@export var rotation_speed: float = 10.0
@export var acceleration: float = 5.0


# --- GRAVITA' ----
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


# --- VARIABILI DI STATO ---
var locked_blend_pos: Vector2 = Vector2.ZERO
var is_orienting: bool = false
var last_foot_forward: Foot = Foot.LEFT
var end_turning: bool = false

# Cache del playback per performance
@onready var anim_playback: AnimationNodeStateMachinePlayback = animation_tree.get("parameters/playback")

# Variabile di supporto per memorizzare la velocità del Root Motion calcolata nel _process
var current_root_velocity: Vector3 = Vector3.ZERO

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if not animation_tree.active:
		animation_tree.active = true




func _process(delta: float) -> void:

	# --- GESTIONE ROTAZIONE ROOT MOTION ---
	var root_rot = animation_tree.get_root_motion_rotation()
	quaternion *= root_rot
	
	# --- CALCOLO VELOCITÀ ROOT MOTION ---
	var root_pos = animation_tree.get_root_motion_position()
	var current_rotation = (animation_tree.get_root_motion_rotation_accumulator().inverse() * quaternion)
	
	# Memorizziamo la velocità orizzontale
	current_root_velocity = current_rotation * root_pos / delta
		

func _physics_process(delta: float) -> void:
	# 1. Recupero Input
	var horizontal = Input.get_axis("ui_left", "ui_right")
	var vertical = Input.get_axis("ui_down", "ui_up") # Assicurati che ui_up sia negativo in Input Map se necessario
	
	var is_idle = (Vector2(horizontal, vertical).length() < 0.1)
	var move_dir = Vector2i(sign(vertical), sign(horizontal))

	# 2. Direzioni Camera e Personaggio
	var character_forward = global_transform.basis.z
	var camera_forward = -camera_pivot.global_transform.basis.z # Il "vanti" della camera

	# 1. Applichiamo la gravità se non siamo a terra
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.1 # Una piccola pressione verso il basso aiuta il grounding

	# 2. Integriamo la velocità del Root Motion mantenendo la Y attuale (gravità)
	velocity.x = current_root_velocity.x
	velocity.z = current_root_velocity.z


	# 3. Logica Orientation (BlendSpace)
	if not is_idle:
		if not is_orienting:
			_update_orientation_blend(character_forward, camera_forward, horizontal, vertical)
			is_orienting = true
		
		# Applichiamo i parametri all'AnimationTree
		animation_tree.set("parameters/WalkingLoop/blend_position", locked_blend_pos)
		animation_tree.set("parameters/conditions/idleRight", false)
		animation_tree.set("parameters/conditions/idleLeft", false)
		
		# 4. Rotazione verso la Camera (Solo se in WalkFwdLoop)
		_handle_rotation(move_dir, camera_forward, delta)
	else:
		# Reset quando fermo
		is_orienting = false
		_handle_idle_state()

	# 5. Aggiornamento condizioni finali
	animation_tree.set("parameters/conditions/startmove", not is_idle)
	animation_tree.set("parameters/conditions/WalkAfterTurn", end_turning)
	animation_tree.set("parameters/conditions/IsTurning", not end_turning)

		
	move_and_slide()

# --- FUNZIONI DI SUPPORTO ---

func _update_orientation_blend(char_fwd: Vector3, cam_fwd: Vector3, h: float, v: float) -> void:
	var angle_char = atan2(char_fwd.x, char_fwd.z)
	var angle_cam = atan2(cam_fwd.x, cam_fwd.z)
	var relative_angle = wrapf(angle_char - angle_cam, -PI, PI)
	
	# Seleziona il quadrante del BlendSpace in base all'angolo relativo alla camera
	if abs(relative_angle) < PI/4: # Fronte
		locked_blend_pos = Vector2(h, v)
	elif relative_angle >= PI/4 and relative_angle < 3*PI/4: # Destra
		locked_blend_pos = Vector2(v, -h)
	elif relative_angle <= -PI/4 and relative_angle > -3*PI/4: # Sinistra
		locked_blend_pos = Vector2(-v, h)
	else: # Dietro
		locked_blend_pos = Vector2(-h, -v)

func _handle_rotation(move_dir: Vector2i, cam_fwd: Vector3, delta: float) -> void:
	# Ruotiamo solo se siamo nello stato WalkFwdLoop o se il blend è centrato in alto
	var is_walking_fwd = anim_playback.get_current_node() == "WalkFwdLoop"
	var blend_val = animation_tree.get("parameters/WalkingLoop/blend_position")
	
	if is_walking_fwd or (blend_val.x == 0.0 and blend_val.y == 1.0):
		var target_angle = rotation.y
		var cam_base_angle = atan2(cam_fwd.x, cam_fwd.z)

		match move_dir:
			Vector2i(1, 0):   target_angle = cam_base_angle
			Vector2i(-1, 0):  target_angle = cam_base_angle + PI
			Vector2i(0, 1):   target_angle = cam_base_angle - PI/2
			Vector2i(0, -1):  target_angle = cam_base_angle + PI/2
			Vector2i(1, 1):   target_angle = cam_base_angle - PI/4
			Vector2i(1, -1):  target_angle = cam_base_angle + PI/4
			Vector2i(-1, 1):  target_angle = cam_base_angle - (3*PI/4)
			Vector2i(-1, -1): target_angle = cam_base_angle + (3*PI/4)
		
		rotation.y = lerp_angle(rotation.y, target_angle, rotation_speed * delta)

func _handle_idle_state() -> void:
	end_turning = false # Reset turn status quando fermo
	if last_foot_forward == Foot.LEFT:
		animation_tree.set("parameters/conditions/idleRight", true)
		animation_tree.set("parameters/conditions/idleLeft", false)
	else:
		animation_tree.set("parameters/conditions/idleLeft", true)
		animation_tree.set("parameters/conditions/idleRight", false)

# --- NOTIFICHE ANIMAZIONE (Call Method Track) ---

func gamba_sx_avanti() -> void:
	last_foot_forward = Foot.LEFT

func gamba_dx_avanti() -> void:
	last_foot_forward = Foot.RIGHT

func stop_turning() -> void:
	end_turning = true

func can_turn() -> void:
	end_turning = false
