extends SceneTree

var failures: Array[String] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func _init() -> void:
	var script = load("res://scripts/game_state.gd")
	if script == null:
		printerr("FAIL: game_state.gd 尚未实现，无法满足购买/转职/探索规则")
		quit(1)
		return
	var s = script.new()
	check(s.gold == 500 and s.residents.size() == 0, "新档固定500金币且无居民")
	var before = s.gold
	check(not s.buy("rifle").is_empty() and s.gold == before, "余额不足不能扣款")
	check(not s.buy("grenade").is_empty() and s.gold == before, "探索手雷不能购买")
	check(not s.train("rifleman").is_empty(), "无人时不能训练")
	s.add_resident("林舟")
	s.add_resident("许安")
	check(s.train("rifleman").is_empty(), "有平民有钱可训练")
	check(s.gold == 200 and s.residents.size() == 2, "训练扣300且总人口不变")
	check(not s.train("rifleman").is_empty(), "余额不足不可再次训练")
	s.advance_training(11.0)
	check(s.count_role("rifleman") == 1 and s.count_role("civilian") == 1, "同一居民变为步枪手")
	s.reward_kill(42, 15)
	s.reward_kill(42, 15)
	check(s.gold == 215, "同一敌人只发一次金币")
	s.bag = {"food": 12, "water": 12, "wood": 20, "metal": 10}
	check(s.bag_slots() == 8, "资源堆叠占8格")
	check(not s.loot("wood", 10), "满包不能加新格")
	check(s.stock.food == 6, "未入库资源不计仓库")
	s.deposit()
	check(s.stock.food == 18 and s.bag.is_empty(), "一键入库")
	s.dawn()
	check(s.stock.food == 15 and s.stock.water == 15, "所有职业和主角都扣食水")
	var snapshot = s.snapshot()
	var restored = script.new()
	restored.restore(snapshot)
	check(restored.gold == s.gold and restored.residents == s.residents, "恢复金币与居民职业")
	restored.reward_kill(42, 15)
	check(restored.gold == s.gold, "恢复后不会重复奖励")
	if failures.is_empty():
		print("PASS: 规则测试全部通过（购买、转职、奖励、背包、日耗与恢复）")
	quit(0 if failures.is_empty() else 1)
