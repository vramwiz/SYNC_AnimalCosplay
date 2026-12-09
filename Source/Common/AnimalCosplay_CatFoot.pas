unit AnimalCosplay_CatFoot;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 履き口と丸いつま先を持つ猫のブーツを組み立て、足裏のくぼみに肉球を配置する。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 足首を原点として片足を返す。初期のつま先は手前、肉球は下を向く。
function BuildCatFoot(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  CuffCenterZ = 8;
  FootCenterZ = -22;
  SoleY = 68;
  Sides = 64;
  PadSides = 28;
  PadRings = 7;
  PadSink = 0.55;

type
  TBootSection = record
    Y, Size, FootBlend: Single;
  end;
  TSolePad = record
    X, Z, WidthRadius, DepthRadius, Angle, Height: Single;
  end;

const
  // 足首側から外皮をたどり、接地する縁から引っ込んだ足裏へつなぐ。
  BootSections: array[0..21] of TBootSection = (
    (Y:10; Size:0.29; FootBlend:0),
    (Y:9; Size:0.61; FootBlend:0),
    (Y:4; Size:0.76; FootBlend:0),
    (Y:-1; Size:0.83; FootBlend:0),
    (Y:-2; Size:0.95; FootBlend:0),
    (Y:0; Size:1.04; FootBlend:0),
    (Y:7; Size:1.08; FootBlend:0),
    (Y:15; Size:1.01; FootBlend:0),
    (Y:23; Size:0.97; FootBlend:0.07),
    (Y:33; Size:0.98; FootBlend:0.25),
    (Y:43; Size:1.00; FootBlend:0.55),
    (Y:53; Size:1.02; FootBlend:0.86),
    (Y:61; Size:1.01; FootBlend:1),
    (Y:66; Size:0.99; FootBlend:1),
    (Y:70; Size:0.95; FootBlend:1),
    (Y:72.2; Size:0.90; FootBlend:1),
    (Y:72.2; Size:0.84; FootBlend:1),
    (Y:69.2; Size:0.81; FootBlend:1),
    (Y:SoleY; Size:0.77; FootBlend:1),
    (Y:SoleY; Size:0.62; FootBlend:1),
    (Y:SoleY; Size:0.36; FootBlend:1),
    (Y:SoleY; Size:0.16; FootBlend:1));

  // 指四つ、中央、かかと。高さは接地する縁の内側に収める。
  SolePads: array[0..5] of TSolePad = (
    (X:-27; Z:-48; WidthRadius:7.3; DepthRadius:8.5; Angle:-20; Height:2.8),
    (X:-10; Z:-58; WidthRadius:8.4; DepthRadius:9.8; Angle:-8; Height:3.1),
    (X:10; Z:-59; WidthRadius:8.6; DepthRadius:10.4; Angle:8; Height:3.1),
    (X:29; Z:-50; WidthRadius:7.8; DepthRadius:9.3; Angle:19; Height:2.8),
    (X:0; Z:-25; WidthRadius:24; DepthRadius:13; Angle:0; Height:3.6),
    (X:0; Z:9; WidthRadius:14.0; DepthRadius:7.5; Angle:0; Height:2.6));

function FootVertex(const P, N: TVec3; MirrorSign, Detail,
  OutlineWeight: Single): TSurfaceVertex;
begin
  Result.Position := Vec(P.X*MirrorSign, P.Y, P.Z);
  Result.Normal := Vec(N.X*MirrorSign, N.Y, N.Z);
  Result.Occlusion := 0;
  Result.FurDetail := Detail;
  Result.OutlineWeight := OutlineWeight;
end;

function Footprint(S, C: Double): TVec3;
var
  Toe, Heel, X, Depth: Single;
begin
  Toe := Max(0, -S);
  Heel := Max(0, S);
  X := (50 + 11*Toe - 4*Heel)*C + 2.8*Sqr(Toe);
  // つま先に浅い丸みの谷を入れ、グローブと同じ柔らかい輪郭にする。
  Depth := 65*Heel - 67*Toe - 2.5*Sqr(Toe)*Cos(2*Pi*(X-10)/23);
  Result := Vec(X, 0, Depth);
end;

procedure BuildBoot(var Mesh: TAnimalMeshBuilder; MirrorSign: Single; Color: Cardinal);
var
  Positions: array[Low(BootSections)..High(BootSections), 0..Sides-1] of TVec3;
  Surface: array[Low(BootSections)..High(BootSections), 0..Sides-1] of TSurfaceVertex;
  Entry, Sole: TSurfaceVertex;
  I, J, Prev, Next: Integer;
  S, C: Double;
  Boot, Cuff, Foot: TVec3;
  A, B, N, P: TVec3;
  CenterZ, Detail, OutlineWeight: Single;
  Section: TBootSection;
  Liner, Material: Cardinal;
begin
  Liner := (Color and $FEFEFE) shr 1;
  Entry := FootVertex(Vec(0, 10, CuffCenterZ), Vec(0, -1, 0), MirrorSign, 0, 0);
  Sole := FootVertex(Vec(0, SoleY, FootCenterZ), Vec(0, 1, 0), MirrorSign, 0, 0);

  for J := 0 to Sides-1 do
  begin
    SinCos(2*Pi*J/Sides, S, C);
    Cuff := Vec(35*C, 0, 29*S);
    Foot := Footprint(S, C);
    for I := Low(BootSections) to High(BootSections) do
    begin
      Section := BootSections[I];
      CenterZ := CuffCenterZ + (FootCenterZ-CuffCenterZ)*Section.FootBlend;
      Boot := Scale(Add(Cuff, Scale(Subtract(Foot, Cuff), Section.FootBlend)), Section.Size);
      Positions[I,J] := Vec(Boot.X, Section.Y, CenterZ+Boot.Z);
    end;
  end;

  for I := Low(BootSections) to High(BootSections) do
    for J := 0 to Sides-1 do
    begin
      Prev := (J+Sides-1) mod Sides;
      Next := (J+1) mod Sides;
      A := Entry.Position;
      B := Sole.Position;
      if I > Low(BootSections) then A := Positions[I-1,J];
      if I < High(BootSections) then B := Positions[I+1,J];
      P := Positions[I,J];
      N := Normalize(Cross(Subtract(B, A), Subtract(Positions[I,Next], Positions[I,Prev])));
      Detail := 0.032*Sin(1.7*P.X+0.29*P.Z) + 0.022*Cos(1.18*P.Y-0.68*P.Z);
      OutlineWeight := 1;
      if (I < 4) or (I > 16) then OutlineWeight := 0;
      Surface[I,J] := FootVertex(P, N, MirrorSign, Detail, OutlineWeight);
    end;

  for J := 0 to Sides-1 do
  begin
    Next := (J+1) mod Sides;
    Mesh.Triangle(Entry, Surface[0,J], Surface[0,Next], Liner);
    for I := Low(BootSections) to High(BootSections)-1 do
    begin
      Material := Color;
      if I < 2 then Material := Liner;
      Mesh.Triangle(Surface[I,J], Surface[I+1,J], Surface[I+1,Next], Material);
      Mesh.Triangle(Surface[I,J], Surface[I+1,Next], Surface[I,Next], Material);
    end;
    Mesh.Triangle(Sole, Surface[High(BootSections),Next], Surface[High(BootSections),J], Color);
  end;
end;

procedure BuildSolePad(var Mesh: TAnimalMeshBuilder; const Pad: TSolePad;
  MirrorSign: Single; Color: Cardinal);
var
  Surface: array[1..PadRings, 0..PadSides-1] of TSurfaceVertex;
  Top: TSurfaceVertex;
  I, J, Next: Integer;
  S, C, RotateSin, RotateCos, Radial, Up: Double;
  X, Z, NX, NZ: Single;
  P, N: TVec3;
begin
  SinCos(DegToRad(Pad.Angle), RotateSin, RotateCos);
  Top := FootVertex(Vec(Pad.X, SoleY-PadSink+Pad.Height, Pad.Z),
    Vec(0, 1, 0), MirrorSign, 0, 0);
  for I := 1 to PadRings do
  begin
    SinCos(Pi*I/(2*PadRings), Radial, Up);
    for J := 0 to PadSides-1 do
    begin
      SinCos(2*Pi*J/PadSides, S, C);
      X := Pad.WidthRadius*C*Radial;
      Z := Pad.DepthRadius*S*Radial;
      NX := C*Radial/Pad.WidthRadius;
      NZ := S*Radial/Pad.DepthRadius;
      P := Vec(Pad.X+X*RotateCos-Z*RotateSin, SoleY-PadSink+Pad.Height*Up,
        Pad.Z+X*RotateSin+Z*RotateCos);
      N := Normalize(Vec(NX*RotateCos-NZ*RotateSin, Up/Pad.Height, NX*RotateSin+NZ*RotateCos));
      Surface[I,J] := FootVertex(P, N, MirrorSign, 0, 0);
    end;
  end;

  for J := 0 to PadSides-1 do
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

function BuildCatFoot(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Pad: TSolePad;
  MirrorSign: Single;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, False);
  MirrorSign := 1;
  if Settings.Part = PartFootLeft then MirrorSign := -1;
  BuildBoot(Mesh, MirrorSign, Settings.BodyColor);
  for Pad in SolePads do
    BuildSolePad(Mesh, Pad, MirrorSign, Settings.AccentColor);
  Result := Mesh.Finish;
end;

end.