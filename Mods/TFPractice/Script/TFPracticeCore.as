// Practice range for one player. This file runs on the server: what the player is doing, their
// body and gun, and the numbers of the bot practice. The bots themselves: TFPracticeBots.as.

// Only sent to the player: key presses and settings go up, what the screen shows comes down.
class ATFPracticeLink : AActor
{
    // Where the player is: 0 = the hall, 1 = the arena with the bots, 2 = the recoil lane, and from
    // 3 on the scenarios, see TFPracticeTracks.as.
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
            TFPracticeCore::ClearStats();
    }

    // The player shot a bot of a scenario down.
    UFUNCTION(Server, BlueprintCallable)
    void ServerDown(int32 Index, int32 Before)
    {
        if (System::IsServer() && this == TFPracticeCore::State().Link.Get())
            TFPracticeFlock::Down(Index, Before);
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
}

class UTFPracticeCoreState : UObject
{
    FString WorldName;
    TWeakObjectPtr<AController> Player;
    TWeakObjectPtr<ATFPracticeLink> Link;
    TArray<int32> Settings;
    int32 Mode = 0;
    bool bNeedsSpawn = true;
    // Spawn where they stand instead of at the starting place.
    bool bStay = false;
    TArray<FTFPracticeBot> Bots;
    float64 NextBot = 0.0;
    TArray<TWeakObjectPtr<AActor>> Pads;
    // The bot in the recoil lane, see TFPracticeTarget.as.
    TWeakObjectPtr<AController> Target;
    bool bTargetNeedsSpawn = true;
    // It waits in the empty hall, where nobody sees it.
    bool bTargetParked = false;
    // The mode it was made for.
    int32 TargetMode = 2;
    int32 Shots = 0;
    int32 Hits = 0;
    // When the last melee swing that hit a bot began.
    float64 HitSwing = -1.0;
    int32 Heads = 0;
    int32 Kills = 0;
    float64 Damage = 0.0;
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

    int32 Option(int32 Index)
    {
        UTFPracticeCoreState Now = State();
        if (Now.Settings.Num() < TFPracticeSets::Count)
            Now.Settings = TFPracticeSets::Defaults();
        return Now.Settings[Index];
    }

    // The red dot is a little bigger than a head. Far away it grows, or nobody could see it.
    float64 TargetRadius(float64 Distance)
    {
        return FMath::Max(13.0, Distance * 0.0026);
    }

    // What there is to do at this place: 0 = the hall, 1 = the arena, 2 = the lane. All scenarios
    // share a place.
    int32 PlaceOf(const FVector&in Spot, int32 Before)
    {
        if (Spot.Y < TFPracticeTracks::HallFrom)
            return TFPracticeTracks::IsTrack(Before) ? Before : TFPracticeTracks::HighGround;
        // The line to the arena is the middle of the doorway, the one to the lane is where the lane begins.
        int32 Place = Spot.Y > 1600.0 ? 1 : 2;
        float64 Line = Place == 1 ? 220.0 : 0.0;
        // Half a metre of play on both sides, so that it does not flicker for somebody on the line:
        // going in counts later than going out.
        return Spot.X < (Before == Place ? Line - 50.0 : Line + 50.0) ? 0 : Place;
    }

    // Where a player who is taken somewhere arrives. They look along the X axis.
    FVector SpotOf(int32 Mode)
    {
        if (Mode == 1)
            return FVector(900.0, 4400.0, 120.0);
        if (Mode == 2)
            return FVector((Option(TFPracticeSets::Target) == 1 ? TFPracticeTarget::Spot().X : TargetX) - TFPracticeSets::WallDistance(Option(TFPracticeSets::Wall)), 0.0, 120.0);
        if (TFPracticeTracks::IsTrack(Mode))
            return TFPracticeTracks::SpotOf(Mode);
        return FVector(-1700.0, 1400.0, 120.0);
    }

    void ClearStats()
    {
        UTFPracticeCoreState Now = State();
        Now.Shots = 0;
        Now.Hits = 0;
        Now.Heads = 0;
        Now.Kills = 0;
        Now.Damage = 0.0;
    }

    void SetMode(AController From, int32 Wanted)
    {
        UTFPracticeCoreState Now = State();
        if (From == nullptr || From != Now.Player.Get() || Wanted < 1 || (Wanted > 2 && !TFPracticeTracks::IsTrack(Wanted)))
            return;
        Now.Mode = Wanted;
        ClearStats();
        Now.bNeedsSpawn = true;
        Now.bStay = false;
    }

    void SetSettings(AController From, const FString&in Text)
    {
        UTFPracticeCoreState Now = State();
        if (From == nullptr || From != Now.Player.Get())
            return;
        // Fills them in if there are none yet.
        int32 Gun = Option(TFPracticeSets::Gun);
        int32 Spec = Option(TFPracticeSets::Spec);
        int32 Wall = Option(TFPracticeSets::Wall);
        int32 Class = Option(TFPracticeSets::BotClass);
        int32 Styles = TFPracticeSets::StyleBits(Now.Settings);
        if (!TFPracticeSets::Read(Text, Now.Settings))
            return;
        if (Now.Mode == 2 && Wall != Option(TFPracticeSets::Wall))
        {
            Now.bNeedsSpawn = true;
            Now.bStay = false;
        }
        else if (Gun != Option(TFPracticeSets::Gun) || Spec != Option(TFPracticeSets::Spec))
        {
            Now.bStay = Now.bNeedsSpawn ? Now.bStay : true;
            Now.bNeedsSpawn = true;
        }
        if (Class != Option(TFPracticeSets::BotClass) || Styles != TFPracticeSets::StyleBits(Now.Settings))
        {
            for (FTFPracticeBot& Bot : Now.Bots)
                Bot.bNeedsSpawn = true;
        }
    }

    // ---- Bodies ----

    void Equip(AController Controller, EArchetypeSize Size, const FString&in Gun, const FString&in Spec, bool bGadget = false)
    {
        ADiscoveryPlayerState Player = PlayerOf(Controller);
        if (Player == nullptr)
            return;
        FContestantPack Pack = Player.GetSelectedContestantPack();
        if (!Pack.IsPopulated())
            Pack = ContestantPackUtils::CreateEmptyContestantPack(Size);
        Pack.SetArchetype(ContestantPackUtils::GetArchetypeAsset(Size));
        Pack.Deck = ContestantPackUtils::CreateEmptyDeck();
        bool bGiven = false;
        for (FDeckSlot& Slot : Pack.Deck.LoadoutSlots)
        {
            // There are several slots for gadgets, and one is enough.
            if (!bGiven && Slot.SlotItemTypes.Contains(bGadget ? EDiscoveryItemType::Gadget : EDiscoveryItemType::Weapon))
            {
                Slot.ItemCard = TFPracticeGuns::Find(Gun);
                bGiven = true;
            }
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

    void UpdatePlayer()
    {
        UTFPracticeCoreState Now = State();
        AController Player = Now.Player.Get();
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Player))
            return;
        ADiscoveryCharacter Body = BodyOf(Player);
        bool bTrack = TFPracticeTracks::IsTrack(Now.Mode);
        if (!Now.bNeedsSpawn && (Body == nullptr || (bTrack && TFPracticeTracks::IsAstray(Now.Mode, Body.GetActorLocation()))))
        {
            Now.bNeedsSpawn = true;
            Now.bStay = false;
        }
        if (Now.bNeedsSpawn)
        {
            FTransform Spot(FRotator::ZeroRotator, SpotOf(Now.Mode));
            if (Now.bStay && Body != nullptr && !bTrack)
                Spot = FTransform(FRotator(0.0, Player.GetControlRotation().Yaw, 0.0), Body.GetActorLocation());
            int32 Gun = Option(TFPracticeSets::Gun);
            EArchetypeSize Size = TFPracticeGuns::SizeOf(Gun);
            FString Spec = "";
            // In the scenarios nobody moves by themselves.
            if (Size == EArchetypeSize::Light && !bTrack)
                Spec = Option(TFPracticeSets::Spec) == 0 ? "EvasiveDash" : (Option(TFPracticeSets::Spec) == 1 ? "GrappleHook" : "");
            Equip(Player, Size, TFPracticeGuns::Parts(Gun)[0], Spec, TFPracticeGuns::IsGadget(Gun));
            if (Respawn(Player, Spot))
                Now.bNeedsSpawn = false;
            return;
        }
        Now.Mode = PlaceOf(Body.GetActorLocation(), Now.Mode);
        // In the scenarios nobody should have to reload.
        bool bInfinite = bTrack || Option(TFPracticeSets::Reload) == 0;
        if (Body.bInfiniteAmmo != bInfinite)
        {
            Body.bInfiniteAmmo = bInfinite;
            Body.FlushNetDormancy();
            Body.ForceNetUpdate();
        }
    }

    void UpdateLink()
    {
        UTFPracticeCoreState Now = State();
        APlayerController Player = Cast<APlayerController>(Now.Player.Get());
        if (Player == nullptr)
            return;
        ATFPracticeLink Link = Now.Link.Get();
        if (Link == nullptr)
        {
            Link = SpawnActor(ATFPracticeLink, FVector::ZeroVector, FRotator::ZeroRotator, NAME_None, false, Cast<ULevel>(nullptr), Player, Cast<APawn>(nullptr));
            if (Link == nullptr)
                return;
            Link.SetOwner(Player);
            Now.Link = Link;
        }
        FString Stats;
        Stats.Append(Now.Shots);
        Stats += "\t";
        Stats.Append(Now.Hits);
        Stats += "\t";
        Stats.Append(Now.Heads);
        Stats += "\t";
        Stats.Append(Now.Kills);
        Stats += "\t";
        Stats.Append(FMath::RoundToInt(Now.Damage));
        APawn Target = BodyOf(Now.Target.Get());
        FString Downs = TFPracticeFlock::DownsText();
        APawn Other1 = TFPracticeFlock::InPlay(1);
        APawn Other2 = TFPracticeFlock::InPlay(2);
        APawn Other3 = TFPracticeFlock::InPlay(3);
        APawn Other4 = TFPracticeFlock::InPlay(4);
        if (Link.Mode == Now.Mode && Link.Stats == Stats && Link.Target == Target && Link.Downs == Downs
            && Link.Other1 == Other1 && Link.Other2 == Other2 && Link.Other3 == Other3 && Link.Other4 == Other4)
            return;
        Link.Other1 = Other1;
        Link.Other2 = Other2;
        Link.Other3 = Other3;
        Link.Other4 = Other4;
        Link.Downs = Downs;
        Link.Target = Target;
        Link.Mode = Now.Mode;
        Link.Stats = Stats;
        Link.ForceNetUpdate();
    }

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeCoreState Now = State();
        FString WorldName = GameState.GetWorld().GetPathName() + GameState.GetName().ToString();
        if (Now.WorldName != WorldName)
        {
            Now.WorldName = WorldName;
            Now.Player = nullptr;
            Now.Link = nullptr;
            Now.Bots.Empty();
            Now.Pads.Empty();
            Now.Target = nullptr;
            Now.NextBot = 0.0;
        }
        AController Found = nullptr;
        for (AController Controller : GameState.Players)
        {
            ADiscoveryPlayerState Player = PlayerOf(Controller);
            if (Found == nullptr && Player != nullptr && !Player.IsABot() && Player.Squad != nullptr && Player.Squad.ParticipationType == ESquadParticipationType::Playing)
                Found = Controller;
        }
        if (Found != Now.Player.Get())
        {
            if (Now.Link.Get() != nullptr)
                Now.Link.Get().DestroyActor();
            Now.Link = nullptr;
            Now.Player = Found;
            Now.Mode = 0;
            Now.bNeedsSpawn = true;
            Now.bStay = false;
            Now.Settings = TFPracticeSets::Defaults();
            ClearStats();
        }
        TFPracticeTarget::Update(GameState);
        TFPracticeFlock::Update(GameState);
        TFPracticeBots::Update(GameState);
        TFPracticeRamps::Update(GameState);
        Option(0);
        TFPracticeRamps::ShowBlocks(Now.Settings);
        TFPracticeTracks::ShowPlatform(Now.Mode);
        TFPracticeSlow::Update_Server();
        TFPracticeBoard::Update();
        TFPracticeHitreg::Report();
        if (Found == nullptr)
            return;
        UpdatePlayer();
        UpdateLink();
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

    // The menu chooses the gun, so never let the game open its loadout screen.
    //@HookPrefix(UPlayerContestantPackSelectionComponent::SetPlayerPackSelectionMode_Server)
    bool BeforeSetPackSelectionMode(UPlayerContestantPackSelectionComponent __instance, const EContestantPackSelectionMode InMode)
    {
        return InMode == EContestantPackSelectionMode::None || !IsHere(__instance.GetWorld());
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
            if (Shooter.GetController() == nullptr || Shooter.GetController() != State().Player.Get())
                return;
            if (State().Mode == 1)
                State().Shots += RequestParams.OriginAndDirections.Directions.Num();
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
        if (Shooter == nullptr || Cast<ADiscoveryCharacter>(ServerHit.HitResult.GetActor()) == nullptr || !IsHere(Shooter.GetWorld()))
            return;
        UTFPracticeCoreState Now = State();
        if (Shooter.GetController() != nullptr && Shooter.GetController() == Now.Player.Get())
        {
            Now.Hits = FMath::Min(Now.Hits + 1, Now.Shots);
            TFPracticeHitreg::State().Counted++;
        }
    }

    // A melee swing counts as one shot, and as one hit if it reaches a bot. The kick that comes
    // with every gun does not count.
    bool IsPlayerSwing(UItemMeleeSwingComponent Swinging)
    {
        if (Swinging == nullptr || !System::IsServer() || !IsHere(Swinging.GetWorld()))
            return false;
        AItem Item = Cast<AItem>(Swinging.GetOwner());
        if (Item == nullptr || Cast<AQuickMeleeItem>(Item) != nullptr)
            return false;
        APawn Holder = Cast<APawn>(Item.GetOwner());
        return Holder != nullptr && Holder.GetController() != nullptr && Holder.GetController() == State().Player.Get() && State().Mode == 1;
    }

    //@HookPostfix(UItemMeleeSwingComponent::Swing)
    void AfterSwing(UItemMeleeSwingComponent __instance, float64 ___CurrentSwingStartTime)
    {
        // The game sets the time only if it lets the swing begin.
        if (___CurrentSwingStartTime == Gameplay::GetTimeSeconds() && IsPlayerSwing(__instance))
            State().Shots++;
    }

    //@HookPrefix(UItemMeleeSwingComponent::ApplyHit_Server)
    void BeforeMeleeHit(UItemMeleeSwingComponent __instance, const FMeleeHitRequest&inout HitRequest, float64 ___CurrentSwingStartTime)
    {
        UTFPracticeCoreState Now = State();
        if (Cast<ADiscoveryCharacter>(HitRequest.Hit.Actor) == nullptr || Now.HitSwing == ___CurrentSwingStartTime || !IsPlayerSwing(__instance))
            return;
        Now.HitSwing = ___CurrentSwingStartTime;
        // A hit can be handled just before its swing is counted.
        Now.Hits++;
    }

    //@HookPostfix(UHealthComponent::OnTakeDamageEvent_Server)
    void AfterDamage(UHealthComponent __instance, const FDiscoveryDamageTakenData&inout DamageTaken)
    {
        ADiscoveryCharacter Victim = Cast<ADiscoveryCharacter>(__instance.GetOwner());
        if (Victim == nullptr || !IsHere(Victim.GetWorld()))
            return;
        UTFPracticeCoreState Now = State();
        AController Attacker = InstigatorUtilities::GetController(DamageTaken.InstigatorData);
        float64 Damage = float64(DamageTaken.GetActualDamage());
        if (Attacker == nullptr || Attacker != Now.Player.Get() || Victim.GetController() == Attacker || TFPracticeTarget::IsTarget(Victim.GetController()) || Damage <= 0.0)
            return;
        Now.Damage += Damage;
        if (DamageTaken.AffectedBoneName == n"Head")
            Now.Heads++;
        if (DamageTaken.CurrentHealth <= 0.0f)
            Now.Kills++;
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
        if (Victim.GetController() == State().Player.Get())
            return Option(TFPracticeSets::OwnHealth) != 0;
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
