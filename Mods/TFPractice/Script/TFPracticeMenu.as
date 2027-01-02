// The player's own screen: the keys in the top left corner, the numbers against the bots on the
// right and the menu (F4). Layouts: Assets/WBP_Keys, WBP_Facts and WBP_Menu, made by
// make_practice.py. What the buttons look like is in TFPracticeKit.as.

// Who has the mouse: the buttons on the screen or the player's view. For the menu and the screen after a run.
namespace TFPracticeMouse
{
    void Take(APlayerController Local, UObject Screen)
    {
        Widget::SetInputMode_GameAndUIEx(Local, Cast<UWidget>(nullptr), EMouseLockMode::DoNotLock, false, true);
        Local.SetbShowMouseCursor(true);
        ADiscoveryPlayerController Player = Cast<ADiscoveryPlayerController>(Local);
        if (Player != nullptr && Player.LookMoveInputComponent != nullptr)
            Player.LookMoveInputComponent.LockLooking(Screen);
    }

    void GiveBack(APlayerController Local, UObject Screen)
    {
        ADiscoveryPlayerController Player = Cast<ADiscoveryPlayerController>(Local);
        if (Player != nullptr && Player.LookMoveInputComponent != nullptr)
            Player.LookMoveInputComponent.UnlockLooking(Screen);
        // The game's own menu or chat may have taken over meanwhile.
        ADiscoveryHUD Hud = Cast<ADiscoveryHUD>(Local.GetHUD());
        if (Hud != nullptr && Hud.ScreenRouter != nullptr && Hud.ScreenRouter.GetCurrentMenuPath().IsValid())
            return;
        EmbarkWidget::SetInputMode_GameOnly_WithoutForceFocus(Local, true);
        Local.SetbShowMouseCursor(false);
    }
}

class UTFPracticeMenuSubsystem : UScriptWorldSubsystem
{
    private ATFPracticeLink Link;
    private float NextLook = 0.0f;
    private UTFPracticeWidget Keys;
    private FString KeysShown = "none";
    private UTFPracticeWidget Facts;
    private FString FactsShown = "none";
    private UTFPracticeWidget Duel;
    private FString DuelShown = "none";
    private FString RulesShown = "none";
    // What was picked at the loadout station, as it came last and as it is in the file.
    private FString LoadoutSeen;
    private FString LoadoutKept;
    private bool bRestored = false;
    private UTFPracticeWidget Menu;
    private bool bOpen = false;
    private bool bRedraw = false;
    private float MenuTime = 0.0f;
    private const float FadeTime = 0.18f;
    // Opens by itself once, when the player first stands in the range.
    private bool bWelcomed = false;
    private float Standing = 0.0f;
    // 0 = bots, 1 = recoil, 2 = weapon, 3 = you, 4 = scenarios, 5 = leaderboard
    private int32 Page = 0;
    // The scenario F7 goes to from elsewhere: the last one.
    private int32 Track = TFPracticeTracks::HighGround;
    // The leaderboard on the screen, and which one was asked for last.
    private int32 BoardTrack = TFPracticeTracks::HighGround;
    private bool bBoardKick = false;
    // -1 = all weapons, and 0 = all inputs.
    private int32 BoardGun = -1;
    private int32 BoardInput = 0;
    // The list of weapons to choose from is open.
    private bool bBoardGuns = false;
    private bool bAsking = false;
    private int32 AskedAfter = 0;
    // How often it was asked for, how long ago, and whether nothing ever came back.
    private int32 Asks = 0;
    private float Waited = 0.0f;
    private bool bNoAnswer = false;
    // The rows on the screen are those of the last answer.
    private bool bListed = false;
    // 1 = clicked once, 2 = asked, 3 = done, 4 = did not work
    private int32 Forgetting = 0;
    private TArray<FString> ButtonNames;
    private TArray<UButton> Buttons;
    private int32 Held = -1;
    // Until a held - or + counts again.
    private float Again = 0.0f;
    private int32 Hovered = -1;
    private int32 ModeShown = -1;
    private TArray<int32> Settings;
    // The player tried to turn the last bot style off.
    private bool bLastStyle = false;
    private bool bSend = true;
    private bool bSave = false;
    private float SendIn = 0.0f;

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    bool ShouldCreateSubsystem(UObject SubsystemOuter) const
    {
        UWorld World = Cast<UWorld>(SubsystemOuter);
        return World != nullptr && World.IsGameWorld() && World.GetNetMode() != ENetMode::NM_DedicatedServer;
    }

    private UTFPracticeWidget Make(const FString&in Name, APlayerController Local, int32 Layer)
    {
        UClass Found = FSoftClassPath("/TFPractice/" + Name + "." + Name + "_C").TryLoadClass();
        UTFPracticeWidget Made = Found == nullptr ? nullptr : Cast<UTFPracticeWidget>(WidgetBlueprint::CreateWidget(Found, Local));
        if (Made != nullptr)
        {
            Made.Dress(Name);
            Made.AddToViewport(Layer);
        }
        return Made;
    }

    private void LookUp(APlayerController Local, float DeltaTime)
    {
        NextLook -= DeltaTime;
        if (NextLook > 0.0f || System::IsValid(Link))
            return;
        NextLook = 0.5f;
        TArray<ATFPracticeLink> Links;
        GetAllActorsOfClass(Links);
        for (ATFPracticeLink Entry : Links)
        {
            if (Entry.GetOwner() == Local)
            {
                Link = Entry;
                TFPracticeLoadout::Forget_Client();
                bRestored = false;
                LoadoutSeen = "";
                bSend = true;
                SendIn = 0.0f;
            }
        }
    }

    // ---- Settings ----

    private void Changed()
    {
        bRedraw = true;
        bSend = true;
        bSave = true;
        // Several clicks in a row go up together.
        SendIn = 0.35f;
        Share();
    }

    private void Share()
    {
        TFPracticeTrainer::State().Settings = Settings;
        UTFPracticeTrainerSubsystem Trainer = UTFPracticeTrainerSubsystem::Get();
        if (Trainer != nullptr)
            Trainer.Redraw();
    }

    private void SendSettings()
    {
        bSend = false;
        FString Now = TFPracticeSets::Write(Settings);
        Link.ServerSettings(Now);
        if (bSave)
            RD_ModStorage::WriteText("settings.txt", Now);
        bSave = false;
    }

    private void UpdateSettings(float DeltaTime)
    {
        if (Settings.Num() == 0)
        {
            Settings = TFPracticeSets::Defaults();
            FString Text;
            if (RD_ModStorage::ReadText("settings.txt", Text))
                TFPracticeSets::Read(Text, Settings);
            Share();
        }
        SendIn -= DeltaTime;
        if (bSend && SendIn <= 0.0f)
            SendSettings();
    }

    // The server says what was picked at the loadout station: the weapon and the ability count here too.
    private void UpdateLoadout()
    {
        if (!bRestored && !bSend)
        {
            // After the settings, which say which weapon it is.
            bRestored = true;
            if (RD_ModStorage::ReadText("loadout.txt", LoadoutKept) && !LoadoutKept.IsEmpty())
                Link.ServerRestore(LoadoutKept);
        }
        if (Link.Loadout == LoadoutSeen || Link.Loadout.IsEmpty())
            return;
        FString Gun;
        FString Spec;
        FString Rest;
        FString Kit;
        if (!Link.Loadout.Split("\n", Gun, Rest) || !Rest.Split("\n", Spec, Kit))
            return;
        LoadoutSeen = Link.Loadout;
        if (Kit == LoadoutKept)
            return;
        LoadoutKept = Kit;
        RD_ModStorage::WriteText("loadout.txt", Kit);
        Settings[TFPracticeSets::Gun] = FMath::Clamp(String::Conv_StringToInt(Gun), 0, TFPracticeGuns::Count - 1);
        Settings[TFPracticeSets::Spec] = FMath::Clamp(String::Conv_StringToInt(Spec), 0, 2);
        Changed();
    }

    private void Start(int32 Mode)
    {
        // The settings have to be there first.
        SendSettings();
        Link.ServerMode(Mode);
    }

    void NextTrack()
    {
        if (!System::IsValid(Link) || IsTaken())
            return;
        if (TFPracticeTracks::IsTrack(Link.Mode))
            Track = TFPracticeTracks::IsTrack(Link.Mode + 1) ? Link.Mode + 1 : TFPracticeTracks::HighGround;
        Start(Track);
    }

    // ---- Corner and numbers ----

    private void UpdateKeys(APlayerController Local)
    {
        bool bTrack = TFPracticeTracks::IsTrack(Link.Mode);
        FString Head = Link.Mode == 0 ? "PRACTICE RANGE" : (Link.Mode == 1 ? "BOTS: " + TFPracticeSets::StyleTitle(TFPracticeTrainer::Rules()) : (Link.Mode == TFPracticeDuel::Mode ? "1V1 ROOM" : "RECOIL TRAINER"));
        if (bTrack)
            Head = TFPracticeTracks::NameOf(Link.Mode);
        FString Text = "F4|Menu\n";
        Text += "F2|To the bots\nF3|To the recoil lane\nF7|";
        Text += bTrack ? "Next scenario" : (IsTaken() ? "Scenarios: taken" : "To the scenarios");
        if (!Link.Partner.IsEmpty() && Link.Mode != TFPracticeDuel::Mode)
            Text += "\nF8|To the 1v1 room";
        if (Link.Mode == 1)
            Text += "\nF5|Clear the numbers";
        else if (Link.Mode == TFPracticeDuel::Mode)
            Text += "\nF5|Clear the score";
        else if (bTrack)
            Text += "\nF5|Start over";
        if (Link.Mode >= 2)
            Text += "\nF6|Next weapon";
        FString Gun = TFPracticeGuns::NameOf(Settings[TFPracticeSets::Gun]);
        FString Shown = Head + "\n" + Text + "\n" + Gun;
        if (Shown == KeysShown)
            return;
        if (!System::IsValid(Keys))
            Keys = Make("WBP_Keys", Local, 80);
        if (!System::IsValid(Keys))
            return;
        KeysShown = Shown;
        Keys.Put("KeysHead", Head);
        TArray<FString> Lines;
        Text.ParseIntoArray(Lines, "\n", true);
        for (int32 Index = 0; Index < 7; Index++)
        {
            FString Row = Keys.Number(Index);
            Keys.ShowPart("KeyLine" + Row, Index < Lines.Num());
            FString Name;
            FString Meaning;
            if (Index >= Lines.Num() || !Lines[Index].Split("|", Name, Meaning))
                continue;
            Keys.Put("Key" + Row, Name);
            Keys.Put("Meaning" + Row, Meaning);
        }
        Keys.Put("KeysGun", Gun);
    }

    // Another player is in the scenarios.
    private bool IsTaken() const
    {
        return !Link.Partner.IsEmpty() && TFPracticeTracks::IsTrack(Link.PartnerMode);
    }

    // The score and the countdown, only in the room for fights.
    private void UpdateDuel(APlayerController Local)
    {
        FString Shown = Link.Mode == TFPracticeDuel::Mode ? Link.Duel + "\t" + Link.Partner : FString("");
        if (Shown == DuelShown)
            return;
        TArray<FString> Cells;
        Link.Duel.ParseIntoArray(Cells, "\t", true);
        if (!Shown.IsEmpty() && Cells.Num() < 5)
            return;
        if (!System::IsValid(Duel))
            Duel = Make("WBP_Duel", Local, 80);
        if (!System::IsValid(Duel))
            return;
        DuelShown = Shown;
        Duel.ShowPart("DuelSize", !Shown.IsEmpty());
        if (Shown.IsEmpty())
            return;
        int32 Stage = String::Conv_StringToInt(Cells[0]);
        FString Line = Link.Partner.IsEmpty() ? FString("For two players. Nobody else is here yet.") : FString("Waiting for the other player to come in.");
        if (Stage == TFPracticeDuel::Ready)
            Line = "Starts in " + Cells[3];
        else if (Stage == TFPracticeDuel::Live)
            Line = "Fight!";
        else if (Stage == TFPracticeDuel::Over)
            Line = Cells[4] == "1" ? "You won the round." : (Cells[4] == "2" ? "You lost the round." : "Both down.");
        Duel.Put("DuelMine", Cells[1]);
        Duel.Put("DuelTheirs", Cells[2]);
        Duel.Put("DuelName", Link.Partner.IsEmpty() ? FString("-") : Link.Partner);
        Duel.Put("DuelLine", Line, Stage == TFPracticeDuel::Ready || Cells[4] == "1" ? "Y100" : "W75");
    }

    // Only against the bots. The recoil trainer has a panel of its own.
    private void UpdateFacts(APlayerController Local)
    {
        FString Shown = Link.Mode == 1 ? Link.Stats : FString("");
        if (Shown == FactsShown)
            return;
        TArray<FString> Cells;
        Shown.ParseIntoArray(Cells, "\t", true);
        if (!Shown.IsEmpty() && Cells.Num() < 5)
            return;
        if (!System::IsValid(Facts))
            Facts = Make("WBP_Facts", Local, 80);
        if (!System::IsValid(Facts))
            return;
        FactsShown = Shown;
        Facts.ShowPart("FactsSize", !Shown.IsEmpty());
        if (Shown.IsEmpty())
            return;
        int32 Shots = String::Conv_StringToInt(Cells[0]);
        int32 Hits = String::Conv_StringToInt(Cells[1]);
        int32 Heads = String::Conv_StringToInt(Cells[2]);
        Facts.Put("FactsMain", Facts.Number(Shots == 0 ? -1 : FMath::RoundToInt(100.0 * float64(Hits) / float64(Shots)), "%"));
        Facts.Put("FactValue0", Cells[1] + " / " + Cells[0]);
        Facts.Put("FactValue1", Facts.Number(Hits == 0 ? -1 : FMath::Min(100, FMath::RoundToInt(100.0 * float64(Heads) / float64(Hits))), "%"));
        Facts.Put("FactValue2", Cells[3]);
        Facts.Put("FactValue3", Cells[4]);
    }

    // ---- Menu ----

    private void AddButton(const FString&in Name)
    {
        UButton Found = Cast<UButton>(Menu.FindWidget(FName(Name + "Click")));
        if (Found == nullptr)
        {
            Error("[TFPractice] The menu has no button " + Name);
            return;
        }
        ButtonNames.Add(Name);
        Buttons.Add(Found);
    }

    bool IsOpen() const
    {
        return bOpen;
    }

    // From the screen after a run it goes to the scenarios.
    void Open(APlayerController Local)
    {
        UTFPracticeResultSubsystem Result = UTFPracticeResultSubsystem::Get();
        if (Result != nullptr && Result.IsOpen())
        {
            Page = 4;
            Result.Leave(Local);
        }
        if (!System::IsValid(Menu))
        {
            Menu = Make("WBP_Menu", Local, 110);
            if (!System::IsValid(Menu))
                return;
            ButtonNames.Empty();
            Buttons.Empty();
            for (int32 Index = 0; Index < 6; Index++)
                AddButton("Tab" + Menu.Number(Index));
            AddButton("Close");
            for (int32 Index = 0; Index < TFPracticeSets::StyleCount; Index++)
                AddButton("Style" + Menu.Number(Index));
            for (int32 Index = 0; Index < TFPracticeRamps::Count; Index++)
                AddButton("Ramp" + Menu.Number(Index));
            for (int32 Index = 0; Index < TFPracticeSets::Lines; Index++)
            {
                for (int32 Choice = 0; Choice <= TFPracticeSets::Most(Index); Choice++)
                    AddButton("Pick" + Menu.Number(Index) + "_" + Menu.Number(Choice));
            }
            for (int32 Option = TFPracticeSets::Mute; Option <= TFPracticeSets::Kick; Option++)
            {
                for (int32 Choice = 0; Choice <= TFPracticeSets::Most(Option); Choice++)
                    AddButton("Pick" + Menu.Number(Option) + "_" + Menu.Number(Choice));
            }
            for (int32 Choice = 0; Choice <= TFPracticeSets::Most(TFPracticeSets::Pace); Choice++)
                AddButton("Pick26_" + Menu.Number(Choice));
            AddButton("Pick27_0");
            AddButton("Pick27_1");
            AddButton("Pick28_0");
            AddButton("Pick28_1");
            for (int32 Choice = 0; Choice <= TFPracticeSets::Most(TFPracticeSets::Race); Choice++)
                AddButton("Pick29_" + Menu.Number(Choice));
            AddButton("Pick25_0");
            AddButton("Pick25_1");
            for (int32 Index = 0; Index < TFPracticeTracks::Count; Index++)
                AddButton("BoardTrack" + Menu.Number(Index));
            AddButton("BoardKick0");
            AddButton("BoardKick1");
            for (int32 Index = 0; Index < 3; Index++)
                AddButton("BoardInput" + Menu.Number(Index));
            AddButton("BoardGunOpen");
            AddButton("BoardGunAll");
            for (int32 Index = 0; Index < TFPracticeGuns::Count; Index++)
                AddButton("BoardGun" + Menu.Number(Index));
            AddButton("BoardForget");
            for (int32 Index = 0; Index < TFPracticeBoard::Rows; Index++)
                AddButton("BoardRow" + Menu.Number(Index));
            for (int32 Index = 0; Index < TFPracticeGuns::Count; Index++)
                AddButton("Gun" + Menu.Number(Index));
            for (int32 Index = 0; Index < 4; Index++)
                AddButton("Time" + Menu.Number(Index));
            AddButton("StartBots");
            AddButton("StartRecoil");
            for (int32 Index = 0; Index < TFPracticeTracks::Count; Index++)
                AddButton("StartTrack" + Menu.Number(Index));
            AddButton("Reset");
            AddButton("Loadout");
        }
        bOpen = true;
        bRedraw = true;
        Held = -1;
        Hovered = -1;
        MenuTime = 0.0f;
        Menu.Fade(0.0);
        Menu.ShowArea("MenuRoot", true);
        TFPracticeMouse::Take(Local, this);
        if (Page == 5)
            ShowBoard(Local);
    }

    private void Close(APlayerController Local)
    {
        bOpen = false;
        if (System::IsValid(Menu))
            Menu.ShowArea("MenuRoot", false);
        // Whatever is still to be sent goes now.
        SendIn = 0.0f;
        TFPracticeMouse::GiveBack(Local, this);
    }

    private void UpdateMenu(APlayerController Local, float DeltaTime)
    {
        if (!bOpen || !System::IsValid(Menu))
            return;
        if (MenuTime < FadeTime)
        {
            MenuTime += DeltaTime;
            Menu.Fade(float64(MenuTime / FadeTime));
        }
        // The game hides the cursor again when the player gets a new body.
        if (!Local.GetbShowMouseCursor())
            TFPracticeMouse::Take(Local, this);
        int32 Pressed = -1;
        int32 Over = -1;
        for (int32 Index = 0; Index < Buttons.Num(); Index++)
        {
            if (Buttons[Index].IsPressed())
                Pressed = Index;
            if (Buttons[Index].IsHovered())
                Over = Index;
        }
        if (Over != Hovered)
        {
            Hovered = Over;
            if (Over >= 0)
                TFPracticeKit::Hovered();
            bRedraw = true;
        }
        if (Pressed >= 0 && Pressed != Held)
        {
            TFPracticeKit::Pressed(ButtonNames[Pressed] == "Close");
            Click(Local, ButtonNames[Pressed]);
            Again = 0.4f;
        }
        else if (Pressed >= 0 && After(ButtonNames[Pressed], "Time") >= 0)
        {
            Again -= DeltaTime;
            if (Again <= 0.0f)
            {
                Again = 0.07f;
                Click(Local, ButtonNames[Pressed]);
            }
        }
        Held = Pressed;
        if (!bOpen || (!bRedraw && Link.Mode == ModeShown))
            return;
        bRedraw = false;
        ModeShown = Link.Mode;
        Draw();
    }

    // The number at the end of a button's name, if it starts with this. Otherwise -1.
    private int32 After(const FString&in Name, const FString&in Start) const
    {
        return Name.StartsWith(Start) && Name.Len() <= Start.Len() + 2 ? String::Conv_StringToInt(Name.RightChop(Start.Len())) : -1;
    }

    private void Click(APlayerController Local, const FString&in Name)
    {
        if (Name == "Close")
        {
            Close(Local);
            return;
        }
        if (Name.StartsWith("StartTrack"))
        {
            if (IsTaken())
                return;
            Track = TFPracticeTracks::HighGround + After(Name, "StartTrack");
            Start(Track);
            Close(Local);
            return;
        }
        if (Name == "Loadout")
        {
            if (!TFPracticeLoadout::IsAllowed(Link.Mode))
                return;
            Close(Local);
            TFPracticeLoadout::Want();
            return;
        }
        if (Name == "StartBots" || Name == "StartRecoil")
        {
            int32 Mode = Name == "StartBots" ? 1 : 2;
            Start(Mode);
            Close(Local);
            return;
        }
        if (After(Name, "Tab") >= 0)
        {
            Page = After(Name, "Tab");
            bRedraw = true;
            if (Page == 5)
                ShowBoard(Local);
            return;
        }
        if (Name.StartsWith("Board"))
        {
            if (After(Name, "BoardRow") >= 0)
            {
                PickRow(After(Name, "BoardRow"));
                return;
            }
            if (After(Name, "BoardTrack") >= 0)
                BoardTrack = TFPracticeTracks::HighGround + After(Name, "BoardTrack");
            else if (After(Name, "BoardKick") >= 0)
                bBoardKick = After(Name, "BoardKick") == 1;
            else if (After(Name, "BoardInput") >= 0)
                BoardInput = After(Name, "BoardInput");
            else if (Name == "BoardGunOpen")
            {
                bBoardGuns = !bBoardGuns;
                bRedraw = true;
                return;
            }
            else if (Name.StartsWith("BoardGun"))
            {
                BoardGun = After(Name, "BoardGun");
                bBoardGuns = false;
            }
            else if (Forgetting != 2)
            {
                Forgetting = Forgetting == 1 ? 2 : 1;
                if (Forgetting == 2)
                    Link.ServerForget();
                bRedraw = true;
                return;
            }
            Forgetting = 0;
            Ask();
            return;
        }
        bLastStyle = false;
        if (Name == "Reset")
        {
            int32 Gun = Settings[TFPracticeSets::Gun];
            Settings = TFPracticeSets::Defaults();
            Settings[TFPracticeSets::Gun] = Gun;
        }
        else if (After(Name, "Style") >= 0)
        {
            int32 Option = TFPracticeSets::StyleOption(After(Name, "Style"));
            Settings[Option] = 1 - Settings[Option];
            if (TFPracticeSets::StyleBits(Settings) == 0)
            {
                Settings[Option] = 1;
                bLastStyle = true;
                bRedraw = true;
                return;
            }
        }
        else if (After(Name, "Ramp") >= 0)
        {
            int32 Option = TFPracticeSets::Ramps + After(Name, "Ramp");
            if (Settings[TFPracticeSets::Pads] == 0)
            {
                // All four look off then: this turns on just the one that was clicked.
                for (int32 Index = 0; Index < TFPracticeRamps::Count; Index++)
                    Settings[TFPracticeSets::Ramps + Index] = 0;
                Settings[TFPracticeSets::Pads] = 1;
            }
            Settings[Option] = 1 - Settings[Option];
        }
        else if (After(Name, "Time") >= 0)
        {
            TArray<int32> Steps;
            Steps.Add(-10);
            Steps.Add(-1);
            Steps.Add(1);
            Steps.Add(10);
            int32 Time = Settings[TFPracticeSets::ReloadTime] + Steps[After(Name, "Time")];
            Settings[TFPracticeSets::ReloadTime] = FMath::Clamp(Time, TFPracticeSets::LeastTime, TFPracticeSets::MostTime);
            Settings[TFPracticeSets::Reload] = 2;
        }
        else if (After(Name, "Gun") >= 0)
            Settings[TFPracticeSets::Gun] = After(Name, "Gun");
        else if (Name.StartsWith("Pick"))
        {
            FString Option;
            FString Index;
            if (Name.RightChop(4).Split("_", Option, Index))
                Settings[String::Conv_StringToInt(Option)] = String::Conv_StringToInt(Index);
            if (Page == 5)
            {
                Changed();
                // The server has to know that it may ask now.
                SendSettings();
                Forgetting = 0;
                Ask();
                return;
            }
        }
        Changed();
        TFPracticeVoices::Hush(Local);
    }

    // ---- Leaderboard ----

    // Whenever the page comes up, also with F4: what was on it may be old, or belong to another list.
    private void ShowBoard(APlayerController Local)
    {
        // The one they are playing.
        BoardTrack = TFPracticeTracks::IsTrack(Link.Mode) ? Link.Mode : BoardTrack;
        bBoardKick = Settings[TFPracticeSets::Kick] == 1;
        BoardInput = TFPracticeScore::InputNow(Local);
        bBoardGuns = false;
        Forgetting = 0;
        Ask();
    }

    // The high score bar races against whoever is clicked. Again, or on oneself: back to the own best.
    private void PickRow(int32 Row)
    {
        UTFPracticeBoardView Now = TFPracticeBoardView::State();
        if (!bListed || Row >= Now.RowNames.Num())
            return;
        bool bOwn = Now.RowMine[Row] || TFPracticePick::IsPicked(Now.Mode, Now.bRecoil, Now.RowNames[Row]);
        if (!bOwn)
            TFPracticePick::Pick(Now.Mode, Now.bRecoil, Now.RowNames[Row], Now.RowPoints[Row]);
        Settings[TFPracticeSets::Race] = bOwn ? TFPracticeRace::Own : TFPracticeRace::Picked;
        Changed();
    }

    private void Ask()
    {
        bRedraw = true;
        bNoAnswer = false;
        Asks = 1;
        Waited = 0.0f;
        bAsking = Settings[TFPracticeSets::Online] == 1 && !Link.bGuest;
        AskedAfter = TFPracticeBoardView::State().Count;
        if (bAsking)
            Link.ServerLook(BoardTrack, bBoardKick, BoardGun, BoardInput);
    }

    private void UpdateBoard(float DeltaTime)
    {
        UTFPracticeBoardView Now = TFPracticeBoardView::State();
        if (TFPracticeBoardView::Read(Link.Board))
        {
            bRedraw = true;
            TFPracticePick::Refresh();
            if (Now.Kind == "forget" && Forgetting == 2)
            {
                Forgetting = Now.Code == 200 ? 3 : 4;
                Ask();
            }
            // The answer to a run came late and took the place of the list.
            else if (Now.Kind == "run" && bOpen && Page == 5 && !bAsking)
                Ask();
        }
        if (!bAsking || !bOpen || Page != 5)
            return;
        // It should never say Loading for ever.
        Waited += DeltaTime;
        if (Waited < 12.0f)
            return;
        Waited = 0.0f;
        bRedraw = true;
        bAsking = Asks < 2;
        bNoAnswer = !bAsking;
        if (bAsking)
        {
            Asks++;
            SendSettings();
            Link.ServerLook(BoardTrack, bBoardKick, BoardGun, BoardInput);
        }
    }

    private void DrawBoard()
    {
        UTFPracticeBoardView Now = TFPracticeBoardView::State();
        bool bOn = Settings[TFPracticeSets::Online] == 1;
        ShowChoice("Pick25_0", !bOn);
        ShowChoice("Pick25_1", bOn);
        for (int32 Index = 0; Index < TFPracticeTracks::Count; Index++)
            ShowChoice("BoardTrack" + Menu.Number(Index), BoardTrack == TFPracticeTracks::HighGround + Index);
        ShowChoice("BoardKick0", !bBoardKick);
        ShowChoice("BoardKick1", bBoardKick);
        for (int32 Index = 0; Index < 3; Index++)
            ShowChoice("BoardInput" + Menu.Number(Index), BoardInput == Index);
        FString Weapon = BoardGun < 0 ? FString("ALL WEAPONS") : TFPracticeGuns::NameOf(BoardGun).ToUpper();
        Menu.Put("BoardGunOpenText", "WEAPON: " + Weapon);
        Menu.Put("BoardGunSign", bBoardGuns ? "CLOSE" : "CHANGE");
        Menu.ShowPlain("BoardGunOpen", Over("BoardGunOpen"));
        Menu.ShowArea("BoardGuns", bBoardGuns);
        Menu.ShowArea("BoardList", !bBoardGuns);
        if (bBoardGuns)
        {
            ShowChoice("BoardGunAll", BoardGun < 0);
            for (int32 Gun = 0; Gun < TFPracticeGuns::Count; Gun++)
            {
                Menu.Put("BoardGun" + Menu.Number(Gun) + "Text", TFPracticeGuns::NameOf(Gun).ToUpper());
                ShowChoice("BoardGun" + Menu.Number(Gun), BoardGun == Gun);
            }
            return;
        }
        // An answer to something else does not belong here.
        bool bFits = bOn && !Link.bGuest && Now.Count > 0 && Now.Mode == BoardTrack && Now.bRecoil == bBoardKick && Now.Gun == BoardGun && Now.Input == BoardInput && Now.Kind != "forget";
        if (bFits && Now.Count > AskedAfter)
            bAsking = false;
        bool bGood = bFits && !bAsking && Now.Code == 200;
        bListed = bGood;
        FString Note;
        if (Link.bGuest)
            Note = "This is somebody else's range. Your runs only go up from your own.";
        else if (!bOn)
            Note = "Turn it on to see the list. Your name in the game and your points are then public.";
        else if (bNoAnswer)
            Note = TFPracticeBoardView::Trouble(0);
        else if (bAsking || !bFits)
            Note = "Loading...";
        else if (!bGood)
            Note = TFPracticeBoardView::Trouble(Now.Code);
        else if (Now.RowNames.Num() == 0)
            Note = "Nobody is on this list yet. Play a run to be the first.";
        else if (Now.Place == 0)
            Note = "You are not on this list yet. Your next run counts.";
        else
            Note = "You: place " + Menu.Number(Now.Place) + " of " + Menu.Number(Now.Total) + " with " + TFPracticeScore::PointsText(Now.Mode, Now.Points) + " points";
        Menu.Put("BoardNote", Note, bGood && Now.Place > 0 ? "Y100" : "W75");
        for (int32 Index = 0; Index < TFPracticeBoard::Rows; Index++)
        {
            FString Row = Menu.Number(Index);
            bool bThere = bGood && Index < Now.RowNames.Num();
            bool bMine = bThere && Now.RowMine[Index];
            bool bRaced = bThere && TFPracticePick::IsPicked(Now.Mode, Now.bRecoil, Now.RowNames[Index]);
            Menu.Paint("BoardRow" + Row + "Back", bRaced ? "Y20" : (bThere && Over("BoardRow" + Row) ? "W25" : (Index % 2 == 0 ? "W5" : "-")), bRaced ? "Y100" : "", "0");
            Menu.Put("BoardPlace" + Row, Menu.Number(Index + 1), bMine ? "Y100" : (bThere ? "W75" : "W25"));
            Menu.Put("BoardName" + Row, bThere ? Now.RowNames[Index] : FString("-"), bMine ? "Y100" : (bThere ? "W100" : "W25"));
            Menu.Put("BoardWith" + Row, bThere ? Now.RowWith[Index] : FString(""), "W50");
            Menu.Put("BoardPoints" + Row, bThere ? TFPracticeScore::PointsText(Now.Mode, Now.RowPoints[Index]) : FString(""), bMine ? "Y100" : "W100");
        }
        Menu.ShowPlain("BoardForget", Over("BoardForget"));
        Menu.Put("BoardForgetText", Forgetting == 1 ? "CLICK AGAIN TO REMOVE THEM" : (Forgetting == 2 ? "REMOVING..." : (Forgetting == 3 ? "REMOVED" : (Forgetting == 4 ? "DID NOT WORK, TRY AGAIN" : "REMOVE MY SCORES"))));
    }

    private bool Over(const FString&in Name) const
    {
        return Hovered >= 0 && ButtonNames[Hovered] == Name;
    }

    private void ShowChoice(const FString&in Name, bool bOn)
    {
        Menu.ShowChoice(Name, bOn, Over(Name));
    }

    private void ShowOptions(int32 First, int32 Last)
    {
        for (int32 Option = First; Option <= Last; Option++)
        {
            for (int32 Index = 0; Index <= TFPracticeSets::Most(Option); Index++)
                ShowChoice("Pick" + Menu.Number(Option) + "_" + Menu.Number(Index), Settings[Option] == Index);
        }
    }

    private void Draw()
    {
        for (int32 Index = 0; Index < 6; Index++)
        {
            FString Tab = "Tab" + Menu.Number(Index);
            Menu.ShowTab(Tab, Page == Index, Over(Tab));
            Menu.ShowArea("Page" + Menu.Number(Index), Page == Index);
        }
        Menu.ShowPlain("Close", Over("Close"));
        // There is only one set of bots, and everybody has to reload in the same way.
        Menu.Put("MenuNote", TFPracticeTrainer::State().Shared.Num() == 0 ? FString("") : "BOTS AND RELOADING: AS " + Link.Partner.ToUpper() + " CHOSE");
        if (Page == 0)
        {
            for (int32 Index = 0; Index < TFPracticeSets::StyleCount; Index++)
                ShowChoice("Style" + Menu.Number(Index), Settings[TFPracticeSets::StyleOption(Index)] == 1);
            int32 Styles = TFPracticeSets::StyleBits(Settings);
            FString Note = "Each bot switches between these every few seconds.";
            if (bLastStyle)
                Note = "At least one has to stay on.";
            else if (Styles == 1)
                Note = "Left and right at a changing rhythm, with a jump now and then.";
            else if (Styles == 2)
                Note = "Strafes and dashes, often with a jump at the end. These bots are always Light.";
            else if (Styles == 4)
                Note = "They run from jump pad to jump pad. You can use the pads too.";
            else if (Styles == 8)
                Note = "They just walk around in long, straight lines. No quick strafes, no jumps.";
            else if (Settings[TFPracticeSets::Dashing] == 1 && Settings[TFPracticeSets::BotClass] != 0)
                Note += " Only Light bots can dash, so at least half of them are Light.";
            Menu.Put("StyleNote", Note);
            for (int32 Index = 0; Index < TFPracticeRamps::Count; Index++)
                ShowChoice("Ramp" + Menu.Number(Index), TFPracticeSets::RampOn(Settings, Index));
            Menu.Put("RampHint", Settings[TFPracticeSets::Pads] == 1 ? "A bot each, padding back and forth." : "Only there while JUMP PADS is on.");
            ShowOptions(0, 5);
            ShowOptions(TFPracticeSets::HeadsOnly, TFPracticeSets::Sky);
            Menu.ShowMain("StartBots", "GO TO THE BOTS", Over("StartBots"));
        }
        else if (Page == 1)
        {
            Menu.Put("RecoilNote", "Weapon: " + TFPracticeGuns::NameOf(Settings[TFPracticeSets::Gun]) + ". Pick another one under WEAPON, or press F6 in the trainer.");
            ShowOptions(6, 8);
            ShowOptions(TFPracticeSets::Target, TFPracticeSets::Slow);
            Menu.ShowMain("StartRecoil", "GO TO THE LANE", Over("StartRecoil"));
        }
        else if (Page == 2)
        {
            for (int32 Gun = 0; Gun < TFPracticeGuns::Count; Gun++)
            {
                FString Name = "Gun" + Menu.Number(Gun);
                Menu.Put(Name + "Text", TFPracticeGuns::NameOf(Gun).ToUpper());
                ShowChoice(Name, Settings[TFPracticeSets::Gun] == Gun);
            }
            Menu.ShowMain("Loadout", TFPracticeLoadout::IsAllowed(Link.Mode) ? "OPEN" : "NOT IN HERE", Over("Loadout"));
        }
        else if (Page == 5)
            DrawBoard();
        else if (Page == 4)
        {
            ShowOptions(TFPracticeSets::Kick, TFPracticeSets::Kick);
            ShowOptions(TFPracticeSets::Pace, TFPracticeSets::Pace);
            ShowOptions(TFPracticeSets::Race, TFPracticeSets::Race);
            for (int32 Index = 0; Index < TFPracticeTracks::Count; Index++)
            {
                FString Row = Menu.Number(Index);
                Menu.Put("TrackBest" + Row, TFPracticeScore::PointsText(TFPracticeTracks::HighGround + Index, TFPracticeScore::BestOfAll(TFPracticeTracks::HighGround + Index, Settings[TFPracticeSets::Kick] == 1)));
                Menu.ShowMain("StartTrack" + Row, IsTaken() ? "TAKEN" : "PLAY", Over("StartTrack" + Row));
            }
        }
        else
        {
            ShowOptions(9, 11);
            ShowOptions(TFPracticeSets::Mute, TFPracticeSets::Mute);
            // 0.35 S, always with two digits.
            int32 Hundredths = Settings[TFPracticeSets::ReloadTime] * 5;
            FString Time = Menu.Number(Hundredths / 100) + "." + (Hundredths % 100 < 10 ? FString("0") : FString("")) + Menu.Number(Hundredths % 100) + " S";
            Menu.Put("TimeValue", Time, Settings[TFPracticeSets::Reload] == 2 ? "Y100" : "W50");
            for (int32 Index = 0; Index < 4; Index++)
                Menu.ShowPlain("Time" + Menu.Number(Index), Over("Time" + Menu.Number(Index)));
            Menu.ShowPlain("Reset", Over("Reset"));
        }
    }

    private void UpdatePartner()
    {
        UTFPracticeTrainerState Now = TFPracticeTrainer::State();
        bool bThere = System::IsValid(Link);
        FString Partner = bThere ? Link.Partner : FString("");
        int32 PartnerMode = bThere && !Partner.IsEmpty() ? Link.PartnerMode : 0;
        FString Rules = bThere ? Link.Rules : FString("");
        Now.Duel = bThere ? String::Conv_StringToInt(Link.Duel.Left(1)) : 0;
        if (Partner == Now.Partner && PartnerMode == Now.PartnerMode && Rules == RulesShown)
            return;
        Now.Partner = Partner;
        Now.PartnerMode = PartnerMode;
        RulesShown = Rules;
        Now.Shared.Empty();
        TArray<int32> Values;
        if (!Rules.IsEmpty() && TFPracticeSets::Read(Rules, Values))
            Now.Shared = Values;
        bRedraw = true;
    }

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Tick(float DeltaTime)
    {
        APlayerController Local = Gameplay::GetPlayerController(0);
        if (!System::IsValid(Local) || !TFPracticeCore::IsHere(Local.GetWorld()))
            return;
        LookUp(Local, DeltaTime);
        TFPracticeLoading::Update(Local, DeltaTime);
        UpdatePartner();
        TFPracticeRamps::ShowBlocks(TFPracticeTrainer::Rules());
        TFPracticeTrainer::State().Mode = System::IsValid(Link) ? Link.Mode : 0;
        TFPracticeTrainer::State().Dummy = System::IsValid(Link) ? Link.Target : nullptr;
        TFPracticeTrainer::State().Others.Empty();
        TFPracticeTracks::UsePlatform(TFPracticeTrainer::State().Mode);
        if (System::IsValid(Link))
        {
            TFPracticeTrainer::State().Downs = Link.Downs;
            TFPracticeTrainer::State().Others.Add(Link.Other1);
            TFPracticeTrainer::State().Others.Add(Link.Other2);
            TFPracticeTrainer::State().Others.Add(Link.Other3);
            TFPracticeTrainer::State().Others.Add(Link.Other4);
        }
        TFPracticeTrainer::State().Link = Link;
        if (!System::IsValid(Link))
        {
            if (bOpen)
                Close(Local);
            return;
        }
        UpdateSettings(DeltaTime);
        UpdateLoadout();
        TFPracticeLoadout::Update_Client(Local, Link, this, float64(DeltaTime));
        UpdateBoard(DeltaTime);
        // Not before the loading screen is gone: the menu takes the mouse, and the game is still
        // changing screens then.
        if (!bWelcomed && TFPracticeLoading::State().bInside && Cast<ADiscoveryCharacter>(Local.GetControlledPawn()) != nullptr)
        {
            Standing += DeltaTime;
            if (Standing > 0.5f)
            {
                bWelcomed = true;
                if (Link.Mode == 0 && !bOpen)
                    Open(Local);
            }
        }
        if (Local.WasInputKeyJustPressed(EKeys::F4))
        {
            bWelcomed = true;
            if (TFPracticeLoadout::CloseMenu())
                bRedraw = true;
            else if (bOpen)
                Close(Local);
            else
                Open(Local);
        }
        else if (bOpen && Local.WasInputKeyJustPressed(EKeys::Escape))
            Close(Local);
        if (Local.WasInputKeyJustPressed(EKeys::F2))
            Start(1);
        else if (Local.WasInputKeyJustPressed(EKeys::F3))
            Start(2);
        else if (!Link.Partner.IsEmpty() && Link.Mode != TFPracticeDuel::Mode && Local.WasInputKeyJustPressed(EKeys::F8))
            Start(TFPracticeDuel::Mode);
        else if ((Link.Mode == 1 || Link.Mode == TFPracticeDuel::Mode) && Local.WasInputKeyJustPressed(EKeys::F5))
            Link.ServerClear();
        else if (Local.WasInputKeyJustPressed(EKeys::F7))
            NextTrack();
        else if (TFPracticeTracks::IsTrack(Link.Mode) && Local.WasInputKeyJustPressed(EKeys::F5))
        {
            UTFPracticeScoreSubsystem Score = UTFPracticeScoreSubsystem::Get();
            if (Score != nullptr)
                Score.Again();
        }
        else if (Link.Mode >= 2 && Local.WasInputKeyJustPressed(EKeys::F6))
        {
            Settings[TFPracticeSets::Gun] = TFPracticeGuns::After(Settings[TFPracticeSets::Gun]);
            Changed();
        }
        UpdateKeys(Local);
        UpdateFacts(Local);
        UpdateDuel(Local);
        UpdateMenu(Local, DeltaTime);
    }
}
