#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float bell(float x) { return exp(-x*x); }

// Matte insert for the demo. The shield itself only samples the supplied SwiftUI layer.
[[ stitchable ]] half4 shieldCore(float2 pos, half4 src, float4 bounds) {
    float2 p = 2.0 * (pos - bounds.xy) / bounds.zw - 1;
    float3 n = float3(p, sqrt(saturate(1 - dot(p,p))));
    float light = dot(n, normalize(float3(0.52, -0.76, 0.4)));
    float3 color = mix(float3(0.068, 0.126, 0.23), float3(0.56, 0.62, 0.74),
                       smoothstep(-0.38, 1.08, light));
    color += 0.09 * bell((light - 1.0) * 5);
    color += float3(0.1, 0.16, 0.23) * pow(1 - n.z, 3.0);
    return half4(half3(color), 1) * src.a;
}
