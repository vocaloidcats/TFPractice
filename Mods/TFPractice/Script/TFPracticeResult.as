// The screen after a run in a scenario: how the points came together, both lines over the time, and the
// leaderboard. TFPracticeScore.as puts the numbers in. Layout: Assets/WBP_Result, made by make_practice.py.
// Runs on the player's own PC.

class UTFPracticeResult : UObject
{
    // A run is over and its numbers are here.
    bool bShow = false;
    int32 Mode = 0;
    bool bRecoil = false;
    int32 Gun = 0;
    int32 Input = 0;
    int32 Pace = 0;
    float64 Time = 0.0;
    // Seconds with fire held, on the target and on the head.
    float64 Fire = 0.0;
    float64 OnTarget = 0.0;
    float64 OnHead = 0.0;
    int32 Shot = 0;
    int32 Total = 0;
    // The best until then, or -1.
    int32 Before = -1;
    bool bNewBest = false;
    // What the high score bar raced against, or -1, and whose it is.
    int32 Goal = -1;
    FString GoalName;
    // Once a second: when, the points so far (against time: the bots so far), and how much of the fire was on the target.
    TArray<float64> Times;
    TArray<float64> Points;
    TArray<float64> Hits;
    // The leaderboard was asked for, the run went there, and how many answers there were before.
    bool bAsked = false;
    bool bSent = false;
    int32 AskedAfter = 0;

    void Empty()
    {
        bShow = false;
        Times.Empty();
        Points.Empty();
        Hits.Empty();
        bAsked = false;
        bSent = false;
    }
}

namespace TFPracticeResult
{
    // The drawing, in pixels. Keep in step with make_practice.py.
    const float64 Wide = 456.0;
    const float64 High = 300.0;
    const float64 Dash = 10.0;
    const int32 Pieces = 60;
    const int32 Grid = 4;

    UTFPracticeResult State()
    {
        return Cast<UTFPracticeResult>(UTFPracticeResult.GetDefaultObject());
    }

    // 12.30
    FString Decimal(float64 Value, int32 Digits)
    {
        int32 Whole = Digits == 1 ? 10 : 100;
        int32 All = FMath::RoundToInt(FMath::Abs(Value) * float64(Whole));
        FString Text = Value < 0.0 && All > 0 ? "-" : "";
        Text.Append(All / Whole);
        Text += Digits == 2 && All % Whole < 10 ? ".0" : ".";
        Text.Append(All % Whole);
        return Text;
    }

    // 1:05
    FString Clock(float64 Seconds)
    {
        int32 All = FMath::RoundToInt(Seconds);
        FString Text;
        Text.Append(All / 60);
        Text += All % 60 < 10 ? ":0" : ":";
        Text.Append(All % 60);
        return Text;
    }

    // What one line of the drawing is worth, so that the most fits under the top one.
    int32 Step(float64 Most)
    {
        int32 Ten = 1;
        while (Ten < 100000)
        {
            for (int32 Try = 0; Try < 5; Try++)
            {
                int32 Value = Ten * (Try == 0 ? 1 : (Try == 1 ? 2 : (Try == 2 ? 3 : (Try == 3 ? 5 : 8))));
                if (float64(Value * Grid) >= Most)
                    return Value;
            }
            Ten *= 10;
        }
        return Ten;
    }

    // A line at this time, straight between two seconds.
    float64 ValueAt(const TArray<float64>&in Values, float64 Time)
    {
        TArray<float64>& Times = State().Times;
        for (int32 Index = 1; Index < Times.Num() && Index < Values.Num(); Index++)
        {
            if (Time > Times[Index])
                continue;
            float64 Length = Times[Index] - Times[Index - 1];
            float64 Part = Length <= 0.0 ? 1.0 : (Time - Times[Index - 1]) / Length;
            return Values[Index - 1] + (Values[Index] - Values[Index - 1]) * Part;
        }
        return Values.Num() == 0 ? 0.0 : Values[Values.Num() - 1];
    }
}

class UTFPracticeResultSubsystem : UScriptWorldSubsystem
{
    private UTFPracticeWidget Panel;
    private bool bOpen = false;
    // The numbers of an earlier game are gone.
    private bool bFresh = false;
    private float Shown = 0.0f;
    private bool bHeld = false;
    private int32 Hovered = -1;
    private TArray<FString> ButtonNames;
    private TArray<UButton> Buttons;

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    bool ShouldCreateSubsystem(UObject SubsystemOuter) const
    {
        UWorld World = Cast<UWorld>(SubsystemOuter);
        return World != nullptr && World.IsGameWorld() && World.GetNetMode() != ENetMode::NM_DedicatedServer;
    }

    bool IsOpen() const
    {
        return bOpen;
    }

    // Back to waiting for the first shot, and the screen is gone.
    void Leave(APlayerController Local)
    {
        UTFPracticeScoreSubsystem Score = UTFPracticeScoreSubsystem::Get();
        if (Score != nullptr)
            Score.Again();
        Close(Local);
    }

    private void Close(APlayerController Local)
    {
        if (!bOpen)
            return;
        bOpen = false;
        if (System::IsValid(Panel))
            Panel.ShowArea("ResultRoot", false);
        TFPracticeMouse::GiveBack(Local, this);
    }

    private void Open(APlayerController Local)
    {
        if (!System::IsValid(Panel))
        {
            UClass Found = FSoftClassPath("/TFPractice/WBP_Result.WBP_Result_C").TryLoadClass();
            Panel = Found == nullptr ? nullptr : Cast<UTFPracticeWidget>(WidgetBlueprint::CreateWidget(Found, Local));
            if (Panel == nullptr)
            {
                // Without the screen it goes on as if there was none.
                Error("[TFPractice] The screen after a run is missing.");
                TFPracticeResult::State().bShow = false;
                return;
            }
            Panel.Dress("WBP_Result");
            Panel.AddToViewport(100);
            ButtonNames.Empty();
            Buttons.Empty();
            AddButton("Again");
            AddButton("Next");
            AddButton("ToMenu");
        }
        bOpen = true;
        Shown = 0.0f;
        // Whoever still holds fire has not clicked anything.
        bHeld = true;
        Hovered = -1;
        Panel.Fade(0.0);
        Panel.ShowArea("ResultRoot", true);
        TFPracticeMouse::Take(Local, this);
        DrawHead(Local);
        DrawParts();
        DrawLines();
        DrawButtons();
    }

    private void AddButton(const FString&in Name)
    {
        UButton Found = Cast<UButton>(Panel.FindWidget(FName(Name + "Click")));
        if (Found == nullptr)
        {
            Error("[TFPractice] The screen after a run has no button " + Name);
            return;
        }
        ButtonNames.Add(Name);
        Buttons.Add(Found);
    }

    // ---- The numbers ----

    private void DrawHead(APlayerController Local)
    {
        UTFPracticeResult Now = TFPracticeResult::State();
        bool bPad = TFPracticeScore::InputNow(Local) == TFPracticeScore::Pad;
        FString Device = Now.Input == TFPracticeScore::Pad ? "controller" : (Now.Input == TFPracticeScore::Mouse ? "mouse" : "mouse and controller");
        Panel.Put("ResultTitle", TFPracticeTracks::NameOf(Now.Mode));
        Panel.Put("ResultHow", TFPracticeGuns::NameOf(Now.Gun) + ", " + Device + (Now.bRecoil ? ", with recoil, " : ", no recoil, ") + Panel.Number(FMath::RoundToInt(100.0 * TFPracticeSets::PaceOf(Now.Pace)), "% speed"));
        Panel.Put("ResultPoints", TFPracticeScore::PointsText(Now.Mode, Now.Total), Now.bNewBest ? "Y100" : "W100");
        FString Best;
        if (Now.Pace != TFPracticeSets::NormalPace)
            Best = "Not saved: only runs at 100% speed count";
        else if (Now.bNewBest)
            Best = Now.Before <= 0 ? FString("NEW BEST, your first one here") : "NEW BEST, before it was " + TFPracticeScore::PointsText(Now.Mode, Now.Before);
        else
            Best = "Your best is " + TFPracticeScore::PointsText(Now.Mode, Now.Before);
        Panel.Put("ResultBest", Best, Now.bNewBest ? "Y100" : "W75");
        Panel.Put("AgainKey", bPad ? "A / CROSS" : "F5");
        Panel.Put("NextKey", bPad ? "Y / TRIANGLE" : "F7");
    }

    private void PutLine(const FString&in Name, bool bShow, const FString&in First = "", const FString&in Second = "", const FString&in Third = "", const FString&in Fourth = "")
    {
        Panel.ShowPart(Name, bShow);
        Panel.Put(Name + "Cell0", First);
        Panel.Put(Name + "Cell1", Second);
        Panel.Put(Name + "Cell2", Third);
        Panel.Put(Name + "Cell3", Fourth);
    }

    private FString Percent(float64 Part, float64 Whole) const
    {
        return Whole <= 0.0 ? FString("-") : TFPracticeResult::Decimal(100.0 * Part / Whole, 1) + "%";
    }

    // Worked out from the seconds and not taken from the points, so that anything wrong would show here.
    private void DrawParts()
    {
        UTFPracticeResult Now = TFPracticeResult::State();
        bool bUp = TFPracticeScore::IsAgainstTime(Now.Mode);
        float64 Head = TFPracticeScore::PerSecond * TFPracticeScore::HeadFactor(Now.Mode);
        float64 Body = Now.OnTarget - Now.OnHead;
        float64 Sum = Body * TFPracticeScore::PerSecond + Now.OnHead * Head;
        if (bUp)
        {
            Panel.Put("PartsHeadCell1", "SECONDS");
            PutLine("Part0", true, "At the start", TFPracticeResult::Decimal(TFPracticeScore::AirSeconds, 2), "1", TFPracticeResult::Decimal(TFPracticeScore::AirSeconds, 2));
            PutLine("Part1", true, "Time you took", TFPracticeResult::Decimal(Now.Time, 2), "-1", TFPracticeResult::Decimal(-Now.Time, 2));
            PutLine("Part2", false);
        }
        else
        {
            PutLine("Part0", true, "On the body", TFPracticeResult::Decimal(Body, 2), Panel.Number(FMath::RoundToInt(TFPracticeScore::PerSecond)), TFPracticeResult::Decimal(Body * TFPracticeScore::PerSecond, 1));
            PutLine("Part1", true, "On the head", TFPracticeResult::Decimal(Now.OnHead, 2), Panel.Number(FMath::RoundToInt(Head)), TFPracticeResult::Decimal(Now.OnHead * Head, 1));
            // The root of the share on the target, see UTFPracticeScoreSubsystem::Total.
            float64 Factor = Now.Fire <= 0.0 ? 0.0 : FMath::Sqrt(Now.OnTarget / Now.Fire);
            PutLine("Part2", Now.Mode == TFPracticeTracks::Under, "Misses", "", "x " + TFPracticeResult::Decimal(Factor, 2), TFPracticeResult::Decimal(Sum * Factor - Sum, 1));
        }
        PutLine("Sum", true, "TOTAL", "", "", TFPracticeScore::PointsText(Now.Mode, Now.Total));
        float64 Limit = bUp ? Now.Time : TFPracticeScore::RunSeconds;
        PutLine("Fact0", true, "Fire held", TFPracticeResult::Decimal(Now.Fire, 2) + " of " + TFPracticeResult::Decimal(Limit, 2) + " s", Percent(Now.Fire, Limit));
        PutLine("Fact1", true, "On target", TFPracticeResult::Decimal(Now.OnTarget, 2) + " of " + TFPracticeResult::Decimal(Now.Fire, 2) + " s", Percent(Now.OnTarget, Now.Fire));
        PutLine("Fact2", true, "On the head", TFPracticeResult::Decimal(Now.OnHead, 2) + " of " + TFPracticeResult::Decimal(Now.OnTarget, 2) + " s", Percent(Now.OnHead, Now.OnTarget));
        FString Downs = Panel.Number(Now.Shot);
        if (bUp)
            Downs += " of " + Panel.Number(TFPracticeFlock::AirBots);
        PutLine("Fact3", TFPracticeFlock::LifeOf(Now.Mode) > 0.0, "Bots down", Downs, Now.Shot == 0 ? FString("-") : TFPracticeResult::Decimal(Now.Time / float64(Now.Shot), 1) + " s each");
    }

    // ---- The drawing ----

    private void DrawLines()
    {
        UTFPracticeResult Now = TFPracticeResult::State();
        bool bUp = TFPracticeScore::IsAgainstTime(Now.Mode);
        float64 Most = 1.0;
        for (float64 Value : Now.Points)
            Most = FMath::Max(Most, Value);
        if (Now.Goal > 0)
            Most = FMath::Max(Most, TFPracticeRace::GoalAt(Now.Mode, Now.Goal, Now.Time));
        int32 Step = TFPracticeResult::Step(Most);
        for (int32 Line = 0; Line <= TFPracticeResult::Grid; Line++)
        {
            Panel.Put("PaceLeft" + Panel.Number(Line), Panel.Number(Step * Line));
            Panel.Put("PaceTime" + Panel.Number(Line), TFPracticeResult::Clock(Now.Time * float64(Line) / float64(TFPracticeResult::Grid)));
        }
        Panel.Put("PaceNameLeft", bUp ? "Bots down" : "Points");
        float64 Top = float64(Step * TFPracticeResult::Grid);
        FVector2D LastPoint;
        FVector2D LastHit;
        for (int32 Index = 0; Index <= TFPracticeResult::Pieces; Index++)
        {
            float64 Part = float64(Index) / float64(TFPracticeResult::Pieces);
            float64 Along = Part * TFPracticeResult::Wide;
            FVector2D Point(Along, TFPracticeResult::High * (1.0 - TFPracticeResult::ValueAt(Now.Points, Part * Now.Time) / Top));
            FVector2D Hit(Along, TFPracticeResult::High * (1.0 - TFPracticeResult::ValueAt(Now.Hits, Part * Now.Time)));
            if (Index > 0)
            {
                Stretch("PacePoint" + Panel.Number(Index - 1), LastPoint, Point);
                Stretch("PaceHit" + Panel.Number(Index - 1), LastHit, Hit);
            }
            LastPoint = Point;
            LastHit = Hit;
        }
        Panel.Put("PaceTitle", Now.Goal <= 0 ? FString("PACE") : "PACE AGAINST " + Now.GoalName.ToUpper() + ": " + TFPracticeScore::PointsText(Now.Mode, Now.Goal));
        Panel.ShowPart("PaceKeyGoal", Now.Goal > 0);
        Panel.ShowPart("PaceGoal0", Now.Goal > 0);
        Panel.ShowPart("PaceGoal1", Now.Goal > 0);
        if (Now.Goal <= 0)
            return;
        // It goes up evenly. Against time it may have been done sooner, and then it stays up there.
        float64 Turn = bUp ? FMath::Min(1.0, TFPracticeRace::SecondsOf(Now.Goal) / FMath::Max(1.0, Now.Time)) : 1.0;
        float64 Height = TFPracticeResult::High * (1.0 - TFPracticeRace::GoalAt(Now.Mode, Now.Goal, Now.Time) / Top);
        FVector2D Bend(TFPracticeResult::Wide * Turn, Height);
        Stretch("PaceGoal0", FVector2D(0.0, TFPracticeResult::High), Bend);
        Stretch("PaceGoal1", Bend, FVector2D(TFPracticeResult::Wide, Height));
    }

    // Lays a short dash from one spot to the other.
    private void Stretch(const FString&in Name, const FVector2D&in From, const FVector2D&in To)
    {
        UWidget Piece = Panel.FindWidget(FName(Name));
        if (Piece == nullptr)
            return;
        FVector2D Way = To - From;
        Piece.SetRenderTransformPivot(FVector2D(0.0, 0.5));
        Piece.SetRenderTranslation(From);
        Piece.SetRenderScale(FVector2D(Way.Size() / TFPracticeResult::Dash, 1.0));
        Piece.SetRenderTransformAngle(float32(FMath::RadiansToDegrees(FMath::Atan2(Way.Y, Way.X))));
    }

    // ---- Leaderboard ----

    private void DrawBoard()
    {
        UTFPracticeResult Mine = TFPracticeResult::State();
        UTFPracticeBoardView Now = TFPracticeBoardView::State();
        bool bThere = Mine.bAsked && Now.Count > Mine.AskedAfter && (Now.Kind == "run" || Now.Kind == "top") && Now.Mode == Mine.Mode && Now.bRecoil == Mine.bRecoil && Now.Gun == Mine.Gun;
        bool bGood = bThere && Now.Code == 200;
        FString Note;
        if (!Mine.bAsked)
            Note = System::IsValid(TFPracticeTrainer::State().Link.Get()) && TFPracticeTrainer::State().Link.Get().bGuest ? FString("Only your own range sends runs.") : FString("It is off. Turn it on in the menu.");
        else if (!bThere)
            Note = Shown > 60.0f ? TFPracticeBoardView::Trouble(0) : (Mine.bSent ? FString("Sending your run...") : FString("Loading..."));
        else if (!bGood)
            Note = TFPracticeBoardView::Trouble(Now.Code);
        else if (Now.Place == 0)
            Note = Now.Total == 0 ? FString("Nobody is on this list yet.") : FString("You are not on this list yet.");
        else
            Note = "You: place " + Panel.Number(Now.Place) + " of " + Panel.Number(Now.Total) + " with " + TFPracticeScore::PointsText(Mine.Mode, Now.Points);
        Panel.Put("RankNote", Note, bGood && Now.Place > 0 ? "Y100" : "W75");
        for (int32 Index = 0; Index < TFPracticeBoard::Rows; Index++)
        {
            FString Row = Panel.Number(Index);
            bool bUsed = bGood && Index < Now.RowNames.Num();
            bool bOwn = bUsed && Now.RowMine[Index];
            Panel.Put("RankPlace" + Row, Panel.Number(Index + 1), bOwn ? "Y100" : (bUsed ? "W75" : "W25"));
            Panel.Put("RankName" + Row, bUsed ? Now.RowNames[Index] : FString("-"), bOwn ? "Y100" : (bUsed ? "W100" : "W25"));
            Panel.Put("RankPoints" + Row, bUsed ? TFPracticeScore::PointsText(Mine.Mode, Now.RowPoints[Index]) : FString(""), bOwn ? "Y100" : "W100");
        }
    }

    // ---- Buttons ----

    private void DrawButtons()
    {
        for (int32 Index = 0; Index < ButtonNames.Num(); Index++)
        {
            if (ButtonNames[Index] == "Again")
                Panel.ShowMain("Again", "PLAY AGAIN", Hovered == Index);
            else
                Panel.ShowPlain(ButtonNames[Index], Hovered == Index);
        }
    }

    private void Click(APlayerController Local, const FString&in Name)
    {
        TFPracticeKit::Pressed();
        UTFPracticeMenuSubsystem Menu = UTFPracticeMenuSubsystem::Get();
        if (Name == "ToMenu" && Menu != nullptr)
        {
            Menu.Open(Local);
            return;
        }
        if (Name == "Next" && Menu != nullptr)
            Menu.NextTrack();
        Leave(Local);
    }

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Tick(float DeltaTime)
    {
        APlayerController Local = Gameplay::GetPlayerController(0);
        if (!System::IsValid(Local) || !TFPracticeCore::IsHere(Local.GetWorld()))
            return;
        if (!bFresh)
            TFPracticeResult::State().Empty();
        bFresh = true;
        if (!TFPracticeResult::State().bShow)
        {
            Close(Local);
            return;
        }
        if (!bOpen)
        {
            // The time also runs out with the menu open. Then this comes after it.
            UTFPracticeMenuSubsystem Menu = UTFPracticeMenuSubsystem::Get();
            if (Menu == nullptr || !Menu.IsOpen())
                Open(Local);
            return;
        }
        Shown += DeltaTime;
        Panel.Fade(float64(Shown) / 0.18);
        // The game hides the cursor again when the player gets a new body.
        if (!Local.GetbShowMouseCursor())
            TFPracticeMouse::Take(Local, this);
        DrawBoard();
        int32 Over = -1;
        int32 Pressed = -1;
        for (int32 Index = 0; Index < Buttons.Num(); Index++)
        {
            if (Buttons[Index].IsHovered())
                Over = Index;
            if (Buttons[Index].IsPressed())
                Pressed = Index;
        }
        if (Over != Hovered)
        {
            Hovered = Over;
            if (Over >= 0)
                TFPracticeKit::Hovered();
            DrawButtons();
        }
        // Somebody may still be shooting or jumping when the time is up.
        bool bReady = Shown > 0.6f;
        if (Pressed < 0)
            bHeld = false;
        else if (!bHeld && bReady)
        {
            bHeld = true;
            Click(Local, ButtonNames[Pressed]);
            return;
        }
        if (bReady && Local.WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Bottom))
            Click(Local, "Again");
        else if (bReady && Local.WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Top))
            Click(Local, "Next");
        else if (Local.WasInputKeyJustPressed(EKeys::Escape) || (bReady && Local.WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Right)))
            Leave(Local);
    }
}
