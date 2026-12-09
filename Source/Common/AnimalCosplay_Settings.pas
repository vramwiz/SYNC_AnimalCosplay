unit AnimalCosplay_Settings;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 種類・部位に共通する設定値と初期値を定義する。

interface

const
  SpeciesCat = 0;
  SpeciesDevil = 1;
  SpeciesAngel = 2;
  SpeciesFairy = 3;
  PartHead = 0;
  PartTail = 1;
  PartHandRight = 2;
  PartHandLeft = 3;
  PartFootRight = 4;
  PartFootLeft = 5;
  PartWhiskers = 6;
  PartBack = 7;
  StyleReal = 0;
  StyleIllustration = 1;
  StyleAnime = 2;

  DefaultScale = 100;
  DefaultSpacing = 160;
  DefaultHairLength = 100;
  DefaultTailBend = 100;
  DefaultTailDroop = 100;
  DefaultBodyColor = $534D59;
  DefaultAccentColor = $E69CA4;
  DefaultFurColor = $E9D4CD;
  DefaultAngelHaloColor = $DDB65F;
  DefaultAngelWingColor = $F1EEE8;
  DefaultFairyFlowerColor = $FFF6E8;
  DefaultFairyWingColor = $CBF1E2;

type
  TAnimalCosplaySettings = record
    Species, Part, Style: Integer;
    BodyScale, RotationX, RotationY, RotationZ: Single;
    Spacing, Width, Height, Thickness: Single;
    EarBaseCurve, HairLength: Single;
    TailBend, TailDroop: Single;
    BodyColor, AccentColor, FurColor: Cardinal;
  end;

implementation

end.
