// The Development game mode sets up squads before it hands its settings to the game state,
// and always fills them with placeholder squads.
//
// Hooked here rather than on BeginPlay: other mods hook the base class BeginPlay, and hooking
// the derived one as well makes the two call each other forever.
namespace TFPractice
{
    //@HookPrefix(UDiscoverySquadsInitializerComponent::InitializeDummyValues)
    bool BeforeInitializeDummyValues(UDiscoverySquadsInitializerComponent __instance, bool&inout __result)
    {
        ADiscoveryGameModeDevelopment Mode = Cast<ADiscoveryGameModeDevelopment>(__instance.GetOwner());
        ADiscoveryGameState State = DiscoveryGameState::GetGameState();
        if (Mode == nullptr || State == nullptr)
            return true;

        if (State.GameModeSettings == nullptr)
            State.SetGameModeSettings_Server(Mode.GameModeSettings);

        // A hosted server gets its real squads from the match settings, like every other mode.
        if (System::IsDedicatedServer())
        {
            Log("[TFPractice] Using the server's squads.");
            __result = false;
            return false;
        }
        return true;
    }
}