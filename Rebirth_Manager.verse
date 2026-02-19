using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
# 永続データ
using { Persistable }
using { TriggerSystem }
using { PropSystem }

Rebirth_Manager := class(creative_device):

    @editable RebirthButton : button_device = button_device{}
    @editable GameManager : Game_Manager = Game_Manager{}
    @editable TriggerManager : Trigger_Manager = Trigger_Manager{}
    @editable PropManager : Prop_Manager = Prop_Manager{}

    # 転生に必要な石の数（例：100万石）
    @editable RebirthRequiredStones : float = 100.0

    OnBegin<override>()<suspends>:void=
        RebirthButton.InteractedWithEvent.Subscribe(OnRebirthInteracted)

    OnRebirthInteracted(Agent:agent):void=
        if:
            Player := player[Agent]
            CP := GameManager.PlayerMap[Player]
        then:
            # 2. CPが存在するなら、石の数をチェックする
            if (CP.Stones >= CP.RebirthRequiredStones):
                Print("転生条件達成！リセット処理を開始します。")
                ExecuteRebirth(Agent, CP)
            else:
                # ここなら CP を使うことができます！
                Print("石が足りません。あと {CP.RebirthRequiredStones - CP.Stones} 必要です。")
        else:
            # 万が一、GameManagerにプレイヤーが登録されていない場合
            Print("エラー: プレイヤーデータが見つかりません。")

    ExecuteRebirth(Agent:agent, CP:Custom_Player):void=
        # --- 2. 収益データ (ShelfEarnings) の一括リセット ---
        # 配列内のすべての要素を 0.0 に置き換えた新しい配列をセットします
        set CP.ShelfEarnings = for (CurrentValue : CP.ShelfEarnings) do 0.0
        # ---靴の物理オブジェクトを消去 ---
        # 転生時に今ある靴を画面から消す処理が必要
        # ShopDevice内のPlayerBases配列から、プレイヤーのエリアのBaseを取得
        if (TargetBase := GameManager.ShopDevice.PlayerBases[CP.AreaId]):
            for (Shelf : TargetBase.Shelves):
                Shelf.ClearAllSneakers(CP) # このような一括削除関数をShelf側に追加推奨

                # 【重要】棚全体の看板を完全に空にする
                Shelf.IncomeBillboard.SetText(S2M(""))

        # 1. セッションデータのリセットと強化
        set CP.Stones = 0.0
        set CP.UnlockedTriggers = array{}
        set CP.UnlockedProps = array{}
        set CP.NextTriMin = 0
        set CP.NextTriMax = 1
        set CP.NextTriRelease = 2
        
        set CP.UnlockedShelfCount = 1 # 最初の1枚に戻す
        # すべてのスロットを空(-1)にする（現在の配列の長さを維持したままリセット）
        var NewSlotIds : []int = array{}
        for (Id : CP.ShelfSlotItemIds):
            set NewSlotIds += array{-1}
        set CP.ShelfSlotItemIds = NewSlotIds

        # 転生ボーナス（回数を+1、倍率を+0.5など）
        set CP.RebirthCount += 1
        set CP.RebirthRequiredStones += 100.0
        set CP.StoneMultiplier += 0.5

        # 2. 永続データの保存（GameManagerのデータ保存関数を呼ぶか、ここで直接書く）
        CP.SaveStats()
        CP.UpdateUI(CP.Stones)

        # 3. 他のマネージャーを再初期化（見た目をリセット）
        # 各マネージャーに作った「Initialize...」関数を再度呼び出す
        TriggerManager.InitializeTriggers(Agent)
        PropManager.InitializeProps(Agent)

        # 各棚の IncomeBillboard も 0 に更新（必要であれば）
        if (TargetBase := GameManager.ShopDevice.PlayerBases[CP.AreaId]):
            for (Shelf : TargetBase.Shelves):
                Shelf.IncomeBillboard.SetText(S2M(""))

        # プロップのリセット (Prop_Manager)
        PropManager.ResetPlayerProps(Agent)

        # トリガーのリセット (Trigger_Manager)
        TriggerManager.ResetPlayerTriggers(Agent)
        
        # ビルボードの表示を更新（"Owned" から "Price" に戻るように）
        GameManager.UpdateAllUnlockBillboards(CP)

        Print("転生完了！現在の倍率: {CP.StoneMultiplier}")