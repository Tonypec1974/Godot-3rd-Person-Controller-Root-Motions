extends SpringArm3D


enum StatoCamera { LIBERA, BLOCCATA, CINEMATICA }

@export var mouse_sensitivity := 0.05
@export var target_to_follow : Node3D # Il nodo che la camera deve seguire
@export var offset := Vector3(0, 1.5, 0) # Altezza occhi regolabile dall'editor
@export var follow_speed = 3.0
@export var Camera_Version: StatoCamera = StatoCamera.LIBERA

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	# Rende lo SpringArm indipendente dal padre
	set_as_top_level(true)
	

func _physics_process(delta: float) -> void:
	if target_to_follow:
		# Usiamo global_position per seguire il target.
		# Farlo nel physics_process evita il jitter se il player usa move_and_slide
		if Camera_Version==StatoCamera.BLOCCATA:
			self.global_position = target_to_follow.global_position + offset
		if Camera_Version==StatoCamera.LIBERA:
			self.global_position = self.global_position.lerp(target_to_follow.global_position + offset, follow_speed * delta)
		if Camera_Version==StatoCamera.CINEMATICA:
			self.global_position = self.global_position.lerp(target_to_follow.global_position + offset, 1.0 - exp(-follow_speed * delta))

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		# Rotazione Orizzontale (Y)
		rotate_y(deg_to_rad(-event.relative.x * mouse_sensitivity))
		
		# Rotazione Verticale (X) con Clamp
		var change_x = -event.relative.y * mouse_sensitivity
		var target_rot_x = rotation.x + deg_to_rad(change_x)
		rotation.x = clamp(target_rot_x, deg_to_rad(-80), deg_to_rad(60))
		
		# Reset totale dell'asse Z per evitare il "Roll" della camera
		rotation.z = 0
