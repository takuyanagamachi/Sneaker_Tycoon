using { /Fortnite.com/Devices }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Simulation }
using { /Verse.org/Assets }
using { /Fortnite.com/UI }
using { /Verse.org/Colors/NamedColors }
using { /UnrealEngine.com/Temporary/SpatialMath }
using{ Verse }
using { ShelfSystem }

agent_shop_data := class:
    var CurrentPage : int = -1
    var CurrentShopData : shop_data = shop_data{}
    var ShopCanvas : canvas = canvas{}

# ----------------------------------------------
shop_data<public>:= class<concrete>:
    @editable ShopName : string = ""
    # @editable LevelToUnlock : int = 0
    @editable ShopItemsData<public>: []shop_item_data = array{}
    @editable ButtonToOpen : button_device = button_device{}
    @editable var GameManager : ?Game_Manager = false

    var MaxPages : int = 0
    var MaybeShop : ?shop_device = false

    OnBegin():void =
        if (ShopDevice := MaybeShop?):
            if (NewMaxPages := Ceil[((ShopItemsData.Length - 1) * 1.0) / (ShopDevice.ItemsPerSide * 1.0)]):
                set MaxPages = NewMaxPages

            for (ShopItemData : ShopItemsData):
                set ShopItemData.MaybeShopData = option{Self}
                set ShopItemData.GameManager = GameManager
                set ShopItemData.MaybeShop = MaybeShop
            ButtonToOpen.InteractedWithEvent.Subscribe(OnButtonClicked)


    OnButtonClicked(Agent: agent):void=
        if (ShopDevice:=MaybeShop?):
            # AgentLevel := ShopDevice.LevelSystem.GetPlayerLevel(Agent)       
            # if(AgentLevel>=LevelToUnlock):
                ShopDevice.InitUi(Agent, Self)
# ----------------------------------------------
player_base_area<public>:= class<concrete>:
    @editable PlayerId<public> : int = 0
    # このプレイヤーが所有する棚のリスト
    @editable Shelves<public> : []shelf_manager_device = array{}
# ----------------------------------------------
shop_device<public>:= class(creative_device):

    @editable ItemsPerSide : int = 4
    # @editable LevelSystem : level_system = level_system{}
    @editable ShopsData<public>: []shop_data = array{}

    # 各エリア(プレイヤ)のマネージャーを登録する枠
    @editable PlayerBases<public> : []player_base_area = array{}

    var AgentShopData : [agent]agent_shop_data = map{}
    
    OnBegin<override>()<suspends>: void =
        for(AllPlayers : GetPlayspace().GetPlayers(), Player :=player[AllPlayers]):
            OnPlayerJoined(Player)

        GetPlayspace().PlayerAddedEvent().Subscribe(OnPlayerJoined)

        #2 既に登録済みのAgentShopData内でshop_dataクラスを継承しているのでShopsDataが使用できる
        for(ShopData: ShopsData):
            set ShopData.MaybeShop = option{Self}
            ShopData.OnBegin()

    # agent_shop_dataクラスをインスタンス化
    OnPlayerJoined(Player : player): void =
        if:
            not AgentShopData[Player]
            set AgentShopData[Player] = agent_shop_data{}

    OnNextPageClicked(WM: widget_message): void =
        if (AgentData := AgentShopData[WM.Player]):
            if(AgentData.CurrentPage < AgentData.CurrentShopData.MaxPages - 1):
                set AgentData.CurrentPage += 1
                RemoveUi(WM.Player)
                InitUi(WM.Player, AgentData.CurrentShopData)

    OnPreviousPageClicked(WM: widget_message):void=
        if (AgentData := AgentShopData[WM.Player]):
            if (AgentData.CurrentPage > 0):
                set AgentData.CurrentPage -= 1
                RemoveUi(WM.Player)
                InitUi(WM.Player, AgentData.CurrentShopData)


    OnExitClicked(WM: widget_message): void =
        RemoveUi(WM.Player)
        if (AgentData := AgentShopData[WM.Player]):
            set AgentData.CurrentPage = -1
            set AgentData.CurrentShopData = shop_data{}
            set AgentData.ShopCanvas = canvas{}

    RemoveUi(Agent: agent):void=
        if (Player:=player[Agent],PlayerUI:=GetPlayerUI[Player],Widget:=AgentShopData[Player].ShopCanvas):
            PlayerUI.RemoveWidget(Widget)
            Widget.SetVisibility(widget_visibility.Hidden)


    InitUi(Agent: agent, ShopData: shop_data):void =
        var Background:color_block=color_block{DefaultColor:=Black, DefaultOpacity := 0.4}

        var ExitButton: button_quiet=button_quiet{DefaultText:=S2M("EXIT")}
        var NextPageButton:button_quiet=button_quiet{DefaultText:= S2M(">")}
        var PreviousPageButton:button_quiet=button_quiet{DefaultText := S2M("<")}

        var ShopNameText:text_block=text_block{DefaultText:=S2M("{ShopData.ShopName}"), DefaultTextColor:=White}

        var ItemsStackBox: stack_box=stack_box{Orientation:=orientation.Horizontal}

        ExitButton.OnClick().Subscribe(OnExitClicked)
        NextPageButton.OnClick().Subscribe(OnNextPageClicked)
        PreviousPageButton.OnClick().Subscribe(OnPreviousPageClicked)

        if (AgentData := AgentShopData[Agent]):
            if (AgentData.CurrentPage = - 1, set AgentData.CurrentPage = 0){}
            set AgentData.CurrentShopData = ShopData
            
             # 各アイテムの作成（４つ）
            for (I:= 0..ItemsPerSide-1, Idx:= I + (ItemsPerSide * AgentData.CurrentPage), ItemData := ShopData.ShopItemsData[Idx]):
                var ItemStackBox:stack_box=stack_box{Orientation:=orientation.Vertical}
                var ItemNameText: text_block=text_block{DefaultText:= S2M("{ItemData.ItemName}")}
                var FinalTexture : texture = Icons.BearTrapSmaller1

                # 画像が設定されている場合のみ上書き
                if (Img := ItemData.ItemIcon.Icon?):
                    set FinalTexture = Img

                var ItemTexture: texture_block = texture_block{
                    DefaultImage := FinalTexture,
                    DefaultDesiredSize := vector2{X := 250.0, Y := 250.0}
                }
           
                PriceMessage := MakeRoundedMessage(ItemData.ItemPrice)
                var BuyButton:button_quiet=button_quiet{DefaultText := S2M("${PriceMessage}")}

                # 購入ボタンの処理
                BuyButton.OnClick().Subscribe (ItemData.OnBuyButtonClicked)

                # アイテム名
                ItemStackBox.AddWidget(stack_box_slot{
                    Widget:=ItemNameText
                    HorizontalAlignment:=horizontal_alignment.Center
                    VerticalAlignment:=vertical_alignment.Center
                })
                # アイテム画像
                ItemStackBox.AddWidget(stack_box_slot{
                    Widget:=ItemTexture
                    HorizontalAlignment:=horizontal_alignment.Center
                    VerticalAlignment:=vertical_alignment.Center
                    Padding:=margin{Left:=0.0, Top:=15.0, Right:=0.0, Bottom:=15.0}
                })
                # アイテム購入ボタン
                ItemStackBox.AddWidget(stack_box_slot{
                    Widget:=BuyButton
                    HorizontalAlignment:=horizontal_alignment.Center
                    VerticalAlignment:=vertical_alignment.Center
                })
                # 個々のアイテムを囲うスタックボックス
                ItemsStackBox.AddWidget(stack_box_slot{
                    Widget:=ItemStackBox
                    HorizontalAlignment:=horizontal_alignment.Center
                    VerticalAlignment:=vertical_alignment.Center
                    Padding:=margin{Left:=15.0,Top:=0.0,Right:=15.0,Bottom := 0.0}
                })

            if (Player := player[Agent], PlayerUI := GetPlayerUI[Player]):
                NewCanvas:=canvas:
                    Slots:=array:
                        canvas_slot:
                            Widget:=Background
                            Anchors:=anchors{Minimum:=vector2{X:=0.5, Y:=0.5},Maximum:=vector2{X:=0.5, Y:=0.5}}
                            Offsets:=margin{Left:=0.0,Top:=0.0,Right:=1500.0,Bottom:=800.0}
                            Alignment:=vector2{X:=0.5, Y:=0.5}
                            ZOrder:=0
                            SizeToContent:=false
                        canvas_slot:
                            Widget:=ExitButton
                            Anchors:=anchors{Minimum:=vector2{X:=0.5, Y:=0.5},Maximum:=vector2{X:=0.5, Y:=0.5}}
                            Offsets:=margin{Left:=0.0,Top:=350.0,Right:=750.0,Bottom:=75.0}
                            Alignment := vector2{X:=0.5, Y:=0.5}
                            ZOrder := 1
                            SizeToContent := false
                        canvas_slot:
                            Widget:=NextPageButton
                            Anchors:=anchors{Minimum := vector2{X:=0.5, Y:=0.5},Maximum:=vector2{X:=0.5, Y:=0.5}}
                            Offsets:=margin{Left :=750.0,Top := 0.0,Right := 100.0,Bottom:=750.0}
                            Alignment := vector2{X := 0.5, Y :=0.5}
                            ZOrder := 1
                            SizeToContent := false
                        canvas_slot:
                            Widget:=PreviousPageButton
                            Anchors:=anchors{Minimum := vector2{X:=0.5, Y:=0.5},Maximum := vector2{X:=0.5, Y:=0.5}}
                            Offsets:=margin{Left:=-750.0 ,Top:=0.0,Right:=100.0,Bottom := 750.0}
                            Alignment := vector2{X := 0.5, Y :=0.5}
                            ZOrder := 1
                            SizeToContent := false
                        canvas_slot:
                            Widget:=ShopNameText
                            Anchors:=anchors{Minimum := vector2{X := 0.5, Y := 0.5},Maximum := vector2{X := 0.5, Y := 0.5}}
                            Offsets:=margin{Left := 0.0 ,Top:=-350.0,Right := 100.0,Bottom := 41.0}
                            Alignment := vector2{X := 0.5, Y:=0.5}
                            ZOrder := 1
                            SizeToContent := true
                        canvas_slot:
                            Widget:=ItemsStackBox
                            Anchors:=anchors{Minimum:=vector2{X:=0.5, Y:=0.5},Maximum := vector2{X:=0.5, Y:=0.5}}
                            Offsets:=margin{Left:=0.0,Top:=0.0,Right:=100.0,Bottom := 41.0}
                            Alignment := vector2{X := 0.5, Y:=0.5}
                            ZOrder := 2
                            SizeToContent := true

                PlayerUI.AddWidget(NewCanvas, player_ui_slot{InputMode:=ui_input_mode.All})
                if (set AgentShopData[Agent].ShopCanvas=NewCanvas){}


                

