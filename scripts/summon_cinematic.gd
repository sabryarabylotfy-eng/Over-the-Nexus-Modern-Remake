extends CanvasLayer
class_name SummonCinematic

@onready var overlay: ColorRect = $Overlay
@onready var summon_label: Label = $Overlay/SummonLabel

## Card-art-first presentation. Does not instantiate a 3D monster model.
func play_summon(monster_name: String, is_ace: bool = false) -> void:
    summon_label.text = ("SPECIAL SUMMON" if is_ace else "SUMMON") + "\n" + monster_name
    overlay.color.a = 0.0
    visible = true
    var tween := create_tween()
    tween.tween_property(overlay, "color:a", 0.88 if is_ace else 0.58, 0.22)
    tween.tween_interval(1.25 if is_ace else 0.55)
    tween.tween_property(overlay, "color:a", 0.0, 0.45)
    await tween.finished
    visible = false
