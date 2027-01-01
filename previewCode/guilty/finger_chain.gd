extends RefCounted

# Angles are relative to the parent phalanx. Keep the authored lengths and
# the painted fan of the four hands; only the joints change pose.
const NAMES := ["Index","Middle","Ring","Little","Thumb"]
var bones := Vector3i()
var lengths := Vector3()
var bind: Array[Quaternion] = []
var rest: Array[Vector2] = []
var press: Array[Vector2] = []
var base: Vector3
var fan: float
var hinge: Vector2
var planted: Vector3
var proximal: Vector3
var middle: Vector3
var distal: Vector3
var contact := 0.
var pressure := 0.

static func _point(data: Array, i: int) -> Vector3:
  return Vector3(data[3*i],data[3*i+1],data[3*i+2])

static func _angles(v: Vector3) -> Vector2:
  return Vector2(atan2(v.y,v.x),asin(clampf(v.normalized().z,-1.,1.)))

static func _relative(v: Vector2, parent: Vector2) -> Vector2:
  return Vector2(wrapf(v.x-parent.x,-PI,PI),v.y-parent.y)

func _init(skeleton: Skeleton3D, data: Dictionary, i: int, turn: Vector2) -> void:
  # Ring and little fingers are already curled in the sculpt. Their
  # shorter end links have less travel before the pad folds into the palm.
  hinge = turn*(.48 if i == 3 else (.71 if i == 2 else 1.))
  fan = -deg_to_rad(data.fan_angles[i]) if i < 4 else 0.
  for k in 3:
    bones[k] = skeleton.find_bone(NAMES[i]+str(k))
  base = skeleton.get_bone_global_rest(bones.x).origin
  var root := base
  var touching := base
  var neutral := Vector2.ZERO
  var closed := Vector2.ZERO
  for k in 3:
    var end := skeleton.get_bone_global_rest(bones[k+1]).origin if k < 2 else _point(data.rest_tips,i)
    var aim := _point(data.press,3*i+k)
    var bone := skeleton.get_bone_global_rest(bones[k])
    bind.append(bone.basis.get_rotation_quaternion())
    lengths[k] = root.distance_to(end)
    var r := _angles(end-root)
    var p := _angles(aim-touching)
    rest.append(_relative(r,neutral))
    press.append(_relative(p,closed))
    root = end
    touching = aim
    neutral = r
    closed = p
  # Touch inside full extension, leaving room to bend under load.
  bend(Vector3(.76,.84,.71),.08,0.,.38 if i < 4 else 0.)
  planted = tip()

static func _direction(angle: Vector2) -> Vector3:
  var projected := cos(angle.y)
  return Vector3(cos(angle.x)*projected,sin(angle.x)*projected,sin(angle.y))

func bend(flex: Vector3, splay: float, lift: float, hook: float) -> void:
  var a := rest[0].lerp(press[0],flex.x)
  a += Vector2(fan*splay,lift)
  var b := a + rest[1].lerp(press[1],flex.y)
  b += Vector2(-hinge.x*.30,-hinge.y*.45)*hook
  var c := b + rest[2].lerp(press[2],flex.z)
  c -= hinge*hook
  # Ease into the limit of the last hinge without a sharp stop.
  if absf(c.y) > 1.14:
    c.y = signf(c.y)*(1.14+.27*tanh((absf(c.y)-1.14)/.27))
  proximal = _direction(a)*lengths.x
  middle = _direction(b)*lengths.y
  distal = _direction(c)*lengths.z

func tip() -> Vector3:
  return base + proximal + middle + distal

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

func pin(target: Vector3) -> void:
  if contact <= 0.: return
  var chord := middle+distal
  var goal := (proximal+chord).lerp(target-base,contact)
  proximal = pinned_joint(proximal,chord,goal)
  var align := swing(chord.normalized(),(goal-proximal).normalized())
  middle = align*middle
  distal = align*distal

func apply(skeleton: Skeleton3D) -> void:
  var parent := Quaternion.IDENTITY
  for k in 3:
    var link := proximal if k == 0 else (middle if k == 1 else distal)
    var rotation := swing(bind[k]*Vector3.UP,link.normalized())*bind[k]
    skeleton.set_bone_pose_rotation(bones[k],parent.inverse()*rotation)
    parent = rotation
