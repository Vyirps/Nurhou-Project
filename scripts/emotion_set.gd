class_name EmotionSet
extends Resource

enum Emotion { NEUTRAL, HAPPY, ANGRY, SAD, SURPRISED }

@export var neutral: Texture2D
@export var happy: Texture2D
@export var angry: Texture2D
@export var sad: Texture2D
@export var surprised: Texture2D
@export var default_emotion := Emotion.NEUTRAL

func get_portrait(emotion: Emotion) -> Texture2D:
	var tex := _by_emotion(emotion)
	return tex if tex else _by_emotion(default_emotion)

func _by_emotion(e: Emotion) -> Texture2D:
	match e:
		Emotion.NEUTRAL: return neutral
		Emotion.HAPPY: return happy
		Emotion.ANGRY: return angry
		Emotion.SAD: return sad
		Emotion.SURPRISED: return surprised
	return null
