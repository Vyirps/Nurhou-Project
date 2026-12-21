class_name Dialogue
extends Resource

enum Speaker { PLAYER, BOSS }

@export var speaker := Speaker.PLAYER
@export var emotion := EmotionSet.Emotion.NEUTRAL
@export_multiline var text := ""
