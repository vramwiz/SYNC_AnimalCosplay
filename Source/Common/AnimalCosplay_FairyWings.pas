unit AnimalCosplay_FairyWings;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 薄い生地に細い筋模様を重ねた、上下二対の衣装用の羽を作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 背中の付け位置を原点として、左右に鏡像の羽を返す。
function BuildFairyWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

type
  TWingMaterial = record
    Tint, Rim, Pattern: Cardinal;
    PanelOpacity, RimOpacity, PatternOpacity: Single;
  end;

const
  WingSpacingScale = 0.125;
  OutlineSteps = 14;
  PatternSteps = 32;
  RadialSteps = 13;
  InnerRim = 0.968;
  UpperCenter: TVec3 = (X:79; Y:-47; Z:17);
  LowerCenter: TVec3 = (X:41; Y:41; Z:24);
  // 上羽は先端が斜めに上がり、下羽は短く丸い。
  UpperOutline: array[0..5] of TCubicBezier = (
    ((X:-3; Y:8), (X:13; Y:-6), (X:26; Y:-56), (X:64; Y:-84)),
    ((X:64;Y:-84), (X:103;Y:-112),(X:149;Y:-126),(X:181;Y:-133)),
    ((X:181;Y:-133),(X:186;Y:-134),(X:188;Y:-132),(X:184;Y:-125)),
    ((X:184;Y:-125),(X:169;Y:-99),(X:148;Y:-52),(X:117;Y:-25)),
    ((X:117;Y:-25),(X:94;Y:-4), (X:58;Y:22), (X:32;Y:23)),
    ((X:32; Y:23), (X:16; Y:24), (X:5; Y:18), (X:-3; Y:8)));
  LowerOutline: array[0..3] of TCubicBezier = (
    ((X:-2; Y:15), (X:16;Y:8), (X:49;Y:6), (X:72;Y:27)),
    ((X:72; Y:27), (X:94;Y:46),(X:92;Y:60),(X:74;Y:71)),
    ((X:74; Y:71), (X:53;Y:85),(X:29;Y:76),(X:20;Y:59)),
    ((X:20; Y:59), (X:12;Y:45),(X:8;Y:29), (X:-2;Y:15)));
  UpperPattern: array[0..5] of TCubicBezier = (
    ((X:3; Y:11), (X:63; Y:-22),(X:119; Y:-82),(X:177; Y:-124)),
    ((X:5; Y:12), (X:41; Y:10), (X:103; Y:-18),(X:133; Y:-50)),
    ((X:8; Y:6),  (X:26; Y:-14),(X:39; Y:-47), (X:63; Y:-72)),
    ((X:51;Y:-22),(X:66; Y:-53),(X:79; Y:-71), (X:108;Y:-101)),
    ((X:91;Y:-51),(X:113;Y:-58),(X:133;Y:-71), (X:158;Y:-91)),
    ((X:68;Y:-8), (X:84; Y:-23),(X:99; Y:-41), (X:103;Y:-61)));
  LowerPattern: array[0..3] of TCubicBezier = (
    ((X:6;Y:16), (X:34;Y:15),(X:62;Y:25),(X:82;Y:47)),
    ((X:6;Y:17), (X:36;Y:26),(X:63;Y:42),(X:73;Y:66)),
    ((X:5;Y:18), (X:27;Y:35),(X:32;Y:59),(X:47;Y:70)),
    ((X:37;Y:31),(X:46;Y:49),(X:59;Y:53),(X:60;Y:69)));

function MixColor(Color, Target: Cardinal; Amount: Single): Cardinal;
var
  Shift: Integer;
  A, B: Cardinal;
begin
  Result := 0;
  for Shift in [0, 8, 16] do
  begin
    A := (Color shr Shift) and $FF;
    B := (Target shr Shift) and $FF;
    Result := Result or (Cardinal(Round(A*(1-Amount)+B*Amount)) shl Shift);
  end;
end;

function WingVertex(const P: TVec3; BaseDepth, FaceSign, Offset, T: Single): TSurfaceVertex;
var
  Bow, BowAngle: Double;
begin
  BowAngle := 0.031*P.X+0.026*P.Y;
  Bow := 2.5*Sin(BowAngle);
  Result.Position := Vec(P.X, P.Y, BaseDepth+0.078*P.X+0.00046*Sqr(P.X)+
    0.021*P.Y+Bow + FaceSign*Offset);
  Result.Normal := Normalize(Scale(Vec(-0.078-0.00092*P.X-0.0775*Cos(BowAngle),
    -0.021-0.065*Cos(BowAngle), 1), FaceSign));
  Result.Occlusion := 0.07*Sqr(1-T);
  Result.FurDetail := 0.035*Sin(0.09*P.X+0.13*P.Y);
  if FaceSign > 0 then
    Result.FurDetail := Result.FurDetail + 0.21;
  Result.OutlineWeight := 0;
end;

procedure AddPattern(var Mesh: TAnimalMeshBuilder; const Curve: TCubicBezier;
  BaseDepth, FaceSign, Width: Single; const Material: TWingMaterial);
var
  I: Integer;
  T: Single;
  PrevLeft, PrevRight, Left, Right: TSurfaceVertex;
  P, A, B, Side: TVec3;
begin
  for I := 0 to PatternSteps do
  begin
    T := I/PatternSteps;
    P := BezierPoint(Curve, T);
    A := BezierPoint(Curve, Max(0, T-0.01));
    B := BezierPoint(Curve, Min(1, T+0.01));
    Side := Scale(Normalize(Vec(A.Y-B.Y, B.X-A.X, 0)), Width*(0.26+0.74*Sin(Pi*T)));
    Left := WingVertex(Add(P, Side), BaseDepth, FaceSign, 0.65, 1);
    Right := WingVertex(Subtract(P, Side), BaseDepth, FaceSign, 0.65, 1);
    if I > 0 then
    begin
      Mesh.Triangle(PrevLeft, Left, Right, Material.Pattern, False, Material.PatternOpacity);
      Mesh.Triangle(PrevLeft, Right, PrevRight, Material.Pattern, False, Material.PatternOpacity);
    end;
    PrevLeft := Left;
    PrevRight := Right;
  end;
end;

procedure AddWingPanel(var Mesh: TAnimalMeshBuilder; const Center: TVec3;
  const Outline, Pattern: array of TCubicBezier; const Material: TWingMaterial);
var
  Edge: TArray<TVec3>;
  Surface: array[1..RadialSteps+1] of TArray<TSurfaceVertex>;
  CenterVertex: TSurfaceVertex;
  I, J, Side, Next: Integer;
  R, FaceSign: Single;
  Tint: Cardinal;
  Opacity: Single;
begin
  SetLength(Edge, Length(Outline)*OutlineSteps);
  for J := 0 to High(Edge) do
    Edge[J] := BezierPoint(Outline[J div OutlineSteps], (J mod OutlineSteps)/OutlineSteps);
  for I := Low(Surface) to High(Surface) do
    SetLength(Surface[I], Length(Edge));

  // 生地の表と裏は同じ曲面を逆向きに描き、透過が二重に加算されないようにする。
  for Side := 0 to 1 do
  begin
    FaceSign := 2*Side-1;
    CenterVertex := WingVertex(Center, Center.Z, FaceSign, 0, 0);
    for I := Low(Surface) to High(Surface) do
    begin
      R := InnerRim*I/RadialSteps;
      if I = High(Surface) then R := 1;
      for J := 0 to High(Edge) do
        Surface[I][J] := WingVertex(Add(Center, Scale(Subtract(Edge[J], Center), R)),
          Center.Z, FaceSign, 0, R);
    end;

    for J := 0 to High(Edge) do
    begin
      Next := (J+1) mod Length(Edge);
      Mesh.Triangle(CenterVertex, Surface[1][J], Surface[1][Next], Material.Tint,
        False, Material.PanelOpacity);
      for I := Low(Surface) to High(Surface)-1 do
      begin
        Tint := Material.Tint;
        Opacity := Material.PanelOpacity;
        if I = RadialSteps then
        begin
          Tint := Material.Rim;
          Opacity := Material.RimOpacity;
        end;
        Mesh.Triangle(Surface[I][J], Surface[I+1][J], Surface[I+1][Next], Tint, False, Opacity);
        Mesh.Triangle(Surface[I][J], Surface[I+1][Next], Surface[I][Next], Tint, False, Opacity);
      end;
    end;
    for I := Low(Pattern) to High(Pattern) do
      AddPattern(Mesh, Pattern[I], Center.Z, FaceSign, 0.51, Material);
  end;
end;

function BuildFairyWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  WingSettings: TAnimalCosplaySettings;
  Material: TWingMaterial;
begin
  Mesh := Default(TAnimalMeshBuilder);
  WingSettings := Settings;
  WingSettings.Spacing := Settings.Spacing*WingSpacingScale;
  Mesh.Init(WingSettings, True);

  Material.Tint := Settings.BodyColor;
  Material.Rim := MixColor(Settings.BodyColor, $FFFFFF, 0.54);
  Material.Pattern := MixColor(Settings.BodyColor, $FFFFFF, 0.73);
  Material.PanelOpacity := 0.63;
  Material.RimOpacity := 0.93;
  Material.PatternOpacity := 0.59;
  case Settings.Style of
    StyleIllustration: Material.PanelOpacity := 0.75;
    StyleAnime:
      begin
        Material.Rim := MixColor(Settings.BodyColor, $273740, 0.65);
        Material.Pattern := MixColor(Settings.BodyColor, $516B65, 0.42);
        Material.PanelOpacity := 0.84;
      end;
  end;
  AddWingPanel(Mesh, LowerCenter, LowerOutline, LowerPattern, Material);
  AddWingPanel(Mesh, UpperCenter, UpperOutline, UpperPattern, Material);
  Result := Mesh.Finish;
end;

end.
