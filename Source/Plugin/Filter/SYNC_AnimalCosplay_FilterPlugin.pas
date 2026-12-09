unit SYNC_AnimalCosplay_FilterPlugin;

// Copyright (c) 2026 VRAMの魔術師
// SPDX-License-Identifier: GPL-3.0-only
// 独立したメディアオブジェクトを登録し、インスタンスごとの描画資源を管理する。

interface

uses AviUtl2FilterTypes;

const
  ANIMAL_COSPLAY_REQUIRED_VERSION = 2011600;

// ホストのバージョンに応じ、追加のカメラ API が使用できるか判定する。
procedure InitializeAnimalCosplay(Version: Cardinal);
// DLL 所有の登録テーブルを返す。呼び出し側で解放しない。
function GetAnimalCosplayFilterTable: PFILTER_PLUGIN_TABLE;

implementation

uses
  System.SysUtils, System.SyncObjs, Winapi.Windows, PluginFilterTable,
  AnimalCosplay_Parameters, AnimalCosplay_Renderer;

type
  TAnimalCosplaySession = class
  private
    FLock: TCriticalSection;
    FRenderer: TAnimalCosplayRenderer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Draw(Video: PFILTER_PROC_VIDEO);
  end;

var
  TableRegistered, CameraAPIAvailable: Boolean;

procedure InitializeAnimalCosplay(Version: Cardinal);
begin
  CameraAPIAvailable := Version >= 2011700;
end;

constructor TAnimalCosplaySession.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FRenderer := TAnimalCosplayRenderer.Create;
end;

destructor TAnimalCosplaySession.Destroy;
begin
  FRenderer.Free;
  FLock.Free;
  inherited;
end;

procedure TAnimalCosplaySession.Draw(Video: PFILTER_PROC_VIDEO);
begin
  FLock.Acquire;
  try
    FRenderer.Draw(Video, ReadAnimalCosplaySettings, CameraAPIAvailable);
  finally
    FLock.Release;
  end;
end;

function AnimalCosplayCreate(EffectID: Int64): Pointer; cdecl;
begin
  Result := nil;
  try
    Result := TAnimalCosplaySession.Create;
  except
    // 初期化失敗は nil でホストに伝える。
  end;
end;

procedure AnimalCosplayDestroy(EffectID: Int64; UserData: Pointer); cdecl;
begin
  try
    TAnimalCosplaySession(UserData).Free;
  except
    // DLL 境界で Delphi 例外を捕捉する。
  end;
end;

function AnimalCosplayProcVideo(Video: PFILTER_PROC_VIDEO): Byte; cdecl;
begin
  // DrawPoly で出力済みのため、標準画像の後続出力を止める。
  Result := 0;
  if (Video = nil) or (Video^.Object_ = nil) or (Video^.UserData = nil) then Exit;
  try
    TAnimalCosplaySession(Video^.UserData).Draw(Video);
  except
    on E: Exception do
      OutputDebugString(PWideChar('SYNC_AnimalCosplay render: ' + E.Message));
  end;
end;

function GetAnimalCosplayFilterTable: PFILTER_PLUGIN_TABLE;
begin
  Result := GetPluginTable;
  if TableRegistered then Exit;
  SetupPluginTable(FILTER_FLAG_VIDEO or FILTER_FLAG_INPUT or FILTER_FLAG_USERDATA,
    'アニマルコスプレ', 'SYNC', 'アニマルコスプレ / SYNC_AnimalCosplay',
    AnimalCosplayProcVideo, nil);
  RegisterAnimalCosplayParameters;
  Result^.Func_Create := AnimalCosplayCreate;
  Result^.Func_Destroy := AnimalCosplayDestroy;
  TableRegistered := True;
end;

end.
