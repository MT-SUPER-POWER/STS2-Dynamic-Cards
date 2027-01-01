extends RefCounted

# Retain very small rotations when a fingertip is just losing contact.
# The two-argument Quaternion constructor snaps nearly parallel axes to
# identity. The half-vector formula works continuously over this bend range.
static func swing(from: Vector3, to: Vector3) -> Quaternion:
  var cross := from.cross(to)
  return Quaternion(cross.x,cross.y,cross.z,1.+from.dot(to)).normalized()

# Constrain the pad in card space while the palm and final hinge keep
# moving. Treat the last two links as one chord, solve the triangle and
# rotate the chord back into place without changing the angle of the nail.
static func pinned_joint(first: Vector3, chord: Vector3, goal: Vector3) -> Vector3:
  var a := first.length()
  var b := chord.length()
  var distance := clampf(goal.length(),absf(a-b)+.0001,a+b-.0001)
  var axis := goal.normalized()
  var along := (a*a+distance*distance-b*b)/(2.*distance)
  var normal := swing((first+chord).normalized(),axis)*first
  var pole := normal.slide(axis)
  if pole.length_squared() < .000001: pole = Vector3.BACK.slide(axis)
  pole = pole.normalized()
  return axis*along + pole*sqrt(maxf(0.,a*a-along*along))
