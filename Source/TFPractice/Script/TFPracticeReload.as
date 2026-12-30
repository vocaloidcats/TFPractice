// The custom reload time from the menu. The server and the player's game both work out reloads, so
// all of this runs on both sides. The game has four kinds: a whole magazine or one shell at a time,
// each in a newer (behavior) and an older (ability) version.
class UTFPracticeReloadState : UObject
{
    bool bCustom = false;
    // The chosen time in seconds.
    float64 Time = 0.35;
    // The player is in the range.
    bool bHere = false;
    // Shells: only one is shown, see Shorten.
    bool bOneShell = false;
    // How much faster the shells of the last reload went in than normal.
    float64 ShellSpeed = 1.0;
}

class UTFPracticeReloadSubsystem : UScriptWorldSubsystem
{
    // The reload animations with a changed speed, with the speed they had before.
    UPROPERTY()
    TMap<UAnimSequence, float32> Normal;

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    bool ShouldCreateSubsystem(UObject SubsystemOuter) const
    {
        UWorld World = Cast<UWorld>(SubsystemOuter);
        return World != nullptr && World.IsGameWorld();
    }

    // Also turns it off again on every other map.
    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Tick(float DeltaTime)
    {
        UWorld World = GetWorld();
        UTFPracticeReloadState Now = TFPracticeReload::State();
        bool bCustom = false;
        if (World != nullptr && TFPracticeCore::IsHere(World))
        {
            if (World.GetNetMode() == ENetMode::NM_DedicatedServer)
            {
                bCustom = TFPracticeCore::Option(TFPracticeSets::Reload) == 2 && !TFPracticeDuel::IsOn();
                Now.Time = TFPracticeSets::Seconds(TFPracticeCore::Option(TFPracticeSets::ReloadTime));
            }
            else if (TFPracticeTrainer::Rules().Num() >= TFPracticeSets::Count)
            {
                bCustom = TFPracticeTrainer::Rules()[TFPracticeSets::Reload] == 2 && !TFPracticeDuel::IsOn();
                Now.Time = TFPracticeSets::Seconds(TFPracticeTrainer::Rules()[TFPracticeSets::ReloadTime]);
            }
        }
        Now.bCustom = bCustom;
        Now.bHere = World != nullptr && TFPracticeCore::IsHere(World);
        if (!bCustom)
            Restore();
        else if (World.GetNetMode() != ENetMode::NM_DedicatedServer)
            Match();
    }

    UFUNCTION(BlueprintOverride, NotBlueprintCallable)
    void Deinitialize()
    {
        TFPracticeReload::State().bCustom = false;
        TFPracticeReload::State().bHere = false;
        Restore();
    }

    // Plays your reload animations as much faster or slower as the reload itself, in both views.
    void Match()
    {
        APlayerController Local = Gameplay::GetPlayerController(0);
        ADiscoveryCharacter Body = Local == nullptr ? nullptr : Cast<ADiscoveryCharacter>(Local.GetControlledPawn());
        if (Body == nullptr)
            return;
        MatchView(Body.AnimStateUpdaterComponent_1P);
        MatchView(Body.AnimStateUpdaterComponent_3P);
    }

    void MatchView(UDiscoveryAnimStateUpdaterComponent View)
    {
        UCrossLayerAnimationProperties Now = View == nullptr ? nullptr : View.GetCLAPObjectMutable();
        if (Now == nullptr || !Now.bIsReloading || Now.PrimaryItem == nullptr)
            return;
        float64 Empty = 1.0;
        float64 Partial = 1.0;
        TOptional<FName> Alias;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Gun = Now.PrimaryItem.GetItemProperties(Alias, Size);
        TFPracticeReload::Speeds(Gun, Empty, Partial);
        SetSpeed(Now.WeaponAnimations.Reload, Empty);
        SetSpeed(Now.WeaponAnimations.CustomReloadEmptyThirdPerson, Empty);
        SetSpeed(Now.WeaponAnimations.ReloadTactical, Partial);
        SetSpeed(Now.WeaponAnimations.CustomReloadTacticalThirdPerson, Partial);
        SetShellSpeed(Now.WeaponAnimations.SingleBulletReloadEmpty);
        SetShellSpeed(Now.WeaponAnimations.SingleBulletReloadTactical);
    }

    void SetShellSpeed(const FWeaponSingleBulletReloadData&in Shells)
    {
        float64 Speed = TFPracticeReload::State().ShellSpeed;
        SetSpeed(Shells.Intro, Speed);
        SetSpeed(Shells.Outro, Speed);
        for (int32 Index = 0; Index < Shells.LoopSequence.Num(); Index++)
            SetSpeed(Shells.LoopSequence[Index].Loop, Speed);
    }

    void SetSpeed(UAnimSequence Clip, float64 Speed)
    {
        if (Clip == nullptr)
            return;
        if (!Normal.Contains(Clip))
            Normal.Add(Clip, Clip.RateScale);
        Clip.RateScale = float32(Normal[Clip] * Speed);
    }

    void Restore()
    {
        if (Normal.Num() == 0)
            return;
        for (TMapIterator<UAnimSequence, float32>& Entry : Normal)
        {
            UAnimSequence Clip = Entry.GetKey();
            if (Clip != nullptr)
                Clip.RateScale = Entry.GetValue();
        }
        Normal.Empty();
    }
}

namespace TFPracticeReload
{
    // The bow puts on an arrow in less than this. It keeps its own time.
    const float64 Arrow = 0.5;
    // Shells faster than this many times normal would only be a blur.
    const float64 Blur = 3.0;

    UTFPracticeReloadState State()
    {
        return Cast<UTFPracticeReloadState>(UTFPracticeReloadState.GetDefaultObject());
    }

    // The H+ infuser has no reload: it waits 10 seconds after its last shot, then gets a shot back every
    // 0.2 seconds. Here it is full again a second after the last shot. The wait has to be longer than the
    // time between two shots, or it would never run out. Nothing else in the range waits that long.
    const float64 LongWait = 9.0;
    const float64 ShortWait = 0.5;
    const float64 ShotBack = 0.025;

    //@HookPrefix(ItemAmmo::UpdateAmmoRegeneration)
    bool BeforeRefill(const FItemAmmoRegenerationData&inout RegenerationData, UItemAmmoRegenerationState RegenerationState, UItemAmmoState AmmoState, const FSimUpdateInput&inout Input, FPendulumExecutionContext&inout Context)
    {
        if (!State().bHere || RegenerationData.RegenerationDelay < LongWait)
            return true;
        // The same again with other times. These are short, so this time it goes through.
        FItemAmmoRegenerationData Quick;
        Quick.RegenerationDelay = ShortWait;
        Quick.RegenerationRate = ShotBack;
        Quick.RequestedRegenerationTick = RegenerationData.RequestedRegenerationTick;
        ItemAmmo::UpdateAmmoRegeneration(Quick, RegenerationState, AmmoState, Input, Context);
        return false;
    }

    // What the infuser itself shows and plays goes by this one.
    //@HookPostfix(AWeaponPendulumItemStyleActor::GetAmmoRegenerationDelay)
    void AfterRefillDelay(float64&inout __result)
    {
        if (State().bHere && __result >= LongWait)
            __result = ShortWait;
    }

    //@HookPostfix(UWeaponFullReloadBehavior::GetReloadTime)
    void AfterReloadTime(float64&inout __result)
    {
        if (State().bCustom)
            __result = State().Time;
    }

    // The bullets are in the gun at the same point of the animation as usual.
    //@HookPostfix(UWeaponFullReloadBehavior::GetRestockTriggerPoint)
    void AfterRestockPoint(const UWeaponFullReloadBehavior __instance, const UWeaponFullReloadState ReloadState, float64&inout __result)
    {
        if (!State().bCustom)
            return;
        float64 Usual = ReloadState.bIsTacticalReload ? __instance.ReloadTimeTactical : __instance.ReloadTimeEmpty;
        __result = State().Time * FMath::Clamp(__result / FMath::Max(Usual, 0.01), 0.0, 0.95);
    }

    // How much faster than normal a whole magazine goes in, for an empty gun and a partly full one.
    void Speeds(UItemPropertiesDataAsset Gun, float64&out Empty, float64&out Partial)
    {
        Empty = 1.0;
        Partial = 1.0;
        UWeaponPendulumPropertiesDataAsset New = Cast<UWeaponPendulumPropertiesDataAsset>(Gun);
        UWeaponItemPropertiesDataAsset Old = Cast<UWeaponItemPropertiesDataAsset>(Gun);
        if (New != nullptr)
        {
            const UWeaponFullReloadBehavior Reload = Cast<UWeaponFullReloadBehavior>(New.ReloadingBehavior);
            if (Reload != nullptr)
            {
                Empty = Reload.ReloadTimeEmpty / State().Time;
                Partial = Reload.ReloadTimeTactical / State().Time;
            }
        }
        else if (Old != nullptr && Old.BaseEmptyReloadTime >= Arrow)
        {
            Empty = Old.BaseEmptyReloadTime / State().Time;
            Partial = Old.BaseReloadTime / State().Time;
        }
    }

    // Fits a reload shell by shell into the chosen time. If that is too fast to see, it becomes:
    // start, one shell, end. The one shell loads all the others too.
    void Shorten(TArray<FSingleBulletReloadStep>&inout Steps)
    {
        UTFPracticeReloadState Now = State();
        float64 Total = 0.0;
        for (int32 Index = 0; Index < Steps.Num(); Index++)
            Total += Steps[Index].Duration;
        Now.bOneShell = Total > Now.Time * Blur;
        if (Now.bOneShell)
        {
            TArray<FSingleBulletReloadStep> Short;
            Total = 0.0;
            int32 Loop = -1;
            for (int32 Index = 0; Index < Steps.Num(); Index++)
            {
                if (Steps[Index].State == ESingleBulletReloadState::Loop && Loop >= 0)
                {
                    for (int32 Point = 0; Point < Steps[Index].RestockTriggerPoints.Num(); Point++)
                        Short[Loop].RestockTriggerPoints.Add(Short[Loop].Duration * 0.5);
                    continue;
                }
                Total += Steps[Index].Duration;
                Short.Add(Steps[Index]);
                Short[Short.Num() - 1].Index = Short.Num();
                if (Steps[Index].State == ESingleBulletReloadState::Loop)
                    Loop = Short.Num() - 1;
            }
            Steps = Short;
        }
        if (Total <= 0.0)
            return;
        Now.ShellSpeed = Total / Now.Time;
        for (int32 Index = 0; Index < Steps.Num(); Index++)
        {
            Steps[Index].Duration /= Now.ShellSpeed;
            for (int32 Point = 0; Point < Steps[Index].RestockTriggerPoints.Num(); Point++)
                Steps[Index].RestockTriggerPoints[Point] /= Now.ShellSpeed;
        }
    }

    //@HookPrefix(UWeaponSingleBulletReloadBehavior::Update)
    bool BeforeShellReload(const UWeaponSingleBulletReloadBehavior __instance, const FWeaponItemPendulumSimState&inout WeaponSimState, const FSimUpdateInput&inout UpdateInput, FPendulumExecutionContext&inout Context)
    {
        if (!State().bCustom || Context.bIsBetweenFramesSimulation || WeaponSimState.CoreWeaponState.WeaponState != EWeaponState::Reloading)
            return true;
        UWeaponSingleBulletReloadState Reload = Cast<UWeaponSingleBulletReloadState>(WeaponSimState.ReloadState);
        if (Reload == nullptr || !Reload.bIsReloading || Reload.CurrentState == EPendulumSingleBulletReloadState::Cancel)
            return true;
        if (Reload.CurrentState == EPendulumSingleBulletReloadState::Complete)
            return false;
        UItemAmmoState Ammo = WeaponSimState.AmmoState;
        int32 Passed = UpdateInput.EndT - Reload.ReloadStartTick;
        bool bDone = Passed >= PendulumSimulation::ToTick(float32(State().Time));
        int32 Before = Reload.ReloadStartAmmoCount.Value;
        int32 Given = FMath::Max(Ammo.CurrentAmmo - Before, 0);
        // The same steps every time: all that was missing at the start. BuildReloadSteps fits them in.
        TArray<FSingleBulletReloadStep> Steps = SingleBulletReloadHelpers::BuildReloadSteps(Given + Ammo.GetRestockableAmmo(), Before == 0, Before == 0 ? __instance.EmptyReloadData : __instance.TacticalReloadData);
        int32 Step = 0;
        int32 Due = 0;
        float64 Start = 0.0;
        for (int32 Index = 0; Index < Steps.Num() - 1; Index++)
        {
            if (Passed < PendulumSimulation::ToTick(float32(Start)))
                break;
            Step = Index;
            for (int32 Point = 0; Point < Steps[Index].RestockTriggerPoints.Num(); Point++)
            {
                if (Passed >= PendulumSimulation::ToTick(float32(Start + Steps[Index].RestockTriggerPoints[Point])))
                    Due++;
            }
            Start += Steps[Index].Duration;
        }
        if (Step != Reload.CurrentStep.Value)
        {
            Reload.CurrentStep.Value = Step;
            Reload.CurrentState = Steps[Step].State == ESingleBulletReloadState::Outro ? EPendulumSingleBulletReloadState::Outro : EPendulumSingleBulletReloadState::Loop;
            Context.DirtyState(Reload);
        }
        if (bDone && Ammo.GetRestockableAmmo() > 0)
            ItemAmmo::RestockAmmoToMax(WeaponSimState.GetProperties().AmmoConfiguration, Ammo, Context);
        else if (Due > Given && Ammo.GetRestockableAmmo() > 0)
            ItemAmmo::RestockAmmoByAmount(FMath::Min(Due - Given, Ammo.GetRestockableAmmo()), WeaponSimState.GetProperties().AmmoConfiguration, Ammo, Context);
        if (bDone)
        {
            Reload.CurrentState = EPendulumSingleBulletReloadState::Complete;
            Context.DirtyState(Reload);
        }
        return false;
    }

    // Normally a shot may cut it short, which would make a quick reload even quicker.
    //@HookPostfix(UWeaponSingleBulletReloadBehavior::CanExit)
    void AfterShellExit(const UWeaponInputState InputState, const FWeaponItemPendulumSimState&inout WeaponSimState, const FSimUpdateInput&inout UpdateInput, bool&inout __result)
    {
        if (!State().bCustom || !State().bOneShell || !__result || int32(InputState.QuickMeleeInput.LastPressTick) > 0)
            return;
        UWeaponSingleBulletReloadState Reload = Cast<UWeaponSingleBulletReloadState>(WeaponSimState.ReloadState);
        if (Reload == nullptr || Reload.CurrentState == EPendulumSingleBulletReloadState::Complete || Reload.CurrentState == EPendulumSingleBulletReloadState::Cancel)
            return;
        __result = UpdateInput.EndT - Reload.ReloadStartTick >= PendulumSimulation::ToTick(float32(State().Time));
    }

    //@HookPostfix(UFullReloadAbilityTask::Initialize)
    void AfterFullTask(FFullReloadData&inout ___Data)
    {
        if (!State().bCustom || ___Data.ReloadDuration < Arrow)
            return;
        ___Data.RestockTriggerPoint = State().Time * FMath::Clamp(___Data.RestockTriggerPoint / ___Data.ReloadDuration, 0.0, 0.95);
        ___Data.ReloadDuration = State().Time;
    }

    //@HookPostfix(SingleBulletReloadHelpers::BuildReloadSteps)
    void AfterShellSteps(TArray<FSingleBulletReloadStep>&inout __result)
    {
        if (State().bCustom)
            Shorten(__result);
    }
}
