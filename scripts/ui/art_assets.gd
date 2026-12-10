class_name ArtAssets
extends RefCounted
## 集中加载与缓存游戏美术贴图资源（背景、角色头像、战斗单位贴图）。
## 缺失时返回 null，调用方自动回退到程序化 _draw() 绘制，保证无头测试与编辑器兼容。

static var _cache: Dictionary = {}
static var _num_font: Font = null
static var _num_font_init: bool = false


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path] as Texture2D
	var loaded: Texture2D = null
	if ResourceLoader.exists(path):
		loaded = load(path) as Texture2D
	_cache[path] = loaded
	return loaded


static func arena_bg() -> Texture2D:
	return tex("res://assets/backgrounds/arena_bg.png")


static func menu_bg() -> Texture2D:
	return tex("res://assets/backgrounds/menu_bg.png")


static func player_turret() -> Texture2D:
	return tex("res://assets/sprites/player_turret.png")


static func player_turret_for(character_id: StringName, tier: int = 1) -> Texture2D:
	var cid := String(character_id)
	if cid != "":
		if tier >= 2:
			var t2 := tex("res://assets/sprites/turret_%s_t2.png" % cid)
			if t2 != null:
				return t2
		var t1 := tex("res://assets/sprites/turret_%s_t1.png" % cid)
		if t1 != null:
			return t1
	return player_turret()


static func summon_sprite(skill_id: StringName) -> Texture2D:
	var sid := String(skill_id)
	if sid != "":
		var s := tex("res://assets/sprites/%s.png" % sid)
		if s != null:
			return s
	return null


static func vfx_magic_circle() -> Texture2D:
	return tex("res://assets/vfx/vfx_magic_circle.png")


static func vfx_explosion() -> Texture2D:
	return tex("res://assets/vfx/vfx_explosion.png")


static func vfx_slash_wave() -> Texture2D:
	return tex("res://assets/vfx/vfx_slash_wave.png")


static func vfx_proj_bolt() -> Texture2D:
	return tex("res://assets/vfx/vfx_proj_bolt.png")


static func vfx_proj_orb() -> Texture2D:
	return tex("res://assets/vfx/vfx_proj_orb.png")


static func pickup_relic() -> Texture2D:
	return tex("res://assets/sprites/pickup_relic.png")


static func enemy_sprite(archetype: int, is_boss: bool = false) -> Texture2D:
	if is_boss:
		return tex("res://assets/sprites/enemy_boss.png")
	match archetype:
		EnemyKindDef.Archetype.RUNNER:
			return tex("res://assets/sprites/enemy_runner.png")
		EnemyKindDef.Archetype.BRUTE:
			return tex("res://assets/sprites/enemy_brute.png")
		EnemyKindDef.Archetype.SHOOTER:
			return tex("res://assets/sprites/enemy_shooter.png")
		EnemyKindDef.Archetype.SPLITTER:
			return tex("res://assets/sprites/enemy_splitter.png")
		_:
			return tex("res://assets/sprites/enemy_grunt.png")


static func character_portrait(character_id: StringName) -> Texture2D:
	match character_id:
		&"blade":
			return tex("res://assets/portraits/portrait_blade.png")
		&"arcanist":
			return tex("res://assets/portraits/portrait_arcanist.png")
		&"guardian":
			return tex("res://assets/portraits/portrait_guardian.png")
	return null


static func ui_crest() -> Texture2D:
	return tex("res://assets/ui/ui_crest.png")


static func icon_gold() -> Texture2D:
	return tex("res://assets/ui/icon_gold.png")


static func icon_heart() -> Texture2D:
	return tex("res://assets/ui/icon_heart.png")


static func icon_crystal() -> Texture2D:
	return tex("res://assets/ui/icon_crystal.png")


## 返回窄体战术数字字体（Rockboxcond12 + 中文字体回退），用于时间/伤害/金币/连击等数值。
static func hud_font() -> Font:
	if _num_font_init:
		return _num_font
	_num_font_init = true
	var path := "res://resources/fonts/Rockboxcond12.ttf"
	if not ResourceLoader.exists(path):
		return null
	var base := load(path) as FontFile
	if base == null:
		return null
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "SimHei", "sans-serif"])
	var fv := FontVariation.new()
	fv.base_font = base
	base.fallbacks = [sys]
	_num_font = fv
	return _num_font
