// The server believes what the player saw. The game checks every hit against where the server
// thinks the target was at that moment, and drops it if the two are more than half a meter apart.
// Against bots that strafe, dash and fly that throws away good hits. Nobody gains anything
// by cheating against bots. In fights between two players the game checks as usual. Runs on the server.

// Numbers only: this is kept on the class default object.
class UTFPracticeHitregState : UObject
{
    int32 Seen = 0;
    int32 Counted = 0;
    // Hits the game alone would have dropped: target not where the server had it, or bullet
    // not going where the server had it going.
    int32 SavedPlace = 0;
    int32 SavedAim = 0;
    // How far apart the two were on the last check.
    float64 LastOff = 0.0;
    float64 Farthest = 0.0;
    float64 Ping = 0.0;
    float64 NextReport = 0.0;
}

namespace TFPracticeHitreg
{
    // Farther than that from the bot, it is a leftover from before a respawn.
    const float64 Farthest = 1000.0;
    const float64 ReportSeconds = 10.0;
    // The game forgets a bullet 0.2 s after it landed. A hit that is reported later, for example
    // because the PC stuttered, would be lost. This is added to it.
    const float64 ExtraMemory = 0.5;

    UTFPracticeHitregState State()
    {
        return Cast<UTFPracticeHitregState>(UTFPracticeHitregState.GetDefaultObject());
    }

    bool IsPlayer(const ADiscoveryCharacter Shooter)
    {
        return Shooter != nullptr && System::IsServer() && TFPracticeCore::IsHere(Shooter.GetWorld()) && TFPracticeCore::IndexOf(Shooter.GetController()) >= 0;
    }

    bool IsBot(const AActor Target, const FVector&in SeenAt)
    {
        const ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(Target);
        return Bot != nullptr && TFPracticeCore::IndexOf(Bot.GetController()) < 0 && !SeenAt.ContainsNaN() && Bot.GetActorLocation().Distance(SeenAt) <= Farthest;
    }

    // Where the target was: exactly where the player saw it. Bullets and melee both ask here.
    //@HookPostfix(ProjectileValidation::GetHitActorEstimatedState_Server)
    void AfterEstimate(const FHitValidationRequest&inout Request, FHitValidationActorState&inout OutState, bool&inout __result)
    {
        if (!IsPlayer(Request.CharacterInstigator) || !IsBot(Request.ClientClaimedHitActor, Request.ClientClaimedHitActor_ActorLocation))
            return;
        float64 Off = __result ? OutState.EstimatedHitActorLocation.Distance(Request.ClientClaimedHitActor_ActorLocation) : 9999.0;
        State().LastOff = Off;
        if (__result)
            State().Farthest = FMath::Max(State().Farthest, Off);
        else
        {
            const ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(Request.ClientClaimedHitActor);
            OutState.EstimatedHitActorRotation = Bot.GetActorRotation();
            OutState.bHitActorIsCrouching = Bot.IsCrouching();
            OutState.bHitActorIsInAir = Bot.IsInAir();
        }
        OutState.EstimatedHitActorLocation = Request.ClientClaimedHitActor_ActorLocation;
        __result = true;
    }

    // The player's own position, for example right after a jump pad.
    //@HookPostfix(ProjectileValidation::IsRequestedAimLocationValid_Server)
    void AfterAimLocation(const FAimingValidationRequest&inout Request, bool&inout __result)
    {
        if (!__result && IsPlayer(Request.Character) && !TFPracticeDuel::IsIn(Request.Character.GetController()) && !Request.ClientAimLocation.ContainsNaN() && Request.Character.GetActorLocation().Distance(Request.ClientAimLocation) <= Farthest)
            __result = true;
    }

    // Instant-hit guns: point the server's bullet at the hit too. It can be off by a little recoil
    // or spread, and the game allows only 10 cm.
    //@HookPrefix(ABallisticSystem::ValidateBallisticHitResult_Server)
    bool BeforeValidateHit(const FBallisticHitResult&inout Hit, const FBallisticServerHitResult&inout ServerHit, TMap<FBallisticProjectileHandle, FBallisticProjectile>&inout ___Projectiles, bool&inout __result)
    {
        ADiscoveryCharacter Shooter = Cast<ADiscoveryCharacter>(ServerHit.ProjectileData.InstigatorData.GetInstigator());
        if (!IsPlayer(Shooter) || Hit.HitActor == Shooter || !IsBot(Hit.HitActor, Hit.GetValidationActorLocation()))
            return true;
        if (State().LastOff > ProjectileValidation::GetTweakables().MaxHitActorLocationTolerance)
            State().SavedPlace++;
        FVector Claimed = Hit.GetValidationActorLocation() + Hit.GetImpactLocationRelative();
        for (TMapIterator<FBallisticProjectileHandle, FBallisticProjectile>& Entry : ___Projectiles)
        {
            FBallisticProjectileData& Bullet = Entry.GetValue().ProjectileData;
            if (Entry.GetKey().HandleID != Hit.GetClientHandleID() || Bullet.InstigatorData.GetCauser() != Hit.Causer)
                continue;
            FVector Way = (Claimed - Bullet.InitialOrigin).GetSafeNormal();
            if (!Way.IsNormalized())
                break;
            FVector PathEnd = Bullet.InitialOrigin + Bullet.InitialDirection * Bullet.ProjectileProperties.MaxTravelDistance;
            if (FMath::ClosestPointOnLine(Bullet.InitialOrigin, PathEnd, Claimed).Distance(Claimed) > ProjectileValidation::MAX_HIT_HISTORY_TOLERANCE)
                State().SavedAim++;
            Bullet.InitialDirection = Way;
            break;
        }
        __result = true;
        return false;
    }

    // Remember the player's instant-hit bullets for longer. A bullet gets its time of landing here.
    //@HookPostfix(ABallisticSystem::DeactivateSpentProjectiles)
    void AfterSpent(TMap<FBallisticProjectileHandle, FBallisticProjectile>&inout ___Projectiles, TMap<FBallisticProjectileHandle, float64>&inout ___PendingDestroyProjectiles)
    {
        if (!System::IsServer() || ___PendingDestroyProjectiles.Num() == 0)
            return;
        float64 Now = Gameplay::GetTimeSeconds();
        for (TMapIterator<FBallisticProjectileHandle, float64>& Entry : ___PendingDestroyProjectiles)
        {
            // Only the ones that landed just now. The others have had their extra time.
            if (Entry.GetValue() != Now)
                continue;
            FBallisticProjectile Bullet;
            if (!___Projectiles.Find(Entry.GetKey(), Bullet) || !IsPlayer(Cast<ADiscoveryCharacter>(Bullet.ProjectileData.InstigatorData.GetInstigator())))
                continue;
            TSubclassOf<UBallisticMovementBehaviour> Way = Bullet.ProjectileData.GetMovementBehaviour();
            if (Way.IsValid() && Cast<UBallisticMovementHitscanBehaviour>(Way.Get().GetDefaultObject()) != nullptr)
                Entry.GetValue() = Now + ExtraMemory;
        }
    }

    // Bullets that need time to fly, arrows and knives.
    //@HookPostfix(ProjectileValidation::ValidateHitRequest_Server)
    void AfterValidatePath(const FHitValidationRequest&inout Request, EProjectileValidationResult&inout __result)
    {
        if (IsPlayer(Request.CharacterInstigator) && IsBot(Request.ClientClaimedHitActor, Request.ClientClaimedHitActor_ActorLocation))
            __result = EProjectileValidationResult::Success;
    }

    // ---- Tally for the server log ----

    //@HookPostfix(ABallisticSystem::QueueHitsWithClientTimestamp_Server)
    void AfterQueueHits(const FBallisticHitResultsParam&inout Hits, ADiscoveryCharacter InstigatingCharacter)
    {
        if (!IsPlayer(InstigatingCharacter))
            return;
        State().Ping = InstigatingCharacter.GetPing_Server();
        for (const FBallisticHitResult& Hit : Hits.BallisticHitResults)
        {
            ADiscoveryCharacter Bot = Cast<ADiscoveryCharacter>(Hit.HitActor);
            if (Bot != nullptr && TFPracticeCore::IndexOf(Bot.GetController()) < 0)
                State().Seen++;
        }
    }

    void Report()
    {
        UTFPracticeHitregState Now = State();
        float64 Time = Gameplay::GetTimeSeconds();
        if (Time < Now.NextReport && Now.NextReport - Time <= ReportSeconds)
            return;
        Now.NextReport = Time + ReportSeconds;
        if (Now.Seen == 0)
            return;
        FString Line = "[TFPractice] Bullet hits: seen on the player's screen ";
        Line.Append(Now.Seen);
        Line += ", counted ";
        Line.Append(Now.Counted);
        Line += ", saved although the target was elsewhere ";
        Line.Append(Now.SavedPlace);
        Line += ", saved although the bullet went elsewhere ";
        Line.Append(Now.SavedAim);
        Line += ", target off by up to ";
        Line.Append(int32(Now.Farthest));
        Line += " cm, ping ";
        Line.Append(int32(Now.Ping * 1000.0));
        Log(Line);
        Now.Seen = 0;
        Now.Counted = 0;
        Now.SavedPlace = 0;
        Now.SavedAim = 0;
        Now.Farthest = 0.0;
    }
}
