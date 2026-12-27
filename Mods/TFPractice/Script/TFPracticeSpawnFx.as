// No blinding effects when a player spawns. Runs on each player's own PC, only on this map.

namespace TFPracticeSpawnFx
{
    bool IsHere(const UObject Object)
    {
        return Object != nullptr && Object.GetWorld() != nullptr && Object.GetWorld().GetPathName().StartsWith("/TFPractice/");
    }

    // The white and blue flash over the whole screen.
    //@HookPrefix(AClientLevelFadeGlobalActor::Play)
    bool BeforeFade(AClientLevelFadeGlobalActor __instance)
    {
        return !IsHere(__instance);
    }

    // The breaking glass and its sound.
    //@HookPrefix(UAnimNotifyIntroFX::Notify)
    bool BeforeShatter(USkeletalMeshComponent MeshComp, bool&inout __result)
    {
        if (!IsHere(MeshComp))
            return true;
        __result = true;
        return false;
    }

    // Other players slowly fading in: make them fully visible at once.
    //@HookPrefix(UDiscoverySpawnEffectDissolveComponent::PlayEffect_Client)
    void BeforeDissolve(UDiscoverySpawnEffectDissolveComponent __instance)
    {
        if (IsHere(__instance) && Cast<ADiscoveryCharacter>(__instance.GetOwner()) != nullptr)
            __instance.bIsSpawnEffectEnabled = false;
    }
}
