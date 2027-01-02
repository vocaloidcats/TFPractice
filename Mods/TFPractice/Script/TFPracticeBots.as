// The moving bots. They never shoot. Runs on the server.

struct FTFPracticeBot
{
    TWeakObjectPtr<AController> Controller;
    bool bNeedsSpawn = true;
    float64 SpawnAt = 0.0;
    // What it does right now: 0 = strafing, 1 = dashing, 2 = jump pads, 3 = simple.
    int32 Style = 0;
    float64 StyleUntil = 0.0;
    EArchetypeSize Size = EArchetypeSize::Medium;
    float64 Speed = 1.0;
    float64 SpeedUntil = 0.0;
    float64 Until = 0.0;
    // 1 or -1 across the player's view, 0 = standing for a moment.
    float64 Side = 1.0;
    float64 LastSide = 1.0;
    // 0 = quick, 1 = even, 2 = long strafes.
    int32 Pace = 0;
    float64 PaceUntil = 0.0;
    float64 Bias = 1.0;
    float64 BiasUntil = 0.0;
    // 1 towards the player, -1 away.
    float64 Depth = 0.0;
    float64 DepthUntil = 0.0;
    float64 CrouchFrom = 0.0;
    float64 CrouchUntil = 0.0;
    float64 NextDash = 0.0;
    float64 DashUntil = 0.0;
    FVector DashWay;
    float64 DashFrom = 0.0;
    int32 Pad = -1;
    float64 PadUntil = 0.0;
    // Jumps still to come, which way, and when the next one may start.
    int32 Hops = 0;
    FVector HopWay;
    float64 HopFrom = 0.0;
    float64 HopBy = 0.0;
    // Slowest speed of the next jump. The end of a dash is faster.
    float64 HopSpeed = 0.0;
    // In the air after a jump, at the latest until then.
    float64 HopUntil = 0.0;
    // A break between jumps, so that they never look like spam.
    float64 HopBreak = 0.0;
    // Where a simple bot walks, or nowhere for a moment, and until when.
    FVector Walk;
    float64 WalkUntil = 0.0;
}

namespace TFPracticeBots
{
    const FString BotName("Practice Bot");
    // They turn back this far from the middle of the arena, which is 64 x 48 m.
    const float64 RoomX = 2700.0;
    const float64 RoomY = 1900.0;
    const FString PadClass("/Game/Discovery/Items/Gadgets/JumpPad_01/BP_JumpPad_01_Actor.BP_JumpPad_01_Actor_C");

    FVector PadSpot(int32 Pad)
    {
        return TFPracticeCore::Arena + FVector(Pad < 2 ? -500.0 : 1100.0, Pad % 2 == 0 ? -900.0 : 900.0, 0.0);
    }

    bool Chance(float64 Share)
    {
        return FMath::RandRange(0.0, 1.0) < Share;
    }

    bool IsOurs(const AController Controller)
    {
        ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(Controller);
        return Player != nullptr && Player.IsABot() && Player.GetPlayerName().StartsWith(BotName);
    }

    int32 IndexOf(const AController Controller)
    {
        TArray<FTFPracticeBot>& Bots = TFPracticeCore::State().Bots;
        for (int32 Index = 0; Index < Bots.Num(); Index++)
        {
            if (Bots[Index].Controller.Get() == Controller)
                return Index;
        }
        return -1;
    }

    // Nobody is in the arena or the hall in front of it.
    bool IsQuiet()
    {
        for (FTFPracticePerson& Person : TFPracticeCore::State().People)
        {
            if (Person.Mode < 2)
                return false;
        }
        return true;
    }

    // Whom this bot deals with: with two players in the arena, each gets half of the bots.
    ADiscoveryCharacter RivalOf(int32 Index)
    {
        TArray<ADiscoveryCharacter> Found;
        for (FTFPracticePerson& Person : TFPracticeCore::State().People)
        {
            ADiscoveryCharacter Body = Person.Mode == 1 ? TFPracticeCore::BodyOf(Person.Controller.Get()) : nullptr;
            if (Body != nullptr)
                Found.Add(Body);
        }
        return Found.Num() == 0 ? nullptr : Found[FMath::Max(0, Index) % Found.Num()];
    }

    // Whom they keep their distance to: the player, or the way in until the player is there.
    FVector Focus(const ADiscoveryCharacter Player)
    {
        if (Player == nullptr)
            return TFPracticeCore::Arena + FVector(-2900.0, 0.0, 0.0);
        return Player.GetActorLocation();
    }

    // Against melee weapons they stay in reach, unless the menu says medium or far.
    bool IsClose()
    {
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        bool bMelee = false;
        for (int32 Person = 0; Person < People.Num(); Person++)
        {
            if (People[Person].Mode >= 2)
                continue;
            if (!TFPracticeGuns::IsMelee(TFPracticeCore::OptionOf(Person, TFPracticeSets::Gun)))
                return false;
            bMelee = true;
        }
        return bMelee && TFPracticeCore::Option(TFPracticeSets::Distance) <= 1;
    }

    // How close and how far away from the player they like to be.
    float64 Near()
    {
        if (IsClose())
            return 150.0;
        int32 Choice = TFPracticeCore::Option(TFPracticeSets::Distance);
        return Choice == 1 ? 500.0 : (Choice == 2 ? 1300.0 : (Choice == 3 ? 2300.0 : 700.0));
    }

    float64 Far()
    {
        if (IsClose())
            return 700.0;
        int32 Choice = TFPracticeCore::Option(TFPracticeSets::Distance);
        return Choice == 1 ? 1100.0 : (Choice == 2 ? 2100.0 : (Choice == 3 ? 3800.0 : 2800.0));
    }

    // ---- Coming and going ----

    void Update(ADiscoveryGameState GameState)
    {
        UTFPracticeCoreState State = TFPracticeCore::State();
        float64 Now = Gameplay::GetTimeSeconds();
        // They stay while the player is elsewhere: making them again every time costs a lot of frames.
        int32 Wanted = TFPracticeCore::IsAnybody() ? TFPracticeCore::Option(TFPracticeSets::Bots) + 1 : 0;
        UpdatePads(Wanted > 0 && TFPracticeCore::Option(TFPracticeSets::Pads) == 1);

        for (int32 Index = State.Bots.Num() - 1; Index >= 0; Index--)
        {
            AAIBotController Bot = Cast<AAIBotController>(State.Bots[Index].Controller.Get());
            if (Bot == nullptr || Bot.StateModel == nullptr || Bot.StateModel.bDestroyRequestExecuted)
                State.Bots.RemoveAt(Index);
        }
        TArray<AAIBotController> All;
        GetAllActorsOfClass(All);
        for (AAIBotController Bot : All)
        {
            // A removed bot's controller lingers for a while.
            if (Bot.StateModel == nullptr || Bot.StateModel.bDestroyRequestExecuted || !IsOurs(Bot))
                continue;
            int32 Index = IndexOf(Bot);
            if (Index >= Wanted || (Index < 0 && State.Bots.Num() >= Wanted))
            {
                AIBotUtils::DestroyBotController_Server(Bot);
                if (Index >= 0)
                    State.Bots.RemoveAt(Index);
            }
            else if (Index < 0)
            {
                FTFPracticeBot Fresh;
                Fresh.Controller = Bot;
                State.Bots.Add(Fresh);
            }
        }

        for (FTFPracticeBot& Bot : State.Bots)
            UpdateBody(Bot, RivalOf(IndexOf(Bot.Controller.Get())), Now);

        AddMissing(GameState, Wanted, Now);
    }

    void AddMissing(ADiscoveryGameState GameState, int32 Wanted, float64 Now)
    {
        UTFPracticeCoreState State = TFPracticeCore::State();
        UAIBotSpawnerComponent Spawner = AIBotSpawnUtils::Get_Server();
        if (State.Bots.Num() >= Wanted || Spawner == nullptr || Spawner.SpawnRequests.Num() > 0 || (Now < State.NextBot && State.NextBot - Now < 2.0))
            return;
        Ask(GameState, BotName, TFPracticeCore::Arena + FVector(1500.0, float64(State.Bots.Num() * 300) - 750.0, 120.0), Now);
    }

    void Ask(ADiscoveryGameState GameState, const FString&in Name, const FVector&in Spot, float64 Now)
    {
        TFPracticeCore::State().NextBot = Now + 0.5;
        TArray<AEmbarkSquad> Squads = SquadUtilities::CreateNewDiscoverySquads(1);
        if (Squads.Num() == 0)
            return;
        // Players are never put in a generated squad, so the bots are always enemies.
        Squads[0].bIsGeneratedSquad = true;
        GameState.AddSquads(Squads);

        FSpawnBotRequestEntry Entry;
        Entry.Squad = Squads[0];
        Entry.SquadSpawnStrategy = EBotSpawningSquadStrategy::Specified;
        Entry.OverallSpawnStrategy = EBotSpawningOverallStrategy::Explicit;
        Entry.SpawnLocation = Spot;
        Entry.SpawnRotation = FRotator(0.0, 180.0, 0.0);
        Entry.OverridenRespawnStrategy = EBotRespawnStrategy::NoRespawn;
        Entry.bRespawnOnDeath = false;
        Entry.DesiredName = Name;
        Entry.bRequiresNavigationSublevel = false;
        Entry.bRunBehavior = false;
        Entry.MovementType = EAIMovementBotType::None;
        AIBotSpawnUtils::ConstructSpawnRequest_Server(Entry);
    }

    void UpdatePads(bool bWanted)
    {
        UTFPracticeCoreState State = TFPracticeCore::State();
        if (!bWanted)
        {
            for (TWeakObjectPtr<AActor>& Pad : State.Pads)
            {
                if (Pad.Get() != nullptr)
                    Pad.Get().DestroyActor();
            }
            State.Pads.Empty();
            return;
        }
        if (State.Pads.Num() > 0)
            return;
        UClass Found = FSoftClassPath(PadClass).TryLoadClass();
        for (int32 Pad = 0; Pad < 4; Pad++)
        {
            AActor Made = Found == nullptr ? nullptr : SpawnActor(TSubclassOf<AActor>(Found), PadSpot(Pad), FRotator::ZeroRotator);
            if (Made == nullptr)
                Error("[TFPractice] Could not make a jump pad.");
            State.Pads.Add(Made);
        }
    }

    // Somewhere in the arena at a distance they like.
    FVector RandomSpot(const ADiscoveryCharacter Player)
    {
        FVector From = Focus(Player);
        FVector Best = TFPracticeCore::Arena + FVector(1500.0, 0.0, 120.0);
        for (int32 Try = 0; Try < 20; Try++)
        {
            FVector Spot = TFPracticeCore::Arena + FVector(FMath::RandRange(100.0 - RoomX, RoomX - 100.0), FMath::RandRange(100.0 - RoomY, RoomY - 100.0), 120.0);
            float64 Range = FVector(Spot.X - From.X, Spot.Y - From.Y, 0.0).Size();
            if (!TFPracticeRamps::IsFree(Spot))
                continue;
            if (Range > 400.0)
                Best = Spot;
            if (Range >= Near() && Range <= Far())
                return Spot;
        }
        return Best;
    }

    // The game lets them fly for as long as the dash lasts.
    bool IsDashing(const FTFPracticeBot&in Bot, const ADiscoveryCharacter Body, float64 Now)
    {
        return Body.CharacterMovement.GetMovementMode() == EMovementMode::MOVE_Flying || (Now < Bot.DashUntil && Bot.DashUntil - Now < 1.0);
    }

    // As much as the menu says.
    void KeepHealth(ADiscoveryCharacter Body)
    {
        const UCharacterArchetypeDataAsset Class = Body.GetArchetype();
        if (Class == nullptr)
            return;
        float64 Full = float64(Body.HealthComponent.GetDefaultMaxHealth()) * float64(Class.BaseHealthMultiplier);
        int32 Choice = TFPracticeCore::Option(TFPracticeSets::BotHealth);
        if (Choice == 1)
            Full *= 2.0;
        if (FMath::Abs(float64(Body.HealthComponent.GetMaxHealth()) - Full) > 0.5)
        {
            Body.HealthComponent.SetNewMaxHealth(Full);
            Body.HealthComponent.SetHealth(Full);
        }
        // BeforeApplyDamage keeps a single hit from killing.
        else if (Choice == 2 && float64(Body.HealthComponent.GetHealth()) < Full)
            Body.HealthComponent.SetHealth(Full);
    }

    void UpdateBody(FTFPracticeBot&inout Bot, const ADiscoveryCharacter Player, float64 Now)
    {
        AController Controller = Bot.Controller.Get();
        AAmortizedRespawnSystem Respawns = DiscoveryGAF::GetInstance().GetAmortizedRespawnSystem();
        if (Respawns == nullptr || Respawns.HasRequestForPlayer(Controller))
            return;
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(Controller);
        if (Body == nullptr && !Bot.bNeedsSpawn)
        {
            Bot.bNeedsSpawn = true;
            Bot.SpawnAt = Now + 0.8;
        }
        if (Bot.bNeedsSpawn)
        {
            if (Now < Bot.SpawnAt && Bot.SpawnAt - Now < 2.0)
                return;
            int32 Class = TFPracticeCore::Option(TFPracticeSets::BotClass);
            if (Class == 3)
                Class = FMath::RandRange(0, 2);
            // Only the Light class has the dash. Next to other styles, half of the bots are enough.
            if (TFPracticeCore::Option(TFPracticeSets::Dashing) == 1 && (TFPracticeSets::StyleBits(TFPracticeCore::Rules()) == 2 || IndexOf(Controller) % 2 == 0))
                Class = 0;
            Bot.Size = Class == 0 ? EArchetypeSize::Light : (Class == 1 ? EArchetypeSize::Medium : EArchetypeSize::Heavy);
            TFPracticeCore::Equip(Controller, Bot.Size, Class == 0 ? "Mac11" : (Class == 1 ? "AssaultRifle_01" : "LMG_LewisGun_01"), Class == 0 ? "EvasiveDash" : "");
            FVector Spot = RandomSpot(Player);
            FVector Look = Focus(Player) - Spot;
            Look.Z = 0.0;
            if (TFPracticeCore::Respawn(Controller, FTransform(Look.Rotation(), Spot)))
            {
                Bot.bNeedsSpawn = false;
                Bot.StyleUntil = 0.0;
                Bot.Until = 0.0;
                Bot.Pad = -1;
                Bot.NextDash = Now + FMath::RandRange(0.6, 1.8);
            }
            return;
        }
        KeepHealth(Body);

        int32 Speed = TFPracticeCore::Option(TFPracticeSets::Speed);
        if (Speed == 4)
        {
            if (Now >= Bot.SpeedUntil || Bot.SpeedUntil - Now > 5.0)
            {
                Bot.Speed = FMath::RandRange(0.55, 1.6);
                Bot.SpeedUntil = Now + FMath::RandRange(1.0, 3.0);
            }
        }
        else
            Bot.Speed = Speed == 0 ? 0.6 : (Speed == 1 ? 1.0 : (Speed == 2 ? 1.3 : 1.6));
        // A dash is as fast as a player's, whatever the walking speed is.
        TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::SpeedModifierName, IsDashing(Bot, Body, Now) ? 1.0 : Bot.Speed);
    }

    // ---- Moving ----

    bool MayDo(const FTFPracticeBot&in Bot, int32 Style)
    {
        return TFPracticeCore::Option(TFPracticeSets::StyleOption(Style)) == 1 && (Style != 1 || Bot.Size == EArchetypeSize::Light);
    }

    // One of the styles that are on, for a few seconds.
    void PickStyle(FTFPracticeBot&inout Bot, float64 Now)
    {
        TArray<int32> Found;
        for (int32 Style = 0; Style < TFPracticeSets::StyleCount; Style++)
        {
            if (MayDo(Bot, Style))
                Found.Add(Style);
        }
        Bot.Style = Found.Num() == 0 ? 0 : Found[FMath::RandRange(0, Found.Num() - 1)];
        Bot.StyleUntil = Now + (Bot.Style == 2 ? FMath::RandRange(4.0, 7.0) : FMath::RandRange(2.0, 4.5));
    }

    // A straight, long walk at an even speed, mostly across the player's view. No quick strafes and no jumps.
    void PickWalk(FTFPracticeBot&inout Bot, float64 Now, const FVector&in Off, const FVector&in Forward, const FVector&in Right, float64 Range)
    {
        if (Bot.Walk.Size() > 0.1 && Chance(0.2))
        {
            Bot.Walk = FVector::ZeroVector;
            Bot.WalkUntil = Now + FMath::RandRange(0.3, 0.9);
            return;
        }
        float64 Depth = Chance(0.5) ? 0.0 : FMath::RandRange(-0.8, 0.8);
        if (Range < Near() || Range > Far())
            Depth = Range < Near() ? -0.8 : 0.8;
        Bot.LastSide = Chance(0.7) ? -Bot.LastSide : Bot.LastSide;
        Bot.Walk = (Right * Bot.LastSide + Forward * Depth).GetSafeNormal();
        // Not straight back to the wall it stands at.
        Bot.Walk = Inside(Off, Bot.Walk, 500.0);
        Bot.WalkUntil = Now + FMath::RandRange(1.3, 3.2);
    }

    // Real top players' strafes last about 0.3 s with a tail up to 1.5 s. The pace changes every
    // 1 to 2.5 s, and there is a slow drift to one side: plain left-right spam is easy to hit.
    void PickStrafe(FTFPracticeBot&inout Bot, float64 Now, const FVector&in Off, const FVector&in Right)
    {
        if (Now >= Bot.PaceUntil)
        {
            Bot.Pace = Chance(0.45) ? 0 : (Chance(0.55) ? 1 : 2);
            Bot.PaceUntil = Now + FMath::RandRange(1.0, 2.5);
        }
        if (Now >= Bot.BiasUntil)
        {
            Bot.Bias = Chance(0.5) ? 1.0 : -1.0;
            Bot.BiasUntil = Now + FMath::RandRange(2.0, 5.0);
        }
        float64 Length = 0.0;
        if (Bot.Side != 0.0 && Chance(0.09))
        {
            Bot.Side = 0.0;
            Length = FMath::RandRange(0.08, 0.2);
        }
        else
        {
            Bot.Side = Chance(Bot.Side == 0.0 ? 0.6 : 0.1) ? Bot.LastSide : -Bot.LastSide;
            Length = Bot.Pace == 0 ? FMath::RandRange(0.18, 0.4) : (Bot.Pace == 1 ? FMath::RandRange(0.3, 0.6) : FMath::RandRange(0.55, 1.1));
            if (Bot.Side == Bot.Bias)
                Length *= 1.3;
            FVector End = Off + Right * (Bot.Side * Length * 350.0 * Bot.Speed);
            if (FMath::Max(FMath::Abs(End.X) - RoomX, FMath::Abs(End.Y) - RoomY) > FMath::RandRange(-300.0, 0.0) && Off.DotProduct(Right) * Bot.Side > 0.0)
            {
                Bot.Side = -Bot.Side;
                Bot.Bias = Bot.Side;
            }
            Bot.LastSide = Bot.Side;
        }
        Bot.Until = Now + Length;
    }

    // The game only listens to a player's own keys, so do on the server what crouching leads to.
    void SetCrouch(ADiscoveryCharacter Body, bool bCrouch)
    {
        if (bCrouch == Body.IsCrouching())
            return;
        if (bCrouch)
        {
            Body.AbilitySystem.TryActivateAbilityByClass(UDiscoveryCharacterAbilityCrouchAttemptHold, true);
            return;
        }
        FGameplayTagContainer Stop;
        Stop.AddTag(GameplayTags::Ability_Crouch_Attempt);
        FGameplayTagContainer Keep;
        Body.AbilitySystem.CancelAbilitiesByTags(Stop, Keep, Cast<UGameplayAbility>(nullptr));
    }

    // The same direction, but turned round where going this far would lead too close to the walls.
    FVector Inside(const FVector&in Off, const FVector&in Way, float64 Length)
    {
        FVector Safe = Way;
        if (FMath::Abs(Off.X + Way.X * Length) > RoomX && Off.X * Way.X > 0.0)
            Safe.X = -Safe.X;
        if (FMath::Abs(Off.Y + Way.Y * Length) > RoomY && Off.Y * Way.Y > 0.0)
            Safe.Y = -Safe.Y;
        return Safe;
    }

    bool Dash(ADiscoveryCharacter Body, const FVector&in Way)
    {
        UDiscoveryInventoryComponent Inventory = UDiscoveryInventoryComponent::Get(Body, NAME_None);
        AItem Item = Inventory == nullptr ? nullptr : Inventory.GetItemInSlot(InventorySlot::Slot_Skill);
        UDashMovementComponent Mover = Item == nullptr ? nullptr : UDashMovementComponent::Get(Item, NAME_None);
        if (Mover == nullptr)
            return false;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UEvasiveDashItemProperties Values = Cast<UEvasiveDashItemProperties>(Item.GetItemProperties(Name, Size));
        if (Values == nullptr)
            return false;
        bool bGround = Body.GetPredictedMovementMode() == EMovementMode::MOVE_Walking;
        FDashActivationData Start;
        Start.DashCurve = bGround ? Values.DashVelocityCurveFromGround : Values.DashVelocityCurveFromAir;
        Start.TargetDashDuration = bGround ? Values.DashDurationFromGround : Values.DashDurationFromAir;
        Start.DashDirection = (Way + FVector(0.0, 0.0, 0.08)).GetSafeNormal();
        Start.InheritedVelocityBoostDelta = 0.0;
        Mover.InitiateDash_Server(Start);
        return true;
    }

    // Part of the highest speed a dash may have, this many seconds after its start.
    float64 DashSpeed(ADiscoveryCharacter Body, float64 Seconds)
    {
        UDiscoveryInventoryComponent Inventory = UDiscoveryInventoryComponent::Get(Body, NAME_None);
        AItem Item = Inventory == nullptr ? nullptr : Inventory.GetItemInSlot(InventorySlot::Slot_Skill);
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UEvasiveDashItemProperties Values = Item == nullptr ? nullptr : Cast<UEvasiveDashItemProperties>(Item.GetItemProperties(Name, Size));
        if (Values == nullptr || Values.DefaultSpeedCap <= 0.0)
            return 0.5;
        float64 Part = FMath::Clamp(Seconds / FMath::Max(0.01, Values.DashDurationFromGround), 0.0, 1.0);
        return float64(Values.DashVelocityCurveFromGround.GetFloatValue(float32(Part), 0.0f)) / Values.DefaultSpeedCap;
    }

    // Jumps this way as soon as it stands on the ground again after Wait seconds.
    void PlanHop(FTFPracticeBot&inout Bot, float64 Now, const FVector&in Way, float64 Speed, float64 Wait, float64 Again)
    {
        Bot.HopBreak = Now + FMath::RandRange(2.5, 6.0);
        if (Way.Size() < 0.1)
            return;
        Bot.Hops = Chance(Again) ? 2 : 1;
        Bot.HopWay = Way.GetSafeNormal();
        Bot.HopSpeed = Speed;
        Bot.HopFrom = Now + Wait;
        Bot.HopBy = Bot.HopFrom + 0.5;
    }

    // Keeps the speed it has, like a player's jump does.
    void Hop(FTFPracticeBot&inout Bot, ADiscoveryCharacter Body, float64 Now, const FVector&in Off, const FVector&in Right)
    {
        FVector Speed = Body.GetVelocity();
        Speed.Z = 0.0;
        float64 Fast = FMath::Clamp(Speed.Size(), Bot.HopSpeed, 900.0);
        Bot.HopWay = Inside(Off, Bot.HopWay, Fast * 1.0).GetSafeNormal();
        FVector Launch = Bot.HopWay * Fast;
        Launch.Z = 480.0;
        Body.LaunchCharacter(Launch, true, true);
        Bot.Hops--;
        Bot.HopUntil = Now + 1.2;
        // A second one bends off to a side.
        Bot.HopFrom = Now + 0.2;
        Bot.HopBy = Now + 1.6;
        // Once it lands it strafes back the other way.
        Bot.LastSide = Bot.HopWay.DotProduct(Right) >= 0.0 ? 1.0 : -1.0;
        Bot.Side = Bot.LastSide;
        Bot.Until = Now + 0.4;
    }

    // The bot's controller calls this every tick. The game's own AI is switched off, so move here.
    //@HookPrefix(AAIBotController::ReleaseStalePrimaryFire_Server)
    void BeforeReleaseStalePrimaryFire(AAIBotController __instance)
    {
        if (!TFPracticeCore::IsHere(__instance.GetWorld()) || !IsOurs(__instance))
            return;
        int32 Index = IndexOf(__instance);
        ADiscoveryCharacter Body = TFPracticeCore::BodyOf(__instance);
        if (Index < 0 || Body == nullptr || !TFPracticeCore::IsAnybody())
            return;
        ADiscoveryCharacter Player = RivalOf(Index);
        FTFPracticeBot& Bot = TFPracticeCore::State().Bots[Index];
        // They wait without a sound while nobody is in the arena or the hall.
        if (IsQuiet())
        {
            Bot.Hops = 0;
            SetCrouch(Body, false);
            return;
        }
        // From the middle of the arena.
        FVector Off = Body.GetActorLocation() - TFPracticeCore::Arena;
        FVector Forward = Focus(Player) - Body.GetActorLocation();
        Forward.Z = 0.0;
        float64 Range = Forward.Size();
        if (Bot.bNeedsSpawn || Range < 1.0)
            return;
        Forward = Forward / Range;
        FVector Right(-Forward.Y, Forward.X, 0.0);
        __instance.SetControlRotation(Forward.Rotation());

        float64 Now = Gameplay::GetTimeSeconds();
        if (Now >= Bot.StyleUntil || !MayDo(Bot, Bot.Style))
            PickStyle(Bot, Now);
        bool bGround = Body.GetPredictedMovementMode() == EMovementMode::MOVE_Walking;

        bool bDashing = IsDashing(Bot, Body, Now);
        bool bAir = !bGround && Now < Bot.HopUntil;
        bool bMayHop = Bot.Style < 2 && bGround && !bDashing && Bot.Hops <= 0 && Now >= Bot.HopBreak;
        if (Now >= Bot.Until && !bAir)
        {
            PickStrafe(Bot, Now, Off, Right);
            // Into a long strafe, once it is up to speed.
            if (bMayHop && Bot.Style == 0 && Bot.Pace == 2 && Bot.Side != 0.0 && Chance(0.45))
            {
                PlanHop(Bot, Now, Right * Bot.Side + Forward * (Bot.Depth * 0.5), 400.0 * Bot.Speed, 0.2, 0.2);
                Bot.Until = FMath::Max(Bot.Until, Now + 0.5);
                bMayHop = false;
            }
        }
        if (Now >= Bot.DepthUntil)
        {
            float64 Way = Range < Near() ? -1.0 : (Range > Far() ? 1.0 : (Chance(0.5) ? 1.0 : -1.0));
            Bot.Depth = Chance(0.45) || Range < Near() || Range > Far() ? Way : 0.0;
            Bot.DepthUntil = Now + FMath::RandRange(0.5, 1.5);
            // To get closer or further away quickly.
            if (bMayHop && (Range < Near() || Range > Far()) && Chance(0.4))
            {
                PlanHop(Bot, Now, Forward * Way + Right * (Bot.LastSide * 0.6), 450.0 * Bot.Speed, 0.1, 0.4);
                bMayHop = false;
            }
        }
        bool bCrouch = false;
        if (TFPracticeCore::Option(TFPracticeSets::Crouch) == 1 && Bot.Style != 2)
        {
            if (Now >= Bot.CrouchUntil)
            {
                Bot.CrouchFrom = Now + FMath::RandRange(0.8, 3.0);
                Bot.CrouchUntil = Bot.CrouchFrom + FMath::RandRange(0.25, 0.6);
            }
            bCrouch = Now >= Bot.CrouchFrom && bGround && Bot.Hops <= 0;
            // Out of the crouch.
            if (bMayHop && !bCrouch && Body.IsCrouching())
            {
                if (Chance(0.35))
                    PlanHop(Bot, Now, Right * -Bot.LastSide + Forward * (Bot.Depth * 0.4), 400.0 * Bot.Speed, 0.1, 0.0);
                else
                    Bot.HopBreak = Now + 1.0;
            }
        }
        SetCrouch(Body, bCrouch);

        FVector Move = Bot.Side == 0.0 ? FVector::ZeroVector : Right * Bot.Side + Forward * Bot.Depth;
        if (bAir)
            Move = Bot.HopWay;
        if (Bot.Style == 1 && Now >= Bot.NextDash && bGround && Bot.Hops <= 0)
        {
            // Mostly to the side, sometimes at an angle.
            FVector Way = (Right * (Chance(0.5) ? 1.0 : -1.0) + Forward * (Chance(0.35) ? Bot.Depth : 0.0)).GetSafeNormal();
            TFPracticeCore::Keep(Body, UDiscoveryCharacterAttributeSet::SpeedModifierName, 1.0);
            Bot.DashWay = Inside(Off, Way, 700.0).GetSafeNormal();
            if (Dash(Body, Bot.DashWay))
            {
                Bot.DashFrom = Now;
                Bot.DashUntil = Now + 0.25;
            }
            // Two quick ones in a row now and then. Otherwise it mostly jumps out of the dash.
            bool bAgain = Chance(0.3);
            Bot.NextDash = Now + (bAgain ? FMath::RandRange(0.35, 0.6) : FMath::RandRange(1.2, 2.4));
            if (!bAgain && Chance(0.65))
                PlanHop(Bot, Now, Bot.DashWay + Forward * (Bot.Depth * 0.3), 600.0, 0.25, 0.25);
        }
        else if (Bot.Style == 2)
        {
            if (Bot.Pad < 0 || Now >= Bot.PadUntil)
            {
                int32 Next = FMath::RandRange(0, 3);
                Bot.Pad = Next == Bot.Pad ? (Next + 1) % 4 : Next;
                Bot.PadUntil = Now + 6.0;
            }
            FVector ToPad = PadSpot(Bot.Pad) - Body.GetActorLocation();
            ToPad.Z = 0.0;
            if (bGround)
                Move = ToPad.GetSafeNormal() + (ToPad.Size() > 450.0 ? Right * (Bot.Side * 0.8) : FVector::ZeroVector);
            else if (Off.Z > 250.0 && ToPad.Size() < 400.0)
                // Launched: on to the next one.
                Bot.PadUntil = 0.0;
        }
        else if (Bot.Style == 3)
        {
            if (Now >= Bot.WalkUntil || Bot.WalkUntil - Now > 5.0)
                PickWalk(Bot, Now, Off, Forward, Right, Range);
            // It turns round before it gets to a wall, and stays turned round.
            Bot.Walk = Inside(Off, Bot.Walk, 80.0);
            if (!bAir)
                Move = Bot.Walk;
        }
        if (Bot.Style >= 2 || Now > Bot.HopBy)
            Bot.Hops = 0;
        // Runs up first: nobody jumps off at full speed from a standstill.
        if (Bot.Hops > 0 && bGround)
            Move = Bot.HopWay;
        bool bUpToSpeed = Body.GetVelocity().DotProduct(Bot.HopWay) > Bot.HopSpeed * 0.75 || Now > Bot.HopBy - 0.1;
        if (Bot.Hops > 0 && bGround && !IsDashing(Bot, Body, Now) && Now >= Bot.HopFrom && bUpToSpeed)
        {
            // The second one bends off.
            if (Now < Bot.HopUntil)
                Bot.HopWay = (Bot.HopWay + Right * (Chance(0.5) ? 0.8 : -0.8)).GetSafeNormal();
            Hop(Bot, Body, Now, Off, Right);
            Move = Bot.HopWay;
        }

        // Never into the walls: near an edge, only what leads back.
        Move = Inside(Off, TFPracticeRamps::Around(Off, Move), 60.0);
        if (FMath::Abs(Off.X) > RoomX + 100.0)
            Move.X = Off.X > 0.0 ? -1.0 : 1.0;
        if (FMath::Abs(Off.Y) > RoomY + 100.0)
            Move.Y = Off.Y > 0.0 ? -1.0 : 1.0;
        // The dash stops at once without a movement key, and goes as fast as the key is pressed.
        // So press it just as hard as the dash's own speed curve says.
        if (IsDashing(Bot, Body, Now))
        {
            Body.AddMovementInput(Bot.DashWay, float32(DashSpeed(Body, Now - Bot.DashFrom)), false);
            return;
        }
        if (Move.Size() > 0.01)
            Body.AddMovementInput(Move.GetSafeNormal(), bCrouch ? 0.7f : 1.0f, false);
    }
}
