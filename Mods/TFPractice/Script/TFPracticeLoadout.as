// The loadout station in the hall: it opens the game's own loadout menu, with sights, abilities and gadgets.
// The game only takes a loadout from a player while that menu may be open, and only the saved ones of their
// account. Here the range takes what was picked by itself and hands it out with every new body. Nothing in the
// account changes. Server first, the player's screen at the end of this file.

class UTFPracticeLoadoutState : UObject
{
    // This script itself hands something out right now.
    bool bGiving = false;
    TWeakObjectPtr<AActor> Station;
    FString WorldName;

    // On the player's PC: waiting for the menu, and the menu is on the screen.
    float64 Wanted = 0.0;
    bool bShown = false;
    TWeakObjectPtr<UDraftingOverlay> Overlay;
}

// What somebody picked. Names of item cards and sights instead of the things themselves, because it is also saved.
struct FTFPracticeKit
{
    // For Light, Medium and Heavy the items slot by slot, separated by commas. Empty = nothing picked yet.
    TArray<FString> Decks;
    // Weapon:sight.
    TArray<FString> Sights;
    // The last loadout that came from the menu, for the looks.
    FContestantPack Taken;
    bool bTaken = false;
    // The game's menu may be open.
    bool bOpen = false;
    // Until when something that was still on its way counts.
    float64 OpenUntil = 0.0;
    // Counts up with everything picked.
    int32 Count = 0;
}

namespace TFPracticeLoadout
{
    const FString StationClass("/Game/Discovery/Maps/MP/MP_PracticeRange_01/Blueprints/LockerRoom/BP_TutorialLoadoutStation.BP_TutorialLoadoutStation_C");
    // Under its sign, see make_range.py. It looks at the place where players start.
    const FVector StationSpot(-1100.0, 1000.0, 0.0);
    const FString CardStart("DA_ItemCard_");

    UTFPracticeLoadoutState State()
    {
        return Cast<UTFPracticeLoadoutState>(UTFPracticeLoadoutState.GetDefaultObject());
    }

    // Not in the scenarios, where everybody has the same, and not in the room for fights.
    bool IsAllowed(int32 Mode)
    {
        return Mode >= 0 && Mode <= 2;
    }

    int32 ClassOf(EArchetypeSize Size)
    {
        return Size == EArchetypeSize::Light ? 0 : (Size == EArchetypeSize::Medium ? 1 : 2);
    }

    FString NameOf(const UDiscoveryItemCardDataAsset Card)
    {
        if (Card == nullptr)
            return "-";
        FString Name = Card.GetName().ToString();
        return Name.StartsWith(CardStart) ? Name.RightChop(CardStart.Len()) : Name;
    }

    // The number of a weapon in TFPracticeGuns::List, or -1.
    int32 GunOf(const FString&in Name)
    {
        for (int32 Gun = 0; Gun < TFPracticeGuns::Count; Gun++)
        {
            if (TFPracticeGuns::Parts(Gun)[0] == Name)
                return Gun;
        }
        return -1;
    }

    UWeaponAttachmentDataAsset FindSight(const UDiscoveryItemCardDataAsset Gun, const FString&in Name)
    {
        for (UWeaponAttachmentDataAsset Sight : DiscoveryWeaponAttachments::GetCompatibleSightsForWeapon(Gun))
        {
            if (Sight != nullptr && Sight.GetName().ToString() == Name)
                return Sight;
        }
        return nullptr;
    }

    // ---- What the menu sends ----

    void SetSight(FTFPracticeKit&inout Kit, const FString&in Gun, const FString&in Sight)
    {
        for (FString& Row : Kit.Sights)
        {
            if (Row.StartsWith(Gun + ":"))
            {
                Row = Gun + ":" + Sight;
                return;
            }
        }
        if (Kit.Sights.Num() < 80)
            Kit.Sights.Add(Gun + ":" + Sight);
    }

    void Take(FTFPracticePerson&inout Person, const FContestantPack&in Pack)
    {
        if (!Pack.IsPopulated() || !Pack.IsArchetypeValid() || Pack.Deck.LoadoutSlots.Num() > 12)
            return;
        int32 Class = ClassOf(Pack.GetArchetypeSize());
        FString Deck;
        int32 Gun = -1;
        int32 Spec = -1;
        for (const FDeckSlot& Slot : Pack.Deck.LoadoutSlots)
        {
            FString Name = NameOf(Slot.ItemCard);
            bool bMay = Slot.ItemCard != nullptr && ContestantPackUtils::CanContestantPackUseItem(Pack, Slot.ItemCard, true);
            if (Slot.SlotItemTypes.Contains(EDiscoveryItemType::Weapon))
            {
                Gun = bMay ? GunOf(Name) : -1;
                // Nothing in this slot, or a weapon of some event: the one they have stays, if it fits.
                int32 Before = Person.Settings[TFPracticeSets::Gun];
                if (Gun < 0 && ClassOf(TFPracticeGuns::SizeOf(Before)) == Class && !TFPracticeGuns::IsGadget(Before))
                    Gun = Before;
                Name = Gun < 0 ? FString("-") : TFPracticeGuns::Parts(Gun)[0];
            }
            else if (!bMay)
                Name = "-";
            if (Slot.SlotItemTypes.Contains(EDiscoveryItemType::Skill))
                Spec = Name == "EvasiveDash" ? 0 : (Name == "GrappleHook" ? 1 : (Name == "-" ? 2 : -1));
            Deck += (Deck.IsEmpty() ? "" : ",") + Name;
        }
        // Without a weapon there is nothing to practise with.
        if (Gun < 0 || ClassOf(TFPracticeGuns::SizeOf(Gun)) != Class)
            return;
        Person.Kit.Decks[Class] = Deck;
        for (const FSelectedWeaponAttachment& Attached : Pack.Contestant.WeaponAttachments)
        {
            if (Attached.Weapon != nullptr && Attached.Attachment != nullptr && FindSight(Attached.Weapon, Attached.Attachment.GetName().ToString()) != nullptr)
                SetSight(Person.Kit, NameOf(Attached.Weapon), Attached.Attachment.GetName().ToString());
        }
        Person.Kit.Taken = Pack;
        Person.Kit.bTaken = true;
        Person.Kit.Count++;
        Person.Settings[TFPracticeSets::Gun] = Gun;
        if (Class == 0 && Spec >= 0)
            Person.Settings[TFPracticeSets::Spec] = Spec;
        // It was still on its way when the menu closed.
        if (!Person.Kit.bOpen)
            Person.bGunLater = true;
    }

    //@HookPrefix(ADiscoveryPlayerState::SetContestantPack_Server)
    bool BeforeSetPack(ADiscoveryPlayerState __instance, const FContestantPack&inout NewValue, const bool bFromUntrustedClient)
    {
        if (!bFromUntrustedClient || State().bGiving || !System::IsServer() || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return true;
        for (FTFPracticePerson& Person : TFPracticeCore::State().People)
        {
            if (TFPracticeCore::PlayerOf(Person.Controller.Get()) != __instance)
                continue;
            float64 Left = Person.Kit.OpenUntil - Gameplay::GetTimeSeconds();
            if (!Person.Kit.bOpen && (Left < 0.0 || Left > 2.0))
                return true;
            Take(Person, NewValue);
            return false;
        }
        return true;
    }

    // Another ability chosen in the range's own menu.
    void SetSpec(FTFPracticePerson&inout Person, int32 Spec)
    {
        TArray<FString> Names;
        Person.Kit.Decks[0].ParseIntoArray(Names, ",", true);
        FDeck Empty = ContestantPackUtils::CreateEmptyDeck();
        if (Names.Num() == 0 || Names.Num() > Empty.LoadoutSlots.Num())
            return;
        FString Deck;
        for (int32 Slot = 0; Slot < Names.Num(); Slot++)
        {
            if (Empty.LoadoutSlots[Slot].SlotItemTypes.Contains(EDiscoveryItemType::Skill))
                Names[Slot] = Spec == 0 ? "EvasiveDash" : (Spec == 1 ? "GrappleHook" : "-");
            Deck += (Deck.IsEmpty() ? "" : ",") + Names[Slot];
        }
        Person.Kit.Decks[0] = Deck;
        Person.Kit.Count++;
    }

    // ---- Handing out ----

    // The sight somebody picked for this weapon. False if it is on it already, or if they never picked one.
    bool AddSight(const FTFPracticeKit&in Kit, FContestantPack&inout Pack, const UDiscoveryItemCardDataAsset Gun)
    {
        FString Name = NameOf(Gun) + ":";
        UWeaponAttachmentDataAsset Sight = nullptr;
        for (const FString& Row : Kit.Sights)
        {
            if (Row.StartsWith(Name))
                Sight = FindSight(Gun, Row.RightChop(Name.Len()));
        }
        if (Sight == nullptr)
            return false;
        for (int32 Index = Pack.Contestant.WeaponAttachments.Num() - 1; Index >= 0; Index--)
        {
            const FSelectedWeaponAttachment& Attached = Pack.Contestant.WeaponAttachments[Index];
            if (Attached.Weapon != Gun || Attached.Attachment == nullptr || !Attached.Attachment.IsSameCategory(Sight))
                continue;
            if (Attached.Attachment == Sight)
                return false;
            Pack.Contestant.WeaponAttachments.RemoveAt(Index);
        }
        FSelectedWeaponAttachment Fresh;
        Fresh.Weapon = Gun;
        Fresh.Attachment = Sight;
        Pack.Contestant.WeaponAttachments.Add(Fresh);
        return true;
    }

    // Something from the station for the class they play.
    bool HasPicked(const FTFPracticePerson&in Person)
    {
        int32 Gun = Person.Settings[TFPracticeSets::Gun];
        return !TFPracticeGuns::IsGadget(Gun) && !Person.Kit.Decks[ClassOf(TFPracticeGuns::SizeOf(Gun))].IsEmpty();
    }

    // Just one gun and the ability from the range's menu, or everything picked at the station.
    void Equip(FTFPracticePerson&inout Person)
    {
        ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(Person.Controller.Get());
        if (Player == nullptr)
            return;
        int32 Gun = Person.Settings[TFPracticeSets::Gun];
        EArchetypeSize Size = TFPracticeGuns::SizeOf(Gun);
        bool bGadget = TFPracticeGuns::IsGadget(Gun);
        // In the scenarios nobody moves by themselves.
        FString Spec = "-";
        if (Size == EArchetypeSize::Light && !TFPracticeTracks::IsTrack(Person.Mode))
            Spec = Person.Settings[TFPracticeSets::Spec] == 0 ? "EvasiveDash" : (Person.Settings[TFPracticeSets::Spec] == 1 ? "GrappleHook" : "-");
        TArray<FString> Names;
        if (!bGadget && IsAllowed(Person.Mode))
            Person.Kit.Decks[ClassOf(Size)].ParseIntoArray(Names, ",", true);

        // A new name every time, so that the saved loadouts in the player's menu stay as they are.
        FContestantPack Pack = ContestantPackUtils::CreateEmptyContestantPack(Size);
        FContestantPack Before = Person.Kit.bTaken ? Person.Kit.Taken : Player.GetSelectedContestantPack();
        if (Before.IsPopulated())
            Pack.Contestant = Before.Contestant;
        // The one that was picked in the menu is the same there.
        if (Person.Kit.bTaken && Names.Num() > 0 && Before.GetArchetypeSize() == Size)
            Pack.PackId = Before.PackId;
        Person.Kit.bTaken = false;
        UDiscoveryItemCardDataAsset Card = TFPracticeGuns::Find(TFPracticeGuns::Parts(Gun)[0]);
        bool bGiven = false;
        for (int32 Index = 0; Index < Pack.Deck.LoadoutSlots.Num(); Index++)
        {
            FDeckSlot& Slot = Pack.Deck.LoadoutSlots[Index];
            // There are several slots for gadgets, and one is enough.
            if (!bGiven && Slot.SlotItemTypes.Contains(bGadget ? EDiscoveryItemType::Gadget : EDiscoveryItemType::Weapon))
            {
                Slot.ItemCard = Card;
                bGiven = true;
            }
            else if (Names.IsValidIndex(Index))
                Slot.ItemCard = Names[Index] == "-" ? nullptr : TFPracticeGuns::Find(Names[Index]);
            else if (Slot.SlotItemTypes.Contains(EDiscoveryItemType::Skill) && Spec != "-")
                Slot.ItemCard = TFPracticeGuns::Find(Spec);
        }

        UTFPracticeLoadoutState Now = State();
        Now.bGiving = true;
        UPlayerContestantPackSelectionComponent Rules = Player.PlayerPackSelectionComponent;
        Rules.SetPlayerPackSelectionMode_Server(EContestantPackSelectionMode::None);
        Player.SetContestantPack_Server(Pack, false, true);
        // TFDuelsSights has put the sights of the account on it by now, if it is there. What was picked here goes first.
        FContestantPack Given = Player.GetSelectedContestantPack();
        if (AddSight(Person.Kit, Given, Card))
        {
            Rules.SetPlayerPackSelectionMode_Server(EContestantPackSelectionMode::AllowAnything_DisableValidation);
            Player.SetContestantPack_Server(Given, true);
            Rules.SetPlayerPackSelectionMode_Server(EContestantPackSelectionMode::None);
        }
        Now.bGiving = false;
    }

    // ---- Opening and closing ----

    void SetOpen(FTFPracticePerson&inout Person, bool bOpen)
    {
        ADiscoveryPlayerState Player = TFPracticeCore::PlayerOf(Person.Controller.Get());
        if (Player == nullptr || Person.Kit.bOpen == bOpen || (bOpen && (!IsAllowed(Person.Mode) || Person.bNeedsSpawn)))
            return;
        Person.Kit.bOpen = bOpen;
        UTFPracticeLoadoutState Now = State();
        Now.bGiving = true;
        Player.PlayerPackSelectionComponent.SetPlayerPackSelectionMode_Server(bOpen ? EContestantPackSelectionMode::AllowAnything_DisableValidation : EContestantPackSelectionMode::None);
        Now.bGiving = false;
        if (bOpen)
            return;
        Person.Kit.OpenUntil = Gameplay::GetTimeSeconds() + 1.5;
        if (Person.Kit.bTaken)
            Person.bGunLater = true;
    }

    void Open(AController From, bool bOpen)
    {
        int32 Index = TFPracticeCore::IndexOf(From);
        if (Index >= 0)
            SetOpen(TFPracticeCore::State().People[Index], bOpen);
    }

    void Update(ADiscoveryGameState GameState, const FString&in WorldName)
    {
        UTFPracticeLoadoutState Now = State();
        if (Now.WorldName == WorldName)
            return;
        Now.WorldName = WorldName;
        Now.bGiving = false;
        UClass Found = FSoftClassPath(StationClass).TryLoadClass();
        AActor Made = Found == nullptr ? nullptr : SpawnActor(TSubclassOf<AActor>(Found), StationSpot, FRotator(0.0, 180.0, 0.0));
        if (Made == nullptr)
            Error("[TFPractice] Could not make the loadout station.");
        Now.Station = Made;
    }

    // ---- Saving ----

    // The items of each class and the sights, one line each. The player's PC keeps it.
    FString Write(const FTFPracticeKit&in Kit)
    {
        FString Text;
        Text.Append(Kit.Count);
        for (const FString& Deck : Kit.Decks)
            Text += "\n" + (Deck.IsEmpty() ? FString("none") : Deck);
        for (const FString& Row : Kit.Sights)
            Text += "\n" + Row;
        return Text;
    }

    // From a file, so it may say anything: only what the game knows, and only in the right place.
    bool Read(const FString&in Text, FTFPracticeKit&inout Kit)
    {
        TArray<FString> Rows;
        if (Text.Len() > 12000)
            return false;
        Text.ParseIntoArray(Rows, "\n", true);
        if (Rows.Num() < 4)
            return false;
        for (int32 Class = 0; Class < 3; Class++)
        {
            FContestantPack Pack = ContestantPackUtils::CreateEmptyContestantPack(Class == 0 ? EArchetypeSize::Light : (Class == 1 ? EArchetypeSize::Medium : EArchetypeSize::Heavy));
            TArray<FString> Names;
            Rows[Class + 1].ParseIntoArray(Names, ",", true);
            if (Names.Num() != Pack.Deck.LoadoutSlots.Num())
                continue;
            FString Deck;
            for (int32 Slot = 0; Slot < Names.Num(); Slot++)
            {
                UDiscoveryItemCardDataAsset Card = TFPracticeGuns::Find(Names[Slot]);
                UDiscoveryItemDataAsset Item = Card == nullptr ? nullptr : Card.GetItem();
                bool bFits = Item != nullptr && Pack.Deck.LoadoutSlots[Slot].SlotItemTypes.Contains(Item.ItemType) && ContestantPackUtils::CanContestantPackUseItem(Pack, Card, true);
                Deck += (Slot == 0 ? "" : ",") + (bFits ? Names[Slot] : FString("-"));
            }
            Kit.Decks[Class] = Deck;
        }
        for (int32 Row = 4; Row < Rows.Num(); Row++)
        {
            FString Gun;
            FString Sight;
            if (!Rows[Row].Split(":", Gun, Sight) || GunOf(Gun) < 0 || FindSight(TFPracticeGuns::Find(Gun), Sight) == nullptr)
                continue;
            SetSight(Kit, Gun, Sight);
        }
        return true;
    }

    // What they picked the last time they were here.
    void Restore(AController From, const FString&in Text)
    {
        int32 Index = TFPracticeCore::IndexOf(From);
        if (Index < 0 || TFPracticeCore::State().People[Index].Kit.Count > 0)
            return;
        FTFPracticePerson& Person = TFPracticeCore::State().People[Index];
        if (Read(Text, Person.Kit))
        {
            Person.Kit.Count = 1;
            Person.bGunLater = true;
        }
    }

    // ---- On the player's own PC ----

    // The station answers on the player's own PC. The game's handler only knows the screen of its tutorial.
    //@HookPrefix(ATutorialLoadoutStation::OnTrigger)
    bool BeforeStation(ATutorialLoadoutStation __instance, AActor Interactor)
    {
        if (__instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld()))
            return true;
        APawn Body = Cast<APawn>(Interactor);
        if (Body != nullptr && Body.IsLocallyControlled() && Cast<APlayerController>(Body.GetController()) != nullptr)
            Want();
        return false;
    }

    // Asks for the menu. It opens once the server allows it.
    void Want()
    {
        ATFPracticeLink Link = TFPracticeTrainer::State().Link.Get();
        if (Link == nullptr || !IsAllowed(Link.Mode) || State().bShown)
            return;
        State().Wanted = 3.0;
        Link.ServerLoadout(true);
    }

    UDiscoveryGameplayLoopScreen ScreenOf(APlayerController Local)
    {
        ADiscoveryHUD Hud = Cast<ADiscoveryHUD>(Local.GetHUD());
        if (Hud == nullptr || Hud.ScreenRouter == nullptr || Hud.ScreenRouter.GetRootWidget() == nullptr)
            return nullptr;
        return Cast<UDiscoveryGameplayLoopScreen>(Hud.ScreenRouter.GetRootWidget().ViewPanel.GetActiveWidget());
    }

    // Every frame. Screen keeps the mouse while the menu is open.
    void Update_Client(APlayerController Local, ATFPracticeLink Link, UObject Screen, float64 DeltaTime)
    {
        UTFPracticeLoadoutState Now = State();
        UDraftingOverlay Overlay = Now.Overlay.Get();
        if (Now.bShown)
        {
            bool bThere = Overlay != nullptr && Overlay.IsDraftingCurrentlyOpened();
            if (bThere && Link.bLoadout)
            {
                if (!Local.GetbShowMouseCursor())
                    TFPracticeMouse::Take(Local, Screen);
                return;
            }
            // Closed by the player, or taken away: they went somewhere else.
            Now.bShown = false;
            Now.Wanted = 0.0;
            if (bThere)
                Overlay.Hide();
            if (Overlay != nullptr)
                Overlay.ShowLoadoutSelection(false);
            TFPracticeMouse::GiveBack(Local, Screen);
            Link.ServerLoadout(false);
            return;
        }
        if (Now.Wanted <= 0.0)
            return;
        Now.Wanted -= DeltaTime;
        if (Link.bLoadout && PackSelectionMode::GetPackSelectionModeForPlayer(Local.GetPlayerState()) != EContestantPackSelectionMode::None)
        {
            UDiscoveryGameplayLoopScreen Found = ScreenOf(Local);
            if (Found != nullptr && Found.DraftingOverlay != nullptr)
            {
                Now.Overlay = Found.DraftingOverlay;
                Now.bShown = true;
                Now.Wanted = 0.0;
                TFPracticeMouse::Take(Local, Screen);
                Found.DraftingOverlay.ShowLoadoutSelection(true);
                Found.DraftingOverlay.Show();
                return;
            }
        }
        if (Now.Wanted <= 0.0)
        {
            Warning("[TFPractice] The loadout menu did not open.");
            Link.ServerLoadout(false);
        }
    }

    // F4 closes it too. False if it was not open.
    bool CloseMenu()
    {
        UDraftingOverlay Overlay = State().Overlay.Get();
        if (!State().bShown || Overlay == nullptr)
            return false;
        Overlay.Hide();
        return true;
    }

    // A new map: whatever was open is gone.
    void Forget_Client()
    {
        State().bShown = false;
        State().Wanted = 0.0;
    }

    // What is picked here must not become the loadout of the account.
    //@HookPrefix(UPackSelectionDraftingWidget::PersistLastUsedPack)
    bool BeforePersist(UPackSelectionDraftingWidget __instance)
    {
        return __instance == nullptr || !TFPracticeCore::IsHere(__instance.GetWorld());
    }
}
