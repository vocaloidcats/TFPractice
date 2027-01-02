// Practice range for one player, or two. This file runs on the server: who is here, what they are doing,
// their bodies and guns, and the numbers of the bot practice. The bots themselves: TFPracticeBots.as, the
// room for fights between the two: TFPracticeDuel.as.

// Everybody has their own, and nobody else gets it: key presses and settings go up, what the screen shows comes down.
class ATFPracticeLink : AActor
{
    // Where the player is: 0 = the hall, 1 = the arena with the bots, 2 = the recoil lane, from 3 on
    // the scenarios, see TFPracticeTracks.as, and 10 = the room for fights, see TFPracticeDuel.as.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    int32 Mode = 0;
    // Shots, hits, headshots, kills, damage, separated by tabs.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Stats;
    // The bot in the recoil lane, if the player wants one, or the one of the scenario.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    APawn Target;
    // The four extra bots of ControlSwitch.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    APawn Other1;
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    APawn Other2;
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    APawn Other3;
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    APawn Other4;
    // How often each of these five was shot down in the scenarios, see TFPracticeFlock.as.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Downs;
    // The last answer of the leaderboard, see TFPracticeBoard.as.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Board;

    // The other player: their name, or nothing if there is nobody, and their Mode.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Partner;
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    int32 PartnerMode = 0;
    // The settings of whoever was here first, for everybody else: there is only one set of bots.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Rules;
    // Came to somebody else's range.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    bool bGuest = false;
    // The game's loadout menu may be open, and what was picked in it, see TFPracticeLoadout.as: the weapon, the
    // ability, then TFPracticeLoadout::Write.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    bool bLoadout = false;
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Loadout;
    // The fight, see TFPracticeDuel::TextFor.
    UPROPERTY(Replicated, BlueprintReadWrite, EditAnywhere)
    FString Duel;

    default
    {
        SetbReplicates(Value: true);
        SetbOnlyRelevantToOwner(true);
        SetbReplicateMovement(false);
    }

    UFUNCTION(Server, BlueprintCallable)
    void ServerMode(int32 Wanted)
    {
        if (System::IsServer())
            TFPracticeCore::SetMode(Cast<AController>(GetOwner()), Wanted);
    }

    UFUNCTION(Server, BlueprintCallable)
    void ServerClear()
    {
        if (System::IsServer())
            TFPracticeCore::Clear(Cast<AController>(GetOwner()));
    }

    // The player shot a bot of a scenario down.
    UFUNCTION(Server, BlueprintCallable)
    void ServerDown(int32 Index, int32 Before)
    {
        if (System::IsServer() && TFPracticeCore::IsInTrack(Cast<AController>(GetOwner())))
            TFPracticeFlock::Down(Index, Before);
    }

    // How much of its life a bot of a scenario has left, in percent.
    UFUNCTION(Server, BlueprintCallable)
    void ServerLeft(int32 Index, int32 Percent)
    {
        if (System::IsServer() && TFPracticeCore::IsInTrack(Cast<AController>(GetOwner())))
            TFPracticeFlock::SetLeft(Index, Percent);
    }

    // Air CELESTIAL starts over with its first bot.
    UFUNCTION(Server, BlueprintCallable)
    void ServerFirst()
    {
        if (System::IsServer() && TFPracticeCore::IsInTrack(Cast<AController>(GetOwner())))
            TFPracticeFlock::First();
    }

    // A finished run in a scenario, times in hundredths of a second.
    UFUNCTION(Server, BlueprintCallable)
    void ServerRun(int32 Track, bool bRecoil, int32 Gun, int32 Input, int32 Points, int32 Fire, int32 On, int32 Head)
    {
        if (TFPracticeBoard::IsFrom(this))
            TFPracticeBoard::AddRun(Track, bRecoil, Gun, Input, Points, Fire, On, Head);
    }

    // Gun -1 is all weapons, Input 0 is mouse and controller.
    UFUNCTION(Server, BlueprintCallable)
    void ServerLook(int32 Track, bool bRecoil, int32 Gun, int32 Input)
    {
        if (TFPracticeBoard::IsFrom(this))
            TFPracticeBoard::Look(Track, bRecoil, Gun, Input);
    }

    UFUNCTION(Server, BlueprintCallable)
    void ServerForget()
    {
        if (TFPracticeBoard::IsFrom(this))
            TFPracticeBoard::Forget();
    }

    // See TFPracticeSets::Write.
    UFUNCTION(Server, BlueprintCallable)
    void ServerSettings(const FString&in Text)
    {
        if (System::IsServer())
            TFPracticeCore::SetSettings(Cast<AController>(GetOwner()), Text);
    }

    // The station, or the button in the menu.
    UFUNCTION(Server, BlueprintCallable)
    void ServerLoadout(bool bOpen)
    {
        if (System::IsServer())
            TFPracticeLoadout::Open(Cast<AController>(GetOwner()), bOpen);
    }

    // What the player picked the last time.
    UFUNCTION(Server, BlueprintCallable)
    void ServerRestore(const FString&in Text)
    {
        if (System::IsServer())
            TFPracticeLoadout::Restore(Cast<AController>(GetOwner()), Text);
    }
}

// Somebody in the range. The numbers are those of the bot practice.
struct FTFPracticePerson
{
    TWeakObjectPtr<AController> Controller;
    TWeakObjectPtr<ATFPracticeLink> Link;
    TArray<int32> Settings;
    int32 Mode = 0;
    bool bNeedsSpawn = true;
    // Spawn where they stand instead of at the starting place.
    bool bStay = false;
    // Chose another gun during a fight, and does not have it yet.
    bool bGunLater = false;
    // Picked at the loadout station.
    FTFPracticeKit Kit;
    // Sky fight: not thrown again before that, see TFPracticeSky.as.
    float64 NextThrow = 0.0;
    // Somebody else was here before them.
    bool bGuest = false;
    int32 Shots = 0;
    int32 Hits = 0;
    // When the last melee swing that hit a bot began.
    float64 HitSwing = -1.0;
    int32 Heads = 0;
    int32 Kills = 0;
    float64 Damage = 0.0;
    // Fights won.
    int32 Won = 0;
}

class UTFPracticeCoreState : UObject
{
    FString WorldName;
    // Whoever was here first comes first. Their settings count for the bots and for reloading.
    TArray<FTFPracticePerson> People;
    // The account of whoever came to the empty range last: it is theirs, also if they come back.
    FString Owner;
    // The settings while nobody is here.
    TArray<int32> Nobody;
    // The class and the styles the bots were made for.
    FString BotLook;
    TArray<FTFPracticeBot> Bots;
    float64 NextBot = 0.0;
    TArray<TWeakObjectPtr<AActor>> Pads;
    // The bot in the recoil lane, see TFPracticeTarget.as.
    TWeakObjectPtr<AController> Target;
    bool bTargetNeedsSpawn = true;
    // It waits in the empty hall, where nobody sees it.
    bool bTargetParked = false;
    // The mode and the speed it was made for.
    int32 TargetMode = 2;
    float64 TargetPace = 1.0;
}

namespace TFPracticeCore
{
    // The range is one long lane, an arena for the bots beside it and a hall in front of both.
    // Keep these in step with make_range.py. The front of the board at the end of the lane:
    const float64 TargetX = 13200.0;
    // Middle of the red dot on it.
    const float64 TargetZ = 165.0;
    // Middle of the arena.
    const FVector Arena(3640.0, 4400.0, 0.0);
    const float64 FallHeight = -800.0;

    UTFPracticeCoreState State()
    {
        return Cast<UTFPracticeCoreState>(UTFPracticeCoreState.GetDefaultObject());
    }

    bool IsHere(const UWorld World)
    {
        return World != nullptr && World.GetPathName().StartsWith("/TFPractice/");
    }

    ADiscoveryPlayerState PlayerOf(const AController Controller)
    {
        return Controller == nullptr ? nullptr : Cast<ADiscoveryPlayerState>(Controller.GetPlayerState());
    }

    // Which of the people this is, or -1: a bot, or nobody.
    int32 IndexOf(const AController Controller)
    {
        TArray<FTFPracticePerson>& People = State().People;
        for (int32 Person = 0; Person < People.Num(); Person++)
        {
            if (Controller != nullptr && People[Person].Controller.Get() == Controller)
                return Person;
        }
        return -1;
    }

    bool IsAnybody()
    {
        return State().People.Num() > 0;
    }

    // Who is in a scenario, or -1. There is only one set of bots for them, so only one person at a time.
    int32 InTrack()
    {
        TArray<FTFPracticePerson>& People = State().People;
        for (int32 Person = 0; Person < People.Num(); Person++)
        {
            if (TFPracticeTracks::IsTrack(People[Person].Mode))
                return Person;
        }
        return -1;
    }

    bool IsInTrack(const AController Controller)
    {
        int32 Person = IndexOf(Controller);
        return Person >= 0 && Person == InTrack();
    }

    // The scenario somebody is in, or 0.
    int32 TrackMode()
    {
        int32 Person = InTrack();
        return Person < 0 ? 0 : State().People[Person].Mode;
    }

    AController TrackPlayer()
    {
        int32 Person = InTrack();
        return Person < 0 ? nullptr : State().People[Person].Controller.Get();
    }

    // The settings that count for the bots and for reloading.
    TArray<int32> Rules()
    {
        UTFPracticeCoreState Now = State();
        if (Now.People.Num() > 0)
            return Now.People[0].Settings;
        if (Now.Nobody.Num() < TFPracticeSets::Count)
            Now.Nobody = TFPracticeSets::Defaults();
        return Now.Nobody;
    }

    // One of those.
    int32 Option(int32 Index)
    {
        UTFPracticeCoreState Now = State();
        return Now.People.Num() > 0 ? Now.People[0].Settings[Index] : Rules()[Index];
    }

    // Somebody's own setting.
    int32 OptionOf(int32 Person, int32 Index)
    {
        return State().People[Person].Settings[Index];
    }

    // The red dot is a little bigger than a head. Far away it grows, or nobody could see it.
    float64 TargetRadius(float64 Distance)
    {
        return FMath::Max(13.0, Distance * 0.0026);
    }

    // What there is to do at this place: 0 = the hall, 1 = the arena, 2 = the lane, 10 = the room for fights.
    // All scenarios share a place.
    int32 PlaceOf(const FVector&in Spot, int32 Before)
    {
        if (Spot.Y < TFPracticeTracks::HallFrom)
            return TFPracticeTracks::IsTrack(Before) ? Before : TFPracticeTracks::HighGround;
        // Behind the hall. Here too the line is the middle of the doorway, with half a metre of play.
        if (Spot.X < 220.0 && Spot.Y > (Before == TFPracticeDuel::Mode ? 3770.0 : 3870.0))
            return TFPracticeDuel::Mode;
        // The line to the arena is the middle of the doorway, the one to the lane is where the lane begins.
        int32 Place = Spot.Y > 1600.0 ? 1 : 2;
        float64 Line = Place == 1 ? 220.0 : 0.0;
        // Half a metre of play on both sides, so that it does not flicker for somebody on the line:
        // going in counts later than going out.
        return Spot.X < (Before == Place ? Line - 50.0 : Line + 50.0) ? 0 : Place;
    }

    // Where a player who is taken somewhere arrives. They look along the X axis, except in the room for fights.
    FVector SpotOf(int32 Person, int32 Mode)
    {
        if (TFPracticeTracks::IsTrack(Mode))
            return TFPracticeTracks::SpotOf(Mode);
        if (Mode == TFPracticeDuel::Mode)
            return TFPracticeDuel::Spot(TFPracticeDuel::SideOf(Person));
        FVector Spot(-1700.0, 1400.0, 120.0);
        if (Mode == 1)
            Spot = FVector(900.0, 4400.0, 120.0);
        else if (Mode == 2)
            Spot = FVector((OptionOf(Person, TFPracticeSets::Target) == 1 ? TFPracticeTarget::Spot().X : TargetX) - TFPracticeSets::WallDistance(OptionOf(Person, TFPracticeSets::Wall)), 0.0, 120.0);
        // Not into somebody who stands there already.
        for (int32 Other = 0; Other < State().People.Num(); Other++)
        {
            ADiscoveryCharacter Body = Other == Person ? nullptr : BodyOf(State().People[Other].Controller.Get());
            if (Body != nullptr && FVector2D(Body.GetActorLocation().X - Spot.X, Body.GetActorLocation().Y - Spot.Y).Size() < 150.0)
                Spot.Y += 200.0;
        }
        return Spot;
    }

    void ClearStats(FTFPracticePerson&inout Person)
    {
        Person.Shots = 0;
        Person.Hits = 0;
        Person.Heads = 0;
        Person.Kills = 0;
        Person.Damage = 0.0;
    }

    // F5: the numbers of the bot practice, or in the room for fights the score of both.
    void Clear(AController From)
    {
        int32 Index = IndexOf(From);
        if (Index < 0)
            return;
        TArray<FTFPracticePerson>& People = State().People;
        ClearStats(People[Index]);
        if (People[Index].Mode != TFPracticeDuel::Mode)
            return;
        for (int32 Person = 0; Person < People.Num(); Person++)
            People[Person].Won = 0;
    }

    void SetMode(AController From, int32 Wanted)
    {
        int32 Index = IndexOf(From);
        bool bTrack = TFPracticeTracks::IsTrack(Wanted);
        if (Index < 0 || Wanted < 1 || (Wanted > 2 && !bTrack && Wanted != TFPracticeDuel::Mode))
            return;
        // Somebody else is in there.
        if (bTrack && InTrack() >= 0 && InTrack() != Index)
            return;
        FTFPracticePerson& Person = State().People[Index];
        Person.Mode = Wanted;
        ClearStats(Person);
        Person.bNeedsSpawn = true;
        Person.bStay = false;
    }

    void SetSettings(AController From, const FString&in Text)
    {
        int32 Index = IndexOf(From);
        if (Index < 0)
            return;
        FTFPracticePerson& Person = State().People[Index];
        int32 Gun = OptionOf(Index, TFPracticeSets::Gun);
        int32 Spec = OptionOf(Index, TFPracticeSets::Spec);
        int32 Wall = OptionOf(Index, TFPracticeSets::Wall);
        int32 Pace = OptionOf(Index, TFPracticeSets::Pace);
        if (!TFPracticeSets::Read(Text, Person.Settings))
            return;
        if (Spec != OptionOf(Index, TFPracticeSets::Spec))
            TFPracticeLoadout::SetSpec(Person, OptionOf(Index, TFPracticeSets::Spec));
        bool bPlace = Person.Mode == 2 && Wall != OptionOf(Index, TFPracticeSets::Wall);
        // The player's flight in UnderTrack has to begin anew with another speed.
        if (bPlace || (TFPracticeTracks::IsTrack(Person.Mode) && Pace != OptionOf(Index, TFPracticeSets::Pace)))
        {
            Person.bNeedsSpawn = true;
            Person.bStay = false;
        }
        else if (Gun != OptionOf(Index, TFPracticeSets::Gun) || Spec != OptionOf(Index, TFPracticeSets::Spec))
            Person.bGunLater = true;
    }

    // ---- Bodies ----

    // For the bots. What the players get: TFPracticeLoadout.as.
    void Equip(AController Controller, EArchetypeSize Size, const FString&in Gun, const FString&in Spec)
    {
        ADiscoveryPlayerState Player = PlayerOf(Controller);
        if (Player == nullptr)
            return;
        FContestantPack Pack = Player.GetSelectedContestantPack();
        if (!Pack.IsPopulated())
            Pack = ContestantPackUtils::CreateEmptyContestantPack(Size);
        Pack.SetArchetype(ContestantPackUtils::GetArchetypeAsset(Size));
        Pack.Deck = ContestantPackUtils::CreateEmptyDeck();
        for (FDeckSlot& Slot : Pack.Deck.LoadoutSlots)
        {
            if (Slot.SlotItemTypes.Contains(EDiscoveryItemType::Weapon))
                Slot.ItemCard = TFPracticeGuns::Find(Gun);
            else if (Slot.SlotItemTypes.Contains(EDiscoveryItemType::Skill) && !Spec.IsEmpty())
                Slot.ItemCard = TFPracticeGuns::Find(Spec);
        }
        Player.PlayerPackSelectionComponent.SetPlayerPackSelectionMode_Server(EContestantPackSelectionMode::None);
        Player.SetContestantPack_Server(Pack, false, true);
    }

    bool Respawn(AController Controller, const FTransform&in Spot)
    {
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Controller == nullptr || Respawns == nullptr || Respawns.HasRequestForPlayer(Controller))
            return false;
        APawn Old = Controller.GetControlledPawn();
        if (Old != nullptr)
        {
            DiscoveryPawnManager::DeactivatePawn(Controller, Old);
            Controller.UnPossess();
        }
        Respawns.RestartPlayerAtTransform(Controller, Spot);
        return true;
    }

    // Alive and not fallen out of the range.
    ADiscoveryCharacter BodyOf(const AController Controller)
    {
        ADiscoveryCharacter Body = Controller == nullptr ? nullptr : Cast<ADiscoveryCharacter>(Controller.GetControlledPawn());
        if (Body == nullptr || !Health::IsAlive(Body) || Body.GetActorLocation().Z < FallHeight)
            return nullptr;
        return Body;
    }

    void Keep(ADiscoveryCharacter Body, const FName&in Name, float64 Value)
    {
        float64 Now = float64(Body.AbilitySystem.GetAttributeBaseValue(UDiscoveryCharacterAttributeSet, Name, 0.0f));
        if (FMath::Abs(Now - Value) <= 0.001)
            return;
        Body.AbilitySystem.TrySetAttributeBaseValue(UDiscoveryCharacterAttributeSet, Name, float32(Value));
        Body.AbilitySystem.SetReplicationKeyDirty();
    }

    void UpdatePlayer(int32 Index)
    {
        FTFPracticePerson& Person = State().People[Index];
        AController Player = Person.Controller.Get();
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Player))
            return;
        ADiscoveryCharacter Body = BodyOf(Player);
        bool bTrack = TFPracticeTracks::IsTrack(Person.Mode);
        if (!Person.bNeedsSpawn && (Body == nullptr || (bTrack && TFPracticeTracks::IsAstray(Person.Mode, Body.GetActorLocation()))))
        {
            // The round is decided, and the next one brings both back.
            if (TFPracticeDuel::IsOver(Player))
                return;
            Person.bNeedsSpawn = true;
            Person.bStay = false;
        }
        // In a fight another gun comes with the next round.
        if (Person.bGunLater && !Person.bNeedsSpawn && !TFPracticeDuel::IsIn(Player))
        {
            Person.bNeedsSpawn = true;
            Person.bStay = true;
        }
        if (Person.bNeedsSpawn)
        {
            FTransform Spot(Person.Mode == TFPracticeDuel::Mode ? TFPracticeDuel::Look(TFPracticeDuel::SideOf(Index)) : FRotator::ZeroRotator, SpotOf(Index, Person.Mode));
            if (Person.bStay && Body != nullptr && !bTrack)
                Spot = FTransform(FRotator(0.0, Player.GetControlRotation().Yaw, 0.0), Body.GetActorLocation());
            TFPracticeLoadout::SetOpen(Person, false);
            TFPracticeLoadout::Equip(Person);
            if (Respawn(Player, Spot))
            {
                Person.bNeedsSpawn = false;
                Person.bGunLater = false;
            }
            return;
        }
        bool bFought = Person.Mode == TFPracticeDuel::Mode;
        Person.Mode = PlaceOf(Body.GetActorLocation(), Person.Mode);
        // There are no gadgets in the room for fights. Outside they get them back.
        if (bFought && Person.Mode != TFPracticeDuel::Mode && TFPracticeLoadout::HasPicked(Person))
            Person.bGunLater = true;
        TFPracticeSky::Update(Person, Body, OptionOf(Index, TFPracticeSets::Sky) == 1);
        bool bFight = TFPracticeDuel::IsIn(Player);
        // What is left of a fight.
        if (!bFight && OptionOf(Index, TFPracticeSets::OwnHealth) == 0 && Body.HealthComponent.GetHealth() < Body.HealthComponent.GetMaxHealth())
            Body.HealthComponent.SetHealth(float64(Body.HealthComponent.GetMaxHealth()));
        // In the scenarios nobody should have to reload, and in a fight everybody.
        bool bInfinite = bTrack || (!bFight && Option(TFPracticeSets::Reload) == 0);
        if (Body.bInfiniteAmmo != bInfinite)
        {
            Body.bInfiniteAmmo = bInfinite;
            Body.FlushNetDormancy();
            Body.ForceNetUpdate();
        }
    }

    void UpdateLink(int32 Index)
    {
        UTFPracticeCoreState Now = State();
        FTFPracticePerson& Person = Now.People[Index];
        APlayerController Player = Cast<APlayerController>(Person.Controller.Get());
        if (Player == nullptr)
            return;
        ATFPracticeLink Link = Person.Link.Get();
        if (Link == nullptr)
        {
            Link = SpawnActor(ATFPracticeLink, FVector::ZeroVector, FRotator::ZeroRotator, NAME_None, false, Cast<ULevel>(nullptr), Player, Cast<APawn>(nullptr));
            if (Link == nullptr)
                return;
            Link.SetOwner(Player);
            Person.Link = Link;
        }
        FString Stats;
        Stats.Append(Person.Shots);
        Stats += "\t";
        Stats.Append(Person.Hits);
        Stats += "\t";
        Stats.Append(Person.Heads);
        Stats += "\t";
        Stats.Append(Person.Kills);
        Stats += "\t";
        Stats.Append(FMath::RoundToInt(Person.Damage));
        // Only for those it stands there for.
        APawn Target = TFPracticeTarget::Job() == Person.Mode ? BodyOf(Now.Target.Get()) : nullptr;
        FString Downs = TFPracticeFlock::DownsText();
        APawn Other1 = TFPracticeFlock::InPlay(1);
        APawn Other2 = TFPracticeFlock::InPlay(2);
        APawn Other3 = TFPracticeFlock::InPlay(3);
        APawn Other4 = TFPracticeFlock::InPlay(4);
        FString Partner;
        int32 PartnerMode = 0;
        if (Now.People.Num() > 1)
        {
            FTFPracticePerson& Other = Now.People[Index == 0 ? 1 : 0];
            ADiscoveryPlayerState Shown = PlayerOf(Other.Controller.Get());
            Partner = Shown == nullptr ? FString("") : Shown.GetPlayerName().Left(24);
            if (Partner.IsEmpty())
                Partner = "Player 2";
            PartnerMode = Other.Mode;
        }
        FString Shared = Index == 0 ? FString("") : TFPracticeSets::Write(Now.People[0].Settings);
        FString Duel = TFPracticeDuel::TextFor(Index);
        FString Loadout;
        if (Person.Kit.Count > 0)
        {
            Loadout.Append(OptionOf(Index, TFPracticeSets::Gun));
            Loadout += "\n";
            Loadout.Append(OptionOf(Index, TFPracticeSets::Spec));
            Loadout += "\n" + TFPracticeLoadout::Write(Person.Kit);
        }
        if (Link.Mode == Person.Mode && Link.Stats == Stats && Link.Target == Target && Link.Downs == Downs
            && Link.Other1 == Other1 && Link.Other2 == Other2 && Link.Other3 == Other3 && Link.Other4 == Other4
            && Link.Partner == Partner && Link.PartnerMode == PartnerMode && Link.Rules == Shared && Link.bGuest == Person.bGuest && Link.Duel == Duel
            && Link.bLoadout == Person.Kit.bOpen && Link.Loadout == Loadout)
            return;
        Link.Other1 = Other1;
        Link.Other2 = Other2;
        Link.Other3 = Other3;
        Link.Other4 = Other4;
        Link.Downs = Downs;
        Link.Target = Target;
        Link.Mode = Person.Mode;
        Link.Stats = Stats;
        Link.Partner = Partner;
        Link.PartnerMode = PartnerMode;
        Link.Rules = Shared;
        Link.bGuest = Person.bGuest;
        Link.Duel = Duel;
        Link.bLoadout = Person.Kit.bOpen;
        Link.Loadout = Loadout;
        Link.ForceNetUpdate();
    }

    // Who came and who left.
    void UpdatePeople(ADiscoveryGameState GameState)
    {
        TArray<FTFPracticePerson>& People = State().People;
        TArray<AController> Here;
        for (AController Controller : GameState.Players)
        {
            ADiscoveryPlayerState Player = PlayerOf(Controller);
            if (Player != nullptr && !Player.IsABot() && Player.Squad != nullptr && Player.Squad.ParticipationType == ESquadParticipationType::Playing)
                Here.Add(Controller);
        }
        for (int32 Person = People.Num() - 1; Person >= 0; Person--)
        {
            AController Controller = People[Person].Controller.Get();
            if (Controller != nullptr && Here.Contains(Controller))
                continue;
            if (People[Person].Link.Get() != nullptr)
                People[Person].Link.Get().DestroyActor();
            People.RemoveAt(Person);
            // The next one to come starts at 0 : 0.
            for (FTFPracticePerson& Left : People)
                Left.Won = 0;
        }
        for (AController Controller : Here)
        {
            if (IndexOf(Controller) >= 0)
                continue;
            FTFPracticePerson Fresh;
            Fresh.Controller = Controller;
            Fresh.Settings = TFPracticeSets::Defaults();
            for (int32 Class = 0; Class < 3; Class++)
                Fresh.Kit.Decks.Add("");
            // After a crash the game keeps somebody here for a while, and they come back next to themselves.
            FString Account = PersistenceHelper::GetPlayerNetIdString(PlayerOf(Controller));
            if (People.Num() == 0)
                State().Owner = Account;
            Fresh.bGuest = People.Num() > 0 && (Account.IsEmpty() || Account != State().Owner);
            People.Add(Fresh);
        }
    }

    // Another class or other styles in the menu, or somebody else's menu counts now: they come anew.
    void UpdateBotLook()
    {
        UTFPracticeCoreState Now = State();
        FString Look;
        Look.Append(TFPracticeSets::StyleBits(Rules()));
        Look += " ";
        Look.Append(Option(TFPracticeSets::BotClass));
        if (Look == Now.BotLook)
            return;
        Now.BotLook = Look;
        for (FTFPracticeBot& Bot : Now.Bots)
            Bot.bNeedsSpawn = true;
    }

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeCoreState Now = State();
        FString WorldName = GameState.GetWorld().GetPathName() + GameState.GetName().ToString();
        if (Now.WorldName != WorldName)
        {
            Now.WorldName = WorldName;
            Now.People.Empty();
            TFPracticeDuel::Reset();
            Now.Bots.Empty();
            Now.Pads.Empty();
            Now.Target = nullptr;
            Now.NextBot = 0.0;
        }
        UpdatePeople(GameState);
        TFPracticeLoadout::Update(GameState, WorldName);
        UpdateBotLook();
        TFPracticeDuel::Update();
        TFPracticeTarget::Update(GameState);
        TFPracticeFlock::Update(GameState);
        TFPracticeBots::Update(GameState);
        TFPracticeRamps::Update(GameState);
        TFPracticeRamps::ShowBlocks(Rules());
        TFPracticeTracks::UsePlatform(TrackMode());
        TFPracticeSlow::Update_Server();
        TFPracticeBoard::Update();
        TFPracticeHitreg::Report();
        for (int32 Person = 0; Person < Now.People.Num(); Person++)
        {
            UpdatePlayer(Person);
            UpdateLink(Person);
        }
    }

    // Replaces the Development mode's own loop.
    //@HookPrefix(UDevelopmentGameplayState::Tick)
    bool BeforeGameplayTick(ADiscoveryGameState ___GameState, ADiscoveryGameMode ___GameMode)
    {
        if (___GameState == nullptr || !IsHere(___GameState.GetWorld()))
            return true;
        if (___GameMode != nullptr && ___GameMode.GameModeSettings != nullptr)
        {
            ___GameMode.GameModeSettings.bUseKillcam = false;
            ___GameMode.GameModeSettings.bEnableRespawnStatues = false;
            ___GameMode.GameModeSettings.bExecuteBackfillFlowIfGameIsInProgress = false;
        }
        Update(___GameState);
        return false;
    }

    //@HookPrefix(UDevelopmentGameplayState::HandleKillCamEnded)
    bool BeforeKillCamEnded(ADiscoveryGameState ___GameState)
    {
        return ___GameState == nullptr || !IsHere(___GameState.GetWorld());
    }

    // The range hands out the guns, so the game opens its loadout screen only for TFPracticeLoadout.as.
    //@HookPrefix(UPlayerContestantPackSelectionComponent::SetPlayerPackSelectionMode_Server)
    bool BeforeSetPackSelectionMode(UPlayerContestantPackSelectionComponent __instance, const EContestantPackSelectionMode InMode)
    {
        return InMode == EContestantPackSelectionMode::None || TFPracticeLoadout::State().bGiving || !IsHere(__instance.GetWorld());
    }

    // ---- Shots, hits and damage ----

    //@HookPostfix(ABallisticSystem::RegisterProjectile)
    void AfterShot(const FBallisticSpawnRequestParams&inout RequestParams)
    {
        APawn Shooter = Cast<APawn>(RequestParams.InstigatorData.GetInstigator());
        if (Shooter == nullptr || !IsHere(Shooter.GetWorld()))
            return;
        if (System::IsServer())
        {
            int32 Person = IndexOf(Shooter.GetController());
            if (Person < 0)
                return;
            if (State().People[Person].Mode == 1)
                State().People[Person].Shots += RequestParams.OriginAndDirections.Directions.Num();
            else
                TFPracticeSlow::Fired(Shooter);
        }
        else if (Shooter.IsLocallyControlled())
        {
            TFPracticeTrainer::AddShot(RequestParams.OriginAndDirections);
            TFPracticeSlow::Fired(Shooter);
        }
    }

    // On the shooter's own PC, for every bullet that lands.
    //@HookPrefix(ABallisticSystem::ApplyImpact_Client)
    void BeforeImpact(ABallisticSystem __instance, const FBallisticProjectileData&inout ProjectileData, const FBallisticMovementHitResult&inout ProjectileHit)
    {
        if (ProjectileData.ProjectileType == EBallisticProjectileType::Owning && IsHere(__instance.GetWorld()))
            TFPracticeTrainer::Landed(ProjectileHit.HitResult.ImpactPoint);
    }

    //@HookPrefix(ABallisticSystem::HitBehaviour_Server)
    void BeforeHit(const FBallisticServerHitResult&inout ServerHit)
    {
        APawn Shooter = Cast<APawn>(ServerHit.ProjectileData.InstigatorData.GetInstigator());
        ADiscoveryCharacter Hit = Cast<ADiscoveryCharacter>(ServerHit.HitResult.GetActor());
        // Only bots count, not the other player.
        if (Shooter == nullptr || Hit == nullptr || !IsHere(Shooter.GetWorld()) || IndexOf(Hit.GetController()) >= 0)
            return;
        int32 Index = IndexOf(Shooter.GetController());
        if (Index >= 0)
        {
            FTFPracticePerson& Person = State().People[Index];
            Person.Hits = FMath::Min(Person.Hits + 1, Person.Shots);
            TFPracticeHitreg::State().Counted++;
        }
    }

    // A melee swing counts as one shot, and as one hit if it reaches a bot. The kick that comes
    // with every gun does not count. Whose it is, or -1.
    int32 SwingOf(UItemMeleeSwingComponent Swinging)
    {
        if (Swinging == nullptr || !System::IsServer() || !IsHere(Swinging.GetWorld()))
            return -1;
        AItem Item = Cast<AItem>(Swinging.GetOwner());
        if (Item == nullptr || Cast<AQuickMeleeItem>(Item) != nullptr)
            return -1;
        APawn Holder = Cast<APawn>(Item.GetOwner());
        int32 Person = Holder == nullptr ? -1 : IndexOf(Holder.GetController());
        return Person >= 0 && State().People[Person].Mode == 1 ? Person : -1;
    }

    //@HookPostfix(UItemMeleeSwingComponent::Swing)
    void AfterSwing(UItemMeleeSwingComponent __instance, float64 ___CurrentSwingStartTime)
    {
        // The game sets the time only if it lets the swing begin.
        int32 Person = ___CurrentSwingStartTime == Gameplay::GetTimeSeconds() ? SwingOf(__instance) : -1;
        if (Person >= 0)
            State().People[Person].Shots++;
    }

    //@HookPrefix(UItemMeleeSwingComponent::ApplyHit_Server)
    void BeforeMeleeHit(UItemMeleeSwingComponent __instance, const FMeleeHitRequest&inout HitRequest, float64 ___CurrentSwingStartTime)
    {
        ADiscoveryCharacter Hit = Cast<ADiscoveryCharacter>(HitRequest.Hit.Actor);
        int32 Index = Hit == nullptr || IndexOf(Hit.GetController()) >= 0 ? -1 : SwingOf(__instance);
        if (Index < 0 || State().People[Index].HitSwing == ___CurrentSwingStartTime)
            return;
        State().People[Index].HitSwing = ___CurrentSwingStartTime;
        // A hit can be handled just before its swing is counted.
        State().People[Index].Hits++;
    }

    //@HookPostfix(UHealthComponent::OnTakeDamageEvent_Server)
    void AfterDamage(UHealthComponent __instance, const FDiscoveryDamageTakenData&inout DamageTaken)
    {
        ADiscoveryCharacter Victim = Cast<ADiscoveryCharacter>(__instance.GetOwner());
        if (Victim == nullptr || !IsHere(Victim.GetWorld()))
            return;
        int32 Index = IndexOf(InstigatorUtilities::GetController(DamageTaken.InstigatorData));
        float64 Damage = float64(DamageTaken.GetActualDamage());
        if (Index < 0 || IndexOf(Victim.GetController()) >= 0 || TFPracticeTarget::IsTarget(Victim.GetController()) || Damage <= 0.0)
            return;
        FTFPracticePerson& Person = State().People[Index];
        Person.Damage += Damage;
        if (DamageTaken.AffectedBoneName == n"Head")
            Person.Heads++;
        if (DamageTaken.CurrentHealth <= 0.0f)
            Person.Kills++;
    }

    // Bullets, arrows and single pellets that hit anything but the head. Melee weapons, fire and explosions have no
    // headshots in the game, so they are never one.
    bool IsBodyShot(const FDiscoveryDamageTakenData&in DamageTaken, int32 Gun)
    {
        UClass Kind = DamageTaken.DamageExecution.TargetType.Get();
        // The Cerberus also sets on fire what it hits, and the fire does not know where that was.
        if (Kind == nullptr)
            return TFPracticeGuns::NameOf(Gun).StartsWith("Cerberus");
        return Cast<UDiscoveryHitscanTargetType>(Kind.GetDefaultObject()) != nullptr
            && DamageTaken.AffectedBoneName != n"Head" && DamageTaken.AffectedBoneName != NAME_None;
    }

    //@HookPrefix(UHealthComponent::ApplyDamage)
    bool BeforeApplyDamage(UHealthComponent __instance, FDiscoveryDamageTakenData&inout DamageTaken)
    {
        AActor Owner = __instance.GetOwner();
        if (Owner == nullptr || !IsHere(Owner.GetWorld()))
            return true;
        // The jump pads cannot be shot away.
        if (Cast<AJumpPad>(Owner) != nullptr)
            return false;
        ADiscoveryCharacter Victim = Cast<ADiscoveryCharacter>(Owner);
        if (Victim == nullptr || Victim.GetController() == nullptr)
            return true;
        int32 Person = IndexOf(Victim.GetController());
        if (Person >= 0)
        {
            AController Attacker = InstigatorUtilities::GetController(DamageTaken.InstigatorData);
            // The two can only hurt each other in a fight, and not before it has begun.
            if (IndexOf(Attacker) >= 0 && Attacker != Victim.GetController())
                return TFPracticeDuel::IsLive(Attacker) && TFPracticeDuel::IsLive(Victim.GetController());
            return TFPracticeDuel::IsIn(Victim.GetController()) ? TFPracticeDuel::IsLive(Victim.GetController()) : OptionOf(Person, TFPracticeSets::OwnHealth) != 0;
        }
        // Headshots only, if the menu says so.
        if (Option(TFPracticeSets::HeadsOnly) == 1)
        {
            int32 Shooter = IndexOf(InstigatorUtilities::GetController(DamageTaken.InstigatorData));
            if (Shooter >= 0 && State().People[Shooter].Mode < 2 && IsBodyShot(DamageTaken, OptionOf(Shooter, TFPracticeSets::Gun)))
                return false;
        }
        // A target with little left would only take a scratch, and that gives no hit marker. The next tick puts it right.
        if (TFPracticeTarget::IsTarget(Victim.GetController()) && __instance.GetHealth() <= DamageTaken.TotalDamageDealt + 1.0f)
            __instance.SetHealth(float64(__instance.GetMaxHealth()));
        // Unlimited health: it shows and counts, but never kills. The next tick heals it.
        if (Option(TFPracticeSets::BotHealth) == 2 || TFPracticeTarget::IsTarget(Victim.GetController()))
            DamageTaken.TotalDamageDealt = FMath::Min(DamageTaken.TotalDamageDealt, FMath::Max(0.0f, __instance.GetHealth() - 1.0f));
        return true;
    }

    //@HookPrefix(ADiscoveryGameMode::ApplySpawnInvulnerability)
    bool BeforeSpawnInvulnerability(ADiscoveryCharacter Character)
    {
        return Character == nullptr || !IsHere(Character.GetWorld());
    }

    // ---- Leaving and coming back ----

    // The game kills the body of a player who leaves, which BeforeApplyDamage stops. Take it away.
    //@HookPrefix(ADiscoveryGameMode::OnLogout)
    void BeforeLogout(ADiscoveryGameMode __instance, AController Controller)
    {
        if (Controller == nullptr || !IsHere(__instance.GetWorld()) || __instance.GetWorld().IsTearingDown())
            return;
        ADiscoveryPlayerState Player = PlayerOf(Controller);
        APawn Body = Controller.GetControlledPawn();
        if (Body == nullptr && Player != nullptr)
            Body = Player.GetDiscoveryCharacter();
        if (Body == nullptr)
            return;
        if (Controller.GetControlledPawn() != nullptr)
            Controller.UnPossess();
        Body.DestroyActor();
    }

    // The game would hand that body back to a player who returns, who then never finishes loading.
    //@HookPrefix(UPawnManagerComponent::HandlePlayerConnection)
    void BeforeReconnect(UPawnManagerComponent __instance, AController Controller, TMap<APlayerState, FControllerPawnData>&inout ___PawnMappings)
    {
        if (Controller == nullptr || !IsHere(__instance.GetWorld()))
            return;
        APlayerState Player = Controller.GetPlayerState();
        if (Player == nullptr || !___PawnMappings.Contains(Player))
            return;
        bool bDeleted = false;
        for (TMapIterator<FGameplayTag, UManagedPawnComponent>& Entry : ___PawnMappings[Player].Pawns)
        {
            UManagedPawnComponent Managed = Entry.GetValue();
            if (!System::IsValid(Managed) || !System::IsValid(Managed.GetPawn()))
                bDeleted = true;
        }
        if (bDeleted)
            ___PawnMappings.Remove(Player);
    }

    // ---- The game's own scores say nothing here ----

    //@HookPrefix(UDiscoveryGameplayLoopScreen::OnShowScoreOverlay)
    bool BeforeShowScores(UDiscoveryGameplayLoopScreen __instance)
    {
        return !IsHere(__instance.GetWorld());
    }

    //@HookPostfix(UDiscoveryGameplayLoopScreen::UpdateScoreboard)
    void AfterUpdateScoreboard(UDiscoveryGameplayLoopScreen __instance)
    {
        HideTeamList(__instance);
    }

    //@HookPostfix(UDiscoveryGameplayLoopScreen::ApplyHUDVisibility)
    void AfterApplyHUDVisibility(UDiscoveryGameplayLoopScreen __instance)
    {
        HideTeamList(__instance);
    }

    void HideTeamList(UDiscoveryGameplayLoopScreen Screen)
    {
        if (!IsHere(Screen.GetWorld()))
            return;
        if (Screen.Scoreboard != nullptr)
            Screen.Scoreboard.SetVisibility(ESlateVisibility::Collapsed);
        if (Screen.RetainerBoxScoreboard != nullptr)
            Screen.RetainerBoxScoreboard.SetVisibility(ESlateVisibility::Collapsed);
    }
}
