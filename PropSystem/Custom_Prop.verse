using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /UnrealEngine.com/Temporary/SpatialMath }

Custom_Prop := class<concrete><public>():
    @editable Prop : creative_prop = creative_prop{}
    @editable var TargetLocation : vector3 = vector3{}
    var InitialTransform : transform = transform{} # 初期位置保存用
    PropAreaId:int=0
    var PropManager : ?Prop_Manager = false
    var GameManager : ?Game_Manager = false

    var Identifier : int = 0

    Unlock()<suspends>:void =
        Prop.Show()
        Prop.MoveTo(TargetLocation, Prop.GetTransform().Rotation, 1.0)
        

    # 初期位置を保存する（Prop_Managerの初期設定時に呼ぶ）
    InitPosition():void=
        set InitialTransform = Prop.GetTransform()

    # 位置を元に戻して隠す
    ResetProp():void=
        Prop.Hide()
        # テレポートで初期位置に戻す（即座に戻る）
        if(Prop.TeleportTo[InitialTransform.Translation, InitialTransform.Rotation]):