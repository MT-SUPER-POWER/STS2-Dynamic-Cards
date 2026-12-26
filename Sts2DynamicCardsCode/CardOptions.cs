using Godot;
using MegaCrit.Sts2.Core.Modding;

namespace Sts2DynamicCards;

[Flags]
internal enum Layers { None = 0, Frame = 1, Art = 2, Both = Frame | Art }

internal sealed class CardOptions
{
  private const string FileName = "appearance.cfg";
  public static CardOptions Current { get; private set; } = new();
  public bool Enabled { get; set; } = true;
  public Layers Global { get; set; } = Layers.Both;
  public Dictionary<string, Layers> Overrides { get; } = new();

  public Layers Selected(string id) => Overrides.GetValueOrDefault(id, Global);
  public Layers Active(string id) => !Enabled ? Layers.None :
    id == "wither" ? Selected(id) & Layers.Frame : Selected(id);

  public void Reset()
  {
    Enabled = true;
    Global = Layers.Both;
    Overrides.Clear();
  }

  public static void Load()
  {
    try
    {
      var text = ModStorage.For("Sts2DynamicCards").ReadText(FileName);
      if (text is null) return;
      using var config = new ConfigFile();
      if (config.Parse(text) != Error.Ok) throw new FormatException("Invalid appearance.cfg");
      var options = new CardOptions();
      var enabled = config.GetValue("effects", "enabled", true);
      if (enabled.VariantType == Variant.Type.Bool) options.Enabled = enabled.AsBool();
      options.Global = ReadLayers(config.GetValue("effects", "global", (int)Layers.Both)) ?? Layers.Both;
      if (config.HasSection("cards"))
        foreach (var id in config.GetSectionKeys("cards"))
          if (ReadLayers(config.GetValue("cards", id)) is { } layers) options.Overrides[id] = layers;
      Current = options;
    }
    catch (Exception e)
    {
      GD.PushWarning($"[Sts2DynamicCards] Cannot read appearance settings: {e.Message}");
    }
  }

  private static Layers? ReadLayers(Variant value) =>
    value.VariantType == Variant.Type.Int && value.AsInt64() is >= 0 and <= (int)Layers.Both
      ? (Layers)value.AsInt32() : null;

  public bool Save()
  {
    try
    {
      using var config = new ConfigFile();
      config.SetValue("effects", "enabled", Enabled);
      config.SetValue("effects", "global", (int)Global);
      foreach (var (id, layers) in Overrides) config.SetValue("cards", id, (int)layers);
      return ModStorage.For("Sts2DynamicCards").WriteText(FileName, config.EncodeToText());
    }
    catch (Exception e)
    {
      GD.PushWarning($"[Sts2DynamicCards] Cannot save appearance settings: {e.Message}");
      return false;
    }
  }
}
