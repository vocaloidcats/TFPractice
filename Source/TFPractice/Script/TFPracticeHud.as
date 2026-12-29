// The game's HUD attaches itself to the first character it hears about, and from then on only
// waits for that one to finish loading. Here a character can be replaced within a second of
// joining. On a slower load the HUD then waited for good for one that was gone, and showed its
// template: "999/999", "GETTING REVIVED" and so on. So look after it.
class UTFPracticeHudState : UObject
{
    TWeakObjectPtr<UDiscoveryCombatScreen> Screen;
    TWeakObjectPtr<APawn> Attached;
    // The one on the screen, see TFPracticeLoading.as.
    TWeakObjectPtr<UDiscoveryCombatScreen> Shown;
    // Seconds the HUD has not been on the player's own character.
    float64 Astray = 0.0;
}

namespace TFPracticeHud
{
    UTFPracticeHudState State()
    {
        return Cast<UTFPracticeHudState>(UTFPracticeHudState.GetDefaultObject());
    }

    // The same parts the HUD itself waits for.
    bool IsComplete(APawn Pawn)
    {
        return Cast<ADiscoveryCharacter>(Pawn) != nullptr && System::IsValid(Pawn)
            && UDiscoveryHealthComponent::Get(Pawn, NAME_None) != nullptr
            && UDiscoveryInventoryComponent::Get(Pawn, NAME_None) != nullptr
            && UDiscoveryInteractorComponent::Get(Pawn, NAME_None) != nullptr;
    }

    //@HookPostfix(UDiscoveryCombatScreen::OnHasValidCharacter)
    void AfterHasValidCharacter(UDiscoveryCombatScreen __instance, APawn Pawn)
    {
        if (__instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        UTFPracticeHudState Now = State();
        Now.Screen = __instance;
        Now.Attached = IsComplete(Pawn) ? Pawn : nullptr;
        Now.Astray = 0.0;
    }

    //@HookPostfix(UDiscoveryCombatScreen::Tick)
    void AfterTick(UDiscoveryCombatScreen __instance, const float64 InDeltaTime)
    {
        if (__instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        UTFPracticeHudState Now = State();
        if (__instance.IsActivated() && !UEmbarkReplayUtils::IsInReplayWorld())
            Now.Shown = __instance;
        APawn Own = __instance.GetOwningPlayerPawn();
        if ((Now.Screen.Get() == __instance && Now.Attached.Get() == Own) || !__instance.IsActivated() || !IsComplete(Own) || !Health::IsAlive(Own))
        {
            Now.Astray = 0.0;
            return;
        }
        // The game gets the chance to do it by itself first.
        Now.Astray += InDeltaTime;
        if (Now.Astray < 0.5)
            return;
        Now.Astray = 0.0;
        Log("[TFPractice] The HUD had lost its character, attaching it again.");
        // The way the game itself tells the HUD about a character.
        FPlayerPawnUpdated Tell;
        Tell.AddUFunction(__instance, n"OnHasValidCharacter");
        Tell.Broadcast(Own);
    }
}
