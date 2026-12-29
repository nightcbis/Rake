extends Node2D

func _draw() -> void:
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(dir*4,dir*12,Color(0,0,0,0.82),4,true)
		draw_line(dir*5,dir*11,Color.WHITE,2,true)
	draw_circle(Vector2.ZERO,2.4,Color.BLACK)
	draw_circle(Vector2.ZERO,1.4,Color.WHITE)
