// Ammo never runs out here, so nobody has to reload. A gun's recoil pattern is only so long
// though, and after its end the gun hardly moves any more. So after a magazine's worth of shots
// in one go the pattern starts over, like it does after a reload.
class UTFPracticeRecoilState : UObject
{
    TWeakObjectPtr<UAimComponent> Aim;
    TWeakObjectPtr<AItem> Gun;
    int32 Shots = 0;
    float64 LastShot = 0.0;
}

namespace TFPracticeRecoil
{
    // How many shots a gun has before it has to be reloaded, or before a part of it has to be
    // swapped: the ARN-220 holds two magazines of 30, and the SA1216 turns its barrels after 4.
    // The patterns are that long too. 0 if unknown.
    int32 MagazineOf(AItem Gun)
    {
        if (Gun == nullptr)
            return 0;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Properties = Gun.GetItemProperties(Name, Size);
        // Pumping or pulling a lever after every single shot is no swap.
        UWeaponPendulumPropertiesDataAsset Weapon = Cast<UWeaponPendulumPropertiesDataAsset>(Properties);
        if (Weapon != nullptr && Weapon.ManualActionBehavior != nullptr && int32(Weapon.ManualActionBehavior.ShotsBeforeNeedingToTriggerAction) > 1)
            return int32(Weapon.ManualActionBehavior.ShotsBeforeNeedingToTriggerAction);
        UWeaponItemPropertiesDataAsset Older = Cast<UWeaponItemPropertiesDataAsset>(Properties);
        if (Older != nullptr && Older.bHasManualWeaponAction && Older.WeaponActionData.ShotsBeforeNeedingToTriggerAction > 1)
            return Older.WeaponActionData.ShotsBeforeNeedingToTriggerAction;
        if (Properties != nullptr && Properties.AmmoConfiguration != nullptr)
            return Properties.AmmoConfiguration.MaxAmmo;
        // Some guns still use the older kind of ammo.
        UDiscoveryItemAmmoComponent Ammo = UDiscoveryItemAmmoComponent::Get(Gun, NAME_None);
        return Ammo == nullptr ? 0 : Ammo.GetMaxAmmoInClip();
    }

    // Seconds from one shot, or one burst, to the next. 0 if unknown.
    float64 PeriodOf(AItem Gun)
    {
        if (Gun == nullptr)
            return 0.0;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Properties = Gun.GetItemProperties(Name, Size);
        float64 Period = 0.0;
        UWeaponPendulumPropertiesDataAsset Weapon = Cast<UWeaponPendulumPropertiesDataAsset>(Properties);
        if (Weapon != nullptr && Weapon.FiringBehavior != nullptr)
            Period = Weapon.FiringBehavior.GetFirePeriod();
        UWeaponItemPropertiesDataAsset Older = Cast<UWeaponItemPropertiesDataAsset>(Properties);
        if (Older != nullptr)
            Period = Older.PrimaryFiringProperties.GetFirePeriod();
        return Period;
    }

    // Longest time between two shots that still counts as holding fire.
    float64 LongestPause(AItem Gun)
    {
        return FMath::Max(0.35, PeriodOf(Gun) * 1.5);
    }

    // How many shots of the pattern are used up at this place on its curve. It goes back by itself
    // in a pause, but some guns take more than a second for that. 0 for guns without a pattern.
    int32 UsedOf(AItem Gun, float64 Place)
    {
        if (Gun == nullptr)
            return 0;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Properties = Gun.GetItemProperties(Name, Size);
        const URecoilProfileDataAsset Recoil;
        UWeaponPendulumPropertiesDataAsset Weapon = Cast<UWeaponPendulumPropertiesDataAsset>(Properties);
        if (Weapon != nullptr && Weapon.FiringBehavior != nullptr)
            Recoil = Weapon.FiringBehavior.RecoilProfile;
        UWeaponItemPropertiesDataAsset Older = Cast<UWeaponItemPropertiesDataAsset>(Properties);
        if (Older != nullptr)
            Recoil = Older.RecoilProfile;
        if (Recoil == nullptr)
            return 0;
        float64 From = 0.0;
        float64 To = 0.0;
        Recoil.Profile.RecoilCurvePitch.GetTimeRange(From, To);
        if (To - From <= 0.0)
            return 0;
        return FMath::Max(0, FMath::RoundToInt(Place / (To - From) * FMath::Max(1, Recoil.Profile.SampleCount)));
    }

    // Once per shot. Recoil only matters on the shooter's own computer.
    //@HookPrefix(UAimComponent::Fire)
    void BeforeFire(UAimComponent __instance)
    {
        if (__instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return;
        APawn Shooter = Cast<APawn>(__instance.GetOwner());
        if (Shooter == nullptr || !Shooter.IsLocallyControlled())
            return;
        UDiscoveryInventoryComponent Inventory = UDiscoveryInventoryComponent::Get(Shooter, NAME_None);
        AItem Gun = Inventory == nullptr ? nullptr : Inventory.GetEquippedItem();
        int32 Magazine = MagazineOf(Gun);
        if (Magazine <= 1)
            return;
        UTFPracticeRecoilState Now = Cast<UTFPracticeRecoilState>(UTFPracticeRecoilState.GetDefaultObject());
        float64 Time = Gameplay::GetTimeSeconds();
        float64 Pause = Time - Now.LastShot;
        if (Now.Aim.Get() != __instance || Now.Gun.Get() != Gun || Pause < 0.0)
            Now.Shots = 0;
        // In a pause the recoil settles by itself. The count goes back as far as the pattern did.
        else if (Pause > LongestPause(Gun))
            Now.Shots = FMath::Min(Now.Shots, UsedOf(Gun, __instance.GetRecoilManager().GetPitchCurveCurrentTime()));
        if (Now.Shots >= Magazine)
        {
            __instance.ResetRecoil();
            Now.Shots = 0;
        }
        Now.Aim = __instance;
        Now.Gun = Gun;
        Now.LastShot = Time;
        Now.Shots++;
    }
}
