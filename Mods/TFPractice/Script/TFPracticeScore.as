// The clock and the points of the three scenarios, see TFPracticeTracks.as. Only on the
// player's own PC: what counts is what they see. Points like in KovaaK's: 100 per second with the
// crosshair on the target while fire is held, more on the head.

class UTFPracticeScoreState : UObject
{
    // Best points: for each scenario without recoil, then for each with it. -1 = none yet.
    TArray<int32> Best;
}

namespace TFPracticeScore
{
    const float64 RunSeconds = 60.0;
    const float64 PerSecond = 100.0;
    // Half the width of the bot, as in the scenarios. In PadTrack it is as wide as it really is.
    const float64 BodyRadius = 50.0;
    const FString File = "scores.txt";

    UTFPracticeScoreState State()
    {
        return Cast<UTFPracticeScoreState>(UTFPracticeScoreState.GetDefaultObject());
    }

    float64 HeadRadius(int32 Mode)
    {
        return Mode == TFPracticeTracks::HighGround ? 40.0 : 30.0;
    }

    float64 HeadFactor(int32 Mode)
    {
        return Mode == TFPracticeTracks::HighGround ? 2.0 : (Mode == TFPracticeTracks::Pad ? 1.0 : 3.0);
    }

    bool HasRecoil()
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count && Settings[TFPracticeSets::Kick] == 1;
    }

    int32 BestIndex(int32 Mode, bool bRecoil)
    {
        return Mode - TFPracticeTracks::HighGround + (bRecoil ? TFPracticeTracks::Count : 0);
    }

    void Load()
    {
        TArray<int32> Best;
        FString Text;
        TArray<FString> Cells;
        if (RD_ModStorage::ReadText(File, Text) && Text.Len() < 200)
            Text.ParseIntoArray(Cells, ";", true);
        int32 Version = Cells.Num() > 2 * TFPracticeTracks::Count ? String::Conv_StringToInt(Cells[2 * TFPracticeTracks::Count]) : 1;
        for (int32 Index = 0; Index < 2 * TFPracticeTracks::Count; Index++)
        {
            // PadTrack had a ball at first, and the bot in HighGroundTrack was much faster. Those points
            // cannot be compared with today's.
            int32 Mode = TFPracticeTracks::HighGround + Index % TFPracticeTracks::Count;
            bool bOld = (Mode == TFPracticeTracks::Pad && Version < 2) || (Mode == TFPracticeTracks::HighGround && Version < 3);
            Best.Add(Index < Cells.Num() && !bOld ? FMath::Clamp(String::Conv_StringToInt(Cells[Index]), -1, 99999) : -1);
        }
        State().Best = Best;
    }

    int32 BestOf(int32 Mode, bool bRecoil)
    {
        if (State().Best.Num() != 2 * TFPracticeTracks::Count)
            Load();
        return State().Best[BestIndex(Mode, bRecoil)];
    }

    // True if these points are more than ever before.
    bool Keep(int32 Mode, bool bRecoil, int32 Points)
    {
        if (Points <= FMath::Max(0, BestOf(Mode, bRecoil)))
            return false;
        State().Best[BestIndex(Mode, bRecoil)] = Points;
        FString Text;
        for (int32 Value : State().Best)
        {
            Text.Append(Value);
            Text += ";";
        }
        Text += "3;";
        RD_ModStorage::WriteText(File, Text);
        return true;
    }

    // How far this spot is from the line the player looks along, in cm. Look has the length 1.
    float64 OffLine(const FVector&in Eyes, const FVector&in Look, const FVector&in Spot)
    {
        FVector Way = Spot - Eyes;
        float64 Along = Way.DotProduct(Look);
        return Along <= 0.0 ? 999999.0 : (Way - Look * Along).Size();
    }

    // The same for the nearest point of an upright line, from Half below the middle to Half above.
    float64 OffUpright(const FVector&in Eyes, const FVector&in Look, const FVector&in Middle, float64 Half)
    {
        FVector Way = Middle - Eyes;
        // Where on the upright line it comes closest to the line of sight.
        float64 Flat = 1.0 - Look.Z * Look.Z;
        float64 Up = Flat < 0.0001 ? 0.0 : (Way.DotProduct(Look) * Look.Z - Way.Z) / Flat;
        return OffLine(Eyes, Look, Middle + FVector(0.0, 0.0, FMath::Clamp(Up, -Half, Half)));
    }

    // Whether the gun has recoil decides itself with every shot. Off: the view stays where it is.
    //@HookPrefix(UAimComponent::Fire)
    bool BeforeRecoil(UAimComponent __instance)
    {
        if (__instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()) || System::IsServer())
            return true;
        APawn Shooter = Cast<APawn>(__instance.GetOwner());
        if (Shooter == nullptr || !Shooter.IsLocallyControlled() || !TFPracticeTracks::IsTrack(TFPracticeTrainer::State().Mode))
            return true;
        return HasRecoil();
    }
}

class UTFPracticeScoreSubsystem : UScriptWorldSubsystem
{
    private UTFPracticeWidget Panel;
    private FString Shown;
    private int32 Mode = 0;
    private bool bRecoil = false;
    private TWeakObjectPtr<APawn> Body;
    // 0 = waiting for the first shot, 1 = running, 2 = over
    private int32 Stage = 0;
    private float64 Time = 0.0;
    private float64 Points = 0.0;
    // Seconds with fire held, on the target and on the head.
    private float64 Fire = 0.0;
    private float64 OnTarget = 0.0;
    private float64 OnHead = 0.0;
    private bool bNewBest = false;
    // The run was sent, and the last answer of the leaderboard before that.
    private bool bSent = false;
    private int32 SentAfter = 0;
    // Fire has to be let go once before another run can start.
    private bool bReleased = false;
    private float64 Since = 0.0;
    // How smooth the player's own flight is, for the log.
    private FVector LastSpot;
    private FVector LastSpeed;
    private int32 Jerks = 0;
    private float64 BiggestJerk = 0.0;

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    bool ShouldCreateSubsystem(UObject SubsystemOuter) const
    {
        UWorld World = Cast<UWorld>(SubsystemOuter);
        return World != nullptr && World.IsGameWorld() && World.GetNetMode() != ENetMode::NM_DedicatedServer;
    }

    // Back to waiting for the first shot.
    void Again()
    {
        Stage = 0;
        Time = 0.0;
        Points = 0.0;
        Fire = 0.0;
        OnTarget = 0.0;
        OnHead = 0.0;
        bNewBest = false;
        bSent = false;
        bReleased = false;
        Since = 0.0;
        Jerks = 0;
        BiggestJerk = 0.0;
    }

    // In UnderTrack every point also depends on how much of the fire was on the target.
    private float64 Total() const
    {
        if (Mode != TFPracticeTracks::Under)
            return Points;
        return Fire <= 0.0 ? 0.0 : Points * FMath::Sqrt(OnTarget / Fire);
    }

    private bool IsFiring(APlayerController Local, APawn Pawn) const
    {
        // With the menu open, the mouse is for the buttons.
        if (Local.GetbShowMouseCursor())
            return false;
        UInputAbilityHelperComponent Input = UInputAbilityHelperComponent::Get(Pawn, NAME_None);
        UInputActionStackComponent Stack = UInputActionStackComponent::Get(Pawn, NAME_None);
        return (Input != nullptr && Input.IsInputActionPressed(DiscoveryInputNames::PrimaryFire))
            || (Stack != nullptr && Stack.IsInputActionPressed(DiscoveryInputNames::PrimaryFire))
            || Local.IsInputKeyDown(EKeys::LeftMouseButton);
    }

    // 0 = beside the target, 1 = on it, 2 = on the head
    private int32 Aim(APlayerController Local) const
    {
        FVector Eyes = Local.PlayerCameraManager.GetCameraLocation();
        FVector Look = Local.PlayerCameraManager.GetCameraRotation().GetForwardVector();
        float64 Turn = Local.PlayerCameraManager.GetFOVAngle();
        ADiscoveryCharacter Shooter = Cast<ADiscoveryCharacter>(Body.Get());
        bool bSight = Shooter != nullptr && Shooter.ZoomingComponent != nullptr && Shooter.ZoomingComponent.GetZoomingState().Alpha > 0.5;
        int32 Best = 0;
        // Through a sight the player sees the dot a little above the middle, so that counts too.
        for (int32 Try = 0; Try < (bSight ? 2 : 1); Try++)
            Best = FMath::Max(Best, AimAt(Eyes, Look, Try == 0 ? 0.0 : Turn));
        return Best;
    }

    private int32 AimAt(const FVector&in Eyes, const FVector&in Look, float64 Turn) const
    {
        ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(TFPracticeTrainer::State().Dummy.Get());
        if (Bot == nullptr || Bot.Mesh == nullptr || Bot.CapsuleComponent == nullptr)
            return 0;
        // Where the player sees it: the body is drawn a little behind the capsule so that it moves smoothly.
        FVector Middle = Bot.Mesh.GetWorldLocation() - Bot.GetBaseTranslationOffset();
        float64 Down = Turn <= 0.0 ? 0.0 : TFPracticeTrainer::SightAboveAt(Middle.Distance(Eyes), Turn);
        // The bone is at the bottom of the head.
        FVector Head = Bot.Mesh.GetSocketLocation(n"Head") + FVector(0.0, 0.0, 8.0 - Down);
        if (TFPracticeScore::OffLine(Eyes, Look, Head) <= TFPracticeScore::HeadRadius(Mode))
            return 2;
        float64 Radius = Mode == TFPracticeTracks::Pad ? float64(Bot.CapsuleComponent.GetScaledCapsuleRadius()) : TFPracticeScore::BodyRadius;
        float64 Half = FMath::Max(0.0, float64(Bot.CapsuleComponent.GetScaledCapsuleHalfHeight()) - Radius);
        Middle.Z -= Down;
        return TFPracticeScore::OffUpright(Eyes, Look, Middle, Half) <= Radius ? 1 : 0;
    }

    // The player's flight in UnderTrack should be one smooth line. Every jump in it means that the
    // server saw it differently.
    private void WatchFlight(APawn Pawn, float64 DeltaTime)
    {
        FVector Spot = Pawn.GetActorLocation();
        FVector Speed = Pawn.GetVelocity();
        float64 Off = (Spot - LastSpot - (Speed + LastSpeed) * (DeltaTime * 0.5)).Size();
        // The turn on a pad itself is no jump.
        if (Speed.Z <= LastSpeed.Z && Off > 40.0)
        {
            Jerks++;
            BiggestJerk = FMath::Max(BiggestJerk, Off);
        }
        LastSpot = Spot;
        LastSpeed = Speed;
    }

    private void Finish()
    {
        Stage = 2;
        Since = 0.0;
        bReleased = false;
        bNewBest = TFPracticeScore::Keep(Mode, bRecoil, FMath::RoundToInt(Total()));
        TFPracticeKit::Pressed();
        SendRun();
        FString Line = "[TFPractice] " + TFPracticeTracks::NameOf(Mode) + ": ";
        Line.Append(FMath::RoundToInt(Total()));
        Line += " points, seconds with fire held ";
        Line.Append(FMath::RoundToInt(Fire));
        Line += ", on the target ";
        Line.Append(FMath::RoundToInt(OnTarget));
        Line += TFPracticeTrainer::State().Dummy.Get() == nullptr ? FString(", NO BOT") : FString(", bot found");
        if (Mode == TFPracticeTracks::Under)
        {
            Line += ", jumps in the flight: ";
            Line.Append(Jerks);
            Line += ", biggest ";
            Line.Append(FMath::RoundToInt(BiggestJerk));
            Line += " cm";
        }
        Log(Line);
    }

    // ---- Leaderboard ----

    private bool IsOnline() const
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count && Settings[TFPracticeSets::Online] == 1;
    }

    private int32 Hundredths(float64 Seconds) const
    {
        return FMath::RoundToInt(Seconds * 100.0);
    }

    private void SendRun()
    {
        ATFPracticeLink Link = TFPracticeTrainer::State().Link.Get();
        bSent = IsOnline() && Link != nullptr && FMath::RoundToInt(Total()) > 0;
        if (!bSent)
            return;
        SentAfter = TFPracticeBoardView::State().Count;
        Link.ServerRun(Mode, bRecoil, FMath::RoundToInt(Total()), Hundredths(Fire), Hundredths(OnTarget), Hundredths(OnHead));
    }

    // Under the numbers, after a run.
    private FString OnlineText() const
    {
        if (Stage != 2 || !bSent)
            return "";
        UTFPracticeBoardView Now = TFPracticeBoardView::State();
        if (Now.Count <= SentAfter || Now.Kind != "run" || Now.Mode != Mode || Now.bRecoil != bRecoil)
            return "Sending your score...";
        if (Now.Code != 200)
            return "Could not send your score.";
        return "Leaderboard: place " + Panel.Number(Now.Place) + " of " + Panel.Number(Now.Total);
    }

    // ---- Panel ----

    private FString Percent(float64 Part, float64 Whole) const
    {
        return Whole <= 0.0 ? FString("-") : Panel.Number(FMath::RoundToInt(100.0 * Part / Whole), "%");
    }

    private void Draw(APlayerController Local)
    {
        if (!System::IsValid(Panel))
        {
            if (Mode == 0)
                return;
            UClass Found = FSoftClassPath("/TFPractice/WBP_Track.WBP_Track_C").TryLoadClass();
            Panel = Found == nullptr ? nullptr : Cast<UTFPracticeWidget>(WidgetBlueprint::CreateWidget(Found, Local));
            if (Panel == nullptr)
                return;
            Panel.Dress("WBP_Track");
            Panel.AddToViewport(80);
            Shown = "";
        }
        int32 Tenths = FMath::CeilToInt(FMath::Max(0.0, TFPracticeScore::RunSeconds - Time) * 10.0);
        FString Left = Panel.Number(Tenths / 10) + "." + Panel.Number(Tenths % 10) + " s";
        int32 Now = FMath::RoundToInt(Total());
        int32 Best = Mode == 0 ? -1 : TFPracticeScore::BestOf(Mode, bRecoil);
        FString Hint = Stage == 0 ? "Hold fire to start." : (Stage == 1 ? "F5 starts over." : (bNewBest ? "New best! Hold fire to go again." : "Hold fire to go again."));
        FString All = Panel.Number(Mode) + Left + Panel.Number(Now) + "|" + Panel.Number(Best) + "|" + Percent(OnTarget, Fire) + Percent(OnHead, OnTarget) + Hint + OnlineText();
        if (All == Shown)
            return;
        Shown = All;
        Panel.ShowPart("TrackSize", Mode != 0);
        if (Mode == 0)
            return;
        Panel.Put("TrackTitle", TFPracticeTracks::NameOf(Mode));
        Panel.Put("TrackPoints", Panel.Number(Now), bNewBest ? "Y100" : "W100");
        Panel.Put("TrackValue0", Left);
        Panel.Put("TrackValue1", Percent(OnTarget, Fire));
        Panel.ShowPart("Track2", Mode != TFPracticeTracks::Pad);
        Panel.Put("TrackValue2", Percent(OnHead, OnTarget));
        Panel.Put("TrackName3", bRecoil ? "Best with recoil" : "Best");
        Panel.Put("TrackValue3", Panel.Number(Best));
        Panel.Put("TrackHint", Hint, bNewBest ? "Y100" : "W75");
        FString Online = OnlineText();
        Panel.ShowPart("TrackOnline", !Online.IsEmpty());
        Panel.Put("TrackOnline", Online);
    }

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Tick(float DeltaTime)
    {
        APlayerController Local = Gameplay::GetPlayerController(0);
        if (!System::IsValid(Local) || !TFPracticeCore::IsHere(Local.GetWorld()))
            return;
        APawn Pawn = Local.GetControlledPawn();
        int32 Now = TFPracticeTrainer::State().Mode;
        if (!TFPracticeTracks::IsTrack(Now) || Pawn == nullptr || Local.PlayerCameraManager == nullptr)
            Now = 0;
        bool bKick = TFPracticeScore::HasRecoil();
        // Another place, another gun or another choice: a run cannot go on.
        if (Now != Mode || Pawn != Body.Get() || bKick != bRecoil)
        {
            Mode = Now;
            Body = Pawn;
            bRecoil = bKick;
            Again();
            if (Pawn != nullptr)
            {
                LastSpot = Pawn.GetActorLocation();
                LastSpeed = Pawn.GetVelocity();
            }
        }
        float64 Seconds = float64(DeltaTime);
        if (Mode != 0)
        {
            int32 On = Aim(Local);
            if (Mode == TFPracticeTracks::Under)
                WatchFlight(Pawn, Seconds);
            Run(IsFiring(Local, Pawn), On, Seconds);
        }
        Draw(Local);
    }

    private void Run(bool bFiring, int32 On, float64 Seconds)
    {
        Since += Seconds;
        if (!bFiring)
            bReleased = true;
        if (Stage != 1)
        {
            if (!bFiring || !bReleased || Since < (Stage == 0 ? 0.3 : 1.5))
                return;
            Again();
            Stage = 1;
        }
        // The last piece only counts as far as the time goes.
        float64 Piece = FMath::Min(Seconds, TFPracticeScore::RunSeconds - Time);
        Time += Seconds;
        if (bFiring)
        {
            Fire += Piece;
            if (On > 0)
            {
                OnTarget += Piece;
                Points += Piece * TFPracticeScore::PerSecond * (On == 2 ? TFPracticeScore::HeadFactor(Mode) : 1.0);
            }
            if (On == 2)
                OnHead += Piece;
        }
        if (Time >= TFPracticeScore::RunSeconds)
            Finish();
    }
}
