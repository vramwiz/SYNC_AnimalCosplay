unit AnimalCosplay_CatTail;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 猫の尻尾の中心線に沿って断面を並べ、付け根を原点とする一体のメッシュを作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 正面向けの尻尾を返す。原点は腰側の断面中心。
function BuildCatTail(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

type
  TTailPath = array[0..5] of TCubicBezier;

const
  StepsPerSegment = 16;
  TipSteps = 8;
  Sides = 28;
  TipLevelY = -17;

  // 正面では腰元から垂直に下がり、右へ回って斜め上へ伸び、先端が垂れる。
  // Z は腰の後方へ回り込む奥行き。単位は標準拡大率のピクセル。
  TailPath: TTailPath = (
    ((X:0; Y:0; Z:0), (X:0; Y:8; Z:4), (X:0; Y:17; Z:8.5), (X:0; Y:26; Z:13)),
    ((X:0; Y:26; Z:13), (X:0; Y:38; Z:19), (X:1; Y:45; Z:24), (X:12; Y:54; Z:31)),
    ((X:12; Y:54; Z:31), (X:28; Y:67; Z:41), (X:54; Y:74; Z:44), (X:77; Y:70; Z:47)),
    ((X:77; Y:70; Z:47), (X:111; Y:64; Z:51.5), (X:139; Y:39; Z:50), (X:161; Y:12; Z:43)),
    ((X:161; Y:12; Z:43), (X:183; Y:-15; Z:36), (X:198; Y:-21; Z:30), (X:224; Y:-19; Z:24)),
    ((X:224; Y:-19; Z:24), (X:250; Y:-17; Z:18), (X:274; Y:-4; Z:10), (X:304; Y:22; Z:3)));

  BodySteps = (High(TailPath)+1)*StepsPerSegment;
  LastRing = BodySteps+TipSteps-1;

type
  TTailSection = record
    Center: TVec3;
    Distance, Radius: Single;
  end;

function SmoothStep(T: Single): Single;
begin
  Result := Sqr(T)*(3-2*T);
end;

function TailRadius(T: Single): Single;
begin
  Result := 16.4 + 5.2*SmoothStep(Min(T/0.23, 1)) - 9.1*SmoothStep(T);
end;

procedure ConfigurePath(const Settings: TAnimalCosplaySettings; out Path: TTailPath;
  out FrontAxis: TVec3);
var
  Side, Back: Double;
  X, DroopScale: Single;
  I, J: Integer;
begin
  Path := TailPath;

  // 最後の曲線だけを調整し、直前の曲線との共通端点と接線を保つ。
  DroopScale := Settings.TailDroop/DefaultTailDroop;
  for J := 2 to 3 do
    Path[High(Path),J].Y := TipLevelY + (TailPath[High(TailPath),J].Y-TipLevelY)*DroopScale;

  // 横に伸びる成分を腰元の Y 軸まわりに向ける。後方への初期の逃げは保つ。
  if Abs(Settings.TailBend) = DefaultTailBend then
  begin
    Side := 1;
    Back := 0;
  end
  else
    SinCos(Abs(Settings.TailBend)*Pi/(2*DefaultTailBend), Side, Back);
  FrontAxis := Vec(Back, 0, -Side);
  for I := Low(Path) to High(Path) do
    for J := Low(Path[I]) to High(Path[I]) do
    begin
      X := Path[I,J].X;
      Path[I,J].X := X*Side;
      Path[I,J].Z := Path[I,J].Z + X*Back;
    end;
end;

function TailSurface(const Pos, Normal: TVec3; Detail: Single;
  MirrorX: Boolean = False): TSurfaceVertex;
begin
  Result.Position := Pos;
  Result.Normal := Normal;
  if MirrorX then
  begin
    Result.Position.X := -Result.Position.X;
    Result.Normal.X := -Result.Normal.X;
  end;
  Result.Occlusion := 0;
  Result.FurDetail := Detail;
  Result.OutlineWeight := 1;
end;

function BuildCatTail(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Path: TTailPath;
  FrontAxis: TVec3;
  MirrorX: Boolean;
  Body: array[0..BodySteps] of TTailSection;
  Rings: array[0..LastRing, 0..Sides-1] of TSurfaceVertex;
  I, J, Segment, Prev, Next, Corner: Integer;
  T, PathT, Angle, S, C, TipSin, TipCos: Double;
  RadiusSlope, Detail: Single;
  P, TangentDelta, RadiusVector, N, Center, Along, U, V, RootNormal: TVec3;
  Root, Pole, A, B: TSurfaceVertex;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, False);
  ConfigurePath(Settings, Path, FrontAxis);
  MirrorX := Settings.TailBend < 0;

  for I := 0 to BodySteps-1 do
  begin
    Segment := I div StepsPerSegment;
    T := (I mod StepsPerSegment)/StepsPerSegment;
    Body[I].Center := BezierPoint(TailPath[Segment], T);
  end;
  Body[BodySteps].Center := TailPath[High(TailPath), 3];
  // 標準形状の長さを基準にし、先端の調整で他の断面の太さや毛並みを変えない。
  Body[0].Distance := 0;
  for I := 1 to BodySteps do
  begin
    P := Subtract(Body[I].Center, Body[I-1].Center);
    Body[I].Distance := Body[I-1].Distance + Sqrt(Dot(P,P));
  end;
  for I := 0 to BodySteps-1 do
  begin
    Segment := I div StepsPerSegment;
    T := (I mod StepsPerSegment)/StepsPerSegment;
    Body[I].Center := BezierPoint(Path[Segment], T);
    Body[I].Radius := TailRadius(Body[I].Distance/Body[BodySteps].Distance);
  end;
  Body[BodySteps].Center := Path[High(Path),3];
  Body[BodySteps].Radius := TailRadius(1);

  for I := 0 to LastRing do
  begin
    Next := Min(I+1, BodySteps);
    Prev := Min(Max(I-1, 0), BodySteps-1);
    TangentDelta := Subtract(Body[Next].Center, Body[Prev].Center);
    if I = 0 then
      Along := Normalize(Subtract(Path[0,1], Path[0,0]))
    else if I >= BodySteps then
      Along := Normalize(Subtract(Path[High(Path),3], Path[High(Path),2]))
    else
      Along := Normalize(TangentDelta);
    U := Normalize(Subtract(FrontAxis, Scale(Along, Dot(FrontAxis, Along))));
    V := Cross(Along, U);
    if I = 0 then RootNormal := Scale(Along, -1);

    T := Max(0, I-BodySteps)/TipSteps;
    PathT := Body[Min(I, BodySteps)].Distance/Body[BodySteps].Distance;
    SinCos(T*Pi/2, TipSin, TipCos);
    Center := Add(Body[Min(I, BodySteps)].Center,
      Scale(Along, Body[BodySteps].Radius*TipSin));
    RadiusSlope := (Body[Next].Radius-Body[Prev].Radius)/Sqrt(Dot(TangentDelta,TangentDelta));

    for J := 0 to Sides-1 do
    begin
      Angle := 2*Pi*J/Sides;
      SinCos(Angle, S, C);
      RadiusVector := Add(Scale(U, C), Scale(V, S));
      P := Add(Center, Scale(RadiusVector, Body[Min(I, BodySteps)].Radius*TipCos));
      if I <= BodySteps then
        N := Normalize(Subtract(RadiusVector, Scale(Along, RadiusSlope)))
      else
        N := Normalize(Add(Scale(RadiusVector, TipCos), Scale(Along, TipSin)));
      // リアルの面にだけ細かな明暗が出るよう、円周に沿って弱い毛並みを付ける。
      Detail := (0.032*Sin(7*Angle+1.8*Sin(12*PathT)) +
        0.018*Sin(11*Angle-9*PathT))*TipCos;
      Rings[I,J] := TailSurface(P, N, Detail, MirrorX);
    end;
  end;

  Root := TailSurface(Body[0].Center, RootNormal, 0, MirrorX);
  Pole := TailSurface(Add(Body[BodySteps].Center, Scale(Along, Body[BodySteps].Radius)), Along, 0, MirrorX);
  for J := 0 to Sides-1 do
  begin
    Corner := (J+1) mod Sides;
    A := TailSurface(Rings[0,J].Position, Root.Normal, 0);
    B := TailSurface(Rings[0,Corner].Position, Root.Normal, 0);
    Mesh.Triangle(Root, A, B, Settings.BodyColor);
    for I := 0 to LastRing-1 do
    begin
      Mesh.Triangle(Rings[I,J], Rings[I+1,J], Rings[I+1,Corner], Settings.BodyColor);
      Mesh.Triangle(Rings[I,J], Rings[I+1,Corner], Rings[I,Corner], Settings.BodyColor);
    end;
    Mesh.Triangle(Pole, Rings[LastRing,J], Rings[LastRing,Corner], Settings.BodyColor);
  end;
  Result := Mesh.Finish;
end;

end.
