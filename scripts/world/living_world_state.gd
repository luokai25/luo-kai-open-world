extends Node
## Persistent-feeling world clock and weather driver for Spirit Valley.
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const WEATHER := [
	["clear", "clear", "mist", "rain"],
	["clear", "rain", "storm", "mist"],
	["clear", "wind", "mist", "rain"],
	["clear", "snow", "wind", "mist"]
]
@export var minutes_per_second := 5.0
var time_minutes := 390.0
var day_count := 1
var season := 0
var weather := "clear"
var weather_timer := 45.0
var spiritual_pressure := 0.22
var settlement_activity := 0.7
var world_threat := 0.12
var sun: DirectionalLight3D
var environment: Environment
var environment_refresh := 0.0


func bind(light: DirectionalLight3D, env: Environment) -> void:
	sun = light
	environment = env


func _process(delta: float) -> void:
	time_minutes += delta * minutes_per_second
	if time_minutes >= 1440.0:
		time_minutes -= 1440.0
		day_count += 1
		if day_count % 7 == 0:
			season = (season + 1) % 4
	weather_timer -= delta
	if weather_timer <= 0.0:
		_roll_weather()
	environment_refresh -= delta
	if environment_refresh > 0.0:
		return
	environment_refresh = 0.12
	var hour = time_minutes / 60.0
	var daylight = clampf((sin((hour - 6.0) / 24.0 * TAU) + 0.18) * 0.75, 0.06, 1.0)
	var golden_hour = clampf(1.0 - absf(hour - 7.2) / 2.8, 0.0, 1.0)
	golden_hour = maxf(golden_hour, clampf(1.0 - absf(hour - 17.6) / 3.0, 0.0, 1.0))
	if sun:
		sun.light_energy = daylight * 1.35
		sun.rotation_degrees = Vector3(-((hour - 6.0) / 12.0) * 180.0, -28.0, 0.0)
		sun.light_color = Color(1.0, 0.72, 0.48).lerp(Color(1.0, 0.91, 0.78), 1.0 - golden_hour)
	if environment:
		environment.ambient_light_energy = 0.18 + daylight * 0.55
		environment.ambient_light_color = Color(0.39, 0.46, 0.54).lerp(
			Color(0.66, 0.69, 0.70), daylight
		)
		environment.fog_density = (
			0.009 if weather == "mist" else (0.006 if weather == "rain" else 0.0035)
		)
		environment.fog_light_color = (
			Color(0.43, 0.49, 0.54) if weather in ["mist", "rain"] else Color(0.60, 0.66, 0.70)
		)
	if hour >= 20.0 or hour < 5.0:
		settlement_activity = maxf(0.12, settlement_activity - delta * 0.008)
		world_threat = minf(1.0, world_threat + delta * 0.004)
	else:
		settlement_activity = minf(1.0, settlement_activity + delta * 0.008)
		world_threat = maxf(0.05, world_threat - delta * 0.003)
	var pressure_delta = delta * 0.006 if weather in ["mist", "storm", "snow"] else -delta * 0.003
	spiritual_pressure = clampf(spiritual_pressure + pressure_delta, 0.1, 1.0)


func _roll_weather() -> void:
	var options: Array = WEATHER[season]
	weather = options[randi_range(0, options.size() - 1)]
	weather_timer = randf_range(35.0, 85.0)


func get_status_text() -> String:
	var hour = int(time_minutes) / 60
	var minute = int(time_minutes) % 60
	return (
		"%s  %02d:%02d  %s  •  Day %d"
		% [SEASONS[season], hour, minute, weather.capitalize(), day_count]
	)
