extends Node
var main
var f := 0
func _boom():
	push_error("test error from a deep call")
func _process(_d):
	f += 1
	if main == null:
		main = get_tree().current_scene
		return
	if f == 10:
		_boom()
		push_warning("test warning")
		var t := WorkerThreadPool.add_task(func(): push_error("error from a worker thread"))
		WorkerThreadPool.wait_for_task_completion(t)
	if f == 40:
		var C = main.console
		print("CON errors=%d warnings=%d entries=%d" % [C.errors, C.warnings, C.entries.size()])
		var rep: String = main.diag.report()
		print("CON report has console: ", rep.contains("test error from a deep call"), " has where: ", rep.contains("console_test.gd"), " thread: ", rep.contains("worker thread"))
		C.show_console(true)
	if f == 70:
		get_viewport().get_texture().get_image().save_png("/tmp/fshots/console.png")
		get_tree().quit()
