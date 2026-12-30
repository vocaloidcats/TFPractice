// The recoil trainer: works out a gun's recoil pattern from the game's own numbers and shows on
// the screen how to pull against it, with the player's own mouse movement on top. Only on the
// player's own PC. Layout: Assets/WBP_Recoil, made by make_practice.py.

// Filled by the hook on every shot, read by the subsystem below.
class UTFPracticeTrainerState : UObject
{
    // The direction of the crosshair, one per shot.
    TArray<FVector> Aims;
    // Where the mouse was at each shot, in the units of Mouse.
    TArray<FVector2D> Pulls;
    // The direction of the red dot at each shot, in the units of Bearing.
    TArray<FVector2D> Bearings;
    // Everything the player's mouse has turned the view so far, right and up in degrees. The
    // recoil is not in it.
    FVector2D Mouse;
    // Where the target is: the red dot, or the head of the bot.
    FVector Target = FVector(TFPracticeCore::TargetX, 0.0, TFPracticeCore::TargetZ);
    TWeakObjectPtr<APawn> Dummy;
    // The extra bots of ControlSwitch, and how often each bot was shot down, see ATFPracticeLink.
    TArray<TWeakObjectPtr<APawn>> Others;
    FString Downs;
    // Where the red dot is from the player's eyes, right and up in degrees. Changes while strafing.
    FVector2D Bearing;
    // How far away it is, in cm.
    float64 Away = 3000.0;

    // For the panel on the right.
    FString GunName;
    int32 Shots = 0;
    int32 Length = 0;
    int32 Control = -1;
    int32 Best = -1;
    int32 Bursts = 0;
    // Average distance from the first bullet, in cm on the wall.
    int32 Miss = -1;
    float64 LastSound = -1.0;
    // How far the dot of the sight is above the bullets on the wall, in cm. 0 = not aiming.
    float64 SightAbove = 0.0;
    // The choices in the menu, and what the server says.
    TArray<int32> Settings;
    int32 Mode = 0;
    TWeakObjectPtr<ATFPracticeLink> Link;
    // The other player, their Mode, and the settings that count for the bots and for reloading if it is not
    // this player's own, see ATFPracticeLink.
    FString Partner;
    int32 PartnerMode = 0;
    TArray<int32> Shared;
    // How far the fight is, see TFPracticeDuel.as.
    int32 Duel = 0;
}

namespace TFPracticeTrainer
{
    UTFPracticeTrainerState State()
    {
        return Cast<UTFPracticeTrainerState>(UTFPracticeTrainerState.GetDefaultObject());
    }

    // The settings that count for the bots and for reloading.
    TArray<int32> Rules()
    {
        return State().Shared.Num() >= TFPracticeSets::Count ? State().Shared : State().Settings;
    }

    // Aiming at a bot's head instead of the red dot. While the other player is in a scenario, the bot is there.
    bool UsesBot()
    {
        UTFPracticeTrainerState Now = State();
        return !TFPracticeTracks::IsTrack(Now.PartnerMode) && Now.Settings.Num() >= TFPracticeSets::Count && Now.Settings[TFPracticeSets::Target] == 1;
    }

    void AddShot(const FBallisticOriginAndDirections&in Shot)
    {
        UTFPracticeTrainerState Now = State();
        if (Now.Mode != 2 || Shot.Directions.Num() == 0 || Now.Aims.Num() > 200)
            return;
        Now.Aims.Add(Shot.AimDirection.IsNearlyZero() ? Shot.Directions[0] : Shot.AimDirection);
        Now.Pulls.Add(Now.Mouse);
        Now.Bearings.Add(Now.Bearing);
    }

    // Bullets go to the middle of the screen, but the game draws the dot of a sight a little above
    // it: 3 pixels of 1440 with an AKM, about 10 cm at 30 m. Turn: the width of the view in
    // degrees, for a 16:9 screen. Scopes narrow it, so there it is less on the wall.
    float64 SightAboveAt(float64 Away, float64 Turn)
    {
        return Away * FMath::Tan(FMath::DegreesToRadians(Turn * 0.5)) * 2.0 * 3.0 / 2560.0;
    }

    // Whether a bullet counts as on the red dot. Off: from the middle of the dot to where the
    // bullet hit. Through a sight it may be too low by as much as the sight shows too high, or
    // the lower half of the red dot would never count.
    bool OnDot(const FVector&in Off, float64 Radius, float64 Above)
    {
        float64 Up = Off.Z + FMath::Clamp(-Off.Z, 0.0, Above);
        return FMath::Abs(Off.X) <= 20.0 && FVector2D(Off.Y, Up).Size() <= Radius;
    }

    // A bullet of the player's hit something. On the red dot it sounds like a headshot.
    void Landed(const FVector&in Spot)
    {
        UTFPracticeTrainerState Now = State();
        float64 Time = Gameplay::GetTimeSeconds();
        if (Now.Mode != 2 || Now.Settings.Num() < TFPracticeSets::Count || FMath::Abs(Time - Now.LastSound) < 0.01)
            return;
        // The bot makes the game's own sounds.
        if (UsesBot())
            return;
        FVector Off = Spot - FVector(TFPracticeCore::TargetX, 0.0, TFPracticeCore::TargetZ);
        if (!OnDot(Off, TFPracticeCore::TargetRadius(Now.Away), Now.SightAbove))
            return;
        Now.LastSound = Time;
        PlayHit();
    }

    // The sound of a headshot.
    void PlayHit()
    {
        FHitFeedbackQuery Query;
        Query.TargetActorTag = GameplayTags::HitFeedback_Player;
        Query.DamageSeverity = EDamageSeverity::Critical;
        TOptional<FHitFeedbackFX> Found = HitFeedbackUtils::GetHitFeedbackForQuery(Query);
        if (!Found.IsSet() || Found.GetValue().SoundCue == nullptr)
            return;
        EmbarkFXDirector::CueUISound(Found.GetValue().SoundCue, 1.0f, 0.0f, false);
    }

    // Once per frame, right after the game has added its recoil to the view.
    //@HookPostfix(UAimComponent::UpdateRecoil)
    void AfterRecoil(UAimComponent __instance, UDiscoveryLookMoveInputComponent ___LookMoveInputComponent)
    {
        if (__instance == nullptr || ___LookMoveInputComponent == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        APawn Shooter = Cast<APawn>(__instance.GetOwner());
        if (Shooter == nullptr || !Shooter.IsLocallyControlled())
            return;
        const FLookMoveInput& Moved = ___LookMoveInputComponent.GetInputThisFrame();
        UTFPracticeTrainerState Now = State();
        Now.Mouse += FVector2D(Moved.Yaw, Moved.Pitch);
        FVector Eyes;
        FRotator Look;
        Shooter.GetActorEyesViewPoint(Eyes, Look);
        FVector Way = Now.Target - Eyes;
        Now.Away = FMath::Max(100.0, Way.X);
        if (Way.X > 100.0)
            Now.Bearing = AnglesOf(Way);
    }

    // Right and up, in degrees.
    FVector2D AnglesOf(const FVector&in Way)
    {
        FRotator Turn = Way.Rotation();
        return FVector2D(Turn.Yaw, Turn.Pitch);
    }

    // The time from each shot to the next one when firing as fast as the gun can. Guns like the
    // FAMAS fire a few shots quickly, then wait longer.
    TArray<float64> PausesOf(UItemPropertiesDataAsset Properties, float64 Period, int32 Shots)
    {
        int32 Size = 1;
        float64 Quick = Period;
        UWeaponPendulumPropertiesDataAsset Weapon = Cast<UWeaponPendulumPropertiesDataAsset>(Properties);
        UWeaponBurstFireBehavior Burst = Weapon == nullptr ? nullptr : Cast<UWeaponBurstFireBehavior>(Weapon.FiringBehavior);
        if (Burst != nullptr && Burst.BurstFireRate > 0.0)
        {
            Size = FMath::Max(1, int32(Burst.BurstSize));
            Quick = Burst.GetBurstFirePeriod();
        }
        TArray<float64> Pauses;
        for (int32 Shot = 0; Shot < Shots; Shot++)
            Pauses.Add((Shot + 1) % Size == 0 ? Period : Quick);
        return Pauses;
    }

    // Where the view has moved to before each shot if nobody touches the mouse, right and up in
    // degrees. Follows what the game does (Camera/RecoilManager.as) in its steps of 0.01 s: each
    // shot adds the next piece of the curves, and after 0.1 s without one the view comes back.
    // Pauses: the time after each shot, see PausesOf.
    TArray<FVector2D> Simulate(const FRecoilProfile&in Profile, const TArray<float64>&in Pauses, float64 Gain, int32 Shots)
    {
        TArray<FVector2D> Path;
        float64 PitchFrom = 0.0;
        float64 PitchTo = 0.0;
        float64 YawFrom = 0.0;
        float64 YawTo = 0.0;
        Profile.RecoilCurvePitch.GetTimeRange(PitchFrom, PitchTo);
        Profile.RecoilCurveYaw.GetTimeRange(YawFrom, YawTo);
        float64 Parts = float64(FMath::Max(1, Profile.SampleCount));
        float64 PitchStep = (PitchTo - PitchFrom) / Parts;
        float64 YawStep = (YawTo - YawFrom) / Parts;
        float64 PitchAt = PitchFrom;
        float64 YawAt = YawFrom;
        FVector2D Wanted(0.0, 0.0);
        FVector2D Seen(0.0, 0.0);
        for (int32 Shot = 0; Shot < Shots; Shot++)
        {
            int32 Steps = FMath::Clamp(FMath::RoundToInt(Pauses[Shot] / 0.01), 1, 200);
            Path.Add(Seen);
            if (PitchAt <= PitchTo && YawAt <= YawTo)
            {
                Wanted.Y += Gain * float64(Profile.RecoilCurvePitch.GetFloatValue(float32(PitchAt + PitchStep), 0.0f) - Profile.RecoilCurvePitch.GetFloatValue(float32(PitchAt), 0.0f));
                Wanted.X -= Gain * float64(Profile.RecoilCurveYaw.GetFloatValue(float32(YawAt + YawStep), 0.0f) - Profile.RecoilCurveYaw.GetFloatValue(float32(YawAt), 0.0f));
            }
            PitchAt += PitchStep;
            YawAt += YawStep;
            FVector2D Kick = (Wanted - Seen) * Profile.LerpSpeed;
            for (int32 Step = 1; Step <= Steps; Step++)
            {
                float64 Since = float64(Step) * 0.01;
                if (Since > 0.1 + 0.0001)
                {
                    Wanted = Wanted * RecoilManager::CalculateDecay(Since, 0.0, 0.1, Profile.RecoverySpeed);
                    float64 Back = RecoilManager::CalculateDecay(Since, 0.0, Profile.RecoilCurveRecoveryDelay, Profile.RecoverySpeed);
                    PitchAt *= Back;
                    YawAt *= Back;
                }
                Seen = Seen + (Wanted - Seen) * Profile.LerpSpeed + Kick;
                Kick = FVector2D(0.0, 0.0);
            }
        }
        return Path;
    }

    // How the mouse has to move to hold the crosshair still, right and up in degrees, one entry
    // per shot. Not simply the pattern upside down: when the mouse moves sideways against the
    // recoil, the game takes that much of the recoil back as well (FRecoilManager), so about half
    // the way is enough. Plays the spray with somebody who always pulls back to the target.
    // Turns: how fast the target moves to the right in their view after each shot, in degrees per
    // second, because they strafe. Following it is a movement of the mouse as well, so it takes
    // back the recoil to the other side, which is what players call recoil smoothing. What comes
    // out is only the way of the mouse on top of following the target.
    TArray<FVector2D> SimulatePull(const FRecoilProfile&in Profile, const TArray<float64>&in Pauses, float64 Gain, int32 Shots, const TArray<float64>&in Turns)
    {
        TArray<FVector2D> Pull;
        float64 PitchFrom = 0.0;
        float64 PitchTo = 0.0;
        float64 YawFrom = 0.0;
        float64 YawTo = 0.0;
        Profile.RecoilCurvePitch.GetTimeRange(PitchFrom, PitchTo);
        Profile.RecoilCurveYaw.GetTimeRange(YawFrom, YawTo);
        float64 Parts = float64(FMath::Max(1, Profile.SampleCount));
        float64 PitchStep = (PitchTo - PitchFrom) / Parts;
        float64 YawStep = (YawTo - YawFrom) / Parts;
        float64 PitchAt = PitchFrom;
        float64 YawAt = YawFrom;
        FVector2D Wanted(0.0, 0.0);
        FVector2D Seen(0.0, 0.0);
        FVector2D View(0.0, 0.0);
        FVector2D Mouse(0.0, 0.0);
        FVector2D Target(0.0, 0.0);
        for (int32 Shot = 0; Shot < Shots; Shot++)
        {
            Pull.Add(Mouse - Target);
            if (PitchAt <= PitchTo && YawAt <= YawTo)
            {
                Wanted.Y += Gain * float64(Profile.RecoilCurvePitch.GetFloatValue(float32(PitchAt + PitchStep), 0.0f) - Profile.RecoilCurvePitch.GetFloatValue(float32(PitchAt), 0.0f));
                Wanted.X -= Gain * float64(Profile.RecoilCurveYaw.GetFloatValue(float32(YawAt + YawStep), 0.0f) - Profile.RecoilCurveYaw.GetFloatValue(float32(YawAt), 0.0f));
            }
            PitchAt += PitchStep;
            YawAt += YawStep;
            FVector2D Kick = (Wanted - Seen) * Profile.LerpSpeed;
            int32 Steps = FMath::Clamp(FMath::RoundToInt(Pauses[Shot] / 0.01), 1, 200);
            for (int32 Step = 1; Step <= Steps; Step++)
            {
                float64 Since = float64(Step) * 0.01;
                if (Since > 0.1 + 0.0001)
                {
                    Wanted = Wanted * RecoilManager::CalculateDecay(Since, 0.0, 0.1, Profile.RecoverySpeed);
                    float64 Back = RecoilManager::CalculateDecay(Since, 0.0, Profile.RecoilCurveRecoveryDelay, Profile.RecoverySpeed);
                    PitchAt *= Back;
                    YawAt *= Back;
                }
                FVector2D Follow(Shot < Turns.Num() ? Turns[Shot] * 0.01 : 0.0, 0.0);
                FVector2D Hand = Follow + (View - Target) * -0.5;
                Target = Target + Follow;
                if (Hand.Y < 0.0 && (Wanted.Y > 0.0 || Seen.Y > 0.0))
                {
                    Wanted.Y = FMath::Max(0.0, Wanted.Y + Hand.Y);
                    Seen.Y = FMath::Max(0.0, Seen.Y + Hand.Y);
                }
                if (Wanted.X * Hand.X < 0.0)
                    Wanted.X += FMath::Sign(Hand.X) * FMath::Min(FMath::Abs(Hand.X), FMath::Abs(Wanted.X));
                FVector2D Added = (Wanted - Seen) * Profile.LerpSpeed + Kick;
                Kick = FVector2D(0.0, 0.0);
                Seen = Seen + Added;
                View = View + Added + Hand;
                Mouse = Mouse + Hand;
            }
        }
        return Pull;
    }
}

class UTFPracticeTrainerSubsystem : UScriptWorldSubsystem
{
    // What to aim at, on the wall.
    private AStaticMeshActor Mark;
    private UTFPracticeWidget Panel;
    private FString NumbersShown;
    // Size of the drawing on the panel, and where the first shot is.
    private const float64 Wide = 300.0;
    private const float64 High = 360.0;
    private const float64 Top = 22.0;
    private const int32 MostShots = 80;

    private TWeakObjectPtr<AItem> Gun;
    private float64 Gain = 0.0;
    private float64 Period = 0.1;
    private TArray<float64> Pauses;
    private float64 EyeX = 0.0;
    private const float64 WallX = TFPracticeCore::TargetX;
    // Where the recoil takes the view, and the way the mouse has to go against it.
    private TArray<FVector2D> Path;
    private TArray<FVector2D> Pull;
    // The same while standing still.
    private TArray<FVector2D> Still;
    private bool bDrawn = false;
    private bool bShown = false;
    private float64 Scale = 20.0;

    // The burst in progress, or the last one.
    private TArray<FVector2D> Aims;
    // The direction of the red dot at each of its shots.
    private TArray<FVector2D> Marks;
    // Where the mouse was at the first shot, and how many of the player's own dots are shown.
    private FVector2D PullFrom;
    private int32 Yours = 0;
    // 1 = as big as in the layout. Smaller if there are many shots, or they would look like a line.
    private float64 DotSize = 1.0;
    private float64 LastShot = -10.0;
    private bool bBurst = false;
    // How fast the red dot moves to the right in the player's view, in degrees per second.
    private float64 Turn = 0.0;
    private float64 LastBearing = 0.0;
    // The same for the pattern that is drawn, after each shot.
    private TArray<float64> Turns;
    private float64 NextPull = 0.0;
    private FString BestGun;
    private int32 BestKind = -1;

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    bool ShouldCreateSubsystem(UObject SubsystemOuter) const
    {
        UWorld World = Cast<UWorld>(SubsystemOuter);
        return World != nullptr && World.IsGameWorld() && World.GetNetMode() != ENetMode::NM_DedicatedServer;
    }

    // ---- Panel ----

    // Pixels on the panel for a movement of the mouse, right and up in degrees.
    private FVector2D OnPanel(const FVector2D&in Turn) const
    {
        return FVector2D(FMath::Clamp(Wide * 0.5 + Turn.X * Scale, 0.0, Wide), FMath::Clamp(Top - Turn.Y * Scale, 0.0, High));
    }

    private void Show(const FString&in Name, bool bShow)
    {
        Panel.ShowPart(Name, bShow);
    }

    private void PutDot(const FString&in Name, const FVector2D&in Spot, float64 Size = 1.0)
    {
        UWidget Dot = Panel.FindWidget(FName(Name));
        if (Dot == nullptr)
            return;
        Dot.SetRenderTranslation(Spot);
        Dot.SetRenderScale(FVector2D(Size, Size));
        Show(Name, true);
    }

    private bool OpenPanel(APlayerController Local)
    {
        if (!System::IsValid(Panel))
        {
            UClass Found = FSoftClassPath("/TFPractice/WBP_Recoil.WBP_Recoil_C").TryLoadClass();
            Panel = Found == nullptr ? nullptr : Cast<UTFPracticeWidget>(WidgetBlueprint::CreateWidget(Found, Local));
            if (Panel == nullptr)
                return false;
            Panel.Dress("WBP_Recoil");
            Panel.AddToViewport(79);
            NumbersShown = "";
            for (int32 Index = 0; Index < MostShots; Index++)
                Show("Live" + Panel.Number(Index), false);
            Yours = 0;
            bDrawn = false;
        }
        if (!bShown)
            Show("RecoilSize", true);
        bShown = true;
        return true;
    }

    // Everything on the panel besides the drawing.
    private void ShowNumbers()
    {
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        FString Weapon = TFPracticeGuns::NameOf(Now.Settings[TFPracticeSets::Gun]).ToUpper();
        FString Far = Panel.Number(FMath::RoundToInt(Now.Away / 100.0), " m");
        // As good as never before, once the spray is over.
        bool bRecord = !bBurst && Now.Bursts > 0 && Now.Control >= 0 && Now.Control >= Now.Best;
        FString Hint = TFPracticeTrainer::UsesBot() ? "Hold fire on the bot's head." : "Hold fire on the red dot.";
        if (Now.Bursts > 0)
            Hint = Panel.Number(Now.Bursts) + (Now.Bursts == 1 ? " spray" : " sprays");
        FString Bullets = Panel.Number(Now.Shots) + " / " + Panel.Number(Now.Length) + " shots";
        FString Shown = Weapon + Far + Hint + Bullets + " " + Panel.Number(Now.Control) + " " + Panel.Number(Now.Best) + " " + Panel.Number(Now.Miss) + (bRecord ? " record" : "");
        if (Shown == NumbersShown)
            return;
        NumbersShown = Shown;
        Panel.Put("RecoilGun", Weapon);
        Panel.Put("RecoilWall", Far);
        Panel.Put("ScoreValue0", Panel.Number(Now.Control, "%"), bRecord ? "Y100" : "W100");
        Panel.Put("ScoreValue1", Panel.Number(Now.Best, "%"));
        // From 1 m on in metres, or it does not fit in its box.
        int32 Tenths = FMath::RoundToInt(float64(Now.Miss) / 10.0);
        Panel.Put("ScoreValue2", Now.Miss < 100 ? Panel.Number(Now.Miss, " CM") : Panel.Number(Tenths / 10) + "." + Panel.Number(Tenths % 10, " M"));
        Panel.Put("RecoilHint", Hint);
        Panel.Put("RecoilShots", Bullets);
    }

    // The way the mouse has to go against the recoil pattern.
    private void DrawPattern()
    {
        bDrawn = true;
        // The size follows the pattern of standing still, so that strafing does not zoom the drawing.
        float64 Down = 1.0;
        float64 Side = 0.5;
        float64 Length = 0.0;
        for (int32 Shot = 0; Shot < Still.Num(); Shot++)
        {
            Down = FMath::Max(Down, -Still[Shot].Y);
            Side = FMath::Max(Side, FMath::Abs(Still[Shot].X));
            if (Shot > 0)
                Length += (Still[Shot] - Still[Shot - 1]).Size();
        }
        // Some room at the end, for pulling too far.
        Scale = FMath::Min(45.0, FMath::Min((High - Top) * 0.88 / Down, Wide * 0.4 / Side));
        // The yellow dots are 7 pixels wide. Leave a gap of a third.
        DotSize = Still.Num() < 2 ? 1.0 : FMath::Clamp(Length * Scale / float64(Still.Num() - 1) * 0.67 / 7.0, 0.45, 1.0);
        Show("LegendPull", TFPracticeTrainer::State().Settings[TFPracticeSets::Pattern] == 1);
        Show("LegendPace", TFPracticeTrainer::State().Settings[TFPracticeSets::Guide] > 0);
        DrawPull();
        if (Aims.Num() == 0)
            ClearYours();
    }

    private void DrawPull()
    {
        bool bPattern = TFPracticeTrainer::State().Settings[TFPracticeSets::Pattern] == 1;
        for (int32 Shot = 0; Shot < MostShots; Shot++)
        {
            FString Row = Panel.Number(Shot);
            if (bPattern && Shot < Pull.Num())
                PutDot("Shot" + Row, OnPanel(Pull[Shot]), DotSize);
            else
                Show("Shot" + Row, false);
        }
    }

    // How fast the red dot moves in the view, because the player strafes.
    private void MeasureTurn(float64 DeltaTime)
    {
        float64 Bearing = TFPracticeTrainer::State().Bearing.X;
        float64 Fresh = DeltaTime <= 0.0 ? 0.0 : FMath::Clamp((Bearing - LastBearing) / DeltaTime, -200.0, 200.0);
        LastBearing = Bearing;
        // Evens out what changes from frame to frame.
        Turn += (Fresh - Turn) * FMath::Clamp(DeltaTime / 0.08, 0.0, 1.0);
    }

    // Strafing changes the pattern: works it out again when that makes a difference.
    private void FollowTurn(const FRecoilProfile&in Profile, float64 Time)
    {
        // The last spray stays as it was.
        if ((!bBurst && Aims.Num() > 0) || (Time < NextPull && NextPull - Time < 1.0))
            return;
        NextPull = Time + 0.06;
        float64 Steady = FMath::Abs(Turn) < 0.4 ? 0.0 : Turn;
        TArray<float64> Fresh;
        bool bChanged = Turns.Num() != Path.Num();
        for (int32 Shot = 0; Shot < Path.Num(); Shot++)
        {
            float64 Speed = Steady;
            // What has been fired keeps the speed it was fired at.
            if (Shot + 1 < Marks.Num())
                Speed = FMath::Clamp((Marks[Shot + 1].X - Marks[Shot].X) / Pauses[Shot], -200.0, 200.0);
            Fresh.Add(Speed);
            if (!bChanged && FMath::Abs(Speed - Turns[Shot]) > 0.4)
                bChanged = true;
        }
        if (!bChanged)
            return;
        Turns = Fresh;
        Pull = TFPracticeTrainer::SimulatePull(Profile, Pauses, Gain, Path.Num(), Turns);
        DrawPull();
    }

    // The player's own dots.
    private void ClearYours()
    {
        for (int32 Index = 0; Index < Yours; Index++)
            Show("Live" + Panel.Number(Index), false);
        Yours = 0;
        PutDot("LiveDot", OnPanel(FVector2D(0.0, 0.0)));
    }

    // One dot for each shot, where the mouse was then.
    private void AddYours(const FVector2D&in Turn)
    {
        if (Yours >= MostShots)
            return;
        PutDot("Live" + Panel.Number(Yours), OnPanel(Turn), DotSize);
        Yours++;
    }

    // The bigger dot follows the player's mouse, every frame.
    private void DrawLive(float64 Time)
    {
        // What the mouse does after the last shot is not part of the spray.
        if (!bBurst || Time - LastShot > FMath::Max(0.12, Period) + 0.03)
            return;
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        PutDot("LiveDot", OnPanel(Now.Mouse - PullFrom - (Now.Bearing - Marks[0])));
    }

    // Where the bot's head is. It moves a little while the bot breathes or gets hit, and that must
    // not look like strafing, so follow it slowly.
    private void FindTarget(float64 DeltaTime)
    {
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        FVector Spot(WallX, 0.0, TFPracticeCore::TargetZ);
        if (TFPracticeTrainer::UsesBot())
        {
            Spot.X = TFPracticeTarget::Spot().X;
            ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(Now.Dummy.Get());
            if (Bot != nullptr && Bot.Mesh != nullptr)
                // The bone is at the bottom of the head.
                Spot = Bot.Mesh.GetSocketLocation(n"Head") + FVector(0.0, 0.0, 8.0);
        }
        FVector Off = Spot - Now.Target;
        Now.Target = Off.Size() > 30.0 ? Spot : Now.Target + Off * FMath::Clamp(DeltaTime / 0.5, 0.0, 1.0);
    }

    // The red dot on the wall is the only thing in the world itself.
    private void PutMark()
    {
        if (!System::IsValid(Mark))
        {
            Mark = SpawnActor(AStaticMeshActor, FVector(WallX - 1.0, 0.0, TFPracticeCore::TargetZ), FRotator(90.0, 0.0, 0.0));
            if (Mark == nullptr)
                return;
            Mark.StaticMeshComponent.SetMobility(EComponentMobility::Movable);
            Mark.StaticMeshComponent.SetStaticMesh(Cast<UStaticMesh>(FSoftObjectPath("/TFPractice/Meshes/SM_DotRed.SM_DotRed").TryLoad()));
            Mark.StaticMeshComponent.SetCollisionEnabled(ECollisionEnabled::NoCollision);
            Mark.StaticMeshComponent.SetCastShadow(false);
        }
        Mark.SetActorHiddenInGame(TFPracticeTrainer::UsesBot());
        Mark.SetActorLocation(FVector(WallX - 1.0, 0.0, TFPracticeCore::TargetZ));
        // The mesh is 1 m across.
        float64 Across = TFPracticeCore::TargetRadius(TFPracticeTrainer::State().Away) * 0.02;
        Mark.SetActorScale3D(FVector(Across, Across, 1.0));
    }

    private void Score()
    {
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        Now.Shots = Aims.Num();
        float64 Off = 0.0;
        float64 Untouched = 0.0;
        int32 Counted = 0;
        for (int32 Shot = 1; Shot < Aims.Num() && Shot < Path.Num(); Shot++)
        {
            Off += (Aims[Shot] - Aims[0] - (Marks[Shot] - Marks[0])).Size();
            Untouched += Path[Shot].Size();
            Counted++;
        }
        if (Counted == 0 || Untouched < 0.01)
        {
            Now.Control = -1;
            Now.Miss = -1;
            return;
        }
        Now.Control = FMath::RoundToInt(FMath::Clamp(1.0 - Off / Untouched, 0.0, 1.0) * 100.0);
        Now.Miss = FMath::RoundToInt(FMath::DegreesToRadians(Off / float64(Counted)) * FMath::Max(0.0, Now.Target.X - EyeX));
    }

    private void EndBurst()
    {
        bBurst = false;
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        // A few single shots say nothing about control.
        if (Aims.Num() < FMath::Max(5, Path.Num() / 3) || Now.Control < 0)
            return;
        Now.Bursts++;
        Now.Best = FMath::Max(Now.Best, Now.Control);
    }

    private void TakeShots(float64 Time, float64 Pause)
    {
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        if (bBurst && Time - LastShot > Pause)
            EndBurst();
        if (Now.Aims.Num() == 0)
            return;
        for (int32 Shot = 0; Shot < Now.Aims.Num(); Shot++)
        {
            // After a magazine's worth of shots the pattern starts over.
            if (bBurst && Aims.Num() >= Path.Num())
                EndBurst();
            if (!bBurst)
            {
                bBurst = true;
                Aims.Empty();
                Marks.Empty();
                PullFrom = Now.Pulls[Shot];
                ClearYours();
            }
            Aims.Add(TFPracticeTrainer::AnglesOf(Now.Aims[Shot]));
            Marks.Add(Now.Bearings[Shot]);
            AddYours(Now.Pulls[Shot] - PullFrom - (Marks[Marks.Num() - 1] - Marks[0]));
            Score();
        }
        LastShot = Time;
        Now.Aims.Empty();
        Now.Pulls.Empty();
        Now.Bearings.Empty();
    }

    // The red dot of the drawing waits at the start. It sets off with the first shot and goes from
    // shot to shot in time with the gun, then back once the spray is over.
    private void Guide(float64 Time)
    {
        if (TFPracticeTrainer::State().Settings[TFPracticeSets::Guide] == 0 || Pull.Num() < 3)
        {
            Show("Guide", false);
            return;
        }
        FVector2D Spot(0.0, 0.0);
        if (bBurst && Aims.Num() > 0)
        {
            int32 Shot = FMath::Min(Aims.Num(), Pull.Num()) - 1;
            int32 Next = FMath::Min(Shot + 1, Pull.Num() - 1);
            Spot = Pull[Shot] + (Pull[Next] - Pull[Shot]) * FMath::Clamp((Time - LastShot) / Pauses[Shot], 0.0, 1.0);
        }
        PutDot("Guide", OnPanel(Spot));
    }

    private void Stop()
    {
        if (!bShown)
            return;
        bShown = false;
        if (System::IsValid(Panel))
            Show("RecoilSize", false);
        Gun = nullptr;
    }

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Tick(float DeltaTime)
    {
        APlayerController Local = Gameplay::GetPlayerController(0);
        if (!System::IsValid(Local) || !TFPracticeCore::IsHere(Local.GetWorld()))
            return;
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        TFPracticeSlow::Update_Client(Local);
        FindTarget(float64(DeltaTime));
        PutMark();
        MeasureTurn(float64(DeltaTime));
        ADiscoveryCharacter Body = Cast<ADiscoveryCharacter>(Local.GetControlledPawn());
        if (Now.Mode != 2 || Now.Settings.Num() < TFPracticeSets::Count || Body == nullptr)
        {
            Stop();
            return;
        }
        UDiscoveryInventoryComponent Inventory = UDiscoveryInventoryComponent::Get(Body, NAME_None);
        AItem Held = Inventory == nullptr ? nullptr : Inventory.GetEquippedItem();
        if (Held == nullptr || Local.PlayerCameraManager == nullptr)
            return;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Properties = Held.GetItemProperties(Name, Size);
        const URecoilProfileDataAsset Recoil;
        UWeaponPendulumPropertiesDataAsset Weapon = Cast<UWeaponPendulumPropertiesDataAsset>(Properties);
        UWeaponItemPropertiesDataAsset Older = Cast<UWeaponItemPropertiesDataAsset>(Properties);
        if (Weapon != nullptr && Weapon.FiringBehavior != nullptr)
        {
            Recoil = Weapon.FiringBehavior.RecoilProfile;
            Period = Weapon.FiringBehavior.GetFirePeriod();
        }
        else if (Older != nullptr)
        {
            Recoil = Older.RecoilProfile;
            Period = Older.PrimaryFiringProperties.GetFirePeriod();
        }
        if (Recoil == nullptr)
        {
            Stop();
            return;
        }
        if (!OpenPanel(Local))
            return;
        Period = FMath::Clamp(Period, 0.02, 3.0);

        float64 Time = Gameplay::GetTimeSeconds();
        // Aiming down the sights changes the recoil. In between, wait for the end of the zoom.
        float64 Alpha = Body.ZoomingComponent == nullptr ? 0.0 : Body.ZoomingComponent.GetZoomingState().Alpha;
        Now.SightAbove = Alpha > 0.5 ? TFPracticeTrainer::SightAboveAt(FMath::Max(0.0, WallX - Local.PlayerCameraManager.GetCameraLocation().X), Local.PlayerCameraManager.GetFOVAngle()) : 0.0;
        float64 Wanted = FMath::Lerp(1.0, Recoil.Profile.AdsGainMultiplier, Alpha > 0.5 ? 1.0 : 0.0);
        bool bNewGun = Gun.Get() != Held;
        // The last spray stays on the panel, also while reloading, until the next one begins or
        // the player clicks. The sights go down for a reload, which would change the pattern.
        if (!bBurst && Aims.Num() > 0 && (Now.Aims.Num() > 0 || (!Local.GetbShowMouseCursor() && Local.WasInputKeyJustPressed(EKeys::LeftMouseButton))))
        {
            Aims.Empty();
            Marks.Empty();
            Now.Shots = 0;
            Now.Control = -1;
            Now.Miss = -1;
            ClearYours();
        }
        if (bNewGun || (!bBurst && Aims.Num() == 0 && FMath::Abs(Wanted - Gain) > 0.001))
        {
            Gun = Held;
            Gain = Wanted;
            int32 Shots = TFPracticeRecoil::MagazineOf(Held);
            if (Shots <= 0)
                Shots = Recoil.Profile.SampleCount;
            Shots = FMath::Clamp(Shots, 1, 80);
            Pauses = TFPracticeTrainer::PausesOf(Properties, Period, Shots);
            Path = TFPracticeTrainer::Simulate(Recoil.Profile, Pauses, Gain, Shots);
            Turns.Empty();
            for (int32 Shot = 0; Shot < Shots; Shot++)
                Turns.Add(0.0);
            Still = TFPracticeTrainer::SimulatePull(Recoil.Profile, Pauses, Gain, Shots, Turns);
            Pull = Still;
            Now.Length = Path.Num();
            bDrawn = false;
        }
        if (bNewGun)
        {
            Aims.Empty();
            Marks.Empty();
            bBurst = false;
            Now.Shots = 0;
            Now.Control = -1;
            Now.Miss = -1;
            FString Id = Properties.GetName().ToString();
            if (Id != BestGun)
            {
                BestGun = Id;
                Now.Best = -1;
                Now.Bursts = 0;
            }
        }
        // Another target or another speed is another exercise.
        int32 Kind = Now.Settings[TFPracticeSets::Target] * 10 + Now.Settings[TFPracticeSets::Slow];
        if (Kind != BestKind)
        {
            BestKind = Kind;
            Now.Best = -1;
            Now.Bursts = 0;
        }
        EyeX = Local.PlayerCameraManager.GetCameraLocation().X;
        if (!bDrawn)
            DrawPattern();
        TakeShots(Time, TFPracticeRecoil::LongestPause(Held));
        FollowTurn(Recoil.Profile, Time);
        DrawLive(Time);
        Guide(Time);
        ShowNumbers();
    }

    // The menu changed something.
    void Redraw()
    {
        bDrawn = false;
    }
}
