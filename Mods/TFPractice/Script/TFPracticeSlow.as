// Bullet time: in the recoil lane, time slows down while the player fires. The server and the
// player's PC both see every shot, so each of them does the same by itself. That way there is no
// wait for the network, and their clocks stay together.
class UTFPracticeSlowState : UObject
{
    // Slow until then, in game time.
    float64 Until = 0.0;
    bool bOn = false;
}

namespace TFPracticeSlow
{
    UTFPracticeSlowState State()
    {
        return Cast<UTFPracticeSlowState>(UTFPracticeSlowState.GetDefaultObject());
    }

    // Until the next shot is due, and a little longer: a late shot must not end it.
    void Fired(APawn Shooter)
    {
        UDiscoveryInventoryComponent Inventory = UDiscoveryInventoryComponent::Get(Shooter, NAME_None);
        AItem Gun = Inventory == nullptr ? nullptr : Inventory.GetEquippedItem();
        State().Until = Gameplay::GetTimeSeconds() + FMath::Clamp(TFPracticeRecoil::PeriodOf(Gun) * 1.25 + 0.1, 0.15, 1.0);
    }

    // 1 = normal.
    float64 Wanted(int32 Mode, int32 Choice)
    {
        float64 Left = State().Until - Gameplay::GetTimeSeconds();
        // More than that is left over from another round.
        return Mode == 2 && Choice > 0 && Left > 0.0 && Left <= 1.0 ? TFPracticeSets::SlowSpeed(Choice) : 1.0;
    }

    // Leaves the game's own slow motion alone.
    void Set(float64 Speed)
    {
        UTFPracticeSlowState Now = State();
        if (Speed >= 1.0 && !Now.bOn)
            return;
        Now.bOn = Speed < 1.0;
        if (FMath::Abs(float64(Gameplay::GetGlobalTimeDilation()) - Speed) > 0.001)
            Gameplay::SetGlobalTimeDilation(float32(Speed));
    }

    void Update_Server()
    {
        TArray<FTFPracticePerson>& People = TFPracticeCore::State().People;
        // Time is the same for everybody, so only for somebody who is alone.
        Set(Wanted(People.Num() == 1 ? People[0].Mode : 0, TFPracticeCore::Option(TFPracticeSets::Slow)));
    }

    // The game slows the mouse down with the time, and the stick twice. The mouse (and gyro) has to
    // turn the view as far as always, and the stick as fast as everything else moves.
    float64 LookSpeed(float64 Speed, bool bStick)
    {
        return bStick ? 1.0 / FMath::Sqrt(Speed) : 1.0 / Speed;
    }

    bool UsesStick(APlayerController Local)
    {
        if (!UIEmbarkInputSystemHelper::IsUsingGamepad(Local))
            return false;
        ADiscoveryPlayerController Player = Cast<ADiscoveryPlayerController>(Local);
        return Player == nullptr || Player.LookMoveInputComponent == nullptr || !Player.LookMoveInputComponent.GetGyroState().GetIsGyroActive();
    }

    void Update_Client(APlayerController Local)
    {
        UTFPracticeTrainerState Trainer = TFPracticeTrainer::State();
        bool bReady = Trainer.Settings.Num() >= TFPracticeSets::Count && Trainer.Partner.IsEmpty();
        float64 Speed = Wanted(bReady ? Trainer.Mode : 0, bReady ? Trainer.Settings[TFPracticeSets::Slow] : 0);
        bool bWasOn = State().bOn;
        Set(Speed);
        if (State().bOn)
            Local.CustomTimeDilation = float32(LookSpeed(Speed, UsesStick(Local)));
        else if (bWasOn)
            Local.CustomTimeDilation = 1.0f;
    }
}
