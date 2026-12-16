extends Node
# Builds res://world/terrain.bin: every island chunk's heights and colours at
# full detail, so phones load them instead of computing noise.
# Run before every export:  godot --headless --path . -- --tscript=bake_world
var main
var f := 0
func _process(_d: float) -> void:
	f += 1
	if f != 3:
		return
	var T = main.terrain
	var t0 := Time.get_ticks_msec()
	var lim := int(ceil((T.HALF + 600.0) / T.CHUNK))
	var keys: Array = []
	for kz in range(-lim - 1, lim + 1):
		for kx in range(-lim - 1, lim + 1):
			var k := Vector2i(kx, kz)
			if absf((k.x + 0.5) * T.CHUNK) > T.HALF + 600 or absf((k.y + 0.5) * T.CHUNK) > T.HALF + 600:
				continue
			keys.append(k)
	var blobs: Array = []
	var index := PackedByteArray()
	var off := 0
	var raw_total := 0
	for k in keys:
		var raw: PackedByteArray = T.bake_chunk_bytes(k)
		var comp := raw.compress(FileAccess.COMPRESSION_ZSTD)
		var e := PackedByteArray()
		e.resize(16)
		e.encode_s16(0, k.x)
		e.encode_s16(2, k.y)
		e.encode_u32(4, off)
		e.encode_u32(8, comp.size())
		e.encode_u32(12, raw.size())
		index.append_array(e)
		blobs.append(comp)
		off += comp.size()
		raw_total += raw.size()
	var fp: PackedFloat32Array = T.bake_fingerprint()
	var head := PackedByteArray()
	head.append_array("WMT1".to_ascii_buffer())
	var tmp := PackedByteArray()
	tmp.resize(8 + fp.size() * 4)
	tmp.encode_u32(0, fp.size())
	tmp.encode_u32(4, keys.size())
	for q in fp.size():
		tmp.encode_float(8 + q * 4, fp[q])
	head.append_array(tmp)
	var data_start := head.size() + index.size()
	# Offsets are relative to the data block: fix them up to absolute.
	for q in keys.size():
		index.encode_u32(q * 16 + 4, index.decode_u32(q * 16 + 4) + data_start)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world"))
	var fa := FileAccess.open("res://world/terrain.bin", FileAccess.WRITE)
	fa.store_buffer(head)
	fa.store_buffer(index)
	for b in blobs:
		fa.store_buffer(b)
	fa.close()
	print("BAKED chunks=%d raw_mb=%.1f file_mb=%.1f in %.1f s" % [keys.size(), raw_total / 1048576.0, (data_start + off) / 1048576.0, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()
