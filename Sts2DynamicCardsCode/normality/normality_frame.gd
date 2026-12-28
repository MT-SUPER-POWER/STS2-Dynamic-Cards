extends Node2D

const HandLock := preload("hand_lock.gd")
const Corners := HandLock.Corners

var queen: Corners
var stamp := HandLock.new()
var taut := HandLock.DEFAULT_TAUT
var drive := Vector4.ZERO
var count := 0
var show_frame := true
var show_art := true
var soulbound := false
var departed := false
var _caught := Vector3.ZERO

func _ready() -> void:
  queen = Corners.new(taut, not show_art, true)
  add_child(queen)
  add_child(stamp)
  set_taut(taut)
  set_soulbound(soulbound)

func set_taut(value: bool) -> void:
  taut = value
  if not queen:
    return
  queen.set_taut(taut)
  stamp.clasp.set_shader_parameter("taut", taut)

# The real green Bound overlay owns the corners, including when the curse
# itself was one of the Queen's draws. Change only our copy and our stamp.
func set_soulbound(bound: bool) -> void:
  soulbound = bound
  if not queen:
    return
  queen.visible = show_frame and not soulbound and not departed
  stamp.set_soulbound(bound)
  stamp.clasp.set_shader_parameter("art", show_art)
  stamp.clasp.set_shader_parameter("rim", show_frame)

# Keep the released metal at the hand position. The original view is free to
# fly away or return to the pool immediately, including in Instant mode.
func leave(hand: Node, shatter: bool) -> HandLock:
  var remains := HandLock.new()
  hand.add_child(remains)
  remains.global_transform = global_transform
  remains.clasp.set_shader_parameter("rim", show_frame)
  remains.clasp.set_shader_parameter("art", show_art)
  remains.set_soulbound(soulbound)
  remains.clasp.set_shader_parameter("taut", taut)
  remains.clasp.set_shader_parameter("drive", drive)
  remains.pose(0.0, _caught if count > 0 else Vector3.ZERO, 0.0)
  remains.release(shatter)
  departed = true
  _caught = Vector3.ZERO
  queen.hide()
  stamp.hide()
  return remains

func pose(time: float, plays: int, age: float) -> void:
  count = clampi(plays, 0, 3)
  if departed:
    return
  queen.visible = show_frame and not soulbound
  var impact := .13 if count == 3 else (.19 if taut else .29)
  var close := smoothstep(0.0, impact, age)
  var free := 1.0 - smoothstep(impact, impact + .13, age)
  var progress := Vector3.ZERO
  for i in 3:
    if count == 0:
      # A turn can end after only one play. Retract just the links we saw.
      progress[i] = _caught[i] * (1.0 - smoothstep(0.07 * (2 - i), 0.31 + 0.07 * (2 - i), age))
    elif i < count - 1:
      progress[i] = 1.0
    elif i == count - 1:
      progress[i] = close
  if count > 0:
    _caught = progress
  var hit := sin(maxf(0.,age - impact) * 66.0) * free if count > 0 else 0.0
  var flash := 1.0 - smoothstep(0.0, .125, absf(age - impact)) if count > 0 else 0.0
  if taut:
    # Stop feeding links at the third impact. Only a small recoil remains.
    var travel_time := maxf(0.,time - maxf(0.,age - impact)) if count == 3 else time
    drive = Corners.travel(travel_time, progress, hit)
    # A taut span can still ring against the fixed stop without paying out.
    drive.z += .35 * sin(time * 8.3) + progress.z * Corners.kick(time + .73) * .58
    drive.w += .33 * sin(time * 9.4) + progress.z * Corners.kick(time + 1.91) * .58
    stamp.clasp.set_shader_parameter("drive", drive)
  queen.pose(time, progress, flash, drive, hit)
  stamp.visible = (show_art or (show_frame and soulbound)) and progress.x > 0.0
  if stamp.visible:
    stamp.pose(time, progress, flash)
    stamp.rotation = hit * 0.032
