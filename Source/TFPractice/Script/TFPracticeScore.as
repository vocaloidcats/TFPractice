// The clock and the points of the scenarios, see TFPracticeTracks.as. Only on the
// player's own PC: what counts is what they see. Points like in KovaaK's: 100 per second with the
// crosshair on the target while fire is held, more on the head. Only Air CELESTIAL counts the other way
// round: it ends when all bots are down, and the points are what is left of 1000 seconds.

class UTFPracticeScoreState : UObject
{
    // Best points, see KeyOf.
    TMap<FString, int32> Best;
    bool bLoaded = false;
}

namespace TFPracticeScore
{
    const float64 RunSeconds = 60.0;
    const float64 AirSeconds = 1000.0;
    const float64 PerSecond = 100.0;
    // Half the width of the Heavy bots, as in the scenarios. The others are as wide as they really are.
    const float64 BodyRadius = 50.0;
    const FString File = "bests.txt";
    // Up to version 1.10.1, when weapons and inputs were not kept apart.
    const FString OldFile = "scores.txt";
    // What the player aims with.
    const int32 Both = 0;
    const int32 Mouse = 1;
    const int32 Pad = 2;

    UTFPracticeScoreState State()
    {
        return Cast<UTFPracticeScoreState>(UTFPracticeScoreState.GetDefaultObject());
    }

    bool IsAgainstTime(int32 Mode)
    {
        return Mode == TFPracticeTracks::Celestial;
    }

    // Points against time are kept in hundredths, or many would have the same.
    FString PointsText(int32 Mode, int32 Points)
    {
        if (Points < 0)
            return "-";
        FString Text;
        if (!IsAgainstTime(Mode))
        {
            Text.Append(Points);
            return Text;
        }
        Text.Append(Points / 100);
        Text += Points % 100 < 10 ? ".0" : ".";
        Text.Append(Points % 100);
        return Text;
    }

    float64 HeadRadius(int32 Mode)
    {
        return Mode == TFPracticeTracks::HighGround || Mode == TFPracticeTracks::Switch ? 40.0 : 30.0;
    }

    float64 HeadFactor(int32 Mode)
    {
        return Mode == TFPracticeTracks::HighGround || Mode == TFPracticeTracks::Switch ? 2.0 : (Mode == TFPracticeTracks::Under ? 3.0 : 1.0);
    }

    bool IsWide(int32 Mode)
    {
        return Mode != TFPracticeTracks::Pad && Mode != TFPracticeTracks::Wiggle && Mode != TFPracticeTracks::Long;
    }

    int32 InputNow(const APlayerController Local)
    {
        return UIEmbarkInputSystemHelper::IsUsingGamepad(Local) ? Pad : Mouse;
    }

    FString InputName(int32 Input)
    {
        return Input == Pad ? "pad" : (Input == Mouse ? "mnk" : "mixed");
    }

    int32 GunNow()
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count ? Settings[TFPracticeSets::Gun] : 0;
    }

    bool HasRecoil()
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count && Settings[TFPracticeSets::Kick] == 1;
    }

    // How fast the scenarios run, as chosen in the menu.
    int32 PaceNow()
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count ? Settings[TFPracticeSets::Pace] : TFPracticeSets::NormalPace;
    }

    // Everything that makes up a list of its own.
    FString KeyOf(int32 Mode, bool bRecoil, int32 Gun, int32 Input)
    {
        return Start(Mode, bRecoil) + TFPracticeGuns::Parts(Gun)[0] + " " + InputName(Input);
    }

    FString Start(int32 Mode, bool bRecoil)
    {
        return TFPracticeTracks::KeyOf(Mode) + (bRecoil ? " 1 " : " 0 ");
    }

    // A line for each: scenario, recoil, weapon, input, points.
    void Load()
    {
        UTFPracticeScoreState Now = State();
        Now.bLoaded = true;
        Now.Best.Empty();
        FString Text;
        if (!RD_ModStorage::ReadText(File, Text))
        {
            LoadOld();
            return;
        }
        TArray<FString> Lines;
        Text.ParseIntoArray(Lines, "\n", true);
        for (int32 Index = 0; Index < Lines.Num() && Index < 5000; Index++)
        {
            TArray<FString> Cells;
            Lines[Index].TrimStartAndEnd().ParseIntoArray(Cells, " ", true);
            if (Cells.Num() == 5)
                Now.Best.Add(Cells[0] + " " + Cells[1] + " " + Cells[2] + " " + Cells[3], FMath::Clamp(String::Conv_StringToInt(Cells[4]), 0, 99999));
        }
    }

    // The bests of the first three scenarios, without recoil and then with it. Nobody knows any more
    // which weapon they were made with, so they only count for the best of all weapons.
    void LoadOld()
    {
        FString Text;
        TArray<FString> Cells;
        if (!RD_ModStorage::ReadText(OldFile, Text) || Text.Len() > 200)
            return;
        Text.ParseIntoArray(Cells, ";", true);
        int32 Version = Cells.Num() > 6 ? String::Conv_StringToInt(Cells[6]) : 1;
        for (int32 Index = 0; Index < FMath::Min(6, Cells.Num()); Index++)
        {
            // PadTrack had a ball at first, and the bot in HighGroundTrack was much faster. Those points
            // cannot be compared with today's.
            int32 Mode = TFPracticeTracks::HighGround + Index % 3;
            int32 Points = FMath::Clamp(String::Conv_StringToInt(Cells[Index]), -1, 99999);
            bool bOld = (Mode == TFPracticeTracks::Pad && Version < 2) || (Mode == TFPracticeTracks::HighGround && Version < 3);
            if (Points > 0 && !bOld)
                State().Best.Add(Start(Mode, Index >= 3) + "- -", Points);
        }
    }

    // -1 = none yet.
    int32 BestOf(int32 Mode, bool bRecoil, int32 Gun, int32 Input)
    {
        if (!State().bLoaded)
            Load();
        FString Key = KeyOf(Mode, bRecoil, Gun, Input);
        return State().Best.Contains(Key) ? State().Best[Key] : -1;
    }

    // With any weapon and input.
    int32 BestOfAll(int32 Mode, bool bRecoil)
    {
        if (!State().bLoaded)
            Load();
        int32 Most = -1;
        for (TMapIterator<FString, int32>& Entry : State().Best)
        {
            if (Entry.GetKey().StartsWith(Start(Mode, bRecoil)))
                Most = FMath::Max(Most, Entry.GetValue());
        }
        return Most;
    }

    // True if these points are more than ever before.
    bool Keep(int32 Mode, bool bRecoil, int32 Gun, int32 Input, int32 Points)
    {
        if (Points <= FMath::Max(0, BestOf(Mode, bRecoil, Gun, Input)))
            return false;
        State().Best.Add(KeyOf(Mode, bRecoil, Gun, Input), Points);
        FString Text;
        for (TMapIterator<FString, int32>& Entry : State().Best)
        {
            Text += Entry.GetKey() + " ";
            Text.Append(Entry.GetValue());
            Text += "\n";
        }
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
    private int32 Gun = 0;
    private int32 Pace = TFPracticeSets::NormalPace;
    // What the player aims with, and how long fire was held with the mouse and with the controller.
    private int32 Input = TFPracticeScore::Mouse;
    private float64 WithMouse = 0.0;
    private float64 WithPad = 0.0;
    private TWeakObjectPtr<APawn> Body;
    // For each bot: seconds it was hit since it came back, how often it had been shot down then, and
    // until when to wait for the server to take it away. Before GoneFrom it cannot be hit in any case.
    private TArray<float64> Worn;
    private TArray<int32> Gone;
    private TArray<float64> GoneUntil;
    private TArray<float64> GoneFrom;
    // How many bots were shot down in this run.
    private int32 Shot = 0;
    private float64 Clock = 0.0;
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
        WithMouse = 0.0;
        WithPad = 0.0;
        Worn.Empty();
        for (int32 Index = 0; Index < TFPracticeFlock::Count; Index++)
            Worn.Add(0.0);
        Shot = 0;
        ATFPracticeLink Link = TFPracticeTrainer::State().Link.Get();
        if (Mode == TFPracticeTracks::Celestial && Link != nullptr)
            Link.ServerFirst();
    }

    // Faster or slower runs are only for practice: they are not kept or sent anywhere.
    private bool Counts() const
    {
        return Pace == TFPracticeSets::NormalPace;
    }

    // In UnderTrack every point also depends on how much of the fire was on the target.
    private float64 Total() const
    {
        if (TFPracticeScore::IsAgainstTime(Mode))
            return 100.0 * FMath::Max(0.0, TFPracticeScore::AirSeconds - Time);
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

    private int32 DownsOf(int32 Index) const
    {
        TArray<FString> Cells;
        TFPracticeTrainer::State().Downs.ParseIntoArray(Cells, ";", true);
        return Index < Cells.Num() ? String::Conv_StringToInt(Cells[Index]) : 0;
    }

    // It was just shot down: it waits out of sight, or is still where it was only because the server
    // has not moved it yet.
    private bool IsGone(int32 Index) const
    {
        return Index < Gone.Num() && (Clock < GoneFrom[Index] || (Clock < GoneUntil[Index] && DownsOf(Index) == Gone[Index]));
    }

    // The bot that was hit for this long is shot down once it has had enough.
    private void Wear(int32 Index, float64 Seconds)
    {
        float64 Life = TFPracticeFlock::LifeOf(Mode, Shot);
        if (Life <= 0.0 || Index < 0 || Index >= Worn.Num())
            return;
        Worn[Index] += Seconds;
        ATFPracticeLink Link = TFPracticeTrainer::State().Link.Get();
        if (Worn[Index] < Life || Link == nullptr)
            return;
        while (Gone.Num() < TFPracticeFlock::Count)
        {
            Gone.Add(-1);
            GoneUntil.Add(0.0);
            GoneFrom.Add(0.0);
        }
        Worn[Index] = 0.0;
        Gone[Index] = DownsOf(Index);
        GoneFrom[Index] = Clock + TFPracticeFlock::WaitOf(Mode);
        GoneUntil[Index] = GoneFrom[Index] + 1.0;
        Shot++;
        Link.ServerDown(Index, Gone[Index]);
        TFPracticeKit::Hovered();
    }

    // 0 = beside the target, 1 = on it, 2 = on the head. Which: the bot, if there are several.
    private int32 Aim(APlayerController Local, int32&out Which) const
    {
        Which = 0;
        FVector Eyes = Local.PlayerCameraManager.GetCameraLocation();
        FVector Look = Local.PlayerCameraManager.GetCameraRotation().GetForwardVector();
        float64 Turn = Local.PlayerCameraManager.GetFOVAngle();
        ADiscoveryCharacter Shooter = Cast<ADiscoveryCharacter>(Body.Get());
        bool bSight = Shooter != nullptr && Shooter.ZoomingComponent != nullptr && Shooter.ZoomingComponent.GetZoomingState().Alpha > 0.5;
        int32 Best = 0;
        for (int32 Index = 0; Index < TFPracticeFlock::Count; Index++)
        {
            TArray<TWeakObjectPtr<APawn>>& Others = TFPracticeTrainer::State().Others;
            if (Index > 0 && (Mode != TFPracticeTracks::Switch || Index > Others.Num()))
                break;
            ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(Index == 0 ? TFPracticeTrainer::State().Dummy.Get() : Others[Index - 1].Get());
            // Through a sight the player sees the dot a little above the middle, so that counts too.
            for (int32 Try = 0; Try < (bSight ? 2 : 1); Try++)
            {
                int32 On = IsGone(Index) ? 0 : AimAt(Bot, Eyes, Look, Try == 0 ? 0.0 : Turn);
                if (On <= Best)
                    continue;
                Best = On;
                Which = Index;
            }
        }
        return Best;
    }

    private int32 AimAt(ADiscoveryCharacter Bot, const FVector&in Eyes, const FVector&in Look, float64 Turn) const
    {
        if (Bot == nullptr || Bot.Mesh == nullptr || Bot.CapsuleComponent == nullptr)
            return 0;
        // Where the player sees it: the body is drawn a little behind the capsule so that it moves smoothly.
        FVector Middle = Bot.Mesh.GetWorldLocation() - Bot.GetBaseTranslationOffset();
        float64 Down = Turn <= 0.0 ? 0.0 : TFPracticeTrainer::SightAboveAt(Middle.Distance(Eyes), Turn);
        // The bone is at the bottom of the head.
        FVector Head = Bot.Mesh.GetSocketLocation(n"Head") + FVector(0.0, 0.0, 8.0 - Down);
        if (TFPracticeScore::OffLine(Eyes, Look, Head) <= TFPracticeScore::HeadRadius(Mode))
            return 2;
        float64 Radius = TFPracticeScore::IsWide(Mode) ? TFPracticeScore::BodyRadius : float64(Bot.CapsuleComponent.GetScaledCapsuleRadius());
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
        // With a hand on each for more than a moment, it belongs to neither of the two lists.
        if (FMath::Min(WithMouse, WithPad) > 1.0)
            Input = TFPracticeScore::Both;
        else
            Input = WithPad > WithMouse ? TFPracticeScore::Pad : TFPracticeScore::Mouse;
        bNewBest = Counts() && TFPracticeScore::Keep(Mode, bRecoil, Gun, Input, FMath::RoundToInt(Total()));
        TFPracticeKit::Pressed();
        SendRun();
        FString Line = "[TFPractice] " + TFPracticeTracks::NameOf(Mode) + ": ";
        Line.Append(FMath::RoundToInt(Total()));
        Line += " points at ";
        Line.Append(FMath::RoundToInt(100.0 * TFPracticeSets::PaceOf(Pace)));
        Line += "% speed, seconds with fire held ";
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
        ATFPracticeLink Link = TFPracticeTrainer::State().Link.Get();
        if (Link == nullptr || Link.bGuest)
            return false;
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
        bSent = Counts() && IsOnline() && Link != nullptr && FMath::RoundToInt(Total()) > 0;
        if (!bSent)
            return;
        SentAfter = TFPracticeBoardView::State().Count;
        Link.ServerRun(Mode, bRecoil, Gun, Input, FMath::RoundToInt(Total()), Hundredths(Fire), Hundredths(OnTarget), Hundredths(OnHead));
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
        return "Leaderboard: place " + Panel.Number(Now.Place) + " of " + Panel.Number(Now.Total) + (Input == TFPracticeScore::Both ? ", all inputs" : "");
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
        bool bUp = TFPracticeScore::IsAgainstTime(Mode);
        int32 Tenths = bUp ? FMath::FloorToInt(Time * 10.0) : FMath::CeilToInt(FMath::Max(0.0, TFPracticeScore::RunSeconds - Time) * 10.0);
        FString Left = Panel.Number(Tenths / 10) + "." + Panel.Number(Tenths % 10) + " s";
        int32 Now = FMath::RoundToInt(Total());
        // While it runs, the last digit would only flicker.
        if (bUp && Stage != 2)
            Now = (Now + 9) / 10 * 10;
        int32 Best = Mode == 0 ? -1 : TFPracticeScore::BestOf(Mode, bRecoil, Gun, Input);
        FString Hint = Stage == 0 ? "Hold fire to start." : (Stage == 1 ? "F5 starts over." : (bNewBest ? "New best! Hold fire to go again." : "Hold fire to go again."));
        FString Speed = Panel.Number(FMath::RoundToInt(100.0 * TFPracticeSets::PaceOf(Pace)), "%");
        if (Stage == 2 && !Counts())
            Hint = "Not saved. Hold fire to go again.";
        FString All = Panel.Number(Mode) + Speed + Left + Panel.Number(Now) + "|" + Panel.Number(Best) + "|" + Percent(OnTarget, Fire) + Percent(OnHead, OnTarget) + Panel.Number(Shot) + Hint + OnlineText();
        if (All == Shown)
            return;
        Shown = All;
        Panel.ShowPart("TrackSize", Mode != 0);
        if (Mode == 0)
            return;
        Panel.Put("TrackTitle", TFPracticeTracks::NameOf(Mode));
        Panel.Put("TrackPoints", TFPracticeScore::PointsText(Mode, Now), bNewBest ? "Y100" : "W100");
        Panel.Put("TrackName0", bUp ? "Time" : "Time left");
        Panel.Put("TrackValue0", Left);
        Panel.Put("TrackValue1", Percent(OnTarget, Fire));
        Panel.ShowPart("Track2", bUp || TFPracticeScore::HeadFactor(Mode) > 1.0);
        Panel.Put("TrackName2", bUp ? "Bots down" : "Of that on the head");
        Panel.Put("TrackValue2", bUp ? Panel.Number(Shot) + " of " + Panel.Number(TFPracticeFlock::AirBots) : Percent(OnHead, OnTarget));
        Panel.Put("TrackName3", !Counts() ? "Speed, not saved" : (bRecoil ? "Best with recoil" : "Best"));
        Panel.Put("TrackValue3", Counts() ? TFPracticeScore::PointsText(Mode, Best) : Speed);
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
        int32 Held = TFPracticeScore::GunNow();
        int32 Chosen = TFPracticeScore::PaceNow();
        int32 Device = TFPracticeScore::InputNow(Local);
        // Another place, another gun or another choice: a run cannot go on.
        if (Now != Mode || Pawn != Body.Get() || bKick != bRecoil || Held != Gun || Chosen != Pace)
        {
            Pace = Chosen;
            Gun = Held;
            Input = Device;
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
            // While a result is shown, it stays the one it was made with.
            if (Stage == 0)
                Input = Device;
            Clock += Seconds;
            int32 Which = 0;
            int32 On = Aim(Local, Which);
            if (Mode == TFPracticeTracks::Under)
                WatchFlight(Pawn, Seconds);
            Run(IsFiring(Local, Pawn), On, Which, Device == TFPracticeScore::Pad, Seconds);
        }
        Draw(Local);
    }

    private void Run(bool bFiring, int32 On, int32 Which, bool bPad, float64 Seconds)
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
        float64 Limit = TFPracticeScore::IsAgainstTime(Mode) ? TFPracticeScore::AirSeconds : TFPracticeScore::RunSeconds;
        // The last piece only counts as far as the time goes.
        float64 Piece = FMath::Min(Seconds, Limit - Time);
        Time += Seconds;
        if (bFiring)
        {
            Fire += Piece;
            if (bPad)
                WithPad += Piece;
            else
                WithMouse += Piece;
            if (On > 0)
            {
                OnTarget += Piece;
                float64 Weight = On == 2 ? TFPracticeScore::HeadFactor(Mode) : 1.0;
                Points += Piece * TFPracticeScore::PerSecond * Weight;
                Wear(Which, Piece * Weight);
            }
            if (On == 2)
                OnHead += Piece;
        }
        if (Time >= Limit || (TFPracticeScore::IsAgainstTime(Mode) && Shot >= TFPracticeFlock::AirBots))
            Finish();
    }
}
