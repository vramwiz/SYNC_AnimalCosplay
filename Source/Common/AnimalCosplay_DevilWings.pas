unit AnimalCosplay_DevilWings;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 背中に装着する左右一対の衣装用の翼を、薄く膨らんだ膜と縫い目で作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 背中側を原点として、一対のコウモリ型の翼を返す。
function BuildDevilWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  EdgeSteps = 18;
  EdgeCount = 7*EdgeSteps;
  PlateCenter: TVec3 = (X:77; Y:-47; Z:0);
  WingSpacingScale = 0.47;
  RingRadii: array[0..10] of Single = (0.10, 0.22, 0.34, 0.46, 0.58,
    0.70, 0.81, 0.90, 0.95, 0.98, 1.0);

  LeadingEdge: array[0..1] of TCubicBezier = (
    ((X:0; Y:8), (X:16; Y:-6), (X:45; Y:-61), (X:80; Y:-65)),
    ((X:80; Y:-65), (X:124; Y:-76), (X:171; Y:-36), (X:194; Y:68)));
  TrailingTips: array[0..3] of TVec3 = (
    (X:194; Y:68), (X:142; Y:53), (X:92; Y:47), (X:44; Y:61));
  ScallopDepth: array[0..2] of Single = (0.265, 0.30, 0.26);
  RootEdge: array[0..1] of TCubicBezier = (
    ((X:44; Y:61), (X:30; Y:44), (X:24; Y:25), (X:6; Y:23)),
    ((X:6; Y:23), (X:1; Y:22), (X:-3; Y:15), (X:0; Y:8)));

type
  TWingFace = (wfFront, wfBack);
  TWingPositions = array[Low(RingRadii)..High(RingRadii), 0..EdgeCount-1] of TVec3;
  TWingSurface = array[Low(RingRadii)..High(RingRadii), 0..EdgeCount-1] of TSurfaceVertex;

function OutlinePoint(Segment: Integer; T: Single): TVec3;
var
  Edge: TVec3;
  Slot: Integer;
begin
  case Segment of
    0, 1: Result := BezierPoint(LeadingEdge[Segment], T);
    2, 3, 4:
      begin
        Slot := Segment-2;
        Edge := Add(TrailingTips[Slot], Scale(Subtract(TrailingTips[Slot+1], TrailingTips[Slot]), T));
        Result := Add(Edge, Scale(Subtract(PlateCenter, Edge), ScallopDepth[Slot]*Sqr(Sin(Pi*T))));
      end;
  else
    Result := BezierPoint(RootEdge[Segment-5], T);
  end;
end;

function BaseDepth(X, Y: Single): Single;
begin
  Result := 16 + 0.00055*Sqr(X) + 0.058*Y;
end;

function WingVertex(const P, N: TVec3; Detail: Single): TSurfaceVertex;
begin
  Result.Position := P;
  Result.Normal := N;
  Result.Occlusion := 0;
  Result.FurDetail := Detail;
  Result.OutlineWeight := 1;
end;

function SeamColor(Color: Cardinal): Cardinal;
begin
  Result := ((((Color shr 16) and $FF)*82 div 100) shl 16) or
    ((((Color shr 8) and $FF)*82 div 100) shl 8) or ((Color and $FF)*82 div 100);
end;

function BuildDevilWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  WingSettings: TAnimalCosplaySettings;
  Positions: array[TWingFace] of TWingPositions;
  Surface: array[TWingFace] of TWingSurface;
  Center: array[TWingFace] of TSurfaceVertex;
  Edge: array[0..EdgeCount-1] of TVec3;
  Panel: array[0..EdgeCount-1] of Single;
  Seam: array[0..EdgeCount-1] of Boolean;
  Face: TWingFace;
  I, J, Prev, Next, Segment, Step: Integer;
  R, T, DepthSign, Puff, Detail: Single;
  P, A, B, Tangent, N, SideNormal: TVec3;
  Material, StitchColor: Cardinal;
begin
  Mesh := Default(TAnimalMeshBuilder);
  WingSettings := Settings;
  WingSettings.Spacing := Settings.Spacing*WingSpacingScale;
  Mesh.Init(WingSettings, True);
  StitchColor := SeamColor(Settings.BodyColor);

  for J := 0 to High(Edge) do
  begin
    Segment := J div EdgeSteps;
    Step := J mod EdgeSteps;
    T := Sqr(Sin(Pi*Step/(2*EdgeSteps)));
    Edge[J] := OutlinePoint(Segment, T);
    Panel[J] := 0;
    if Segment in [1..4] then Panel[J] := Sqr(Sin(Pi*T));
    // 先端を結ぶ細い縫い目と、周囲の縁を膜と一体にする。
    Seam[J] := ((Segment in [2..5]) and (Step <= 1)) or
      ((Segment in [1..4]) and (Step >= EdgeSteps-2));
  end;

  for Face := Low(TWingFace) to High(TWingFace) do
  begin
    DepthSign := 2*Ord(Face)-1;
    P := Vec(PlateCenter.X, PlateCenter.Y, BaseDepth(PlateCenter.X, PlateCenter.Y)+DepthSign*2.3);
    N := Normalize(Vec(-DepthSign*0.0011*P.X, -DepthSign*0.058, DepthSign));
    Center[Face] := WingVertex(P, N, 0);
    for I := Low(RingRadii) to High(RingRadii) do
    begin
      R := RingRadii[I];
      for J := 0 to High(Edge) do
      begin
        P := Add(PlateCenter, Scale(Subtract(Edge[J], PlateCenter), R));
        Puff := 1.55 + 0.75*(1-R) + 3.1*Panel[J]*Sin(Pi*R);
        P.Z := BaseDepth(P.X, P.Y)+DepthSign*Puff;
        Positions[Face][I,J] := P;
      end;
    end;

    for I := Low(RingRadii) to High(RingRadii) do
      for J := 0 to High(Edge) do
      begin
        Prev := (J+EdgeCount-1) mod EdgeCount;
        Next := (J+1) mod EdgeCount;
        A := Center[Face].Position;
        B := Positions[Face][I,J];
        if I > Low(RingRadii) then A := Positions[Face][I-1,J];
        if I < High(RingRadii) then B := Positions[Face][I+1,J];
        P := Positions[Face][I,J];
        Tangent := Subtract(Positions[Face][I,Next], Positions[Face][I,Prev]);
        N := Normalize(Scale(Cross(Tangent, Subtract(B, A)), -DepthSign));
        if I = High(RingRadii) then
        begin
          SideNormal := Normalize(Vec(Tangent.Y, -Tangent.X, 0));
          N := Normalize(Add(N, Scale(SideNormal, 0.48)));
        end;
        Detail := 0.12*Panel[J]*Sqr(Sin(Pi*RingRadii[I]));
        Surface[Face][I,J] := WingVertex(P, N, Detail);
      end;

    for J := 0 to High(Edge) do
    begin
      Next := (J+1) mod EdgeCount;
      Mesh.Triangle(Center[Face], Surface[Face][0,J], Surface[Face][0,Next], Settings.BodyColor);
      for I := Low(RingRadii) to High(RingRadii)-1 do
      begin
        Material := Settings.BodyColor;
        if Seam[J] or (I = High(RingRadii)-1) then Material := StitchColor;
        Mesh.Triangle(Surface[Face][I,J], Surface[Face][I+1,J], Surface[Face][I+1,Next], Material);
        Mesh.Triangle(Surface[Face][I,J], Surface[Face][I+1,Next], Surface[Face][I,Next], Material);
      end;
    end;
  end;

  I := High(RingRadii);
  for J := 0 to High(Edge) do
  begin
    Next := (J+1) mod EdgeCount;
    Mesh.Triangle(Surface[wfFront][I,J], Surface[wfBack][I,J], Surface[wfBack][I,Next], StitchColor);
    Mesh.Triangle(Surface[wfFront][I,J], Surface[wfBack][I,Next], Surface[wfFront][I,Next], StitchColor);
  end;
  Result := Mesh.Finish;
end;

end.
