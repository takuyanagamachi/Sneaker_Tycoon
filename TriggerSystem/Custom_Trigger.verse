using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/SpatialMath }
# 永続データ
using { Persistable }

Custom_Trigger := class():

    @editable Trigger:trigger_device=trigger_device{}
    @editable PriceVFX:vfx_spawner_device=vfx_spawner_device{}
    @editable ButtonVFX:vfx_spawner_device=vfx_spawner_device{}
    @editable Cost:float=0.0
    @editable var TriggerAreaId : int = 0
    var Identifier : int = 0
    var TriggerManager : Trigger_Manager = Trigger_Manager{}
    var GameManager : ?Game_Manager = false

    Unlock(Agent:?agent) : void=
        if:
            A := Agent?
            Player := player[Agent?]
            GM := GameManager?
            CP := GM.PlayerMap[Player]
            # 条件チェックを1箇所に集約
            CP.AreaId = TriggerAreaId
            not CP.UnlockedTriggers.Find[Identifier]
            CP.Stones >= Cost
        then:
            # 1. まずメモリ上の数値を更新
            set CP.Stones -= Cost
            set CP.UnlockedTriggers += array{Identifier}
            CP.UpdateUI(CP.Stones)

            # 2. 本人の保存関数を呼ぶ
            CP.SaveStats()

            # 3. 演出と次の処理
            Trigger.Disable()
            PriceVFX.Disable()
            ButtonVFX.Disable()
            TriggerManager.UnlockNextTrigger(Agent) 
            TriggerManager.SuccessAudio.Play(A)
            GM.PropManager.UnlockProp(Identifier, Agent)
        else:
            if:
                A := Agent?
            then:    
                TriggerManager.FailAudio.Play(A)