using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { ShopSystem }

# --以下、棚の実体--
shelf_slot<public>:= class<concrete>:
    # 棚の1枠に付随する売却ボタン
    @editable SlotSellButton<public>: button_device = button_device{}
    @editable SlotBillboard<public>: billboard_device = billboard_device{}
    # 今この枠に置かれているスニーカーの実体
    var CurrentSneaker<public>: ?creative_prop = false
    

# エリアごとの棚全体を管理するクラス
shelf_manager<public> := class<concrete>:
    # どのエリアの棚なのか決める
    @editable AreaId<public>: int = 0
    # 靴箱の中の一つの枠の配列
    @editable Slots<public> : []shelf_slot = array{}

# 一つづつの各棚を作成
shelf_slot_controller<public>:= class():
    SlotData<public>: shelf_slot
    # SlotIndex<public>: int
    LocalSlotIndex<public>: int  # 棚の中の番号 (0 or 1)
    GlobalSlotIndex<public>: int # 全体の番号 (0, 1, 2, 3, 4, 5)
    MyShelfManager<public>: shelf_manager_device
    var MaybeCurrentItemData<public>: ?shop_item_data = false

    OnSellButtonClicked(Agent: agent): void =
        if:
            PlayerRef := player[Agent]
            GM := MyShelfManager.GameManager?
            CP := GM.PlayerMap[PlayerRef]
            ItemPrice:=MaybeCurrentItemData?.ItemPrice
            CP.AreaId = MyShelfManager.MyAreaShelf.AreaId
        then:
            # --- お金の加算処理（半分にする） ---
            RefundAmount : float = ItemPrice / 2.0
            
            set CP.Stones += RefundAmount
            CP.UpdateUI(CP.Stones)

            # 1. 靴を消す
            if (Sneaker := SlotData.CurrentSneaker?):
                Sneaker.Dispose()
            set SlotData.CurrentSneaker = false

            # 2. プレイヤーデータを更新
            if:
                set CP.ShelfSlotItemIds[GlobalSlotIndex] = -1
                set CP.SpawnedSneakers[GlobalSlotIndex] = false
            then:
                CP.SaveStats()
                # 3. ボタンを隠す
                SlotData.SlotSellButton.Disable()
                if(SlotData.SlotSellButton.TeleportTo[vector3{Z := -1000.0}, IdentityRotation()]):


shelf_manager_device<public>:= class(creative_device):
    # エディタで設定した棚各プレイヤーエリアのデータを紐付ける
    @editable MyAreaShelf<public>: shelf_manager = shelf_manager{}
    @editable var GameManager : ?Game_Manager = false
    @editable ShopDevice : shop_device = shop_device{}
    @editable IncomeBillboard<public>:billboard_device=billboard_device{}
    @editable CollectTrigger : trigger_device = trigger_device{}

    @editable MyAreaId : int = 0      # どのプレイヤーのエリアか (0, 1, 2...)
    @editable MyShelfIndex : int = 0  # そのエリア内の何番目の棚か (0, 1, 2...)

    var DefaultShelfLocation<public> : vector3 = vector3{}
    # 各靴箱の個数の管理
    var ShelfSlots<public> : []shelf_slot_controller = array{}
    @editable UnlockTrigger<public>: trigger_device = trigger_device{} # 棚購入用トリガー
    @editable UnlockPriceBillboard<public>: billboard_device = billboard_device{} # 価格表示用
    @editable SlotOffset : int = 0
    @editable PlayerShelfNumber<public>: int = 0  # そのプレイヤの何番目の棚か

    OnBegin<override>()<suspends>:void=
        set DefaultShelfLocation = GetTransform().Translation
        UnlockTrigger.TriggeredEvent.Subscribe(OnUnlockTriggered)
        Sleep(1.0)
        
        # エディタ上で作成された分だけshelf_slot(SellButonとcurrentSneaker)クラスを元に
        # shelf_slot_controllerを作成する。
        for (Index -> Slot : MyAreaShelf.Slots):
            # 全体のスロット番号を計算 (例: 1枚目の棚なら 0,1 / 2枚目の棚なら 2,3)
            CalculatedGlobalIndex := (PlayerShelfNumber * 2) + Index
            NewPerShelf := shelf_slot_controller{
                SlotData := Slot,
                LocalSlotIndex := Index,
                GlobalSlotIndex := CalculatedGlobalIndex, # ここで渡す
                MyShelfManager := Self
                }
            
            # ボタンの初期設定
            NewPerShelf.SlotData.SlotSellButton.Disable()
            NewPerShelf.SlotData.SlotSellButton.InteractedWithEvent.Subscribe(NewPerShelf.OnSellButtonClicked)
            
            set ShelfSlots += array{NewPerShelf}

        CollectTrigger.TriggeredEvent.Subscribe(OnCollectTriggered)
        Print("エリア {MyAreaShelf.AreaId} のスロット {ShelfSlots.Length} 個を初期化しました")

    # 棚購入のトリガーが踏まれた時の処理
    OnUnlockTriggered(MaybeAgent : ?agent):void=
        if:
            Agent := MaybeAgent?
            GM := GameManager?
            CP := GM.PlayerMap[Agent]
            # 【重要】プレイヤーのエリアIDと、この棚マネージャーのエリアIDが一致するか
            CP.AreaId = MyAreaShelf.AreaId # AreaIdは以前設定したエリア番号
        then:
            GM.UnlockNextShelf(Agent)
        else:
            Print("これはあなたの棚ではありません！")

    OnCollectTriggered(MaybeAgent : ?agent):void=
        if (Agent := MaybeAgent?, GM := GameManager?):
            GM.CollectShelfEarning(Agent, MyShelfIndex, MyAreaId)

    # 前回までのゲームで保存されている全ての靴を復元する
    RestoreAllSneakers<public>(CP : Custom_Player):void=
        for (SlotIndex -> ItemID : CP.ShelfSlotItemIds):
            if (ItemID <> -1): # <>は等しくなければTrue
                SpawnSneakerAtSlot(CP, SlotIndex, ItemID)


    # この関数はfor文で回っていてゲームを開始して既に購入済みの靴にのみ反応する
    SpawnSneakerAtSlot(CP : Custom_Player, SlotIndex : int, ItemID : int):void=
        if:
            GM := GameManager?
            # 共通関数を実行(GameManager)
            LocationData := GM.GetShelfLocation[SlotIndex]
            ShelfNumber := LocationData(0)
            LocalSlotIndex := LocationData(1)
            ShelfNumber < CP.UnlockedShelfCount
            # 1. アイテムデータの特定
            FirstShop := ShopDevice.ShopsData[0]
            var FoundItem : ?shop_item_data = false
            # Itemは配列のshop_item_dataクラス
            for (Item : FirstShop.ShopItemsData):
                if (Item.ItemIndex = ItemID; not FoundItem?):
                    set FoundItem = option{Item}
            ItemData := FoundItem?

            # 3. 対象の棚デバイスを取得
            TargetBase := ShopDevice.PlayerBases[CP.AreaId]
            TargetShelfArea := TargetBase.Shelves[ShelfNumber]
        then:
            # 4. 座標計算 (対象の棚デバイスの位置を基準にする)
            TargetLocation := TargetShelfArea.GetTransform().Translation
            AdjustedLocation := TargetLocation + vector3{Y := 0.0, Z := 50.0} # 高さと前後の微調整
            # 横ずれのオフセット (LocalSlotIndex 0か1 を使用)
            Offset := vector3{X := (1.0 * LocalSlotIndex) * -250.0, Y := 0.0, Z := 0.0}
            
            FinalSpawnLocation := AdjustedLocation + Offset
            SpawnRotation := MakeRotationFromYawPitchRollDegrees(0.0, 0.0, 0.0)
            # SlotIndexはプレイヤーのShelfSlotItemIds配列の何番目か、 LocalSlotIndexは棚の中の何処のSlotか
            GM.InitializeSneakerOnSlot(CP, ItemData, SlotIndex, LocalSlotIndex, FinalSpawnLocation, SpawnRotation, TargetShelfArea)

        else:
            Print("❌アイテム復元失敗: ID {ItemID} または棚の設定が見つかりません")


    
    ClearAllSneakers<public>(CP : Custom_Player):void=
        for (LocalIndex -> Slot : MyAreaShelf.Slots):
            # SlotOffsetは各棚から始まるSlot番号0、2、4、6(もし各棚のSlotが最大2つだった場合)
            GlobalIndex := SlotOffset + LocalIndex
            
            # GlobalIndex を使ってプレイヤーデータを参照
            if (ValFromTable : ?creative_prop = CP.SpawnedSneakers[GlobalIndex]):
                if (Sneaker := ValFromTable?):
                    Sneaker.Dispose()
            
            set Slot.CurrentSneaker = false
            if (set CP.SpawnedSneakers[GlobalIndex] = false):
            if (set CP.ShelfSlotItemIds[GlobalIndex] = -1):
            
            # ビルボードとボタンのリセット
            Slot.SlotBillboard.SetText(S2M("Empty"))
            if (Slot.SlotSellButton.TeleportTo[vector3{Z := -1000.0}, IdentityRotation()]):
            # 2. 棚全体の収益データと表示のリセット（ループの外で1回だけ実行）
            # このデバイスが担当する棚番号（MyShelfIndex）を使用
            if (set CP.ShelfEarnings[MyShelfIndex] = 0.0):
                Print("棚 {MyShelfIndex} の収益をリセットしました")
            IncomeBillboard.SetText(S2M("Income: 0"))