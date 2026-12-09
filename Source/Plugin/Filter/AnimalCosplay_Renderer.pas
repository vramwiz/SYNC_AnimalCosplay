unit AnimalCosplay_Renderer;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// Glasses と同様に法線付きの三角形を AviUtl2 へ渡し、視点に応じて描画する。

interface

uses AviUtl2FilterTypes, AnimalCosplay_Settings, AnimalCosplay_Mesh;

type
  TAnimalCosplayRenderer = class
  private
    FSettings: TAnimalCosplaySettings;
    FMesh: TAnimalMesh;
    FSorted: TArray<TVertexColorNorm>;
    FSortedAxis: TVec3;
    FSortedValid: Boolean;
    procedure Prepare(const Settings: TAnimalCosplaySettings);
    procedure SortForView(const Axis: TVec3);
  public
    // Video は呼び出し中だけ借用し、メッシュと並べ替え結果をインスタンス内に保持する。
    procedure Draw(Video: PFILTER_PROC_VIDEO; const Settings: TAnimalCosplaySettings;
      HasCameraAPI: Boolean);
  end;

implementation

uses System.Math, System.SysUtils, System.Generics.Collections, System.Generics.Defaults,
  AnimalCosplay_CatEar, AnimalCosplay_Tail, AnimalCosplay_CatPaw, AnimalCosplay_CatFoot,
  AnimalCosplay_CatWhiskers, AnimalCosplay_DevilHorn, AnimalCosplay_DevilWings,
  AnimalCosplay_AngelHalo, AnimalCosplay_AngelWings, AnimalCosplay_FairyCrown,
  AnimalCosplay_FairyWings;

const
  WhitePixel: TPIXEL_RGBA = (R:255; G:255; B:255; A:255);
  MaxDrawVertices = 12288;

type
  TDepthFace = record
    Offset: Integer;
    Depth: Single;
  end;

procedure TAnimalCosplayRenderer.Prepare(const Settings: TAnimalCosplaySettings);
begin
  if (Length(FMesh.Vertices) > 0) and CompareMem(@FSettings, @Settings, SizeOf(Settings)) then
    Exit;
  FMesh := Default(TAnimalMesh);
  case Settings.Species of
    SpeciesCat:
      case Settings.Part of
        PartHead: FMesh := BuildCatEar(Settings);
        PartTail: FMesh := BuildTail(Settings);
        PartHandRight, PartHandLeft: FMesh := BuildCatPaw(Settings);
        PartFootRight, PartFootLeft: FMesh := BuildCatFoot(Settings);
        PartWhiskers: FMesh := BuildCatWhiskers(Settings);
      end;
    SpeciesDevil:
      case Settings.Part of
        PartHead: FMesh := BuildDevilHorn(Settings);
        PartBack: FMesh := BuildDevilWings(Settings);
        PartTail: FMesh := BuildTail(Settings);
      end;
    SpeciesAngel:
      case Settings.Part of
        PartHead: FMesh := BuildAngelHalo(Settings);
        PartBack: FMesh := BuildAngelWings(Settings);
      end;
    SpeciesFairy:
      case Settings.Part of
        PartHead: FMesh := BuildFairyCrown(Settings);
        PartBack: FMesh := BuildFairyWings(Settings);
      end;
  end;
  FSettings := Settings;
  FSortedValid := False;
end;

function DepthAxis(const Output: TOBJECT_IMAGE_PARAM): TVec3;
var
  SX, CX, SY, CY: Double;
begin
  // AviUtl2 の標準回転・拡大を考慮した、オブジェクト座標系内の奥行き軸。
  SinCos(DegToRad(Output.RX), SX, CX);
  SinCos(DegToRad(Output.RY), SY, CY);
  Result := Normalize(Vec(-SY*Output.SX, SX*CY*Output.SY, CX*CY*Output.SZ));
end;

procedure TAnimalCosplayRenderer.SortForView(const Axis: TVec3);
var
  V: TArray<TVertexColorNorm>;
  Order: TArray<TDepthFace>;
  I, J: Integer;
begin
  if FSortedValid and CompareMem(@FSortedAxis, @Axis, SizeOf(Axis)) then Exit;
  V := FMesh.Vertices;
  SetLength(Order, Length(V) div 3);
  for I := 0 to High(Order) do
  begin
    J := I*3;
    Order[I].Offset := J;
    Order[I].Depth := (V[J].X+V[J+1].X+V[J+2].X)*Axis.X +
      (V[J].Y+V[J+1].Y+V[J+2].Y)*Axis.Y +
      (V[J].Z+V[J+1].Z+V[J+2].Z)*Axis.Z;
  end;
  TArray.Sort<TDepthFace>(Order, TComparer<TDepthFace>.Construct(
    function(const A, B: TDepthFace): Integer
    begin
      if A.Depth > B.Depth then Exit(-1);
      if A.Depth < B.Depth then Exit(1);
      Result := A.Offset - B.Offset;
    end));
  SetLength(FSorted, Length(V));
  for I := 0 to High(Order) do
    Move(V[Order[I].Offset], FSorted[I*3], 3*SizeOf(TVertexColorNorm));
  FSortedAxis := Axis;
  FSortedValid := True;
end;

procedure Submit(Video: PFILTER_PROC_VIDEO; const Vertices: TArray<TVertexColorNorm>);
var
  Offset, Count: Integer;
begin
  Offset := 0;
  while Offset < Length(Vertices) do
  begin
    Count := Min(MaxDrawVertices, Length(Vertices)-Offset);
    if not Video^.DrawPoly(VERTEX_TRIANGLE_COLOR_NORM, @Vertices[Offset], Count, nil) then
      Exit;
    Inc(Offset, Count);
  end;
end;

procedure TAnimalCosplayRenderer.Draw(Video: PFILTER_PROC_VIDEO;
  const Settings: TAnimalCosplaySettings; HasCameraAPI: Boolean);
var
  Output: TOBJECT_IMAGE_PARAM;
  HasOutput, CameraDepth: Boolean;
  Vertices: TArray<TVertexColorNorm>;
  Axis: TVec3;
begin
  if not Assigned(Video^.DrawPoly) or
    not Assigned(Video^.SetImageData) or not Assigned(Video^.SetCullingState) then Exit;

  Prepare(Settings);
  if Length(FMesh.Vertices) = 0 then Exit;
  Video^.SetImageData(@WhitePixel, 1, 1);
  if Assigned(Video^.SetDefaultAnchor) then
    Video^.SetDefaultAnchor(FMesh.AnchorWidth, FMesh.AnchorHeight);

  HasOutput := Assigned(Video^.GetOutputImageParam) and
    Video^.GetOutputImageParam(nil, 0, @Output, SizeOf(Output));
  if HasOutput and (Output.Alpha <= 0) then Exit;

  CameraDepth := (Video^.Object_^.Flag and OBJECT_FLAG_CAMERA_TARGET) <> 0;
  if HasCameraAPI and Assigned(Video^.GetCameraMode) then
    CameraDepth := Video^.GetCameraMode() <> 0;
  // 半透明の羽はカメラ使用時も奥の面から重ねる。
  if CameraDepth and not FMesh.HasTransparency and (not HasOutput or (Output.Alpha >= 1)) then
    Vertices := FMesh.Vertices
  else
  begin
    Axis := Vec(0, 0, 1);
    if HasOutput then Axis := DepthAxis(Output);
    SortForView(Axis);
    Vertices := FSorted;
  end;

  try
    Video^.SetCullingState(True);
    Submit(Video, Vertices);
  finally
    Video^.SetCullingState(False);
  end;
end;

end.
