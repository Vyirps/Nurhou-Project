class_name PointData
extends Resource

enum Kind { POWER, SCORE, BOMB, LIFE }

@export var kind := Kind.SCORE
@export var value := 100        # score amount, or power amount, depending on kind (bomb/life drops give 1)
