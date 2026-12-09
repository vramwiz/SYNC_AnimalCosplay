unit AnimalCosplay_CatEar;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 丸みのある三角形の外皮、くぼんだ耳の内側、固定配置の耳毛を作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 付け根を結ぶ線の中央を原点とし、左右一組の描画メッシュを返す。
function BuildCatEar(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  EdgeSteps = 10;
  BaseSteps = 10;
  HalfSideCount = 3*EdgeSteps;
  BaseExtensionSteps = 5;
  HalfEdgeCount = HalfSideCount + BaseExtensionSteps + BaseSteps;
  EdgeCount = 2*HalfEdgeCount;
  EarCenterY = -39;
  BaseHalfWidth = 48;
  CornerTangentLength = 2;
  MaxBaseOffset = 24;
  ExtendedBaseY = MaxBaseOffset + 10;
  ClipStripCount = 32;
  ClipStripWidth = 2*BaseHalfWidth/ClipStripCount;
  TrimTaperHeight = 20;
  FurRootRadius = 0.755;

  InnerEdgeRing = 8;
  OuterEdgeRing = 14;
  LowerWallEndRing = 18;

type
  TContour = array[0..EdgeCount-1] of TVec3;
  TEarMaterial = (emInner, emCrease, emOuter);
  TEarRing = record
    Radius, Depth, Occlusion: Single;
    Material: TEarMaterial; // このリングから次のリングまでの色。
  end;
  TFurTuft = record
    EdgeT, Spread, Lift, Fall, SagStart, Width: Single;
  end;
  TClipPolygon = record
    Count: Integer;
    Vertices: array[0..7] of TSurfaceVertex;
  end;
  TEarMeshBuilder = record
  private
    FMesh: TAnimalMeshBuilder;
    FMinY, FMaxY: Single;
    FClipY: array[0..ClipStripCount] of Single;
    FCapColor: Cardinal;
    procedure EmitStrip(const Face: TClipPolygon; Strip: Integer; Color: Cardinal;
      IsFur: Boolean);
  public
    procedure Init(const Settings: TAnimalCosplaySettings);
    procedure Triangle(const A, B, C: TSurfaceVertex; Color: Cardinal;
      IsFur: Boolean = False);
    function Finish: TAnimalMesh;
  end;

const
  // 先端から付け根の角までの片側。角より下には切り出し用の面を延ばす。
  HalfEarEdge: array[0..2] of TCubicBezier = (
    ((X:0; Y:-112), (X:6; Y:-112), (X:13; Y:-99), (X:20; Y:-86)),
    ((X:20; Y:-86), (X:34; Y:-60), (X:57; Y:-25), (X:52; Y:-8)),
    ((X:52; Y:-8), (X:50.5; Y:-3), (X:BaseHalfWidth+CornerTangentLength; Y:0), (X:BaseHalfWidth; Y:0)));

  // 前面中央から外周を回り、背面中央へ。耳の内側は縁より奥にくぼむ。
  Rings: array[0..19] of TEarRing = (
    (Radius:0.09; Depth:-2.1; Occlusion:0.12; Material:emInner),
    (Radius:0.17; Depth:-2.3; Occlusion:0.12; Material:emInner),
    (Radius:0.25; Depth:-2.6; Occlusion:0.13; Material:emInner),
    (Radius:0.34; Depth:-3.1; Occlusion:0.15; Material:emInner),
    (Radius:0.43; Depth:-3.8; Occlusion:0.17; Material:emInner),
    (Radius:0.52; Depth:-5.0; Occlusion:0.20; Material:emInner),
    (Radius:0.60; Depth:-6.6; Occlusion:0.24; Material:emInner),
    (Radius:0.68; Depth:-8.9; Occlusion:0.29; Material:emInner),
    (Radius:0.72; Depth:-10.6; Occlusion:0.32; Material:emCrease),
    (Radius:0.75; Depth:-12.0; Occlusion:0.24; Material:emOuter),
    (Radius:0.82; Depth:-13.2; Occlusion:0.03; Material:emOuter),
    (Radius:0.88; Depth:-12.5; Occlusion:0.00; Material:emOuter),
    (Radius:0.94; Depth:-9.4; Occlusion:0.00; Material:emOuter),
    (Radius:0.98; Depth:-5.0; Occlusion:0.00; Material:emOuter),
    (Radius:1.00; Depth:0.0; Occlusion:0.00; Material:emOuter),
    (Radius:0.96; Depth:7.4; Occlusion:0.00; Material:emOuter),
    (Radius:0.85; Depth:14.0; Occlusion:0.00; Material:emOuter),
    (Radius:0.68; Depth:19.5; Occlusion:0.00; Material:emOuter),
    (Radius:0.44; Depth:23.6; Occlusion:0.00; Material:emOuter),
    (Radius:0.22; Depth:25.8; Occlusion:0.00; Material:emOuter));

  // 右耳の中心側の縁に上から根元を並べる。左耳はメッシュ生成時に反転する。
  // EdgeT は縁に沿った位置。1 を超えると付け根の角に入る。
  Tufts: array[0..14] of TFurTuft = (
    (EdgeT:0.11; Spread:14; Lift:11; Fall:5; SagStart:0.56; Width:2.6),
    (EdgeT:0.20; Spread:19; Lift:14; Fall:6; SagStart:0.54; Width:2.8),
    (EdgeT:0.29; Spread:22; Lift:13; Fall:6; SagStart:0.49; Width:3.1),
    (EdgeT:0.38; Spread:25; Lift:14; Fall:7; SagStart:0.46; Width:3.0),
    (EdgeT:0.46; Spread:30; Lift:12; Fall:8; SagStart:0.41; Width:3.4),
    (EdgeT:0.55; Spread:32; Lift:10; Fall:10; SagStart:0.35; Width:3.6),
    (EdgeT:0.63; Spread:29; Lift:7; Fall:11; SagStart:0.28; Width:3.4),
    (EdgeT:0.72; Spread:28; Lift:5; Fall:13; SagStart:0.22; Width:3.3),
    (EdgeT:0.80; Spread:25; Lift:3; Fall:14; SagStart:0.16; Width:3.2),
    (EdgeT:0.88; Spread:25; Lift:2; Fall:15; SagStart:0.12; Width:3.1),
    (EdgeT:0.96; Spread:23; Lift:1; Fall:14; SagStart:0.08; Width:3.0),
    (EdgeT:1.19; Spread:25; Lift:0; Fall:14; SagStart:0.07; Width:3.0),
    (EdgeT:1.43; Spread:24; Lift:0; Fall:16; SagStart:0.05; Width:2.8),
    (EdgeT:1.69; Spread:22; Lift:0; Fall:17; SagStart:0.04; Width:2.7),
    (EdgeT:2.00; Spread:23; Lift:0; Fall:19; SagStart:0.02; Width:2.5));

function LocalDepth(Y: Single): Single;
begin
  // 先端の薄い軟骨から、付け根の厚い部分へ連続的に変える。
  Result := 0.37 + 0.73*(Y + 112)/118;
end;

function SurfacePoint(const Position, Normal: TVec3;
  Occlusion, Detail: Single; OutlineWeight: Single = 0): TSurfaceVertex;
begin
  Result.Position := Position;
  Result.Normal := Normal;
  Result.Occlusion := Occlusion;
  Result.FurDetail := Detail;
  Result.OutlineWeight := OutlineWeight;
end;

function FurDetail(const P: TVec3): Single;
var
  Strand: Single;
begin
  // 上下方向へ流れる細い毛束に、小さな明暗の差を付ける。
  Strand := P.X + 0.0009*P.X*Sqr(P.Y+30) + 0.42*Sin(0.17*P.Y);
  Result := 0.041*Sin(2.75*Strand + P.Z*0.09) +
    0.028*Sin(1.65*Strand - P.Z*0.12 + P.Y*0.10);
end;

function Darkened(Color: Cardinal): Cardinal;
begin
  Result := (((((Color shr 16) and $FF)*88) div 100) shl 16) or
    (((((Color shr 8) and $FF)*83) div 100) shl 8) or (((Color and $FF)*87) div 100);
end;

function BaseOffset(X, Rise: Single): Single;
var
  HalfWidthSquared, RiseSquared, XSquared, RadiusTerm: Double;
begin
  // 両端 (±BaseHalfWidth, 0) と中央 (0, Rise) を通る円弧。Rise=0 で水平になる。
  // 平方根の差を有理化し、曲がりが小さいときも両端から連続して変化させる。
  HalfWidthSquared := Sqr(BaseHalfWidth);
  RiseSquared := Sqr(Rise);
  XSquared := Sqr(X);
  RadiusTerm := Sqrt(Sqr(HalfWidthSquared+RiseSquared) - 4*RiseSquared*XSquared);
  Result := 2*Rise*(HalfWidthSquared-XSquared) /
    (RadiusTerm + HalfWidthSquared-RiseSquared);
end;

function Interpolate(const A, B: TSurfaceVertex; T: Single): TSurfaceVertex;
begin
  Result := SurfacePoint(Add(A.Position, Scale(Subtract(B.Position, A.Position), T)),
    Normalize(Add(A.Normal, Scale(Subtract(B.Normal, A.Normal), T))),
    A.Occlusion + (B.Occlusion-A.Occlusion)*T,
    A.FurDetail + (B.FurDetail-A.FurDetail)*T,
    A.OutlineWeight + (B.OutlineWeight-A.OutlineWeight)*T);
end;

// 平面の内側に残る面を求める。既に平面上にある頂点は一度だけ追加する。
function ClipPolygon(var Polygon: TClipPolygon; NX, NY, Limit: Single): Boolean;
var
  Clipped: TClipPolygon;
  A, B: TSurfaceVertex;
  DA, DB: Single;
  I: Integer;
begin
  Result := False;
  if Polygon.Count = 0 then Exit;
  Clipped.Count := 0;
  A := Polygon.Vertices[Polygon.Count-1];
  DA := Limit - NX*A.Position.X - NY*A.Position.Y;
  for I := 0 to Polygon.Count-1 do
  begin
    B := Polygon.Vertices[I];
    DB := Limit - NX*B.Position.X - NY*B.Position.Y;
    if ((DA > 0) and (DB < 0)) or ((DA < 0) and (DB > 0)) then
    begin
      Clipped.Vertices[Clipped.Count] := Interpolate(A, B, DA/(DA-DB));
      Inc(Clipped.Count);
    end;
    if DB >= 0 then
    begin
      Clipped.Vertices[Clipped.Count] := B;
      Inc(Clipped.Count);
    end
    else
      Result := True;
    A := B;
    DA := DB;
  end;
  Polygon := Clipped;
end;

procedure TEarMeshBuilder.Init(const Settings: TAnimalCosplaySettings);
var
  Rise: Single;
  I: Integer;
begin
  FMesh.Init(Settings, True);
  FCapColor := Settings.AccentColor;
  Rise := Settings.EarBaseCurve*MaxBaseOffset/100;
  FMinY := Min(0, Rise);
  FMaxY := Max(0, Rise);
  for I := 0 to ClipStripCount do
    FClipY[I] := BaseOffset(-BaseHalfWidth+I*ClipStripWidth, Rise);
end;

procedure TEarMeshBuilder.EmitStrip(const Face: TClipPolygon; Strip: Integer;
  Color: Cardinal; IsFur: Boolean);
const
  CutTolerance = 0.0001;
var
  Slice: TClipPolygon;
  LeftX, RightX, Slope, Intercept: Single;
  I, J: Integer;
  A, B: TVec3;
  Normal: TVec3;
  EdgeA, EdgeB, MiddleA, MiddleB: TSurfaceVertex;
  Cut: Boolean;
begin
  Slice := Face;
  Slope := 0;
  Intercept := 0;
  if FMinY <> FMaxY then
  begin
    LeftX := -BaseHalfWidth+Strip*ClipStripWidth;
    RightX := LeftX+ClipStripWidth;
    if Strip >= 0 then ClipPolygon(Slice, -1, 0, -LeftX);
    if Strip < ClipStripCount then ClipPolygon(Slice, 1, 0, RightX);
    if Slice.Count < 3 then Exit;
    if (Strip >= 0) and (Strip < ClipStripCount) then
    begin
      Slope := (FClipY[Strip+1]-FClipY[Strip])/ClipStripWidth;
      Intercept := FClipY[Strip]-Slope*LeftX;
    end;
  end;

  Cut := ClipPolygon(Slice, -Slope, 1, Intercept);
  if Slice.Count < 3 then Exit;
  for I := 1 to Slice.Count-2 do
    FMesh.Triangle(Slice.Vertices[0], Slice.Vertices[I], Slice.Vertices[I+1], Color, IsFur);
  if not Cut or IsFur then Exit;

  // 正面と背面の切り口から板厚の中央へ面を張り、耳の断面を補助色で閉じる。
  Normal := Normalize(Vec(-Slope, 1, 0));
  for I := 0 to Slice.Count-1 do
  begin
    J := (I+1) mod Slice.Count;
    A := Slice.Vertices[I].Position;
    B := Slice.Vertices[J].Position;
    if (Abs(A.Y-Slope*A.X-Intercept) > CutTolerance) or
      (Abs(B.Y-Slope*B.X-Intercept) > CutTolerance) then Continue;
    EdgeA := SurfacePoint(A, Normal, 0, 0);
    EdgeB := SurfacePoint(B, Normal, 0, 0);
    MiddleA := SurfacePoint(Vec(A.X, A.Y, 0), Normal, 0, 0);
    MiddleB := SurfacePoint(Vec(B.X, B.Y, 0), Normal, 0, 0);
    FMesh.Triangle(EdgeA, EdgeB, MiddleB, FCapColor);
    FMesh.Triangle(EdgeA, MiddleB, MiddleA, FCapColor);
  end;
end;

procedure TEarMeshBuilder.Triangle(const A, B, C: TSurfaceVertex; Color: Cardinal;
  IsFur: Boolean);
var
  Face: TClipPolygon;
  MinX, MaxX: Single;
  FirstStrip, LastStrip, Strip: Integer;
begin
  if Min(A.Position.Y, Min(B.Position.Y, C.Position.Y)) > FMaxY then Exit;
  if Max(A.Position.Y, Max(B.Position.Y, C.Position.Y)) <= FMinY then
  begin
    FMesh.Triangle(A, B, C, Color, IsFur);
    Exit;
  end;
  Face.Count := 3;
  Face.Vertices[0] := A;
  Face.Vertices[1] := B;
  Face.Vertices[2] := C;
  if FMinY = FMaxY then
  begin
    EmitStrip(Face, 0, Color, IsFur);
    Exit;
  end;
  MinX := Min(A.Position.X, Min(B.Position.X, C.Position.X));
  MaxX := Max(A.Position.X, Max(B.Position.X, C.Position.X));
  FirstStrip := EnsureRange(Floor((MinX+BaseHalfWidth)/ClipStripWidth), -1, ClipStripCount);
  LastStrip := EnsureRange(Floor((MaxX+BaseHalfWidth)/ClipStripWidth), -1, ClipStripCount);
  for Strip := FirstStrip to LastStrip do
    EmitStrip(Face, Strip, Color, IsFur);
end;

function TEarMeshBuilder.Finish: TAnimalMesh;
begin
  Result := FMesh.Finish;
end;

function TrimWeight(Y: Single): Single;
var
  T: Single;
begin
  T := EnsureRange(-Y/TrimTaperHeight, 0, 1);
  Result := Sqr(T)*(3-2*T);
end;

procedure BuildShell(var Mesh: TEarMeshBuilder; const Settings: TAnimalCosplaySettings);
var
  Edge: TContour;
  TrimWeights: array[0..EdgeCount-1] of Single;
  X, Trim, Radius, Depth, InnerRadius, InnerDepth: Single;
  Points: array[Low(Rings)..High(Rings)] of TContour;
  Surface: array[Low(Rings)..High(Rings), 0..EdgeCount-1] of TSurfaceVertex;
  FrontCenter, BackCenter: TSurfaceVertex;
  Colors: array[TEarMaterial] of Cardinal;
  Material: TEarMaterial;
  P, PrevRing, NextRing, Tangent, Normal: TVec3;
  R, J, Next, Prev: Integer;
  IsBase: Boolean;
begin
  Colors[emInner] := Settings.AccentColor;
  Colors[emCrease] := Darkened(Settings.AccentColor);
  Colors[emOuter] := Settings.BodyColor;
  FrontCenter := SurfacePoint(Vec(0, EarCenterY, -2.0*LocalDepth(EarCenterY)),
    Vec(0, 0, -1), Rings[0].Occlusion, 0);
  BackCenter := SurfacePoint(Vec(0, EarCenterY, 26.6*LocalDepth(EarCenterY)),
    Vec(0, 0, 1), 0, 0);
  for J := 0 to HalfSideCount-1 do
    Edge[J] := BezierPoint(HalfEarEdge[J div EdgeSteps], (J mod EdgeSteps)/EdgeSteps);
  for J := 0 to BaseExtensionSteps-1 do
    Edge[HalfSideCount+J] := Vec(BaseHalfWidth, ExtendedBaseY*J/BaseExtensionSteps, 0);
  for J := HalfSideCount+BaseExtensionSteps to HalfEdgeCount do
  begin
    X := BaseHalfWidth*(HalfEdgeCount-J)/BaseSteps;
    Edge[J] := Vec(X, ExtendedBaseY, 0);
  end;
  for J := 1 to HalfEdgeCount-1 do
  begin
    Edge[EdgeCount-J] := Edge[J];
    Edge[EdgeCount-J].X := -Edge[J].X;
  end;

  // 側面の縁を根元へ向けて細め、下辺では内側の面を輪郭まで延ばす。
  for J := 0 to High(Edge) do
    TrimWeights[J] := TrimWeight(Edge[J].Y);
  for R := Low(Rings) to High(Rings) do
  begin
    InnerRadius := Min(1, Rings[R].Radius/Rings[InnerEdgeRing].Radius);
    InnerDepth := Rings[R].Depth;
    if (R > InnerEdgeRing) and (R <= OuterEdgeRing) then
      InnerDepth := Rings[InnerEdgeRing].Depth*(1-Rings[R].Radius) /
        (1-Rings[InnerEdgeRing].Radius);
    for J := 0 to High(Edge) do
    begin
      Radius := Rings[R].Radius;
      Depth := Rings[R].Depth;
      if R < OuterEdgeRing then
      begin
        Trim := TrimWeights[J];
        Radius := InnerRadius + (Radius-InnerRadius)*Trim;
        Depth := InnerDepth + (Depth-InnerDepth)*Trim;
      end;
      P := Vec(Edge[J].X*Radius, EarCenterY+(Edge[J].Y-EarCenterY)*Radius, 0);
      P.Z := Depth*LocalDepth(P.Y);

      Points[R,J] := P;
    end;
  end;

  for R := Low(Rings) to High(Rings) do
    for J := 0 to High(Edge) do
    begin
      Prev := (J+EdgeCount-1) mod EdgeCount;
      Next := (J+1) mod EdgeCount;
      PrevRing := FrontCenter.Position;
      NextRing := BackCenter.Position;
      if R > Low(Rings) then PrevRing := Points[R-1,J];
      if R < High(Rings) then NextRing := Points[R+1,J];
      P := Points[R,J];
      Tangent := Subtract(Points[R,Next], Points[R,Prev]);
      Normal := Normalize(Cross(Tangent, Subtract(NextRing, PrevRing)));
      Trim := TrimWeights[J];
      Surface[R,J] := SurfacePoint(P, Normal, Rings[R].Occlusion*(0.35+0.65*Trim),
        FurDetail(P), Trim);
    end;

  for J := 0 to High(Edge) do
  begin
    Next := (J+1) mod EdgeCount;
    IsBase := (TrimWeights[J] = 0) and (TrimWeights[Next] = 0);
    Mesh.Triangle(FrontCenter, Surface[0,J], Surface[0,Next], Colors[emInner]);
    for R := Low(Rings) to High(Rings)-1 do
    begin
      Material := Rings[R].Material;
      // 斜めから見える厚みの部分にも補助色を回り込ませる。
      if IsBase and (R < LowerWallEndRing) then Material := emInner;
      // 左右で対角線も反転させ、付け根と交差する位置を対称に保つ。
      if J < HalfEdgeCount then
      begin
        Mesh.Triangle(Surface[R,J], Surface[R+1,J], Surface[R+1,Next], Colors[Material]);
        Mesh.Triangle(Surface[R,J], Surface[R+1,Next], Surface[R,Next], Colors[Material]);
      end
      else
      begin
        Mesh.Triangle(Surface[R,J], Surface[R+1,J], Surface[R,Next], Colors[Material]);
        Mesh.Triangle(Surface[R,Next], Surface[R+1,J], Surface[R+1,Next], Colors[Material]);
      end;
    end;
    Mesh.Triangle(BackCenter, Surface[High(Rings),Next], Surface[High(Rings),J],
      Colors[emOuter]);
  end;
end;

function TuftCenter(const Root, Reach: TVec3; T, Fall, SagStart: Single): TVec3;
var
  Sag: Single;
begin
  // 上側は持ち上がってから、下側は横へ出てすぐに落ち始める。
  Sag := Max(0, (T-SagStart)/(1-SagStart));
  Result := Vec(Root.X + Reach.X*T*(0.8+0.2*T), Root.Y + Reach.Y*T + Fall*Sqr(Sag),
    Root.Z - Reach.Z*T*(1.6-0.6*T));
end;

procedure BuildTuft(var Mesh: TEarMeshBuilder; const Tuft: TFurTuft;
  LengthScale: Single; Color: Cardinal);
const
  Steps = 10;
  Sides = 9;
var
  Surface: array[0..Steps-1, 0..Sides-1] of TSurfaceVertex;
  J, K, Next: Integer;
  T, R, SWidth, AngleCos, AngleSin: Double;
  Root, Reach, Center, Along, Side, Depth, Offset, Normal: TVec3;
  Fall, RootRadius: Single;
  Tip: TSurfaceVertex;
begin
  if Tuft.EdgeT <= 1 then
  begin
    Root := BezierPoint(HalfEarEdge[1], Tuft.EdgeT);
    RootRadius := 1+(FurRootRadius-1)*TrimWeight(Root.Y);
    Root.X := -Root.X*RootRadius;
    Root.Y := EarCenterY + (Root.Y-EarCenterY)*RootRadius;
    Root.Z := Rings[InnerEdgeRing].Depth*LocalDepth(Root.Y) + 2.7;
  end
  else
  begin
    // 下の毛束も固定した角から生やし、伸びた先だけを付け根で切る。
    Root := BezierPoint(HalfEarEdge[2], Tuft.EdgeT-1);
    Root.X := -Root.X + 3;
    Root.Y := Root.Y - 3.2;
    Root.Z := Rings[InnerEdgeRing].Depth*LocalDepth(Root.Y) + 0.9;
  end;
  Reach := Vec(Tuft.Spread*LengthScale, -Tuft.Lift*LengthScale, 10*Min(LengthScale, 1.45));
  Fall := Tuft.Fall*LengthScale;
  SWidth := Tuft.Width*Min(1, LengthScale);
  for J := 0 to Steps-1 do
  begin
    T := J/Steps;
    Center := TuftCenter(Root, Reach, T, Fall, Tuft.SagStart);
    Along := Normalize(Subtract(TuftCenter(Root, Reach, T+0.01, Fall, Tuft.SagStart), Center));
    Side := Normalize(Cross(Vec(0, 0, 1), Along));
    Depth := Normalize(Cross(Along, Side));
    R := (1-T)*(0.58+0.66*Sin(Pi*T));
    for K := 0 to Sides-1 do
    begin
      SinCos(2*Pi*K/Sides, AngleSin, AngleCos);
      Offset := Add(Scale(Side, AngleCos*SWidth*R),
        Scale(Depth, AngleSin*SWidth*R*0.38));
      Normal := Normalize(Add(Add(Scale(Side, AngleCos),
        Scale(Depth, AngleSin/0.38)), Scale(Along, 0.45*T)));
      Surface[J,K] := SurfacePoint(Add(Center, Offset), Normal, 0.14*Sqr(1-T),
        0.043*Cos(4*Pi*K/Sides));
    end;
  end;

  Center := TuftCenter(Root, Reach, 1, Fall, Tuft.SagStart);
  Tip := SurfacePoint(Center, Normalize(Subtract(Center,
    TuftCenter(Root, Reach, 0.99, Fall, Tuft.SagStart))), 0, 0);
  for K := 0 to Sides-1 do
  begin
    Next := (K+1) mod Sides;
    for J := 0 to Steps-2 do
    begin
      Mesh.Triangle(Surface[J,K], Surface[J+1,K], Surface[J+1,Next], Color, True);
      Mesh.Triangle(Surface[J,K], Surface[J+1,Next], Surface[J,Next], Color, True);
    end;
    Mesh.Triangle(Tip, Surface[Steps-1,K], Surface[Steps-1,Next], Color, True);
  end;
end;

function BuildCatEar(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TEarMeshBuilder;
  Tuft: TFurTuft;
begin
  Mesh := Default(TEarMeshBuilder);
  Mesh.Init(Settings);
  BuildShell(Mesh, Settings);
  if Settings.HairLength > 0 then
    for Tuft in Tufts do
      BuildTuft(Mesh, Tuft, Settings.HairLength/100, Settings.FurColor);
  Result := Mesh.Finish;
end;

end.
