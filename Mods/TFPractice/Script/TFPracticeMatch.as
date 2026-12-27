// The match starts as soon as the server is up. With nobody on it yet, the game decides that
// everyone has left and ends the match, and players who join after that never get a character.
// Keep the match running on this map, with or without players.
namespace TFPractice
{
    //@HookPrefix(UAllPlayersHaveAbandonedMatchTransition::CanEnter)
    bool BeforeAllPlayersHaveAbandonedMatch(ADiscoveryGameState ___GameState, bool&inout __result)
    {
        if (___GameState == nullptr || !___GameState.GetWorld().GetPathName().StartsWith("/TFPractice/"))
            return true;
        __result = false;
        return false;
    }
}