using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /Fortnite.com/Characters }
using { /UnrealEngine.com/Temporary/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Fortnite.com/UI }
using { /Verse.org/Colors }
using { Persistable }
using { ShopSystem }

MakeRoundedMessage(Amount: float): string =
    var TempAmount: float = Amount
    var FinalSuffix: string = ""
    Suffixes: []string = array{"", "K", "M", "B", "T", "Qa"}
    if:
        Magnitude:=Int[Log(10.0, TempAmount +0.0001)]*1.0
        SuffixIndex:= Int[Magnitude / 3.0]

        NewSuffix:= Suffixes[SuffixIndex]
        set FinalSuffix = NewSuffix
        
        Divisor:= Pow(10.0, SuffixIndex * 3.0)
        set TempAmount /= Divisor
    then:

        var AmountAsString: string = ToString(TempAmount)
        if:
            DotIndex:= AmountAsString.Find['.']
            FinalString := AmountAsString.Slice[0, DotIndex + 2]
        then:
            return "{FinalString}{FinalSuffix}"
    
    return "0.0"

S2M<localizes>(S:string):message = "{S}"

Custom_Player := class():
    # セッションデータ
    Player : player
    var AreaId : int = -1
    # 棚ごとの収益を保存する配列を追加（例：棚が3つなら要素数3）
    var ShelfEarnings : []float = array{0.0, 0.0, 0.0}

    var GameManager : ?Game_Manager = false

    # 永続化データ 
    var Stones<public> : float = 0.0
    var UnlockedTriggers<public>:[]int = array{}
    var UnlockedProps<public>:[]int = array{}
    # 転生
    var RebirthCount<public> : int = 0
    var RebirthRequiredStones : float = 1.00
    var StoneMultiplier : float = 1.0 # お金の倍率（例：転生ごとに+0.5）
    # トリガーのロック、アンロック
    var NextTriRelease<public>:int=2
    var NextTriMin<public>:int=0
    var NextTriMax<public>:int=1
    # スニーカーの管理
    var ShelfSlotItemIds<public>: []int = array{-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1}
    var SpawnedSneakers<public>: []?creative_prop = array{false, false, false, false, false, false, false, false, false, false, false, false, false}
    # 1つ目の棚は最初から持っているので、初期値は 1 とします
    var UnlockedShelfCount<public>: int = 1

    # プレイヤーが現在所有している靴のデータリスト(定期的に数値アップ用)
    var OwnedItems<public>: []shop_item_data = array{}

    # 現在のセッションデータを永続データに保存する関数
    SaveStats():void=
        CurrentVersion := if (GM := GameManager?) then GM.Version else 0
        # 現在のデータから新しい保存用データを作成
        NewSaveData := player_save_data{
            Version := CurrentVersion, # ここはGameManagerのVersionを渡すのが理想
            Stones := Stones,
            RebirthRequiredStones := RebirthRequiredStones,
            UnlockedTriggers := UnlockedTriggers,
            UnlockedProps := UnlockedProps,
            NextTriRelease := NextTriRelease,
            NextTriMin := NextTriMin,
            NextTriMax := NextTriMax,
            RebirthCount := RebirthCount,
            StoneMultiplier := StoneMultiplier,
            ShelfSlotItemIds := ShelfSlotItemIds, # 靴のデータも保存
            UnlockedShelfCount := UnlockedShelfCount
        }

        # SaveManagerの関数を呼び出して書き込み
        if(SetPlayerData[Player, NewSaveData]):
            Print("データを永続保存しました。")


    
    # UI関係
    var StoneText : text_block = text_block{}

    # UIを作成して画面に表示する関数
    InitUI(Stone:float):void=
        if (PlayerUI := GetPlayerUI[Player]):
            set StoneText = text_block{DefaultTextColor := NamedColors.White}
            
            # 画面左上に配置するためのキャンバス設定
            MyCanvas := canvas:
                Slots := array:
                    canvas_slot:
                        Anchors := anchors{Minimum := vector2{X := 0.5, Y := 0.5}, Maximum := vector2{X := 0.5, Y := 0.5}}
                        Offsets := margin{Top := -500.0, Left := 0.0, Right := 0.0, Bottom := 0.0}
                        Alignment := vector2{X := 0.5, Y := 0.5}
                        Widget := StoneText
            
            PlayerUI.AddWidget(MyCanvas)
            UpdateUI(Stone) # 初回表示

    # 数値を最新の状態に書き換える関数
    UpdateUI(Stone:float):void=
        StoneText.SetText(S2M(MakeRoundedMessage(Stone)))
