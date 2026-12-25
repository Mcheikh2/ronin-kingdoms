class_name KDrawLayer
extends Node2D
## A canvas item whose _draw is a callable: lets one view keep several layers (roads, fields, buildings)
## that redraw at different rates.

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
