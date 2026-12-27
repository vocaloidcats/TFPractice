// A custom reticle shape from the game's settings replaces the shape of a sight's dot, but not the
// scale that sight was made with. Those differ up to five times, so the same cross is small on one
// sight and huge on the next. This gives the big ones the scale of the holographic sight. Sights
// with their own dot stay as they are. Only changes what the player sees.
namespace TFPracticeReticle
{
    const float32 Biggest = 0.25f;

    //@HookPostfix(ReticleShapes::ApplyToMaterial)
    void AfterApplyShape(UMaterialInstanceDynamic Material, const EReticleShape Shape)
    {
        if (!System::IsValid(Material) || Shape == EReticleShape::Default)
            return;
        APlayerController Local = Gameplay::GetPlayerController(0);
        if (Local == nullptr || !TFPracticeCore::IsHere(Local.GetWorld()))
            return;
        if (Material.GetScalarParameterValue(n"ReticleScale") > Biggest)
            Material.SetScalarParameterValue(n"ReticleScale", Biggest);
    }
}
