class_name EnemyData
extends Resource

@export var enemy : PackedScene
@export var spawn_point : SpawnPoint
@export var spawn_delay : float = 0.5
@export var spawn_interval : float = 0.5
@export var spawn_amount : int = 1
@export var spawn_offset: Vector2 = Vector2.ZERO
@export var spawn_group: int = 0
