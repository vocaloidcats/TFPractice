//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    float2 At = In.UV0 * float2(512.0, 1024.0);
    float Size = 1.0 / max(max(length(ddx(At)), length(ddy(At))), 0.0001);
    float Near = smoothstep(3.0, 9.0, Size);
    float3 Far = SampleTexture_Billboard(In.UV0).rgb;
    float3 Dot = Billboard.SampleLevel(BillboardSampler, (floor(At) + 0.5) / float2(512.0, 1024.0), 2.0).rgb;
    float3 Lights = SampleTexture_Led(At).rgb / 0.41;
    float3 Picture = lerp(Far, Dot * Lights, Near);
    Out.BaseColor = Far * 0.15 * (1.0 - Near) + 0.01;
    Out.Emissive = Picture * Brightness;
    Out.Roughness = 0.5;
    return Out;
}
