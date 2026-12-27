//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    Out.OpacityMask = SampleTexture_Numbers(In.UV0).r;
    Out.BaseColor = float3(0.78, 0.79, 0.8);
    Out.Roughness = 0.75;
    return Out;
}
