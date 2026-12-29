#include <metal_stdlib>
using namespace metal;

// The mark is one thread of smoke. It leaves an ember, rises, and curls into a P as it cools from fire to ice.
struct Logo {
    float2 size;       // pixels
    float time;        // seconds
    uint strands;
    uint steps;
    uint hasBackdrop;  // 0 leaves the background clear
};

constant uint ribbons = 6;
// Every motion is a whole number of turns in 8 seconds, so an animation loops without a seam.
constant float turn8 = 2 * M_PI_F / 8;
constant int knots = 15;
constant float2 path[knots] = {
    {-0.300, -1.02}, {-0.300, -0.76}, {-0.315, -0.46}, {-0.285, -0.14}, {-0.305, 0.18}, {-0.270, 0.47},
    {-0.075, 0.665}, {0.205, 0.665}, {0.425, 0.475}, {0.445, 0.195}, {0.270, -0.030}, {0.000, -0.105},
    {-0.240, -0.060}, {-0.440, 0.060}, {-0.60, 0.22}
};

static float random(uint n) {
    n = (n ^ 61u) ^ (n >> 16); n *= 9u; n ^= n >> 4; n *= 0x27d4eb2du; n ^= n >> 15;
    return float(n) / 4294967295.0;
}

// A Catmull-Rom spline through the knots, from the ember at 0 to the last wisp at 1.
static float2 spine(float t) {
    float s = saturate(t) * float(knots - 3);
    int i = min(int(s), knots - 4);
    float f = s - float(i);
    float2 a = path[i], b = path[i + 1], c = path[i + 2], d = path[i + 3];
    return 0.5 * (2*b + (c - a)*f + (2*a - 5*b + 4*c - d)*f*f + (3*b - a - 3*c + d)*f*f*f);
}

// Each ribbon twists around the spine, so it shows its face, then its edge.
static float2 strand(float t, float across, uint ribbon, float time) {
    float2 along = normalize(spine(t + 0.004) - spine(t - 0.004) + float2(0, 1e-6));
    float2 side = float2(-along.y, along.x);
    float phase = 2 * M_PI_F * float(ribbon) / float(ribbons);
    float open = smoothstep(0.0, 0.24, t);
    float wide = mix(0.022, 0.118, open) + 0.03*smoothstep(0.72, 1.0, t);
    float twist = cos(phase + 6.5*t - turn8*time + 0.7*sin(4.0*t + phase));
    float sway = 0.030 * open * sin(phase*2 + 9.0*t - turn8*time);
    float ruffle = 0.012 * open * sin(23.0*t + 5.0*across + phase - 2*turn8*time);
    float loose = smoothstep(0.80, 1.0, t);
    float2 drift = loose * loose * 0.13 * float2(sin(phase + 3.0*across + turn8*time), cos(2.0*phase + 2.0*across - turn8*time));
    return spine(t) + side * (across * wide * twist + sway + ruffle) + drift;
}

// Fire, smoke, ice.
static float3 cooling(float t) {
    float3 color = mix(float3(1.0, 0.30, 0.03), float3(1.0, 0.09, 0.16), smoothstep(0.02, 0.22, t));
    color = mix(color, float3(0.50, 0.13, 1.0), smoothstep(0.20, 0.48, t));
    return mix(color, float3(0.06, 0.55, 1.0), smoothstep(0.52, 0.86, t));
}

struct Blot {
    float4 position [[position]];
    float3 color [[flat]];
    float2 at;
};

vertex Blot logoVertex(uint corner [[vertex_id]], uint id [[instance_id]], constant Logo &logo [[buffer(0)]]) {
    uint index = id % logo.strands, step = id / logo.strands;
    uint each = logo.strands / ribbons, ribbon = index / each;
    float across = (float(index % each) + 0.5) / float(each) * 2 - 1;
    float dt = 1 / float(logo.steps), t = (float(step) + 0.5) * dt, da = 2 / float(each);

    // Stretch a soft blot to reach its neighbors, like the smoke of Incense.
    float2 p = strand(t, across, ribbon, logo.time);
    float2 along = (strand(t + dt, across, ribbon, logo.time) - strand(t - dt, across, ribbon, logo.time)) / 2;
    float2 beside = (strand(t, across + da, ribbon, logo.time) - strand(t, across - da, ribbon, logo.time)) / 2;
    float soft = 0.0042;
    float xx = 0.5*(along.x*along.x + beside.x*beside.x) + soft*soft;
    float yy = 0.5*(along.y*along.y + beside.y*beside.y) + soft*soft;
    float xy = 0.5*(along.x*along.y + beside.x*beside.y);
    float mean = (xx + yy) / 2, bias = sqrt(max((xx - yy)*(xx - yy)/4 + xy*xy, 0.0));
    float wide = sqrt(mean + bias), slim = sqrt(max(mean - bias, soft*soft));
    float2 axis = abs(xy) > 1e-9 ? normalize(float2(mean + bias - yy, xy)) : (xx >= yy ? float2(1, 0) : float2(0, 1));

    float2 at = (float2(corner & 1, corner >> 1) * 2 - 1) * 2.7;
    float2 place = p + axis*at.x*wide + float2(-axis.y, axis.x)*at.y*slim;
    float bell = pow(1 - across*across, 1.8);
    float stripe = 0.5 + random(index * 7u + 3u);
    float fade = smoothstep(0.0, 0.03, t) * (1 - smoothstep(0.80, 0.995, t));
    float mass = 1500 / float(logo.strands * logo.steps);
    float light = 5.4e-5 * mass / (wide * slim) * bell * stripe * fade;
    float aspect = logo.size.x / logo.size.y;
    return { float4(place * float2(1 / aspect, 1) * 0.98 + float2(0.045, 0.065), 0, 1), cooling(t) * light, at };
}

fragment float4 logoFragment(Blot in [[stage_in]]) {
    float amount = max(exp(-0.5 * dot(in.at, in.at)) - 0.026, 0.0);
    return float4(in.color * amount, 0);
}

struct Screen {
    float4 position [[position]];
    float2 uv;
};

vertex Screen logoScreen(uint id [[vertex_id]]) {
    float2 uv = float2((id << 1) & 2, id & 2);
    return { float4(uv.x*2 - 1, 1 - uv.y*2, 0, 1), uv };
}

fragment float4 logoResolve(Screen in [[stage_in]], texture2d<float> smoke [[texture(0)]],
                            constant Logo &logo [[buffer(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_zero);
    float3 light = smoke.sample(smooth, in.uv).rgb;
    // A soft bloom around the bright folds.
    float3 bloom = float3(0);
    for (int i = 0; i < 32; i++) {
        float turn = 2.39996 * float(i), reach = 0.075 * sqrt((float(i) + 0.5) / 32);
        bloom += smoke.sample(smooth, in.uv + reach * float2(cos(turn), sin(turn))).rgb;
    }
    light += 0.22 * bloom / 32;

    float2 p = float2(in.uv.x*2 - 1, 1 - in.uv.y*2);
    p.x *= logo.size.x / logo.size.y;
    // The ember.
    float2 ember = p - (path[1] * 0.98 + float2(0.045, 0.065));
    float glow = dot(ember, ember);
    float pulse = 1 + 0.08*sin(3*turn8*logo.time);
    light += pulse * (float3(1.0, 0.72, 0.36)*2.6*exp(-glow/0.0020) + float3(1.0, 0.24, 0.03)*0.75*exp(-glow/0.011)
                    + float3(1.0, 0.16, 0.02)*0.07*exp(-glow/0.05));
    // Ice glints where the smoke has cooled.
    constexpr float3 glints[3] = {float3(0.475, 0.455, 1.6), float3(0.66, 0.13, 0.75), float3(0.37, -0.13, 1.0)};
    for (int i = 0; i < 3; i++) {
        float2 d = p - glints[i].xy * 0.98 - float2(0.045, 0.065);
        float size = 0.030 * glints[i].z, twinkle = 0.72 + 0.28*sin(2*turn8*logo.time + 2.1*i);
        float star = exp(-dot(d, d) / (size*size*0.10)) + 0.55*exp(-abs(d.x)/size - abs(d.y)/(size*0.07))
                   + 0.55*exp(-abs(d.y)/size - abs(d.x)/(size*0.07));
        light += float3(0.70, 0.92, 1.0) * 1.5 * twinkle * star;
    }

    float white = dot(light, float3(0.3, 0.45, 0.25));
    float3 color = pow(1 - exp(-1.2*(light + 0.045*white*white)), float3(1/2.2));
    float gray = dot(color, float3(0.3, 0.5, 0.2));
    color = saturate(mix(float3(gray), color, 1.22));
    float grain = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715)))) - 0.5;
    if (logo.hasBackdrop == 0) {
        // Fade the glow before the edge of the image, where it would end in a line.
        float2 rim = min(in.uv, 1 - in.uv);
        return float4(color, max3(color.r, color.g, color.b)) * smoothstep(0.0, 0.07, min(rim.x, rim.y));
    }
    float3 night = mix(float3(0.075, 0.055, 0.135), float3(0.014, 0.012, 0.032), smoothstep(0.0, 1.35, length(p - float2(0.08, 0.18))));
    return float4(color + night * (1 - max3(color.r, color.g, color.b)) + grain/255, 1);
}
