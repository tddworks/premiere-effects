#include <metal_stdlib>
using namespace metal;

// Preserve the source alpha so the finish follows glyphs and silhouettes.
[[ stitchable ]] half4 foilSurface(float2 pos, half4 src, float4 bounds, float position, float intensity) {
    float2 uv = (pos - bounds.xy) / max(float2(1), bounds.zw);
    float2 p = uv - float2(0.73, 0.32);
    p.x *= bounds.z / max(1.0, bounds.w);
    float r = length(p);
    float sweep = uv.x + 0.32 * (uv.y - 0.5) - mix(-0.1, 1.1, saturate(position));
    float phase = 7.5*sweep + 2.3*r + 0.8*sin(5.0*uv.y + 3.0*uv.x);
    float3 spectrum = 0.56 + 0.44*cos(phase + float3(0, 2.1, 4.2));
    float grooves = sin(380*r + 3*sin(11*p.y)) * 0.055;
    float glint = exp(-220*sweep*sweep);
    float3 film = spectrum * (0.64 + grooves + 0.29*cos(8*sweep)) + 0.55*glint;
    float3 color = mix(float3(src.rgb), film*float(src.a), saturate(intensity));
    return half4(half3(min(color, float(src.a))), src.a);
}
