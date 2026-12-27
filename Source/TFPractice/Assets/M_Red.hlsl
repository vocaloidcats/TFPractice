//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    Out.Emissive = DotColor.rgb * Brightness;
    return Out;
}
