#include <metal_stdlib>
using namespace metal;

// A black hole draws a thread of smoke out of an ember. The thread is the stem of a P, the hole its bowl.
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
constant int knots = 13;
constant float2 path[knots] = {
    {-0.415, -1.06}, {-0.415, -0.80}, {-0.430, -0.52}, {-0.400, -0.24}, {-0.425, 0.02}, {-0.420, 0.24},
    {-0.335, 0.485}, {-0.150, 0.660}, {0.080, 0.705}, {0.300, 0.640}, {0.460, 0.470}, {0.500, 0.250}, {0.450, 0.05}
};
// The middle of the hole, and how many of its radii fit in one unit of the image.
constant float2 center = float2(0.085, 0.235);
constant float zoom = 11.0;
// Where the mark sits in the frame.
constant float scale = 1.08;
constant float2 offset = float2(-0.005, 0.015);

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
    float wide = mix(0.020, 0.085, open);
    float twist = cos(phase + 6.5*t - turn8*time + 0.7*sin(4.0*t + phase));
    float sway = 0.030 * open * sin(phase*2 + 9.0*t - turn8*time);
    float ruffle = 0.012 * open * sin(23.0*t + 5.0*across + phase - 2*turn8*time);
    float loose = smoothstep(0.75, 1.0, t);
    float2 drift = loose * loose * 0.04 * float2(sin(phase + 3.0*across + turn8*time), cos(2.0*phase + 2.0*across - turn8*time));
    return spine(t) + side * (across * wide * twist + sway + ruffle) + drift;
}

// Fire turning into smoke.
static float3 cooling(float t) {
    float3 color = mix(float3(1.0, 0.30, 0.03), float3(1.0, 0.09, 0.14), smoothstep(0.04, 0.36, t));
    return mix(color, float3(0.62, 0.12, 1.0), smoothstep(0.40, 0.75, t));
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
    float fade = smoothstep(0.0, 0.03, t) * (1 - smoothstep(0.42, 0.92, t));
    float mass = 1500 / float(logo.strands * logo.steps);
    float light = 5.4e-5 * mass / (wide * slim) * bell * stripe * fade;
    float aspect = logo.size.x / logo.size.y;
    return { float4((place*scale + offset) * float2(1 / aspect, 1), 0, 1), cooling(t) * light, at };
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

static float ripple(float x) {
    float i = floor(x), f = x - i;
    f = f*f*(3 - 2*f);
    return mix(random(uint(int(i) + 4096)), random(uint(int(i) + 4097)), f);
}

// Gas that rushes toward us looks bluer and brighter, gas that recedes looks redder.
static float3 shifted(float g) {
    float3 color = mix(float3(1.0, 0.16, 0.05), float3(1.0, 0.08, 0.22), smoothstep(0.60, 0.80, g));
    color = mix(color, float3(0.58, 0.13, 1.0), smoothstep(0.80, 1.05, g));
    return mix(color, float3(0.07, 0.52, 1.0), smoothstep(1.08, 1.42, g));
}

// The glowing disk, in units of the radius of the hole.
static float3 disk(float3 hit, float3 normal, float3 toEye, float time) {
    float r = length(hit);
    constexpr float inner = 2.35, outer = 5.6;
    float3 right = normalize(cross(normal, float3(0, 0, 1)));
    float angle = atan2(dot(hit, cross(normal, right)), dot(hit, right));
    // Fine strands that wind around the hole. They repeat after a turn and after 8 seconds.
    float wobble = 0.16*sin(2*angle + 1.3*r + 2*turn8*time) + 0.09*sin(5*angle - 2.1*r + 3*turn8*time);
    float strands = 0.25 + 0.9*ripple((r + wobble)*9) * ripple((r + 0.7*wobble)*23 + 50) * 2
                  + 0.5*ripple((r + 0.4*wobble)*47 + 90);
    float arms = 0.78 + 0.30*sin(2*angle + 2.6*log(r)*3 + 2*turn8*time) + 0.14*sin(3*angle - 1.4*r + 3*turn8*time);
    float body = smoothstep(inner, inner + 0.35, r) * (1 - smoothstep(outer - 2.6, outer, r)) * pow(inner / r, 0.85);
    // The gas turns the way the smoke comes in, up on the left.
    float3 motion = cross(hit / r, normal);
    float speed = 0.62 * sqrt(inner / r);
    float g = sqrt(1 - speed*speed) / (1 - speed * dot(motion, toEye)) * 1.12;
    return shifted(g) * pow(g, 1.7) * body * strands * arms * 2.6;
}

// Follows light backward from the eye, bent by a black hole that doesn't spin.
static float4 blackHole(float2 p, float time) {
    float3 at = float3(p * zoom, 16), way = float3(0, 0, -1);
    float tilt = 0.80, roll = -0.30;
    float3 normal = float3(sin(roll)*sin(tilt), cos(roll)*sin(tilt), cos(tilt));
    float3 spin = cross(at, way);
    float momentum = dot(spin, spin), clear = 1;
    float3 light = float3(0);
    float side = dot(at, normal);
    bool isLost = false;
    int crossings = 0;
    for (int i = 0; i < 420; i++) {
        float r = length(at);
        if (r < 1.0) { isLost = true; break; }
        if (r > 20 && dot(at, way) > 0) break;
        float dt = clamp(0.045 * r, 0.02, 0.5);
        float3 before = at;
        way += dt * -1.5 * momentum * at / pow(r, 5.0);
        at += dt * way;
        float now = dot(at, normal);
        // Fainter images past the second are thinner than a pixel.
        if (now * side < 0 && crossings++ < 2) {
            float3 hit = mix(before, at, side / (side - now));
            float3 glow = disk(hit, normal, -normalize(way), time);
            light += clear * glow;
            clear *= exp(-0.55 * (glow.x + glow.y + glow.z));
        }
        side = now;
    }
    // Light that circles the hole before it escapes.
    // It appears where a ray passes at the square root of 27/4 radii, which gives a smooth ring at any size.
    float ring = exp(-pow((length(p) * zoom - 2.63) / 0.055, 2.0));
    light += clear*clear*clear * float3(1.0, 0.74, 0.70) * 0.8 * ring;
    return float4(light, isLost ? clear : 0);
}

fragment float4 logoResolve(Screen in [[stage_in]], texture2d<float> smoke [[texture(0)]],
                            constant Logo &logo [[buffer(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_zero);
    float2 p = float2(in.uv.x*2 - 1, 1 - in.uv.y*2);
    p.x *= logo.size.x / logo.size.y;
    p = (p - offset) / scale;

    // Several rays for each pixel keep the ring smooth.
    float4 hole = float4(0);
    for (int i = 0; i < 9; i++) {
        float2 shift = (float2(i % 3, i / 3) - 1) / 3 * 2 / logo.size.y;
        hole += blackHole(p + shift - center, logo.time) / 9;
    }
    float3 bloom = float3(0);
    for (int i = 0; i < 40; i++) {
        float turn = 2.39996 * float(i), reach = 0.13 * sqrt((float(i) + 0.5) / 40);
        float2 o = reach * float2(cos(turn), sin(turn));
        bloom += smoke.sample(smooth, in.uv + o*0.5).rgb * 0.7;
        if (i % 4 == 0) bloom += blackHole(p + o - center, logo.time).rgb * 4 * 0.55;
    }
    float3 stem = smoke.sample(smooth, in.uv).rgb * (1 - hole.a);
    float3 light = stem + hole.rgb + 0.26 * bloom / 40 * (1 - 0.93*hole.a);

    // The ember.
    float2 ember = p - path[1];
    float glow = dot(ember, ember), pulse = 1 + 0.08*sin(3*turn8*logo.time);
    light += pulse * (float3(1.0, 0.72, 0.36)*2.6*exp(-glow/0.0017) + float3(1.0, 0.24, 0.03)*0.75*exp(-glow/0.010)
                    + float3(1.0, 0.16, 0.02)*0.07*exp(-glow/0.05));

    float white = dot(light, float3(0.3, 0.45, 0.25));
    float3 color = pow(1 - exp(-1.2*(light + 0.045*white*white)), float3(1/2.2));
    float gray = dot(color, float3(0.3, 0.5, 0.2));
    color = saturate(mix(float3(gray), color, 1.22));
    float grain = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715)))) - 0.5;
    float bright = max3(color.r, color.g, color.b);
    // The hole stays black on any background.
    if (logo.hasBackdrop == 0) {
        // Fade the glow before the edge of the image, where it would end in a line.
        float2 rim = min(in.uv, 1 - in.uv);
        return float4(color, max(bright, hole.a)) * smoothstep(0.0, 0.07, min(rim.x, rim.y));
    }
    float3 night = mix(float3(0.070, 0.052, 0.130), float3(0.012, 0.010, 0.030), smoothstep(0.0, 1.35, length(p - center)));
    return float4(color + night * (1 - bright) * (1 - hole.a) + grain/255, 1);
}
