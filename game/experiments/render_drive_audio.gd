# Offline mono listening probe, using the exact candidate loops, drivetrain
# and gain targets. No spatialization, cabin ambience or Godot mixer.
# godot --headless --path game --script experiments/render_drive_audio.gd -- --out=/absolute/path/preview.wav
extends SceneTree
const Sound := preload("res://experiments/drive_audio.gd")
const Feel := preload("res://experiments/drive_feel.gd")
const Powertrain := preload("res://experiments/powertrain.gd")
const HZ := 60
const DT := 1.0 / HZ
const BLOCK := Sound.RATE / HZ
const DURATION := 30

func _initialize() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if not out.ends_with(".wav"):
		push_error("Pass --out=/absolute/path/preview.wav")
		quit(1)
		return
	var model := Feel.new()
	var engine := Powertrain.new()
	var loops: Array[PackedByteArray] = []
	for i in Sound.NAMES.size(): loops.append(Sound.make_stream(i).data)
	var phases := [0.0, 0.0, 0.0, 0.0]
	var raw := PackedByteArray()
	raw.resize(DURATION * Sound.RATE * 2)
	var gain := Vector4.ZERO
	var speed := 0.0
	var peak := 0.0
	for frame in DURATION * HZ:
		var t := frame * DT
		var gravel := t >= 17.5 and t < 22.0
		var pedal := 0.0
		if t >= 2.0 and t < 12.55: pedal = 1.0
		elif t >= 12.55 and t < 17.5: pedal = .57
		elif gravel: pedal = .45
		elif t >= 22.0 and speed > 0.0: pedal = -1.0
		speed = model.step(DT, speed, pedal, 0.0, 0.0, Feel.GRAVEL if gravel else Feel.ROAD, engine).x
		var desired := Sound.target(engine.rpm, speed, engine.load, "gravel" if gravel else "road")
		var before := gain
		gain = gain.lerp(desired.gains, 1.0 - exp(-DT / Sound.MIX_TAU))
		for s in BLOCK:
			var x := 0.0
			var a := before.lerp(gain, float(s) / BLOCK)
			for i in loops.size():
				var p: float = phases[i]
				var n := int(p)
				var first := loops[i].decode_s16(n * 2)
				var second := loops[i].decode_s16(((n + 1) % Sound.FRAMES) * 2)
				x += lerpf(first, second, p - n) / 32768.0 * a[i]
				phases[i] = fposmod(p + desired.pitches[i], Sound.FRAMES)
			var sample := frame * BLOCK + s
			# Fixed +6 dB monitoring gain, and fade to silence for file end.
			x *= 2.0 * minf(1.0, float(DURATION * Sound.RATE - sample - 1) / (Sound.RATE * .25))
			peak = maxf(peak, absf(x))
			raw.encode_s16(sample * 2, int(round(clampf(x, -1.0, 1.0) * 32767.0)))
		if frame % HZ == 0:
			print("PREVIEW ", t, " s ", snappedf(speed * 3.6, .1), " km/h gear ", engine.gear, " rpm ", roundi(engine.rpm), " gravel ", gravel)
	if peak >= 1.0:
		push_error("Preview would clip, reduce monitoring gain.")
		quit(1)
		return
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = Sound.RATE
	stream.data = raw
	var err := stream.save_to_wav(out)
	print("PREVIEW peak=", peak, " result=", err)
	quit(0 if err == OK else 1)
