library SYNC_AnimalCosplay;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only

// アニマルコスプレの AviUtl2 DLL 境界。登録と終了の入口を公開する。
// Delphi 例外は C コールバックの外へ漏らさない。

{$ALIGN 8}

uses
  AviUtl2FilterTypes in 'Source\Lib\AviUtl2FilterTypes.pas',
  PluginFilterTable in 'Source\Lib\FilterTable\PluginFilterTable.pas',
  AnimalCosplay_Settings in 'Source\Common\AnimalCosplay_Settings.pas',
  AnimalCosplay_Mesh in 'Source\Common\AnimalCosplay_Mesh.pas',
  AnimalCosplay_CatEar in 'Source\Common\AnimalCosplay_CatEar.pas',
  AnimalCosplay_Tail in 'Source\Common\AnimalCosplay_Tail.pas',
  AnimalCosplay_CatPaw in 'Source\Common\AnimalCosplay_CatPaw.pas',
  AnimalCosplay_CatFoot in 'Source\Common\AnimalCosplay_CatFoot.pas',
  AnimalCosplay_CatWhiskers in 'Source\Common\AnimalCosplay_CatWhiskers.pas',
  AnimalCosplay_DevilHorn in 'Source\Common\AnimalCosplay_DevilHorn.pas',
  AnimalCosplay_DevilWings in 'Source\Common\AnimalCosplay_DevilWings.pas',
  AnimalCosplay_AngelHalo in 'Source\Common\AnimalCosplay_AngelHalo.pas',
  AnimalCosplay_AngelWings in 'Source\Common\AnimalCosplay_AngelWings.pas',
  AnimalCosplay_FairyCrown in 'Source\Common\AnimalCosplay_FairyCrown.pas',
  AnimalCosplay_FairyWings in 'Source\Common\AnimalCosplay_FairyWings.pas',
  AnimalCosplay_Renderer in 'Source\Plugin\Filter\AnimalCosplay_Renderer.pas',
  AnimalCosplay_Parameters in 'Source\Plugin\Filter\AnimalCosplay_Parameters.pas',
  SYNC_AnimalCosplay_FilterPlugin in 'Source\Plugin\Filter\SYNC_AnimalCosplay_FilterPlugin.pas';

{$R *.res}

// ホストのバージョンを確認し、DLL 所有の登録テーブルを初期化する。
// 非対応バージョンと初期化失敗は 0 を返す。
function InitializePlugin(Version: Cardinal): Byte; cdecl;
begin
  Result := 0;
  try
    if Version < ANIMAL_COSPLAY_REQUIRED_VERSION then Exit;
    InitializeAnimalCosplay(Version);
    GetAnimalCosplayFilterTable;
    Result := 1;
  except
    // 初期化失敗は戻り値でホストへ伝える。
  end;
end;

// 描画資源はホストのfunc_destroyでエフェクトごとに解放する。
procedure UninitializePlugin; cdecl;
begin
end;

// 公式 SDK 形式の最低対応バージョン番号を返す。
function RequiredVersion: Cardinal; cdecl;
begin
  Result := ANIMAL_COSPLAY_REQUIRED_VERSION;
end;

// DLL 所有の登録テーブルを返す。取得失敗時は nil を返す。
function GetFilterPluginTable: PFILTER_PLUGIN_TABLE; cdecl;
begin
  Result := nil;
  try
    Result := GetAnimalCosplayFilterTable;
  except
    // 登録失敗時はテーブルを返さずホスト側へ判断を委ねる。
  end;
end;

exports
  RequiredVersion name 'RequiredVersion',
  InitializePlugin name 'InitializePlugin',
  UninitializePlugin name 'UninitializePlugin',
  GetFilterPluginTable name 'GetFilterPluginTable';

begin
end.
