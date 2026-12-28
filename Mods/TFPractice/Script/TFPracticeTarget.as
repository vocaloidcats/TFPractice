// The bot in the recoil lane: stands still in front of the board, cannot die, and gives players
// with a controller the game's own aim assist. Runs on the server.

namespace TFPracticeTarget
{
    const FString BotName("Recoil Target");
    FVector Spot()
    {
        return FVector(TFPracticeCore::TargetX - 55.0, 0.0, 120.0);
    }

    bool IsTarget(const AController Controller)
    {
        return Controller != nullptr && Controller == TFPracticeCore::State().Target.Get();
    }

    bool IsUsable(const AAIBotController Bot)
    {
        return Bot != nullptr && Bot.StateModel != nullptr && !Bot.StateModel.bDestroyRequestExecuted;
    }

    void Find()
    {
        TArray<AAIBotController> All;
        GetAllActorsOfClass(All);
        for (AAIBotController Bot : All)
        {
            ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(Bot);
            if (!IsUsable(Bot) || Player == nullptr || !Player.IsABot() || !Player.GetPlayerName().StartsWith(BotName))
                continue;
            TFPracticeCore::State().Target = Bot;
            TFPracticeCore::State().bTargetNeedsSpawn = true;
            return;
        }
    }

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeCoreState State = TFPracticeCore::State();
        float64 Now = Gameplay::GetTimeSeconds();
        bool bWanted = State.Player.Get() != nullptr && TFPracticeCore::Option(TFPracticeSets::Target) == 1;
        if (!IsUsable(Cast<AAIBotController>(State.Target.Get())))
        {
            State.Target = nullptr;
            Find();
        }
        AAIBotController Bot = Cast<AAIBotController>(State.Target.Get());
        if (!bWanted)
        {
            if (Bot != nullptr)
                AIBotUtils::DestroyBotController_Server(Bot);
            State.Target = nullptr;
            return;
        }
        if (Bot == nullptr)
        {
            UAIBotSpawnerComponent Spawner = AIBotSpawnUtils::Get_Server();
            if (Spawner == nullptr || Spawner.SpawnRequests.Num() > 0 || (Now < State.NextBot && State.NextBot - Now < 2.0))
                return;
            TFPracticeBots::Ask(GameState, BotName, TFPracticeCore::Arena + FVector(1500.0, 1200.0, 120.0), Now);
            return;
        }
        UpdateBody(Bot);
    }

    void UpdateBody(AAIBotController Bot)
    {
        UTFPracticeCoreState State = TFPracticeCore::State();
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Bot))
            return;
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(Bot);
        if (Body == nullptr || State.bTargetNeedsSpawn)
        {
            TFPracticeCore::Equip(Bot, EArchetypeSize::Medium, "AssaultRifle_01", "");
            State.bTargetNeedsSpawn = !TFPracticeCore::Respawn(Bot, FTransform(FRotator(0.0, 180.0, 0.0), Spot()));
            return;
        }
        // Always towards the hall: turning after the player would move the head.
        Bot.SetControlRotation(FRotator(0.0, 180.0, 0.0));
        if (Body.HealthComponent.GetHealth() < Body.HealthComponent.GetMaxHealth())
            Body.HealthComponent.SetHealth(float64(Body.HealthComponent.GetMaxHealth()));
        // Somebody pushed it away.
        FVector Off = Body.GetActorLocation() - Spot();
        if (FVector2D(Off.X, Off.Y).Size() > 15.0)
            UEmbarkUtils::TeleportActor(Body, FVector(Spot().X, Spot().Y, Body.GetActorLocation().Z), FRotator(0.0, 180.0, 0.0), false, false);
    }
}
