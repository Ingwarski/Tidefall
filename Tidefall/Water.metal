#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// A projected patch of ocean. Evaluate short and long gravity waves in world space,
// using the gradient for sun glitter and the displacement for reflected light.
[[ stitchable ]] half4 tidalWater(float2 p, SwiftUI::Layer coast, float2 size, float horizon,
                                 float time, float travel, float lateral, float speed, float altitude) {
    float v = (p.y - horizon) / (size.y - horizon);
    if (v < 0.012) return coast.sample(p);
    float depth = 7.15 / max(v, 0.03);
    float2 xz = float2((p.x - size.x*0.5) / min(size.y*0.99,size.x*0.56) * depth
                       + lateral*0.73, depth + travel);
    float4 kx = float4(0.46, -1.3, 2.45, -3.7);
    float4 kz = float4(1.1, 1.62, 3.15, 6.46);
    float4 phi = xz.x*kx + xz.y*kz - time * float4(3.5, 4.5, 6.2, 8.4);
    float4 amp = float4(0.072, 0.036, 0.021, 0.012);
    float4 slope = cos(phi)*amp;
    float2 grad = float2(dot(kx,slope),dot(kz,slope));
    float height = dot(amp,sin(phi));
    float mask = smoothstep(0.035, 0.35, v);
    float2 d = mask * min(size.y,900.0) * float2(grad.x*0.028, height*0.054 + grad.y*0.012);
    float2 uv = clamp(p + d, float2(0.7),size-0.7);
    half4 base = coast.sample(uv);
    float3 norm = normalize(float3(-grad.x,1.0,-grad.y));
    float3 eye = normalize(float3(-xz.x+lateral*0.73,3.9+altitude*0.45,-depth));
    float shine = pow(saturate(dot(reflect(-eye,norm),normalize(float3(0.28,0.33,1.0)))),92.0);
    float3 color = float3(base.rgb)*(1.0+mask*grad.y*0.46);
    color += float3(0.96,0.87,0.72)*shine*mask*0.46;
    color += float3(0.09,0.19,0.20)*smoothstep(0.17,0.24,grad.y)*mask*speed/38.0;
    return half4(half3(color), 1.0h);
}
