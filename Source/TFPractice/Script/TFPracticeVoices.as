// Mutes the commentators and the announcer if the player chose that in the menu. Only on the
// player's own PC. Their voices belong to the player's controller, while those of players and
// bots belong to a body, so everybody else can still be heard.

namespace TFPracticeVoices
{
    bool IsMuted(const UDialogueSMSpeakerComponent Voice)
    {
        if (Voice == nullptr || Cast<APlayerController>(Voice.GetOwner()) == nullptr || !TFPracticeCore::IsHere(Voice.GetWorld()))
            return false;
        TArray<int32> Settings = TFPracticeTrainer::State().Settings;
        return Settings.Num() > TFPracticeSets::Mute && Settings[TFPracticeSets::Mute] == 1;
    }

    // The game asks this before it picks somebody to say a line.
    //@HookPostfix(UDialogueSMSpeakerComponent::IsValidForSpeaking)
    void AfterIsValid(const UDialogueSMSpeakerComponent __instance, bool&inout __result)
    {
        if (__result && IsMuted(__instance))
            __result = false;
    }

    // Some lines are played without asking. All of them come through here.
    //@HookPrefix(UDialogueSMSpeakerComponent::PlayDialogue)
    bool BeforePlay(UDialogueSMSpeakerComponent __instance, bool&inout __result)
    {
        if (!IsMuted(__instance))
            return true;
        __result = false;
        return false;
    }

    // Cuts off a line that is being said when the player presses the button.
    void Hush(APlayerController Local)
    {
        TArray<UDialogueSMSpeakerComponent> Voices = Local.GetComponentsByClass(UDialogueSMSpeakerComponent);
        for (int32 Index = 0; Index < Voices.Num(); Index++)
        {
            if (Voices[Index] != nullptr && Voices[Index].IsTalking() && IsMuted(Voices[Index]))
                Voices[Index].StopDialogue();
        }
    }
}
