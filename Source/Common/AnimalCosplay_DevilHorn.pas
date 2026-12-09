unit AnimalCosplay_DevilHorn;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 悪魔の頭に装着する左右一対の角を、先細りの断面と細かな節で作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 左右の付け根の中点を原点とする、鏡像の角を返す。
function BuildDevilHorn(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  StepsPerSegment = 36;
  Sides = 20;
  DepthRatio = 0.92;
  BaseRadius = 22;
  FrontAxis: TVec3 = (X:0; Y:0; Z:-1);

  // 付け根から外へ張り出し、上へ戻る途中で内側に曲がる。
  HornPath: array[0..2] of TCubicBezier = (
    ((X:0; Y:0; Z:0), (X:16; Y:-8; Z:4), (X:31; Y:-27; Z:9), (X:31; Y:-54; Z:10)),
    ((X:31; Y:-54; Z:10), (X:31; Y:-81; Z:11), (X:8; Y:-103; Z:14), (X:-7; Y:-123; Z:15)),
    ((X:-7; Y:-123; Z:15), (X:-22; Y:-143; Z:16), (X:-23; Y:-155; Z:9), (X:-13; Y:-166; Z:4)));

  Steps = (High(HornPath)+1)*StepsPerSegment;

type
  THornSection = record
    Center: TVec3;
    Distance, Radius, Ridge: Single;
  end;

function HornVertex(const Position, Normal: TVec3; Detail, Occlusion,
  OutlineWeight: Single): TSurfaceVertex;
begin
  Result.Position := Position;
  Result.Normal := Normal;
  Result.Occlusion := Occlusion;
  Result.FurDetail := Detail;
  Result.OutlineWeight := OutlineWeight;
end;

function BuildDevilHorn(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Sections: array[0..Steps] of THornSection;
  Rings: array[0..Steps-1, 0..Sides-1] of TSurfaceVertex;
  I, J, Prev, Next, Corner: Integer;
  T, Phase, Angle, S, C: Double;
  RadiusSlope, Radius, Detail, Occlusion, OutlineWeight: Single;
  P, Delta, Along, U, V, N: TVec3;
  Root, Tip, A, B: TSurfaceVertex;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, True);
  for I := 0 to Steps-1 do
    Sections[I].Center := BezierPoint(HornPath[I div StepsPerSegment],
      (I mod StepsPerSegment)/StepsPerSegment);
  Sections[Steps].Center := HornPath[High(HornPath),3];

  Sections[0].Distance := 0;
  for I := 1 to Steps do
  begin
    Delta := Subtract(Sections[I].Center, Sections[I-1].Center);
    Sections[I].Distance := Sections[I-1].Distance + Sqrt(Dot(Delta, Delta));
  end;
  for I := 0 to Steps-1 do
  begin
    T := Sections[I].Distance/Sections[Steps].Distance;
    Phase := 2*Pi*Sections[I].Distance/8.4 + 2.1*Sqr(T);
    Sections[I].Ridge := 0.5+0.5*Cos(Phase);
    Sections[I].Radius := BaseRadius*Power(1-T, 0.84)*(1+0.15*Sin(Pi*T)) *
      (1+0.085*Sections[I].Ridge*Sqrt(1-T));
  end;
  Sections[Steps].Radius := 0;

  for I := 0 to Steps-1 do
  begin
    Prev := Max(0, I-1);
    Next := I+1;
    T := Sections[I].Distance/Sections[Steps].Distance;
    Delta := Subtract(Sections[Next].Center, Sections[Prev].Center);
    Along := Normalize(Delta);
    U := Normalize(Subtract(FrontAxis, Scale(Along, Dot(FrontAxis, Along))));
    V := Cross(Along, U);
    Radius := Sections[I].Radius;
    RadiusSlope := (Sections[Next].Radius-Sections[Prev].Radius)/Sqrt(Dot(Delta, Delta));
    // 節は根元に近い所で明瞭にし、先端に行くほど滑らかにする。
    Detail := 0.067*(Sections[I].Ridge-0.5)*(1-T);
    Occlusion := 0.045+0.055*(1-Sections[I].Ridge)*(1-T);
    OutlineWeight := Min(1, Radius/6);
    for J := 0 to Sides-1 do
    begin
      Angle := 2*Pi*J/Sides;
      SinCos(Angle, S, C);
      P := Add(Sections[I].Center, Add(Scale(U, Radius*C*DepthRatio), Scale(V, Radius*S)));
      N := Normalize(Subtract(Add(Scale(U, C/DepthRatio), Scale(V, S)),
        Scale(Along, RadiusSlope)));
      Rings[I,J] := HornVertex(P, N, Detail, Occlusion, OutlineWeight);
    end;
  end;

  Root := HornVertex(Sections[0].Center,
    Normalize(Subtract(HornPath[0,0], HornPath[0,1])), 0, 0.1, 1);
  Tip := HornVertex(Sections[Steps].Center,
    Normalize(Subtract(HornPath[High(HornPath),3], HornPath[High(HornPath),2])), 0, 0, 0);
  for J := 0 to Sides-1 do
  begin
    Corner := (J+1) mod Sides;
    A := HornVertex(Rings[0,J].Position, Root.Normal, 0, Root.Occlusion, 1);
    B := HornVertex(Rings[0,Corner].Position, Root.Normal, 0, Root.Occlusion, 1);
    Mesh.Triangle(Root, A, B, Settings.BodyColor);
    for I := 0 to Steps-2 do
    begin
      Mesh.Triangle(Rings[I,J], Rings[I+1,J], Rings[I+1,Corner], Settings.BodyColor);
      Mesh.Triangle(Rings[I,J], Rings[I+1,Corner], Rings[I,Corner], Settings.BodyColor);
    end;
    Mesh.Triangle(Tip, Rings[Steps-1,J], Rings[Steps-1,Corner], Settings.BodyColor);
  end;
  Result := Mesh.Finish;
end;

end.
