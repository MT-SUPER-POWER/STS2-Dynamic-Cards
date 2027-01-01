extends "res://Sts2DynamicCardsCode/guilty/spectral_hands.gd"

# Each hand follows the last hand's open reach, but finds a real grip.
# The pause above the edge grows as the countdown falls. A lower hand
# approaches diagonally too, keeping its own roll and leading finger.
const DURATION := Vector4(1.24,1.,1.32,1.26)
const ARC := [Vector2(-12.,23.),Vector2(15.,21.),Vector2(9.,24.),Vector2(-12.,21.)]
const TURN := Vector4(7.,8.,-5.,6.)
var flowing := true

func _pose(i: int, clock: float, freedom: float, nestled: float, retreat: float, release: float) -> void:
  super._pose(i,clock,freedom,nestled,retreat,release)
  if not flowing or not wandering or freedom>=1. or release>0.: return
  var route := _stop(i,fposmod(clock,ROUTE_LENGTH))
  # All fingers must settle before the next pull. Leave the original
  # wrist-axis drag, contact marks and release completely untouched.
  var part := route.x
  var window := part+route.z/PACE[i]-1.83-HIDDEN
  # The right hand has to land before its short rake starts at 2.12.
  var wait := 0. if i==1 else .32*freedom
  var span := minf(window,DURATION[i]+wait)
  if part<HIDDEN or part>=HIDDEN+span: return
  var blend := (1.-smoothstep(.75,1.,freedom))*(1.-smoothstep(.0,.38,retreat))
  if blend<=0.: return

  var at := 7.66+(part-HIDDEN)*1.79/span
  var lift := smoothstep(7.66,8.86,at)
  var close := smoothstep(8.76,9.07,at)
  var settle := smoothstep(8.94,9.27,at)
  var airborne := blend*(1.-settle)
  var arc := lift*(1.-close)
  var side := 1. if i%2==0 else -1.
  var actor := actors[i]
  var settings: Vector4 = ANGLES[i]
  var angle := settings.x+TURN[i]*lift-4.*close
  var scale := Basis.from_scale(Vector3(side,1.,1.)*settings.w)
  var shape := Basis.from_scale(Vector3(.90,.96,1.04))
  var reach := _orient(deg_to_rad(angle),deg_to_rad(settings.y-5.*arc),deg_to_rad(settings.z+6.*(1.-close)))

  # Recover the actual landing from the planted pad. It already accounts
  # for the stage, hand size and space available beside the next card.
  var mark := scratches[4*i]
  var anchor := scale*_orient(deg_to_rad(settings.x),deg_to_rad(settings.y),deg_to_rad(settings.z))*shape
  var pad := anchor*_planted[4*i]
  var target := Vector2(mark.x,mark.y)-Vector2(pad.x,-pad.y)*100.
  var drift: Vector2 = ARC[i]
  var over := Vector2(-side*3.,-6.) if i<2 else Vector2(6.*side,-3.)
  var wrist := target+drift*(1.-lift)+over*arc
  var tr := actor.transform
  tr.origin = tr.origin.lerp(Vector3(wrist.x,-wrist.y,0.)*.01,airborne)
  # Interpolate the relative rotation. The two bases themselves include
  # a reflection, which cannot be represented by a quaternion.
  var held := scale.inverse()*tr.basis*shape.inverse()
  var delta := (reach*held.transposed()).get_rotation_quaternion()
  tr.basis = scale*Basis(Quaternion.IDENTITY.slerp(delta,airborne))*held*shape
  actor.transform = tr
  var direction := Vector2(-tr.basis.z.x,tr.basis.z.y).normalized()
  roots[i] = Vector4(tr.origin.x*100.,-tr.origin.y*100.,direction.x,direction.y)
  if i<2: cuffs[i] = roots[i].y
  immersion[i] = lerpf(immersion[i],1.-smoothstep(7.69,8.55,at),blend)
  wakes[i].y *= 1.-blend*(1.-settle)
  if i<2: pressure[i] *= 1.-blend*(1.-close)

  for k in 5:
    var lag: float = .12*DELAYS[i][k] if k<4 else .22
    for j in 3:
      var id := k*3+j
      var delay := .46*(lag+.06*j)
      var fold := smoothstep(8.76,9.07,at-delay)
      var soft: Quaternion = _grips[SOFT][id]
      var curved := soft.slerp(_grips[GRIP][id],fold*.72)
      var landed := smoothstep(8.92,9.22,at-delay)
      var q := actor.get_bone_pose_rotation(_bones[id])
      actor.set_bone_pose_rotation(_bones[id],q.slerp(curved,blend*(1.-landed)))
    if k<4:
      var end := tr*actor.get_bone_global_pose(_tips[k]).origin
      var support := lerpf(1.,smoothstep(9.07,9.27,at-.46*lag),blend)
      var grip := pads[i*4+k]
      pads[i*4+k] = Vector4(end.x*100.,-end.y*100.,grip.z*support,grip.w*support)
