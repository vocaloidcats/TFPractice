// All-around sky: blue with drifting clouds above, a sea of clouds below, haze where they meet.
float Hash21(float2 p)
{
    float3 q = frac(float3(p.x, p.y, p.x) * 0.1031);
    q += dot(q, float3(q.y, q.z, q.x) + 33.33);
    return frac((q.x + q.y) * q.z);
}

float Noise2(float2 p)
{
    float2 i = floor(p);
    float2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    float a = lerp(Hash21(i), Hash21(i + float2(1.0, 0.0)), f.x);
    float b = lerp(Hash21(i + float2(0.0, 1.0)), Hash21(i + float2(1.0, 1.0)), f.x);
    return lerp(a, b, f.y);
}

float Fbm(float2 p)
{
    float sum = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 5; i++)
    {
        sum += amp * Noise2(p);
        p = float2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + 17.3;
        amp *= 0.5;
    }
    return sum;
}

float3 SkyColor(float3 d, float3 sun, float t)
{
    float3 haze = float3(0.40, 0.60, 0.86);
    float s = saturate(dot(d, sun));
    float3 col;
    if (d.z >= 0.0)
    {
        col = lerp(haze, float3(0.025, 0.11, 0.42), pow(saturate(d.z), 0.50));
        float2 p = d.xy / (d.z + 0.12) * 1.3 + float2(t * 0.006, t * 0.002);
        float n = Fbm(p + 0.6 * Fbm(p * 0.7));
        float cover = smoothstep(0.50, 0.78, n) * smoothstep(0.02, 0.22, d.z);
        float lit = saturate((n - Fbm(p + sun.xy * 0.25)) * 3.5 + 0.55);
        col = lerp(col, lerp(float3(0.34, 0.44, 0.62), float3(1.15, 1.12, 1.06), lit), cover * 0.9);
    }
    else
    {
        float depth = -d.z;
        col = lerp(haze, float3(0.03, 0.13, 0.42), pow(saturate(depth), 0.5));
        float2 p = d.xy / (depth + 0.10) * 1.1 + float2(t * 0.004, -t * 0.003) + 40.0;
        float n = Fbm(p + 0.8 * Fbm(p * 0.6));
        float cover = smoothstep(0.34, 0.62, n);
        float lit = saturate((n - Fbm(p + sun.xy * 0.25)) * 3.5 + 0.50);
        float3 cloud = lerp(float3(0.30, 0.42, 0.64), float3(1.08, 1.06, 1.02), lit);
        col = lerp(col, lerp(haze, cloud, smoothstep(0.0, 0.25, depth)), cover);
    }
    col += float3(1.0, 0.82, 0.58) * (pow(s, 12.0) * 0.16 + pow(s, 220.0) * 0.6);
    col += float3(1.0, 0.95, 0.85) * smoothstep(0.99955, 0.99975, s) * 12.0;
    return col;
}
//MAIN
FSurfaceOutput MainPS(FSurfaceInput In)
{
    FSurfaceOutput Out = DefaultSurfaceOutput(In);
    Out.Emissive = SkyColor(-In.CameraVector, normalize(SunDirection.xyz), View_GameTime * CloudSpeed) * Brightness;
    return Out;
}
