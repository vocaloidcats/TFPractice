//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    Out.BaseColor = Tint.rgb;
    Out.Roughness = 0.75;
    return Out;
}
