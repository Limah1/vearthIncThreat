@tool
class_name GridPrototypeConfig
extends Resource

## Logical board settings for the isolated grid-combat prototype.
@export_range(2, 64, 1) var columns: int = 10
@export_range(2, 64, 1) var rows: int = 6
@export_range(20.0, 200.0, 1.0) var cell_size: float = 100.0
@export var world_origin: Vector2 = Vector2.ZERO
@export var blocked_cells: Array[Vector2i] = []

func is_cell_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows

func is_cell_blocked(cell: Vector2i) -> bool:
	return blocked_cells.has(cell)

func expanded(bonus: float) -> GridPrototypeConfig:
	# Never resize the shared resource when entering or restarting a mission.
	var result := duplicate() as GridPrototypeConfig
	result.columns = roundi(columns * (1.0 + bonus))
	result.rows = roundi(rows * (1.0 + bonus))
	result.cell_size = cell_size * columns * (1.0 + bonus) / result.columns
	result.blocked_cells = []
	var center := Vector2i(columns >> 1, rows >> 1)
	for cell in blocked_cells:
		if cell == center and columns % 2 == 1 and rows % 2 == 1:
			# On an even board the planet straddles the four central cells.
			for x in range((result.columns - 1) >> 1, (result.columns >> 1) + 1):
				for y in range((result.rows - 1) >> 1, (result.rows >> 1) + 1):
					result.blocked_cells.append(Vector2i(x, y))
		else:
			result.blocked_cells.append(result.remap_cell(cell, Vector2i(columns, rows)))
	return result

func remap_cell(cell: Vector2i, old_size: Vector2i) -> Vector2i:
	# Insert the extra row and column at the center, keeping each side intact.
	var growth := Vector2i(columns, rows) - old_size
	var offset := Vector2i(growth.x >> 1, growth.y >> 1)
	if old_size.x % 2 == 1 and growth.x % 2 == 1 and cell.x > (old_size.x >> 1):
		offset.x += 1
	if old_size.y % 2 == 1 and growth.y % 2 == 1 and cell.y > (old_size.y >> 1):
		offset.y += 1
	return cell + offset
