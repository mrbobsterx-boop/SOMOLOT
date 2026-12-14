extends Node
## Автотест механик боя. Запуск: godot --headless --path . -- --selftest

func run(main) -> void:
	var fails = 0
	main.start_flight()
	var f = main.current
	await get_tree().process_frame
	await get_tree().process_frame
	var p = f.player
	# 1. Враг прямо перед игроком получает урон от пулемёта
	f.spawn_t = 999.0
	f.ally_t = 999.0
	for a in f.allies:
		a.set_process(false)
		a.position.y += 2000.0
	var e = f.EnemyScript.new()
	f.add_child(e)
	e.setup(f, "drone", p.global_position + p.forward() * 120.0, 1.0)
	e.set_process(false)
	f.enemies.append(e)
	var hp0 = e.hp
	f.locked = e
	var t_end = Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < t_end:
		p.fire_gun()
		await get_tree().process_frame
	fails += _check(not is_instance_valid(e) or e.hp < hp0, "пули наносят урон и сбивают дрона")
	var kills_after_gun = f.kills
	# 2. Магазин тратится и перезаряжается
	var w = p.weapons["gun"]
	w["mag"] = 0
	await get_tree().process_frame
	fails += _check(w["reloading"], "авто-перезарядка при пустом магазине")
	w["reload_t"] = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	fails += _check(w["mag"] == int(w["cfg"]["mag"]) and not w["reloading"], "магазин заполнен после перезарядки (%d)" % w["mag"])
	# 3. Батарея тратится
	var b0 = p.battery
	for i in 10:
		await get_tree().process_frame
	fails += _check(p.battery < b0, "батарея разряжается")
	# 4. Ракета взрывается и убивает
	e = f.EnemyScript.new()
	f.add_child(e)
	e.setup(f, "fighter", p.global_position + p.forward() * 150.0 + Vector3.UP * 10.0, 1.0)
	e.set_process(false)
	e.hp = 30.0
	f.enemies.append(e)
	f.locked = e
	f.spawn_rocket(p.global_position + p.forward() * 10.0, p.forward() * 200.0, {"dmg": 60.0, "speed": 170.0, "homing": 2.0}, "player", e)
	await get_tree().create_timer(1.5).timeout
	fails += _check(f.kills > kills_after_gun and f.earned > 0, "ракета сбивает врага, монеты начислены (kills %d, earned %d)" % [f.kills, f.earned])
	# 5. Ремонт на базе
	p.hp = 10.0
	p.global_position = f.repair_center
	await get_tree().create_timer(0.5).timeout
	fails += _check(p.hp > 10.0, "ремонт в кольце базы")
	# 6. Враги появляются сами (без волн), союзники воюют
	for a in f.allies:
		a.set_process(true)
		a.position.y -= 2000.0
	f.spawn_t = 0.0
	await get_tree().create_timer(3.0).timeout
	fails += _check(f.enemies.size() > 0 and f.allies.size() > 0, "враги появляются случайно (%d), союзников %d" % [f.enemies.size(), f.allies.size()])
	# 7. Самолёт поворачивает туда, куда смотрит мышь
	p.global_position = Vector3(0, 250, 600)
	p.hp = p.max_hp
	f.cam_yaw = 1.2
	f.cam_pitch = 0.0
	await get_tree().create_timer(2.0).timeout
	var want = Basis.from_euler(Vector3(0, 1.2, 0)) * Vector3.FORWARD
	fails += _check(p.forward().angle_to(want) < 0.35, "самолёт летит за прицелом мыши (угол %.2f)" % p.forward().angle_to(want))
	# 8. Падение в воду = смерть
	p.global_position = Vector3(800, 0.5, 800)
	await get_tree().process_frame
	await get_tree().process_frame
	fails += _check(not p.alive and f.done, "столкновение с водой уничтожает самолёт")
	print("SELFTEST ", "OK" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(fails)


func _check(cond: bool, name: String) -> int:
	print(("  PASS  " if cond else "  FAIL  ") + name)
	return 0 if cond else 1
