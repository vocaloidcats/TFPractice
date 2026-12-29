// The way out of the loading screen. The game only opens its match screens once a long list of things
// has arrived. If one of them never does, the player would look at the loading screen for good, although
// they are standing in the range already. So after a while this writes down what is missing, and lets them in.
class UTFPracticeLoadingState : UObject
{
    TWeakObjectPtr<APlayerController> Local;
    // Seconds since the player has a body and a squad.
    float64 Settled = 0.0;
    // The match screens are there, or were.
    bool bInside = false;
    bool bMayOpen = false;
    bool bNoted = false;
}

namespace TFPracticeLoading
{
    const float64 Patience = 12.0;

    UTFPracticeLoadingState State()
    {
        return Cast<UTFPracticeLoadingState>(UTFPracticeLoadingState.GetDefaultObject());
    }

    bool IsMine(const UWorld World)
    {
        return TFPracticeCore::IsHere(World) && !UEmbarkReplayUtils::IsInReplayWorld();
    }

    // Every frame on the player's PC.
    void Update(APlayerController Local, float64 DeltaTime)
    {
        if (UEmbarkReplayUtils::IsInReplayWorld())
            return;
        UTFPracticeLoadingState Now = State();
        if (Now.Local.Get() != Local)
        {
            Now.Local = Local;
            Now.Settled = 0.0;
            Now.bInside = false;
            Now.bMayOpen = false;
            Now.bNoted = false;
        }
        if (Now.bInside)
            return;
        UDiscoveryCombatScreen Screen = TFPracticeHud::State().Shown.Get();
        if (Screen != nullptr && Screen.IsActivated())
        {
            Now.bInside = true;
            if (Now.bMayOpen)
                Warning("[TFPractice] The loading screen is gone now.");
            return;
        }
        // The match screens use the squad without looking whether it is there.
        ADiscoveryPlayerState Player = Cast<ADiscoveryPlayerState>(Local.GetPlayerState());
        bool bThere = System::IsValid(Local.GetControlledPawn()) && Player != nullptr && Player.Squad != nullptr;
        Now.Settled = bThere ? Now.Settled + DeltaTime : 0.0;
        if (!Now.bMayOpen && Now.Settled > Patience)
        {
            Warning("[TFPractice] Still loading, so it may open now. " + Report(Local));
            Now.bMayOpen = true;
        }
        else if (Now.bMayOpen && !Now.bNoted && Now.Settled > Patience + 10.0)
        {
            Now.bNoted = true;
            Warning("[TFPractice] STILL on the loading screen. " + Report(Local));
        }
    }

    // A warning is written to the log at once, the rest only now and then.
    FString Report(APlayerController Local)
    {
        FEmbarkInitializationContext Context;
        UEmbarkInitializationSubsystem::IsInitializationReadyWithContext(Local, 2030, Context, EEmbarkInitializationFlags::None, Cast<UEmbarkInitializationExtensionObject>(nullptr));
        FString Text = "Missing: " + Context.RemainingInitialization;
        ADiscoveryCharacter Body = Cast<ADiscoveryCharacter>(Local.GetControlledPawn());
        AItem Item = Body == nullptr || Body.InventoryComponent == nullptr ? nullptr : Body.InventoryComponent.GetEquippedItem();
        Text += ", weapon: ";
        Text += Item == nullptr ? FString("none") : Item.GetName().ToString();
        Text += Body != nullptr && Item != nullptr && ClientGameplayTransition::IsPrimaryItemMeshReady(Body) ? " ready" : " NOT READY";
        Text += Body != nullptr && Body.InventoryComponent != nullptr && Body.InventoryComponent.IsWeaponPendingReplication() ? ", on its way" : "";
        UMatchStateComponent Match = UMatchStateComponent::Get(Gameplay::GetGameState(), NAME_None);
        Text += ", match: " + (Match == nullptr ? FString("none") : Match.GetMatchStateTag().ToString());
        Text += DiscoveryLoadingScreenSubSystem::IsLoadingScreenVisible() ? ", loading screen up" : ", start screen up";
        return Text;
    }

    // Saying that it may close, instead of closing it, keeps the game's own order.
    //@HookPostfix(ADiscoveryHUD::ShouldShowLoadingScreen)
    void AfterShouldShowLoadingScreen(const ADiscoveryHUD __instance, bool&inout __result)
    {
        if (__result && State().bMayOpen && IsMine(__instance.GetWorld()))
            __result = false;
    }

    // The step after that waits for the weapon in the player's hand.
    //@HookPostfix(ClientGameplayTransition::IsPrimaryItemMeshReady)
    void AfterIsPrimaryItemMeshReady(const ADiscoveryCharacter Character, bool&inout __result)
    {
        if (!__result && State().bMayOpen && Character != nullptr && IsMine(Character.GetWorld()))
            __result = true;
    }
}
