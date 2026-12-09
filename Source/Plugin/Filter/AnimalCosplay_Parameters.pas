unit AnimalCosplay_Parameters;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// AviUtl2 標準の設定項目を登録し、コールバック時の値だけを描画側へ渡す。

interface

uses AnimalCosplay_Settings;

// 項目の実体を DLL 内に保持し、ホストへ表示順に登録する。
procedure RegisterAnimalCosplayParameters;
// 現在フレームの設定を値として返す。ホストの設定値を書き換えない。
function ReadAnimalCosplaySettings: TAnimalCosplaySettings;

implementation

uses System.Math, AviUtl2FilterTypes, PluginFilterTable;

const
  SpeciesName = '種類';
  PartName = '部位';
  EarBaseCurveName = '付け根カーブ';
  HairLengthName = '耳毛の長さ';
  TailBendName = '左右カーブ';
  TailDroopName = '先端の垂れ';
  SpacingName = '左右間隔';
  BodyColorName = '本体色';
  AccentColorName = '補助色';
  FurColorName = '毛色';
  HeadColorName = '頭の色';
  BackColorName = '背中の色';
  FairyFlowerColorName = '花の色';
  FairyWingColorName = '羽の色';
  SpeciesOptions: array[0..4] of TFILTER_ITEM_SELECT_ITEM = (
    (Name: '猫'; Value: SpeciesCat), (Name: '悪魔'; Value: SpeciesDevil),
    (Name: '天使'; Value: SpeciesAngel), (Name: '妖精'; Value: SpeciesFairy),
    (Name: nil; Value: 0));
  PartOptions: array[0..8] of TFILTER_ITEM_SELECT_ITEM = (
    (Name: '頭'; Value: PartHead), (Name: '背中'; Value: PartBack),
    (Name: '尻尾'; Value: PartTail),
    (Name: '右手'; Value: PartHandRight), (Name: '左手'; Value: PartHandLeft),
    (Name: '右足'; Value: PartFootRight), (Name: '左足'; Value: PartFootLeft),
    (Name: 'ヒゲ'; Value: PartWhiskers), (Name: nil; Value: 0));
  StyleOptions: array[0..3] of TFILTER_ITEM_SELECT_ITEM = (
    (Name: 'リアル'; Value: StyleReal), (Name: 'イラスト'; Value: StyleIllustration),
    (Name: 'アニメ'; Value: StyleAnime), (Name: nil; Value: 0));

var
  SpeciesItem, PartItem, StyleItem: TFILTER_ITEM_SELECT;
  BodyScaleItem, RotationXItem, RotationYItem, RotationZItem: TFILTER_ITEM_TRACK;
  SpacingItem, WidthItem, HeightItem, ThicknessItem: TFILTER_ITEM_TRACK;
  EarBaseCurveItem, HairLengthItem: TFILTER_ITEM_TRACK;
  TailBendItem, TailDroopItem: TFILTER_ITEM_TRACK;
  ColorGroup: TFILTER_ITEM_GROUP;
  BodyColorItem, AccentColorItem, FurColorItem: TFILTER_ITEM_COLOR;
  AngelHaloColorItem, AngelWingColorItem: TFILTER_ITEM_COLOR;
  FairyFlowerColorItem, FairyWingColorItem: TFILTER_ITEM_COLOR;
  EarBaseCurveHideRule, HairLengthHideRule: TFILTER_ITEM_HIDE_RULE;
  SpacingHideRules: array[PartTail..PartFootLeft] of TFILTER_ITEM_HIDE_RULE;
  AccentColorHideRule, WhiskerAccentHideRule, FurColorHideRule: TFILTER_ITEM_HIDE_RULE;
  TailBendHideRule, TailDroopHideRule: TFILTER_ITEM_HIDE_RULE;
  NonCatBaseCurveRule, NonCatHairLengthRule, NonCatAccentRule,
    NonCatFurRule: TFILTER_ITEM_HIDE_RULE;
  AngelBodyColorRule, NonAngelHeadColorRule, NonAngelBackColorRule,
    NonHeadColorRule, NonBackColorRule: TFILTER_ITEM_HIDE_RULE;
  FairyBodyColorRule, NonFairyFlowerColorRule, NonFairyWingColorRule,
    NonFairyHeadColorRule, NonFairyBackColorRule: TFILTER_ITEM_HIDE_RULE;

procedure RegisterColor(var Item: TFILTER_ITEM_COLOR; Name: PWideChar; RGB: Cardinal);
begin
  AddColor(Item, Name, Byte(RGB and $FF), Byte((RGB shr 8) and $FF), Byte(RGB shr 16));
end;

procedure RegisterAnimalCosplayParameters;
var
  Part: Integer;
begin
  AddSelect(SpeciesItem, SpeciesName, SpeciesCat, @SpeciesOptions[0]);
  AddSelect(PartItem, PartName, PartHead, @PartOptions[0]);
  AddSelect(StyleItem, '描画スタイル', StyleReal, @StyleOptions[0]);

  AddTrack(BodyScaleItem, '本体拡大率', DefaultScale, 1, 400, 0.1);
  AddTrack(RotationXItem, 'X軸回転', 0, -180, 180, 0.1);
  AddTrack(RotationYItem, 'Y軸回転', 0, -180, 180, 0.1);
  AddTrack(RotationZItem, 'Z軸回転', 0, -180, 180, 0.1);
  AddTrack(SpacingItem, SpacingName, DefaultSpacing, 0, 600, 1);
  AddTrack(WidthItem, '幅', DefaultScale, 10, 300, 1);
  AddTrack(HeightItem, '高さ', DefaultScale, 10, 300, 1);
  AddTrack(ThicknessItem, '厚み', DefaultScale, 10, 300, 1);
  AddTrack(EarBaseCurveItem, EarBaseCurveName, 0, -100, 100, 1);
  AddTrack(HairLengthItem, HairLengthName, DefaultHairLength, 0, 280, 1);
  AddTrack(TailBendItem, TailBendName, DefaultTailBend, -100, 100, 1);
  AddTrack(TailDroopItem, TailDroopName, DefaultTailDroop, 0, 200, 1);

  AddGroup(ColorGroup, '色', 1);
  RegisterColor(BodyColorItem, BodyColorName, DefaultBodyColor);
  RegisterColor(AccentColorItem, AccentColorName, DefaultAccentColor);
  RegisterColor(FurColorItem, FurColorName, DefaultFurColor);
  RegisterColor(AngelHaloColorItem, HeadColorName, DefaultAngelHaloColor);
  RegisterColor(AngelWingColorItem, BackColorName, DefaultAngelWingColor);
  RegisterColor(FairyFlowerColorItem, FairyFlowerColorName, DefaultFairyFlowerColor);
  RegisterColor(FairyWingColorItem, FairyWingColorName, DefaultFairyWingColor);

  // 旧ホストで後続項目の登録に影響しないよう、非表示条件は最後に置く。
  AddHideRule(EarBaseCurveHideRule, EarBaseCurveName, PartName, HIDE_RULE_NOT_EQUAL, PartHead);
  AddHideRule(HairLengthHideRule, HairLengthName, PartName, HIDE_RULE_NOT_EQUAL, PartHead);
  for Part := Low(SpacingHideRules) to High(SpacingHideRules) do
    AddHideRule(SpacingHideRules[Part], SpacingName, PartName, HIDE_RULE_EQUAL, Part);
  AddHideRule(AccentColorHideRule, AccentColorName, PartName, HIDE_RULE_EQUAL, PartTail);
  AddHideRule(WhiskerAccentHideRule, AccentColorName, PartName, HIDE_RULE_EQUAL, PartWhiskers);
  AddHideRule(FurColorHideRule, FurColorName, PartName, HIDE_RULE_NOT_EQUAL, PartHead);
  AddHideRule(TailBendHideRule, TailBendName, PartName, HIDE_RULE_NOT_EQUAL, PartTail);
  AddHideRule(TailDroopHideRule, TailDroopName, PartName, HIDE_RULE_NOT_EQUAL, PartTail);
  AddHideRule(NonCatBaseCurveRule, EarBaseCurveName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesCat);
  AddHideRule(NonCatHairLengthRule, HairLengthName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesCat);
  AddHideRule(NonCatAccentRule, AccentColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesCat);
  AddHideRule(NonCatFurRule, FurColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesCat);
  AddHideRule(AngelBodyColorRule, BodyColorName, SpeciesName, HIDE_RULE_EQUAL, SpeciesAngel);
  AddHideRule(NonAngelHeadColorRule, HeadColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesAngel);
  AddHideRule(NonHeadColorRule, HeadColorName, PartName, HIDE_RULE_NOT_EQUAL, PartHead);
  AddHideRule(NonAngelBackColorRule, BackColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesAngel);
  AddHideRule(NonBackColorRule, BackColorName, PartName, HIDE_RULE_NOT_EQUAL, PartBack);
  AddHideRule(FairyBodyColorRule, BodyColorName, SpeciesName, HIDE_RULE_EQUAL, SpeciesFairy);
  AddHideRule(NonFairyFlowerColorRule, FairyFlowerColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesFairy);
  AddHideRule(NonFairyHeadColorRule, FairyFlowerColorName, PartName, HIDE_RULE_NOT_EQUAL, PartHead);
  AddHideRule(NonFairyWingColorRule, FairyWingColorName, SpeciesName, HIDE_RULE_NOT_EQUAL, SpeciesFairy);
  AddHideRule(NonFairyBackColorRule, FairyWingColorName, PartName, HIDE_RULE_NOT_EQUAL, PartBack);
end;

function TrackValue(const Item: TFILTER_ITEM_TRACK; Fallback: Single): Single;
begin
  if IsNan(Item.Value) or IsInfinite(Item.Value) then Exit(Fallback);
  Result := EnsureRange(Item.Value, Item.S, Item.E);
end;

function ColorValue(const Item: TFILTER_ITEM_COLOR): Cardinal;
begin
  Result := (Cardinal(Item.R) shl 16) or (Cardinal(Item.G) shl 8) or Item.B;
end;

function ReadAnimalCosplaySettings: TAnimalCosplaySettings;
begin
  Result := Default(TAnimalCosplaySettings);
  Result.Species := SpeciesItem.Value;
  Result.Part := PartItem.Value;
  Result.Style := EnsureRange(StyleItem.Value, StyleReal, StyleAnime);
  Result.BodyScale := TrackValue(BodyScaleItem, DefaultScale);
  Result.RotationX := TrackValue(RotationXItem, 0);
  Result.RotationY := TrackValue(RotationYItem, 0);
  Result.RotationZ := TrackValue(RotationZItem, 0);
  Result.Spacing := TrackValue(SpacingItem, DefaultSpacing);
  Result.Width := TrackValue(WidthItem, DefaultScale);
  Result.Height := TrackValue(HeightItem, DefaultScale);
  Result.Thickness := TrackValue(ThicknessItem, DefaultScale);
  Result.EarBaseCurve := TrackValue(EarBaseCurveItem, 0);
  Result.HairLength := TrackValue(HairLengthItem, DefaultHairLength);
  Result.TailBend := TrackValue(TailBendItem, DefaultTailBend);
  Result.TailDroop := TrackValue(TailDroopItem, DefaultTailDroop);
  Result.BodyColor := ColorValue(BodyColorItem);
  Result.AccentColor := ColorValue(AccentColorItem);
  Result.FurColor := ColorValue(FurColorItem);
  case Result.Species of
    SpeciesAngel:
      case Result.Part of
        PartHead: Result.BodyColor := ColorValue(AngelHaloColorItem);
        PartBack: Result.BodyColor := ColorValue(AngelWingColorItem);
      end;
    SpeciesFairy:
      case Result.Part of
        PartHead: Result.BodyColor := ColorValue(FairyFlowerColorItem);
        PartBack: Result.BodyColor := ColorValue(FairyWingColorItem);
      end;
  end;
end;

end.
