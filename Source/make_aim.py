"""Writes the same aiming fix into all three mods: python make_aim.py. Change it here, not in the mods."""
TEXT='''// Walking speed while aiming. In Rediscovered 1.6.6 the server never learns that somebody aims with one
// of the newer guns (Lewis Gun, AKM, M11 and most others), so they keep their full speed. Older guns
// (ShAK-50, KS-23, CL-40...) are right. This also brings the Heavy's speeds up to date, see game update 12.7.0.
// The same file is in TFDuels, TFMGE and TFPractice: made by make_aim.py.
namespace %(m)sAim
{
    // In cm/s. The other classes keep what the game gives them: Light 250, Medium 200.
    const float32 HeavySpeed = 180.0f;
    const float32 MinigunSpeed = 138.0f;

    // The newer guns keep their zoom in the simulation, which the server runs as well.
    bool IsZoomed(const ADiscoveryCharacter Body)
    {
        const FPendulumExecutionContext& Context = Body.GetPendulumPresentationContext();
        UWeaponCoreNodeState Gun = Cast<UWeaponCoreNodeState>(InventoryNode::GetEquippedItemState(Context));
        if (Gun == nullptr || !Gun.ZoomStateHandle.IsNodeHandleValid())
            return false;
        UWeaponZoomState Zoom = Cast<UWeaponZoomState>(Context.GetStateFromHandle(Gun.ZoomStateHandle));
        return Zoom != nullptr && Zoom.IsZooming();
    }

    //@HookPostfix(ADiscoveryCharacter::IsWalking)
    void AfterIsWalking(const ADiscoveryCharacter __instance, bool&inout __result)
    {
        if (__result || !System::IsServer() || !IsZoomed(__instance))
            return;
        // The game makes the same exception for the Heavy's charge.
        if (__instance.AbilitySystem == nullptr || __instance.AbilitySystem.HasGameplayTag(GameplayTags::Character_State_PhysicalAbility_ShoulderCharge_Active))
            return;
        __result = %(m)sCore::IsHere(__instance.GetWorld());
    }

    // Server: the game sets its own speed again whenever somebody changes class, so this looks every time.
    //@HookPostfix(UDevelopmentGameplayState::Tick)
    void AfterGameplayTick(ADiscoveryGameState ___GameState)
    {
        if (!System::IsServer() || ___GameState == nullptr || !%(m)sCore::IsHere(___GameState.GetWorld()))
            return;
        for (AController Controller : ___GameState.Players)
        {
            ADiscoveryCharacter Body = Controller == nullptr ? nullptr : Cast<ADiscoveryCharacter>(Controller.GetControlledPawn());
            if (Body == nullptr || Body.AbilitySystem == nullptr || Body.GetArchetypeSize() != EArchetypeSize::Heavy)
                continue;
            float32 Speed = Body.InventoryComponent != nullptr && Cast<AMiniGunItem>(Body.InventoryComponent.GetEquippedItem()) != nullptr ? MinigunSpeed : HeavySpeed;
            if (Body.AbilitySystem.GetAttributeBaseValue(UDiscoveryCharacterAttributeSet, UDiscoveryCharacterAttributeSet::AimingWalkSpeedName, 0.0f) == Speed)
                continue;
            Body.AbilitySystem.SetAttributeBaseValue(UDiscoveryCharacterAttributeSet, UDiscoveryCharacterAttributeSet::AimingWalkSpeedName, Speed);
            Body.AbilitySystem.SetReplicationKeyDirty();
        }
    }
}
'''
for m in ("TFDuels","TFMGE","TFPractice"):
    open(f"{m}/Script/{m}Aim.as","w",encoding="utf-8",newline="\n").write(TEXT%{"m":m}); print(m)
