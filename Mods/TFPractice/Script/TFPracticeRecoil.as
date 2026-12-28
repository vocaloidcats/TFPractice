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
    // 0 if unknown.
    int32 MagazineOf(AItem Gun)
    {
        if (Gun == nullptr)
            return 0;
        TOptional<FName> Name;
        TOptional<EArchetypeSize> Size;
        UItemPropertiesDataAsset Properties = Gun.GetItemProperties(Name, Size);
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
        // Letting go of the trigger ends the count: the recoil settles by itself then.
        float64 Pause = Time - Now.LastShot;
        if (Now.Aim.Get() != __instance || Now.Gun.Get() != Gun || Pause < 0.0 || Pause > LongestPause(Gun))
            Now.Shots = 0;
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
