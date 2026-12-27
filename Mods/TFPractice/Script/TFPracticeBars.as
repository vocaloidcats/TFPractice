// The flash on a health bar when it loses health has room for 16 parts of 25 health. With more
// health than that, as in 500 HEALTH, the game failed on it every frame from the first hit on,
// and bars that were being made at that moment stayed on the screen for good.
// Runs on each player's own PC.
namespace TFPracticeBars
{
    const int32 Room = 16;

    void Trim(FActiveHealthBarHits&inout Hits)
    {
        for (int32 Index = Hits.Entries.Num() - 1; Index >= 0; Index--)
        {
            if (Hits.Entries[Index].BarIndex < 0 || Hits.Entries[Index].BarIndex >= Room)
                Hits.Entries.RemoveAt(Index);
        }
    }

    // The parts beyond that just do not flash.
    //@HookPrefix(UDiscoveryHealthBarHitEffectsWidget::UpdateEffectParams)
    void BeforeEffect(UDiscoveryHealthBarHitEffectsWidget __instance, FActiveHealthBarHits&inout ___ActiveHealthBarHits)
    {
        Trim(___ActiveHealthBarHits);
    }
}