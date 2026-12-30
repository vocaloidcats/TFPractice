// The scenarios, after KovaaK's scenarios of the same names. HighGroundTrack, PadTrack, UnderTrack and
// ControlSwitch (- THE FINALS) are by wa11p1per and M1dnightWerewolf, WiggleStrafes by thundah, gp
// close long strafes by sini, razaplaza and mrg, and Air CELESTIAL by patys, Whisper, DeA and Tammas.
// This file: where everything is, how the player is held or thrown from pad to pad, and the bot of the
// first three. The others are in TFPracticeFlock.as. The clock and the points are on the player's own
// PC, see TFPracticeScore.as.

class UTFPracticeTracksState : UObject
{
    // The bot: where to next, 1 or -1, and until when.
    float64 Side = 1.0;
    float64 SideUntil = 0.0;
    float64 Depth = 1.0;
    float64 DepthUntil = 0.0;
    FVector Speed;
    // For PadTrack: which way the last pad threw it.
    FVector Way;
    // For HighGroundTrack: it starts again out there.
    bool bFresh = true;
    // What the player stands on in Air CELESTIAL: whether it holds them, and the thing itself.
    bool bPlatform = false;
    TWeakObjectPtr<AStaticMeshActor> Platform;
}

namespace TFPracticeTracks
{
    // What Mode is in each of them.
    const int32 HighGround = 3;
    const int32 Pad = 4;
    const int32 Under = 5;
    const int32 Switch = 6;
    const int32 Wiggle = 7;
    const int32 Long = 8;
    const int32 Celestial = 9;
    const int32 Count = 7;
    const FString Names = "HIGHGROUNDTRACK|PADTRACK|UNDERTRACK|CONTROLSWITCH|WIGGLESTRAFES|GP CLOSE LONG STRAFES|AIR CELESTIAL";
    // What each is called in the saved scores and on the server, see board.py. The number goes up
    // when a scenario changes so much that old points cannot be compared any more.
    const FString Keys = "highground3|pad2|under1|switch1|wiggle1|longstrafes1|celestial2";

    // Middle of the hall, on the floor. Keep in step with make_range.py.
    const FVector Hall(4000.0, -30000.0, 0.0);
    // Everything beyond that line belongs to the hall.
    const float64 HallFrom = -20000.0;
    // HighGroundTrack: where the player stands, at the edge of the balcony.
    const FVector Balcony(-3300.0, 0.0, 3196.0);

    // HighGroundTrack, in cm and seconds. Heights are of the middle of the body, below the player's.
    const float64 StartAway = 2800.0;
    const float64 StartTurn = 45.0;
    const float64 HighestBelow = 984.0;
    const float64 LowestBelow = 3170.0;
    // As fast as a Heavy sprints in the game, and as quick to change direction. (The scenario has 1020
    // and 6000.)
    const float64 FlySpeed = 600.0;
    const float64 FlyPush = 2350.0;

    // UnderTrack.
    const float64 PadAway = 3523.0;
    const float64 PadAside = 3795.0;
    const float64 OverTime = 2.99;
    const float64 CornerTime = 2.13;
    const float64 PadGravity = 2205.0;
    // The next jump starts this high above the floor, measured at the middle of the body. A little
    // over the floor, because touching it would cost speed.
    const float64 PadHeight = 170.0;
    const float64 RunSpeed = 400.0;
    const float64 RunPush = 9000.0;
    const float64 Ring = 732.0;

    // PadTrack: what the game's own jump pad does to somebody of the Medium class who runs onto it.
    // It throws them up, a random bit off, and makes them a quarter faster. Gravity and steering in
    // the air are the game's own. That is about 16 m up, 19 m far and 2.5 seconds. As in the scenario
    // the whole floor is a pad.
    const float64 PadUp = 2500.0;
    const float64 PadOff = 1.5;
    const float64 PadRun = 625.0 * 1.25;
    // The first jump starts this far from the player, half a flight.
    const float64 PadStart = 950.0;
    const float64 PadFar = 1870.0;
    // How far beside the player the way leads past, at most.
    const float64 PadBeside = 600.0;
    const float64 PadEdge = 3000.0;
    // What the game does to a Medium in the air, see TuneAir.
    const float64 AirGravity = 2.0;
    const float64 AirPush = 1700.0;
    const float64 AirBrake = 50.0;
    const float64 AirDragFrom = 1200.0;
    // How much it holds left or right next to forward.
    const float64 PadSteer = 0.8;

    UTFPracticeTracksState State()
    {
        return Cast<UTFPracticeTracksState>(UTFPracticeTracksState.GetDefaultObject());
    }

    // How fast everything goes, 1 = as in the scenario. All speeds are multiplied with it, everything that
    // changes a speed with it twice, and all times are divided by it: like a film that runs faster or slower.
    // The clock and the player's gun stay as they are. Both sides ask, and have to get the same.
    float64 Pace()
    {
        int32 Choice = TFPracticeSets::NormalPace;
        if (System::IsServer())
        {
            int32 Person = TFPracticeCore::InTrack();
            if (Person >= 0)
                Choice = TFPracticeCore::OptionOf(Person, TFPracticeSets::Pace);
        }
        else if (TFPracticeTrainer::State().Settings.Num() >= TFPracticeSets::Count)
            Choice = TFPracticeTrainer::State().Settings[TFPracticeSets::Pace];
        return TFPracticeSets::PaceOf(Choice);
    }

    bool IsTrack(int32 Mode)
    {
        return Mode >= HighGround && Mode < HighGround + Count;
    }

    FString NameOf(int32 Mode)
    {
        return Part(Names, Mode);
    }

    FString KeyOf(int32 Mode)
    {
        return Part(Keys, Mode);
    }

    FString Part(const FString&in Line, int32 Mode)
    {
        TArray<FString> Parts;
        Line.ParseIntoArray(Parts, "|", true);
        return Parts[FMath::Clamp(Mode - HighGround, 0, Count - 1)];
    }

    // In the order the player gets to them: there and back over the middle, with a corner between.
    FVector PadSpot(int32 Index)
    {
        if (Index < 2)
            return Hall + FVector(Index == 0 ? -PadAway : PadAway, 0.0, 0.0);
        return Hall + FVector(0.0, Index == 2 ? PadAside : -PadAside, 0.0);
    }

    FVector SpotOf(int32 Mode)
    {
        if (Mode == HighGround || Mode == Switch)
            return Hall + Balcony + FVector(0.0, 0.0, 100.0);
        if (Mode == Celestial)
            return Hall + FVector(0.0, 0.0, TFPracticeFlock::PlatformTop + 100.0);
        if (Mode == Long)
            return Hall + FVector(TFPracticeFlock::LongStart * -0.5, 0.0, 110.0);
        return (Mode == Under ? PadSpot(0) : Hall) + FVector(0.0, 0.0, 110.0);
    }

    // Except in gp close long strafes the player cannot walk here, but a melee weapon or an explosion
    // can move them.
    bool IsAstray(int32 Mode, const FVector&in Spot)
    {
        FVector Off = Spot - SpotOf(Mode);
        if (Mode == Under || Mode == Long)
            return FMath::Abs(Spot.X - Hall.X) > 3950.0 || FMath::Abs(Spot.Y - Hall.Y) > 3950.0;
        return Off.Size() > (Mode == HighGround || Mode == Switch || Mode == Celestial ? 150.0 : 300.0);
    }

    // The speed that takes somebody from here to the next pad. Only depends on where they are, so
    // that the server and the player's PC get the same.
    FVector Throw(const FVector&in From)
    {
        int32 Nearest = 0;
        for (int32 Index = 1; Index < 4; Index++)
        {
            if (FVector2D(PadSpot(Index).X - From.X, PadSpot(Index).Y - From.Y).Size() < FVector2D(PadSpot(Nearest).X - From.X, PadSpot(Nearest).Y - From.Y).Size())
                Nearest = Index;
        }
        float64 Fast = Pace();
        float64 Time = (Nearest % 2 == 0 ? OverTime : CornerTime) / Fast;
        FVector Goal = PadSpot((Nearest + 1) % 4) + FVector(0.0, 0.0, PadHeight);
        FVector Speed = (Goal - From) / Time;
        Speed.Z += PadGravity * Fast * Fast * Time * 0.5;
        return Speed;
    }

    // Which scenario this body is in, or 0. The server and the player's own PC both ask.
    int32 ModeOf(const ACharacter Body)
    {
        if (Body == nullptr || !TFPracticeCore::IsHere(Body.GetWorld()) || Body.GetActorLocation().Y > HallFrom)
            return 0;
        int32 Mode = 0;
        if (System::IsServer())
        {
            if (TFPracticeCore::IsInTrack(Body.GetController()))
                Mode = TFPracticeCore::TrackMode();
        }
        else if (Body.IsLocallyControlled())
            Mode = TFPracticeTrainer::State().Mode;
        return IsTrack(Mode) ? Mode : 0;
    }

    // The game asks for these numbers before every single step of a body, on the server and on the
    // player's PC. Changing them here on both keeps the two together without corrections.
    //@HookPostfix(ADiscoveryCharacterMovementGlobalActor::BlueprintGenerateStaticMovementParams)
    void AfterStaticParams(ACharacter Character, FEmbarkMovementParamsStatic&inout Statics)
    {
        int32 Mode = ModeOf(Character);
        bool bWait = Mode == 0 && TFPracticeDuel::MustWait(Character);
        if (!bWait && (Mode == 0 || Mode == Long))
            return;
        // Held in place, like in the scenarios, or until a fight begins.
        Statics.InputVector = FVector::ZeroVector;
        Statics.JumpZVelocity = 0.0f;
        if (Mode != Under)
            return;
        float64 Fast = Pace();
        Statics.GravityZ = float32(-PadGravity * Fast * Fast);
        Statics.FallingLateralFriction = 0.0f;
        Statics.BrakingDecelerationFalling = 0.0f;
        Statics.FallingVerticalDragCoefficient = 0.0f;
        Statics.FallingHorizontalDragCoefficient = 0.0f;
        Statics.MaxFallingSpeedHorizontal = 5000.0f;
        FVector Spot = Character.GetActorLocation();
        if (Spot.Z <= Hall.Z + PadHeight && Character.GetVelocity().Z <= 10.0)
            Character.LaunchCharacter(Throw(Spot), true, true);
    }

    // In UnderTrack the player is in the air all the time. There, guns are as accurate as standing on
    // the ground. The game asks this for the spread, and nothing else.
    //@HookPostfix(DispersionManager::GetDispersionLocomotion)
    void AfterDispersionLocomotion(const ADiscoveryCharacter Character, EDispersionLocomotion&inout __result)
    {
        if (__result == EDispersionLocomotion::Uncontrollable && ModeOf(Character) == Under)
            __result = EDispersionLocomotion::Standing;
    }

    // ---- The bot ----

    bool NeedsBot(int32 Mode)
    {
        return IsTrack(Mode);
    }

    void Start()
    {
        State().bFresh = true;
        State().Speed = FVector::ZeroVector;
        State().SideUntil = 0.0;
        State().DepthUntil = 0.0;
        TFPracticeFlock::Start(0);
    }

    FVector BotSpot(int32 Mode)
    {
        if (Mode > Under)
            return TFPracticeFlock::Spot(Mode, 0);
        if (Mode == Under)
            return Hall + FVector(0.0, 0.0, 120.0);
        if (Mode == Pad)
            return Hall + FVector(PadStart, 0.0, 120.0);
        float64 Turn = FMath::DegreesToRadians(FMath::RandRange(-StartTurn, StartTurn));
        return SpotOf(HighGround) + FVector(FMath::Cos(Turn) * StartAway, FMath::Sin(Turn) * StartAway, -FMath::RandRange(HighestBelow, LowestBelow));
    }

    // From once per server tick.
    void MoveBot(AController Bot, ADiscoveryCharacter Body, int32 Mode)
    {
        ADiscoveryCharacter Player = TFPracticeCore::BodyOf(TFPracticeCore::TrackPlayer());
        if (Player == nullptr)
            return;
        UTFPracticeTracksState Now = State();
        float64 Time = Gameplay::GetTimeSeconds();
        float64 Fast = Pace();
        FVector Forward = (Mode == HighGround ? SpotOf(HighGround) : Player.GetActorLocation()) - Body.GetActorLocation();
        Forward.Z = 0.0;
        float64 Range = Forward.Size();
        Forward = Forward.GetSafeNormal();
        FVector Right(-Forward.Y, Forward.X, 0.0);
        // Passing right over the player, it would spin.
        if (Mode == HighGround)
        {
            // Nobody can sprint sideways, so it looks where it runs.
            if (Now.Speed.Size() > 50.0)
                Bot.SetControlRotation(Now.Speed.Rotation());
        }
        else if (Range > (Mode == Pad ? 250.0 : 1.0))
            Bot.SetControlRotation(Forward.Rotation());
        if (Time >= Now.SideUntil || Now.SideUntil - Time > 4.0)
        {
            Now.Side = TFPracticeBots::Chance(0.5) ? 1.0 : -1.0;
            Now.SideUntil = Time + (Mode == HighGround ? FMath::RandRange(0.4, 1.2) : FMath::RandRange(0.5, 1.25)) / Fast;
        }
        if (Time >= Now.DepthUntil || Now.DepthUntil - Time > 4.0)
        {
            Now.Depth = TFPracticeBots::Chance(0.5) ? 1.0 : -1.0;
            Now.DepthUntil = Time + FMath::RandRange(0.5, 1.25) / Fast;
        }
        if (Mode == HighGround)
        {
            Fly(Body, Forward, Right, Range);
            return;
        }
        if (Mode == Pad)
        {
            Bounce(Body);
            return;
        }
        Body.AddMovementInput(Around(Body.GetActorLocation() - Hall, Right * Now.Side + Forward * Now.Depth), 1.0f, false);
    }

    // The same way, turned round where it leads out of the ring.
    FVector Around(const FVector&in Off, const FVector&in Way)
    {
        FVector Out(Off.X, Off.Y, 0.0);
        FVector Move = Way.GetSafeNormal();
        if (Out.Size() < Ring - 60.0)
            return Move;
        Out = Out.GetSafeNormal();
        float64 Outwards = Move.DotProduct(Out);
        if (Outwards > 0.0)
            Move = Move - Out * (Outwards + 0.6);
        return Move.GetSafeNormal();
    }

    // From pad to pad over the player's head, steering to both sides like a player does.
    void Bounce(ADiscoveryCharacter Body)
    {
        UTFPracticeTracksState Now = State();
        float64 Fast = Pace();
        if (Fast != 1.0)
            TuneAir(Body, Fast);
        FVector Off = Body.GetActorLocation() - Hall;
        FVector Flat(Off.X, Off.Y, 0.0);
        if (Flat.Size() > PadEdge || Off.Z < 0.0)
        {
            UEmbarkUtils::TeleportActor(Body, BotSpot(Pad), FRotator(0.0, 180.0, 0.0), false, false);
            return;
        }
        if (Off.Z < 115.0 && Body.GetVelocity().Z <= 10.0)
        {
            // Past the player on one side or the other, or right over them.
            FVector Out = Flat.Size() < 1.0 ? FVector(1.0, 0.0, 0.0) : Flat.GetSafeNormal();
            // Not every way ends at a good distance, so it looks for one that does.
            float64 Best = 999999.0;
            for (int32 Try = 0; Try < 12 && Best > 300.0; Try++)
            {
                FVector Past = FVector(-Out.Y, Out.X, 0.0) * FMath::RandRange(-PadBeside, PadBeside);
                FVector Way = (Past - Flat).GetSafeNormal();
                float64 Miss = FMath::Abs((Flat + Way * PadFar).Size() - PadStart);
                if (Miss < Best)
                {
                    Best = Miss;
                    Now.Way = Way;
                }
            }
            FVector Up = FMath::VRandCone(FVector::UpVector, float32(FMath::DegreesToRadians(PadOff)));
            Body.LaunchCharacter((Up * PadUp + Now.Way * PadRun) * Fast, true, true);
            return;
        }
        // Forward stays held. Only left or right would cost most of the speed in the air.
        Body.AddMovementInput((Now.Way + FVector(-Now.Way.Y, Now.Way.X, 0.0) * (Now.Side * PadSteer)).GetSafeNormal(), 1.0f, false);
    }

    // The game's own numbers for a body in the air, for another speed. A changed body is made again before it
    // goes on at the normal speed.
    void TuneAir(ADiscoveryCharacter Body, float64 Fast)
    {
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::SpeedModifierName, Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::GravityScaleName, AirGravity * Fast * Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingAccelerationName, AirPush * Fast * Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingDecelerationName, AirBrake * Fast * Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingHorizontalDragThresholdSpeedName, AirDragFrom * Fast);
    }

    // Always at the same height, towards the player and past below them, then again from the start.
    void Fly(ADiscoveryCharacter Body, const FVector&in Forward, const FVector&in Right, float64 Range)
    {
        UTFPracticeTracksState Now = State();
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::GravityScaleName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingHorizontalDragCoefficientName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingLateralFrictionName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingDecelerationName, 0.0);
        FVector Off = Body.GetActorLocation() - SpotOf(HighGround);
        if (Now.bFresh || Range < 160.0 || Off.X < 60.0 || Range > StartAway + 400.0)
        {
            FVector Spot = BotSpot(HighGround);
            FVector Look = SpotOf(HighGround) - Spot;
            Look.Z = 0.0;
            UEmbarkUtils::TeleportActor(Body, Spot, Look.Rotation(), false, false);
            Now.bFresh = false;
            Now.Speed = Look.GetSafeNormal();
            Body.LaunchCharacter(Now.Speed, true, true);
            return;
        }
        FVector Wanted = (Forward + Right * Now.Side).GetSafeNormal() * (FlySpeed * Pace());
        FVector Change = Wanted - Now.Speed;
        Now.Speed = Now.Speed + Change.GetClampedToMaxSize(FlyPush * Pace() * Pace() * float64(Gameplay::GetWorldDeltaSeconds()));
        Body.LaunchCharacter(Now.Speed, true, true);
    }

    // As fast on its feet as in the scenario, in every direction.
    void Tune(ADiscoveryCharacter Body, float64 Fast, float64 Power)
    {
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::RunForwardSpeedName, Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::RunStrafingSpeedName, Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::RunBackpedalingSpeedName, Fast);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::BaseGroundAccelerationName, Power);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::BrakingDecelerationName, Power);
    }

    // In Air CELESTIAL the player stands on a plate in the air that nobody can see, or the bot could hide
    // under it. It only holds bodies: shots go through, and in all other scenarios bodies do too. On the
    // server and on the player's PC.
    void UsePlatform(int32 Mode)
    {
        UTFPracticeTracksState Now = State();
        // The plate itself is gone after joining another game.
        if (Now.Platform.Get() != nullptr && Now.bPlatform == (Mode == Celestial))
            return;
        Now.bPlatform = Mode == Celestial;
        TArray<AStaticMeshActor> All;
        GetAllActorsOfClass(All);
        for (AStaticMeshActor Part : All)
        {
            if (!Part.GetName().ToString().StartsWith("Platform_"))
                continue;
            Part.SetActorHiddenInGame(true);
            Part.StaticMeshComponent.SetCollisionResponseToAllChannels(ECollisionResponse::ECR_Ignore);
            // What the bodies of players and bots are in this game.
            Part.StaticMeshComponent.SetCollisionResponseToChannel(ECollisionChannel::ECC_GameTraceChannel3, ECollisionResponse::ECR_Block);
            Part.SetActorEnableCollision(Now.bPlatform);
            Now.Platform = Part;
        }
    }

    // The bot's controller calls this every tick, see TFPracticeBots.as.
    //@HookPrefix(AAIBotController::ReleaseStalePrimaryFire_Server)
    void BeforeReleaseStalePrimaryFire(AAIBotController __instance)
    {
        if (!TFPracticeCore::IsHere(__instance.GetWorld()) || __instance != TFPracticeCore::State().Target.Get())
            return;
        int32 Mode = TFPracticeTarget::Job();
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(__instance);
        // Nothing pulls it down there, so without this it would fly on for ever.
        int32 Made = TFPracticeCore::State().TargetMode;
        if (Body != nullptr && (Mode != Made || TFPracticeCore::State().bTargetParked) && TFPracticeFlock::IsFlying(Made))
            // A launch of exactly nothing would be ignored.
            Body.LaunchCharacter(FVector(0.1, 0.0, 0.0), true, true);
        if (Body == nullptr || !NeedsBot(Mode) || TFPracticeCore::State().bTargetNeedsSpawn || TFPracticeCore::State().TargetMode != Mode)
            return;
        if (Mode > Under)
        {
            TFPracticeFlock::Move(0, __instance, Body, Mode);
            return;
        }
        if (Mode == Under)
            Tune(Body, RunSpeed * Pace(), RunPush * Pace() * Pace());
        MoveBot(__instance, Body, Mode);
    }
}
