// The high score bar of the scenarios: where the player is now, and where the high score was at this
// time. Nobody knows how a high score came together, so it counts as if it had been made evenly. Drawn by
// TFPracticeScore.as, layout: Assets/WBP_Race, made by make_practice.py. Runs on the player's own PC.

namespace TFPracticeRace
{
    // The setting: no bar, the own best, or the player picked for this scenario.
    const int32 Off = 0;
    const int32 Own = 1;
    const int32 Picked = 2;
    // The bar, in pixels. Keep in step with make_practice.py.
    const float64 Wide = 688.0;
    // Before that, a guess about the end would jump around.
    const float64 First = 2.0;

    int32 Choice()
    {
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() >= TFPracticeSets::Count ? Settings[TFPracticeSets::Race] : Own;
    }

    // What to beat, or -1, and whose it is.
    int32 GoalOf(int32 Mode, bool bRecoil, int32 Gun, int32 Input, FString&out Name)
    {
        Name = "Your best";
        if (Choice() == Off)
            return -1;
        // ---- Picked ----
        FString Key = TFPracticeScore::Start(Mode, bRecoil);
        if (Choice() == Picked && TFPracticePick::State().Points.Contains(Key))
        {
            Name = TFPracticePick::State().Names[Key];
            return TFPracticePick::State().Points[Key];
        }
        // ---- Own ----
        int32 Best = TFPracticeScore::BestOf(Mode, bRecoil, Gun, Input);
        return Best > 0 ? Best : -1;
    }

    // Against time: how many seconds these points took.
    float64 SecondsOf(int32 Goal)
    {
        return FMath::Max(1.0, TFPracticeScore::AirSeconds - float64(Goal) / 100.0);
    }

    // How far it goes: to the points of the high score, or against time to the last bot.
    float64 EndOf(int32 Mode, int32 Goal)
    {
        return TFPracticeScore::IsAgainstTime(Mode) ? float64(TFPracticeFlock::AirBots) : float64(Goal);
    }

    // How far the high score was at this time.
    float64 GoalAt(int32 Mode, int32 Goal, float64 Time)
    {
        float64 Whole = TFPracticeScore::IsAgainstTime(Mode) ? SecondsOf(Goal) : TFPracticeScore::RunSeconds;
        return EndOf(Mode, Goal) * FMath::Clamp(Time / Whole, 0.0, 1.0);
    }

    // The points at the end if it goes on like this, or -1. Mine is points, or against time bots.
    int32 PaceOf(int32 Mode, float64 Mine, float64 Time)
    {
        if (Time < First)
            return -1;
        if (!TFPracticeScore::IsAgainstTime(Mode))
            return FMath::RoundToInt(Mine / Time * TFPracticeScore::RunSeconds);
        if (Mine <= 0.0)
            return -1;
        return FMath::RoundToInt(100.0 * FMath::Max(0.0, TFPracticeScore::AirSeconds - Time * float64(TFPracticeFlock::AirBots) / Mine));
    }

    // How far ahead, in points or against time in seconds. Behind is less than nothing.
    float64 LeadOf(int32 Mode, int32 Goal, float64 Mine, float64 Time)
    {
        if (!TFPracticeScore::IsAgainstTime(Mode))
            return Mine - GoalAt(Mode, Goal, Time);
        return SecondsOf(Goal) * Mine / float64(TFPracticeFlock::AirBots) - Time;
    }

    FString LeadText(int32 Mode, float64 Lead)
    {
        if (TFPracticeScore::IsAgainstTime(Mode))
            return FString(Lead >= 0.0 ? "+" : "") + TFPracticeResult::Decimal(Lead, 1) + " s";
        FString Text = Lead >= 0.0 ? "+" : "";
        Text.Append(FMath::RoundToInt(Lead));
        return Text;
    }
}
