//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    float3 Picture = SampleTexture_Station(In.UV0).rgb;
    Out.BaseColor = Picture;
    Out.Emissive = Picture * 0.35;
    Out.Roughness = 0.7;
    return Out;
}
