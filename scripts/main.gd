extends Node3D

class MobileStick extends Control:
signal changed(value: Vector2)

var value := Vector2.ZERO
var dragging := false

func _ready():
custom_minimum_size = Vector2(180, 180)
mouse_filter = Control.MOUSE_FILTER_STOP

func _draw():
var center = size * 0.5
draw_circle(center, 78.0, Color(0.1, 0.1, 0.1, 0.45))
draw_arc(center, 78.0, 0.0, TAU, 48, Color.WHITE, 3.0)
draw_circle(center + value * 48.0, 30.0, Color(0.75, 0.75, 0.85, 0.85))

func set_from_position(pos: Vector2):
var offset = pos - size * 0.5
value = (offset / 55.0).limit_length(1.0)
changed.emit(value)
queue_redraw()

func release_joystick():
dragging = false
value = Vector2.ZERO
changed.emit(value)
queue_redraw()

func _gui_input(event: InputEvent):
if event is InputEventScreenTouch:
dragging = event.pressed
if dragging:
set_from_position(event.position)
else:
release_joystick()
elif event is InputEventScreenDrag and dragging:
set_from_position(event.position)
elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
dragging = event.pressed
if dragging:
set_from_position(event.position)
else:
release_joystick()


var joystick_value := Vector2.ZERO
var health := 100.0
var stamina := 100.0
var game_speed := 0.0
var running := false
var first_person := false
var wind_power := 0.0
var game_time := 6.0
var fallen := false

var player: CharacterBody3D
var camera: Camera3D
var train: Node3D
var world_environment: WorldEnvironment

var speed_label: Label
var status_label: Label
var health_label: Label
var time_label: Label
var wind_label: Label

var train_names := ["Passenger Express", "Freight Train", "Electric Train"]
var train_index := 0


func _ready():
create_world()
create_player()
create_train()
create_ui()
set_process(true)


func create_world():
world_environment = WorldEnvironment.new()
world_environment.environment = Environment.new()
world_environment.environment.background_mode = Environment.BG_SKY
world_environment.environment.sky = Sky.new()
world_environment.environment.sky.sky_material = ProceduralSkyMaterial.new()
world_environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
world_environment.environment.ambient_light_color = Color(0.55, 0.58, 0.7)
add_child(world_environment)

var sun = DirectionalLight3D.new()
sun.rotation_degrees = Vector3(-48, -35, 0)
sun.light_energy = 1.2
add_child(sun)

make_box("Ground", Vector3(0, -0.5, 0), Vector3(120, 1, 120), Color(0.22, 0.28, 0.22))
make_box("Platform", Vector3(0, 0.1, 5), Vector3(100, 0.3, 5), Color(0.48, 0.48, 0.48))

for z in range(-50, 51, 2):
make_box("Sleeper", Vector3(0, 0.05, z), Vector3(3.5, 0.15, 0.25), Color(0.25, 0.16, 0.1))

for x in [-1.0, 1.0]:
make_box("Rail", Vector3(x, 0.2, 0), Vector3(0.15, 0.2, 110), Color(0.55, 0.58, 0.62))

create_station()


func create_station():
make_box("Station Building", Vector3(-10, 2, 8), Vector3(8, 4, 12), Color(0.65, 0.68, 0.72))
make_box("Station Roof", Vector3(-10, 4.2, 8), Vector3(9, 0.3, 13), Color(0.18, 0.2, 0.25))

for z in [-8, -2, 4, 10, 16, 22]:
make_box("Platform Lamp", Vector3(-5, 3, z), Vector3(0.15, 6, 0.15), Color(0.2, 0.2, 0.22))
make_box("Lamp Light", Vector3(-5, 6, z), Vector3(1.2, 0.2, 1.2), Color(1.0, 0.85, 0.55))

for z in [-15, -8, 0, 8, 16, 24]:
make_tree(Vector3(-18, 0, z))
make_tree(Vector3(18, 0, z))


func make_tree(pos: Vector3):
var trunk = make_box("Tree Trunk", pos + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6), Color(0.3, 0.17, 0.08))
var leaves = make_box("Tree Leaves", pos + Vector3(0, 4, 0), Vector3(3, 3, 3), Color(0.12, 0.38, 0.16))


func create_player():
player = CharacterBody3D.new()
player.name = "Player"
player.position = Vector3(4, 1, 8)
add_child(player)

var capsule = CapsuleMesh.new()
capsule.radius = 0.4
capsule.height = 1.8

var visual = MeshInstance3D.new()
visual.mesh = capsule
visual.position.y = 0.9
visual.material_override = make_material(Color(0.2, 0.45, 0.85))
player.add_child(visual)

var collision = CollisionShape3D.new()
var shape = CapsuleShape3D.new()
shape.radius = 0.4
shape.height = 1.8
collision.shape = shape
collision.position.y = 0.9
player.add_child(collision)

camera = Camera3D.new()
camera.position = Vector3(0, 2.5, 5)
camera.current = true
player.add_child(camera)
camera.look_at(player.position + Vector3(0, 1, -4))


func create_train():
train = Node3D.new()
train.name = "Train"
train.position = Vector3(0, 0, -15)
add_child(train)

make_train_part("Body", Vector3(0, 1.8, 0), Vector3(3, 3.2, 14), Color(0.7, 0.12, 0.12))
make_train_part("Roof", Vector3(0, 3.5, 0), Vector3(3.2, 0.3, 14), Color(0.18, 0.18, 0.2))
make_train_part("Front Window", Vector3(0, 2.6, 7.05), Vector3(2.4, 1.0, 0.1), Color(0.15, 0.3, 0.4))

for z in [-4, 0, 4]:
make_train_part("Window Left", Vector3(-1.51, 2.5, z), Vector3(0.1, 1.1, 2), Color(0.1, 0.3, 0.42))
make_train_part("Window Right", Vector3(1.51, 2.5, z), Vector3(0.1, 1.1, 2), Color(0.1, 0.3, 0.42))

for z in [-5, 5]:
for x in [-1.2, 1.2]:
var wheel = make_train_part("Wheel", Vector3(x, 0.55, z), Vector3(0.7, 0.7, 0.7), Color(0.08, 0.08, 0.08))
wheel.rotation_degrees.z = 90


func make_train_part(part_name: String, pos: Vector3, dimensions: Vector3, color: Color):
var mesh = MeshInstance3D.new()
mesh.name = part_name
var box = BoxMesh.new()
box.size = dimensions
mesh.mesh = box
mesh.position = pos
mesh.material_override = make_material(color)
train.add_child(mesh)
return mesh


func make_box(box_name: String, pos: Vector3, dimensions: Vector3, color: Color):
var mesh = MeshInstance3D.new()
mesh.name = box_name
var box = BoxMesh.new()
box.size = dimensions
mesh.mesh = box
mesh.position = pos
mesh.material_override = make_material(color)
add_child(mesh)
return mesh


func make_material(color: Color):
var material = StandardMaterial3D.new()
material.albedo_color = color
material.roughness = 0.8
return material


func create_ui():
var layer = CanvasLayer.new()
add_child(layer)

var root = Control.new()
root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
layer.add_child(root)

speed_label = make_label(root, "СКОРОСТЬ: 0", Vector2(20, 15))
status_label = make_label(root, "СТАТУС: ГОТОВ", Vector2(20, 50))
health_label = make_label(root, "ЗДОРОВЬЕ: 100", Vector2(20, 85))
time_label = make_label(root, "ВРЕМЯ: 06:00", Vector2(20, 120))
wind_label = make_label(root, "ВЕТЕР: 0%", Vector2(20, 155))

var stick = MobileStick.new()
stick.position = Vector2(35, 490)
root.add_child(stick)
stick.changed.connect(func(v): joystick_value = v)

make_button(root, "КАМЕРА", Vector2(1030, 30), Vector2(190, 55), toggle_camera)
make_button(root, "ПОЕЗД", Vector2(1030, 100), Vector2(190, 55), change_train)
make_button(root, "СТАРТ / СТОП", Vector2(1030, 170), Vector2(190, 55), toggle_running)
make_button(root, "ТЕЛЕФОН", Vector2(1030, 240), Vector2(190, 55), show_phone)
make_button(root, "РУКИ", Vector2(1030, 310), Vector2(190, 55), animate_hands)
make_button(root, "ВСТАТЬ", Vector2(1030, 380), Vector2(190, 55), stand_up)


func make_label(parent: Control, content: String, pos: Vector2):
var label = Label.new()
label.text = content
label.position = pos
label.add_theme_font_size_override("font_size", 23)
label.add_theme_color_override("font_color", Color.WHITE)
parent.add_child(label)
return label


func make_button(parent: Control, caption: String, pos: Vector2, dimensions: Vector2, action: Callable):
var button = Button.new()
button.text = caption
button.position = pos
button.size = dimensions
button.add_theme_font_size_override("font_size", 20)
button.pressed.connect(action)
parent.add_child(button)
return button


func toggle_camera():
first_person = not first_person
if first_person:
camera.position = Vector3(0, 1.55, 0.15)
else:
camera.position = Vector3(0, 2.5, 5)
camera.rotation = Vector3.ZERO


func change_train():
train_index = (train_index + 1) % train_names.size()
status_label.text = "ПОЕЗД: " + train_names[train_index]


func toggle_running():
running = not running
status_label.text = "СТАТУС: " + ("ДВИЖЕНИЕ" if running else "ОСТАНОВКА")


func show_phone():
status_label.text = "ТЕЛЕФОН: TRAIN LIFE MOBILE"


func animate_hands():
status_label.text = "АНИМАЦИЯ РУК"


func stand_up():
fallen = false
player.position.y = 1
health = minf(100.0, health + 5.0)
status_label.text = "СТАТУС: ГОТОВ"


func _process(delta):
game_time += delta / 60.0
if game_time >= 24.0:
game_time = 0.0

if running:
game_speed = minf(game_speed + delta * 8.0, 120.0)
else:
game_speed = maxf(game_speed - delta * 15.0, 0.0)

wind_power = clampf(game_speed / 120.0 * 100.0, 0.0, 100.0)

if not fallen:
update_player(delta)

update_environment()
update_labels()


func update_player(delta):
var direction = Vector3(joystick_value.x, 0, joystick_value.y)
var speed = 5.0 if stamina > 0 else 2.0

player.velocity.x = direction.x * speed
player.velocity.z = direction.z * speed

if not player.is_on_floor():
player.velocity.y -= 18.0 * delta
else:
player.velocity.y = 0.0

player.move_and_slide()

if direction.length() > 0.1:
player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), delta * 8.0)

stamina = maxf(0.0, stamina - direction.length() * delta * 5.0)
if direction.length() < 0.1:
stamina = minf(100.0, stamina + delta * 8.0)


func update_environment():
var energy = 0.3 + 0.9 * (sin((game_time - 6.0) / 24.0 * TAU) + 1.0) / 2.0
if world_environment.environment:
world_environment.environment.ambient_light_color = Color(energy * 0.6, energy * 0.65, energy * 0.8)


func update_labels():
speed_label.text = "СКОРОСТЬ: " + str(roundi(game_speed)) + " км/ч"
health_label.text = "ЗДОРОВЬЕ: " + str(roundi(health)) + " | ВЫНОСЛИВОСТЬ: " + str(roundi(stamina))
time_label.text = "ВРЕМЯ: " + "%02d:%02d" % [int(game_time), int(fmod(game_time * 60.0, 60.0))]
wind_label.text = "ВЕТЕР: " + str(roundi(wind_power)) + "%"
