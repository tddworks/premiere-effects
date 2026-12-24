#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float bell(float x) { return exp(-x*x); }

// Warped waves in object space keep the texture continuous at the pole and silhouette.
static float3 flow(float3 p, float t) {
    float3 q = 4.2 * p + float3(1.7, -1.3, 1.1) * t;
    q += 0.86 * sin(q.zxy * 1.3 + sin(q.yzx * 0.8 - t));
    return sin(q + 0.6 * sin(2.12 * q.yzx)) + 0.23 * cos(3.5 * q.zxy + q);
}

static void wave(float3 n, float4 hit, bool liquid, thread float2 &bend, thread float3 &light) {
    float t = hit.w;
    if (t < 0 || t > 1.4) return;
    float alignment = clamp(dot(n, hit.xyz), -1.0, 1.0);
    float distance = acos(alignment);
    float flash = bell(distance / (0.17 + 0.68*t)) * exp(-8*t) * 1.25;
    light += float3(0.9, 1.14, 1.36) * flash;
    if (!liquid) {
        light += float3(0.22, 0.36, 0.45) * bell(distance * 6) * (1 - smoothstep(0.2, 1.24, t));
        return;
    }

    // Propagate along great circles. The front refracts the insert, the wake catches light.
    float phase = distance - 5.5*t;
    if (phase > 0.6 || phase < -4.2) return;
    float3 f = flow(n + 0.54 * hit.yzx, t);
    float3 detail = flow(2.8*n + 0.24*f - hit.zxy, 1.35*t);
    float d = phase + (0.16*f.x + 0.12*f.y + 0.08*f.z + 0.042*detail.y) * smoothstep(0.0, 0.2, t);
    float fade = (1 - smoothstep(0.24, 1.04, t)) * smoothstep(0.0, 0.055, t);
    float front = bell(d * 4.6);
    float wake = bell((d + 0.57) * 1.23);
    float2 outward = (alignment*n.xy - hit.xy) * rsqrt(max(0.002, 1 - alignment*alignment));
    bend += fade * (outward * (0.043 * front - 0.021 * bell((d + 0.33)*6))
                    + (0.022 * f.yz + 0.008 * detail.xy) * wake);

    float fold = d + 0.22 + 0.16 * f.z + 0.035 * detail.z;
    float veins = bell(fold * 32) + 0.35 * bell(fold * 10);
    float glitter = pow(saturate(0.48 + 0.4*f.y + 0.23*f.x), 3.0);
    float glints = wake * bell((f.x + 0.56*f.z + 0.15 + 0.1*detail.z) * 18) * saturate(f.y);
    float crest = bell((d - 0.045) * 21) * pow(saturate(0.6*detail.y + 0.54), 4.0);
    light += fade * (float3(0.36, 0.74, 1.0) * (0.12 * front + 0.16 * wake * glitter)
                    + float3(0.7, 0.9, 1.0) * (veins * (0.085 + 0.56*glitter) + 0.53*glints + 0.48*crest)
                    + float3(0.21, 0.28, 0.6) * wake * bell((f.x - 0.55) * 2) * 0.21);
}

[[ stitchable ]] half4 shieldSurface(float2 pos, SwiftUI::Layer layer, float side, float liquid,
                                     float4 first, float4 second, float4 third) {
    float2 p = pos * (2.0 / side) - 1;
    float r = length(p);
    float3 n = float3(p, sqrt(saturate(1 - r*r)));
    float rim = pow(1 - n.z, 2.5);
    float arc = dot(p, float2(0.61, 0.79));
    float sheen = bell((arc + 0.91) * 24) * bell((p.x + 0.47) * 3.7);
    float edge = bell((r - 0.995) * 180);
    float3 light = float3(0.42, 0.75, 1.0) * (0.32*rim + 0.14*edge + 0.065*sheen);
    light += float3(0.58, 0.79, 1.0) * (0.24 * bell((arc - 0.974)*34) * rim
                                        + 0.04 * bell((r - 0.92)*11));
    float2 bend = float2(0);
    wave(n, first, liquid > 0, bend, light);
    wave(n, second, liquid > 0, bend, light);
    wave(n, third, liquid > 0, bend, light);
    half4 base = layer.sample(pos + clamp(bend, -0.12, 0.12) * (0.5 * side));
    // Premultiplied highlights remain visible over a transparent layer.
    float alpha = saturate(max3(light.r, light.g, light.b));
    return half4(half3(light), alpha) + base * half(1 - alpha);
}
