// Sky fight, for the arena with the bots: every time the player lands they are thrown up again, somewhere
// else each time, like in the round of the same name in TFDuels. Runs on the server. The throw is the game's
// own launch, so the player's game follows.

namespace TFPracticeSky
{
    // How far from the middle of the arena the arcs come down, at most. The walls are at 3200 and 2400.
    const float64 FarX = 2300.0;
    const float64 FarY = 1600.0;
    // Above 12 m/s the air slows players down.
    const float64 Fastest = 1100.0;

    void Update(FTFPracticePerson&inout Person, ADiscoveryCharacter Body, bool bOn)
    {
        float64 Now = Gameplay::GetTimeSeconds();
        if (!bOn || Person.Mode != 1)
        {
            // A moment to look around after coming in.
            Person.NextThrow = Now + 0.5;
            return;
        }
        if (Now < Person.NextThrow || Body.CharacterMovement.MovementMode != EMovementMode::MOVE_Walking)
            return;
        // The arcs differ in height and length, so they cannot be learned.
        float64 Flight = FMath::RandRange(1.4, 2.0);
        FVector Goal = TFPracticeCore::Arena + FVector(FMath::RandRange(-FarX, FarX), FMath::RandRange(-FarY, FarY), 0.0);
        FVector Across = (Goal - Body.GetActorLocation()) / Flight;
        Across.Z = 0.0;
        if (Across.Size() > Fastest)
            Across = Across.GetSafeNormal() * Fastest;
        float64 Gravity = FMath::Max(100.0, FMath::Abs(float64(Body.CharacterMovement.GetGravityZ())));
        Body.LaunchCharacter(FVector(Across.X, Across.Y, Gravity * Flight * 0.5), true, true);
        FGameplayEffectContextHandle Context;
        GASUtils::ApplyGameplayEffectToActor(Body, ULaunchCharacterGameplayEffect, 0.0, Context);
        Person.NextThrow = Now + 0.3;
    }
}
