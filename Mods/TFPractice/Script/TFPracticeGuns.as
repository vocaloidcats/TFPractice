// The guns, and every option in the menu. An option is a number from 0 up. All of them together
// travel and are saved as one line of numbers.

namespace TFPracticeGuns
{
    // Asset name and class, then Melee if it is no gun, or Gadget if it goes in a gadget slot. Only add at the end: the saved choice counts from the start.
    const FString List = "Mac11 L,LMG_LewisGun_01 H,SilencedPistol L,Pistol_Beretta93R L,Sniper_01 L,SMG_MP5_01 L,BattleRifle_01 L,AssaultRifleLight_01 L,Shotgun_RemingtonModel1900 L,ShotgunPumpAction_01 L,Firearm_Bow_01 L,AssaultRifle_01 M,Revolver M,Launcher_01 M,SMG_Medium_01 M,BattleRifleLeverAction_01 M,AssaultRifle_SCAR M,BattleRifle_02 M,AssaultRifle_Famas_01 M,Shotgun_03 M,ShotgunBreakAction_02 M,AssaultRifleHeavy_01 H,RevolverHeavy_01 H,LMG H,PistolDual_01 H,Shotgun_KS23 H,Shotgun_02 H,Launcher_03 H,HMG_Minigun_01 H,Flamethrower H,Crossbow_01 M,ThrowingKnives_01 L,Sword_02 L Melee,Melee_FoxTacticalElementum L Melee,Melee_DualBlades M Melee,Melee_RiotShield M Melee,Sledgehammer H Melee,Polearm_01 H Melee,SMG_Friendly_01 L Gadget";
    const int32 Count = 39;

    TArray<FString> Parts(int32 Gun)
    {
        TArray<FString> Rows;
        List.ParseIntoArray(Rows, ",", true);
        TArray<FString> Cells;
        Rows[FMath::Clamp(Gun, 0, Rows.Num() - 1)].ParseIntoArray(Cells, " ", true);
        return Cells;
    }

    bool IsMelee(int32 Gun)
    {
        return IsKind(Gun, "Melee");
    }

    bool IsGadget(int32 Gun)
    {
        return IsKind(Gun, "Gadget");
    }

    bool IsKind(int32 Gun, const FString&in Kind)
    {
        TArray<FString> Cells = Parts(Gun);
        return Cells.Num() > 2 && Cells[2] == Kind;
    }

    // The next one for the recoil trainer, where melee weapons have nothing to show.
    int32 After(int32 Gun)
    {
        int32 Next = (Gun + 1) % Count;
        while (IsMelee(Next))
            Next = (Next + 1) % Count;
        return Next;
    }

    EArchetypeSize SizeOf(int32 Gun)
    {
        FString Letter = Parts(Gun)[1];
        return Letter == "L" ? EArchetypeSize::Light : (Letter == "M" ? EArchetypeSize::Medium : EArchetypeSize::Heavy);
    }

    UDiscoveryItemCardDataAsset Find(const FString&in Item)
    {
        FString Name = "DA_ItemCard_" + Item;
        for (UDiscoveryItemCardDataAsset Card : ItemSubsystem::Get().GetAllItemCards())
        {
            if (Card != nullptr && Card.GetName().ToString() == Name)
                return Card;
        }
        return nullptr;
    }

    FString NameOf(int32 Gun)
    {
        UDiscoveryItemCardDataAsset Card = Find(Parts(Gun)[0]);
        if (Card == nullptr)
            return Parts(Gun)[0];
        UInventoryItemMetaData Info = UIMetaDataHelper::GetInventoryItemMetaData(Card.PersistenceDataAsset);
        if (Info != nullptr && !Info.ItemName.IsEmpty())
            return Info.ItemName.ToString();
        return Parts(Gun)[0];
    }
}

namespace TFPracticeSets
{
    const int32 Speed = 0;
    const int32 Bots = 1;
    const int32 Distance = 2;
    const int32 Crouch = 3;
    const int32 BotHealth = 4;
    const int32 BotClass = 5;
    const int32 Wall = 6;
    const int32 Pattern = 7;
    const int32 Guide = 8;
    const int32 Reload = 9;
    const int32 OwnHealth = 10;
    const int32 Spec = 11;
    // These have buttons of their own instead of a line of choices.
    const int32 Gun = 12;
    // What the bots do. Each one is 0 = off or 1 = on, and at least one is on.
    const int32 Strafing = 13;
    const int32 Dashing = 15;
    const int32 Pads = 16;
    const int32 Lines = 12;
    // How long a CUSTOM reload takes, in steps of 0.05 s. It has a line with - and +.
    const int32 ReloadTime = 14;
    const int32 LeastTime = 2;
    const int32 MostTime = 100;
    // 0 = the commentators talk, 1 = they are muted.
    const int32 Mute = 17;
    // What to aim at in the recoil trainer: 0 = the red dot, 1 = the head of a bot.
    const int32 Target = 18;
    // Bullet time in the recoil trainer: 0 = off, then 75, 50 and 25 % of the normal speed.
    const int32 Slow = 19;
    // In the scenarios: 0 = the gun has no recoil, 1 = it has.
    const int32 Kick = 20;
    // The bots on the tilted jump pads: Light, Medium, Heavy, mega. Each one is 0 = off or 1 = on, see RampOn.
    const int32 Ramps = 21;
    // The online leaderboards of the scenarios: 0 = off, nothing is sent, 1 = on.
    const int32 Online = 25;
    // How fast everything moves in the scenarios, see PaceOf. Only runs at the normal speed are kept.
    const int32 Pace = 26;
    const int32 NormalPace = 2;
    // 0 = every hit hurts the bots in the arena, 1 = of the bullets only those that hit the head.
    const int32 HeadsOnly = 27;
    // 1 = in the arena the player is thrown up again every time they land, see TFPracticeSky.as.
    const int32 Sky = 28;
    // The high score bar in the scenarios, see TFPracticeRace.as.
    const int32 Race = 29;
    // The fourth style of the bots, next to Strafing, Dashing and Pads: they just walk around.
    const int32 Simple = 30;
    const int32 Count = 31;

    // Name, then the choices. The number behind the name is the choice to start with.
    const FString Texts = "SPEED;1;SLOW|NORMAL|FAST|VERY FAST|CHANGING/HOW MANY BOTS;2;1|2|3|4|5|6/DISTANCE;0;ANY|CLOSE|MEDIUM|FAR/CROUCHING;0;OFF|ON/BOT HEALTH;0;NORMAL|DOUBLE|UNLIMITED/BOT CLASS;1;LIGHT|MEDIUM|HEAVY|RANDOM/START AT;1;5 M|10 M|15 M|20 M|30 M|50 M|75 M|100 M|125 M/RECOIL PATTERN;1;HIDDEN|SHOWN/MOVING DOT;1;OFF|ON/RELOADING;0;NEVER|NORMAL|CUSTOM/YOUR HEALTH;0;UNLIMITED|NORMAL/LIGHT CLASS ABILITY;0;DASH|GRAPPLE|NONE";
    const FString Styles = "STRAFING|DASHING|JUMP PADS|SIMPLE";
    const int32 StyleCount = 4;

    TArray<FString> Cells(int32 Option)
    {
        TArray<FString> Rows;
        Texts.ParseIntoArray(Rows, "/", true);
        TArray<FString> Found;
        Rows[Option].ParseIntoArray(Found, ";", true);
        return Found;
    }

    TArray<FString> Choices(int32 Option)
    {
        TArray<FString> Found;
        Cells(Option)[2].ParseIntoArray(Found, "|", true);
        return Found;
    }

    // The option that turns a style on: 0 = strafing, 1 = dashing, 2 = jump pads, 3 = simple.
    int32 StyleOption(int32 Style)
    {
        return Style == 0 ? Strafing : (Style == 1 ? Dashing : (Style == 2 ? Pads : Simple));
    }

    // The tilted pads and their bots are only there while JUMP PADS is on.
    bool RampOn(const TArray<int32>&in Values, int32 Index)
    {
        return Values[Pads] == 1 && Values[Ramps + Index] == 1;
    }

    // All styles that are on as one number: 1 for strafing, 2 for dashing, 4 for jump pads, 8 for simple.
    int32 StyleBits(const TArray<int32>&in Values)
    {
        return Values[Strafing] + 2 * Values[Dashing] + 4 * Values[Pads] + 8 * Values[Simple];
    }

    FString StyleTitle(const TArray<int32>&in Values)
    {
        // More than two names are too long for the corner.
        if (Values[Strafing] + Values[Dashing] + Values[Pads] + Values[Simple] > 2)
            return "MIXED";
        TArray<FString> Names;
        Styles.ParseIntoArray(Names, "|", true);
        FString Title;
        for (int32 Style = 0; Style < StyleCount; Style++)
        {
            if (Values[StyleOption(Style)] == 1)
                Title += (Title.IsEmpty() ? "" : " + ") + Names[Style];
        }
        return Title;
    }

    // In cm.
    float64 WallDistance(int32 Choice)
    {
        FString Metres;
        FString Rest;
        if (!Choices(Wall)[Choice].Split(" ", Metres, Rest))
            return 1000.0;
        return 100.0 * float64(String::Conv_StringToInt(Metres));
    }

    // How fast time runs while the player fires.
    float64 SlowSpeed(int32 Choice)
    {
        return 1.0 - 0.25 * float64(Choice);
    }

    // 50, 75, 100, 125 and 150 %.
    float64 PaceOf(int32 Choice)
    {
        return 0.5 + 0.25 * float64(Choice);
    }

    float64 Seconds(int32 Steps)
    {
        return 0.05 * float64(Steps);
    }

    int32 Most(int32 Option)
    {
        if (Option == ReloadTime)
            return MostTime;
        if (Option == Strafing || Option == Dashing || Option == Pads || Option == Simple || Option == Mute || Option == Target || Option == Kick || Option == HeadsOnly || Option == Sky || (Option >= Ramps && Option < Pace))
            return 1;
        if (Option == Race)
            return 2;
        if (Option == Slow)
            return 3;
        if (Option == Pace)
            return 4;
        return Option == Gun ? TFPracticeGuns::Count - 1 : Choices(Option).Num() - 1;
    }

    TArray<int32> Defaults()
    {
        TArray<int32> Values;
        for (int32 Option = 0; Option < Lines; Option++)
            Values.Add(String::Conv_StringToInt(Cells(Option)[1]));
        Values.Add(0);
        Values.Add(1);
        Values.Add(7);
        Values.Add(0);
        Values.Add(0);
        Values.Add(0);
        Values.Add(0);
        Values.Add(0);
        Values.Add(0);
        for (int32 Index = 0; Index < 4; Index++)
            Values.Add(1);
        // Number 25 is off until the player turns it on.
        Values.Add(0);
        Values.Add(NormalPace);
        Values.Add(0);
        Values.Add(0);
        Values.Add(1);
        Values.Add(0);
        return Values;
    }

    FString Write(const TArray<int32>&in Values)
    {
        FString Text;
        for (int32 Value : Values)
        {
            Text.Append(Value);
            Text += ";";
        }
        return Text;
    }

    // False if this is not a line written by Write.
    bool Read(const FString&in Text, TArray<int32>&inout Values)
    {
        if (Text.Len() > 200)
            return false;
        TArray<FString> Parts;
        Text.ParseIntoArray(Parts, ";", true);
        // Before 1.5.0 there was no reload time, and before 1.6.0 only one style for all bots.
        if (Parts.Num() < Strafing + 1)
            return false;
        TArray<int32> Found = Defaults();
        for (int32 Option = 0; Option < FMath::Min(Count, Parts.Num()); Option++)
            Found[Option] = FMath::Clamp(String::Conv_StringToInt(Parts[Option]), Option == ReloadTime ? LeastTime : 0, Most(Option));
        if (Parts.Num() <= Pads)
        {
            int32 Old = String::Conv_StringToInt(Parts[Strafing]);
            // There were three of them, and the number after the last one stood for all.
            for (int32 Style = 0; Style < 3; Style++)
                Found[StyleOption(Style)] = Old == Style || Old == 3 ? 1 : 0;
        }
        if (StyleBits(Found) == 0)
            Found[Strafing] = 1;
        Values = Found;
        return true;
    }
}
