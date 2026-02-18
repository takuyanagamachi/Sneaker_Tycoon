using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Simulation }
using { /Verse.org/Assets }
using { /Fortnite.com/UI }
using { /Verse.org/Colors/NamedColors }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { ShelfSystem }
using { ShopSystem }

rarity_tier<public> := enum:
    Common
    Uncommon
    Rare
    Epic
    Legendary

item_icon_data := class<concrete>:
    @editable Icon: ?texture = false

shop_item_data<public>:= class<concrete>:
    @editable ItemIndex<public>: int = 0
    @editable ItemName<public>: string = ""
    @editable var SneakerProp<public>: creative_prop_asset = DefaultCreativePropAsset
    @editable Rarity<public> : rarity_tier = rarity_tier.Common
    @editable ItemPrice<public>: float = 50.0
    @editable ItemIcon: item_icon_data = item_icon_data{}
    @editable TickInterval<public> : float = 2.0
    @editable BaseGoldPerTick<public> : float = 10.0


    var MaybeShopData : ?shop_data = false
    var MaybeShop : ?shop_device = false
    var GameManager : ?Game_Manager = false
    var DisplayBillboard : ?billboard_device = false
    

    GetCalculatedEarnings<public>() : float =
        Multiplier := case(Rarity):
            rarity_tier.Common => 1.0
            rarity_tier.Uncommon => 1.5
            rarity_tier.Rare => 2.0
            rarity_tier.Epic => 3.0
            rarity_tier.Legendary => 5.0
        
        return BaseGoldPerTick * Multiplier


    CheckIfCanBuy(Agent: agent): logic=
        if:
            Player := player[Agent]
            CP := GameManager?.PlayerMap[Player]
            # --- 全て float で統一して比較 ---
            CurrentStones : float = CP.Stones
            # ItemPrice が shop_item_data 内で float ならそのまま、
            # int なら (ItemPrice * 1.0) で float にします
            RequiredAmount : float = ItemPrice 
            
            # float と float を比較する
            CurrentStones >= RequiredAmount
        then:
            set CP.Stones -= RequiredAmount
            CP.UpdateUI(CP.Stones)
            return true
        else:
            return false


    OnBuyButtonClicked(WM: widget_message): void=
        if:
            CP := GameManager?.PlayerMap[WM.Player]
            GM := GameManager?
            ShopDevice := MaybeShop?
        then:
            # 空いている棚（Slot）を探す
            var FoundSlotIndex : ?int = false
            for (Index -> ID : CP.ShelfSlotItemIds; not FoundSlotIndex?):
                if (ID = -1): 
                    # スロット番号から棚番号を割り出す
                    if (LocationData := GM.GetShelfLocation[Index]):
                        ShelfNumber := LocationData(0)
                        # ★アンロック済みの棚数（1, 2, 3...）より小さいインデックス（0, 1, 2...）かチェック
                        if (ShelfNumber < CP.UnlockedShelfCount):
                            set FoundSlotIndex = option{Index}

            if (SlotIndex := FoundSlotIndex?):
                CanBuy := CheckIfCanBuy(WM.Player)
                if:
                    CanBuy = true

                    # 共通関数を実行
                    LocationData := GM.GetShelfLocation[SlotIndex]
                    ShelfNumber := LocationData(0)
                    LocalSlotIndex := LocationData(1)

                    TargetBase := ShopDevice.PlayerBases[CP.AreaId]
                    # その拠点の中の棚(Shelves)配列から対象の棚を取得
                    TargetShelfArea := TargetBase.Shelves[ShelfNumber]
                then:
                    TargetLocation := TargetShelfArea.GetTransform().Translation
                    AdjustedLocation := TargetLocation + vector3{Y := 0.0, Z := 50.0} 

                    # 3. スロットごとの横ずれ（X方向）を計算
                    # LocalSlotIndex(0か1) に基づいて -250.0 ずつずらす
                    Offset := vector3{X := (1.0 * LocalSlotIndex) * -250.0, Y := 0.0, Z := 0.0}

                    FinalSpawnLocation := AdjustedLocation + Offset
                    SpawnRotation := MakeRotationFromYawPitchRollDegrees(0.0, 0.0, 0.0)
    
                    # 共通関数を実行 (no_rollback)
                    GM.InitializeSneakerOnSlot(CP, Self, SlotIndex, LocalSlotIndex, FinalSpawnLocation, SpawnRotation, TargetShelfArea)
                    
                    Print("スロット {SlotIndex} (棚 {ShelfNumber}) に配置しました")
                    CP.SaveStats()
                else:
                    # CanBuyがfalseか、TargetShelfAreaが見つからなかった場合
                    Print("お金が足りないか、棚の設定が正しくありません")
                    if (not ShopDevice.PlayerBases[CP.AreaId]):
                        Print("設定エラー: PlayerBases[{CP.AreaId}] が未登録です")
            else:
                Print("すべての靴箱がいっぱいです（最大2個）")