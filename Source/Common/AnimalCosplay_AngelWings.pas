unit AnimalCosplay_AngelWings;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 衣装用の薄い羽根を重ね、外側が跳ね上がる左右一対の翼を作る。

interface

uses AnimalCosplay_Settings, AnimalCosplay_Mesh;

// 背中側の付け位置を原点として、鏡像の翼を一組返す。
function BuildAngelWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;

implementation

uses System.Math;

type
  TFeather = record
    Root, Tip: TVec3;
    HalfWidth, Bend: Single;
  end;

const
  LengthSteps = 12;
  SectionSteps = 10;
  WingSpacingScale = 0.20;
  FrontAxis: TVec3 = (X:0; Y:0; Z:-1);
  // 長い羽根は外側の上端から胴体側へ扇状に並べる。
  FlightFeathers: array[0..11] of TFeather = (
    (Root:(X:91; Y:-36; Z:33); Tip:(X:208; Y:-104; Z:46); HalfWidth:9.5; Bend:-8),
    (Root:(X:102;Y:-31; Z:34); Tip:(X:197;Y:-82; Z:46); HalfWidth:11; Bend:-7),
    (Root:(X:102;Y:-24; Z:34); Tip:(X:180;Y:-58; Z:45); HalfWidth:12; Bend:-6),
    (Root:(X:97; Y:-15; Z:34); Tip:(X:160;Y:-34; Z:43); HalfWidth:13; Bend:-6),
    (Root:(X:89; Y:-7; Z:33); Tip:(X:141; Y:-12; Z:41); HalfWidth:14; Bend:-5),
    (Root:(X:79; Y:1; Z:31); Tip:(X:122; Y:11; Z:38); HalfWidth:14; Bend:-5),
    (Root:(X:68; Y:7; Z:30); Tip:(X:101; Y:30; Z:35); HalfWidth:14; Bend:-5),
    (Root:(X:54; Y:9; Z:29); Tip:(X:80; Y:44; Z:32); HalfWidth:13; Bend:-4),
    (Root:(X:39; Y:11; Z:27); Tip:(X:58; Y:51; Z:29); HalfWidth:12; Bend:-4),
    (Root:(X:24; Y:9; Z:25); Tip:(X:35; Y:48; Z:26); HalfWidth:11; Bend:-4),
    (Root:(X:11; Y:4; Z:23); Tip:(X:14; Y:34; Z:23); HalfWidth:10; Bend:-3),
    (Root:(X:3; Y:0; Z:21); Tip:(X:5; Y:18; Z:22); HalfWidth:8; Bend:-2));
  // 表裏の短い羽根で長い羽根の根元を覆う。
  CoverFeathers: array[0..9] of TFeather = (
    (Root:(X:6; Y:-5; Z:22); Tip:(X:26; Y:26; Z:25); HalfWidth:10; Bend:-3),
    (Root:(X:17; Y:-12; Z:24); Tip:(X:42; Y:27; Z:28); HalfWidth:12; Bend:-4),
    (Root:(X:29; Y:-18; Z:26); Tip:(X:61; Y:21; Z:31); HalfWidth:12; Bend:-5),
    (Root:(X:39; Y:-26; Z:28); Tip:(X:77; Y:13; Z:34); HalfWidth:12.5; Bend:-5),
    (Root:(X:50; Y:-33; Z:30); Tip:(X:96; Y:-2; Z:36); HalfWidth:13; Bend:-5),
    (Root:(X:61; Y:-40; Z:31); Tip:(X:113; Y:-18; Z:38); HalfWidth:13; Bend:-5),
    (Root:(X:74; Y:-45; Z:32); Tip:(X:131; Y:-33; Z:40); HalfWidth:12.5; Bend:-5),
    (Root:(X:87; Y:-47; Z:33); Tip:(X:148; Y:-49; Z:43); HalfWidth:11.5; Bend:-4),
    (Root:(X:100; Y:-49; Z:34); Tip:(X:165; Y:-61; Z:45); HalfWidth:10.5; Bend:-4),
    (Root:(X:109; Y:-49; Z:34); Tip:(X:180; Y:-72; Z:47); HalfWidth:9.5; Bend:-3));

procedure AddFeather(var Mesh: TAnimalMeshBuilder; const Feather: TFeather;
  Color: Cardinal; DepthOffset, Occlusion, Outline: Single);
var
  Surface: array[1..LengthSteps-1, 0..SectionSteps-1] of TSurfaceVertex;
  Base, Tip: TSurfaceVertex;
  Delta, Along, Side, Front, Offset, Bow, Center, CenterTangent: TVec3;
  Radial, SectionTangent, LengthTangent, N: TVec3;
  I, J, Next: Integer;
  T, Lobe, Radius, RadiusSlope, Thickness: Single;
  SinLength, CosLength, SinSection, CosSection: Double;
begin
  Delta := Subtract(Feather.Tip, Feather.Root);
  Along := Normalize(Delta);
  Side := Normalize(Cross(FrontAxis, Along));
  Front := Cross(Along, Side);
  Offset := Vec(0, 0, DepthOffset);
  Bow := Add(Scale(Side, Feather.Bend), Scale(Front, 0.18*Feather.HalfWidth));
  Thickness := 0.17;

  Base := Default(TSurfaceVertex);
  Base.Position := Add(Feather.Root, Offset);
  Base.Normal := Scale(Along, -1);
  Base.Occlusion := Occlusion;
  Tip := Base;
  Tip.Position := Add(Feather.Tip, Offset);
  Tip.Normal := Along;
  Tip.OutlineWeight := Outline;

  for I := Low(Surface) to High(Surface) do
  begin
    T := (1-Cos(Pi*I/LengthSteps))*0.5;
    SinCos(Pi*T, SinLength, CosLength);
    Lobe := Power(SinLength, 0.60);
    Radius := Feather.HalfWidth*Lobe*(1-0.16*T);
    RadiusSlope := Radius*0.60*Pi*CosLength/SinLength - Feather.HalfWidth*0.16*Lobe;
    Center := Add(Add(Base.Position, Scale(Delta, T)), Scale(Bow, SinLength));
    CenterTangent := Add(Delta, Scale(Bow, Pi*CosLength));
    for J := 0 to SectionSteps-1 do
    begin
      SinCos(2*Pi*J/SectionSteps, SinSection, CosSection);
      Radial := Add(Scale(Side, CosSection), Scale(Front, Thickness*SinSection));
      SectionTangent := Add(Scale(Side, -SinSection), Scale(Front, Thickness*CosSection));
      LengthTangent := Add(CenterTangent, Scale(Radial, RadiusSlope));
      N := Normalize(Cross(SectionTangent, LengthTangent));
      Surface[I,J].Position := Add(Center, Scale(Radial, Radius));
      Surface[I,J].Normal := N;
      Surface[I,J].Occlusion := Occlusion + 0.04*CosSection*CosSection;
      Surface[I,J].FurDetail := 0.018*Sin(31*T-9*Abs(CosSection))*SinLength;
      // 羽根が密集する根元と表裏の平らな面では縁取りを弱める。
      Surface[I,J].OutlineWeight := Outline*Min(2.5*T, 1.0)*Abs(CosSection);
    end;
  end;

  for J := 0 to SectionSteps-1 do
  begin
    Next := (J+1) mod SectionSteps;
    Mesh.Triangle(Base, Surface[Low(Surface),J], Surface[Low(Surface),Next], Color);
    for I := Low(Surface) to High(Surface)-1 do
    begin
      Mesh.Triangle(Surface[I,J], Surface[I+1,J], Surface[I+1,Next], Color);
      Mesh.Triangle(Surface[I,J], Surface[I+1,Next], Surface[I,Next], Color);
    end;
    Mesh.Triangle(Tip, Surface[High(Surface),Next], Surface[High(Surface),J], Color);
  end;
end;

function BuildAngelWings(const Settings: TAnimalCosplaySettings): TAnimalMesh;
var
  Mesh: TAnimalMeshBuilder;
  WingSettings: TAnimalCosplaySettings;
  I: Integer;
begin
  Mesh := Default(TAnimalMeshBuilder);
  WingSettings := Settings;
  WingSettings.Spacing := Settings.Spacing*WingSpacingScale;
  Mesh.Init(WingSettings, True);

  for I := Low(FlightFeathers) to High(FlightFeathers) do
    AddFeather(Mesh, FlightFeathers[I], Settings.BodyColor, 0.36*I, 0.055, 0.55);
  for I := Low(CoverFeathers) to High(CoverFeathers) do
  begin
    AddFeather(Mesh, CoverFeathers[I], Settings.BodyColor, -4.0+0.30*I, 0.02, 0.24);
    AddFeather(Mesh, CoverFeathers[I], Settings.BodyColor, 5.0+0.25*I, 0.035, 0.24);
  end;
  Result := Mesh.Finish;
end;

end.
