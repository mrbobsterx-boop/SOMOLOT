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
		p.fire_guns()
		await get_tree().process_frame
	fails += _check(not is_instance_valid(e) or e.hp < hp0, "пули наносят урон и сбивают дрона")
	var kills_after_gun = f.kills
	# 2. Магазин тратится и перезаряжается
	var w = p.weapons[0]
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
	# 8. Летающая лодка не разбивается о воду
	p.stats["water"] = true
	p.global_position = Vector3(600, 2.5, 600)
	p.global_basis = Basis.looking_at(Vector3(0, -0.1, -1).normalized(), Vector3.UP)
	f.cam_pitch = -0.2
	await get_tree().create_timer(0.5).timeout
	fails += _check(p.alive and p.global_position.y >= 2.9, "летающая лодка скользит по воде")
	p.stats["water"] = false
	f.cam_pitch = 0.0
	# 9. Падение в воду = смерть
	p.global_position = Vector3(800, 0.5, 800)
	await get_tree().process_frame
	await get_tree().process_frame
	fails += _check(not p.alive and f.done, "столкновение с водой уничтожает самолёт")
	# 10. Сборка по точкам крепления
	Save.data["inv"] = {"fus_scout": 1, "w_straight": 1, "p_2": 1, "b_s": 1, "g_mg": 2, "r_pod": 1, "t_turret": 1, "sec": 2}
	Save.data["build"] = {"fuselage": "fus_scout", "length": 2, "wings": "w_straight", "wing_pos": "back", "engine": "p_2", "battery": "b_s",
		"mounts": {"nose": "g_mg", "wing_l": "g_mg", "wing_r": "r_pod", "top": "t_turret"}}
	var st = Save.compute_stats()
	var model = PlaneBuilder.build(Save.data["build"])
	var info = model.get_meta("info")
	fails += _check(st["weapons"].size() == 4 and info["guns"].size() == 2 and info["rockets"].has("wing_r") and info["turrets"].has("top"),
		"оружие стоит в выбранных точках (%d шт)" % st["weapons"].size())
	fails += _check(st["hp"] > 80 * 1.5, "секции корпуса добавляют прочность (%d)" % st["hp"])
	fails += _check(Save.free_count("g_mg") == 0 and Save.free_count("t_turret") == 0, "нельзя поставить больше, чем куплено")
	model.free()
	# 11. Перенос старого сохранения
	var old = {"coins": 100, "owned": {"fus_scout": true, "p_3": true, "r_pod": true, "t_dorsal": true},
		"build": {"fuselage": "fus_scout", "wings": "w_straight", "prop": "p_3", "battery": "b_s", "gun": "g_mg", "rockets": "r_pod", "turret": "t_dorsal"}}
	var mig = Save._migrate(old)
	fails += _check(mig["build"]["engine"] == "p_3" and mig["build"]["mounts"].get("wing_r") == "r_pod" and mig["build"]["mounts"].get("top") == "t_heavy" and mig["inv"]["r_pod"] == 2,
		"старое сохранение переносится")
	# 12. Ангар: верстак, магазин, разговор
	Engine.time_scale = 1.0
	main.show_hangar()
	var h = main.current
	await get_tree().process_frame
	h.open_builder()
	await get_tree().process_frame
	fails += _check(h.builder.visible and h.orbit_cam.current, "верстак открывается")
	h.close_panel()
	Save.data["coins"] = 5000
	h.open_shop()
	await get_tree().process_frame
	var before = Save.count("g_twin")
	h.shop._buy({"id": "g_twin", "cat": "weapon", "name": "Спаренный пулемёт", "price": 600, "item": GameData.find_item("g_twin")})
	fails += _check(Save.count("g_twin") == before + 1 and Save.coins() == 4400, "покупка в КрутоМаркете")
	h.close_panel()
	h.talk_to(h.npcs[0])
	await get_tree().create_timer(0.3).timeout
	fails += _check(h.dialog.visible and h.mode == "dialog", "разговор с NPC")
	h.dialog.close()
	h._enter_room()
	await get_tree().create_timer(1.2).timeout
	fails += _check(h.walker.global_position.x > 900.0, "вход в картину к Жене")
	# 13. Подбитый самолёт падает, крутится и взрывается у воды
	main.start_flight()
	var f2 = main.current
	await get_tree().process_frame
	var p2 = f2.player
	p2.take_damage(99999.0)
	await get_tree().process_frame
	fails += _check(p2.falling and not p2.alive and not f2.done, "подбитый самолёт падает (а не взрывается сразу)")
	p2.global_position.y = 8.0
	await get_tree().create_timer(1.0).timeout
	fails += _check(not p2.falling and f2.done, "при ударе о воду — взрыв и конец вылета")
	Save.reset()
	print("SELFTEST ", "OK" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(fails)


func _check(cond: bool, name: String) -> int:
	print(("  PASS  " if cond else "  FAIL  ") + name)
	return 0 if cond else 1
