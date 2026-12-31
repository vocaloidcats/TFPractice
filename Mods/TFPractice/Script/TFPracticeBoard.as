// The online leaderboards of the scenarios. Only for players who turn them on in the menu: without
// that, nothing is sent and nothing is asked for. The player's own server does the talking, the
// player's screen gets the answer through ATFPracticeLink.Board. The other end is droplet/board.

// What is known about one question while it is on its way. Runs on the server.
class UTFPracticeBoardState : UObject
{
    UEmbarkHttpRequestContainer Request;
    FString WorldName;
    // "run", "top" or "forget"
    FString Kind;
    int32 Mode = 0;
    bool bRecoil = false;
    int32 Gun = -1;
    int32 Input = 0;
    float64 Since = 0.0;
    // The answer, until the next tick takes it.
    bool bAnswered = false;
    int32 Code = 0;
    FString Answer;
    // A finished run that has not arrived yet, and how often it was tried.
    TArray<FEmbarkHttpParameter> Run;
    int32 RunMode = 0;
    bool bRunRecoil = false;
    int32 RunGun = -1;
    int32 RunInput = 0;
    int32 Tries = 0;
    float64 NextTry = 0.0;
    // The list the player wants to see.
    bool bLook = false;
    int32 LookMode = 0;
    bool bLookRecoil = false;
    // -1 = all weapons, and 0 = mouse and controller.
    int32 LookGun = -1;
    int32 LookInput = 0;
    bool bForget = false;
    int32 Count = 0;
    FString Key;

    // The game calls this outside of any world: there, nobody is the server and it is always 0 o'clock.
    // So this only keeps the answer, and Update does the rest.
    UFUNCTION()
    void Done(UEmbarkHttpRequestContainer Asked, const bool bOk, const FString&inout Text)
    {
        if (Asked == nullptr || Asked != Request)
            return;
        bAnswered = true;
        Code = bOk ? Asked.ResponseCode : 0;
        Answer = Text;
    }
}

namespace TFPracticeBoard
{
    const FString Address = "https://duels.froggychair.org/range/v1/";
    const FString File = "board-key.txt";
    const int32 Rows = 10;

    UTFPracticeBoardState State()
    {
        return Cast<UTFPracticeBoardState>(UTFPracticeBoardState.GetDefaultObject());
    }

    FString Digits(int32 Value)
    {
        FString Text;
        Text.Append(Value);
        return Text;
    }

    // A random number that says which entries are this player's. Made up once, and it says nothing about them.
    FString Key()
    {
        UTFPracticeBoardState Now = State();
        if (Now.Key.Len() == 64)
            return Now.Key;
        FString Text;
        if (!RD_ModStorage::ReadText(File, Text) || Text.Len() != 64)
        {
            Text = (FGuid::NewGuid().ToString() + FGuid::NewGuid().ToString()).Replace("-", "");
            RD_ModStorage::WriteText(File, Text);
        }
        Now.Key = Text;
        return Text;
    }

    bool IsOn()
    {
        int32 Person = Owner();
        return Person >= 0 && TFPracticeCore::OptionOf(Person, TFPracticeSets::Online) == 1;
    }

    // The one of whose range this is, or -1. The random number belongs to this PC, so nobody else's runs can go
    // up. Right after coming back they may be here twice for a moment, and then the last one is the real one.
    int32 Owner()
    {
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        for (int32 Person = People.Num() - 1; Person >= 0; Person--)
        {
            if (!People[Person].bGuest)
                return Person;
        }
        return -1;
    }

    ATFPracticeLink Answers()
    {
        int32 Person = System::IsServer() ? Owner() : -1;
        return Person < 0 ? nullptr : TFPracticeCore::State().People[Person].Link.Get();
    }

    bool IsFrom(const AActor Link)
    {
        return Link != nullptr && Link == Answers();
    }

    // ---- What the player's screen asks for ----

    // Times in hundredths of a second.
    void AddRun(int32 Mode, bool bRecoil, int32 Gun, int32 Input, int32 Points, int32 Fire, int32 On, int32 Head)
    {
        int32 Person = Owner();
        if (Person < 0)
            return;
        ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(TFPracticeCore::State().People[Person].Controller.Get());
        // Only at the normal speed.
        if (!IsOn() || TFPracticeCore::OptionOf(Person, TFPracticeSets::Pace) != TFPracticeSets::NormalPace || Player == nullptr || !TFPracticeTracks::IsTrack(Mode) || Gun < 0 || Gun >= TFPracticeGuns::Count || Points <= 0)
            return;
        UTFPracticeBoardState Now = State();
        Now.Run = Start(Mode, bRecoil, TFPracticeGuns::Parts(Gun)[0], TFPracticeScore::InputName(Input));
        Now.Run.Add(HTTP::MakeHttpParameter("name", Player.GetPlayerName().Left(40)));
        Now.Run.Add(HTTP::MakeHttpParameter("points", Digits(Points)));
        Now.Run.Add(HTTP::MakeHttpParameter("fire", Digits(Fire)));
        Now.Run.Add(HTTP::MakeHttpParameter("on", Digits(On)));
        Now.Run.Add(HTTP::MakeHttpParameter("head", Digits(Head)));
        Now.RunMode = Mode;
        Now.bRunRecoil = bRecoil;
        Now.RunGun = Gun;
        Now.RunInput = Input;
        Now.Tries = 0;
        Now.NextTry = 0.0;
    }

    void Look(int32 Mode, bool bRecoil, int32 Gun, int32 Input)
    {
        if (!TFPracticeTracks::IsTrack(Mode))
            return;
        State().bLook = true;
        State().LookMode = Mode;
        State().bLookRecoil = bRecoil;
        State().LookGun = FMath::Clamp(Gun, -1, TFPracticeGuns::Count - 1);
        State().LookInput = Input;
    }

    // Also possible with the leaderboards turned off: it only takes something away.
    void Forget()
    {
        State().bForget = true;
        State().Run.Empty();
    }

    // An empty weapon or input stands for all of them.
    TArray<FEmbarkHttpParameter> Start(int32 Mode, bool bRecoil, const FString&in Gun, const FString&in Input)
    {
        TArray<FEmbarkHttpParameter> Found;
        Found.Add(HTTP::MakeHttpParameter("key", Key()));
        Found.Add(HTTP::MakeHttpParameter("board", TFPracticeTracks::KeyOf(Mode)));
        Found.Add(HTTP::MakeHttpParameter("kick", bRecoil ? "1" : "0"));
        Found.Add(HTTP::MakeHttpParameter("gun", Gun));
        Found.Add(HTTP::MakeHttpParameter("input", Input));
        return Found;
    }

    // ---- Asking, one thing at a time ----

    void Update()
    {
        UTFPracticeBoardState Now = State();
        float64 Time = Gameplay::GetTimeSeconds();
        if (Now.WorldName != TFPracticeCore::State().WorldName)
        {
            Now.WorldName = TFPracticeCore::State().WorldName;
            Now.Request = nullptr;
            Now.Run.Empty();
            Now.bLook = false;
            Now.bForget = false;
        }
        if (Now.Request != nullptr)
        {
            // Without one after this time it never comes.
            if (Now.bAnswered || Time - Now.Since > 10.0)
                Answered(Now.bAnswered ? Now.Code : 0, Now.Answer);
            return;
        }
        if (!IsOn())
        {
            Now.Run.Empty();
            Now.bLook = false;
        }
        if (Now.bForget)
        {
            Now.bForget = false;
            TArray<FEmbarkHttpParameter> Only;
            Only.Add(HTTP::MakeHttpParameter("key", Key()));
            Send("forget", "POST", Only, TFPracticeTracks::HighGround, false, -1, 0, Time);
        }
        else if (Now.Run.Num() > 0 && Time >= Now.NextTry)
        {
            Now.Tries++;
            Send("run", "POST", Now.Run, Now.RunMode, Now.bRunRecoil, Now.RunGun, Now.RunInput, Time);
        }
        else if (Now.bLook)
        {
            Now.bLook = false;
            FString Gun = Now.LookGun < 0 ? FString("") : TFPracticeGuns::Parts(Now.LookGun)[0];
            FString Input = Now.LookInput == TFPracticeScore::Both ? FString("") : TFPracticeScore::InputName(Now.LookInput);
            Send("top", "GET", Start(Now.LookMode, Now.bLookRecoil, Gun, Input), Now.LookMode, Now.bLookRecoil, Now.LookGun, Now.LookInput, Time);
        }
    }

    void Send(const FString&in Kind, const FString&in Way, const TArray<FEmbarkHttpParameter>&in With, int32 Mode, bool bRecoil, int32 Gun, int32 Input, float64 Time)
    {
        UTFPracticeBoardState Now = State();
        Now.Kind = Kind;
        Now.Mode = Mode;
        Now.bRecoil = bRecoil;
        Now.Gun = Gun;
        Now.Input = Input;
        Now.Since = Time;
        Now.bAnswered = false;
        Now.Answer = "";
        Now.Request = HTTP::CreateSimpleHttpRequest(Way, Address + Kind, With);
        if (Now.Request == nullptr)
            return;
        Now.Request.OnHttpRequestCompleted.AddUFunction(Now, n"Done");
        Now.Request.ProcessRequest();
    }

    void Answered(int32 Code, const FString&in Text)
    {
        UTFPracticeBoardState Now = State();
        Now.Request = nullptr;
        bool bGood = Code == 200 && Text.StartsWith("ok") && Text.Len() < 3000;
        if (Now.Kind == "run")
        {
            // Not there right now: twice more. The other answers would stay the same.
            if ((Code == 0 || Code >= 500 || Code == 429) && Now.Tries < 3)
            {
                Now.NextTry = Gameplay::GetTimeSeconds() + 8.0 * float64(Now.Tries);
                return;
            }
            Now.Run.Empty();
        }
        if (!bGood)
            Log("[TFPractice] Leaderboard: " + Now.Kind + " failed, answer " + Digits(Code));
        ATFPracticeLink Link = Answers();
        if (Link == nullptr)
            return;
        Now.Count++;
        // The number makes every answer a new one, even if it says the same.
        Link.Board = Digits(Now.Count) + "\t" + Now.Kind + "\t" + Digits(Now.Mode) + "\t" + (Now.bRecoil ? "1" : "0") + "\t" + Digits(Code) + "\t" + Digits(Now.Gun) + "\t" + Digits(Now.Input) + "\n" + (bGood ? Text : FString(""));
        Link.ForceNetUpdate();
    }
}

// The last answer, taken apart for the screen. On the player's PC.
class UTFPracticeBoardView : UObject
{
    FString Raw;
    FString Kind;
    // How many answers have come. Counted here, because the server starts at 0 again whenever it is restarted.
    int32 Count = 0;
    int32 Mode = 0;
    bool bRecoil = false;
    int32 Gun = -1;
    int32 Input = 0;
    int32 Code = 0;
    // The player's own place, 0 = none, their points, and how many take part.
    int32 Place = 0;
    int32 Points = 0;
    int32 Total = 0;
    TArray<int32> RowPoints;
    TArray<FString> RowNames;
    TArray<bool> RowMine;
    // The weapon and the input of that run, if they are known.
    TArray<FString> RowWith;
}

namespace TFPracticeBoardView
{
    UTFPracticeBoardView State()
    {
        return Cast<UTFPracticeBoardView>(UTFPracticeBoardView.GetDefaultObject());
    }

    // True if there is something new.
    bool Read(const FString&in Raw)
    {
        UTFPracticeBoardView Now = State();
        if (Raw == Now.Raw)
            return false;
        Now.Raw = Raw;
        Now.Place = 0;
        Now.Points = 0;
        Now.Total = 0;
        Now.Mode = 0;
        Now.Code = 0;
        Now.Kind = "";
        Now.RowPoints.Empty();
        Now.RowNames.Empty();
        Now.RowMine.Empty();
        Now.RowWith.Empty();
        TArray<FString> Lines;
        Raw.ParseIntoArray(Lines, "\n", true);
        if (Lines.Num() == 0)
            return true;
        TArray<FString> Head;
        Lines[0].ParseIntoArray(Head, "\t", true);
        if (Head.Num() < 7)
            return true;
        Now.Count++;
        Now.Kind = Head[1];
        Now.Mode = String::Conv_StringToInt(Head[2]);
        Now.bRecoil = Head[3] == "1";
        Now.Code = String::Conv_StringToInt(Head[4]);
        Now.Gun = String::Conv_StringToInt(Head[5]);
        Now.Input = String::Conv_StringToInt(Head[6]);
        for (int32 Index = 2; Index < Lines.Num() && Now.RowNames.Num() < TFPracticeBoard::Rows; Index++)
        {
            TArray<FString> Cells;
            Lines[Index].ParseIntoArray(Cells, "\t", true);
            if (Index == 2 && Cells.Num() == 3)
            {
                Now.Place = String::Conv_StringToInt(Cells[0]);
                Now.Points = String::Conv_StringToInt(Cells[1]);
                Now.Total = String::Conv_StringToInt(Cells[2]);
            }
            else if (Cells.Num() >= 6)
            {
                Now.RowPoints.Add(String::Conv_StringToInt(Cells[1]));
                Now.RowNames.Add(Cells[2].Left(24));
                Now.RowMine.Add(Cells[3] == "1");
                Now.RowWith.Add(With(Cells[4], Cells[5]));
            }
        }
        return true;
    }

    FString With(const FString&in Item, const FString&in Input)
    {
        FString Text;
        for (int32 Gun = 0; Gun < TFPracticeGuns::Count; Gun++)
        {
            if (TFPracticeGuns::Parts(Gun)[0] == Item)
                Text = TFPracticeGuns::NameOf(Gun);
        }
        FString Device = Input == "pad" ? "controller" : (Input == "mnk" ? "mouse" : (Input == "mixed" ? "both" : ""));
        return Text + (Text.IsEmpty() || Device.IsEmpty() ? "" : ", ") + Device;
    }

    // Why there is no list.
    FString Trouble(int32 Code)
    {
        if (Code == 410)
            return "This version of the mod is too old for the leaderboard. Please update it.";
        if (Code == 403)
            return "Your scores are not accepted here any more.";
        if (Code == 429)
            return "Too many questions at once. Try again in a minute.";
        return "The leaderboard does not answer right now. Try again later.";
    }
}
