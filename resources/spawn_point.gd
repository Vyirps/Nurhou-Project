@abstract
class_name SpawnPoint
extends Resource

# Positions for ONE burst. group and offset come from EnemyData; a type may ignore them.
@abstract func get_positions(group: int, offset: Vector2) -> PackedVector2Array
