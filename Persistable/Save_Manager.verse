using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }

var PlayerSaveMap<public> : weak_map(player , player_save_data) = map{}

player_save_data<public> := class<final><persistable>:
    Version<public>: int = 0
    Stones<public> : float = 0.0
    RebirthRequiredStones<public> : float = 100.0
    UnlockedTriggers<public>:[]int = array{}
    UnlockedProps<public>:[]int = array{}
    NextTriRelease<public>:int=2
    NextTriMin<public>:int=0
    NextTriMax<public>:int=1
    RebirthCount<public> : int = 0
    StoneMultiplier<public> : float = 1.0
    ShelfSlotItemIds<public>: []int = array{-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1}
    UnlockedShelfCount<public> : int = 1

MakeSaveData<public><constructor>(OldTable : player_save_data)<transacts> := player_save_data:
    Stones := OldTable.Stones
    RebirthRequiredStones:=OldTable.RebirthRequiredStones
    UnlockedTriggers:=OldTable.UnlockedTriggers
    UnlockedProps:=OldTable.UnlockedProps
    NextTriRelease:=OldTable.NextTriRelease
    NextTriMin:=OldTable.NextTriMin
    NextTriMax:=OldTable.NextTriMax
    RebirthCount:=OldTable.RebirthCount
    StoneMultiplier:=OldTable.StoneMultiplier
    ShelfSlotItemIds:=OldTable.ShelfSlotItemIds
    UnlockedShelfCount := OldTable.UnlockedShelfCount

SetPlayerData<public>(PlayerRef : player, UpdatedData : player_save_data)<decides><transacts>:?void=
    var Result : ?void = false

    if(PlayerData := GetSaveData[PlayerRef]?, FitsInPlayerMap[UpdatedData]):
        if. set PlayerSaveMap[PlayerRef] = UpdatedData
        set Result = option. void()

    Result


# ===== 取得（必ずMap登録済みを返す）=====
GetSaveData<public>(Player:player)<decides><transacts>:?player_save_data =
    var ResultData : ?player_save_data = false

    if(Player.IsActive[]):
        if(ExistingData := PlayerSaveMap[Player]):
            set ResultData = option. ExistingData

        else if:
            NewData := player_save_data{}
            set PlayerSaveMap[Player] = NewData

        then. set ResultData = option. NewData

    ResultData


ValidatePlayerData<public>(PlayerRef : player, CurrentVersion : int):void=
    if(PlayerData := GetSaveData[PlayerRef]?, PlayerData.Version < CurrentVersion):
        NewPlayerData : player_save_data = player_save_data{Version := CurrentVersion}
        if. SetPlayerData[PlayerRef, NewPlayerData]