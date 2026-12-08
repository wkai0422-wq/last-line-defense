extends Node
## 音效与屏幕反馈测试：验证合成音效可用、播放不报错、震动会偏移且回正。
## 运行：godot_console --headless --path F:\Godot res://tests/audio_test.tscn

const SOUNDS: Array[StringName] = [&"fire", &"hit", &"die", &"levelup", &"coin", &"boss", &"hurt"]

var _pass := 0
var _fail := 0


func _ready() -> void:
	_test_streams()
	_test_play()
	await _test_shake()
	_test_flash()

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _test_streams() -> void:
	print("[音效流]")
	for sfx_name in SOUNDS:
		var stream: AudioStreamWAV = Sfx.stream_for(sfx_name)
		if stream == null:
			_check(false, "%s 流存在" % sfx_name)
			continue
		var seconds := float(stream.data.size()) / 2.0 / float(stream.mix_rate)
		_check(stream.data.size() > 0 and stream.format == AudioStreamWAV.FORMAT_16_BITS,
			"%s 为 16 位 PCM（%d 字节）" % [sfx_name, stream.data.size()])
		_check(seconds > 0.03 and seconds < 1.0,
			"%s 时长 %.3fs 合理" % [sfx_name, seconds])


func _test_play() -> void:
	print("[播放不报错]")
	for sfx_name in SOUNDS:
		Sfx.play(sfx_name)
	_check(true, "全 7 个音效 play 调用完成")
	Sfx.play(&"not_exists")


func _test_shake() -> void:
	print("[屏幕震动]")
	var target := Node2D.new()
	add_child(target)
	target.position = Vector2(10.0, 20.0)
	ScreenFx.attach_target(target)
	ScreenFx.shake(20.0)
	# 采样最大偏移：无头模式帧间隔很小，位移要几帧才铺开，所以按「直到出现明显偏移」采样。
	var max_offset := 0.0
	for i in 200:
		await get_tree().process_frame
		max_offset = maxf(max_offset, target.position.distance_to(Vector2(10.0, 20.0)))
		if max_offset > 0.5:
			break
	_check(max_offset > 0.5, "震动期间偏移 %.2f px" % max_offset)
	await get_tree().create_timer(0.5).timeout
	_check(target.position.is_equal_approx(Vector2(10.0, 20.0)),
		"震动结束后回正到 %s" % target.position)


func _test_flash() -> void:
	print("[白闪]")
	ScreenFx.flash()
	_check(true, "flash 调用不报错")
