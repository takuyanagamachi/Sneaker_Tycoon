
using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
# 永続データ
using { Persistable }

prop_area_group := class<concrete>():
    @editable Props : []Custom_Prop = array{}

Prop_Manager<public> := class(creative_device):

    @editable PropGroups : []prop_area_group = array{}
    @editable GameManager : ?Game_Manager = false

    OnBegin<override>()<suspends>:void=
         for(Group : PropGroups, P : Group.Props):
            P.InitPosition()
            P.Prop.Hide()
        # Sleepがないとプロップの永続データ読み込みがFalseになる
        Sleep(1.0)
        for (P : GetPlayspace().GetPlayers()):
            InitializeProps(P)

        GetPlayspace().PlayerAddedEvent().Subscribe(InitializeProps)

    InitializeProps<public>(Agent:agent):void=
        if:
            PlayerRef := player[Agent]
            CP := GameManager?.PlayerMap[PlayerRef]
            # 自分のエリアのグループを取得
            MyPropGroup := PropGroups[CP.AreaId]
            MyProps := MyPropGroup.Props
        then:
            Print("エリア{CP.AreaId}のプロップを初期化中...")
            
            # 既にアンロックされているものを一旦すべて隠し、初期状態にする
            for(P : MyProps):
                P.Prop.Hide()
                # もしCustom_Propクラスにリセット用の関数（位置を戻すなど）があればここで呼ぶ
                P.ResetProp()

            for(idx -> P : MyProps):
                set P.Identifier = idx
                set P.PropManager = option{Self}
                set P.GameManager = GameManager

            # 2. 永続データから復元
            if (ExistingPlayerData := GetSaveData[PlayerRef]?):
                for(Id : ExistingPlayerData.UnlockedProps):
                    if(P := MyProps[Id]):
                        spawn{ P.Unlock() }

    UnlockProp<public>(TriggerId:int, Agent:?agent):void =
        if:
            Player := player[Agent?]
            CP := GameManager?.PlayerMap[Player]
            # 自分のエリアのプロップを取得
            TargetProp := PropGroups[CP.AreaId].Props[TriggerId]
            # まだアンロックされていないか確認
            not CP.UnlockedProps.Find[TriggerId]
        then:
            # 1. 出現演出
            spawn { TargetProp.Unlock() }

            # 2. セッションデータの更新
            set CP.UnlockedProps += array{TriggerId}

            # 3. 永続保存
            CP.SaveStats()

    # 転生時に呼び出すリセット関数
    ResetPlayerProps<public>(Agent:agent):void=
        # CP.UnlockedProps が空になっていれば全て隠されます。
        InitializeProps(Agent)
