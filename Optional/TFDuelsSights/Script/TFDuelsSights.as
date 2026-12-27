// Runs on the server only and must be trusted there, because contestants are account data.
// It only reads a player's own contestants and copies weapon looks into the pack for this round.
//
// The game only brings the contestant a player last selected into the match, while sights, skins
// and charms are saved per contestant. TFDuels, TFPractice and TFMGE change the class all the
// time, so the other classes would miss theirs.
class UTFDuelsSightsState : UObject
{
    // Set while the changed pack is being applied, so it is not changed twice.
    bool bApplying = false;
}

namespace TFDuelsSights
{
    // The maps of TFDuels and TFPractice, and SYS$HORIZON in the Development mode, where TFMGE is
    // played. None of the three has to be installed.
    bool IsHere(const UWorld World)
    {
        if (World == nullptr)
            return false;
        FString Path = World.GetPathName();
        return Path.StartsWith("/TFDuels/") || Path.StartsWith("/TFPractice/")
            || (Path.Contains("MP_Arena_02") && Cast<ADevelopmentGameState>(DiscoveryGameState::GetGameState()) != nullptr);
    }

    // The player's contestant of this size, preferring one that carries the gun, then one that has
    // a sight for it, then one that has a skin for it. -1 = none.
    int32 FindOwn(const TArray<FContestantPack>&in Own, EArchetypeSize Size, const UDiscoveryItemCardDataAsset Gun)
    {
        int32 Best = -1;
        int32 BestScore = -1;
        for (int32 Index = 0; Index < Own.Num(); Index++)
        {
            if (!Own[Index].IsArchetypeValid() || Own[Index].GetArchetypeSize() != Size)
                continue;
            int32 Score = 0;
            for (const FDeckSlot& Slot : Own[Index].Deck.LoadoutSlots)
            {
                if (Slot.ItemCard == Gun)
                    Score = Score | 4;
            }
            for (const FSelectedWeaponAttachment& Attached : Own[Index].Contestant.WeaponAttachments)
            {
                if (Attached.Weapon == Gun && Attached.Attachment != nullptr)
                    Score = Score | 2;
            }
            for (const FSelectedWeaponSkin& Worn : Own[Index].Contestant.WeaponSkins)
            {
                if (Worn.Weapon == Gun && Worn.Skin != nullptr)
                    Score = Score | 1;
            }
            if (Score > BestScore)
            {
                BestScore = Score;
                Best = Index;
            }
        }
        return Best;
    }

    //@HookPrefix(ADiscoveryPlayerState::SetContestantPack_Server)
    bool BeforeSetPack(ADiscoveryPlayerState __instance, const FContestantPack&inout NewValue, const bool bFromUntrustedClient, const bool bIgnoreGameplayCheck, const TArray<FCosmeticOverride>&inout CosmeticOverrides)
    {
        UTFDuelsSightsState State = Cast<UTFDuelsSightsState>(UTFDuelsSightsState.GetDefaultObject());
        if (State.bApplying || bFromUntrustedClient || !System::IsServer() || !IsHere(__instance.GetWorld()))
            return true;
        APlayerController Player = Cast<APlayerController>(__instance.GetOwner());
        if (Player == nullptr)
            return true;
        UContestantPackManager Manager = UContestantPackManager::Get(Player, NAME_None);
        if (Manager == nullptr || !Manager.IsInitialized())
            return true;
        const UDiscoveryItemCardDataAsset Gun = nullptr;
        for (const FDeckSlot& Slot : NewValue.Deck.LoadoutSlots)
        {
            if (Slot.ItemCard != nullptr && Slot.SlotItemTypes.Contains(EDiscoveryItemType::Weapon))
                Gun = Slot.ItemCard;
        }
        if (Gun == nullptr)
            return true;
        TArray<FContestantPack> Own = Manager.GetCurrentPacksToUse();
        int32 Index = FindOwn(Own, NewValue.GetArchetypeSize(), Gun);
        FString Line = "[TFDuelsSights] " + Gun.GetName().ToString() + ": ";
        Line.Append(Own.Num());
        Line += " contestants, ";
        if (Index < 0)
        {
            Log(Line + "none of this class");
            return true;
        }
        FContestantPack Pack = NewValue;
        Pack.Contestant.OverrideItemAndWeaponVisualCosmetics(Own[Index].Contestant);
        FString Sight = "default sight";
        for (const FSelectedWeaponAttachment& Attached : Pack.Contestant.WeaponAttachments)
        {
            if (Attached.Weapon == Gun && Attached.Attachment != nullptr)
                Sight = Attached.Attachment.GetName().ToString();
        }
        Log(Line + Sight);
        State.bApplying = true;
        __instance.SetContestantPack_Server(Pack, false, bIgnoreGameplayCheck, CosmeticOverrides);
        State.bApplying = false;
        return false;
    }
}