using Godot;
using HarmonyLib;
using MegaCrit.Sts2.addons.mega_text;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Pooling;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;
using MegaCrit.Sts2.Core.Nodes.Screens.Settings;
using VoidCard = MegaCrit.Sts2.Core.Models.Cards.Void;

namespace Sts2DynamicCards;

// v0.115.0: the main menu's General tab owns Modding and its divider.
// Copy only the visuals/scripts, never the original Released signal. If the
// settings hierarchy changes, skip the entry rather than breaking Settings.
[HarmonyPatch(typeof(NSettingsScreen), nameof(NSettingsScreen._Ready))]
internal static class CardSettingsEntry
{
  internal static string Text(string zh, string en) =>
    LocManager.Instance.Language is "zhs" or "zht" ? zh : en;

  public static void Postfix(NSettingsScreen __instance)
  {
    if (__instance.GetParent() is not NMainMenuSubmenuStack stack ||
        __instance.GetNodeOrNull<MarginContainer>("%Modding") is not { } source ||
        __instance.GetNodeOrNull<ColorRect>("%ModdingDivider") is not { } separator ||
        source.GetNodeOrNull<NOpenModdingScreenButton>("ModdingButton") == null ||
        source.GetParent().HasNode("DynamicCardsOptions")) return;

    var row = (MarginContainer)source.Duplicate((int)Node.DuplicateFlags.Scripts);
    row.UniqueNameInOwner = false;
    row.Name = "DynamicCardsOptions";
    var open = row.GetNode<NOpenModdingScreenButton>("ModdingButton");
    open.UniqueNameInOwner = false;
    var divider = (ColorRect)separator.Duplicate(0);
    divider.UniqueNameInOwner = false;
    divider.Name = "DynamicCardsDivider";
    source.AddSibling(divider);
    divider.AddSibling(row);
    row.Show();
    divider.Show();
    row.GetNode<MegaRichTextLabel>("Label").SetTextAutoSize(Text("动态卡牌", "Dynamic Cards"));
    open.GetNode<MegaLabel>("Label").SetTextAutoSize(Text("动效设置", "Card Effects"));
    // Let the vanilla panel recalculate scroll bounds and controller neighbors
    // after the extra row has participated in layout.
    var panel = source.GetParent().GetParent();
    if (panel.HasMethod("RefreshSize")) panel.CallDeferred("RefreshSize");
    if (panel.HasMethod("UpdateNavigation")) panel.CallDeferred("UpdateNavigation");
    open.Released += _ =>
    {
      if (stack.Peek() != __instance) return;
      var screen = new CardSettingsScreen { Name = "DynamicCardSettings", Visible = false };
      screen.Build(__instance, source);
      stack.AddChild(screen);
      stack.Push(screen);
    };
  }
}

// Constructed in C# only. A matching .cs scene script would make the standalone
// Godot exporter try to resolve the game's NSubmenu without the game loaded.
internal partial class CardSettingsScreen : NSubmenu
{
  private const int RowHeight = 44;
  private const int FirstRow = 228;
  private static readonly int[] Columns = [1010, 1220, 1420];
  private static string T(string zh, string en) => CardSettingsEntry.Text(zh, en);
  private readonly CardOptions options = CardOptions.Current;
  private readonly CardModel[] cards = [
    ModelDb.Card<Wither>(), ModelDb.Card<Normality>(), ModelDb.Card<Beckon>(),
    ModelDb.Card<Slimed>(), ModelDb.Card<VoidCard>(), ModelDb.Card<Burn>(),
    ModelDb.Card<Dazed>(), ModelDb.Card<AscendersBane>(),
    ModelDb.Card<Toxic>(), ModelDb.Card<Regret>(), ModelDb.Card<FranticEscape>(),
    ModelDb.Card<Soot>(), ModelDb.Card<Debris>(), ModelDb.Card<BadLuck>(), ModelDb.Card<Guilty>()
  ];
  private readonly List<Action> refresh = new();
  private Control content = null!;
  private NTickbox master = null!;
  private MegaRichTextLabel labelTemplate = null!;
  private MegaRichTextLabel warning = null!;
  private MegaRichTextLabel exportStatus = null!;
  private ColorRect highlight = null!;
  private NCard? preview;
  private int selected = -1;
  protected override Control InitialFocusedControl => master;

  // Use the game's own submenu stack so Back, Escape and controller cancel
  // return to the same Settings tab without simulating any input.
  internal void Build(NSettingsScreen settings, MarginContainer source)
  {
    SetAnchorsAndOffsetsPreset(LayoutPreset.FullRect);
    AddChild(GD.Load<PackedScene>("res://scenes/ui/back_button.tscn").Instantiate());
    content = new Control { Name = "Appearance", MouseFilter = MouseFilterEnum.Ignore };
    AddChild(content);
    content.SetAnchorsPreset(LayoutPreset.Center);
    content.OffsetLeft = -800;
    content.OffsetTop = -520;
    content.OffsetRight = 800;
    content.OffsetBottom = 520;
    labelTemplate = source.GetNode<MegaRichTextLabel>("Label");
    var tab = settings.GetNode<Control>("%SettingsTabManager/General");
    foreach (var name in new[] { "Outline", "TabImage" })
    {
      var texture = (TextureRect)tab.GetNode(name).Duplicate(0);
      Put(texture, 604, 50, 392, 90);
      texture.Show();
    }
    var title = (MegaLabel)tab.GetNode("Label").Duplicate((int)DuplicateFlags.Scripts);
    Put(title, 610, 50, 380, 90);
    title.Text = T("动态卡牌", "Dynamic Cards");

    LabelAt(T("启用动效", "Enable effects"), 95, 166, 282);
    master = Check("Enabled", 476, 166, enabled => options.Enabled = enabled);
    LabelAt(T("卡牌", "Card"), 634, 166, 250);
    LabelAt(T("跟随全局", "Use global"), Columns[0] - 96, 166, 192, true);
    LabelAt(T("卡框", "Frame"), Columns[1] - 92, 166, 184, true);
    LabelAt(T("卡图", "Artwork"), Columns[2] - 92, 166, 184, true);
    Divider(223);
    highlight = new ColorRect { Color = new Color(0.85f, 0.92f, 1, 0.085f) };
    Put(highlight, 601, FirstRow, 918, RowHeight - 3);
    for (int i = -1; i < cards.Length; i++) AddRow(i);

    ActionButton(source, "ExportDiagnostics", 143, T("导出诊断", "Export Diagnostics"), ExportDiagnostics, save: false);
    ActionButton(source, "RestoreDefaults", 665, T("恢复默认", "Restore Defaults"), options.Reset);
    ActionButton(source, "FollowAll", 1120, T("全部跟随全局", "Use Global for All"), options.Overrides.Clear);
    warning = LabelAt(T("设置未保存", "Settings not saved"), 136, 886, 380, true);
    warning.Hide();
    exportStatus = LabelAt("", 63, 842, 480, true);
    exportStatus.Size = new Vector2(480, 98);
    exportStatus.AutowrapMode = TextServer.AutowrapMode.WordSmart;
    exportStatus.AddThemeFontSizeOverride("normal_font_size", 18);
    exportStatus.Hide();
  }

  public override void _Ready()
  {
    ConnectSignals();
    Sync();
    SelectCard(6);
  }

  public override void OnSubmenuClosed()
  {
    ReleasePreview();
    base.OnSubmenuClosed();
    QueueFree();
  }

  private void ReleasePreview()
  {
    if (preview == null) return;
    content.RemoveChild(preview);
    NodePool.Free(preview);
    preview = null;
  }

  private void SelectCard(int index)
  {
    if (index < 0 || selected == index) return;
    ReleasePreview();
    selected = index;
    highlight.Position = new Vector2(601, FirstRow + (index + 1) * RowHeight);
    preview = NCard.Create(cards[index]);
    if (preview == null) return;
    content.AddChild(preview);
    preview.UpdateVisuals(PileType.None, CardPreviewMode.Normal);
    preview.Position = new Vector2(303, 550);
    preview.Scale = Vector2.One * 1.25f;
    preview.MouseFilter = MouseFilterEnum.Ignore;
  }

  private void AddRow(int index)
  {
    int y = FirstRow + (index + 1) * RowHeight;
    var model = index < 0 ? null : cards[index];
    string? id = model == null ? null : DynamicCards.Kind(model);
    if (model != null)
    {
      var icon = new TextureRect
      {
        Texture = model.Portrait,
        ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
        StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered
      };
      Put(icon, 634, y + (RowHeight - 36) / 2, 60, 36);
      var hit = new Control { Name = model.Id.Entry };
      Put(hit, 608, y, 300, RowHeight);
      hit.MouseFilter = MouseFilterEnum.Stop;
      hit.MouseEntered += () => SelectCard(index);
    }
    LabelAt(model?.Title ?? T("全局", "Global"), model == null ? 634 : 718, y, 202);
    if (id != null)
    {
      var inherit = Check("Follow_" + id, Columns[0], y, value =>
      {
        if (value) options.Overrides.Remove(id);
        else options.Overrides[id] = options.Global;
      }, index);
      refresh.Add(() => inherit.IsTicked = !options.Overrides.ContainsKey(id));
    }
    else LabelAt("—", Columns[0] - 50, y, 100, true);
    AddLayer(id, index, y, Layers.Frame, Columns[1]);
    AddLayer(id, index, y, Layers.Art, Columns[2]);
    Divider(y + RowHeight - 2);
  }

  private void AddLayer(string? id, int index, int y, Layers layer, int x)
  {
    Layers Value() => id == null ? options.Global : options.Selected(id);
    var box = Check(layer + "_" + (id ?? "global"), x, y, value =>
    {
      var layers = value ? Value() | layer : Value() & ~layer;
      if (id == null) options.Global = layers;
      else options.Overrides[id] = layers;
    }, index);
    refresh.Add(() =>
    {
      box.IsTicked = Value().HasFlag(layer);
      box.Modulate = id != null && !options.Overrides.ContainsKey(id)
        ? new Color(1, 1, 1, 0.48f) : Colors.White;
    });
  }

  private NTickbox Check(string name, int x, int y, Action<bool> change, int index = -1)
  {
    var box = new NTickbox { Name = name, FocusMode = FocusModeEnum.All };
    Put(box, x - 44, y, 88, RowHeight);
    box.MouseFilter = MouseFilterEnum.Stop;
    var visuals = GD.Load<PackedScene>("res://scenes/ui/tickbox.tscn").Instantiate<Control>();
    box.AddChild(visuals);
    visuals.Owner = box;
    visuals.UniqueNameInOwner = true;
    visuals.SetAnchorsAndOffsetsPreset(LayoutPreset.Center, LayoutPresetMode.KeepSize);
    // Scale the artwork around its original pivot. Keep the full hit area.
    visuals.Scale = Vector2.One * .78f;
    if (index >= 0) box.Focused += _ => SelectCard(index);
    box.Toggled += _ =>
    {
      if (index >= 0) SelectCard(index);
      change(box.IsTicked);
      Changed();
    };
    return box;
  }

  private void ActionButton(MarginContainer source, string name, int x, string text, Action action, bool save = true)
  {
    var button = (NOpenModdingScreenButton)source.GetNode("ModdingButton").Duplicate((int)DuplicateFlags.Scripts);
    button.UniqueNameInOwner = false;
    button.Name = name;
    button.FocusNeighborTop = button.FocusNeighborLeft = button.FocusNeighborRight = button.FocusNeighborBottom = "";
    Put(button, x, FirstRow + (cards.Length + 1) * RowHeight + 12, 320, 64);
    button.MouseFilter = MouseFilterEnum.Stop;
    button.Ready += () => button.GetNode<MegaLabel>("Label").SetTextAutoSize(text);
    button.Released += _ =>
    {
      action();
      if (save) Changed();
    };
  }

  private void ExportDiagnostics()
  {
    var outcome = Diagnostics.ExportBundle(openFolder: true);
    warning.Hide();
    if (!outcome.Success)
    {
      exportStatus.Text = T("诊断报告导出失败", "Diagnostics export failed");
    }
    else if (outcome.TotalCombats == 0 && outcome.TotalAnomalies == 0)
    {
      exportStatus.Text = T(
        $"已导出至 data/（尚无战斗记录，建议战后再导）\n{outcome.FileName}",
        $"Saved to data/ (no combat data yet)\n{outcome.FileName}");
    }
    else
    {
      exportStatus.Text = T(
        $"已导出至 data/（含 {outcome.SessionCount} 次启动），打开弹出目录的 data 即可\n{outcome.FileName}",
        $"Saved to data/ ({outcome.SessionCount} sessions) — open 'data' in the popped folder\n{outcome.FileName}");
    }
    exportStatus.Show();
  }

  private void Sync()
  {
    master.IsTicked = options.Enabled;
    foreach (var update in refresh) update();
  }

  private void Changed()
  {
    Sync();
    var saved = options.Save();
    warning.Visible = !saved;
    if (!saved) exportStatus.Hide();
    if (preview != null) DynamicCards.Refresh(preview);
    Diagnostics.RecordSettingsChanged();
  }

  private void Put(Control node, int x, int y, int width, int height)
  {
    content.AddChild(node);
    node.SetAnchorsPreset(LayoutPreset.TopLeft);
    node.Position = new Vector2(x, y);
    node.Size = new Vector2(width, height);
    node.MouseFilter = MouseFilterEnum.Ignore;
  }

  private MegaRichTextLabel LabelAt(string text, int x, int y, int width, bool center = false)
  {
    var label = (MegaRichTextLabel)labelTemplate.Duplicate((int)DuplicateFlags.Scripts);
    Put(label, x, y, width, RowHeight);
    label.HorizontalAlignment = center ? HorizontalAlignment.Center : HorizontalAlignment.Left;
    label.Text = text;
    return label;
  }

  private void Divider(int y) => Put(new ColorRect { Color = new Color(0.91f, 0.86f, 0.75f, 0.25f) },
    608, y, 904, 2);
}
