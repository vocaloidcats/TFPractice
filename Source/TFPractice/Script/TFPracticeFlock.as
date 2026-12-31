// The four scenarios after KovaaK's "ControlSwitch - THE FINALS", "WiggleStrafes", "gp close long
// strafes" and "Air CELESTIAL": how their bots move, and the four extra bots of ControlSwitch. Bot 0
// is the one of all other scenarios, see TFPracticeTarget.as. Runs on the server.

struct FTFPracticeFlyer
{
    // 1 or -1, and until when.
    float64 Side = 1.0;
    float64 SideUntil = 0.0;
    float64 Depth = 1.0;
    float64 DepthUntil = 0.0;
    FVector Speed;
    // It starts at a new place.
    bool bFresh = true;
    // Shot down: it comes back at this time, and waits out of sight until then.
    float64 BackAt = 0.0;
    bool bAway = false;
    // Air CELESTIAL: which of the nine kinds of bots it is. WiggleStrafes: 1 = the quicker strafes.
    int32 Kind = 0;
    float64 KindUntil = 0.0;
    // Air CELESTIAL: whether its jetpack is on, and until when that stays so.
    bool bJet = false;
    float64 JetUntil = 0.0;
    // How much of its life is left, 1 = all of it. Only to show it, see SetLeft.
    float64 Left = 1.0;
}

struct FTFPracticeExtra
{
    TWeakObjectPtr<AController> Controller;
    bool bNeedsSpawn = true;
    bool bParked = false;
}

class UTFPracticeFlockState : UObject
{
    FString WorldName;
    TArray<FTFPracticeFlyer> Flyers;
    // How often each bot was shot down.
    TArray<int32> Downs;
    // Air CELESTIAL: how many of its nine bots were shot down in this run.
    int32 Order = 0;
    TArray<FTFPracticeExtra> Extras;
}

namespace TFPracticeFlock
{
    const int32 Count = 5;
    const FString BotName("Switch Target ");

    // ControlSwitch, in cm and seconds. As fast as a Heavy sprints, like in HighGroundTrack. (The
    // scenario has 1140 and 5415.)
    const float64 SwitchAway = 2700.0;
    const float64 SwitchNear = 1500.0;
    const float64 SwitchFar = 2750.0;
    const float64 SwitchLeft = -37.0;
    const float64 SwitchRight = 53.0;
    const float64 SwitchBelow = -1096.0;
    const float64 SwitchAbove = 344.0;

    // WiggleStrafes and gp close long strafes have targets 4.5 and 5 m high. Everything here is
    // smaller by as much as a real bot is, so it looks the same from where the player stands.
    const float64 WiggleStart = 397.0;
    const float64 WiggleNear = 292.0;
    const float64 WiggleFar = 389.0;
    const float64 WiggleSpeed = 661.0;
    const float64 WigglePush = 2400.0;
    const float64 WiggleGrip = 4.0;
    const float64 LongStart = 1066.0;
    const float64 LongNear = 110.0;
    const float64 LongFar = 277.0;
    const float64 LongSpeed = 599.0;
    const float64 LongPush = 6660.0;
    const float64 LongGrip = 8.0;

    // Air CELESTIAL: its bots are as big as real ones, so nothing is scaled. The player stands on a
    // plate in the air that nobody sees, see make_range.py. Heights are measured from the player's.
    const float64 PlatformTop = 1152.0;
    const float64 AirStart = 2500.0;
    const float64 AirLowest = -1050.0;
    const float64 AirHighest = 1500.0;
    const int32 AirBots = 9;

    UTFPracticeFlockState State()
    {
        UTFPracticeFlockState Now = Cast<UTFPracticeFlockState>(UTFPracticeFlockState.GetDefaultObject());
        while (Now.Flyers.Num() < Count)
            Now.Flyers.Add(FTFPracticeFlyer());
        while (Now.Downs.Num() < Count)
            Now.Downs.Add(0);
        while (Now.Extras.Num() < Count)
            Now.Extras.Add(FTFPracticeExtra());
        return Now;
    }

    // Whether the bots of this scenario are held up by nothing.
    bool IsFlying(int32 Mode)
    {
        return Mode == TFPracticeTracks::HighGround || Mode == TFPracticeTracks::Switch || Mode == TFPracticeTracks::Celestial;
    }

    // ---- Shot down ----

    // Seconds with the crosshair on a bot until it is down, the head counts double where it does for
    // the points. 0 = never. Order: how many bots of Air CELESTIAL were down before, the last one lasts
    // less long.
    float64 LifeOf(int32 Mode, int32 Order = 0)
    {
        if (Mode == TFPracticeTracks::Celestial)
            return Order == AirBots - 1 ? 7.0 : 8.0;
        return Mode == TFPracticeTracks::Switch ? 0.74 : (Mode == TFPracticeTracks::Long ? 5.52 : 0.0);
    }

    float64 WaitOf(int32 Mode)
    {
        return Mode == TFPracticeTracks::Long ? 0.4 : (Mode == TFPracticeTracks::Celestial ? 1.5 : 0.0);
    }

    // The player's screen says when, because there it is decided what was hit. Before is the number
    // it knew: that way nobody goes down twice for the same hit.
    void Down(int32 Index, int32 Before)
    {
        UTFPracticeFlockState Now = State();
        int32 Mode = TFPracticeCore::TrackMode();
        if (Index < 0 || Index >= Count || LifeOf(Mode) <= 0.0 || (Index > 0 && Mode != TFPracticeTracks::Switch) || Now.Downs[Index] != Before)
            return;
        Now.Downs[Index]++;
        if (Mode == TFPracticeTracks::Celestial)
            Now.Order = (Now.Order + 1) % AirBots;
        Now.Flyers[Index].bFresh = true;
        Now.Flyers[Index].Left = 1.0;
        Now.Flyers[Index].BackAt = Gameplay::GetTimeSeconds() + WaitOf(Mode);
    }

    // The player's screen counts the hits, so it also says what the health bar has to show.
    void SetLeft(int32 Index, int32 Percent)
    {
        if (Index >= 0 && Index < Count)
            State().Flyers[Index].Left = FMath::Clamp(float64(Percent) / 100.0, 0.0, 1.0);
    }

    // The health bar, every tick: the bullets themselves do not change it. A bot that cannot be shot down is always full.
    void ShowHealth(ADiscoveryCharacter Body, int32 Index, int32 Mode)
    {
        float64 Full = float64(Body.HealthComponent.GetMaxHealth());
        float64 Wanted = LifeOf(Mode) > 0.0 ? FMath::Max(1.0, Full * State().Flyers[Index].Left) : Full;
        if (FMath::Abs(float64(Body.HealthComponent.GetHealth()) - Wanted) > 0.1)
            Body.HealthComponent.SetHealth(Wanted);
    }

    // The run was broken off, so the first bot has to come again.
    void First()
    {
        UTFPracticeFlockState Now = State();
        if (TFPracticeCore::TrackMode() != TFPracticeTracks::Celestial || Now.Order == 0)
            return;
        Now.Order = 0;
        Now.Flyers[0].bFresh = true;
        Now.Flyers[0].BackAt = 0.0;
    }

    FString DownsText()
    {
        FString Text;
        for (int32 Value : State().Downs)
        {
            Text.Append(Value);
            Text += ";";
        }
        return Text;
    }

    void Start(int32 Index)
    {
        FTFPracticeFlyer Fresh;
        State().Flyers[Index] = Fresh;
    }

    // ---- Where they start ----

    FVector Spot(int32 Mode, int32 Index)
    {
        if (Mode == TFPracticeTracks::Wiggle)
            return TFPracticeTracks::Hall + FVector(WiggleStart, 0.0, 120.0);
        if (Mode == TFPracticeTracks::Long)
            return TFPracticeTracks::Hall + FVector(LongStart * 0.5, 0.0, 120.0);
        if (Mode == TFPracticeTracks::Celestial)
        {
            // Somewhere the player can see it come.
            AController Player = TFPracticeCore::TrackPlayer();
            float64 Look = (Player == nullptr ? 0.0 : Player.GetControlRotation().Yaw) + FMath::RandRange(-30.0, 30.0);
            FVector Way(FMath::Cos(FMath::DegreesToRadians(Look)), FMath::Sin(FMath::DegreesToRadians(Look)), 0.0);
            return TFPracticeTracks::SpotOf(Mode) + Way * AirStart;
        }
        FVector Best = TFPracticeTracks::SpotOf(Mode) + FVector(SwitchAway, 0.0, 0.0);
        float64 Most = -1.0;
        // Of a few places the one with the most room to the others.
        for (int32 Try = 0; Try < 5; Try++)
        {
            float64 Turn = FMath::DegreesToRadians(FMath::RandRange(SwitchLeft, SwitchRight));
            FVector Place = TFPracticeTracks::SpotOf(Mode) + FVector(FMath::Cos(Turn) * SwitchAway, FMath::Sin(Turn) * SwitchAway, FMath::RandRange(SwitchBelow, SwitchAbove));
            float64 Room = 400.0;
            for (int32 Other = 0; Other < Count; Other++)
            {
                ADiscoveryCharacter Body = Other == Index ? nullptr : BodyOf(Other);
                if (Body != nullptr)
                    Room = FMath::Min(Room, Body.GetActorLocation().Distance(Place));
            }
            if (Room > Most)
            {
                Most = Room;
                Best = Place;
            }
        }
        return Best;
    }

    ADiscoveryCharacter BodyOf(int32 Index)
    {
        return TFPracticeCore::BodyOf(Index == 0 ? TFPracticeCore::State().Target.Get() : State().Extras[Index].Controller.Get());
    }

    // ---- Moving ----

    // Holds it in the air at this speed.
    void Hover(ADiscoveryCharacter Body, const FVector&in Speed)
    {
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::GravityScaleName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingHorizontalDragCoefficientName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingLateralFrictionName, 0.0);
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::FallingDecelerationName, 0.0);
        // A launch of exactly nothing would be ignored.
        Body.LaunchCharacter(Speed.Size() < 0.1 ? FVector(0.1, 0.0, 0.0) : Speed, true, true);
    }

    // How a body in KovaaK's gets faster and turns round. Grip is its friction.
    FVector Push(const FVector&in Speed, const FVector&in Way, float64 Fast, float64 Power, float64 Grip, float64 Seconds)
    {
        FVector Turned = Speed - (Speed - Way * Speed.Size()) * FMath::Min(Seconds * Grip, 1.0);
        return (Turned + Way * (Power * Seconds)).GetClampedToMaxSize(Fast);
    }

    // Left and right take turns.
    void Turn(FTFPracticeFlyer&inout Flyer, float64 Time, float64 Least, float64 Most)
    {
        if (Time < Flyer.SideUntil && Flyer.SideUntil - Time < 6.0)
            return;
        Flyer.Side = -Flyer.Side;
        Flyer.SideUntil = Time + FMath::RandRange(Least, Most) / TFPracticeTracks::Pace();
    }

    // Towards the player and away take turns too, but only within these distances.
    void Reach(FTFPracticeFlyer&inout Flyer, float64 Time, float64 Range, float64 Near, float64 Far, float64 Least, float64 Most)
    {
        if (Time >= Flyer.DepthUntil || Flyer.DepthUntil - Time > 6.0)
        {
            Flyer.Depth = Flyer.Depth > 0.0 ? -1.0 : 1.0;
            Flyer.DepthUntil = Time + FMath::RandRange(Least, Most) / TFPracticeTracks::Pace();
        }
        if (Range < Near)
            Flyer.Depth = -1.0;
        else if (Range > Far)
            Flyer.Depth = 1.0;
    }

    // From once per server tick.
    void Move(int32 Index, AController Bot, ADiscoveryCharacter Body, int32 Mode)
    {
        ADiscoveryCharacter Player = TFPracticeCore::BodyOf(TFPracticeCore::TrackPlayer());
        if (Player == nullptr)
            return;
        FTFPracticeFlyer& Flyer = State().Flyers[Index];
        float64 Time = Gameplay::GetTimeSeconds();
        if (Flyer.bFresh)
        {
            if (Time < Flyer.BackAt && Flyer.BackAt - Time < 3.0)
            {
                if (!Flyer.bAway)
                    UEmbarkUtils::TeleportActor(Body, TFPracticeTarget::Parking(Index), FRotator::ZeroRotator, false, false);
                Flyer.bAway = true;
                if (IsFlying(Mode))
                    Hover(Body, FVector::ZeroVector);
                return;
            }
            FVector Place = Spot(Mode, Index);
            FVector Look = Player.GetActorLocation() - Place;
            Look.Z = 0.0;
            UEmbarkUtils::TeleportActor(Body, Place, Look.Rotation(), false, false);
            Body.LaunchCharacter(FVector(0.1, 0.0, 0.0), true, true);
            Start(Index);
            Flyer.bFresh = false;
            Flyer.Side = TFPracticeBots::Chance(0.5) ? 1.0 : -1.0;
            // They always come in the same order.
            Flyer.Kind = Mode == TFPracticeTracks::Celestial ? State().Order : 0;
            return;
        }
        FVector Off = Body.GetActorLocation() - Player.GetActorLocation();
        FVector Forward(-Off.X, -Off.Y, 0.0);
        float64 Range = Forward.Size();
        if (Range < 1.0)
            return;
        Forward = Forward / Range;
        FVector Right(-Forward.Y, Forward.X, 0.0);
        if (Mode == TFPracticeTracks::Switch)
            Glide(Flyer, Bot, Body, Time, Off, Forward, Right, Range);
        else if (Mode == TFPracticeTracks::Celestial)
            Soar(Flyer, Bot, Body, Time, Off, Forward, Right, Range);
        else
            Strafe(Flyer, Bot, Body, Mode, Time, Forward, Right, Range);
    }

    // ControlSwitch: always at the height it started at.
    void Glide(FTFPracticeFlyer&inout Flyer, AController Bot, ADiscoveryCharacter Body, float64 Time, const FVector&in Off, const FVector&in Forward, const FVector&in Right, float64 Range)
    {
        float64 Fast = TFPracticeTracks::Pace();
        Turn(Flyer, Time, 0.42, 0.84);
        Reach(Flyer, Time, Range, SwitchNear, SwitchFar, 1.7, 2.1);
        // Never behind the player, where the wall is.
        if (Off.X < Range * 0.35)
            Flyer.Side = Right.X > 0.0 ? 1.0 : -1.0;
        FVector Wanted = (Forward * Flyer.Depth + Right * Flyer.Side).GetSafeNormal() * (TFPracticeTracks::FlySpeed * Fast);
        FVector Change = Wanted - Flyer.Speed;
        Flyer.Speed = Flyer.Speed + Change.GetClampedToMaxSize(TFPracticeTracks::FlyPush * Fast * Fast * float64(Gameplay::GetWorldDeltaSeconds()));
        // Nobody can sprint sideways, so it looks where it runs.
        if (Flyer.Speed.Size() > 50.0)
            Bot.SetControlRotation(Flyer.Speed.Rotation());
        Hover(Body, Flyer.Speed);
    }

    // WiggleStrafes and gp close long strafes, on the ground.
    void Strafe(FTFPracticeFlyer&inout Flyer, AController Bot, ADiscoveryCharacter Body, int32 Mode, float64 Time, const FVector&in Forward, const FVector&in Right, float64 Range)
    {
        Bot.SetControlRotation(Forward.Rotation());
        if (Mode == TFPracticeTracks::Wiggle)
        {
            if (Time >= Flyer.KindUntil || Flyer.KindUntil - Time > 12.0)
            {
                Flyer.Kind = TFPracticeBots::Chance(0.45) ? 0 : 1;
                Flyer.KindUntil = Time + FMath::RandRange(3.0, 5.0) / TFPracticeTracks::Pace();
            }
            if (Flyer.Kind == 0)
                Turn(Flyer, Time, 0.5, 0.85);
            else
                Turn(Flyer, Time, 0.25, 0.5);
            Reach(Flyer, Time, Range, WiggleNear, WiggleFar, 0.3, 0.6);
            Drive(Flyer, Body, (Right * Flyer.Side + Forward * Flyer.Depth * 0.92).GetSafeNormal(), WiggleSpeed, WigglePush, WiggleGrip);
            return;
        }
        Turn(Flyer, Time, 0.5, 1.5);
        // Here the player can walk around. It turns back before it runs into a wall.
        FVector Middle = Body.GetActorLocation() - TFPracticeTracks::Hall;
        FVector Way = Right * Flyer.Side;
        if ((FMath::Abs(Middle.X) > 3700.0 && Middle.X * Way.X > 0.0) || (FMath::Abs(Middle.Y) > 3700.0 && Middle.Y * Way.Y > 0.0))
        {
            Flyer.Side = -Flyer.Side;
            Flyer.SideUntil = Time + FMath::RandRange(0.5, 1.5) / TFPracticeTracks::Pace();
            Way = Right * Flyer.Side;
        }
        float64 Depth = Range < LongNear ? -1.0 : (Range > LongFar ? 1.0 : 0.0);
        Drive(Flyer, Body, (Way + Forward * Depth * 0.92).GetSafeNormal(), LongSpeed, LongPush, LongGrip);
    }

    // The game's own ground friction turns a player around faster than in these scenarios. So the
    // speed is worked out as it is there, and the legs only have to keep up with it.
    void Drive(FTFPracticeFlyer&inout Flyer, ADiscoveryCharacter Body, const FVector&in Way, float64 NormalTop, float64 Push, float64 Grip)
    {
        float64 Fast = TFPracticeTracks::Pace();
        float64 Top = NormalTop * Fast;
        float64 Seconds = FMath::Min(0.1, float64(Gameplay::GetWorldDeltaSeconds()));
        FVector Now = Flyer.Speed - (Flyer.Speed - Way * Flyer.Speed.Size()) * FMath::Min(1.0, Seconds * Grip * Fast);
        Flyer.Speed = (Now + Way * (Push * Fast * Fast * Seconds)).GetClampedToMaxSize(Top);
        TFPracticeTracks::Tune(Body, Top, TFPracticeTracks::RunPush * Fast * Fast);
        Body.AddMovementInput(Flyer.Speed.GetSafeNormal(), float32(Flyer.Speed.Size() / Top), false);
    }

    // Air CELESTIAL. Nine kinds of bots: four of them with 1200, four with 1600 and one with 2000. Of
    // each four, two stay close and two far away, one with long and one with short strafes. The run ends
    // when all nine are down.
    void Soar(FTFPracticeFlyer&inout Flyer, AController Bot, ADiscoveryCharacter Body, float64 Time, const FVector&in Off, const FVector&in Forward, const FVector&in Right, float64 Range)
    {
        bool bSaucer = Flyer.Kind == 8;
        bool bFast = Flyer.Kind >= 4;
        bool bFar = Flyer.Kind % 2 == 1;
        bool bShort = !bSaucer && Flyer.Kind % 4 >= 2;
        // Its time goes faster or slower as a whole: the steps are longer or shorter, and so is the way in the end.
        float64 Fast = TFPracticeTracks::Pace();
        float64 Seconds = float64(Gameplay::GetWorldDeltaSeconds()) * Fast;
        Turn(Flyer, Time, bShort ? 0.25 : 0.5, bShort ? 0.5 : 1.5);
        float64 Near = bFar ? 1750.0 : 700.0;
        float64 Far = bFar ? 2500.0 : 1000.0;
        float64 Depth = Range < Near ? -1.0 : (Range > Far ? 1.0 : 0.0);
        FVector Flat(Flyer.Speed.X, Flyer.Speed.Y, 0.0);
        FVector Way = (Right * Flyer.Side + Forward * Depth).GetSafeNormal();
        Flat = Push(Flat, Way, bSaucer ? 2000.0 : (bFast ? 1600.0 : 1200.0), bSaucer ? 16000.0 : (bFast ? 6000.0 : 7000.0), bSaucer ? 0.0 : (bFast ? 0.5 : 0.35), Seconds);
        // The jetpack comes on and off, and gravity does the rest.
        if (Time >= Flyer.JetUntil || Flyer.JetUntil - Time > 2.0)
        {
            Flyer.bJet = TFPracticeBots::Chance(bFar ? 0.6 : 0.5);
            Flyer.JetUntil = Time + FMath::RandRange(bFar ? 0.1 : 0.05, bFar ? 0.5 : 0.3) / Fast;
        }
        float64 Up = Flyer.Speed.Z - (bSaucer ? 2940.0 : 1960.0) * Seconds;
        if (Flyer.bJet)
            Up = FMath::Max(Up, FMath::Min(Up + (bSaucer ? 6000.0 : 2500.0) * Seconds, bSaucer ? 400.0 : 600.0));
        // From the ground it jumps.
        if (Off.Z < AirLowest && Up < 0.0)
            Up = Flyer.bJet ? (bSaucer ? 800.0 : 500.0) : 0.0;
        if (Off.Z > AirHighest && Up > 0.0)
            Up = 0.0;
        Flyer.Speed = FVector(Flat.X, Flat.Y, Up);
        Bot.SetControlRotation(Forward.Rotation());
        Hover(Body, Flyer.Speed * Fast);
    }

    // ---- The four extra bots ----

    int32 IndexOf(const AController Controller)
    {
        for (int32 Index = 1; Index < Count; Index++)
        {
            if (Controller != nullptr && State().Extras[Index].Controller.Get() == Controller)
                return Index;
        }
        return -1;
    }

    FString NameOf(int32 Index)
    {
        FString Name = BotName;
        Name.Append(Index);
        return Name;
    }

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeFlockState Now = State();
        UTFPracticeCoreState Core = TFPracticeCore::State();
        if (Now.WorldName != Core.WorldName)
        {
            Now.WorldName = Core.WorldName;
            Now.Extras.Empty();
            Now.Flyers.Empty();
            Now.Downs.Empty();
            Now.Order = 0;
            State();
        }
        bool bWanted = TFPracticeCore::TrackMode() == TFPracticeTracks::Switch;
        float64 Time = Gameplay::GetTimeSeconds();
        for (int32 Index = 1; Index < Count; Index++)
        {
            FTFPracticeExtra& Extra = Now.Extras[Index];
            AAIBotController Bot = Cast<AAIBotController>(Extra.Controller.Get());
            if (!TFPracticeTarget::IsUsable(Bot))
            {
                Bot = TFPracticeRamps::Find(NameOf(Index));
                Extra.Controller = Bot;
                Extra.bNeedsSpawn = true;
            }
            if (Bot == nullptr)
            {
                UAIBotSpawnerComponent Spawner = bWanted ? AIBotSpawnUtils::Get_Server() : nullptr;
                if (Spawner != nullptr && Spawner.SpawnRequests.Num() == 0 && (Time >= Core.NextBot || Core.NextBot - Time > 2.0))
                    TFPracticeBots::Ask(GameState, NameOf(Index), TFPracticeTarget::Parking(Index), Time);
            }
            else if (!TFPracticeCore::IsAnybody())
            {
                AIBotUtils::DestroyBotController_Server(Bot);
                Extra.Controller = nullptr;
            }
            else
                UpdateExtra(Extra, Index, Bot, bWanted);
        }
    }

    // Once made, they stay and wait out of sight: making them again costs frames.
    void UpdateExtra(FTFPracticeExtra&inout Extra, int32 Index, AAIBotController Bot, bool bWanted)
    {
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Bot))
            return;
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(Bot);
        if (Body == nullptr || Extra.bNeedsSpawn)
        {
            TFPracticeCore::Equip(Bot, EArchetypeSize::Heavy, "LMG_LewisGun_01", "");
            Extra.bParked = true;
            Extra.bNeedsSpawn = !TFPracticeCore::Respawn(Bot, FTransform(FRotator(0.0, 180.0, 0.0), TFPracticeTarget::Parking(Index)));
            return;
        }
        ShowHealth(Body, Index, TFPracticeTracks::Switch);
        if (Extra.bParked == !bWanted)
            return;
        Extra.bParked = !bWanted;
        Start(Index);
        if (Extra.bParked)
            UEmbarkUtils::TeleportActor(Body, TFPracticeTarget::Parking(Index), FRotator::ZeroRotator, false, false);
    }

    // The body of an extra bot, if it is in play.
    APawn InPlay(int32 Index)
    {
        FTFPracticeExtra& Extra = State().Extras[Index];
        return Extra.bParked || Extra.bNeedsSpawn ? nullptr : TFPracticeCore::BodyOf(Extra.Controller.Get());
    }

    // The bot's controller calls this every tick, see TFPracticeBots.as.
    //@HookPrefix(AAIBotController::ReleaseStalePrimaryFire_Server)
    void BeforeReleaseStalePrimaryFire(AAIBotController __instance)
    {
        if (!TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        int32 Index = IndexOf(__instance);
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(__instance);
        if (Index < 0 || Body == nullptr || State().Extras[Index].bNeedsSpawn)
            return;
        if (State().Extras[Index].bParked)
            Hover(Body, FVector::ZeroVector);
        else
            Move(Index, __instance, Body, TFPracticeTracks::Switch);
    }
}
