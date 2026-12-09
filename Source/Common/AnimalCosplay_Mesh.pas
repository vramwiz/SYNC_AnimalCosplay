unit AnimalCosplay_Mesh;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 部位の形状を、色・法線を持つ AviUtl2 の三角形へ変換する。
// ベクトル演算・頂点の表面順序は SYNC_Glasses の Glasses_Mesh を継承する。

interface

uses AviUtl2FilterTypes, AnimalCosplay_Settings;

type
  TVec3 = record
    X, Y, Z: Single;
  end;

  TCubicBezier = array[0..3] of TVec3;

  TSurfaceVertex = record
    Position, Normal: TVec3;
    Occlusion, FurDetail, OutlineWeight: Single;
  end;

  TAnimalMesh = record
    Vertices: TArray<TVertexColorNorm>;
    AnchorWidth, AnchorHeight: Integer;
    HasTransparency: Boolean;
  end;

  TAnimalMeshBuilder = record
  private
    FVertices: TArray<TVertexColorNorm>;
    FCount, FVerticesPerFace: Integer;
    FExtentX, FExtentY: Single;
    FScale, FSin, FCos: TVec3;
    FHalfSpacing, FOutlineWidth: Single;
    FStyle: Integer;
    FOutlineColor: Cardinal;
    FHasTransparency: Boolean;
    function Rotate(const V: TVec3): TVec3;
    function Transform(const V: TSurfaceVertex; Color: Cardinal;
      FlatInRealStyle: Boolean; Opacity: Single): TVertexColorNorm;
    procedure AppendTriangle(const A, B, C: TVertexColorNorm);
    function OutlineVertex(V: TVertexColorNorm; Weight: Single): TVertexColorNorm;
  public
    // 原点を付け根とし、左右一対の部位では鏡像も生成する。
    procedure Init(const Settings: TAnimalCosplaySettings; Paired: Boolean);
    procedure Triangle(const A, B, C: TSurfaceVertex; Color: Cardinal;
      FlatInRealStyle: Boolean = False; Opacity: Single = 1);
    // 頂点列の所有権と、オブジェクト原点を基準にしたアンカー寸法を返す。
    function Finish: TAnimalMesh;
  end;

function Vec(X, Y, Z: Single): TVec3;
function Add(const A, B: TVec3): TVec3;
function Subtract(const A, B: TVec3): TVec3;
function Scale(const V: TVec3; Factor: Single): TVec3;
function Dot(const A, B: TVec3): Single;
function Cross(const A, B: TVec3): TVec3;
function Normalize(const V: TVec3): TVec3;
function BezierPoint(const Curve: TCubicBezier; T: Single): TVec3;

implementation

uses System.Math;

const
  KeyLight: TVec3 = (X:0; Y:-0.60; Z:-0.80);

function Vec(X, Y, Z: Single): TVec3;
begin
  Result.X := X;
  Result.Y := Y;
  Result.Z := Z;
end;

function Add(const A, B: TVec3): TVec3;
begin
  Result := Vec(A.X+B.X, A.Y+B.Y, A.Z+B.Z);
end;

function Subtract(const A, B: TVec3): TVec3;
begin
  Result := Vec(A.X-B.X, A.Y-B.Y, A.Z-B.Z);
end;

function Scale(const V: TVec3; Factor: Single): TVec3;
begin
  Result := Vec(V.X*Factor, V.Y*Factor, V.Z*Factor);
end;

function Dot(const A, B: TVec3): Single;
begin
  Result := A.X*B.X + A.Y*B.Y + A.Z*B.Z;
end;

function Cross(const A, B: TVec3): TVec3;
begin
  Result := Vec(A.Y*B.Z-A.Z*B.Y, A.Z*B.X-A.X*B.Z, A.X*B.Y-A.Y*B.X);
end;

function Normalize(const V: TVec3): TVec3;
var
  LengthSquared: Single;
begin
  LengthSquared := Dot(V,V);
  Result := V;
  if LengthSquared > 0 then Result := Scale(V,1/Sqrt(LengthSquared));
end;

function BezierPoint(const Curve: TCubicBezier; T: Single): TVec3;
var
  U: Single;
begin
  U := 1 - T;
  Result := Add(Add(Scale(Curve[0], U*U*U), Scale(Curve[1], 3*U*U*T)),
    Add(Scale(Curve[2], 3*U*T*T), Scale(Curve[3], T*T*T)));
end;

procedure TAnimalMeshBuilder.Init(const Settings: TAnimalCosplaySettings; Paired: Boolean);
var
  Body, SX, CX, SY, CY, SZ, CZ: Double;
begin
  Body := Settings.BodyScale / 100;
  FScale := Vec(Body*Settings.Width/100, Body*Settings.Height/100,
    Body*Settings.Thickness/100);
  FVerticesPerFace := 3;
  FHalfSpacing := 0;
  if Paired then
  begin
    FVerticesPerFace := 6;
    FHalfSpacing := Settings.Spacing * Body / 2;
  end;
  SinCos(DegToRad(Settings.RotationX), SX, CX);
  SinCos(DegToRad(Settings.RotationY), SY, CY);
  SinCos(DegToRad(Settings.RotationZ), SZ, CZ);
  FSin := Vec(SX, SY, SZ);
  FCos := Vec(CX, CY, CZ);
  FStyle := Settings.Style;
  FHasTransparency := False;
  FOutlineWidth := 1.85 * Body * Sqrt(Settings.Width*Settings.Height) / 100;
  FOutlineColor := Settings.BodyColor;
end;

function TAnimalMeshBuilder.Rotate(const V: TVec3): TVec3;
var
  RX, RY: TVec3;
begin
  RX := Vec(V.X, V.Y*FCos.X-V.Z*FSin.X, V.Y*FSin.X+V.Z*FCos.X);
  RY := Vec(RX.X*FCos.Y+RX.Z*FSin.Y, RX.Y, -RX.X*FSin.Y+RX.Z*FCos.Y);
  Result := Vec(RY.X*FCos.Z-RY.Y*FSin.Z, RY.X*FSin.Z+RY.Y*FCos.Z, RY.Z);
end;

function ColorChannel(Color: Cardinal; Shift: Integer; Light, Lift: Single): Single;
begin
  Result := EnsureRange(((Color shr Shift) and $FF)*Light/255 + Lift, 0, 1);
end;

function TAnimalMeshBuilder.Transform(const V: TSurfaceVertex; Color: Cardinal;
  FlatInRealStyle: Boolean; Opacity: Single): TVertexColorNorm;
var
  P, N: TVec3;
  Diffuse, Light, Lift: Single;
begin
  P := Rotate(Vec(V.Position.X*FScale.X, V.Position.Y*FScale.Y, V.Position.Z*FScale.Z));
  // 非等方スケールに対応するため、法線には逆スケールを適用してから回転する。
  N := Normalize(Rotate(Vec(V.Normal.X/FScale.X, V.Normal.Y/FScale.Y,
    V.Normal.Z/FScale.Z)));
  Diffuse := Max(0, Dot(N, KeyLight));
  Lift := 0;
  case FStyle of
    StyleReal:
      if FlatInRealStyle then
        Light := 1
      else
      begin
        Light := (0.56 + 0.44*Diffuse + V.FurDetail)*(1 - V.Occlusion);
        Lift := (0.045 + 0.025*V.FurDetail)*Sqr(Sqr(Diffuse))*(1 - V.Occlusion);
      end;
    StyleIllustration:
      Light := (0.79 + 0.21*Diffuse)*(1 - 0.60*V.Occlusion);
  else
    Light := (0.95 + 0.05*Diffuse)*(1 - 0.32*V.Occlusion);
  end;

  Result.X := P.X + FHalfSpacing;
  Result.Y := P.Y;
  Result.Z := P.Z;
  Result.R := ColorChannel(Color, 16, Light, Lift);
  Result.G := ColorChannel(Color, 8, Light, Lift);
  Result.B := ColorChannel(Color, 0, Light, Lift);
  Result.A := Opacity;
  Result.NX := N.X;
  Result.NY := N.Y;
  Result.NZ := N.Z;
end;

function Mirrored(V: TVertexColorNorm): TVertexColorNorm;
begin
  V.X := -V.X;
  V.NX := -V.NX;
  Result := V;
end;

procedure TAnimalMeshBuilder.AppendTriangle(const A, B, C: TVertexColorNorm);
begin
  if FCount + FVerticesPerFace > Length(FVertices) then
    SetLength(FVertices, Max(384, Length(FVertices)*2));
  FVertices[FCount] := A;
  FVertices[FCount+1] := B;
  FVertices[FCount+2] := C;
  if FVerticesPerFace = 6 then
  begin
    // 鏡像を取ると表裏が逆転するため、左側の頂点順も反転する。
    FVertices[FCount+3] := Mirrored(A);
    FVertices[FCount+4] := Mirrored(C);
    FVertices[FCount+5] := Mirrored(B);
  end;
  Inc(FCount, FVerticesPerFace);
  FExtentX := Max(FExtentX, Max(Abs(A.X), Max(Abs(B.X), Abs(C.X))));
  FExtentY := Max(FExtentY, Max(Abs(A.Y), Max(Abs(B.Y), Abs(C.Y))));
end;

function TAnimalMeshBuilder.OutlineVertex(V: TVertexColorNorm; Weight: Single): TVertexColorNorm;
var
  Width: Single;
begin
  Width := FOutlineWidth*Weight;
  V.X := V.X + V.NX*Width;
  V.Y := V.Y + V.NY*Width;
  V.Z := V.Z + V.NZ*Width;
  V.NX := -V.NX;
  V.NY := -V.NY;
  V.NZ := -V.NZ;
  V.R := ColorChannel(FOutlineColor, 16, 0.22, 0.025);
  V.G := ColorChannel(FOutlineColor, 8, 0.22, 0.019);
  V.B := ColorChannel(FOutlineColor, 0, 0.22, 0.026);
  Result := V;
end;

procedure TAnimalMeshBuilder.Triangle(const A, B, C: TSurfaceVertex; Color: Cardinal;
  FlatInRealStyle: Boolean; Opacity: Single);
var
  FaceNormal: TVec3;
  VA, VB, VC, OA, OB, OC: TVertexColorNorm;
  Reverse: Boolean;
begin
  FaceNormal := Cross(Subtract(B.Position, A.Position), Subtract(C.Position, A.Position));
  if Dot(FaceNormal, FaceNormal) < 1E-12 then Exit;
  VA := Transform(A, Color, FlatInRealStyle, Opacity);
  VB := Transform(B, Color, FlatInRealStyle, Opacity);
  VC := Transform(C, Color, FlatInRealStyle, Opacity);
  FHasTransparency := FHasTransparency or (Opacity < 1);
  // DrawPoly の表面を時計回りに揃え、外周線は逆向きに送る。
  Reverse := Dot(FaceNormal, Add(Add(A.Normal, B.Normal), C.Normal)) >= 0;
  if (FStyle = StyleAnime) and (A.OutlineWeight+B.OutlineWeight+C.OutlineWeight > 0) then
  begin
    OA := OutlineVertex(VA, A.OutlineWeight);
    OB := OutlineVertex(VB, B.OutlineWeight);
    OC := OutlineVertex(VC, C.OutlineWeight);
    if Reverse then AppendTriangle(OA, OB, OC)
    else AppendTriangle(OA, OC, OB);
  end;
  if Reverse then AppendTriangle(VA, VC, VB)
  else AppendTriangle(VA, VB, VC);
end;

function TAnimalMeshBuilder.Finish: TAnimalMesh;
begin
  SetLength(FVertices, FCount);
  Result.Vertices := FVertices;
  Result.AnchorWidth := Ceil(FExtentX*2 + 2);
  Result.AnchorHeight := Ceil(FExtentY*2 + 2);
  Result.HasTransparency := FHasTransparency;
  FVertices := nil;
  FCount := 0;
end;

end.
