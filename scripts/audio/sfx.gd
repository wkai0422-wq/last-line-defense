extends Node
## 程序化音效：启动时用正弦 / 方波 / 噪声合成 AudioStreamWAV，不依赖任何素材文件。
## 对外只暴露 play(name)，内部用播放器池轮流发声，避免同一帧多个音效互相打断。

const MIX_RATE := 22050

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_streams()
	for i in GameConfig.SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


func play(sound: StringName) -> void:
	var stream := stream_for(sound)
	if stream == null or _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = float(GameConfig.SFX_VOLUMES.get(sound, -12.0))
	p.play()


func stream_for(sound: StringName) -> AudioStreamWAV:
	return _streams.get(sound, null)


func _build_streams() -> void:
	# 方波下滑
	_streams[&"fire"] = _to_stream(_gen(0.06, 1, 900.0, 260.0, 0.0, 1.6, 0.0, 0.7))
	# 高频噪声短爆
	_streams[&"hit"] = _to_stream(_gen(0.05, 0, 0.0, 0.0, 1.0, 2.0, 0.0, 0.9))
	# 低频下滑
	_streams[&"die"] = _to_stream(_gen(0.12, 0, 320.0, 70.0, 0.15, 1.2, 0.5, 0.8))
	# 上行三音
	_streams[&"levelup"] = _to_stream(_seq([[523.25, 0.08], [659.25, 0.08], [783.99, 0.12]], 0.55))
	# 清脆双音
	_streams[&"coin"] = _to_stream(_seq([[1174.66, 0.05], [1760.0, 0.08]], 0.5))
	# 低频轰鸣
	_streams[&"boss"] = _to_stream(_gen(0.4, 0, 90.0, 38.0, 0.35, 0.8, 0.6, 0.9))
	# 闷响噪音
	_streams[&"hurt"] = _to_stream(_gen(0.1, 0, 140.0, 60.0, 0.85, 1.0, 0.75, 0.85))
	# 道具拾取：清脆上行三音，比金币更长更亮，让玩家知道「这不是钱」
	_streams[&"pickup"] = _to_stream(_seq([[880.0, 0.06], [1174.66, 0.06], [1567.98, 0.1]], 0.5))


## wave: 0 正弦 / 1 方波；t 为归一化时间，包络从 1 衰减到 0。
## smooth 越大噪声越闷（简单一阶低通）。
func _gen(duration: float, wave: int, f0: float, f1: float, noise_mix: float,
		decay_power: float, smooth: float, amp: float) -> PackedFloat32Array:
	var count := int(duration * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / maxf(count - 1, 1)
		phase = fmod(phase + TAU * lerpf(f0, f1, t) / MIX_RATE, TAU)
		var s: float = (1.0 if sin(phase) >= 0.0 else -1.0) if wave == 1 else sin(phase)
		if noise_mix > 0.0:
			var n := randf_range(-1.0, 1.0)
			if smooth > 0.0:
				lp = lerpf(lp, n, 1.0 - smooth)
				n = lp
			s = lerpf(s, n, noise_mix)
		var env := pow(1.0 - t, decay_power) * clampf(float(i) / 60.0, 0.0, 1.0)
		out[i] = s * env * amp
	return out


func _seq(notes: Array, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for note in notes:
		out.append_array(_gen(note[1], 0, note[0], note[0], 0.0, 1.2, 0.0, amp))
	return out


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	wav.data = data
	return wav
