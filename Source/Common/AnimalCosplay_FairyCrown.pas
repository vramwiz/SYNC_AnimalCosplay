unit AnimalCosplay_FairyCrown;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 頭の丸みに沿う蔓に花と葉を重ね、衣装用の花冠を作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 頭頂付近を原点とする花冠のメッシュを返す。
function BuildFairyCrown(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  FlowerCount = 16;
  BandSteps = 84;
  BandSides = 8;
  LobeSteps = 7;
  LobeSides = 8;
  VineColor = $637248;
  LeafColor = $718F50;
  YoungLeafColor = $A6B675;
  HeartColor = $D5B55D;
  BandCenter: TVec3 = (X:0; Y:-20; Z:0);
  BandUp: TVec3 = (X:0; Y:-0.943858; Z:-0.330350);
  FlowerSizes: array[0..6] of Single = (1.03, 0.84, 1.13, 0.92, 0.78, 1.06, 0.93);

function BandPoint(SinAngle, CosAngle, Radius: Single): TVec3;
begin
  Result := Add(BandCenter, Scale(Vec(CosAngle, -0.28*SinAngle, 0.80*SinAngle), Radius));
end;

procedure AddVine(var Mesh: TAnimalMeshBuilder; Radius: Single);
var
  Surface: array[0..BandSteps-1, 0..BandSides-1] of TSurfaceVertex;
  I, J, NI, NJ: Integer;
  SA, CA, SB, CB: Double;
  Center, Tangent, Across, Normal: TVec3;
  V: TSurfaceVertex;
begin
  V := Default(TSurfaceVertex);
  V.OutlineWeight := 0.38;
  for I := 0 to BandSteps-1 do
  begin
    SinCos(2*Pi*I/BandSteps, SA, CA);
    Center := BandPoint(SA, CA, Radius);
    Tangent := Normalize(Vec(-SA, -0.28*CA, 0.80*CA));
    Across := Normalize(Cross(Tangent, BandUp));
    for J := 0 to BandSides-1 do
    begin
      SinCos(2*Pi*J/BandSides, SB, CB);
      Normal := Add(Scale(Across, CB), Scale(BandUp, SB));
      V.Position := Add(Center, Scale(Normal, 1.85+0.22*Sin(I*Pi/3)));
      V.Normal := Normal;
      Surface[I,J] := V;
    end;
  end;

  for I := 0 to BandSteps-1 do
  begin
    NI := (I+1) mod BandSteps;
    for J := 0 to BandSides-1 do
    begin
      NJ := (J+1) mod BandSides;
      Mesh.Triangle(Surface[I,J], Surface[NI,J], Surface[NI,NJ], VineColor);
      Mesh.Triangle(Surface[I,J], Surface[NI,NJ], Surface[I,NJ], VineColor);
    end;
  end;
end;

procedure AddLobe(var Mesh: TAnimalMeshBuilder; const Origin, Direction, Face: TVec3;
  Span, HalfWidth, Curl, Puff, Outline: Single; Color: Cardinal);
var
  Surface: array[1..LobeSteps-1, 0..LobeSides-1] of TSurfaceVertex;
  Root, Tip, V: TSurfaceVertex;
  Side, Center, Along, Radial, Around: TVec3;
  T, Profile, Slope: Single;
  SL, CL, SR, CR: Double;
  I, J, Next: Integer;
begin
  Side := Cross(Face, Direction);
  Root := Default(TSurfaceVertex);
  Root.Position := Origin;
  Root.Normal := Scale(Direction, -1);
  Root.Occlusion := 0.14;
  Tip := Root;
  Tip.Position := Add(Origin, Add(Scale(Direction, Span), Scale(Face, Curl)));
  Tip.Normal := Direction;
  Tip.OutlineWeight := Outline;
  Tip.Occlusion := 0;

  for I := Low(Surface) to High(Surface) do
  begin
    T := (1-Cos(Pi*I/LobeSteps))*0.5;
    SinCos(Pi*T, SL, CL);
    Profile := Sqrt(SL)*(0.76+0.34*T);
    Slope := Profile*0.5*Pi*CL/SL + 0.34*Sqrt(SL);
    Center := Add(Origin, Add(Scale(Direction, Span*T), Scale(Face, Curl*T*T)));
    Along := Add(Scale(Direction, Span), Scale(Face, 2*Curl*T));
    for J := 0 to LobeSides-1 do
    begin
      SinCos(2*Pi*J/LobeSides, SR, CR);
      Radial := Add(Scale(Side, HalfWidth*CR), Scale(Face, Puff*SR));
      Around := Add(Scale(Side, -HalfWidth*SR), Scale(Face, Puff*CR));
      V.Position := Add(Center, Scale(Radial, Profile));
      V.Normal := Normalize(Cross(Around, Add(Along, Scale(Radial, Slope))));
      V.Occlusion := 0.14*Sqr(1-T);
      V.FurDetail := 0.018*SL*SR;
      V.OutlineWeight := Outline*T;
      Surface[I,J] := V;
    end;
  end;

  for J := 0 to LobeSides-1 do
  begin
    Next := (J+1) mod LobeSides;
    Mesh.Triangle(Root, Surface[Low(Surface),J], Surface[Low(Surface),Next], Color);
    for I := Low(Surface) to High(Surface)-1 do
    begin
      Mesh.Triangle(Surface[I,J], Surface[I+1,J], Surface[I+1,Next], Color);
      Mesh.Triangle(Surface[I,J], Surface[I+1,Next], Surface[I,Next], Color);
    end;
    Mesh.Triangle(Tip, Surface[High(Surface),Next], Surface[High(Surface),J], Color);
  end;
end;

procedure AddPetals(var Mesh: TAnimalMeshBuilder; const Center, Face, U, V: TVec3;
  Count: Integer; Phase, Size, Span, Width, Curl: Single; Color: Cardinal);
var
  I: Integer;
  S, C: Double;
  Direction: TVec3;
begin
  for I := 0 to Count-1 do
  begin
    SinCos(Phase+2*Pi*I/Count, S, C);
    Direction := Add(Scale(U, C), Scale(V, S));
    AddLobe(Mesh, Add(Center, Scale(Direction, Size)), Direction, Face,
      Span*Size, Width*Size, Curl*Size, 1.35*Size, 0.32, Color);
  end;
end;

function BuildFairyCrown(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Radius, Size, Phase: Single;
  S, C: Double;
  Band, Face, Up, Side, Leaf, Center, Bud: TVec3;
  I: Integer;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, False);
  Radius := Max(24, Settings.Spacing*0.5);
  AddVine(Mesh, Radius);
  for I := 0 to FlowerCount-1 do
  begin
    SinCos(2*Pi*(I+0.23)/FlowerCount, S, C);
    Band := BandPoint(S, C, Radius);
    Face := Normalize(Vec(0.55*C, -0.70, 0.94*S));
    Side := Normalize(Cross(BandUp, Face));
    Up := Cross(Face, Side);
    Size := FlowerSizes[I mod Length(FlowerSizes)];
    Phase := (I mod 5)*0.53;

    Leaf := Normalize(Add(Side, Scale(Up, 0.42)));
    AddLobe(Mesh, Band, Leaf, Face, 20*Size, 6.2*Size, 2.2, 0.9, 0.48, LeafColor);
    if Odd(I) then
    begin
      Bud := Add(Band, Add(Scale(Leaf, 10*Size), Scale(Face, 2.2)));
      AddLobe(Mesh, Bud, Leaf, Face, 7.8*Size, 3.8*Size, 2.1, 2.1, 0.24,
        Settings.BodyColor);
    end;
    Leaf := Normalize(Add(Scale(Side, -0.7), Scale(Up, -0.67)));
    AddLobe(Mesh, Band, Leaf, Face, 17*Size, 4.4*Size, 2.9, 0.85, 0.42, YoungLeafColor);

    Center := Add(Band, Add(Scale(Up, 3.0*Sin(I*2.0)), Scale(Face, 3.7)));
    AddPetals(Mesh, Center, Face, Up, Side, 5, Phase, Size, 14.0, 5.7, 1.9,
      Settings.BodyColor);
    AddPetals(Mesh, Add(Center, Scale(Face, 1.9*Size)), Face, Up, Side, 4,
      Phase+0.68, Size, 8.4, 4.0, 2.6, Settings.BodyColor);
    AddLobe(Mesh, Add(Center, Scale(Face, 2.0*Size)), Face, Up,
      4.9*Size, 3.5*Size, 0, 3.0*Size, 0.28, HeartColor);
  end;
  Result := Mesh.Finish;
end;

end.
