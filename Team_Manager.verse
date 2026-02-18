using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/Diagnostics }
using { /Fortnite.com/Teams }

Team_Manager := class(creative_device):
    @editable Button : button_device = button_device{}

    OnBegin<override>()<suspends>:void=
        Button.InteractedWithEvent.Subscribe(ButtonPressedEvent)

        Sleep(2.0)
        for (P : GetPlayspace().GetPlayers()):
            AddPlayer(P)
        GetPlayspace().PlayerAddedEvent().Subscribe(AddPlayer)

    AddPlayer(Agent: agent):void=
        TeamCollection := GetPlayspace().GetTeamCollection()
        if:
            AgentsTeam := TeamCollection.GetTeam[Agent]
        then:
            TeamsArray := TeamCollection.GetTeams()
            for (TeamNumber->Team: TeamsArray):
                if (AgentsTeam = Team):

    ButtonPressedEvent(Agent : agent):void=
        TeamCollection := GetPlayspace().GetTeamCollection()
        if:
            AgentsTeam := TeamCollection.GetTeam[Agent]
        then:
            TeamsArray := TeamCollection.GetTeams()
            for (TeamNumber->Team: TeamsArray):
                if (AgentsTeam = Team):
                    Print("チームナンバー{TeamNumber + 1}")