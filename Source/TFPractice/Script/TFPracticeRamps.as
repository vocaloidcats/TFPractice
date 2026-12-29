// Four bots that jump back and forth between two tilted jump pads across the arena: a Light, a
// Medium, a Heavy, and a mega one that goes further. They belong to the style JUMP PADS, and each can be
// turned off in the menu. The pads
// are the game's own; the blocks under them are part of the level, see make_range.py. Runs on the
// server, except for ShowBlocks.

struct FTFPracticeJumper
{
    TWeakObjectPtr<AController> Controller;
    bool bNeedsSpawn = true;
    float64 SpawnAt = 0.0;
    // The pad it flies to: 0 or 1.
    int32 Goal = 0;
    // When it last touched a pad.
    float64 Launched = 0.0;
    bool bWaiting = false;
    TWeakObjectPtr<AActor> PadA;
    TWeakObjectPtr<AActor> PadB;
}

class UTFPracticeRampState : UObject
{
    TArray<FTFPracticeJumper> Jumpers;
    FString WorldName;
    // Which blocks are shown, as text, and one of them.
    FString Shown;
    TWeakObjectPtr<AStaticMeshActor> Block;
}

namespace TFPracticeRamps
{
    const int32 Count = 4;
    const int32 Mega = 3;
    // Half of the length of the slope, and how thick the block is. Keep in step with make_range.py.
    const float64 Slope = 150.0;
    const float64 Thick = 20.0;
    // What the game's pad does.
    const float64 PadSpeed = 2500.0;
    const float64 Gravity = 1960.0;
    // Lost in the air, per second.
    const float64 AirLoss = 10.0;

    UTFPracticeRampState State()
    {
        return Cast<UTFPracticeRampState>(UTFPracticeRampState.GetDefaultObject());
    }

    FString NameOf(int32 Index)
    {
        return Index == 0 ? "Pad Light" : (Index == 1 ? "Pad Medium" : (Index == 2 ? "Pad Heavy" : "Pad Mega"));
    }

    // How much the pads lean, in degrees. The flatter they lie, the higher the flight.
    float64 Lean(int32 Index)
    {
        return Index == 0 ? 45.0 : (Index == 1 ? 40.0 : (Index == 2 ? 35.0 : 25.0));
    }

    // From the middle of the arena.
    float64 RowOf(int32 Index)
    {
        return Index == 0 ? -1300.0 : (Index == 1 ? 300.0 : (Index == 2 ? 1900.0 : 2600.0));
    }

    // How far a pad that leans like this throws somebody. Coming from the other pad, their own speed
    // works against it, and the two even out at 1 / 2.25 of what the pad gives. That is where a player
    // who does this in the game ends up. The mega one flies like somebody who starts at a standstill.
    float64 Length(int32 Index)
    {
        float64 Angle = FMath::DegreesToRadians(Lean(Index));
        float64 Far = PadSpeed * PadSpeed * FMath::Sin(2.0 * Angle) / Gravity;
        return Index == Mega ? Far : Far / 2.25;
    }

    // Middle of a pad, on the block. Side: 0 = right of the way in, 1 = left of it.
    FVector PadSpot(int32 Index, int32 Side)
    {
        float64 Angle = FMath::DegreesToRadians(Lean(Index));
        float64 Out = Side == 0 ? -1.0 : 1.0;
        return TFPracticeCore::Arena + FVector(RowOf(Index), Out * (Length(Index) * 0.5 - Thick * FMath::Sin(Angle)), Slope * FMath::Sin(Angle) + Thick * FMath::Cos(Angle));
    }

    FRotator PadTurn(int32 Index, int32 Side)
    {
        return FRotator(Lean(Index), Side == 0 ? -90.0 : 90.0, 0.0);
    }

    bool IsOn(int32 Index)
    {
        return TFPracticeCore::Option(TFPracticeSets::Pads) == 1 && TFPracticeCore::Option(TFPracticeSets::Ramps + Index) == 1;
    }

    int32 IndexOf(const AController Controller)
    {
        TArray<FTFPracticeJumper>& Jumpers = State().Jumpers;
        for (int32 Index = 0; Index < Jumpers.Num(); Index++)
        {
            if (Controller != nullptr && Jumpers[Index].Controller.Get() == Controller)
                return Index;
        }
        return -1;
    }

    // Keeps the other bots away from the blocks. Off is from the middle of the arena.
    FVector Around(const FVector&in Off, const FVector&in Way)
    {
        FVector Move = Way;
        for (int32 Index = 0; Index < Count; Index++)
        {
            if (!IsOn(Index))
                continue;
            for (int32 Side = 0; Side < 2; Side++)
            {
                FVector From = Off + TFPracticeCore::Arena - PadSpot(Index, Side);
                From.Z = 0.0;
                if (From.Size() > 340.0)
                    continue;
                From = From.GetSafeNormal();
                float64 Towards = Move.DotProduct(From);
                if (Towards < 0.0)
                    Move = Move - From * (Towards - 0.5);
            }
        }
        return Move;
    }

    bool IsFree(const FVector&in Spot)
    {
        for (int32 Index = 0; Index < Count; Index++)
        {
            for (int32 Side = 0; Side < 2; Side++)
            {
                FVector From = Spot - PadSpot(Index, Side);
                if (FVector(From.X, From.Y, 0.0).Size() < 340.0)
                    return false;
            }
        }
        return true;
    }

    // ---- Coming and going ----

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeRampState Now = State();
        UTFPracticeCoreState Core = TFPracticeCore::State();
        if (Now.WorldName != Core.WorldName || Now.Jumpers.Num() != Count)
        {
            Now.WorldName = Core.WorldName;
            Now.Jumpers.Empty();
            for (int32 Index = 0; Index < Count; Index++)
                Now.Jumpers.Add(FTFPracticeJumper());
        }
        float64 Time = Gameplay::GetTimeSeconds();
        for (int32 Index = 0; Index < Count; Index++)
        {
            bool bWanted = Core.Player.Get() != nullptr && IsOn(Index);
            FTFPracticeJumper& Jumper = Now.Jumpers[Index];
            UpdatePads(Jumper, Index, bWanted);
            AAIBotController Bot = Cast<AAIBotController>(Jumper.Controller.Get());
            if (!TFPracticeTarget::IsUsable(Bot))
            {
                Bot = Find(NameOf(Index));
                Jumper.Controller = Bot;
                Jumper.bNeedsSpawn = true;
                Jumper.SpawnAt = 0.0;
            }
            if (!bWanted)
            {
                if (Bot != nullptr)
                    AIBotUtils::DestroyBotController_Server(Bot);
                Jumper.Controller = nullptr;
            }
            else if (Bot != nullptr)
                UpdateBody(Jumper, Index, Bot, Time);
            else
            {
                UAIBotSpawnerComponent Spawner = AIBotSpawnUtils::Get_Server();
                if (Spawner != nullptr && Spawner.SpawnRequests.Num() == 0 && (Time >= Core.NextBot || Core.NextBot - Time > 2.0))
                    TFPracticeBots::Ask(GameState, NameOf(Index), WaitSpot(Index), Time);
            }
        }
    }

    AAIBotController Find(const FString&in Name)
    {
        TArray<AAIBotController> All;
        GetAllActorsOfClass(All);
        for (AAIBotController Bot : All)
        {
            ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(Bot);
            if (TFPracticeTarget::IsUsable(Bot) && Player != nullptr && Player.IsABot() && Player.GetPlayerName().StartsWith(Name))
                return Bot;
        }
        return nullptr;
    }

    void UpdatePads(FTFPracticeJumper&inout Jumper, int32 Index, bool bWanted)
    {
        if (!bWanted)
        {
            if (Jumper.PadA.Get() != nullptr)
                Jumper.PadA.Get().DestroyActor();
            if (Jumper.PadB.Get() != nullptr)
                Jumper.PadB.Get().DestroyActor();
            return;
        }
        if (Jumper.PadA.Get() == nullptr)
            Jumper.PadA = MakePad(Index, 0);
        if (Jumper.PadB.Get() == nullptr)
            Jumper.PadB = MakePad(Index, 1);
    }

    AActor MakePad(int32 Index, int32 Side)
    {
        UClass Found = FSoftClassPath(TFPracticeBots::PadClass).TryLoadClass();
        return Found == nullptr ? nullptr : SpawnActor(TSubclassOf<AActor>(Found), PadSpot(Index, Side), PadTurn(Index, Side));
    }

    // On the floor beside the first block.
    FVector WaitSpot(int32 Index)
    {
        FVector Spot = PadSpot(Index, 0);
        return FVector(Spot.X - 300.0, Spot.Y, 120.0);
    }

    // Right over a pad, to drop onto it.
    FVector DropSpot(int32 Index, int32 Side)
    {
        return PadSpot(Index, Side) + FVector(0.0, Side == 0 ? 80.0 : -80.0, 330.0);
    }

    void UpdateBody(FTFPracticeJumper&inout Jumper, int32 Index, AAIBotController Bot, float64 Time)
    {
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Bot))
            return;
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(Bot);
        if (Body == nullptr && !Jumper.bNeedsSpawn)
        {
            Jumper.bNeedsSpawn = true;
            Jumper.SpawnAt = Time + 0.8;
        }
        if (Jumper.bNeedsSpawn)
        {
            if (Time < Jumper.SpawnAt && Jumper.SpawnAt - Time < 2.0)
                return;
            int32 Class = Index == Mega ? FMath::RandRange(0, 2) : Index;
            EArchetypeSize Size = Class == 0 ? EArchetypeSize::Light : (Class == 1 ? EArchetypeSize::Medium : EArchetypeSize::Heavy);
            TFPracticeCore::Equip(Bot, Size, Class == 0 ? "Mac11" : (Class == 1 ? "AssaultRifle_01" : "LMG_LewisGun_01"), "");
            Jumper.Goal = FMath::RandRange(0, 1);
            Jumper.Launched = Time;
            Jumper.bWaiting = false;
            Jumper.bNeedsSpawn = !TFPracticeCore::Respawn(Bot, FTransform(FRotator(0.0, 180.0, 0.0), DropSpot(Index, Jumper.Goal)));
            return;
        }
        TFPracticeBots::KeepHealth(Body);
        // It waits without a sound while the player trains in the lane or a scenario.
        bool bWait = TFPracticeCore::State().Mode >= 2;
        if (bWait && !Jumper.bWaiting)
        {
            UEmbarkUtils::TeleportActor(Body, WaitSpot(Index), FRotator(0.0, 180.0, 0.0), false, false);
            // A launch of exactly nothing would be ignored.
            Body.LaunchCharacter(FVector(0.1, 0.0, 0.0), true, true);
        }
        // Something was in the way: start again. No flight takes longer than 2.5 seconds.
        bool bLost = !bWait && (Time - Jumper.Launched > 4.0 || Jumper.Launched > Time);
        if ((Jumper.bWaiting && !bWait) || bLost)
        {
            UEmbarkUtils::TeleportActor(Body, DropSpot(Index, Jumper.Goal), FRotator(0.0, 180.0, 0.0), false, false);
            Body.LaunchCharacter(FVector(0.1, 0.0, 0.0), true, true);
            Jumper.Launched = Time;
        }
        Jumper.bWaiting = bWait;
    }

    // The speed that takes somebody from here to a pad, as steep as the pad throws.
    FVector Throw(int32 Index, int32 Goal, const FVector&in From)
    {
        FVector Way = PadSpot(Index, Goal) - From;
        float64 Up = PadSpeed * FMath::Cos(FMath::DegreesToRadians(Lean(Index)));
        float64 Time = (Up + FMath::Sqrt(FMath::Max(0.0, Up * Up - 2.0 * Gravity * Way.Z))) / Gravity;
        FVector Flat(Way.X, Way.Y, 0.0);
        return Flat.GetSafeNormal() * (Flat.Size() / Time + AirLoss * Time * 0.5) + FVector(0.0, 0.0, Up);
    }

    // The pad has just thrown somebody. Its own aim is a little random, and after a few jumps they
    // would miss the other pad. A player steers against that, here the direction is put right.
    //@HookPostfix(UOmniDirectionalLaunchVolumeComponent::LaunchCharacter)
    void AfterPadLaunch(const UOmniDirectionalLaunchVolumeComponent __instance, ACharacter OtherCharacter)
    {
        if (__instance == nullptr || OtherCharacter == nullptr || !System::IsServer() || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        int32 Index = IndexOf(OtherCharacter.GetController());
        if (Index < 0)
            return;
        FTFPracticeJumper& Jumper = State().Jumpers[Index];
        AActor Pad = __instance.GetOwner();
        if (Pad == nullptr || (Pad != Jumper.PadA.Get() && Pad != Jumper.PadB.Get()))
            return;
        Jumper.Goal = Pad == Jumper.PadA.Get() ? 1 : 0;
        Jumper.Launched = Gameplay::GetTimeSeconds();
        OtherCharacter.LaunchCharacter(Throw(Index, Jumper.Goal, OtherCharacter.GetActorLocation()), true, true);
    }

    // The bot's controller calls this every tick, see TFPracticeBots.as.
    //@HookPrefix(AAIBotController::ReleaseStalePrimaryFire_Server)
    void BeforeReleaseStalePrimaryFire(AAIBotController __instance)
    {
        if (!TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        int32 Index = IndexOf(__instance);
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(__instance);
        if (Index < 0 || Body == nullptr || State().Jumpers[Index].bNeedsSpawn || State().Jumpers[Index].bWaiting)
            return;
        FVector Look = TFPracticeBots::Focus(TFPracticeCore::BodyOf(TFPracticeCore::State().Player.Get())) - Body.GetActorLocation();
        Look.Z = 0.0;
        if (Look.Size() > 100.0)
            __instance.SetControlRotation(Look.Rotation());
        // Forward stays held, or the air would slow it down.
        FVector Way = PadSpot(Index, State().Jumpers[Index].Goal) - Body.GetActorLocation();
        Way.Z = 0.0;
        if (Way.Size() > 60.0)
            Body.AddMovementInput(Way.GetSafeNormal(), 1.0f, false);
    }

    // ---- The blocks, on the server and on the player's PC ----

    // They belong to the level, called Ramp0_... to Ramp3_... Without a bot, its blocks are gone.
    void ShowBlocks(const TArray<int32>&in Settings)
    {
        if (Settings.Num() < TFPracticeSets::Count)
            return;
        FString Shown;
        for (int32 Index = 0; Index < Count; Index++)
            Shown += TFPracticeSets::RampOn(Settings, Index) ? "1" : "0";
        // The block itself is gone after joining another game.
        if (Shown == State().Shown && State().Block.Get() != nullptr)
            return;
        TArray<AStaticMeshActor> All;
        GetAllActorsOfClass(All);
        State().Block = nullptr;
        for (AStaticMeshActor Part : All)
        {
            FString Name = Part.GetName().ToString();
            if (!Name.StartsWith("Ramp"))
                continue;
            for (int32 Index = 0; Index < Count; Index++)
            {
                FString Start = "Ramp";
                Start.Append(Index);
                if (!Name.StartsWith(Start + "_"))
                    continue;
                bool bOn = TFPracticeSets::RampOn(Settings, Index);
                Part.SetActorHiddenInGame(!bOn);
                Part.SetActorEnableCollision(bOn);
                State().Block = Part;
            }
        }
        State().Shown = Shown;
    }
}
