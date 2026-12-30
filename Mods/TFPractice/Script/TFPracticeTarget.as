// The bot in the recoil lane: stands still in front of the board, cannot die, and gives players
// with a controller the game's own aim assist. The same bot is the target of the scenarios, see
// TFPracticeTracks.as. Runs on the server.

namespace TFPracticeTarget
{
    const FString BotName("Recoil Target");
    FVector Spot()
    {
        return FVector(TFPracticeCore::TargetX - 55.0, 0.0, 120.0);
    }

    // This one, or one of the extra bots of ControlSwitch. None of them can die.
    bool IsTarget(const AController Controller)
    {
        return Controller != nullptr && (Controller == TFPracticeCore::State().Target.Get() || TFPracticeFlock::IndexOf(Controller) > 0);
    }

    bool IsUsable(const AAIBotController Bot)
    {
        return Bot != nullptr && Bot.StateModel != nullptr && !Bot.StateModel.bDestroyRequestExecuted;
    }

    // Where it is needed, as a Mode: in the scenario somebody is in, or else in the lane if somebody there
    // wants it. 0 = nowhere.
    int32 Job()
    {
        int32 Track = TFPracticeCore::TrackMode();
        if (Track != 0)
            return Track;
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        for (int32 Person = 0; Person < People.Num(); Person++)
        {
            if (People[Person].Mode == 2 && TFPracticeCore::OptionOf(Person, TFPracticeSets::Target) == 1)
                return 2;
        }
        return 0;
    }

    // On a platform behind the wall of the scenario hall, where nobody can see it. Keep in step with
    // make_range.py. The extra bots of ControlSwitch stand beside this one.
    FVector Parking(int32 Index = 0)
    {
        return TFPracticeTracks::Hall + FVector(float64(Index) * 200.0 - 400.0, 7000.0, 100.0);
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
        if (!IsUsable(Cast<AAIBotController>(State.Target.Get())))
        {
            State.Target = nullptr;
            Find();
        }
        AAIBotController Bot = Cast<AAIBotController>(State.Target.Get());
        // Once made, it stays and waits out of sight: making it again costs frames.
        bool bWanted = TFPracticeCore::IsAnybody() && (Job() != 0 || Bot != nullptr);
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
        int32 Mode = Job();
        if (Mode == 0)
        {
            if (Body != nullptr && !State.bTargetParked)
            {
                UEmbarkUtils::TeleportActor(Body, Parking(), FRotator::ZeroRotator, false, false);
                // It may still be flying.
                Body.LaunchCharacter(FVector(0.1, 0.0, 0.0), true, true);
                State.bTargetParked = true;
            }
            return;
        }
        float64 Pace = Mode == 2 ? 1.0 : TFPracticeTracks::Pace();
        if (Body == nullptr || State.bTargetNeedsSpawn || Mode != State.TargetMode || Pace != State.TargetPace)
        {
            bool bTrack = Mode != 2;
            FVector Place = bTrack ? TFPracticeTracks::BotSpot(Mode) : Spot();
            // The Heavy is about as wide as the targets in the scenarios. Jump pads belong to the
            // Medium, and the two on the ground right in front of the player are after slim ones.
            bool bHeavy = bTrack && Mode != TFPracticeTracks::Pad && Mode != TFPracticeTracks::Wiggle && Mode != TFPracticeTracks::Long;
            TFPracticeCore::Equip(Bot, bHeavy ? EArchetypeSize::Heavy : EArchetypeSize::Medium, bHeavy ? "LMG_LewisGun_01" : "AssaultRifle_01", "");
            State.TargetMode = Mode;
            State.TargetPace = Pace;
            State.bTargetParked = false;
            State.bTargetNeedsSpawn = !TFPracticeCore::Respawn(Bot, FTransform(FRotator(0.0, 180.0, 0.0), Place));
            TFPracticeTracks::Start();
            return;
        }
        if (State.bTargetParked)
        {
            // Still the right one, only in the wrong place.
            State.bTargetParked = false;
            UEmbarkUtils::TeleportActor(Body, Mode == 2 ? Spot() : TFPracticeTracks::BotSpot(Mode), FRotator(0.0, 180.0, 0.0), false, false);
            TFPracticeTracks::Start();
        }
        if (Body.HealthComponent.GetHealth() < Body.HealthComponent.GetMaxHealth())
            Body.HealthComponent.SetHealth(float64(Body.HealthComponent.GetMaxHealth()));
        if (Mode != 2)
            return;
        // Always towards the hall: turning after the player would move the head.
        Bot.SetControlRotation(FRotator(0.0, 180.0, 0.0));
        // Somebody pushed it away.
        FVector Off = Body.GetActorLocation() - Spot();
        if (FVector2D(Off.X, Off.Y).Size() > 15.0)
            UEmbarkUtils::TeleportActor(Body, FVector(Spot().X, Spot().Y, Body.GetActorLocation().Z), FRotator(0.0, 180.0, 0.0), false, false);
    }
}
