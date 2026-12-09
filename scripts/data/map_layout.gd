class_name MapLayout
extends Resource











const CELL_SIZE: int = 16

@export_multiline var layout: String = ""


func get_rows() -> PackedStringArray:
	var rows: = PackedStringArray()
	for line in layout.split("\n"):
		var trimmed: String = line.strip_edges()
		if not trimmed.is_empty():
			rows.append(trimmed)
	return rows
