using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /Fortnite.com/Teams }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { Persistable }
using { PropSystem }
using { ShelfSystem }
using { ShopSystem }


Game_Manager := class(creative_device):

    @editable PropManager:Prop_Manager=Prop_Manager{}
    @editable ShelfManagerArea : []shelf_manager_device = array{} #MyAreaShelfManagerでもいい？
    @editable Button : button_device = button_device{}
    @editable RebirthCheckBTN : button_device = button_device{}
    @editable AreaTeleports : []teleporter_device = array{}
    @editable Version : int = 0

    var PlayerMap : [player]Custom_Player = map{}
    var UsedAreas : [int]logic = map{}

    OnBegin<override>()<suspends>:void=
        for (P : GetPlayspace().GetPlayers()):
            AddPlayer(P)

        GetPlayspace().PlayerAddedEvent().Subscribe(AddPlayer)
        GetPlayspace().PlayerRemovedEvent().Subscribe(RemovePlayer)
        Button.InteractedWithEvent.Subscribe(ButtonPressedEvent)
        RebirthCheckBTN.InteractedWithEvent.Subscribe(CheckRebirth)

    AddPlayer(Agent:agent):void=
        if:
            Player := player[Agent]
            not PlayerMap[Player]
            # チームの取得
            TeamCollection := GetPlayspace().GetTeamCollection()
            PlayerTeam := TeamCollection.GetTeam[Player]
            AllTeams := TeamCollection.GetTeams()
            var FoundTeamIndex : int = 0
            for(Index -> T : AllTeams, T = PlayerTeam):
                set FoundTeamIndex = Index
            # チーム番号からエリアを割り当て
            Area := GetFreeArea(FoundTeamIndex)?
            set UsedAreas[Area] = true
        then:
            # セッション用データ
            CP := Custom_Player{
                Player := Player
                AreaId := Area
                GameManager := option{Self}
            }
            if(set PlayerMap[Player] = CP):
                for(idx -> Tele:AreaTeleports, idx = Area):
                    Tele.Teleport(Agent)

            # 永続データが既にある場合
            if(PlayerData := GetSaveData[Player]?):
                set CP.Stones = PlayerData.Stones
                set CP.UnlockedTriggers = PlayerData.UnlockedTriggers
                set CP.NextTriRelease = PlayerData.NextTriRelease
                set CP.NextTriMin = PlayerData.NextTriMin
                set CP.NextTriMax = PlayerData.NextTriMax
                set CP.RebirthCount = PlayerData.RebirthCount
                set CP.RebirthRequiredStones = PlayerData.RebirthRequiredStones
                set CP.StoneMultiplier = PlayerData.StoneMultiplier
                set CP.ShelfSlotItemIds = PlayerData.ShelfSlotItemIds
                set CP.UnlockedShelfCount = PlayerData.UnlockedShelfCount
                ValidatePlayerData(Player, Version)
                # UI初期化
                CP.InitUI(CP.Stones)
                spawn{ DelayedRestore(CP)}
                
                if (MyShelfManager := ShelfManagerArea[CP.AreaId]):
                    # エディタで設定されている棚の最新の数(ボタン)
                    CurrentSlotCount := MyShelfManager.MyAreaShelf.Slots.Length
                    
                    # 保存されているデータの数
                    SavedSlotCount := CP.ShelfSlotItemIds.Length

                    # もし保存データが最新の設定より少なければ、足りない分を追加する
                    if (SavedSlotCount < CurrentSlotCount):
                        Diff := CurrentSlotCount - SavedSlotCount
                        for (I : int = 1..Diff):
                            # 新しいスロットを -1 (空) で埋めて拡張
                            set CP.ShelfSlotItemIds += array{-1}
                            var EmptySneaker : ?creative_prop = false
                            set CP.SpawnedSneakers += array{EmptySneaker} # こちらも同様に
                        Print("スロットを拡張しました: {SavedSlotCount} -> {CurrentSlotCount}")

            else:
                # 永続データが無い場合プレイヤーにバージョンを追加して新規作成
                NewPlayerData : player_save_data = player_save_data{
                    Version := Version
                    }
                if. SetPlayerData[Player, NewPlayerData]    


    DelayedRestore(CP : Custom_Player)<suspends>:void=
        Sleep(2.0)
        # エディタ上で登録されているshlf_manager_deviceのどれを使用するかCP.AreaIdで特定する
        if (MyShelfManager := ShelfManagerArea[CP.AreaId]):
            MyShelfManager.RestoreAllSneakers(CP)
            UpdateAllUnlockBillboards(CP)

    GetFreeArea(TeamIndex : int)<transacts>:?int=
        TargetArea := TeamIndex
        if (not UsedAreas[TargetArea]):
            return option{TargetArea}
        
        return false

    StartIndividualItemEarning(CP : Custom_Player, Item : shop_item_data, TargetSlot : shelf_slot_controller) <suspends> : void =
        var TotalDisplayed : float = 0.0
        var LastShelfAmount : float = 0.0
        TargetBillboard := TargetSlot.SlotData.SlotBillboard # ビルボードを取得
        # この靴が「どの棚」に属しているかをあらかじめ取得しておく
        # TargetSlotの親である MyShelfManager から PlayerShelfNumber (棚番号) を参照
        ShelfNumber := TargetSlot.MyShelfManager.PlayerShelfNumber

        loop:
            # --- 停止判定 ---
            if (not TargetSlot.SlotData.CurrentSneaker?):
                TargetBillboard.SetText(S2M("")) # ビルボードを空にする
                break

            # 現在の棚の合計を取得
            if(CurrentShelfTotal := CP.ShelfEarnings[ShelfNumber]):
                # もし棚の合計が「前回の記録」より減っていたら、誰かが回収した証拠！
                if (CurrentShelfTotal < LastShelfAmount):
                    set TotalDisplayed = 0.0
                # 最新の値を記録
                set LastShelfAmount = CurrentShelfTotal

            # 収益の加算
            CurrentEarnings := Item.GetCalculatedEarnings()
            set TotalDisplayed += CurrentEarnings
            # 表示の更新
            FormattedString := MakeRoundedMessage(TotalDisplayed)
            TargetBillboard.SetText(S2M(FormattedString))
            AddShelfEarning(CP, TargetSlot.GlobalSlotIndex, CurrentEarnings)

            # 安全に値を取り出してから代入する ---
            # if (UpdatedAmount := CP.ShelfEarnings[ShelfNumber]):
            #     set LastShelfAmount = UpdatedAmount
            # --- 【修正2】Sleepをループの最後に持ってくる ---
            # これにより、靴が消えた直後の無駄な計算を防ぎます
            Sleep(Item.TickInterval)

            
    InitializeSneakerOnSlot(CP : Custom_Player, ItemData : shop_item_data, SlotIndex : int, LocalIndex : int, SpawnLocation : vector3, SpawnRotation : rotation, AreaManager : shelf_manager_device) : void =
        # 棚の中の枠をTargetUnitに代入
        if (TargetUnit := AreaManager.ShelfSlots[LocalIndex]):
            SpawnResults := SpawnProp(ItemData.SneakerProp, SpawnLocation, SpawnRotation)
            
            if (Sneaker := SpawnResults(0)?):
                # データの紐付け
                if (set CP.ShelfSlotItemIds[SlotIndex] = ItemData.ItemIndex):
                if (set CP.SpawnedSneakers[SlotIndex] = option{Sneaker}):
                set TargetUnit.SlotData.CurrentSneaker = option{Sneaker}
                set TargetUnit.MaybeCurrentItemData = option{ItemData}
                
                # 収益ループの開始 (TargetUnitを渡す)
                spawn{ StartIndividualItemEarning(CP, ItemData, TargetUnit) }
                
                # ボタン表示
                ButtonLocation := SpawnLocation + vector3{Z := 100.0}
                if (TargetUnit.SlotData.SlotSellButton.TeleportTo[ButtonLocation, SpawnRotation]):
                    TargetUnit.SlotData.SlotSellButton.Enable()

    # 一つの棚のSlotの数を増やしたい場合はこの定数を変更する。
    SlotsPerShelf<public> : int = 2
    # 全体のSlotIndexから、棚番号とローカル番号を計算して返す(Shop_item_data, shelf_manager_device)
    GetShelfLocation<public>(SlotIndex : int)<transacts><decides> : tuple(int, int) =
        # 自分のエリア内の「どの棚デバイス」の「何番目」かを計算
        # 1棚につき何個スロットがあるか？
        ShelfNumber := Floor[(1.0 * SlotIndex) / (1.0 * SlotsPerShelf)]
        LocalIndex := Mod[SlotIndex, SlotsPerShelf]
        # tupleを返します
        (ShelfNumber, LocalIndex)

# ----------------------------------------------
    # 各棚の合計収益
    AddShelfEarning(CP : Custom_Player, SlotIndex : int, Amount : float):void=
        if (LocationData := GetShelfLocation[SlotIndex]):
            ShelfNumber := LocationData(0)
            # 指定された棚の収益を加算
            if (CurrentAmount := CP.ShelfEarnings[ShelfNumber]):
                if(set CP.ShelfEarnings[ShelfNumber] = CurrentAmount + Amount):
                # ここでビルボードの表示を更新する関数を呼ぶ
                UpdateShelfBillBoard(CP, ShelfNumber)

    @editable ShopDevice : shop_device = shop_device{}
    UpdateShelfBillBoard(CP : Custom_Player, ShelfNumber : int):void=
        if:
            # プレイヤーのエリアを取得
            TargetBase := ShopDevice.PlayerBases[CP.AreaId]
            # プレイヤーのエリアの棚を取得
            TargetShelf := TargetBase.Shelves[ShelfNumber]
            Billboard := TargetShelf.IncomeBillboard
            TotalIncome := CP.ShelfEarnings[ShelfNumber]
        then:
            FormattedString := MakeRoundedMessage(TotalIncome)
            Billboard.SetText(S2M("Income: {FormattedString}"))

    # 棚の収益を回収（または盗む）する関数
    CollectShelfEarning(Agent : agent, ShelfNumber : int, RequestAreaId : int):void=
        # 1. 持ち主と、踏んだ人(Collector)の両方を安全に取得する
        if:
            # 持ち主を特定
            OwnerCP := GetPlayerInArea(RequestAreaId)?
            # 踏んだ人を特定 (ここが decides effect なので if の中に書く)
            CollectorCP := PlayerMap[player[Agent]]
            # 持ち主に収益があるか確認
            CurrentShelfAmount := OwnerCP.ShelfEarnings[ShelfNumber]
            CurrentShelfAmount > 0.0
        then:
            
            # 盗んだ（回収した）側の加算
            set CollectorCP.Stones += CurrentShelfAmount
            CollectorCP.UpdateUI(CollectorCP.Stones)
            CollectorCP.SaveStats()

            # 持ち主側のリセット
            if (set OwnerCP.ShelfEarnings[ShelfNumber] = 0.0):
                OwnerCP.SaveStats()
            
            # ビルボード更新（持ち主のデータを元に表示を0にする）
            UpdateShelfBillBoard(OwnerCP, ShelfNumber)
            
            Print("回収成功！額: {CurrentShelfAmount}")
        else:
            Print("回収できませんでした：持ち主が不在、もしくは収益が0です")

    # エリアIDからそのエリアに所属しているプレイヤーを返す
    GetPlayerInArea(TargetAreaId : int)<transacts>:?Custom_Player =
        # PlayerMapをループして、AreaIdが一致する人を探す
        for (PlayerRef -> CP : PlayerMap):
            if (CP.AreaId = TargetAreaId):
                return option{CP}
        return false

    # プレイヤーの全棚のビルボード表示を一括更新する
    UpdateAllUnlockBillboards(CP : Custom_Player):void=
        if:
            SD := ShopDevice  
            # 2. プレイヤーのエリア ID に対応する PlayerBase を取得
            Base := SD.PlayerBases[CP.AreaId]
        then:
            # 3. そのベース（拠点）が持っている棚（Shelves配列）をループで回す
            for (Index -> ShelfManager : Base.Shelves):
                # Index 0は1枚目の棚、Index 1は2枚目の棚...
                
                if (Index < CP.UnlockedShelfCount):
                    # 【購入済み】
                    ShelfManager.UnlockPriceBillboard.SetText(S2M(""))
                    ShelfManager.UnlockTrigger.Disable()
                    # 必要ならここで棚を表示
                else:
                    # 【未購入】
                    if (Index = CP.UnlockedShelfCount):
                        # 次に買うべき棚だけ価格を表示してトリガーを有効化
                        if (Price := ShelfPrices[Index]):
                            FormattedString := MakeRoundedMessage(Price)
                            ShelfManager.UnlockPriceBillboard.SetText(S2M("Next Shelf {FormattedString}"))
                            ShelfManager.UnlockTrigger.Enable()
                        else:
                            ShelfManager.UnlockPriceBillboard.SetText(S2M("Locked"))
                    else:
                        # まだ買えない先の棚
                        ShelfManager.UnlockPriceBillboard.SetText(S2M("???"))
                        ShelfManager.UnlockTrigger.Disable()

    @editable
    ShelfPrices : []float = array{0.0, 1000.0, 2000.0}
    UnlockNextShelf(Agent : agent):void=
        if:
            CP := PlayerMap[Agent]
            CP.UnlockedShelfCount < ShelfPrices.Length
            NextShelfPrice := ShelfPrices[CP.UnlockedShelfCount]
            CP.Stones >= NextShelfPrice
        then:
            set CP.Stones -= NextShelfPrice
            set CP.UnlockedShelfCount += 1
            UpdateAllUnlockBillboards(CP) # ここで表示を更新！
            CP.UpdateUI(CP.Stones)
            CP.SaveStats()
            # 必要に応じて、ここで新しく使えるようになった棚の見た目を更新する処理を呼ぶ
# ----------------------------------------------
    CheckRebirth(InteractingAgent : agent):void=
        if:
            PlayerRef := player[InteractingAgent]
            ExistingPlayerData := GetSaveData[PlayerRef]?
        then:
            Print("データベース転生回数: {ExistingPlayerData.RebirthCount}", ?Duration:=4.0)
            Print("データベース必要資源: {ExistingPlayerData.RebirthRequiredStones}", ?Duration:=4.0)
            Print("データベース倍率: {ExistingPlayerData.StoneMultiplier}", ?Duration:=4.0)
            
            # if の条件式の中で CP を取得する
            if (CP := PlayerMap[PlayerRef]):
                Print("---------------------------", ?Duration:=4.0)
                Print("セッション転生回数: {CP.RebirthCount}", ?Duration:=4.0)
                Print("セッション必要資源: {CP.RebirthRequiredStones}", ?Duration:=4.0)
                Print("セッション倍率: {CP.StoneMultiplier}", ?Duration:=4.0)

    ButtonPressedEvent(InteractingAgent : agent):void=
        if(PlayerRef := player[InteractingAgent]):
            if(CP:=PlayerMap[PlayerRef]):
                if(ExistingPlayerData := GetSaveData[PlayerRef]?):

                    UpdatedPlayerData := player_save_data:
                        Stones := ExistingPlayerData.Stones + 1000.0 * CP.StoneMultiplier
                        MakeSaveData<constructor>(ExistingPlayerData)
                        
                    Print("Stones: {UpdatedPlayerData.Stones}")
                    set CP.Stones = UpdatedPlayerData.Stones
                    CP.UpdateUI(CP.Stones)
                    if. SetPlayerData[PlayerRef, UpdatedPlayerData]


    RemovePlayer(PlayerLeaving: player):void=
        if (CP := PlayerMap[PlayerLeaving]):
            Print("取り除き")
            var NewCustomPlayerMap: [player]Custom_Player = map{}
            for (Key -> Value: PlayerMap, Key <> PlayerLeaving):
                set NewCustomPlayerMap = ConcatenateMaps(NewCustomPlayerMap, map{Key => Value})

            set PlayerMap = NewCustomPlayerMap
            AreaIndex := CP.AreaId
            if(set UsedAreas[AreaIndex] = false):
                Print("Player removed from Area {AreaIndex}")
