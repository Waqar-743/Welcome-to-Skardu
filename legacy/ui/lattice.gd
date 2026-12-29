extends Control

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a111981"))
	var center := Vector2(size.x/2, size.y*.1)
	for i in range(-2,3):
		var p := center + Vector2(i*15,0)
		draw_polyline(PackedVector2Array([p+Vector2.UP*6,p+Vector2.RIGHT*8,p+Vector2.DOWN*6,p+Vector2.LEFT*8,p+Vector2.UP*6]),Color("c0a27e"),1,true)
