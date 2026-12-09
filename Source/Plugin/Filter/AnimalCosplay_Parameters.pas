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
  PartName = '部位';
  EarBaseCurveName = '付け根カーブ';
  HairLengthName = '耳毛の長さ';
  TailBendName = '左右カーブ';
  TailDroopName = '先端の垂れ';
  SpacingName = '左右間隔';
  AccentColorName = '補助色';
  FurColorName = '毛色';
  SpeciesOptions: array[0..1] of TFILTER_ITEM_SELECT_ITEM = (
    (Name: '猫'; Value: SpeciesCat), (Name: nil; Value: 0));
  PartOptions: array[0..7] of TFILTER_ITEM_SELECT_ITEM = (
    (Name: '耳'; Value: PartEar), (Name: '尻尾'; Value: PartTail),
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
  EarBaseCurveHideRule, HairLengthHideRule: TFILTER_ITEM_HIDE_RULE;
  SpacingHideRules: array[PartTail..PartFootLeft] of TFILTER_ITEM_HIDE_RULE;
  AccentColorHideRule, WhiskerAccentHideRule, FurColorHideRule: TFILTER_ITEM_HIDE_RULE;
  TailBendHideRule, TailDroopHideRule: TFILTER_ITEM_HIDE_RULE;

procedure RegisterColor(var Item: TFILTER_ITEM_COLOR; Name: PWideChar; RGB: Cardinal);
begin
  AddColor(Item, Name, Byte(RGB and $FF), Byte((RGB shr 8) and $FF), Byte(RGB shr 16));
end;

procedure RegisterAnimalCosplayParameters;
var
  Part: Integer;
begin
  AddSelect(SpeciesItem, '種類', SpeciesCat, @SpeciesOptions[0]);
  AddSelect(PartItem, PartName, PartEar, @PartOptions[0]);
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
  RegisterColor(BodyColorItem, '本体色', DefaultBodyColor);
  RegisterColor(AccentColorItem, AccentColorName, DefaultAccentColor);
  RegisterColor(FurColorItem, FurColorName, DefaultFurColor);

  // 旧ホストで後続項目の登録に影響しないよう、非表示条件は最後に置く。
  AddHideRule(EarBaseCurveHideRule, EarBaseCurveName, PartName, HIDE_RULE_NOT_EQUAL, PartEar);
  AddHideRule(HairLengthHideRule, HairLengthName, PartName, HIDE_RULE_NOT_EQUAL, PartEar);
  for Part := Low(SpacingHideRules) to High(SpacingHideRules) do
    AddHideRule(SpacingHideRules[Part], SpacingName, PartName, HIDE_RULE_EQUAL, Part);
  AddHideRule(AccentColorHideRule, AccentColorName, PartName, HIDE_RULE_EQUAL, PartTail);
  AddHideRule(WhiskerAccentHideRule, AccentColorName, PartName, HIDE_RULE_EQUAL, PartWhiskers);
  AddHideRule(FurColorHideRule, FurColorName, PartName, HIDE_RULE_NOT_EQUAL, PartEar);
  AddHideRule(TailBendHideRule, TailBendName, PartName, HIDE_RULE_NOT_EQUAL, PartTail);
  AddHideRule(TailDroopHideRule, TailDroopName, PartName, HIDE_RULE_NOT_EQUAL, PartTail);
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
end;

end.
