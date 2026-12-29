#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The part of a color that is a light rather than a bright surface.
static float3 lights(SwiftUI::Layer layer, float2 at) {
    float3 c = float3(layer.sample(at).rgb);
    return c * smoothstep(0.66, 0.98, max3(c.r, c.g, c.b));
}

static float brightness(float3 c) { return dot(c, float3(0.3, 0.4, 0.3)); }

// Finds the lights and starts their streaks.
// Streaks are stored as square roots, which keeps faint light smooth.
[[ stitchable ]] half4 flareLights(float2 pos, SwiftUI::Layer layer, float2 size, float2 step) {
    float2 along = normalize(step), side = float2(-along.y, along.x);
    float span = min(size.x, size.y), slim = 0.005 * span, tall = 0.034 * span;
    float3 sum = float3(0);
    for (int i = -4; i <= 4; i++) {
        float2 at = pos + float(i) * step;
        float3 light = lights(layer, at);
        // A streak is thinner than its light, and large bright areas such as the sky make none.
        float inside = brightness(lights(layer, at - side*slim)) * brightness(lights(layer, at + side*slim));
        float around = max(brightness(lights(layer, at - side*tall)), brightness(lights(layer, at + side*tall)));
        sum += light * (0.10 + 0.90*inside) * (1 - 0.94*saturate(2.5*around));
    }
    return half4(half3(sqrt(sum / 9)), 1);
}

// Widens a streak eightfold. Light fades with distance, at the same rate in every pass.
[[ stitchable ]] half4 flareStreak(float2 pos, SwiftUI::Layer layer, float2 step, float share) {
    float fade = exp(-0.42 * share);
    float3 sum = float3(0);
    for (int i = -8; i <= 8; i++) {
        float3 c = float3(layer.sample(pos + float(i) * step).rgb);
        sum += pow(fade, abs(float(i))) * c*c;
    }
    // Longer streaks keep more light than an average would, or small lights would vanish.
    return half4(half3(sqrt(min(sum * mix(0.30, 0.25, share), 1.0))), 1);
}

[[ stitchable ]] half4 flareTint(float2 pos, half4 src, half4 tint, float tinting, float strength) {
    float3 c = float3(src.rgb);
    c *= c;
    float bright = brightness(c);
    // Colored along its length and white where it is strongest.
    float3 streak = mix(c, bright * float3(tint.rgb) * 1.9, tinting) + 0.8*bright*bright;
    streak = 1 - exp(-2.2 * strength * streak);
    return half4(half3(streak), half(max3(streak.r, streak.g, streak.b)));
}

// The picture seen through movie glass: bent and fringed toward the sides, and darker in the corners.
[[ stitchable ]] half4 anamorphicGlass(float2 pos, SwiftUI::Layer layer, float2 size, float amount) {
    float2 p = 2*pos/size - 1;
    float edge = p.x*p.x;
    float2 at = (p * (1 - amount * float2(0.030*edge, 0.020*edge)) + 1) / 2 * size;
    float2 split = float2(0.0022 * p.x * abs(p.x) * size.x * amount, 0);
    half4 middle = layer.sample(at);
    half3 color = half3(layer.sample(at - split).r, middle.g, layer.sample(at + split).b);
    float shade = 1 - amount * 0.45 * smoothstep(0.55, 1.75, length(p * float2(1, 0.8)));
    return half4(color * half(shade), middle.a);
}

// Light that bounces between the lenses comes back as faint ovals on the other side of the picture.
[[ stitchable ]] half4 anamorphicGhosts(float2 pos, SwiftUI::Layer layer, float2 size, half4 tint, float amount) {
    constexpr float3 ghosts[4] = {float3(-0.55, 0.020, 0.9), float3(-1.25, 0.048, 0.5), float3(-2.1, 0.030, 0.6),
                                  float3(0.45, 0.034, 0.45)};
    constexpr float3 colors[4] = {float3(0.35, 0.75, 1.0), float3(0.30, 0.45, 1.0), float3(0.75, 0.45, 1.0),
                                  float3(1.0, 0.65, 0.35)};
    float2 middle = size / 2;
    float3 sum = float3(0);
    for (int g = 0; g < 4; g++) {
        float2 from = middle + (pos - middle) / ghosts[g].x;
        float3 light = float3(0);
        for (int i = 0; i < 14; i++) {
            float turn = 2.39996 * float(i), reach = ghosts[g].y * min(size.x, size.y) * sqrt((float(i) + 0.5) / 14) / abs(ghosts[g].x);
            float2 at = from + reach * float2(0.55*cos(turn), sin(turn));
            if (any(at < 0) || any(at > size)) continue;
            light += lights(layer, at);
        }
        sum += brightness(light / 14) * ghosts[g].z * mix(colors[g], float3(tint.rgb), 0.35);
    }
    sum = 1 - exp(-0.55 * amount * sum);
    return half4(half3(sum), half(max3(sum.r, sum.g, sum.b)));
}
