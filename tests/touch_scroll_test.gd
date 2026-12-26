extends SceneTree
## Chạy: godot --headless -s res://tests/touch_scroll_test.gd
## Kiểm thử vuốt cuộn cảm ứng mượt + quán tính trong các tab và thanh điều hướng.

var failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		failed += 1

func _touch(vp: Viewport, idx: int, pressed: bool, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = pressed
	ev.position = pos
	vp.push_input(ev)

func _drag(vp: Viewport, idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	vp.push_input(ev)

func _has_scroller(node: Node, total: Array) -> void:
	if node is ScrollContainer:
		total.append(node)
	for ch in node.get_children():
		_has_scroller(ch, total)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame

	# 1. Xác nhận MỌI ScrollContainer trong toàn bộ 7 màn hình đều đã gắn SmoothTouchScroller.
	var all_scrolls: Array = []
	for scr in [scene.career_screen, scene.screen, scene.training_screen, scene.weigh_screen, scene.tournament_screen, scene.chat_screen, scene.touch_settings_screen]:
		_has_scroller(scr, all_scrolls)
	var missing := 0
	for s in all_scrolls:
		if not s.has_node("_touch_scroller"):
			missing += 1
			print("     missing scroller on: ", s.get_path())
	_check(all_scrolls.size() >= 20 and missing == 0, "mọi ScrollContainer (%d) trên 7 màn hình đều có SmoothTouchScroller" % all_scrolls.size())

	# 2. Mở CareerScreen (Tổng quan) — chắc chắn tràn dọc tại 1280x720.
	scene.career_screen.open_screen(0)
	await process_frame
	await process_frame
	await process_frame
	var tab_scroll: ScrollContainer = scene.career_screen.tabs.get_child(0)
	var vbar := tab_scroll.get_v_scroll_bar()
	_check(vbar.max_value > vbar.page + 50.0, "tab Tổng quan có nội dung vượt màn hình để test cuộn (%.0f / %.0f)" % [vbar.max_value, vbar.page])

	# Card phải có mouse_filter = IGNORE để không chặn vuốt.
	var page: Control = scene.career_screen._pages[0]
	var card_panel: PanelContainer = null
	for ch in page.get_children():
		if ch is PanelContainer:
			card_panel = ch
			break
	_check(card_panel != null and card_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "MobileUI.card() đặt mouse_filter = IGNORE không chặn vuốt")

	# 3. Chạm ngắn (< 12 px) không được làm cuộn.
	tab_scroll.scroll_vertical = 0
	var start_pt := Vector2(640, 480)
	_touch(root, 0, true, start_pt)
	_drag(root, 0, start_pt + Vector2(0, -6), Vector2(0, -6))
	_touch(root, 0, false, start_pt + Vector2(0, -6))
	await process_frame
	_check(tab_scroll.scroll_vertical == 0, "chạm ngắn / rung nhẹ (< 12 px) không làm cuộn tab")

	# 4. Vuốt lên mạnh ngay giữa card -> cuộn xuống theo tay + tiếp tục trôi theo quán tính!
	_touch(root, 0, true, Vector2(640, 560))
	for i in range(1, 7):
		_drag(root, 0, Vector2(640, 560 - i * 35), Vector2(0, -35))
		await process_frame
	var after_drag := tab_scroll.scroll_vertical
	_check(after_drag > 120, "vuốt lên ngay trên thẻ cuộn xuống mượt (scroll_vertical=%d)" % after_drag)
	_touch(root, 0, false, Vector2(640, 350))
	for i in 12:
		await process_frame
	var after_inertia := tab_scroll.scroll_vertical
	_check(after_inertia > after_drag, "sau khi nhấc tay vẫn trôi tiếp theo quán tính (%d -> %d)" % [after_drag, after_inertia])

	# 5. Mở HSlider trong TouchSettingsScreen -> vuốt bắt đầu trên thanh trượt không bị cuộn dọc cướp.
	scene.career_screen.close()
	scene.touch_settings_screen.open(0)
	await process_frame
	await process_frame
	var set_scroll: ScrollContainer = scene.touch_settings_screen.tabs.get_child(0)
	var set_sc := set_scroll.get_node("_touch_scroller")
	var slider: HSlider = scene.touch_settings_screen._sliders["sensitivity"].slider
	_check(set_sc._hit_slider(set_scroll, slider.get_global_rect().get_center()), "SmoothTouchScroller nhận diện đúng HSlider để không cướp thao tác kéo thanh trượt")

	# 6. Kiểm tra thanh cuộn ngang trên NavBar có trục horizontal.
	var h_count := 0
	for s in all_scrolls:
		var sc = s.get_node("_touch_scroller")
		if sc.axis == "horizontal":
			h_count += 1
	_check(h_count >= 7, "cả 7 thanh điều hướng module đều có cuộn ngang cảm ứng (%d)" % h_count)

	await process_frame
	scene.free()
	print("Tổng lỗi: %d" % failed)
	quit(1 if failed else 0)
