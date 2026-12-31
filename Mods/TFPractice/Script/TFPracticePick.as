// The players from the leaderboard to race against in the scenarios, one for each list, see
// TFPracticeRace.as. Kept in race.txt. Runs on the player's own PC.

class UTFPracticePickState : UObject
{
    bool bLoaded = false;
    // For a scenario with or without recoil: the points and the name of the player who was picked.
    TMap<FString, int32> Points;
    TMap<FString, FString> Names;
}

namespace TFPracticePick
{
    // A line for each: scenario and recoil, points, name.
    UTFPracticePickState State()
    {
        UTFPracticePickState Now = Cast<UTFPracticePickState>(UTFPracticePickState.GetDefaultObject());
        if (Now.bLoaded)
            return Now;
        Now.bLoaded = true;
        FString Text;
        if (!RD_ModStorage::ReadText("race.txt", Text))
            return Now;
        TArray<FString> Lines;
        Text.ParseIntoArray(Lines, "\n", true);
        for (int32 Index = 0; Index < Lines.Num() && Index < 100; Index++)
        {
            TArray<FString> Cells;
            Lines[Index].ParseIntoArray(Cells, "\t", true);
            if (Cells.Num() != 3 || String::Conv_StringToInt(Cells[1]) <= 0)
                continue;
            Now.Points.Add(Cells[0], FMath::Min(99999, String::Conv_StringToInt(Cells[1])));
            Now.Names.Add(Cells[0], Cells[2].Left(24));
        }
        return Now;
    }

    void Pick(int32 Mode, bool bRecoil, const FString&in Name, int32 Points)
    {
        UTFPracticePickState Now = State();
        Now.Points.Add(TFPracticeScore::Start(Mode, bRecoil), Points);
        Now.Names.Add(TFPracticeScore::Start(Mode, bRecoil), Name);
        FString Text;
        for (TMapIterator<FString, int32>& Entry : Now.Points)
        {
            Text += Entry.GetKey() + "\t";
            Text.Append(Entry.GetValue());
            Text += "\t" + Now.Names[Entry.GetKey()] + "\n";
        }
        RD_ModStorage::WriteText("race.txt", Text);
    }

    bool IsPicked(int32 Mode, bool bRecoil, const FString&in Name)
    {
        FString Key = TFPracticeScore::Start(Mode, bRecoil);
        return TFPracticeRace::Choice() == TFPracticeRace::Picked && State().Names.Contains(Key) && State().Names[Key] == Name;
    }

    // A new list came: whoever was picked may be better by now. In the list of one weapon they may also have
    // less than what they were picked with, and that changes nothing.
    void Refresh()
    {
        UTFPracticeBoardView List = TFPracticeBoardView::State();
        FString Key = TFPracticeScore::Start(List.Mode, List.bRecoil);
        if (List.Code != 200 || !State().Names.Contains(Key))
            return;
        for (int32 Index = 0; Index < List.RowNames.Num(); Index++)
        {
            if (List.RowNames[Index] == State().Names[Key] && List.RowPoints[Index] > State().Points[Key])
                Pick(List.Mode, List.bRecoil, List.RowNames[Index], List.RowPoints[Index]);
        }
    }
}
