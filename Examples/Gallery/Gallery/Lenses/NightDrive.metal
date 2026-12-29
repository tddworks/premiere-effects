#include <metal_stdlib>
using namespace metal;

static float hash(float2 p) {
    float3 q = fract(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

static float smoothNoise(float2 p) {
    float2 i = floor(p), f = p - i;
    f = f*f*(3 - 2*f);
    return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y);
}

// How a wet road breaks up a reflection: thin, wide ripples that grow toward us.
static float wetness(float2 p, float time) {
    float near = 0.05 + p.y;
    float a = smoothNoise(float2(p.x*9/near*0.3, 26*log(near) + time*0.9));
    float b = smoothNoise(float2(p.x*22/near*0.3 + 7, 61*log(near) + time*1.7));
    return smoothstep(0.18, 0.95, 0.62*a + 0.38*b);
}

// A light in the air and the haze around it.
static float3 lamp(float2 p, float2 at, float size, float3 color) {
    float d = length(p - at);
    return color * (1.9*smoothstep(size, size*0.45, d) + 0.16*exp(-d*d / (size*size*9)) + 0.018*exp(-d / (size*11)));
}

// Its reflection, smeared toward us.
static float3 mirror(float2 p, float2 at, float size, float3 color, float ripple) {
    if (p.y <= 0) return float3(0);
    float start = max(at.y, 0.0) + size, spread = size*1.5 + 0.05*p.y;
    float along = p.y - start;
    float fall = smoothstep(-size*2, size*3, along) * exp(-max(along, 0.0) * 5.5);
    return color * exp(-pow((p.x - at.x) / spread, 2.0)) * fall * (0.16 + 0.95*ripple) * 0.34 * min(1.0, size/spread*2.4);
}

// A drive through the city at night, seen through a windshield. The horizon is at zero and the road is below.
[[ stitchable ]] half4 nightDrive(float2 pos, half4 src, float4 bounds, float time) {
    float2 size = bounds.zw;
    float2 p = (pos - bounds.xy - size * float2(0.5, 0.50)) / min(size.y, size.x * 1.3);
    p += 0.0014 * float2(sin(time*1.7), sin(time*2.9 + 1));
    float ripple = p.y > 0 ? wetness(p, time) : 0;
    // City glow in the haze above the horizon.
    float3 color = float3(0.0012, 0.0020, 0.0055) + float3(0.034, 0.017, 0.020) * exp(-abs(p.y)*11)
                 + float3(0.0028, 0.0048, 0.0125) * exp(-abs(p.y)*2.8);

    if (p.y < 0) {
        // Buildings are dark shapes with a few soft windows.
        for (int row = 0; row < 2; row++) {
            float scale = row == 0 ? 11 : 5.5;
            float x = p.x*scale + row*7.3, house = floor(x);
            float top = 0.07 + (0.24 + 0.26*row) * hash(float2(house, row + 3)) * smoothstep(0.05, 0.42, abs(p.x));
            float inside = smoothstep(0.012, -0.012, -p.y - top);
            color = mix(color, float3(0.0014, 0.0018, 0.0040), inside * 0.88);
            float2 cell = float2(fract(x)*5, -p.y*scale*5.5), id = floor(cell) + float2(house*11, row*31);
            float2 f = abs(fract(cell) - 0.5);
            float window = smoothstep(0.40, 0.12, f.x) * smoothstep(0.42, 0.14, f.y) * step(0.80, hash(id));
            color += inside * window * mix(float3(1.0, 0.55, 0.22), float3(0.45, 0.65, 1.0), step(0.78, hash(id + 5)))
                   * 0.055 * (0.3 + hash(id + 9));
        }
    } else {
        float near = max(p.y, 0.002), depth = 0.10 / near, x = p.x / near;
        float mark = smoothstep(0.075, 0.03, abs(x + 0.10)) * smoothstep(0.42, 0.5, fract(depth*0.55 + time*0.75));
        color += float3(0.0035, 0.0045, 0.0085) * ripple + mark * 0.030 * smoothstep(0.02, 0.12, p.y) * (0.4 + ripple);
    }

    // Far lights of the city, out of focus and oval, as movie glass draws them.
    for (int i = 0; i < 34; i++) {
        float2 seed = float2(i*1.7, i*3.1);
        float far = hash(seed + 11);
        float2 at = float2((hash(seed) - 0.5)*1.25, -0.010 - 0.13*hash(seed + 2)*hash(seed + 3));
        float r = mix(0.006, 0.019, far*far);
        float d = length((p - at) / float2(0.56, 1)) / r;
        float3 hue = mix(float3(1.0, 0.50, 0.17), 0.5 + 0.5*cos(6.28*(hash(seed + 7) + float3(0.0, 0.36, 0.62))), step(0.5, hash(seed + 5)));
        float disc = smoothstep(1.0, 0.86, d) * (0.62 + 0.38*smoothstep(0.55, 0.98, d));
        float shine = 0.15 * (0.75 + 0.25*sin(time*(0.5 + hash(seed)) + i));
        color += hue * shine * (disc + 0.10*exp(-d*d*0.35)) + mirror(p, float2(at.x, 0), r*0.5, hue*0.42, ripple);
    }

    // Street lamps pass by on both sides.
    for (int i = 0; i < 10; i++) {
        float z = fract(float(i/2)/5 - time*0.09) + 0.045, side = i % 2 ? 1 : -1;
        float3 shine = float3(1.0, 0.58, 0.22) * smoothstep(1.04, 0.7, z);
        float2 at = float2(side*0.105, -0.070) / z;
        color += lamp(p, at, 0.0029/z, shine) + mirror(p, float2(at.x, 0.012/z), 0.0030/z, shine, ripple);
    }
    // Cars drive toward us on the left and away on the right.
    for (int i = 0; i < 6; i++) {
        bool comes = i < 3;
        float n = float(i % 3);
        float z = comes ? 1.02 - fract(time*0.115 + n/3 + 0.05*sin(n*2)) * 0.93 : 0.17 + 0.25*n + 0.05*sin(time*0.35 + n*2.1);
        float2 car = float2(comes ? -0.044 - 0.012*(i % 2) : 0.036 + 0.020*(i % 2), 0.0175) / z;
        float wide = 0.0118 / z;
        float2 body = abs((p - car + float2(0, wide*0.62)) / wide) - float2(1.15, 0.72);
        color *= 1 - 0.93*smoothstep(0.42, -0.02, length(max(body, 0.0)));
        color *= 1 - 0.75*exp(-pow((p.x - car.x)/(wide*1.5), 4.0)) * exp(-pow((p.y - car.y - wide*0.75)/(wide*0.45), 2.0));
        float3 shine = comes ? float3(0.90, 0.96, 1.0) * smoothstep(1.02, 0.85, z) : float3(1.0, 0.075, 0.04) * 0.60;
        float r = (comes ? 0.0027 : 0.0017) / z;
        for (int s = -1; s <= 1; s += 2) {
            float2 at = car + float2(s*wide, 0);
            color += lamp(p, at, r, shine) + mirror(p, at + float2(0, wide*0.5), r*1.15, shine*1.5, ripple);
        }
    }
    color = 1 - exp(-1.9*color);
    float grain = hash(pos + fract(time)*97) - 0.5;
    return half4(half3(pow(color, float3(1/2.2)) + grain*0.022), 1);
}
