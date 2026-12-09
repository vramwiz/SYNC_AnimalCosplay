unit AnimalCosplay_AngelHalo;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 頭上に浮かせる衣装用の輪を、厚みのある閉じたメッシュで作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 頭の上端を原点として、手前から穴が見える角度で輪を返す。
function BuildAngelHalo(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

const
  RingSteps = 80;
  SectionSteps = 16;
  RadialThickness = 9.3;
  AxialThickness = 7.8;
  HaloCenter: TVec3 = (X:0; Y:-75; Z:0);
  TiltSin = 0.438371;
  TiltCos = 0.898794;
  RingUp: TVec3 = (X:0; Y:-TiltCos; Z:-TiltSin);

function BuildAngelHalo(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  Surface: array[0..RingSteps-1, 0..SectionSteps-1] of TSurfaceVertex;
  I, J, NextI, NextJ: Integer;
  Around, Section, MajorRadius: Single;
  SinAround, CosAround, SinSection, CosSection: Double;
  Radial: TVec3;
begin
  Mesh := Default(TAnimalMeshBuilder);
  Mesh.Init(Settings, False);
  MajorRadius := Max(14, Settings.Spacing*0.5);
  for I := 0 to RingSteps-1 do
  begin
    Around := 2*Pi*I/RingSteps;
    SinCos(Around, SinAround, CosAround);
    Radial := Vec(CosAround, -SinAround*TiltSin, SinAround*TiltCos);
    for J := 0 to SectionSteps-1 do
    begin
      Section := 2*Pi*J/SectionSteps;
      SinCos(Section, SinSection, CosSection);
      Surface[I,J].Position := Add(HaloCenter,
        Add(Scale(Radial, MajorRadius + RadialThickness*CosSection),
            Scale(RingUp, AxialThickness*SinSection)));
      Surface[I,J].Normal := Normalize(Add(Scale(Radial, CosSection/RadialThickness),
                                            Scale(RingUp, SinSection/AxialThickness)));
      Surface[I,J].Occlusion := 0.08*(1-CosSection)*0.5;
      // 金色に塗装した表面の細かなむらをリアル描画で加える。
      Surface[I,J].FurDetail := 0.025*Sin(Around*29+Section*5)*Sin(Around*17-Section*6);
      Surface[I,J].OutlineWeight := 0.75;
    end;
  end;

  for I := 0 to RingSteps-1 do
  begin
    NextI := (I+1) mod RingSteps;
    for J := 0 to SectionSteps-1 do
    begin
      NextJ := (J+1) mod SectionSteps;
      Mesh.Triangle(Surface[I,J], Surface[NextI,J], Surface[NextI,NextJ], Settings.BodyColor);
      Mesh.Triangle(Surface[I,J], Surface[NextI,NextJ], Surface[I,NextJ], Settings.BodyColor);
    end;
  end;
  Result := Mesh.Finish;
end;

end.
