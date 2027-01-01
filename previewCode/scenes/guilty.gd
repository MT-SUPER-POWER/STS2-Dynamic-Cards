extends "res://previewCode/shared/single_card.gd"

const Apparition := preload("res://previewCode/guilty/painted_frame.gd")
const HandRow := preload("res://previewCode/guilty/hand_row.gd")
const StageRow := preload("res://previewCode/guilty/stage_row.gd")
const MODES := ["扣框与光影","仅卡面光影"]
const STAGE := 1.9/Apparition.HAND_RATE
const CHANGE := .66/Apparition.HAND_RATE
const END := Apparition.Redemption.END
var edge := Apparition.new()
var row := HandRow.new()
var comparison: StageRow
var fog_only := false
var paused := false
var remaining := 5
var elapsed := -1.
var lead_in := 0.
var speed := 1.
var _start_clock := 0.
var _last_size := Vector2.ZERO
var _pointer := Vector2(-1.,-1.)
var painted := true:
  set(value):
    painted = value
    edge.spectral.painted = value

func _ready() -> void:
  if not mount_game(): return
  var shade := ColorRect.new()
  shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
  shade.color = Color("15131f")
  shade.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(shade)
  show_card("guilty",edge)
  caption.hide()
  edge.bind_card(card,true,true,self)
  set_remaining(remaining)
  hint.z_index = 20
  var args := OS.get_cmdline_user_args()
  if args.has("--story"): play(true)
  elif args.has("--compare"): _compare(true)
  pose(0.)

func _compare(show_row: bool) -> void:
  if show_row:
    if not row.cards.is_empty(): set_count(0)
    if elapsed>=0.:
      elapsed = -1.
      edge.removal = -1.
      set_remaining(remaining)
    comparison = StageRow.new()
    add_child(comparison)
    comparison.setup(self)
  elif comparison:
    comparison.hide()
    comparison.queue_free()
    comparison = null

func set_remaining(count: int) -> void:
  remaining = clampi(count,1,5)
  edge.set_freedom((5.-remaining)/4.)
  set_guilty_text(card,remaining)

func _reset() -> void:
  _compare(false)
  edge.spectral.reset_aim()
  elapsed = -1.
  edge.removal = -1.
  edge.mode = Apparition.Mode.COMBINED
  clock = 0.
  effects = true
  painted = true
  edge.animate_art = true
  paused = false
  fog_only = false
  hand_size = false
  set_remaining(5)

func play(story: bool, slow := false) -> void:
  var phase := clock if not story and remaining == 1 and elapsed < 0. else 0.
  # A deck removal is shown on its own, even if begun from the hand demo.
  if not row.cards.is_empty(): set_count(0)
  _reset()
  _start_clock = phase
  lead_in = 5.*STAGE if story else 0.
  speed = .35 if slow else 1.
  seek(0.)

# Sample an absolute time so stepping backwards, replaying and pausing
# restore the same fingers, count, flecks and card visibility.
func seek(at: float) -> void:
  elapsed = clampf(at,0.,lead_in+END)
  clock = _start_clock + elapsed
  var completed := 4 if lead_in == 0. else mini(4,floori(elapsed/STAGE))
  var transition := 0.
  if completed < 4:
    transition = smoothstep(STAGE-CHANGE,STAGE,elapsed-completed*STAGE)
  var count := 5-completed-roundi(transition)
  if remaining != count: set_remaining(count)
  edge.set_freedom((completed+transition)/4.)
  edge.removal = elapsed-lead_in if elapsed >= lead_in else -1.
  if elapsed >= lead_in+END: paused = true

func set_count(n: int) -> void:
  _compare(false)
  row.show_count(self,n)
  hand_size = false

func pose(seconds: float, dt := 0.) -> void:
  _last_size = size
  clock = fposmod(seconds,Apparition.ROUTE_LENGTH)
  edge.visible = effects
  # Only the standalone scene simulates the game's deletion of the card.
  card.visible = edge.removal < Apparition.Redemption.GONE
  if comparison:
    comparison.layout(self,clock)
  elif row.cards.is_empty():
    card.position = size * .5 - Vector2(0, 8 if hint.visible else 0)
    card.scale = Vector2.ONE * (.80 if hand_size else 1.77)
    edge.pose(clock,0.,null,null,fog_only)
  else:
    row.layout(size,dt)
    var nestled := 1.-smoothstep(.8,1.,card.scale.x)
    edge.pose(clock,nestled,row.cards[row.slot-1],row.cards[row.slot+1],fog_only)
  if not hint.visible: return
  hint.position = Vector2((size.x-hint.size.x)*.5, size.y-59. if row.cards.is_empty() else 25.)
  var style := "旧版 → 新版" if edge.classic else "新版 → 旧版"
  if comparison:
    hint.text = "点击查看单卡    G 返回单卡    C %s    D 全程    空格 %s    ← → 步进    F 薄雾与丝    H 大小    R 重置" % [style,"继续" if paused else "暂停"]
  elif edge.removal >= 0.:
    var stage := "已移除" if edge.removal >= END else "救赎"
    hint.text = "%s  ·  %.2f s    回车  重播    Shift + 回车  慢放    空格  暂停 / 继续    ← →  步进    D  全程    R  重置" % [stage,edge.removal]
  else:
    hint.text = "↑↓ 剩 %d 场   G 五档同屏   C %s   D 全程   回车 救赎   P %s   M %s   Tab 手牌   A 卡图   B 白模   F 薄雾与丝   空格 %s   ← → 步进   H 大小   V 原版   R 重置" % [
      remaining, style, "雾中出没" if edge.spectral.wandering else "定点", MODES[edge.mode], "继续" if paused else "暂停"]

func _process(delta: float) -> void:
  if paused and row.cards.is_empty() and _last_size == size: return
  if not paused:
    if elapsed >= 0.: seek(elapsed+delta*speed)
    else:
      clock += delta
      var hover := over_card(_pointer) if row.cards.is_empty() else row.focus==row.slot
      if comparison: hover = comparison.pick(_pointer)>0
      edge.spectral.aim(hover and _pointer.x>=0. and effects and not fog_only,delta*Apparition.HAND_RATE)
  pose(clock,delta)

func _input(event: InputEvent) -> void:
  if comparison and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
    var count := comparison.pick(make_canvas_position_local(event.position))
    if count>0:
      _compare(false)
      set_remaining(count)
      pose(clock)
  elif event is InputEventMouseMotion:
    _pointer = make_canvas_position_local(event.position)
    if not row.cards.is_empty(): row.hover(_pointer)

func _unhandled_key_input(event: InputEvent) -> void:
  if not (event is InputEventKey and event.pressed) or event.echo: return
  var key: Key = event.keycode
  if key in [KEY_ENTER,KEY_KP_ENTER,KEY_D] or (key == KEY_DOWN and remaining == 1):
    play(key == KEY_D,event.shift_pressed)
  elif key == KEY_SPACE:
    if edge.removal >= END: seek(0.)
    paused = not paused
  elif key in [KEY_LEFT, KEY_RIGHT]:
    paused = true
    var step := (1. if key == KEY_RIGHT else -1.)/30.
    if elapsed >= 0.: seek(elapsed+step)
    else: clock += step
  elif key == KEY_ESCAPE:
    get_tree().quit()
    return
  elif key == KEY_R:
    edge.spectral.wandering = true
    _reset()
  elif key == KEY_C:
    edge.classic = not edge.classic
  elif key == KEY_G:
    _compare(comparison==null)
  elif key == KEY_P:
    effects = true
    fog_only = false
    edge.mode = Apparition.Mode.COMBINED
    edge.spectral.wandering = not edge.spectral.wandering
  elif key in [KEY_V,KEY_M,KEY_UP,KEY_DOWN,KEY_1,KEY_5,KEY_0,KEY_TAB,KEY_H,KEY_A,KEY_B,KEY_F]:
    var was_removing := edge.removal >= 0.
    if elapsed >= 0.:
      elapsed = -1.
      edge.removal = -1.
      set_remaining(remaining)
    match key:
      KEY_V: effects = not effects
      KEY_M:
        effects = true
        fog_only = false
        edge.animate_art = true
        edge.mode = (edge.mode + 1) % MODES.size()
      KEY_UP, KEY_DOWN:
        _compare(false)
        effects = true
        fog_only = false
        edge.animate_art = true
        if not was_removing: set_remaining(remaining + (1 if key == KEY_UP else -1))
      KEY_1: set_count(0)
      KEY_5: set_count(5)
      KEY_0: set_count(10)
      KEY_TAB: set_count(5 if row.cards.is_empty() else (10 if row.cards.size()==5 else 0))
      KEY_H:
        if not row.cards.is_empty(): set_count(0)
        hand_size = not hand_size
      KEY_A:
        effects = true
        fog_only = false
        edge.animate_art = not edge.animate_art
      KEY_B, KEY_F:
        if edge.mode == Apparition.Mode.LIGHT_ONLY: edge.mode = Apparition.Mode.COMBINED
        effects = true
        if key == KEY_B:
          fog_only = false
          painted = not painted
        else:
          fog_only = not fog_only
  else: return
  pose(clock)
