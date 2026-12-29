#include <metal_stdlib>
using namespace metal;

struct OceanFrame {
    float4 optics;    // width, height, horizon and board waterline in points
    float4 movement;  // metres travelled, camera X, focal length, seconds
    float4 viewport;  // shore index, transition, wave strength, lightning
    float4 fork;      // entrance, exit, safe X, shortcut X
    float4 wake;      // first current, start X, end X, half-width
    float4 landscape; // current and next waterlines, current and next sunlight X
    float4 lanes;     // safe and gold radii, current and next camera anchors
    float4 encounter; // crossing, tail X, swimming direction, board radius
    float4 atmosphere; // night, event strength, event kind, reserved
};

struct Ray {
    float4 position [[position]];
    float2 uv;
};

vertex Ray tidalTriangle(uint id [[vertex_id]]) {
    float2 uv = float2(id == 1 ? 2.0 : 0.0, id == 2 ? 2.0 : 0.0);
    return {float4(uv * float2(2,-2) + float2(-1,1), 0, 1), uv};
}

constexpr sampler photo(coord::normalized, address::clamp_to_edge, filter::linear, mip_filter::linear);

// Horizontal position and distance measured on the ocean plane. A crest at
// fixed world Z gets closer, wider and lower on screen as the board passes.
struct Sea {
    float2 position;
    float2 slope;
    float fade;
    float depth;
};

static Sea surface(float2 p, constant OceanFrame &f) {
    float height = f.optics.w - f.optics.z;
    float d = min(400.0,9.6 * height / max(p.y - f.optics.z, 0.01));
    float2 xz = float2((p.x - 0.5*f.optics.x) * d/f.movement.z + f.movement.y,
                       d - 9.6 + f.movement.x);
    float t = f.movement.w;
    // Deep-water dispersion, with a shorter cross swell to break up the long crests.
    float4 kx = float4(0.51, -1.63, 2.4, -4.12);
    float4 kz = float4(1.17, 1.8, 3.22, 6.56);
    float4 phase = xz.x*kx + xz.y*kz - t*float4(3.54,4.88,6.28,8.72);
    float4 amp = float4(0.072,0.035,0.019,0.008);
    float4 slope = cos(phase) * amp;
    float2 grad = float2(dot(slope,kx), dot(slope,kz));
    float swell = dot(sin(phase),amp);
    float strength = f.viewport.z;
    float fade = smoothstep(0.045,0.31,(p.y-f.optics.z)/height);
    // First-order intersection of the view ray with the displaced surface.
    xz.y -= strength * swell * min(8.0, d * f.movement.z / (9.6*height));
    return {xz, grad*strength, fade, d};
}

static float2 fold(float2 p) {
    return 1.0 - abs(fract(p * 0.5)*2.0 - 1.0);
}

// Reuse fine wave detail from the water portion of a coast texture. Removing
// the low frequencies keeps the sun and the shore lighting out of the tiling.
static float ripple(texture2d<float> coast, float2 coord, float lod) {
    float2 uv = fold(coord) * float2(0.88,0.29) + float2(0.06,0.70);
    float3 small = coast.sample(photo,uv,level(lod)).rgb;
    float3 broad = coast.sample(photo,uv,level(lod + 3.65)).rgb;
    return dot(small-broad,float3(0.23,0.53,0.24));
}

// A repeatable sky. Camera turns offset the whole star field a little,
// while travelling forward has no effect on the apparent size of the moon.
static float skyHash(float2 p) {
    float3 v = fract(p.xyx * float3(0.1031,0.1030,0.0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y)*v.z);
}

static float maria(float2 p) {
    float2 cell = floor(p);
    float2 t = smoothstep(0.0,1.0,fract(p));
    return mix(mix(skyHash(cell),skyHash(cell + float2(1,0)),t.x),
               mix(skyHash(cell + float2(0,1)),skyHash(cell + 1.0),t.x),t.y);
}

static float moonX(constant OceanFrame &f) {
    return (0.615 - 0.003*f.movement.y)*f.optics.x;
}

static float3 nightSky(float3 sky, float2 p, constant OceanFrame &f, int zone) {
    float altitude = saturate(1.0-p.y/f.optics.z);
    float luma = dot(sky,float3(0.24,0.65,0.11));
    float3 color = sky*float3(0.14,0.24,0.39);
    color += luma*mix(float3(0.06,0.21,0.27),float3(0.065,0.016,0.14),altitude);
    color += float3(0.008,0.022,0.075);
    // Preserve molten rock, auroras and the original detail of lit caverns.
    if (zone == 2 || zone/3 == 7 || zone == 28)
        color += float3(0.81,0.23,0.035)*smoothstep(0.20,0.69,sky.r-sky.g);
    if (zone == 5 || zone == 26) color += sky*0.36;
    if (zone == 4 || zone/3 == 6) return color + sky*0.19;

    float2 point = float2(p.x-moonX(f),p.y-f.optics.z*0.405)/f.optics.y;
    float d = length(point);
    float visibility = smoothstep(0.10,0.49,luma + 0.13*(sky.b-sky.r));
    float2 field = point * 23.0;
    float2 cell = floor(field);
    float r = skyHash(cell);
    float2 star = fract(field)-0.12-0.76*float2(skyHash(cell+57.5),skyHash(cell-42.1));
    float starLight = 1.0-smoothstep(0.008,0.023+0.046*r,length(star));
    float twinkle = f.viewport.z > 0.5 ? 0.84 + 0.16*sin(f.movement.w*1.6+r*66.0) : 1.0;
    color += float3(0.72,0.90,1.0)*starLight*twinkle*r*r*smoothstep(0.22,0.82,altitude)*visibility;
    // Existing eclipses and moons in the source panoramas shine through.
    if (zone == 8 || zone == 14 || zone == 26) return color + sky*0.22;
    color += float3(0.32,0.56,0.77)*exp(-d*12.0)*(0.26+0.74*visibility);
    float radius = 0.048;
    if (d < radius + 0.004) {
        float2 uv = point/radius;
        float ridges = 0.64*maria(uv*3.7) + 0.24*maria(uv*8.0)+0.12*maria(uv*23.0);
        float lunar = 1.0 - 0.25*smoothstep(0.35,0.73,ridges) + 0.08*uv.x;
        float edge = 1.0-smoothstep(radius-0.0015,radius+0.0015,d);
        color = mix(color,float3(0.94,1.02,1.07)*lunar,edge*visibility);
    }
    return color;
}

static float3 bay(texture2d<float> coast, float2 p, constant OceanFrame &f, Sea sea, int zone) {
    float2 size = f.optics.xy;
    float horizon = f.optics.z;
    bool current = zone == int(f.viewport.x);
    float waterline = current ? f.landscape.x : f.landscape.y;
    float travel = clamp((f.movement.x - float(zone % 3)*500.0)/500.0, 0.0, 1.0);
    // Perspective approach to the distant skyline. Near islands are projected
    // individually in the same world as the surfer and the reefs.
    float magnify = 1.0/(1.0 - travel*0.315);
    float width = max(size.x,size.y*1.66) * 1.055 * magnify;
    float anchor = current ? f.lanes.z : f.lanes.w;
    float x = (p.x - (size.x-width)*anchor + f.movement.y*size.x*0.003) / width;
    float skyHeight = max(horizon+1.0,size.y * waterline * 0.93 * magnify);
    float y = p.y - horizon;
    if (y <= 0) {
        float3 sky = coast.sample(photo,float2(x, waterline*(1.0+y/skyHeight)),level(0.0)).rgb;
        if (zone == 5 && f.viewport.z > 0.5) {
            // Slow variations in the luminosity of the green auroral curtains.
            float glow = smoothstep(0.04,0.34,sky.g-sky.r) * saturate(-y/skyHeight*2.0);
            sky *= 1.0 + 0.29 * glow * sin(21.0*x + 0.9*f.movement.w + 3.0*sin(x*5.3));
        }
        return f.atmosphere.x > 0.5 ? nightSky(sky,p,f,zone) : sky;
    }

    float v = y / (size.y - horizon);
    float2 original = float2(x,waterline+(1.0-waterline)*v);
    float2 at = sea.position;
    float t = f.movement.w;
    float lod = clamp(log2(sea.depth*0.082),0.0,4.0);
    float chop = ripple(coast, float2(at.x + 0.17*at.y, at.y - at.x*0.03 - t*0.82)
                              * float2(0.023,0.077),lod);
    float detail = ripple(coast, float2(at.x - 0.27*at.y + 12.2, at.y + 0.09*at.x + t*0.57)
                                * float2(0.048,0.133),lod+0.28);
    // The long cross-swell remains legible in the dark water under the volcano.
    float wave = chop*0.91 + detail*0.44 + sea.slope.y*0.23;
    float2 slope = sea.slope + float2(detail*0.43, wave*0.65);
    // Broad reflection field follows the sun. All fine structure, including its
    // bright highlights, comes from the surface passing underneath the camera.
    float2 reflected = original + slope * float2(0.20,0.40) * sea.fade;
    reflected.y = clamp(reflected.y,waterline + 0.006 * sea.fade,0.995);
    float3 light = coast.sample(photo,reflected,level(4.35*sea.fade)).rgb;
    bool ember = zone == 2 || zone / 3 == 7 || zone == 28;
    bool gold = zone == 0 || zone == 3 || zone / 3 == 3 || zone == 29;
    float3 tint = ember ? float3(1.1,0.86,0.69) : float3(0.78,1.04,1.15);
    if (zone / 3 == 6) tint = float3(1.07,0.80,1.29);
    if (zone / 3 == 2) tint = float3(0.61,1.23,0.90);
    float sun = current ? f.landscape.z : f.landscape.w;
    float path = exp(-abs(x + slope.x*0.29 - sun)*18.0);
    float sparkle = smoothstep(0.055,0.225,wave - slope.y*0.09);
    float3 specular = ember ? float3(1.0,0.40,0.12) :
                       (gold ? float3(1.0,0.84,0.61) : float3(0.88,0.95,1.0));
    float3 color = light * (1.0 + sea.fade * sea.slope.y * 0.69);
    color += sea.fade * (tint * wave * 0.89 + specular * path * sparkle * 0.92);
    color += float3(0.51,0.74,0.73) * smoothstep(0.24,0.37,wave + 0.4*sea.slope.y) * sea.fade;
    bool night = f.atmosphere.x > 0.5;
    if (night) {
        float moon = (p.x-moonX(f))/size.y + slope.x*(0.17+0.26*v);
        float reflection = exp(-abs(moon)/(0.023+0.088*v));
        float foam = smoothstep(0.095,0.33,wave+0.22*slope.y);
        float bloom = 0.52 + 0.48*sin(at.y*0.62+at.x*1.23-t*0.91);
        color = float3(0.004,0.028,0.078) + light*float3(0.088,0.215,0.35);
        color += sea.fade*(wave*float3(0.27,0.62,0.91) + foam*float3(0.01,0.61,0.67)*(0.28+bloom));
        color += float3(0.56,0.86,1.0)*reflection*(0.11+sparkle*0.88);
    }
    if (f.atmosphere.y > 0.0) {
        // Color the same moving wave crests as the breaking wall, ice or lava.
        int eventKind = int(f.atmosphere.z);
        float e = f.atmosphere.y;
        float sides = smoothstep(0.11,0.46,abs(p.x/size.x-0.5));
        if (eventKind == 2 || eventKind == 3) {
            float3 spray = eventKind == 2 ? float3(0.03,0.68,0.76) : float3(0.55,0.83,1.0);
            color = mix(color,spray*(0.48+wave+sparkle),e*sides*0.51);
        } else if (eventKind == 4) {
            float glint = exp(-abs(p.x/size.x - 0.28 + slope.x*0.19)*9.0);
            color += float3(1.0,0.28,0.045)*e*glint*(0.25+sparkle*0.74);
        } else if (eventKind == 1) {
            color *= 1.0 - e*0.24*sides;
        }
    }

    // Light scatters along the crests of the animal's wake. Its cross section
    // travels over the same world-space path as Wake.x(at:) in the simulation.
    if (f.wake.w > 0.0) {
        float z = at.y - f.wake.x;
        float body = smoothstep(-14.0,-10.0,z) * (1.0-smoothstep(64.0,68.0,z));
        float center = mix(f.wake.y,f.wake.z,smoothstep(0.0,55.0,z));
        float distance = abs(at.x-center + 0.33*wave + 0.16*sin(z*1.3-t*2.9) + 0.1*sin(z*3.1+t*1.5));
        // Pin the animal-facing edge to the last safe line through the
        // crossing. The wake opens back up behind the tail.
        float tail = (at.x-f.encounter.y)*f.encounter.z + f.encounter.w;
        float edge = max(distance-f.wake.w, tail - max(0.0,at.y-f.encounter.x)*0.56);
        float lane = (1.0-smoothstep(-0.18,0.4,edge))*body;
        float crest = 0.5 + 0.5*sin(z*2.6-t*5.5-1.8*distance+4*chop);
        float foam = smoothstep(0.24,0.83,crest+wave*2.3) * exp(-abs(edge+0.17)*3.8);
        float3 blue = float3(0.01,0.44,0.75) + wave * float3(0.78,1.14,1.26);
        color = mix(color, blue, 0.57*lane);
        color += float3(0.04,0.22,0.33)*lane*(0.28+crest*0.58);
        float froth = smoothstep(0.8,1.4,crest+2.7*detail+wave*1.4);
        color += float3(0.76,0.93,1.0)*lane*froth*0.74;
        color += float3(0.81,0.94,1.0)*foam*body;
        if (night) {
            float halo = exp(-abs(edge)*1.82)*body;
            color += float3(0.02,0.66,0.52)*(0.66*halo+lane*(0.46+crest*0.29));
        }
    }
    if (f.fork.y > 0.0) {
        float z = at.y;
        float band = smoothstep(f.fork.x-1.0,f.fork.x+5.0,z)*(1.0-smoothstep(f.fork.y,f.fork.y+2.0,z));
        float2 edge = abs(at.x + wave*0.45-f.fork.zw) - f.lanes.xy;
        float2 lane = (1.0-smoothstep(-0.57,0.10,edge))*band;
        float2 line = exp(-abs(edge+0.18)*5.0)*band;
        float glow = 0.14 + sparkle*0.62 + 0.048*sin(z*1.8-t*5.8);
        color += float3(0.05,0.84,0.82)*(lane.x*glow + line.x*0.64);
        color += float3(1.0,0.53,0.04)*(lane.y*glow + line.y*0.83);
    }
    return saturate(color);
}

fragment float4 tidalWater(Ray ray [[stage_in]], constant OceanFrame &f [[buffer(0)]],
                           texture2d<float> current [[texture(0)]], texture2d<float> next [[texture(1)]]) {
    float2 p = ray.uv * f.optics.xy;
    Sea sea = {};
    if (p.y > f.optics.z) sea = surface(p,f);
    int zone = int(f.viewport.x);
    float3 color = bay(current,p,f,sea,zone);
    if (zone % 3 < 2 && f.viewport.y > 0) {
        color = mix(color,bay(next,p,f,sea,zone+1),f.viewport.y);
    }
    return float4(mix(color,float3(0.72,0.86,1),f.viewport.w),1);
}
