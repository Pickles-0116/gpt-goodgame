extends SceneTree

var failures=0
var checks=0

func check(ok: bool, label: String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func find_label(node: Node, prefix: String) -> Label:
	if node is Label and str(node.text).begins_with(prefix):return node
	for child in node.get_children():
		var found=find_label(child,prefix)
		if found!=null:return found
	return null

func find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:return node
	for child in node.get_children():
		var found=find_scroll(child)
		if found!=null:return found
	return null

func _init() -> void: call_deferred("run")

func run() -> void:
	var g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
	g.ui.close();g.set_physics_process(false)
	g.state.day=1;g.state.phase="day";g.state.day_time=137;g.state.gold=20
	g.ui._process(0.0);await process_frame
	var top=g.ui.root.get_child(0)
	var row=top.get_child(0)
	check(row.get_combined_minimum_size().x<=1216.0,"top bar fits the 1280-wide window content")
	check(top.get_combined_minimum_size().x<=1244.0,"top panel including padding fits 1280")
	g.ui.show_build("living");await process_frame;await process_frame
	var panel=g.ui.modal.get_child(1)
	var bounds=g.ui.root.size
	check(panel.position.x+panel.size.x<=bounds.x+0.5 and panel.position.y+panel.size.y<=bounds.y+0.5,"build panel stays inside the viewport")
	check(panel.position.y>=top.position.y+top.size.y,"build panel starts below the top HUD bar")
	check(panel.get_combined_minimum_size().x<=bounds.x-188.0,"build panel min width fits modal margins")
	var note=find_label(panel,"接回居民后")
	check(note!=null and note.autowrap_mode!=TextServer.AUTOWRAP_OFF,"build note wraps instead of forcing horizontal overflow")
	var scroll=find_scroll(panel)
	check(scroll!=null and scroll.get_v_scroll_bar().visible,"build card grid exposes its vertical scrollbar")
	check(scroll!=null and scroll.position.x+scroll.size.x<=panel.position.x+panel.size.x+0.5,"build scroll viewport stays inside the panel")
	g.ui.show_build("defense");await process_frame
	panel=g.ui.modal.get_child(1)
	check(panel.position.x+panel.size.x<=bounds.x+0.5,"defense tab stays inside the viewport")
	g.ui.show_build("facilities");await process_frame
	panel=g.ui.modal.get_child(1)
	check(panel.position.x+panel.size.x<=bounds.x+0.5,"facilities tab stays inside the viewport")
	g.ui.show_intro();await process_frame
	panel=g.ui.modal.get_child(1)
	check(panel.position.x+panel.size.x<=bounds.x+0.5 and panel.position.y+panel.size.y<=bounds.y+0.5,"intro panel still stays inside the viewport")
	g.ui.show_shop("weapons");await process_frame
	panel=g.ui.modal.get_child(1)
	check(panel.position.x+panel.size.x<=bounds.x+0.5 and panel.position.y+panel.size.y<=bounds.y+0.5,"shop panel still stays inside the viewport")
	g.ui.show_pause();await process_frame
	panel=g.ui.modal.get_child(1)
	check(panel.position.x+panel.size.x<=bounds.x+0.5 and panel.position.y+panel.size.y<=bounds.y+0.5,"pause panel still stays inside the viewport")
	g.queue_free();await process_frame
	print("UI LAYOUT: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
