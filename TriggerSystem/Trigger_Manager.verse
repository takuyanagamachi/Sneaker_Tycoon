using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
# 永続データ
using { Persistable }

# エリアごとのトリガーを束ねるためのクラス
trigger_area_group := class<concrete>():
    @editable Triggers : []Custom_Trigger = array{}

Trigger_Manager<public> := class(creative_device):

    @editable TriggerGroups : []trigger_area_group = array{}
    @editable StatusBTN:button_device=button_device{}
    @editable SuccessAudio:audio_player_device=audio_player_device{}
    @editable FailAudio:audio_player_device=audio_player_device{}
    @editable var GameManager : ?Game_Manager = false

    OnBegin<override>()<suspends>:void=
        # Sleepがないとプロップの永続データ読み込みがFalseになる
        Sleep(1.0)
        for (P : GetPlayspace().GetPlayers()):
            InitializeTriggers(P)

        GetPlayspace().PlayerAddedEvent().Subscribe(InitializeTriggers)

        StatusBTN.InteractedWithEvent.Subscribe(CheckBTN)

    InitializeTriggers<public>(Agent:agent):void=
        if:
            PlayerRef := player[Agent]
            CP := GameManager?.PlayerMap[PlayerRef]
            ExistingPlayerData := GetSaveData[PlayerRef]?
            # TriggerGroups[エリアID] の中の .Triggers 配列を取り出す
            MyAreaGroup := TriggerGroups[CP.AreaId]
            MyAreaTriggers := MyAreaGroup.Triggers
        then:
            # 1. 自分のエリアのボタンだけを初期化
            for(idx -> T : MyAreaTriggers):
                set T.Identifier = idx
                set T.TriggerManager = Self
                set T.GameManager = GameManager
                T.Trigger.TriggeredEvent.Subscribe(T.Unlock)
                T.Trigger.Disable()
                T.PriceVFX.Disable()
                T.ButtonVFX.Disable()

            # 次に出すべき範囲を有効化
            for(Id -> T : MyAreaTriggers):
                if:
                    not ExistingPlayerData.UnlockedTriggers.Find[Id]
                    Id >= ExistingPlayerData.NextTriMin
                    Id <= ExistingPlayerData.NextTriMax
                then:
                    T.Trigger.Enable()
                    T.PriceVFX.Enable()
                    T.ButtonVFX.Enable()

    UnlockNextTrigger(Agent:?agent):void=
        if:
            Player := player[Agent?]
            CP := GameManager?.PlayerMap[Player]
            CP.UnlockedTriggers.Length >= CP.NextTriRelease
            MyAreaGroup := TriggerGroups[CP.AreaId] # 追加
            MyAreaTriggers := MyAreaGroup.Triggers  # 追加
        then:
            # メモリ上の値を更新（+2で統一）
            set CP.NextTriMin += 2
            set CP.NextTriMax += 2
            set CP.NextTriRelease += 2
            for(idx -> T : MyAreaTriggers, idx >= CP.NextTriMin, idx <= CP.NextTriMax):
                T.Trigger.Enable()
                T.PriceVFX.Enable()
                T.ButtonVFX.Enable()
            # 2. 保存処理（CPの最新値をそのまま使う）
            if:
                ExistingPlayerData := GetSaveData[Player]?
                UpdatedPlayerData := player_save_data:
                    NextTriRelease := CP.NextTriRelease
                    NextTriMin := CP.NextTriMin
                    NextTriMax := CP.NextTriMax
                    MakeSaveData<constructor>(ExistingPlayerData)
                SetPlayerData[Player, UpdatedPlayerData]
    

    CheckBTN(Agent:agent) : void=
        if:
            PlayerRef := player[Agent]
            CP := GameManager?.PlayerMap[PlayerRef]
            ExistingPlayerData := GetSaveData[PlayerRef]?
        then:
            Print("--- プレイヤー状況確認 ---",?Duration:=4.0)
            Print("エリアID：{CP.AreaId}",?Duration:=4.0)
            Print("セッショントリガ範囲: {CP.NextTriMin} - {CP.NextTriMax}",?Duration:=4.0)
            Print("アンロック済み数: {CP.UnlockedTriggers.Length}",?Duration:=4.0)
            Print("データトリガ範囲{ExistingPlayerData.NextTriMin} - {ExistingPlayerData.NextTriMax}",?Duration:=4.0)

    # 転生時に呼び出すリセット関数
    ResetPlayerTriggers<public>(Agent:agent):void=
        if:
            PlayerRef := player[Agent]
            CP := GameManager?.PlayerMap[PlayerRef]
            MyAreaTriggers := TriggerGroups[CP.AreaId].Triggers
        then:
            # 一旦すべてのトリガーとVFXを無効化
            for(T : MyAreaTriggers):
                T.Trigger.Disable()
                T.PriceVFX.Disable()
                T.ButtonVFX.Disable()
            
            # 初期状態（NextTriMin/Maxの範囲）だけを有効化
            InitializeTriggers(Agent)