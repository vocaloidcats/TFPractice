// The room behind the hall where two players can fight each other. As soon as both are in it, a round begins:
// each at one end with full health and their own gun, a short countdown, and whoever is left standing gets a
// point. Outside of it nobody can hurt anybody. The rounds run on the server.

// Only weak pointers and numbers: this is kept on the class default object.
class UTFPracticeDuelState : UObject
{
    TWeakObjectPtr<AController> First;
    TWeakObjectPtr<AController> Second;
    // Waiting, Ready, Live or Over, see below.
    int32 Stage = 0;
    // When the next one begins.
    float64 Until = 0.0;
    // The ends are changed after every round.
    int32 Round = 0;
    TWeakObjectPtr<AController> Winner;
}

namespace TFPracticeDuel
{
    // What Mode is in here.
    const int32 Mode = 10;
    // Fewer than two are in the room.
    const int32 Waiting = 0;
    // Both come back and wait for the countdown.
    const int32 Ready = 1;
    const int32 Live = 2;
    // Somebody is down.
    const int32 Over = 3;
    const float64 ReadySeconds = 3.0;
    const float64 OverSeconds = 2.0;
    // Middle of the room, on the floor. Keep in step with make_range.py.
    const FVector Middle(-1200.0, 5640.0, 0.0);
    const FVector End(-800.0, -1200.0, 0.0);

    UTFPracticeDuelState State()
    {
        return Cast<UTFPracticeDuelState>(UTFPracticeDuelState.GetDefaultObject());
    }

    void Reset()
    {
        State().First = nullptr;
        State().Second = nullptr;
        State().Winner = nullptr;
        State().Stage = Waiting;
    }

    // Both are in the room. The server and each player's PC know it.
    bool IsOn()
    {
        return (System::IsServer() ? State().Stage : TFPracticeTrainer::State().Duel) != Waiting;
    }

    // ---- On the server: about one of the two ----

    bool IsIn(const AController Controller)
    {
        return Controller != nullptr && State().Stage != Waiting && (Controller == State().First.Get() || Controller == State().Second.Get());
    }

    bool IsLive(const AController Controller)
    {
        return State().Stage == Live && IsIn(Controller);
    }

    bool IsOver(const AController Controller)
    {
        return State().Stage == Over && IsIn(Controller);
    }

    // Nobody moves during the countdown. Asked on both sides, like the scenarios.
    bool MustWait(const ACharacter Body)
    {
        if (Body == nullptr || !TFPracticeCore::IsHere(Body.GetWorld()))
            return false;
        if (System::IsServer())
            return State().Stage == Ready && IsIn(Body.GetController());
        return Body.IsLocallyControlled() && TFPracticeTrainer::State().Duel == Ready && TFPracticeTrainer::State().Mode == Mode;
    }

    int32 SideOf(int32 Person)
    {
        return (Person + State().Round) % 2;
    }

    FVector Spot(int32 Side)
    {
        return Middle + (Side == 0 ? End : -End) + FVector(0.0, 0.0, 120.0);
    }

    // Along the room, not at the block in the middle.
    FRotator Look(int32 Side)
    {
        return FRotator(0.0, Side == 0 ? 90.0 : -90.0, 0.0);
    }

    // ---- The rounds ----

    void Begin(FTFPracticePerson&inout First, FTFPracticePerson&inout Second)
    {
        State().Round++;
        State().Stage = Ready;
        State().Until = Gameplay::GetTimeSeconds() + ReadySeconds;
        First.bNeedsSpawn = true;
        First.bStay = false;
        Second.bNeedsSpawn = true;
        Second.bStay = false;
    }

    // They have their new body.
    bool IsThere(const FTFPracticePerson&in Person)
    {
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        AController Controller = Person.Controller.Get();
        return !Person.bNeedsSpawn && Respawns != nullptr && !Respawns.HasRequestForPlayer(Controller) && TFPracticeCore::BodyOf(Controller) != nullptr;
    }

    void Update()
    {
        UTFPracticeDuelState Now = State();
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        int32 A = -1;
        int32 B = -1;
        for (int32 Person = 0; Person < People.Num(); Person++)
        {
            if (People[Person].Mode != Mode)
                continue;
            if (A < 0)
                A = Person;
            else if (B < 0)
                B = Person;
        }
        if (B < 0)
        {
            Reset();
            return;
        }
        float64 Time = Gameplay::GetTimeSeconds();
        if (Now.Stage == Waiting || People[A].Controller.Get() != Now.First.Get() || People[B].Controller.Get() != Now.Second.Get())
        {
            Now.First = People[A].Controller;
            Now.Second = People[B].Controller;
            Now.Winner = nullptr;
            Begin(People[A], People[B]);
            return;
        }
        bool bThereA = IsThere(People[A]);
        bool bThereB = IsThere(People[B]);
        if (Now.Stage == Ready)
        {
            // Slow to load: the countdown waits for both.
            if (!bThereA || !bThereB)
                Now.Until = Time + ReadySeconds;
            else if (Time >= Now.Until)
                Now.Stage = Live;
        }
        else if (Now.Stage == Live && (!bThereA || !bThereB))
        {
            Now.Stage = Over;
            Now.Until = Time + OverSeconds;
            Now.Winner = nullptr;
            // Both in the same moment: nobody gets the round.
            if (bThereA)
            {
                People[A].Won++;
                Now.Winner = People[A].Controller;
            }
            else if (bThereB)
            {
                People[B].Won++;
                Now.Winner = People[B].Controller;
            }
        }
        else if (Now.Stage == Over && Time >= Now.Until)
            Begin(People[A], People[B]);
    }

    // For the screen: how far it is, own points, the other's points, seconds left until it starts, and how it
    // ended: 0 = nobody won, 1 = this player, 2 = the other one.
    FString TextFor(int32 Person)
    {
        UTFPracticeDuelState Now = State();
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        AController Winner = Now.Winner.Get();
        FString Text;
        Text.Append(Now.Stage);
        Text += "\t";
        Text.Append(People[Person].Won);
        Text += "\t";
        Text.Append(People.Num() < 2 ? 0 : People[Person == 0 ? 1 : 0].Won);
        Text += "\t";
        Text.Append(Now.Stage == Ready ? FMath::Clamp(FMath::CeilToInt(Now.Until - Gameplay::GetTimeSeconds()), 1, 9) : 0);
        Text += "\t";
        Text.Append(Now.Stage != Over || Winner == nullptr ? 0 : (Winner == People[Person].Controller.Get() ? 1 : 2));
        return Text;
    }
}
