#include <metal_stdlib>
using namespace metal;

// Positions are in velocity cells with y pointing down, like SwiftUI. Matches FluidUniforms.
struct Fluid {
    float4 grid;    // cell counts, time step
    float4 from;    // previous emitter position, radius
    float4 to;      // current emitter position, strength
    float4 motion;  // emitter velocity, time
    float4 view;    // visible width and height in cells, floor, fragment count
    float4 burst;   // expansion, ember chance, short side of the view in cells, churn
    float4 look;    // palette from blue to orange, cooling, lift, smoke clearing
    float4 fire;    // fuel of the gas that enters, breeze across and down
};

using Volume = texture3d<float, access::sample>;
using Target = texture3d<float, access::write>;

// Air and smoke leave through every side.
constexpr sampler open(filter::linear, address::clamp_to_zero);
constexpr sampler closed(filter::linear, address::clamp_to_edge);

static float3 ripple(float3 p, float t) {
    float3 q = p + 1.7*sin(p.zxy*0.7 + t);
    return sin(q.yzx*1.3 + t*float3(3.1, -2.3, 2.7)) + 0.6*sin(q.zxy*2.3 - t*float3(4.7, 3.9, -5.3));
}

static float3 random(uint seed) {
    uint3 v = uint3(seed, seed ^ 0x9e3779b9, seed + 0x7f4a7c15) * 1664525u + 1013904223u;
    v.x += v.y*v.z; v.y += v.z*v.x; v.z += v.x*v.y;
    v ^= v >> 16;
    v.x += v.y*v.z; v.y += v.z*v.x; v.z += v.x*v.y;
    return float3(v) / 4294967295.0;
}

// Smooth noise from 0 to 1 that never repeats visibly, unlike the ripples.
static float noise(float3 p) {
    float3 cell = floor(p), t = p - cell;
    t = t*t*(3 - 2*t);
    float2 slice[2];
    for (int z = 0; z < 2; z++) {
        float4 h;
        for (int i = 0; i < 4; i++) {
            int3 q = int3(cell) + int3(i & 1, i >> 1, z);
            uint n = uint(q.x)*73856093u ^ uint(q.y)*19349663u ^ uint(q.z)*83492791u;
            n = (n ^ (n >> 13)) * 1274126177u;
            h[i] = float((n ^ (n >> 16)) & 0xffffu) / 65535.0;
        }
        slice[z] = mix(h.xz, h.yw, t.x);
    }
    float2 rows = mix(slice[0], slice[1], t.z);
    return mix(rows.x, rows.y, t.y);
}

// Noise from 0 to 1 whose lattice is turned, so that no detail lines up with the grid.
static float turnedNoise(float3 p) {
    p = float3(dot(p, float3(0.36, 0.48, -0.8)), dot(p, float3(-0.8, 0.6, 0)), dot(p, float3(0.48, 0.64, 0.6)));
    float3 cell = floor(p), t = p - cell;
    float3 s = t*t*t*(t*(6*t - 15) + 10);
    float value[8];
    for (int i = 0; i < 8; i++) {
        int3 o = int3(i & 1, (i >> 1) & 1, i >> 2), q = int3(cell) + o;
        uint n = uint(q.x)*73856093u ^ uint(q.y)*19349663u ^ uint(q.z)*83492791u;
        value[i] = dot(random(n) * 2 - 1, t - float3(o));
    }
    float4 x = mix(float4(value[0], value[2], value[4], value[6]), float4(value[1], value[3], value[5], value[7]), s.x);
    float2 y = mix(x.xz, x.yw, s.y);
    return saturate(0.5 + 0.95*mix(y.x, y.y, s.z));
}

// A cubic B-spline from eight filtered samples. It has no creases between cells.
static float2 smoothSample(Volume volume, float3 u) {
    float3 size = float3(volume.get_width(), volume.get_height(), volume.get_depth());
    float3 p = u*size - 0.5, i = floor(p), t = p - i;
    float3 w0 = (1 - t)*(1 - t)*(1 - t)/6, w1 = (4 - 6*t*t + 3*t*t*t)/6, w3 = t*t*t/6;
    float3 low = w0 + w1, high = 1 - low;
    float3 a = (i - 0.5 + w1/low) / size, b = (i + 1.5 + w3/high) / size;
    float2 sum = float2(0);
    for (int k = 0; k < 8; k++) {
        bool3 far = bool3(k & 1, k & 2, k & 4);
        float3 w = select(low, high, far);
        sum += w.x*w.y*w.z * volume.sample(open, select(a, b, far)).xy;
    }
    return sum;
}

static float emitter(float3 p, constant Fluid &f) {
    // A blast has a ragged shape, a ball of fire is smooth.
    p += f.look.x * f.from.w * (0.38*ripple(p*2.1/f.from.w, f.motion.w) + 0.2*ripple(p*5/f.from.w, f.motion.w));
    float3 path = f.to.xyz - f.from.xyz;
    float h = saturate(dot(p - f.from.xyz, path) / max(dot(path, path), 0.0001));
    float d = length(p - f.from.xyz - h*path) / f.from.w;
    return f.to.w * exp(-d*d*d);
}

// The strength of burning fragments at a point. Also returns the speed of the strongest one.
static float debris(float3 p, constant Fluid &f, constant float4 *fragments, thread float3 &velocity) {
    float strongest = 0;
    for (int i = 0; i < int(f.view.w); i++) {
        float4 from = fragments[2*i];
        float3 path = fragments[2*i + 1].xyz - from.xyz;
        float h = saturate(dot(p - from.xyz, path) / max(dot(path, path), 0.0001));
        float d = length(p - from.xyz - h*path) / from.w;
        float strength = exp(-d*d);
        if (strength > strongest) {
            strongest = strength;
            velocity = path / max(f.grid.w, 0.001);
        }
    }
    return strongest;
}

// The row of cells where the ground begins, seen in the middle plane.
static float floorRow(constant Fluid &f) {
    return 0.5*f.grid.y + (f.view.z - 0.5)*f.view.y;
}

kernel void fluidClear(Target out [[texture(0)]], uint3 id [[thread_position_in_grid]]) {
    out.write(0, id);
}

// Smoke is stored as density and heat, at twice the resolution of the velocity.
kernel void fluidCurl(Volume velocity [[texture(0)]], Target out [[texture(1)]],
                      constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz, p = (float3(id) + 0.5) * c;
    float3 dx = velocity.sample(closed, p + float3(c.x,0,0)).xyz - velocity.sample(closed, p - float3(c.x,0,0)).xyz;
    float3 dy = velocity.sample(closed, p + float3(0,c.y,0)).xyz - velocity.sample(closed, p - float3(0,c.y,0)).xyz;
    float3 dz = velocity.sample(closed, p + float3(0,0,c.z)).xyz - velocity.sample(closed, p - float3(0,0,c.z)).xyz;
    float3 curl = 0.5 * float3(dy.z - dz.y, dz.x - dx.z, dx.y - dy.x);
    out.write(float4(curl, length(curl)), id);
}

kernel void fluidForces(Volume velocity [[texture(0)]], Volume curl [[texture(1)]], Volume smoke [[texture(2)]],
                        Target out [[texture(3)]], constant Fluid &f [[buffer(0)]],
                        constant float4 *fragments [[buffer(2)]], uint3 id [[thread_position_in_grid]]) {
    float dt = f.grid.w;
    float3 c = 1 / f.grid.xyz, p = float3(id) + 0.5, u = p * c;
    float3 v = velocity.sample(closed, u).xyz;
    v = velocity.sample(closed, (p - 0.5*dt*v) * c).xyz;
    v = velocity.sample(open, (p - dt*v) * c).xyz * exp(-0.35*dt);

    // Feed energy back into small eddies that the coarse grid smooths away.
    float3 slope = float3(curl.sample(closed, u + float3(c.x,0,0)).w - curl.sample(closed, u - float3(c.x,0,0)).w,
                          curl.sample(closed, u + float3(0,c.y,0)).w - curl.sample(closed, u - float3(0,c.y,0)).w,
                          curl.sample(closed, u + float3(0,0,c.z)).w - curl.sample(closed, u - float3(0,0,c.z)).w);
    float3 w = curl.sample(closed, u).xyz;
    float2 gas = smoke.sample(open, u).xy;
    v += dt * 9.0 * saturate(gas.x * 4) * cross(slope / (length(slope) + 0.01), w);
    v.y -= dt * f.look.z * (46*min(gas.y, 1.25) + 5*gas.x);

    // Burning gas churns at several scales, which folds soot into the flames.
    if (f.burst.w > 0) {
        float3 q = p * 26 / f.burst.z;
        float3 churn = 0.22*ripple(q * 0.5, 0.5*f.motion.w) + ripple(q.zxy * 1.5, f.motion.w) + ripple(q.yzx * 3.1, 2*f.motion.w);
        v += dt * f.burst.w * f.burst.z * saturate(1.6*gas.y) * churn;
    }

    float source = emitter(p, f);
    float speed = length(f.motion.xyz);
    float3 push = mix(0.42, 0.75, f.look.x)*f.motion.xyz + (9 + 0.16*speed) * ripple(p * 5.5 / f.from.w * 0.32, f.motion.w);
    v = mix(v, push, saturate(source * 14 * dt));
    float3 flight = float3(0);
    float loose = debris(p, f, fragments, flight);
    v = mix(v, 0.55*flight, saturate(loose * 20 * dt));
    // Smoke spreads along the ground instead of sinking into it.
    if (p.y > floorRow(f)) v.y = min(v.y, 0.0);
    out.write(float4(clamp(v, -400, 400), 0), id);
}

kernel void fluidDivergence(texture3d<float> velocity [[texture(0)]], Target out [[texture(1)]],
                            constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    int3 p = int3(id), m = int3(f.grid.xyz) - 1;
    #define V(o) velocity.read(uint3(clamp(p + o, 0, m)))
    float d = V(int3(1,0,0)).x - V(int3(-1,0,0)).x + V(int3(0,1,0)).y - V(int3(0,-1,0)).y
            + V(int3(0,0,1)).z - V(int3(0,0,-1)).z;
    // Burning gas expands. Uneven fuel makes some lobes shoot out ahead of others.
    if (f.burst.x > 0) {
        float3 c = float3(id) + 0.5;
        d -= 2 * f.burst.x * emitter(c, f) * max(0.0, 1 + 0.9*ripple(c * 0.33, f.motion.w * 0.4).x);
    }
    out.write(0.5 * d, id);
}

static float pressureAt(texture3d<float> pressure, int3 p, int3 m) {
    // Walls in front and behind hold the smoke, the other sides are open.
    if (any(p.xy < 0) || any(p.xy > m.xy)) return 0;
    return pressure.read(uint3(p.x, p.y, clamp(p.z, 0, m.z))).x;
}

kernel void fluidPressure(texture3d<float> pressure [[texture(0)]], texture3d<float> divergence [[texture(1)]],
                          Target out [[texture(2)]], constant Fluid &f [[buffer(0)]],
                          uint3 id [[thread_position_in_grid]]) {
    int3 p = int3(id), m = int3(f.grid.xyz) - 1;
    float sum = pressureAt(pressure, p + int3(1,0,0), m) + pressureAt(pressure, p - int3(1,0,0), m)
              + pressureAt(pressure, p + int3(0,1,0), m) + pressureAt(pressure, p - int3(0,1,0), m)
              + pressureAt(pressure, p + int3(0,0,1), m) + pressureAt(pressure, p - int3(0,0,1), m);
    out.write((sum - divergence.read(id).x) / 6, id);
}

kernel void fluidProject(texture3d<float> velocity [[texture(0)]], texture3d<float> pressure [[texture(1)]],
                         Target out [[texture(2)]], constant Fluid &f [[buffer(0)]],
                         uint3 id [[thread_position_in_grid]]) {
    int3 p = int3(id), m = int3(f.grid.xyz) - 1;
    float3 slope = float3(
        pressureAt(pressure, p + int3(1,0,0), m) - pressureAt(pressure, p - int3(1,0,0), m),
        pressureAt(pressure, p + int3(0,1,0), m) - pressureAt(pressure, p - int3(0,1,0), m),
        pressureAt(pressure, p + int3(0,0,1), m) - pressureAt(pressure, p - int3(0,0,1), m));
    float3 v = velocity.read(id).xyz - 0.5*slope;
    if (p.z == 0 || p.z == m.z) v.z = 0;
    out.write(float4(v, 0), id);
}

// Average each cell with its neighbors, which cancels values that alternate from cell to cell.
static float3 averaged(Volume velocity, float3 u, float3 c) {
    float3 sum = float3(0);
    for (int i = 0; i < 8; i++) {
        sum += velocity.sample(closed, u + c * (float3(i & 1, (i >> 1) & 1, i >> 2) - 0.5)).xyz;
    }
    return sum / 8;
}

kernel void fluidAverage(Volume velocity [[texture(0)]], Target out [[texture(1)]],
                         constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz;
    out.write(float4(averaged(velocity, (float3(id) + 0.5) * c, c), 0), id);
}

// The pressure solve can't see a checkerboard in the air. Averaging twice removes it and spares the larger swirls.
kernel void fluidUnweave(Volume average [[texture(0)]], Target out [[texture(1)]],
                         constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz;
    out.write(float4(2*average.read(id).xyz - averaged(average, (float3(id) + 0.5) * c, c), 0), id);
}

kernel void fluidAdvect(Volume smoke [[texture(0)]], Volume velocity [[texture(1)]], Target out [[texture(2)]],
                        constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 u = (float3(id) + 0.5) / float3(out.get_width(), out.get_height(), out.get_depth());
    float3 v = velocity.sample(closed, u).xyz * f.grid.w / f.grid.xyz;
    out.write(smoke.sample(open, u - v), id);
}

// Functions with a `Smooth` twin share their code. The twin removes traces of the grid at a higher cost.

// MacCormack correction: undo the blur of the first pass, limited to the values it came from.
template <bool isSmooth>
static void sharpen(Volume smoke, Volume velocity, Volume moved,
                         Target out, constant Fluid &f,
                         constant float4 *fragments, uint3 id) {
    float dt = f.grid.w;
    float3 size = float3(out.get_width(), out.get_height(), out.get_depth());
    float3 u = (float3(id) + 0.5) / size;
    float3 v = velocity.sample(closed, u).xyz * dt / f.grid.xyz;
    float2 first = moved.read(id).xy;
    float2 gas = first + 0.5 * (smoke.read(id).xy - moved.sample(open, u + v).xy);
    int3 corner = int3(floor((u - v)*size - 0.5));
    float2 low = float2(1e5), high = float2(0);
    for (int i = 0; i < 8; i++) {
        int3 q = corner + int3(i & 1, (i >> 1) & 1, i >> 2);
        float2 near = any(q < 0) || any(q >= int3(size)) ? float2(0) : smoke.read(uint3(q)).xy;
        low = min(low, near);
        high = max(high, near);
    }
    if (isSmooth) {
        // Where sharpening overshoots, keep the soft value. Clamping would print the cell into the smoke.
        gas = select(gas, first, gas < low || gas > high);
    } else {
        gas = clamp(gas, low, high);
    }

    // Thin smoke clears faster than dense smoke, which keeps the edges crisp.
    gas.x = max(0.0, gas.x * exp(-f.look.w*dt) - 0.035*dt);
    float3 p = u * f.grid.xyz;
    // Explosions burn out in patches.
    float cooling = f.look.y;
    if (f.look.x > 0) {
        float3 q = p * 13 / f.burst.z + float3(0, 1.5*f.motion.w, 0);
        float patches = isSmooth ? turnedNoise(q) : noise(q);
        // Fuel burns at a steady rate, faster where the gas meets fresh air.
        cooling *= 0.55 + 1.5*smoothstep(0.35, 0.8, patches);
        gas.y = max(0.0, gas.y - cooling * mix(2.2, 1.0, smoothstep(0.05, 0.5, gas.x)) * dt);
    } else {
        gas.y = max(0.0, gas.y * exp(-cooling*dt) - 0.1*dt);
    }
    float grain = 0.8 + 0.2 * ripple(p * 0.7, f.motion.w).x;
    float source = saturate(1.6 * emitter(p, f) * grain);
    float fuel = 1;
    if (f.look.x > 0) {
        float3 q = p * 40 / f.burst.z;
        fuel = smoothstep(-1.1, 1.2, ripple(q, f.motion.w).x + 0.6*ripple(q.yzx * 2.1, f.motion.w).y);
    }
    gas = max(gas, source * float2(1.0, f.fire.x * mix(0.5, 1.0, fuel)));
    float3 flight;
    gas = max(gas, debris(p, f, fragments, flight) * float2(0.55, 1.4));
    out.write(float4(gas, 0, 0), id);
}

kernel void fluidSharpen(Volume smoke [[texture(0)]], Volume velocity [[texture(1)]], Volume moved [[texture(2)]],
                         Target out [[texture(3)]], constant Fluid &f [[buffer(0)]],
                         constant float4 *fragments [[buffer(2)]], uint3 id [[thread_position_in_grid]]) {
    sharpen<false>(smoke, velocity, moved, out, f, fragments, id);
}

kernel void fluidSharpenSmooth(Volume smoke [[texture(0)]], Volume velocity [[texture(1)]], Volume moved [[texture(2)]],
                               Target out [[texture(3)]], constant Fluid &f [[buffer(0)]],
                               constant float4 *fragments [[buffer(2)]], uint3 id [[thread_position_in_grid]]) {
    sharpen<true>(smoke, velocity, moved, out, f, fragments, id);
}

constant float3 keyLight = float3(0.38, -0.9, -0.21);

// Red holds the key light that reaches a cell, green the glow of nearby fire.
kernel void fluidLight(Volume smoke [[texture(0)]], Target out [[texture(1)]],
                       constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz, u = (float3(id) + 0.5) * c;
    float depth = 0, stride = 1.2, travelled = 1.2;
    for (int i = 0; i < 9; i++) {
        depth += smoke.sample(open, u + keyLight*travelled*c).x * stride;
        stride *= 1.22;
        travelled += stride;
    }
    float heat = min(smoke.sample(open, u).y, 1.25);
    out.write(float4(exp(-0.5*depth), heat*heat, 0, 0), id);
}

template <bool isSmooth>
static void glow(Volume light, Target out, constant Fluid &f,
                      constant float &stride, uint3 id) {
    float3 c = 1 / f.grid.xyz, u = (float3(id) + 0.5) * c, s = c * stride;
    float2 center = light.sample(open, u).xy;
    if (isSmooth && stride < 2) {
        // Soften the steps between shadowed cells.
        float shade = 0;
        for (int i = 0; i < 8; i++) {
            shade += light.sample(open, u + c * (float3(i & 1, (i >> 1) & 1, i >> 2) - 0.5)).x;
        }
        center.x = shade / 8;
    }
    // Combine the faces and corners of a cube to keep the halo round.
    float corners = 0, faces = 0;
    for (int i = 0; i < 8; i++) {
        corners += light.sample(open, u + s * (float3(i & 1, (i >> 1) & 1, i >> 2)*2 - 1)).y;
    }
    for (int i = 0; i < 3; i++) {
        float3 axis = float3(i == 0, i == 1, i == 2) * 1.75 * s;
        faces += light.sample(open, u + axis).y + light.sample(open, u - axis).y;
    }
    out.write(float4(center.x, 0.12*center.y + 0.068*faces + 0.059*corners, 0, 0), id);
}

kernel void fluidGlow(Volume light [[texture(0)]], Target out [[texture(1)]], constant Fluid &f [[buffer(0)]],
                      constant float &stride [[buffer(1)]], uint3 id [[thread_position_in_grid]]) {
    glow<false>(light, out, f, stride, id);
}

kernel void fluidGlowSmooth(Volume light [[texture(0)]], Target out [[texture(1)]], constant Fluid &f [[buffer(0)]],
                            constant float &stride [[buffer(1)]], uint3 id [[thread_position_in_grid]]) {
    glow<true>(light, out, f, stride, id);
}

struct Screen {
    float4 position [[position]];
    float2 uv;
};

vertex Screen fluidVertex(uint id [[vertex_id]]) {
    float2 uv = float2((id << 1) & 2, id & 2);
    return { float4(uv.x*2 - 1, 1 - uv.y*2, 0, 1), uv };
}

static float3 flameColor(float heat, float blaze) {
    if (blaze > 0) {
        float3 color = mix(float3(0.5, 0.01, 0.004), float3(1.0, 0.065, 0.013), smoothstep(0.08, 0.45, heat));
        return mix(color, float3(1.0, 0.17, 0.05), smoothstep(0.6, 1.1, heat));
    }
    float3 color = mix(float3(0.0, 0.1, 0.9), float3(0.03, 0.36, 1.0), smoothstep(0.15, 0.6, heat));
    return mix(color, float3(0.62, 0.9, 1.0), smoothstep(0.65, 1.15, heat));
}

template <bool isSmooth>
static float4 march(Screen in, Volume smoke, Volume light,
                              constant Fluid &f) {
    // The emitter's plane fills the view exactly, so the flame stays under the finger.
    float3 middle = 0.5 * f.grid.xyz;
    float3 target = middle + float3((in.uv - 0.5) * f.view.xy, 0);
    float3 eye = float3(middle.xy, -1.5 * max(f.view.x, f.view.y));
    float3 ray = normalize(target - eye);
    float near = -eye.z / ray.z, far = (f.grid.z - eye.z) / ray.z;
    float stepSize = isSmooth ? 0.55 : 0.85;
    float dither = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715))));

    float blaze = f.look.x;
    float3 halo = mix(float3(0.03, 0.2, 0.62), float3(0.75, 0.17, 0.03), blaze);
    float3 bounce = mix(float3(0.0, 0.24, 0.85), float3(0.8, 0.13, 0.02), blaze);
    float3 soot = mix(float3(0.235, 0.22, 0.195), float3(0.06, 0.072, 0.084), blaze);
    float3 color = float3(0);
    float clear = 1;
    for (float t = near + stepSize*dither; t < far && clear > 0.015; t += stepSize) {
        float3 u = (eye + t*ray) / f.grid.xyz;
        float2 gas = smoke.sample(open, u).xy;
        float2 lit = light.sample(open, u).xy;
        // A little scatter in clear air gives the flame its halo.
        color += clear * halo * lit.y * mix(0.04, 0.011, blaze) * stepSize;
        if (gas.x < 0.012) continue;
        if (isSmooth) gas = smoothSample(smoke, u);
        if (blaze > 0) {
            // Break up the flames below the size of a cell.
            float3 q = u * f.grid.xyz * 96 / f.burst.z;
            float3 slow = q*0.42 + float3(0, 5*f.motion.w, 0), fast = q*0.95 + float3(0, 9*f.motion.w, 0);
            float torn = isSmooth ? turnedNoise(slow) + 0.5*turnedNoise(fast) : noise(slow) + 0.5*noise(fast);
            // Gas glows fully until it is nearly out of fuel.
            gas.y = min(gas.y * 1.2, 1.0) * saturate(0.36 + 0.8*torn);
        }
        // Fresh soot is black. It turns blue-grey as it thins.
        float3 dust = soot * mix(1.0, 1 - 0.88*smoothstep(0.12, 0.5, gas.x), blaze);
        float ahead = smoke.sample(open, u + keyLight * 1.7 / f.grid.xyz).x;
        float facing = smoothstep(-0.55, 0.75, gas.x - ahead);
        float body = smoothstep(0.02, 0.45, gas.x);
        // Flames and thin smoke let light through, fresh soot does not.
        float haze = mix(0.62, 0.85 * gas.x * (1 - 0.6*smoothstep(0.25, 0.8, gas.y)), blaze);
        float absorbed = 1 - exp(-haze * body * stepSize);
        float3 surface = dust * (1.1*lit.x*facing + 0.012 + 0.07*facing*facing);
        surface += bounce * lit.y * (0.25 + 1.2*facing) * (1 - 0.82*blaze);
        float fire = gas.y * (0.8 + 3*gas.y*gas.y);
        // Soot hides the cooler gas, so an explosion shows sharp patches of fire.
        fire = mix(fire, (4.2 * smoothstep(0.24, 0.95, gas.y) + 0.25*gas.y) * smoothstep(0.05, 0.4, gas.x), blaze);
        float relief = mix(0.2 + 1.2*facing, 0.35 + 0.8*facing, blaze);
        surface += flameColor(gas.y, blaze) * fire * relief;
        color += clear * absorbed * surface;
        clear *= 1 - absorbed;
    }
    // Firelight falls on the ground below. Look up through the glow above each spot.
    if (in.uv.y > f.view.z) {
        float depth = (in.uv.y - f.view.z) / max(1 - f.view.z, 0.01);
        float3 sum = float3(0);
        for (int y = 0; y < 7; y++) {
            for (int x = -3; x <= 3; x++) {
                float2 spot = float2(in.uv.x + x*0.055*(0.6 + depth), f.view.z - 0.03 - y*0.07);
                float3 at = float3(0.5*f.grid.xy + (spot - 0.5)*f.view.xy, 0.5*f.grid.z) / f.grid.xyz;
                sum += light.sample(open, at).y / (1 + 0.35*x*x + 0.3*y);
            }
        }
        // Uneven soil, stretched toward the horizon.
        float2 soil = float2((in.uv.x - 0.5) / (0.25 + depth), 9 / (0.25 + depth)) * float2(34, 6);
        float grain = 0.55 + 0.9*noise(float3(soil, 0.5));
        color += clear * halo * sum * 0.07 * grain * smoothstep(0.0, 0.25, depth) * (1 - 0.4*depth);
    }
    color = 1 - exp(-1.35*color);
    color = pow(color, float3(1/2.2)) + (dither - 0.5)/255;
    // Premultiplied, so the glow adds light to the views behind.
    float alpha = 1 - clear;
    float glow = max3(color.r, color.g, color.b);
    return float4(max(color, 0) * smoothstep(0.0, 0.12, glow + alpha), saturate(alpha));
}

fragment float4 fluidFragment(Screen in [[stage_in]], Volume smoke [[texture(0)]], Volume light [[texture(1)]],
                              constant Fluid &f [[buffer(0)]]) {
    return march<false>(in, smoke, light, f);
}

fragment float4 fluidFragmentSmooth(Screen in [[stage_in]], Volume smoke [[texture(0)]], Volume light [[texture(1)]],
                                    constant Fluid &f [[buffer(0)]]) {
    return march<true>(in, smoke, light, f);
}

// Blend neighboring pixels, so the dither that hides the steps of the ray march disappears too.
fragment float4 fluidResolve(Screen in [[stage_in]], texture2d<float> image [[texture(0)]]) {
    int2 p = int2(in.position.xy), m = int2(image.get_width(), image.get_height()) - 1;
    float4 sum = float4(0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            sum += image.read(uint2(clamp(p + int2(x, y), int2(0), m)));
        }
    }
    float grain = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715))));
    return sum / 9 + float4(float3((grain - 0.5) / 255), 0);
}

struct Ember {
    float4 position;  // cells, remaining life in seconds
    float4 velocity;  // cells per second, brightness
};

// Embers shoot out of a blast, then drag and gravity hand them over to the air.
kernel void fluidEmbers(Volume velocity [[texture(0)]], constant Fluid &f [[buffer(0)]],
                        device Ember *embers [[buffer(1)]], uint id [[thread_position_in_grid]]) {
    Ember e = embers[id];
    float dt = f.grid.w;
    uint seed = id * 7919u + uint(f.motion.w * 240) * 104729u;
    if (e.position.w <= 0) {
        float3 a = random(seed), b = random(seed + 1);
        if (a.x < f.burst.y) {
            float z = 2*b.x - 1, turn = 2 * M_PI_F * b.y;
            float3 way = float3(sqrt(1 - z*z) * float2(cos(turn), sin(turn)), z);
            float speed = f.burst.z * mix(0.25, 1.9, b.z*b.z);
            e.position = float4(f.to.xyz + way * f.from.w * a.y, mix(1.2, 5.0, a.z*a.z));
            float3 surge = 0.4*f.motion.xyz;
            e.velocity = float4(way * speed * float3(1, 1, 0.35) + surge, mix(0.4, 1.4, a.y));
        }
    } else {
        float3 u = e.position.xyz / f.grid.xyz;
        float3 air = velocity.sample(open, u).xyz;
        float3 flutter = 0.12 * f.burst.z * (random(seed + 2) - 0.5);
        e.velocity.xyz += (air - e.velocity.xyz) * (1 - exp(-1.9*dt)) + flutter;
        e.velocity.y += 0.42 * f.burst.z * dt;
        e.position.xyz += e.velocity.xyz * dt;
        // Embers land at different distances from the viewer and stay there.
        float ground = floorRow(f) + 0.2 * f.view.y * (1 - f.view.z) * (1 + 3.4*random(id).x);
        if (e.position.y > ground) {
            e.position.y = ground;
            e.velocity.xyz = float3(0);
        }
        e.position.w -= dt;
    }
    embers[id] = e;
}

struct Spark {
    float4 position [[position]];
    float2 uv;
    float3 color [[flat]];
};

vertex Spark emberVertex(uint vertexID [[vertex_id]], uint id [[instance_id]], constant Fluid &f [[buffer(0)]],
                         const device Ember *embers [[buffer(1)]]) {
    Ember e = embers[id];
    if (e.position.w <= 0) return { float4(2, 2, 0, 1), float2(0), float3(0) };
    // Undo the ray from the eye, so embers line up with the smoke.
    float3 middle = 0.5 * f.grid.xyz;
    float eye = 1.5 * max(f.view.x, f.view.y);
    float3 tail = e.position.xyz - e.velocity.xyz * 0.02;
    float2 head2 = (e.position.xy - middle.xy) * (eye + middle.z) / (eye + e.position.z);
    float2 tail2 = (tail.xy - middle.xy) * (eye + middle.z) / (eye + tail.z);
    float2 along = head2 - tail2;
    float reach = length(along);
    along = reach > 0.0001 ? along / reach : float2(1, 0);
    float width = 0.0023 * f.burst.z * mix(0.7, 1.3, saturate(e.velocity.w));
    float2 corner = float2(vertexID & 1, vertexID >> 1) * 2 - 1;
    float2 center = (head2 + tail2) / 2;
    float2 p = center + along * corner.x * (reach/2 + width) + float2(-along.y, along.x) * corner.y * width;
    float2 clip = p / f.view.xy * 2;
    float life = saturate(e.position.w / 0.9);
    float flicker = 0.75 + 0.25*sin(e.position.w * 31 + float(id));
    float3 color = mix(float3(1.0, 0.16, 0.02), float3(1.0, 0.66, 0.28), life) * e.velocity.w * life * flicker;
    return { float4(clip.x, -clip.y, 0, 1), corner, color };
}

fragment float4 emberFragment(Spark in [[stage_in]]) {
    float2 d = 1 - in.uv*in.uv;
    return float4(in.color * saturate(d.x * 1.6) * d.y, 0);
}

// MARK: Frost

struct Droplet {
    float4 position;  // cells, age in seconds; zero means it is still in the cup
    float4 velocity;  // cells per second, size
};

struct Pour {
    float4 ways;      // directions of the water at the start and end of the step
    float4 progress;  // how empty the cup was and is, number of the cup, whether it pours
};

kernel void fluidDry(Target out [[texture(0)]], device uint *vapor [[buffer(3)]],
                     uint3 id [[thread_position_in_grid]]) {
    vapor[id.x + out.get_width()*(id.y + out.get_height()*id.z)] = 0;
}

constant float vaporScale = 2048;

// Water leaves the cup in streams. The droplets of a stream share a path but not a speed,
// so together they draw one long streak.
kernel void fluidDroplets(Volume velocity [[texture(0)]], constant Fluid &f [[buffer(0)]],
                          device Droplet *droplets [[buffer(1)]], device atomic_uint *vapor [[buffer(3)]],
                          constant Pour &pour [[buffer(4)]], uint id [[thread_position_in_grid]]) {
    Droplet d = droplets[id];
    float dt = f.grid.w, unit = f.burst.z;
    uint cup = uint(pour.progress.z) * 7919u;
    uint stream = id / 14;
    float3 a = random(stream * 31u + cup), b = random(stream * 57u + cup + 3u), own = random(id * 101u + cup + 11u);

    if (pour.progress.w > 0 && a.x >= pour.progress.x && a.x < pour.progress.y) {
        float h = (a.x - pour.progress.x) / max(pour.progress.y - pour.progress.x, 0.0001);
        float2 way = normalize(mix(pour.ways.xy, pour.ways.zw, h));
        float spread = 0.5 * (a.y + b.x - 1);
        way = float2(way.x*cos(spread) - way.y*sin(spread), way.x*sin(spread) + way.y*cos(spread));
        // Most of the water stays near the arch, and a few drops race ahead.
        float speed = unit * mix(0.5, 2.9, pow(own.x, 1.5)) * mix(0.55, 1.12, a.z);
        d.position = float4(mix(f.from.xyz, f.to.xyz, h) + float3(0, 0, (b.y - 0.5) * 0.1 * unit), 0.0001);
        d.velocity = float4(way * speed, (b.z - 0.5) * 0.55 * unit, mix(0.4, 1.0, own.y));
        // One drop in forty is heavy. It keeps its speed and draws a bold trail.
        if (id % 40 == 7) d.velocity = float4(way * unit * mix(2.6, 3.5, own.x), d.velocity.z, 1.9);
    }
    if (d.position.w <= 0) { return; }

    float3 start = d.position.xyz;
    float age = d.position.w;
    // Drops slow down quickly in the air. What is left after they freeze floats down as ice.
    float ice = smoothstep(0.7, 1.3, age);
    float3 air = velocity.sample(open, start / f.grid.xyz).xyz;
    float3 flutter = ice * 0.05 * unit * (random(id + uint(f.motion.w * 240) * 104729u) - 0.5);
    d.velocity.xyz += (air * mix(0.15, 0.8, ice) - d.velocity.xyz) * (1 - exp(-mix(d.velocity.w > 1.5 ? 2.3 : 3.0, 2.4, ice) * dt)) + flutter;
    d.velocity.y += mix(0.75, 0.2, ice) * unit * dt;
    d.position.xyz += d.velocity.xyz * dt;
    float ground = floorRow(f) + 0.2 * f.view.y * (1 - f.view.z) * (1 + 3.4*own.z);
    if (d.position.y > ground) {
        d.position.y = ground;
        d.velocity.xyz = float3(0);
    }
    d.position.w = age + dt > 4.5 + 2*own.y ? 0 : age + dt;

    // Hot drops steam the most.
    float steam = exp(-3.2 * age) * d.velocity.w;
    if (age < 1.2) {
        float3 path = (d.position.xyz - start) * 2, size = f.grid.xyz * 2;
        int count = clamp(int(length(path)) + 1, 1, 24);
        float amount = min(steam * dt * 60 * mix(0.35, 1.25, b.y*b.y), 1.8) * max(1.0, length(path)) / float(count);
        for (int i = 0; i < count; i++) {
            float3 p = start*2 + path * (float(i) + own.x) / float(count) - 0.5;
            int3 cell = int3(floor(p));
            float3 t = p - floor(p);
            for (int k = 0; k < 8; k++) {
                int3 o = int3(k & 1, (k >> 1) & 1, k >> 2), q = cell + o;
                if (any(q < 0) || any(q >= int3(size))) continue;
                float3 w = select(1 - t, t, bool3(o));
                uint index = uint(q.x) + uint(size.x)*(uint(q.y) + uint(size.y)*uint(q.z));
                atomic_fetch_add_explicit(&vapor[index], uint(w.x*w.y*w.z * amount * vaporScale), memory_order_relaxed);
            }
        }
    }
    droplets[id] = d;
}

kernel void fluidCondense(texture3d<float> smoke [[texture(0)]], Target out [[texture(1)]],
                          device uint *vapor [[buffer(3)]], uint3 id [[thread_position_in_grid]]) {
    uint index = id.x + out.get_width()*(id.y + out.get_height()*id.z);
    float2 gas = smoke.read(id).xy;
    float fresh = float(vapor[index]) / vaporScale;
    gas += fresh * float2(1, 0.22);
    gas = min(gas, float2(1.6, 0.8));
    vapor[index] = 0;
    out.write(float4(gas, 0, 0), id);
}

// Vapor drifts with the breeze. Higher air moves faster, which leans the cloud over.
kernel void fluidBreeze(Volume velocity [[texture(0)]], Volume smoke [[texture(1)]], Target out [[texture(2)]],
                        constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 u = (float3(id) + 0.5) / f.grid.xyz;
    float3 v = velocity.read(id).xyz;
    float height = 1.5 - u.y;
    float hold = saturate(smoke.sample(open, u).x * 5);
    v.xy += (f.fire.yz * height - v.xy) * hold * (1 - exp(-0.9 * f.grid.w));
    out.write(float4(v, 0), id);
}

constant float3 winterSun = float3(0.62, -0.6, -0.5);

// Red holds the sunlight that reaches a cell, green the light of the open sky above it.
kernel void fluidLightFrost(Volume smoke [[texture(0)]], Target out [[texture(1)]],
                            constant Fluid &f [[buffer(0)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz, u = (float3(id) + 0.5) * c;
    float2 depth = float2(0);
    float stride = 1.2, travelled = 1.2;
    for (int i = 0; i < 9; i++) {
        depth.x += smoke.sample(open, u + winterSun*travelled*c).x * stride;
        depth.y += smoke.sample(open, u + float3(-0.25, -0.95, 0.1)*travelled*c).x * stride;
        stride *= 1.22;
        travelled += stride;
    }
    out.write(float4(exp(-0.5*depth.x), exp(-0.3*depth.y), 0, 0), id);
}

// Vapor doesn't glow. Only soften the steps between shadowed cells.
kernel void fluidGlowFrost(Volume light [[texture(0)]], Target out [[texture(1)]], constant Fluid &f [[buffer(0)]],
                           constant float &stride [[buffer(1)]], uint3 id [[thread_position_in_grid]]) {
    float3 c = 1 / f.grid.xyz, u = (float3(id) + 0.5) * c;
    float2 sum = float2(0);
    for (int i = 0; i < 8; i++) {
        sum += light.sample(closed, u + c * (float3(i & 1, (i >> 1) & 1, i >> 2) - 0.5)).xy;
    }
    out.write(float4(sum / 8, 0, 0), id);
}

fragment float4 fluidFragmentFrost(Screen in [[stage_in]], Volume smoke [[texture(0)]], Volume light [[texture(1)]],
                                   constant Fluid &f [[buffer(0)]]) {
    float3 middle = 0.5 * f.grid.xyz;
    float3 target = middle + float3((in.uv - 0.5) * f.view.xy, 0);
    float3 eye = float3(middle.xy, -1.5 * max(f.view.x, f.view.y));
    float3 ray = normalize(target - eye);
    float near = -eye.z / ray.z, far = (f.grid.z - eye.z) / ray.z;
    float stepSize = 0.6;
    float dither = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715))));

    float3 color = float3(0);
    float clear = 1;
    for (float t = near + stepSize*dither; t < far && clear > 0.015; t += stepSize) {
        float3 u = (eye + t*ray) / f.grid.xyz;
        if (smoke.sample(open, u).x < 0.004) continue;
        float density = smoothSample(smoke, u).x;
        float2 lit = light.sample(closed, u).xy;
        float ahead = smoke.sample(open, u + winterSun * 1.8 / f.grid.xyz).x;
        float facing = smoothstep(-0.5, 0.6, density - ahead);
        float absorbed = 1 - exp(-0.85 * density * stepSize);
        float3 surface = float3(1.0, 0.86, 0.74) * lit.x * (0.25 + 0.75*facing) * 1.05
                       + float3(0.2, 0.33, 0.58) * (0.25 + 0.75*lit.y);
        // Sunlight passes through the thin edges and makes them shine.
        surface += float3(1.0, 0.8, 0.58) * lit.x * 0.5 * (1 - smoothstep(0.0, 0.3, density));
        color += clear * absorbed * surface;
        clear *= 1 - absorbed;
    }
    float alpha = 1 - clear;
    // Shade the vapor itself, then weigh it by how much it covers.
    float3 shade = color / max(alpha, 0.0001);
    shade = pow(1 - exp(-1.5*shade), float3(1/2.2));
    float4 vapor = float4(shade * alpha, alpha);
    if (in.uv.y > f.view.z) {
        // The cloud between this spot and the sun casts a soft shadow on the snow.
        float depth = (in.uv.y - f.view.z) / max(1 - f.view.z, 0.01), cover = 0;
        for (int y = 0; y < 9; y++) {
            for (int x = -3; x <= 3; x++) {
                // Scatter the samples, so that single streaks don't draw lines on the snow.
                float rise = 0.04 + (y + dither)*0.065;
                float2 spot = float2(in.uv.x + rise*0.35 + (x + fract(dither*7 + y*0.618) - 0.5)*0.06*(0.7 + depth), f.view.z - rise);
                float3 at = float3(0.5*f.grid.xy + (spot - 0.5)*f.view.xy, 0.5*f.grid.z) / f.grid.xyz;
                cover += smoke.sample(open, at).x;
            }
        }
        float shadow = 0.42 * (1 - exp(-0.09*cover)) * smoothstep(0.0, 0.2, depth) * (1 - 0.6*depth);
        vapor += (1 - alpha) * float4(float3(0.1, 0.16, 0.34) * shadow, shadow);
    }
    return vapor;
}

vertex Spark dropletVertex(uint vertexID [[vertex_id]], uint id [[instance_id]], constant Fluid &f [[buffer(0)]],
                           const device Droplet *droplets [[buffer(1)]]) {
    Droplet d = droplets[id];
    float age = d.position.w;
    if (age <= 0) return { float4(2, 2, 0, 1), float2(0), float3(0) };
    float3 middle = 0.5 * f.grid.xyz;
    float eye = 1.5 * max(f.view.x, f.view.y);
    float3 tail = d.position.xyz - d.velocity.xyz * 0.012;
    float2 head2 = (d.position.xy - middle.xy) * (eye + middle.z) / (eye + d.position.z);
    float2 tail2 = (tail.xy - middle.xy) * (eye + middle.z) / (eye + tail.z);
    float2 along = head2 - tail2;
    float reach = length(along);
    along = reach > 0.0001 ? along / reach : float2(1, 0);
    float width = 0.0017 * f.burst.z * mix(0.6, 1.2, min(d.velocity.w, 1.5));
    float2 corner = float2(vertexID & 1, vertexID >> 1) * 2 - 1;
    float2 p = (head2 + tail2)/2 + along*corner.x*(reach/2 + width) + float2(-along.y, along.x)*corner.y*width;
    float2 clip = p / f.view.xy * 2;
    // Tumbling crystals flash when a face catches the sun.
    float3 seed = random(id * 13u);
    float flash = pow(0.5 + 0.5*sin(age * mix(5.0, 14.0, seed.x) + seed.y*40), 10.0);
    float ice = smoothstep(0.5, 1.2, age);
    float fade = saturate((4.5 + 2*seed.z - age) / 1.5) * smoothstep(0.02, 0.12, age);
    // A crystal splits the light, so its color shifts as it turns.
    float3 rainbow = 0.55 + 0.45*cos(6.3*seed.z + 2.2*age + float3(0, 2.1, 4.2));
    float3 glint = mix(float3(0.85, 0.93, 1), rainbow, 0.6);
    float3 color = mix(float3(0.5, 0.62, 0.8) * 0.22, glint * (0.06 + 1.15*flash), ice);
    return { float4(clip.x, -clip.y, 0, 1), corner, color * fade };
}

// MARK: Silk

struct Silk {
    float4 tip;   // cells, size of the ember
    float4 tint;
    uint4 rows;   // newest row, rows, filaments, whether the thread burns
};

// Smoke leaves the ember as a few overlapping ribbons, each woven from many filaments.
constant uint ribbons = 8;
constant float riseSpeed = 0.3;

// Slow vortices in the plane of the view. They travel with the smoke, so they have time to wind it into spirals.
// The flow is the curl of a sum of waves, which neither gathers nor thins the smoke.
static float2 vortices(float2 p, float depth, float time) {
    constexpr float3 waves[7] = {
        float3(5.1, 3.7, 0.045), float3(-8.3, 6.9, 0.07), float3(10.9, 5.3, 0.075), float3(2.9, -13.1, 0.075),
        float3(-15.7, 9.1, 0.062), float3(19.3, 16.9, 0.05), float3(-12.7, -31.3, 0.034)
    };
    float2 v = float2(0);
    for (int i = 0; i < 7; i++) {
        float2 k = waves[i].xy;
        float phase = dot(k, p) + depth * (5 + 2.3*i) + 1.9*i + 0.16*time*(i % 2 ? 1 : -1);
        v += waves[i].z * cos(phase) * float2(k.y, -k.x) / length(k);
    }
    return v;
}

// The direction a ribbon spreads in. It turns slowly, so the ribbons cross and part.
static float3 spread(uint ribbon, float born) {
    float turn = 1.3*ribbon + 0.37*born + 0.6*sin(0.8*born + 2.1*ribbon);
    return float3(cos(turn), 0, 0.8*sin(turn));
}

// Each row of points left the ember in one step. A point holds its position in cells and its age in seconds.
// An age of zero is unused, and a negative age has left the view.
kernel void fluidSilk(Volume velocity [[texture(0)]], constant Fluid &f [[buffer(0)]],
                      device float4 *points [[buffer(1)]], constant Silk &silk [[buffer(4)]],
                      uint id [[thread_position_in_grid]]) {
    uint filaments = silk.rows.z, row = id / filaments, filament = id % filaments;
    uint each = filaments / ribbons, ribbon = filament / each;
    float across = (float(filament % each) + 0.5) / float(each) * 2 - 1;
    float dt = f.grid.w, unit = f.burst.z, time = f.motion.w;
    if (row == silk.rows.x) {
        float3 root = silk.tip.xyz + across * silk.tip.w * spread(ribbon, time);
        root.z += (float(ribbon) - 3.5) * 0.015 * unit;
        points[id] = float4(root, silk.rows.w ? 0.0001 : 0);
        return;
    }
    float4 p = points[id];
    if (p.w <= 0) return;
    float age = p.w, born = time - age;

    // Hands and drafts come from the solver.
    float3 c = 1 / f.grid.xyz;
    float3 flow = averaged(velocity, p.xyz * c, c);
    flow = averaged(velocity, (p.xyz + 0.5*dt*flow) * c, c);
    flow.y -= unit * riseSpeed;
    float2 breeze = f.fire.yz;
    flow.xy += breeze * smoothstep(0.0, 1.6, age);
    // The ribbons open like a fan while the thread is still calm.
    float fan = 0.05 * exp(-0.8*age) * smoothstep(0.0, 0.4, age);
    flow += unit * fan * (across + 0.5*sin(1.7*ribbon + 0.5*born)) * spread(ribbon, born);
    // Then the vortices take over.
    float wild = 0.1*smoothstep(0.2, 1.4, age) + 0.9*smoothstep(1.0, 3.6, age);
    float2 q = p.xy / unit + float2(0, riseSpeed * time) - breeze / unit * time;
    float depth = (p.z - 0.5*f.grid.z) / unit * 4;
    flow.xy += unit * wild * vortices(q, depth, time);
    flow.z += unit * wild * 0.03 * sin(6*q.x - 4.3*q.y + 9*depth);
    p.xyz += dt * flow;
    p.w += dt;
    if (any(p.xyz < -6) || any(p.xyz > f.grid.xyz + 6)) p.w = -p.w;
    points[id] = p;
}

struct Blot {
    float4 position [[position]];
    float3 color [[flat]];
    float2 at;        // distance from the middle, in standard deviations
};

// Draws each point as a soft blot, stretched to reach its neighbors along and across the ribbon. Blots blend without
// joints. Spread smoke becomes a veil, and where the ribbon folds the blots gather into a bright line.
vertex Blot silkVertex(uint vertexID [[vertex_id]], uint instance [[instance_id]], constant Fluid &f [[buffer(0)]],
                       const device float4 *points [[buffer(1)]], constant Silk &silk [[buffer(4)]]) {
    uint rows = silk.rows.y, filaments = silk.rows.z, each = filaments / ribbons;
    uint filament = instance % filaments, back = instance / filaments + 1;
    uint edge = filament % each;
    #define POINT(b, i) points[((silk.rows.x + rows - (b)) % rows) * filaments + (i)]
    float4 p = POINT(back, filament), newer = POINT(back - 1, filament), older = POINT(back + 1, filament);
    float4 left = POINT(back, edge == 0 ? filament : filament - 1);
    float4 right = POINT(back, edge == each - 1 ? filament : filament + 1);
    if (p.w <= 0 || newer.w <= 0 || older.w <= 0 || left.w <= 0 || right.w <= 0) {
        return { float4(2, 2, 0, 1), float3(0), float2(0) };
    }

    float unit = f.burst.z, age = p.w;
    float3 middle = 0.5 * f.grid.xyz;
    float eye = 1.5 * max(f.view.x, f.view.y);
    #define SEEN(a) (((a).xy - middle.xy) * (eye + middle.z) / (eye + (a).z) / unit)
    float2 seen = SEEN(p), next = SEEN(older), last = SEEN(newer);
    float2 along = (next - last) / 2, turn = (next + last) / 2 - seen;
    float2 across = (SEEN(right) - SEEN(left)) / (edge == 0 || edge == each - 1 ? 1 : 2);

    // The spread of the blot as a covariance: along the filament, across the ribbon, and around a bend.
    float soft = 0.0013 + 0.00022*age;
    float xx = 0.5*(along.x*along.x + across.x*across.x) + turn.x*turn.x + soft*soft;
    float yy = 0.5*(along.y*along.y + across.y*across.y) + turn.y*turn.y + soft*soft;
    float xy = 0.5*(along.x*along.y + across.x*across.y) + turn.x*turn.y;
    float mean = (xx + yy) / 2, bias = sqrt(max((xx - yy)*(xx - yy)/4 + xy*xy, 0.0));
    float wide = sqrt(mean + bias), slim = sqrt(max(mean - bias, soft*soft));
    float2 axis = abs(xy) > 1e-9 ? normalize(float2(mean + bias - yy, xy)) : (xx >= yy ? float2(1, 0) : float2(0, 1));

    float2 corner = (float2(vertexID & 1, vertexID >> 1) * 2 - 1) * 2.7;
    float2 at = seen + axis*corner.x*wide + float2(-axis.y, axis.x)*corner.y*slim;
    float2 clip = at * unit / f.view.xy * 2;

    // The ember burns unevenly, which leaves fine stripes along the thread and fainter stretches in it.
    uint ribbon = filament / each;
    float place = (float(edge) + 0.5) / float(each) * 2 - 1, born = f.motion.w - age;
    float bell = pow(1 - place*place, 1.5);
    float stripes = 0.15 + 3.4*turnedNoise(float3(place*7 + 13*ribbon, 0.5*born, 3))
                              *turnedNoise(float3(place*19, 0.3*born, 9.0 + ribbon));
    float puffs = 0.55 + 0.9*turnedNoise(float3(born*0.9, 4.7*ribbon, 1.5));
    float life = float(rows) / 60;
    float fade = smoothstep(0.0, 0.25, age) * (1 - smoothstep(0.55*life, 0.97*life, age));
    // Smoke that has stretched too far has mixed with the air.
    fade *= 1 - smoothstep(0.02, 0.06, wide);
    // The same smoke covers a larger blot more thinly.
    // A point stands for all the smoke since the one before it, which is more after a slow frame.
    float amount = (older.w - newer.w) * 30;
    float light = 5.2e-7 * amount / (wide * slim) * mix(0.3, 1.0, smoothstep(0.1, 2.2, age)) * bell * stripes * puffs * fade;

    // Some ribbons scatter more blue, others more red.
    float hue = sin(2.4*ribbon + 0.25*born);
    float3 shade = silk.tint.rgb * (float3(1.0, 0.86, 1.08) + hue * float3(-0.36, 0.02, 0.14));
    return { float4(clip.x, -clip.y, 0, 1), shade * light, corner };
}

fragment float4 silkFragment(Blot in [[stage_in]]) {
    float amount = exp(-0.5 * dot(in.at, in.at)) - 0.026;
    return float4(in.color * max(amount, 0.0), 0);
}

fragment float4 silkResolve(Screen in [[stage_in]], texture2d<float> image [[texture(0)]]) {
    float3 sum = image.read(uint2(in.position.xy)).rgb;
    // Dense smoke turns white.
    float whole = dot(sum, float3(0.3, 0.4, 0.3));
    // Faint haze sinks into the dark, which sets off the folds.
    sum *= whole / (whole + 0.055);
    float3 color = 1 - exp(-1.15*(sum + 0.12*whole*whole));
    color = pow(color, float3(1/2.2));
    float grain = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715))));
    color = max(color + (grain - 0.5)/255 * step(0.002, whole), 0.0);
    return float4(color, max3(color.r, color.g, color.b));
}

// MARK: Resizing

struct Carry {
    float4 from;   // cells of the old volume
    float4 to;     // cells of the new volume
    float4 scale;  // new cells for each old cell across and down, factor for values
};

// Copies a volume into one of another size, around the middle.
kernel void fluidCarry(Volume old [[texture(0)]], Target out [[texture(1)]], constant Carry &carry [[buffer(5)]],
                       uint3 id [[thread_position_in_grid]]) {
    float3 u = (float3(id) + 0.5) / float3(out.get_width(), out.get_height(), out.get_depth()) - 0.5;
    float2 at = u.xy * carry.to.xy / carry.scale.xy / carry.from.xy + 0.5;
    out.write(old.sample(open, float3(at, u.z + 0.5)) * float4(float3(carry.scale.z), 1), id);
}

// Moves points along with their volume. The last component of each is an age, a size or a brightness.
kernel void fluidCarryPoints(const device float4 *old [[buffer(0)]], device float4 *points [[buffer(1)]],
                             constant uint &stride [[buffer(2)]], constant Carry &carry [[buffer(5)]],
                             uint id [[thread_position_in_grid]]) {
    float4 p = old[id];
    float3 scale = float3(carry.scale.xy, carry.to.z / carry.from.z);
    bool isPosition = id % stride == 0;
    if (isPosition) p.xyz -= carry.from.xyz / 2;
    p.xyz *= scale;
    if (isPosition) p.xyz += carry.to.xyz / 2;
    points[id] = p;
}
