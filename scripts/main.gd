extends Node3D

class TrainLifeJoystick extends Control:
    signal changed(value: Vector2)

    var value := Vector2.ZERO
    var dragging := false

    func _ready():
        custom_minimum_size = Vector2(180, 180)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _draw():
        var center = size * 0.5
        draw_circle(center, 78.0, Color(0.1, 0.1, 0.1, 0.45))
        draw_arc(center, 78.0, 0.0, TAU, 48, Color(1, 1, 1, 0.7), 3.0)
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
        elif event is InputEventMouseMotion and dragging:
            set_from_position(event.position)

var speed := 0.0
var running := true
var first_person := false
var train_index := 0

var trains := ["Электричка", "Локомотив", "Грузовой поезд", "Двухэтажный поезд", "Стриж"]
var colors := [
    Color(0.1, 0.5, 0.9),
    Color(0.8, 0.2, 0.1),
    Color(0.2, 0.2, 0.2),
    Color(0.8, 0.8, 0.8),
    Color(0.1, 0.1, 0.6)
]

var train: Node3D
var camera: Camera3D
var speed_label: Label
var status: Label
var train_label: Label

var health := 100
var bones := 100
var stamina := 100
var game_minutes := 6.0 * 60.0
var day_length_seconds := 600.0
var time_label: Label
var sun: DirectionalLight3D
var environment: Environment

var player: CharacterBody3D
var joystick_vector := Vector2.ZERO
var wind_label: Label
var stumble_timer := 0.0
var wind_event_300 := false
var wind_event_400 := false

func _ready():
    create_world()
    create_train()
    create_player()
    create_ui()
    update_camera()

func create_world():
    var world = WorldEnvironment.new()
    var env = Environment.new()
    environment = env
    environment.background_mode = Environment.BG_COLOR
    world.environment = env
    add_child(world)

    var light = DirectionalLight3D.new()
    sun = light
    light.rotation_degrees = Vector3(-45, 30, 0)
    add_child(light)

    var ground = MeshInstance3D.new()
    var ground_mesh = BoxMesh.new()
    ground_mesh.size = Vector3(30, 0.5, 400)
    ground.mesh = ground_mesh
    ground.position = Vector3(0, -1, -100)
    var ground_mat = StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.15, 0.35, 0.15)
    ground.material_override = ground_mat
    add_child(ground)

    for x in [-1.0, 1.0]:
        var rail = MeshInstance3D.new()
        var rail_mesh = BoxMesh.new()
        rail_mesh.size = Vector3(0.15, 0.15, 400)
        rail.mesh = rail_mesh
        rail.position = Vector3(x, -0.45, -100)
        add_child(rail)

    create_station()

func create_train():
    train = Node3D.new()
    add_child(train)

    var body = MeshInstance3D.new()
    body.name = "Body"
    var mesh = BoxMesh.new()
    mesh.size = Vector3(3.5, 3.5, 18)
    body.mesh = mesh

    var material = StandardMaterial3D.new()
    material.albedo_color = colors[train_index]
    body.material_override = material
    body.position.y = 1.5
    train.add_child(body)

func create_player():
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(5, 0, -90)

    var collision = CollisionShape3D.new()
    var capsule = CapsuleShape3D.new()
    capsule.radius = 0.35
    capsule.height = 1.8
    collision.shape = capsule
    collision.position.y = 0.9
    player.add_child(collision)

    var visual = MeshInstance3D.new()
    var capsule_mesh = CapsuleMesh.new()
    capsule_mesh.radius = 0.35
    capsule_mesh.height = 1.8
    visual.mesh = capsule_mesh
    visual.position.y = 0.9

    var player_material = StandardMaterial3D.new()
    player_material.albedo_color = Color(0.2, 0.55, 0.9)
    visual.material_override = player_material
    player.add_child(visual)

    add_child(player)

    camera = Camera3D.new()
    player.add_child(camera)


func create_ui():
    var layer = CanvasLayer.new()
    add_child(layer)

    speed_label = Label.new()
    speed_label.position = Vector2(25, 20)
    speed_label.add_theme_font_size_override("font_size", 28)
    layer.add_child(speed_label)

    status = Label.new()
    status.position = Vector2(25, 60)
    status.add_theme_font_size_override("font_size", 20)
    layer.add_child(status)

    train_label = Label.new()
    train_label.position = Vector2(25, 100)
    train_label.add_theme_font_size_override("font_size", 20)
    layer.add_child(train_label)
    time_label = Label.new()
    time_label.position = Vector2(25, 140)
    time_label.add_theme_font_size_override("font_size", 22)
    layer.add_child(time_label)

    wind_label = Label.new()
    wind_label.position = Vector2(25, 180)
    wind_label.add_theme_font_size_override("font_size", 22)
    layer.add_child(wind_label)

    var joystick = TrainLifeJoystick.new()
    joystick.position = Vector2(25, 500)
    joystick.changed.connect(_on_joystick_changed)
    layer.add_child(joystick)

    var warning = Label.new()
    warning.text = "ВНИМАНИЕ: катание снаружи поездов опасно для жизни"
    warning.position = Vector2(25, 215)
    warning.add_theme_color_override("font_color", Color(1, 0.3, 0.2))
    layer.add_child(warning)

    add_button(layer, "Камера", toggle_camera, Vector2(230, 190))
    add_button(layer, "Поезд", next_train, Vector2(230, 245))
    add_button(layer, "Пуск / Стоп", toggle_train, Vector2(230, 300))
    add_button(layer, "Телефон", show_phone, Vector2(230, 355))
    add_button(layer, "Рюкзак", show_backpack, Vector2(230, 410))
    add_button(layer, "Настройки", show_settings, Vector2(230, 465))

func add_button(parent, caption, action, pos):
    var button = Button.new()
    button.text = caption
    button.position = pos
    button.custom_minimum_size = Vector2(180, 45)
    button.pressed.connect(action)
    parent.add_child(button)

func update_camera():
    if first_person:
        camera.position = Vector3(0, 1.6, 0)
    else:
        camera.position = Vector3(0, 4, 8)
    camera.look_at(player.global_position + Vector3(0, 1, -5))


func _on_joystick_changed(value: Vector2):
    joystick_vector = value


func update_wind():
    if speed < 100:
        wind_label.text = "Ветер: почти нет"
    elif speed < 200:
        wind_label.text = "Ветер: лёгкий"
    elif speed < 300:
        wind_label.text = "Ветер: сильный"
    elif speed < 400:
        wind_label.text = "Ветер: штормовой!"
    else:
        wind_label.text = "Ветер: ЭКСТРЕМАЛЬНЫЙ!"


func check_wind_events(previous_speed: float):
    if previous_speed < 300 and speed >= 300 and not wind_event_300:
        wind_event_300 = true
        if randf() < 0.25:
            stumble_timer = 2.0

    if previous_speed < 400 and speed >= 400 and not wind_event_400:
        wind_event_400 = true
        if randf() < 0.5:
            stumble_timer = 3.0

func toggle_camera():
    first_person = not first_person
    update_camera()

func next_train():
    train_index = (train_index + 1) % trains.size()
    var material = StandardMaterial3D.new()
    material.albedo_color = colors[train_index]
    train.get_node("Body").material_override = material

func toggle_train():
    running = not running

func show_phone():
    print("Телефон: скорость ", int(speed), " км/ч")

func show_backpack():
    print("Рюкзак: инвентарь")

func show_settings():
    print("Настройки TRAIN LIFE MOBILE")

func _process(delta):
    var previous_speed = speed

    if running:
        speed = min(speed + delta * 5, 450)
    else:
        speed = max(speed - delta * 10, 0)

    check_wind_events(previous_speed)
    update_wind()

    if stumble_timer > 0:
        stumble_timer = max(stumble_timer - delta, 0)
        player.velocity = Vector3.ZERO
    else:
        player.velocity = Vector3(joystick_vector.x, 0, joystick_vector.y) * 4.0

    player.move_and_slide()

    update_day_night(delta)
    speed_label.text = "Скорость: %d км/ч" % int(speed)
    status.text = "Здоровье: %d | Кости: %d | Выносливость: %d" % [health, bones, stamina]

    if stumble_timer > 0:
        status.text += " | Потеря равновесия!"

    train_label.text = "Поезд: " + trains[train_index]

func update_day_night(delta):
    game_minutes = fmod(game_minutes + delta * 1440.0 / day_length_seconds, 1440.0)

    var hour = game_minutes / 60.0
    var daylight = clamp(sin(game_minutes / 1440.0 * TAU - PI / 2.0), 0.0, 1.0)

    environment.background_color = Color(0.015, 0.02, 0.08).lerp(
        Color(0.45, 0.7, 0.95), daylight
    )

    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.18, 0.2, 0.38).lerp(
        Color(1.0, 0.92, 0.78), daylight
    )
    environment.ambient_light_energy = 0.25 + daylight * 0.75

    sun.light_energy = daylight * 1.2
    sun.light_color = Color(0.55, 0.62, 1.0).lerp(
        Color(1.0, 0.9, 0.72), daylight
    )
    sun.rotation_degrees.x = hour * 15.0 - 90.0

    var total_minutes = int(game_minutes)
    var hours = int(total_minutes / 60)
    var minutes = total_minutes % 60

    time_label.text = "Время: %02d:%02d" % [hours, minutes]

func create_station():
    # Щебень под железнодорожными путями
    create_box(Vector3(0, -0.72, -100), Vector3(4.5, 0.15, 400), Color(0.28, 0.27, 0.25))

    # Шпалы
    for i in range(160):
        var z = -298.0 + i * 2.5
        create_box(Vector3(0, -0.55, z), Vector3(3.4, 0.18, 0.38), Color(0.25, 0.13, 0.07))

    # Платформа
    create_box(Vector3(4.5, -0.35, -100), Vector3(5.0, 0.7, 90), Color(0.42, 0.43, 0.45))

    # Край платформы
    create_box(Vector3(2.0, 0.02, -100), Vector3(0.18, 0.08, 90), Color(0.95, 0.75, 0.15))

    # Скамейки
    for z in [-65.0, -100.0, -135.0]:
        create_box(Vector3(5.0, 0.55, z), Vector3(2.0, 0.12, 0.7), Color(0.35, 0.19, 0.09))
        create_box(Vector3(5.0, 0.25, z), Vector3(0.12, 0.55, 0.55), Color(0.2, 0.2, 0.2))

    # Деревья и кусты по сторонам
    for i in range(14):
        var z = -270.0 + i * 25.0
        create_tree(-10.0, z)
        create_tree(10.0, z)
        create_bush(-7.0, z + 8.0)
        create_bush(8.0, z + 12.0)

    # Фонари платформы
    for z in [-60.0, -85.0, -110.0, -135.0]:
        create_lamp(6.5, z)


func create_box(pos: Vector3, box_size: Vector3, color: Color):
    var obj = MeshInstance3D.new()
    var mesh = BoxMesh.new()
    mesh.size = box_size
    obj.mesh = mesh
    obj.position = pos

    var mat = StandardMaterial3D.new()
    mat.albedo_color = color
    obj.material_override = mat
    add_child(obj)


func create_tree(x: float, z: float):
    var trunk = MeshInstance3D.new()
    var trunk_mesh = CylinderMesh.new()
    trunk_mesh.top_radius = 0.18
    trunk_mesh.bottom_radius = 0.28
    trunk_mesh.height = 3.0
    trunk.mesh = trunk_mesh
    trunk.position = Vector3(x, 0.5, z)

    var trunk_mat = StandardMaterial3D.new()
    trunk_mat.albedo_color = Color(0.3, 0.16, 0.08)
    trunk.material_override = trunk_mat
    add_child(trunk)

    var leaves = MeshInstance3D.new()
    var leaves_mesh = SphereMesh.new()
    leaves_mesh.radius = 1.5
    leaves_mesh.height = 3.0
    leaves.mesh = leaves_mesh
    leaves.position = Vector3(x, 2.7, z)

    var leaves_mat = StandardMaterial3D.new()
    leaves_mat.albedo_color = Color(0.08, 0.35, 0.12)
    leaves.material_override = leaves_mat
    add_child(leaves)


func create_bush(x: float, z: float):
    var bush = MeshInstance3D.new()
    var mesh = SphereMesh.new()
    mesh.radius = 0.8
    mesh.height = 1.0
    bush.mesh = mesh
    bush.position = Vector3(x, -0.1, z)

    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.12, 0.3, 0.08)
    bush.material_override = mat
    add_child(bush)


func create_lamp(x: float, z: float):
    var pole = MeshInstance3D.new()
    var pole_mesh = CylinderMesh.new()
    pole_mesh.top_radius = 0.07
    pole_mesh.bottom_radius = 0.1
    pole_mesh.height = 5.0
    pole.mesh = pole_mesh
    pole.position = Vector3(x, 2.5, z)

    var pole_mat = StandardMaterial3D.new()
    pole_mat.albedo_color = Color(0.18, 0.18, 0.2)
    pole.material_override = pole_mat
    add_child(pole)

    var lamp = OmniLight3D.new()
    lamp.position = Vector3(x, 5.0, z)
    lamp.light_color = Color(1.0, 0.82, 0.55)
    lamp.light_energy = 1.5
    lamp.omni_range = 12.0
    add_child(lamp)
