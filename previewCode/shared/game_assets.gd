@tool
extends RefCounted

# Mount the locally installed game only in the standalone preview process.
# Keep script substitutes alive while preview scenes are being instantiated.
var stand_ins: Array[Script] = []
var regular: Font
var bold: Font

static func find_game_pack() -> String:
  var path := OS.get_environment("STS2_GAME_PCK")
  if FileAccess.file_exists(path):
    return path
  # Use the active local MSBuild path, ignoring commented-out examples.
  var props := XMLParser.new()
  if FileAccess.file_exists("res://Directory.Build.props") and props.open("res://Directory.Build.props") == OK:
    while props.read() == OK:
      if props.get_node_type() == XMLParser.NODE_ELEMENT and props.get_node_name() == "Sts2Path":
        if props.read() == OK and props.get_node_type() == XMLParser.NODE_TEXT:
          path = props.get_node_data().strip_edges().path_join("SlayTheSpire2.pck")
          if FileAccess.file_exists(path):
            return path
  return ""

func mount(pack: String, extra_scripts: Array) -> bool:
  if Engine.is_editor_hint() or not ProjectSettings.load_resource_pack(pack, false):
    push_error("无法加载 SlayTheSpire2.pck")
    return false
  # Stock MegaDot behaviours require a live run. Bind inert Control scripts
  # in this preview process only, keeping the original PackedScene nodes.
  substitute_controls([
    "res://addons/mega_text/MegaLabel.cs",
    "res://addons/mega_text/MegaRichTextLabel.cs",
  ] + extra_scripts)

  regular = load("res://fonts/zhs/SourceHanSerifSC-Medium.otf")
  bold = load("res://fonts/zhs/SourceHanSerifSC-Bold.otf")
  return regular != null and bold != null

func substitute_controls(paths: Array) -> void:
  for path in paths:
    if ResourceLoader.has_cached(path):
      continue
    var placeholder := GDScript.new()
    placeholder.source_code = "extends Control"
    placeholder.reload()
    placeholder.take_over_path(path)
    stand_ins.append(placeholder)
