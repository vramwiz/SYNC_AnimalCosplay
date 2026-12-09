unit AnimalCosplay_CatWhiskers;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 頬から先細りのヒゲを伸ばし、左右一組の立体メッシュを作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 左右の頬の中点を原点とし、各頬から外側へ伸びるヒゲを返す。
function BuildCatWhiskers(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  CurveSteps = 24;
  Sides = 8;
  CheekSpacingScale = 0.475;
  FrontAxis: TVec3 = (X:0; Y:0; Z:-1);

  // 右の頬を基準にした輪郭。先端へ向けて顔の奥側にもわずかに回り込む。
  Curves: array[0..2] of TCubicBezier = (
    ((X:0; Y:-8; Z:0), (X:29; Y:-12; Z:1), (X:67; Y:-39; Z:5), (X:98; Y:-34; Z:9)),
    ((X:4; Y:0; Z:1), (X:39; Y:-3; Z:2), (X:76; Y:-6; Z:6), (X:111; Y:0; Z:12)),
    ((X:0; Y:8; Z:0), (X:29; Y:12; Z:1), (X:64; Y:18; Z:6), (X:93; Y:29; Z:10)));

function StrandVertex(const Position, Normal: TVec3; OutlineWeight: Single): TSurfaceVertex;
begin
  Result.Position := Position;
  Result.Normal := Normal;
  Result.Occlusion := 0;
  Result.FurDetail := 0;
  Result.OutlineWeight := OutlineWeight;
end;

procedure BuildStrand(var Mesh: TAnimalMeshBuilder; const Path: TCubicBezier; Color: Cardinal);
const
  RootRadius = 1.65;
var
  Rings: array[0..CurveSteps-1, 0..Sides-1] of TSurfaceVertex;
  D, Along, U, V, N, Center: TVec3;
  Tip, Root, A, B: TSurfaceVertex;
  I, J, Next: Integer;
  T, S, C: Double;
  Radius, OutlineWeight: Single;
begin
  for I := 0 to CurveSteps-1 do
  begin
    T := I/CurveSteps;
    Center := BezierPoint(Path, T);
    D := Subtract(BezierPoint(Path, (I+1)/CurveSteps),
      BezierPoint(Path, Max(0, I-1)/CurveSteps));
    Along := Normalize(D);
    U := Normalize(Subtract(FrontAxis, Scale(Along, Dot(FrontAxis, Along))));
    V := Cross(Along, U);
    Radius := RootRadius*Power(1-T, 0.76);
    // 細いヒゲに通常の幅で縁を付けると線が太くなりすぎるため、先端まで細める。
    OutlineWeight := 0.13*Radius/RootRadius;
    for J := 0 to Sides-1 do
    begin
      SinCos(2*Pi*J/Sides, S, C);
      N := Normalize(Add(Scale(U, C), Scale(V, S)));
      Rings[I,J] := StrandVertex(Add(Center, Scale(N, Radius)), N, OutlineWeight);
    end;
  end;

  Root := StrandVertex(Path[0], Normalize(Subtract(Path[0], Path[1])), 0);
  Tip := StrandVertex(Path[3], Normalize(Subtract(Path[3], Path[2])), 0);
  for J := 0 to Sides-1 do
  begin
    Next := (J+1) mod Sides;
    A := StrandVertex(Rings[0,J].Position, Root.Normal, Rings[0,J].OutlineWeight);
    B := StrandVertex(Rings[0,Next].Position, Root.Normal, Rings[0,Next].OutlineWeight);
    Mesh.Triangle(Root, A, B, Color, True);
    for I := 0 to CurveSteps-2 do
    begin
      Mesh.Triangle(Rings[I,J], Rings[I+1,J], Rings[I+1,Next], Color, True);
      Mesh.Triangle(Rings[I,J], Rings[I+1,Next], Rings[I,Next], Color, True);
    end;
    Mesh.Triangle(Tip, Rings[CurveSteps-1,J], Rings[CurveSteps-1,Next], Color, True);
  end;
end;

function BuildCatWhiskers(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Cheeks: TAnimalCosplaySettings;
  Path: TCubicBezier;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Cheeks := Settings;
  // 左右間隔を、耳より内側にある頬の付け位置へ換算する。
  Cheeks.Spacing := Settings.Spacing*CheekSpacingScale;
  Mesh.Init(Cheeks, True);
  for Path in Curves do
    BuildStrand(Mesh, Path, Settings.BodyColor);
  Result := Mesh.Finish;
end;

end.