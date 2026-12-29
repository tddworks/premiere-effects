#include <metal_stdlib>
using namespace metal;

// Scroll each octave upward so small wisps detach and rise through the larger folds.
static float3 turbulence(float3 p, float t) {
    float frequency = 1.7;
    for (int i = 0; i < 6; i++) {
        float3 q = float3(p.y - 5.5*t, p.z, p.x) * frequency;
        p += cos(q + float3(0, 1.3, 2.6) + 1.1*t + float(i)) / frequency;
        frequency *= 1.32;
    }
    return p;
}

static float3 spectrumColor(float y) {
    return 1.08 + sin(0.52*y + float3(0.1, -1.0, -2.1));
}

static float3 emberColor(float y) {
    float h = saturate((y + 3.6) / 6.5);
    return mix(float3(1.4, 0.72, 0.13), float3(1.5, 0.21, 0.025), smoothstep(0.05, 0.8, h));
}

// March through a hollow cone. Thin sheets of gas glow brightest where the ray grazes them.
[[ stitchable ]] half4 fireVolume(float2 pos, half4 src, float4 bounds, float time, float2 wind, float ember) {
    float2 size = max(float2(1), bounds.zw);
    float2 uv = (2*(pos - bounds.xy) - size) / min(size.x * 1.15, size.y);
    // Keep the base on the lower edge in tall layouts.
    float bottom = size.y / min(size.x * 1.15, size.y);
    float3 ray = normalize(float3(uv.x, bottom - 1 - uv.y, 1));

    // Offset alternate rays by part of a step to hide contour rings.
    float z = 0.6 * fract(52.9829189 * fract(dot(pos, float2(0.06711056, 0.00583715))));
    float3 glow = float3(0);
    for (int i = 0; i < 56 && z < 11; i++) {
        float3 p = z * ray - float3(0, 0, 5);
        float lift = max(0.0, p.y + 3.4);
        p.x -= wind.x * 0.065 * lift * lift;
        p.y -= wind.y * 0.22 * lift;
        float angle = 0.8*time + 0.25*p.y;
        float c = cos(angle), s = sin(angle);
        p.xz = float2(c*p.x - s*p.z, s*p.x + c*p.z);
        p = turbulence(p, time);
        float sheet = 0.012 + abs(length(p.xz) + 0.31*p.y - 0.95) / 8;
        glow += (ember > 0 ? emberColor(p.y) : spectrumColor(p.y)) / sheet;
        z += sheet;
    }
    float3 color = tanh(glow / 900);
    // Drop the faint haze that would otherwise outline the view.
    color *= smoothstep(0.03, 0.3, max3(color.r, color.g, color.b));
    color *= smoothstep(0.0, 0.16, min(pos.x - bounds.x, bounds.x + size.x - pos.x) / size.x);
    color *= smoothstep(0.0, 0.12, (pos.y - bounds.y) / size.y);
    // Premultiplied light, so the flame also works over other views.
    float alpha = max3(color.r, color.g, color.b);
    return half4(half3(color), alpha) * src.a;
}
