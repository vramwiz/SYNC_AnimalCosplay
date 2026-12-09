unit AnimalCosplay_CatPaw;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 丸い指を持つグローブの外皮と、手のひら側の肉球を一つの部位として作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 肉球を手前に向け、手首側の中央を原点とする片手のメッシュを返す。
function BuildCatPaw(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  PalmY = -66;
  EdgeSteps = 8;
  ShellHalfSteps = 14;
  ShellLastRing = 2*ShellHalfSteps-1;
  PadRings = 6;
  PadSides = 36;
  PadSink = 0.65;

type
  TPawPadOutline = array[0..PadSides-1] of TVec3;
  TToePad = record
    X, Y, WidthRadius, HeightRadius, Angle: Single;
  end;

const
  // 掌を正面に向けた右手。画面右側に親指の丸みがあり、左手は鏡像にする。
  GloveCurve: array[0..13] of TCubicBezier = (
    ((X:0; Y:4), (X:-15; Y:4), (X:-33; Y:5), (X:-38; Y:2)),
    ((X:-38; Y:2), (X:-46; Y:-2), (X:-40; Y:-17), (X:-44; Y:-26)),
    ((X:-44; Y:-26), (X:-48; Y:-40), (X:-51; Y:-58), (X:-51; Y:-77)),
    ((X:-51; Y:-77), (X:-53; Y:-86), (X:-61; Y:-103), (X:-53; Y:-114)),
    ((X:-53; Y:-114), (X:-44; Y:-127), (X:-34; Y:-114), (X:-26; Y:-107)),
    ((X:-26; Y:-107), (X:-28; Y:-120), (X:-30; Y:-145), (X:-15; Y:-147)),
    ((X:-15; Y:-147), (X:-1; Y:-148), (X:5; Y:-135), (X:5; Y:-119)),
    ((X:5; Y:-119), (X:8; Y:-134), (X:21; Y:-145), (X:31; Y:-137)),
    ((X:31; Y:-137), (X:44; Y:-129), (X:45; Y:-109), (X:40; Y:-91)),
    ((X:40; Y:-91), (X:49; Y:-94), (X:63; Y:-98), (X:66; Y:-85)),
    ((X:66; Y:-85), (X:69; Y:-74), (X:59; Y:-63), (X:49; Y:-57)),
    ((X:49; Y:-57), (X:46; Y:-45), (X:47; Y:-37), (X:43; Y:-29)),
    ((X:43; Y:-29), (X:38; Y:-19), (X:45; Y:-3), (X:37; Y:2)),
    ((X:37; Y:2), (X:28; Y:6), (X:14; Y:4), (X:0; Y:4)));

  PalmPadCurve: array[0..5] of TCubicBezier = (
    ((X:0; Y:-86), (X:15; Y:-88), (X:29; Y:-74), (X:32; Y:-63)),
    ((X:32; Y:-63), (X:34; Y:-48), (X:22; Y:-42), (X:9; Y:-43)),
    ((X:9; Y:-43), (X:4; Y:-43), (X:3; Y:-46), (X:-1; Y:-46)),
    ((X:-1; Y:-46), (X:-5; Y:-46), (X:-10; Y:-42), (X:-17; Y:-45)),
    ((X:-17; Y:-45), (X:-27; Y:-47), (X:-33; Y:-54), (X:-31; Y:-63)),
    ((X:-31; Y:-63), (X:-28; Y:-75), (X:-15; Y:-85), (X:0; Y:-86)));

  Toes: array[0..3] of TToePad = (
    (X:-39.5; Y:-103.5; WidthRadius:9.7; HeightRadius:12.5; Angle:-16),
    (X:-13; Y:-127.5; WidthRadius:11.6; HeightRadius:14; Angle:-6),
    (X:23; Y:-121; WidthRadius:11; HeightRadius:13.5; Angle:13),
    (X:48.5; Y:-83; WidthRadius:7.8; HeightRadius:10.2; Angle:22));

  GloveSides = (High(GloveCurve)+1)*EdgeSteps;
  PalmPadSteps = PadSides div (High(PalmPadCurve)+1);

type
  TGloveOutline = array[0..GloveSides-1] of TVec3;

function HalfDepth(Y: Single): Single;
var
  T: Single;
begin
  T := EnsureRange((-Y-8)/38, 0, 1);
  Result := 17.5 + 6*T*T*(3-2*T);
end;

function GloveDepth(const Point: TVec3; Radial: Single): Single;
var
  Palm, Edge, Blend: Single;
begin
  // 掌の膨らみは滑らかな楕円面にし、指の凹凸を輪郭付近へ徐々に反映する。
  Palm := Sqrt(Max(0, 1-Sqr(Point.X/72)-Sqr((Point.Y-PalmY)/97)));
  Edge := Sqrt(Max(0, 1-Sqr(Radial)));
  Blend := EnsureRange((Radial-0.58)/0.39, 0, 1);
  Blend := Sqr(Blend)*(3-2*Blend);
  Result := HalfDepth(Point.Y)*(Palm+(Edge-Palm)*Blend);
end;

function PawVertex(const Position, Normal: TVec3;
  MirrorX: Boolean; Detail, OutlineWeight: Single): TSurfaceVertex;
begin
  Result.Position := Position;
  Result.Normal := Normal;
  if MirrorX then
  begin
    Result.Position.X := -Position.X;
    Result.Normal.X := -Normal.X;
  end;
  Result.Occlusion := 0;
  Result.FurDetail := Detail;
  Result.OutlineWeight := OutlineWeight;
end;

procedure BuildGlove(var Mesh: TAnimalMeshBuilder; const Outline: TGloveOutline;
  MirrorX: Boolean; Color: Cardinal);
var
  Positions: array[1..ShellLastRing, 0..GloveSides-1] of TVec3;
  Surface: array[1..ShellLastRing, 0..GloveSides-1] of TSurfaceVertex;
  Front, Back: TSurfaceVertex;
  A, B, N, P, Tangent: TVec3;
  I, J, Prev, Next: Integer;
  Radial, StrokeWeight, Texture: Single;
begin
  Front := PawVertex(Vec(0, PalmY, -HalfDepth(PalmY)), Vec(0, 0, -1), MirrorX, 0, 1);
  Back := PawVertex(Vec(0, PalmY, HalfDepth(PalmY)), Vec(0, 0, 1), MirrorX, 0, 1);

  for I := 1 to ShellLastRing do
  begin
    Radial := Sin(Pi*I/(2*ShellHalfSteps));
    for J := 0 to High(Outline) do
    begin
      P := Vec(Outline[J].X*Radial, PalmY+(Outline[J].Y-PalmY)*Radial, 0);
      P.Z := GloveDepth(P, Radial);
      if I <= ShellHalfSteps then P.Z := -P.Z;
      Positions[I,J] := P;
    end;
  end;

  for I := 1 to ShellLastRing do
  begin
    // 掌の正面に縁取りが回り込まないよう、外周に向けて線の幅を増やす。
    StrokeWeight := 1;
    if I < ShellHalfSteps then
    begin
      Radial := Sin(Pi*I/(2*ShellHalfSteps));
      StrokeWeight := EnsureRange((Radial-0.74)/0.26, 0, 1);
      StrokeWeight := Sqr(StrokeWeight)*(3-2*StrokeWeight);
    end;
    for J := 0 to High(Outline) do
    begin
      Prev := (J+GloveSides-1) mod GloveSides;
      Next := (J+1) mod GloveSides;
      A := Front.Position;
      B := Back.Position;
      if I > 1 then A := Positions[I-1,J];
      if I < ShellLastRing then B := Positions[I+1,J];
      P := Positions[I,J];
      Tangent := Subtract(Positions[I,Next], Positions[I,Prev]);
      N := Normalize(Cross(Tangent, Subtract(B, A)));
      Texture := 0.042*Sin(1.8*P.X+0.23*P.Y) + 0.028*Sin(0.41*P.Y-0.93*P.X+1.4*P.Z);
      Surface[I,J] := PawVertex(P, N, MirrorX, Texture, StrokeWeight);
    end;
  end;

  for J := 0 to High(Outline) do
  begin
    Next := (J+1) mod GloveSides;
    Mesh.Triangle(Front, Surface[1,J], Surface[1,Next], Color);
    for I := 1 to ShellLastRing-1 do
    begin
      Mesh.Triangle(Surface[I,J], Surface[I+1,J], Surface[I+1,Next], Color);
      Mesh.Triangle(Surface[I,J], Surface[I+1,Next], Surface[I,Next], Color);
    end;
    Mesh.Triangle(Back, Surface[ShellLastRing,Next], Surface[ShellLastRing,J], Color);
  end;
end;

function CrossXY(const A, B: TVec3): Single;
begin
  Result := A.X*B.Y-A.Y*B.X;
end;

function GloveFront(const Outline: TGloveOutline; const Point: TVec3): Single;
var
  A, B, Ray: TVec3;
  J: Integer;
  Radial: Single;
begin
  // 中心から肉球の座標へ伸ばした線と、外皮の輪郭の交点から表面の深さを求める。
  Ray := Vec(Point.X, Point.Y-PalmY, 0);
  A := Vec(Outline[High(Outline)].X, Outline[High(Outline)].Y-PalmY, 0);
  for J := 0 to High(Outline) do
  begin
    B := Vec(Outline[J].X, Outline[J].Y-PalmY, 0);
    if (CrossXY(A, Ray) >= 0) and (CrossXY(Ray, B) >= 0) then
    begin
      Radial := EnsureRange(CrossXY(Ray, Subtract(B, A))/CrossXY(A, B), 0, 1);
      Exit(-GloveDepth(Point, Radial));
    end;
    A := B;
  end;
  Result := 0;
end;

procedure BuildPad(var Mesh: TAnimalMeshBuilder; const Glove: TGloveOutline;
  const Edge: TPawPadOutline; const Center: TVec3; Height: Single;
  MirrorX: Boolean; Color: Cardinal);
var
  Positions: array[1..PadRings, 0..PadSides-1] of TVec3;
  Surface: array[1..PadRings, 0..PadSides-1] of TSurfaceVertex;
  Top: TSurfaceVertex;
  A, B, N, P, Tip, Tangent: TVec3;
  I, J, Prev, Next: Integer;
  Radius, Dome: Single;
begin
  Tip := Center;
  Tip.Z := GloveFront(Glove, Center)+PadSink-Height;
  for I := 1 to PadRings do
  begin
    Radius := I/PadRings;
    Dome := Height*(1-Sqr(Radius));
    for J := 0 to High(Edge) do
    begin
      P := Add(Center, Scale(Subtract(Edge[J], Center), Radius));
      // 外周を外皮に沈め、肉球の根元に隙間が開かないようにする。
      P.Z := GloveFront(Glove, P)+PadSink-Dome;
      Positions[I,J] := P;
    end;
  end;

  N := Normalize(Cross(Subtract(Positions[1,PadSides div 4], Positions[1,3*PadSides div 4]),
    Subtract(Positions[1,0], Positions[1,PadSides div 2])));
  Top := PawVertex(Tip, N, MirrorX, 0, 0);
  for I := 1 to PadRings do
    for J := 0 to High(Edge) do
    begin
      Prev := (J+PadSides-1) mod PadSides;
      Next := (J+1) mod PadSides;
      A := Tip;
      B := Positions[I,J];
      if I > 1 then A := Positions[I-1,J];
      if I < PadRings then B := Positions[I+1,J];
      Tangent := Subtract(Positions[I,Next], Positions[I,Prev]);
      N := Normalize(Cross(Tangent, Subtract(B, A)));
      Surface[I,J] := PawVertex(Positions[I,J], N, MirrorX, 0, 0);
    end;

  for J := 0 to High(Edge) do
  begin
    Next := (J+1) mod PadSides;
    Mesh.Triangle(Top, Surface[1,J], Surface[1,Next], Color);
    for I := 1 to PadRings-1 do
    begin
      Mesh.Triangle(Surface[I,J], Surface[I+1,J], Surface[I+1,Next], Color);
      Mesh.Triangle(Surface[I,J], Surface[I+1,Next], Surface[I,Next], Color);
    end;
  end;
end;

function BuildCatPaw(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Glove: TGloveOutline;
  Pad: TPawPadOutline;
  Toe: TToePad;
  RotateSin, RotateCos, SinA, CosA: Double;
  U, V: Single;
  J: Integer;
  MirrorX: Boolean;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, False);
  MirrorX := Settings.Part = PartHandLeft;

  for J := 0 to High(Glove) do
    Glove[J] := BezierPoint(GloveCurve[J div EdgeSteps], (J mod EdgeSteps)/EdgeSteps);
  BuildGlove(Mesh, Glove, MirrorX, Settings.BodyColor);

  for J := 0 to High(Pad) do
    Pad[J] := BezierPoint(PalmPadCurve[J div PalmPadSteps], (J mod PalmPadSteps)/PalmPadSteps);
  BuildPad(Mesh, Glove, Pad, Vec(0, -63, 0), 5.7, MirrorX, Settings.AccentColor);

  for Toe in Toes do
  begin
    SinCos(DegToRad(Toe.Angle), RotateSin, RotateCos);
    for J := 0 to High(Pad) do
    begin
      SinCos(2*Pi*J/PadSides, SinA, CosA);
      U := Toe.WidthRadius*CosA;
      V := Toe.HeightRadius*SinA;
      Pad[J] := Vec(Toe.X + U*RotateCos-V*RotateSin, Toe.Y + U*RotateSin+V*RotateCos, 0);
    end;
    BuildPad(Mesh, Glove, Pad, Vec(Toe.X, Toe.Y, 0), 3.6, MirrorX, Settings.AccentColor);
  end;
  Result := Mesh.Finish;
end;

end.
