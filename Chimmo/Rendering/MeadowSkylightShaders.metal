#include <metal_stdlib>
using namespace metal;

// MARK: - Shared Uniform Buffer Contract (16-byte aligned, matched verbatim with MeadowMetalRenderer.swift)

struct MeadowUniforms {
    float2 resolution;
    float time;
    float ebbProgress;

    float isNight;
    float isOledAmber;
    float isPlaying;
    float audioEnergy;

    float compactDetail;
    float starOpacity;
    float isCrescentMoon;
    float fireflyIntensity;

    // Smooth crossfaded weather weights (summing to 1.0):
    // weatherA: x=rainBrown, y=streamWater, z=breezePink, w=distantThunder
    // weatherB: x=kilnOvertone(sea), y=mistWhite, z,w reserved
    float4 weatherA;
    float4 weatherB;

    // Palette sRGB colors from MeadowSkylightScene.atmosphere(...)
    float4 skyZenith;
    float4 skyMid;
    float4 skyHorizon;
    float4 celestialCore;
    float4 celestialHalo;
    float4 cloudBody;
    float4 cloudRim;
    float4 farMountain;
    float4 valleyMist;
    float4 distantBay;
    float4 midHill;
    float4 midHillRim;
    float4 foreMeadow;
    float4 foreGrass;

    float2 celestialUV;
    float fullBleedSquare;
    float _pad0;
};

struct MeadowVertexOut {
    float4 position [[position]];
    float2 uv;
};

// MARK: - Full-Screen Triangle Vertex Shader (Zero Vertex Buffer Overhead)

vertex MeadowVertexOut meadowSkylightVertex(uint vid [[vertex_id]]) {
    float2 pos[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0)
    };
    float2 p = pos[vid];
    MeadowVertexOut out;
    out.position = float4(p, 0.0, 1.0);
    // Top-left (0, 0) to bottom-right (1, 1) matching SwiftUI & CoreGraphics
    out.uv = float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5);
    return out;
}

// MARK: - Linear / sRGB Color Space & Filmic Highlight Rolloff

static inline float3 srgbToLinear(float3 c) {
    float3 lo = c / 12.92;
    float3 hi = pow(max((c + 0.055) / 1.055, float3(0.0)), float3(2.4));
    return select(hi, lo, c <= float3(0.04045));
}

static inline float3 linearToSrgb(float3 c) {
    c = max(c, float3(0.0));
    float3 lo = c * 12.92;
    float3 hi = 1.055 * pow(c, float3(1.0 / 2.4)) - 0.055;
    return clamp(select(hi, lo, c <= float3(0.0031308)), 0.0, 1.0);
}

// Pastel-preserving AgX-inspired neutral shoulder (preserves Mint-Celadon freshness while rolling HDR highlights cleanly into pearlescent glow)
static inline float3 filmicToneMap(float3 hdr) {
    hdr = max(hdr, float3(0.0));
    float peak = max(hdr.r, max(hdr.g, hdr.b));
    if (peak <= 0.0001) return float3(0.0);

    const float startCompression = 0.68;
    const float desaturation = 0.16;

    if (peak < startCompression) {
        return hdr;
    }

    float d = 1.0 - startCompression;
    float newPeak = 1.0 - (d * d) / (peak + d - startCompression);
    float3 mapped = hdr * (newPeak / peak);

    float g = 1.0 - 1.0 / (desaturation * (peak - newPeak) + 1.0);
    return mix(mapped, float3(newPeak), g);
}

// Sub-LSB triangular Interleaved Gradient Noise dithering (0.45 / 255.0 ONLY -> zero banding, zero visible grain)
static inline float triangularIGN(float2 fragCoord) {
    float n1 = fract(52.9829189 * fract(dot(fragCoord, float2(0.06711056, 0.00583715))));
    float n2 = fract(52.9829189 * fract(dot(fragCoord + float2(13.0, 29.0), float2(0.06711056, 0.00583715))));
    return (n1 - n2) * (0.45 / 255.0);
}

// MARK: - Smooth C2 Quintic Gradient Noise & fBM (Zero Grid Artifacts)

static inline float hash12(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

static inline float2 hash22(float2 p) {
    float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// 16-direction unit-circle LUT eliminates 8 SFU cos/sin calls per gradNoise2D while keeping smooth C2 Perlin gradients
constant float2 kGrad16[16] = {
    float2( 1.0000000,  0.0000000), float2( 0.9238795,  0.3826834),
    float2( 0.7071068,  0.7071068), float2( 0.3826834,  0.9238795),
    float2( 0.0000000,  1.0000000), float2(-0.3826834,  0.9238795),
    float2(-0.7071068,  0.7071068), float2(-0.9238795,  0.3826834),
    float2(-1.0000000,  0.0000000), float2(-0.9238795, -0.3826834),
    float2(-0.7071068, -0.7071068), float2(-0.3826834, -0.9238795),
    float2( 0.0000000, -1.0000000), float2( 0.3826834, -0.9238795),
    float2( 0.7071068, -0.7071068), float2( 0.9238795, -0.3826834)
};

static inline float2 grad2(float2 ip) {
    int idx = int(hash12(ip) * 16.0) & 15;
    return kGrad16[idx];
}

static inline float gradNoise2D(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    float a = dot(grad2(i + float2(0.0, 0.0)), f - float2(0.0, 0.0));
    float b = dot(grad2(i + float2(1.0, 0.0)), f - float2(1.0, 0.0));
    float c = dot(grad2(i + float2(0.0, 1.0)), f - float2(0.0, 1.0));
    float d = dot(grad2(i + float2(1.0, 1.0)), f - float2(1.0, 1.0));

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

static inline float fbm2(float2 p) {
    const float2x2 rot = float2x2(0.80, -0.60, 0.60, 0.80);
    float sum = 0.65 * gradNoise2D(p);
    p = rot * p * 2.03 + float2(17.1, 31.7);
    sum += 0.325 * gradNoise2D(p);
    return sum;
}

static inline float fbm3(float2 p) {
    const float2x2 rot = float2x2(0.80, -0.60, 0.60, 0.80);
    float sum = 0.0;
    float amp = 0.56;
    for (int i = 0; i < 3; ++i) {
        sum += amp * gradNoise2D(p);
        p = rot * p * 2.03 + float2(17.1, 31.7);
        amp *= 0.50;
    }
    return sum;
}

static inline float fbm4(float2 p) {
    const float2x2 rot = float2x2(0.80, -0.60, 0.60, 0.80);
    float sum = 0.0;
    float amp = 0.52;
    for (int i = 0; i < 4; ++i) {
        sum += amp * gradNoise2D(p);
        p = rot * p * 2.03 + float2(17.1, 31.7);
        amp *= 0.50;
    }
    return sum;
}

// MARK: - Ridge geometry

static inline float meadowSquare(float x) {
    return x * x;
}

// Ridge contours use broken straight runs. Their facets follow folds down from
// the crest, unlike the softly rolling pastures on the near side of the bay.
static inline float ridgeLine(float x) {
    float i = floor(x);
    return mix(hash12(float2(i, 23.6)), hash12(float2(i + 1.0, 23.6)), fract(x)) - 0.5;
}

static inline float alpineSpur(float x, float center, float summit, float left, float right) {
    float dx = x - center;
    return summit + max(-dx * left, dx * right);
}

static inline float alpineMassif(float x) {
    float height = min(alpineSpur(x, .731, .291, .684, 1.214),
                       alpineSpur(x, .623, .347, 1.24, .58));
    height = min(height, alpineSpur(x, .886, .363, .98, .54));
    height = min(height, alpineSpur(x, .406, .374, .76, .53));
    height = min(height, alpineSpur(x, .344, .368, .51, 1.10));
    height = min(height, alpineSpur(x, -.012, .361, .65, .58));
    return min(.466, height);
}

static inline float ridgeBreaks(float x) {
    return .029 * ridgeLine(x * 28.4) + .013 * ridgeLine(x * 69.1 + 14.)
         + .0058 * ridgeLine(x * 146. + 1.7);
}

static inline float farMountainV(float x) {
    return alpineMassif(x) + ridgeBreaks(x);
}

static inline float midHillV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.648 - 0.070 * sin(x * 3.14159265 * 0.92 - 0.25) + 0.022 * sin(x * 3.14159265 * 2.1 + 0.4);
    float detail = (gradNoise2D(float2(x * 4.2 + 2.8, 1.7)) - 0.5) * 0.013;
    return base + detail;
}

static inline float foothillTreeCanopy(float x) {
    float id = floor(x * 188.);
    float2 seed = hash22(float2(id, 16.3));
    float tip = abs(fract(x * 188.) - .25 - .5*seed.x);
    float fir = max(0., 1. - tip * 1.95);
    return fir * (.003 + seed.y * .011) * (.66 + .34*sin(x*51.));
}

static inline float foreMeadowV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = .759 + .061*cos(x*3.87+.58) - .014*exp(-meadowSquare((x-.571)/.183));
    float detail = (gradNoise2D(float2(x * 3.0 + 0.9, 4.1)) - 0.5) * 0.007;
    return base + detail;
}

static inline float windDepression(float u, float t, float isPlaying, float wBreeze, float wThunder) {
    float cu = clamp(u, 0.0, 1.0);
    float staticLean = mix(0.30, 0.56, wBreeze);
    float staticVal = staticLean + 0.12 * sin(cu * 3.8 + 0.6);

    float gustSpeed = mix(0.95, 1.75, wBreeze) + wThunder * 0.35;
    float ampBoost = clamp(0.72 + wBreeze * 0.28 + wThunder * 0.16, 0.0, 1.0);
    float p1 = 0.5 + 0.5 * sin(cu * 4.4 - t * gustSpeed);
    float p2 = 0.5 + 0.5 * sin(cu * 7.6 - t * (gustSpeed * 1.32) + 1.1);
    float animVal = (p1 * 0.68 + p2 * 0.32) * ampBoost + (1.0 - ampBoost) * 0.30;

    return clamp(mix(staticVal, animVal, isPlaying), 0.08, 1.0);
}

// MARK: - Wind-borne banks of cumulus
// The banks share a drift with their internal curls, avoiding a texture sliding
// over a stationary silhouette. Small waves grow along the upper sun-facing edge.
struct CloudSample {
    float density;
    float thickness;
    float crown;
};

static inline float cloudLobe(float2 q, float2 center, float2 radii) {
    float2 d = (q - center) / radii;
    return (1.-dot(d,d)) * radii.y * .5;
}

static inline CloudSample sampleCloudField(
    float2 uv, float aspect, float t, float progress, float2 celUV,
    float wRain, float wBreeze, float wThunder, float wMist, float isOled, bool fine
) {
    float gate = mix(1., smoothstep(.115,.28,uv.y),isOled);
    CloudSample empty = {0.,0.,0.};
    if (gate < .001 || uv.y>.47) return empty;
    float rain = saturate(wRain+wThunder);
    float speed = .0065 + wBreeze*.010 + wThunder*.007;
    float drift = t * speed + progress*.12;
    float2 q = float2(uv.x * aspect-drift,uv.y);
    float2 distortion = float2(gradNoise2D(q * 4.1 + float2(3.2,1.7)),
                               gradNoise2D(q * 5.8 + float2(1.7,8.3))) - .5;
    float2 warped = q + distortion * float2(.083,.035);
    float period = max(1.48,aspect*1.2);
    float2 left = float2((fract((warped.x-.036*aspect)/period+.5)-.5)*period,warped.y);
    float2 right = float2((fract((warped.x-.865*aspect)/period+.5)-.5)*period,warped.y);
    float base = cloudLobe(right,float2(.0,.259),float2(.404,.052));
    base = max(base,cloudLobe(right,float2(-.135,.187),float2(.081,.068)));
    base = max(base,cloudLobe(right,float2(-.036,.174),float2(.108,.107)));
    base = max(base,cloudLobe(right,float2(.058,.184),float2(.124,.097)));
    base = max(base,cloudLobe(right,float2(-.224,.232),float2(.067,.047)));
    base = max(base,cloudLobe(right,float2(-.145,.234),float2(.129,.064)));
    base = max(base,cloudLobe(right,float2(.154,.240),float2(.102,.065)));
    base = max(base,cloudLobe(left,float2(.00,.194),float2(.126,.078)));
    base = max(base,cloudLobe(left,float2(.134,.226),float2(.079,.055)));
    base = max(base,cloudLobe(left,float2(.066,.268),float2(.260,.043)));
    float sun = length((uv-celUV)*float2(aspect,1.));
    base -= (.097 - .076*rain) * (1.-smoothstep(.050,.212,sun));
    float cover = .332 - q.y + .078*distortion.y;
    base = mix(base,max(base, cover * .23),rain*.97);
    float cirrus = 0.;
    if (fine && uv.y < .37 && base < .026 && isOled < .95) {
        float2 air = float2(1.57*q.x+q.y, 14.*q.y-3.75*q.x+distortion.y*.7);
        float high = fbm2(air*float2(1.28,1.4));
        float plume = gradNoise2D(air*float2(2.7,4.7));
        float highMask = smoothstep(.0,.10,q.y) * (1.-smoothstep(.16,.33,q.y));
        cirrus = smoothstep(.52,.76,high+.075*plume) * (.36+.64*plume)
               * highMask * (.50+wBreeze*.26) * smoothstep(.070,.15,sun);
    }
    if (base < -.052) {
        CloudSample haze = {cirrus*gate,.06,.89};
        return haze;
    }
    float2 furrow = warped*float2(12.,16.) + float2(2.36,.87);
    float pillow = gradNoise2D(furrow);
    float ruffle = gradNoise2D(furrow*float2(2.38,2.7)+float2(.7,pillow));
    float grain = gradNoise2D(furrow*float2(6.53,6.9)+ruffle*.74);
    float fringes = .047*(pillow-.5) + .020*(ruffle-.5) + .009*(grain-.5);
    float d = base + fringes;
    float edge = .0020+.004*wMist+.0026*rain;
    float alpha = smoothstep(-edge,edge,d);
    float cotton = gradNoise2D(warped * float2(6.3,8.4) + distortion * .62);
    float lift = saturate(.78+(.192-q.y)*3.9+(cotton-.5)*.91+(pillow-.5)*.46
                        +(ruffle-.5)*.30+(grain-.5)*.14);
    float shape = smoothstep(-.003,.051,d+.009*(ruffle-.50));
    CloudSample out = {mix(cirrus,1.,alpha)*gate, shape, mix(.88,lift,alpha)};
    return out;
}

// Soft union of two signed distances.

static inline float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

// MARK: - Aeolian strings

// In plan the two soundboards turn towards one another. Their backs face
// the prevailing wind. Distances here use one common unit for the whole
// installation, regardless of the camera or the aspect of the print.
namespace aeolian {
struct Light {
    float px, time, energy, night, wet, sun;
};
constant float3 gold=float3(1.07,.495,.119);
constant float3 straw=float3(1.57,1.11,.518);
constant float3 pearl=float3(1.42,1.45,1.19);
constant float3 slate=float3(.014,.046,.055);
constant float3 coal=float3(.017,.009,.008);

static inline float line(float d,float width) {
    return exp2(-meadowSquare(d/width));
}
static inline float cover(float d,float px) {
    return 1.-smoothstep(-.614*px,.627*px,d);
}
// A rolled band has a broad satin face, a narrow bevel, and a darker
// return on the inside. The high and low lobes reflect the sky and the
// meadow separately. The reflected horizon follows the changing tangent.
static inline float3 ribbon(float3 scene,float dist,float width,float slope,
                            float along,bool brass,Light a) {
    float d=abs(dist)-width;
    if(d>a.px*1.6) return scene;
    float z=clamp(dist/width,-1.,1.);
    float sway=sin(along*6.6+1.57*slope);
    float vertical=.24+.416*sin(along*4.03+.737*slope);
    float turn=saturate(.44+.53*sway+.19*slope);
    // The burnished face curves out of plane. Grazing rays see cold sky
    // and direct sunlight. Along the heel the return shows reflected turf.
    float roll=clamp(.683*z+.197*z*z*z+vertical*.287,-.996,.996);
    float angle=.67*sin(3.91*along+1.17*slope)+.93*slope;
    float2 ray=float2(sin(angle),cos(angle))*(2.*roll*sqrt(1.-roll*roll));
    float horizon=ray.y+.136*sway;
    float daylight=1.-.67*a.night-.193*a.wet;
    float3 turf=mix(float3(.094,.113,.034),float3(.012,.063,.061),a.night);
    float3 sky=mix(float3(.627,.855,.963),float3(.096,.264,.429),a.night);
    float3 env=mix(turf,sky,smoothstep(-.11,.821,horizon));
    env+=float3(.947,.712,.459)*line(horizon-.143,.163)*(.264+.492*turn)*daylight;
    float spec=line(ray.x-a.sun*1.4,.393)*line(ray.y-.65,.21);
    float3 alloy=brass ? float3(.858,.431,.102) : float3(.031,.175,.16);
    float3 pale=brass ? straw : float3(.623,.819,.72);
    float3 dark=brass ? float3(.063,.029,.012) : slate*.191;
    float3 sheen=alloy*(.071+.147*turn+.789*env)+dark*.318;
    // The slim chamfers catch a thread of white on top and a dark
    // patinated fold underneath. A narrow groove holds the brass inlay.
    float cold=line(z+.487-.226*sway,.149);
    float edge=line(z-.738,.096);
    float fold=smoothstep(-.89,-.43,z);
    sheen*=.541+.459*fold;
    sheen+=pale*(.071+.406*turn)*edge;
    sheen+=pale*(.012+.089*turn)*cold;
    sheen+=pearl*daylight*(.618*spec+.261*spec*line(horizon-.64,.073));
    sheen+=straw*line(z+.759,.098)*(.076+.259*turn);
    sheen+=pale*.071*line(z-.042-.321*sway,.117);
    return mix(scene,sheen,cover(d,a.px));
}

static inline float crown(float u,bool brass) {
    float amp=brass ? .117 : .081;
    return .931-.242*u+amp*sin(5.963*u+.259);
}
static inline float bridge(float u) {
    return .086+u*(.141+u*(.143+.313*u));
}

// Single-valued curves give the same anchor to each stretched wire and
// its registration mark. Only the closest wire needs to be shaded.
static inline float3 pavilion(float3 scene,float2 point,bool brass,Light a) {
    if(abs(point.x)>.762 || point.y<-.341 || point.y>1.226) return scene;
    float signX=brass ? 1. : -1.;
    float height=brass ? 1.032 : .864;
    float2 p=point*float2(signX,1./height);
    float px=a.px;
    float x=p.x,y=p.y;
    float3 dark=brass ? coal : slate*.41;
    float3 light=brass ? straw : float3(.58,.932,.791);
    float2 foot=p-float2(-.244,.026);
    float ground=length(foot*float2(.395,2.86));
    if(y<.23) {
        float cast=x+.198+y*a.sun*.82;
        float shadow=line(cast,.352)*line(y+.021,.123);
        float joint=exp2(-meadowSquare(ground/.127));
        scene*=1.-.647*shadow;
        scene*=1.-.804*joint;
        scene+=light*line(x+.114,.29)*line(y,.101)*(.026+.074*a.night)*a.energy;
    }
    if(x<-.56 || x>.551 || y<-.079 || y>1.111) return scene;
    float u=saturate((x+.318)/.742);
    float top=crown(u,brass);
    float bottom=bridge(u);
    float tension=saturate((y-bottom)/max(.031,top-bottom));
    float tuck=4.*tension*(1.-tension);
    float energy=a.energy;
    float power=.18+energy*.82;
    float sweep=sin(a.time*.823+1.31*signX);
    float3 filament=brass ? float3(1.51,.8,.238) : float3(.467,.937,.823);
    float window=cover(abs(x-.034)-.348,px)*cover(max(y-top,bottom-y),px);
    if(window>.0) {
        float key=(x+.267)/.055;
        float number=clamp(round(key),0.,11.);
        float sounding=line(number-5.5-5.*sweep,1.41);
        float voice=sounding*power;
        float tremor=sin(a.time*15.81+number*1.547+signX);
        float wire=(key-number)*.055-.0058*voice*tremor*tuck;
        float distance=abs(wire);
        float quiet=1.-smoothstep(.49,.74,sounding);
        float weight=brass ? .00275 : .00327;
        float amplitude=(.68+.146*sin(number*2.08))*(.847+.311*voice);
        float aa=max(.0034,px);
        float width=weight+.0013*voice;
        float glow=.011+.118*voice;
        float3 tint=mix(filament,pearl,.497*quiet+.271*tuck);
        float shadow=cover(distance-width-.46*aa,aa);
        scene=mix(scene,dark,.762*shadow*window);
        scene=mix(scene,tint,cover(distance-width,aa)*amplitude*window);
        float arc=.45+.311*sin(2.42*u+a.time*.968);
        float strike=line(tension-arc,.043)*voice;
        scene+=filament*(glow+1.541*strike)*line(wire,.023)*window;
        float pointLight=line(tension-arc,.014)*line(wire,.009)*sounding;
        scene+=pearl*pointLight*(.23+energy)*window;
        scene+=light*.078*strike*window;
    }
    // The side spar bends into the wind and widens towards its foot.
    float columnU=saturate((y-.076)/.883);
    float bend=4.*columnU*(1.-columnU);
    float spindle=-.318-.093*bend-.039*sin(6.283*columnU);
    float column=x-spindle;
    float gauge=.026+.016*(1.-columnU)+.016*line(columnU-.02,.163);
    if(y<.966 && y>.041) {
        float coupled=column-.092*bend;
        scene=mix(scene,dark,cover(abs(coupled)-.006,px)*.78);
        scene+=straw*(.127+.241*power)*line(coupled-.003,.004);
        scene=ribbon(scene,-column,gauge,1.48*columnU-.74,columnU,brass,a);
        float seam=column+gauge*.54;
        scene+=gold*.079*line(seam,.003);
    }
    float along=x-clamp(x,-.318,.424);
    float slope=(brass ? .941 : .651)*cos(5.963*u+.259)-.326;
    float rise=.19+u*(.386+1.265*u);
    float neck=(y-top)*rsqrt(1.+slope*slope);
    float bowl=(y-bottom)*rsqrt(1.+rise*rise);
    float waist=.023+.028*(1.-u)+.02*line(u-.074,.201);
    if(x<-.318 || x>.424) {
        bowl=copysign(length(float2(along,y-bottom)),bowl);
        neck=copysign(length(float2(along,y-top)),neck);
    }
    scene=ribbon(scene,bowl,waist,atan(rise),u+.41,brass,a);
    scene=ribbon(scene,neck,.026+.008*(1.-u),atan(slope),u-.091,brass,a);
    if(x>-.296 && x<.331 && abs(neck)<.037) {
        float tick=line(abs(fract((x+.267)/.055+.5)-.5),.083);
        scene+=light*tick*line(neck+.011,.012)*(.346+.142*energy);
    }
    // A stone foundation lies flush with the knoll. Most of its front
    // face is in shade, overgrown in the foreground grass.
    if(abs(foot.x)<.31 && abs(foot.y)<.104) {
        float inset=abs(foot.x)+.642*abs(foot.y);
        float base=max(inset-.237,abs(foot.y)-.026);
        float3 rock=mix(slate*.368,slate*1.46,smoothstep(-.026,.017,foot.y));
        rock+=straw*.101*line(foot.y-.014,.005);
        scene=mix(scene,rock,cover(base,px)*(.219+.599*line(foot.x,.132)));
        float shoe=max(inset-.179,abs(foot.y-.038)-.021);
        float3 mount=mix(dark,light,.017+.11*line(foot.y-.056,.014));
        scene=mix(scene,mount,cover(shoe,px));
    }
    float glimmer=line(u-.391-.173*sweep,.067)*line(neck-.009,.042);
    scene+=straw*glimmer*(.127+.331*energy);
    // Air catches the reflected sun low in the grass around the soundboard.
    float veil=line(foot.x,.267)*line(y-.106-.063*x,.117);
    float3 haze=mix(float3(.847,.671,.364),float3(.071,.241,.296),a.night);
    return mix(scene,haze,veil*(.072+.052*a.wet));
}
} // namespace aeolian

// MARK: - Organic Alpine Brook Center & Half-Width Helper (Shared by Brook Water & Bankside Grass)

static inline void evalAlpineBrook(float flowS, float aspect, thread float &centerU, thread float &halfW) {
    float bankWiggle = (gradNoise2D(float2(flowS * 7.5 + 1.2, 3.4)) - 0.5) * 0.018
                     + (gradNoise2D(float2(flowS * 18.0 + 4.1, 7.8)) - 0.5) * 0.006;
    centerU = 0.345 - 0.088 * sin(flowS * 3.14159265 * 1.12) + 0.140 * pow(flowS, 1.60)
            + 0.010 * sin(flowS * 8.5) + bankWiggle;
    float widthOrganic = 0.86 + 0.28 * gradNoise2D(float2(flowS * 11.0 + 6.3, 2.7));
    halfW = ((0.004 + pow(flowS, 1.58) * 0.080) * widthOrganic) / max(aspect * 0.75, 0.5);
}

// MARK: - Meadow brushwork
// Shear each row with its own wind field before choosing the nearest seed.
// A single cell can contain a long curved blade without truncating it at
// column boundaries or walking a strip of adjacent cells.
static inline float3 meadowBrush(float3 col, float2 uv, float aspect, float px, float wind,
                                float localY, float light, float3 shadow, float3 body, float3 rim,
                                float3 sky, float night, float amber, float rain) {
    float depth = smoothstep(.03,.265,localY);
    float edge = smoothstep(-.082,-.001,localY);
    float x = uv.x * aspect;
    for (int layer=0; layer<4; ++layer) {
        float i = float(layer);
        float freq = 135. - i*25.;
        float stretch = .027+i*.017;
        float slope = .25+.093*i;
        float u = (x + uv.y*slope - (.004+.002*i)*wind + .028 * sin(uv.y*8.+i*2.1)) * freq +17.*i;
        float v = localY / stretch + hash12(float2(floor(u),1.3+i)) + .36;
        float2 plant = float2(floor(u),floor(v));
        float2 seed = hash22(plant + float2(7.,27.34*i));
        float base = .68 + .27*seed.x;
        float height = .34+.31*seed.y;
        float h = (base-fract(v))/height;
        if (h<=0. || h>=1.) continue;
        float dx = abs(fract(u) - (.36+.28*seed.y+.16*h*h-.11*h));
        float radius = (.124+.103*seed.x) * sqrt(saturate((1.-h)*1.1));
        float width = min(.235,px*freq*.64);
        float stroke = (1.-smoothstep(radius-width,radius+width,dx))*smoothstep(.0,.23,h);
        float sun = smoothstep(.11,.89,h);
        float3 leaf = mix(shadow,body,saturate(.42*light+.55*sun+.54*(seed.y-.5)));
        leaf = mix(leaf,rim,pow(h,3.)*(.12+.43*seed.x)*(.41+.54*light));
        float strength = (.42+.19*seed.y+.13*depth) * (.67+.33*light);
        col = mix(col,leaf,stroke * strength * edge);
    }

    // Cream, saffron and coral anemones. Stems end at the tilted five-petal
    // crown, with a second scattering of smaller florets in the distance.
    for (int i=0;i<2;++i) {
        float freq = i==0 ? 44. : 17.;
        float row = i==0 ? 29. : 11.;
        float sway = (.012+.016*wind)*(i==0 ? .43 : 1.);
        float2 cell = float2((x-sway)*freq,uv.y*row);
        float2 id = floor(cell);
        float2 seed = hash22(id+float2(5.1,1.6));
        if (seed.x < (i==0?.68:.51)) continue;
        float2 place = float2(.215,.176) + hash22(id+11.8)*float2(.57,.55);
        float2 focus = (fract(cell)-place) / float2(freq,row);
        float ground = localY-focus.y;
        if (ground < (i==0? .004 : .064)) continue;
        float scale = smoothstep(.047, .26,ground);
        float rad = (i==0?.0019:.0047+.0052*scale) * (.72+.48*seed.y);
        float3 pigment = seed.y>.71 ? float3(1.03,.577,.068) : float3(1.16,1.11,.82);
        pigment = seed.y<.22 ? float3(1.,.208,.104) : pigment;
        pigment = mix(pigment,mix(pigment*float3(.21,.34,.52),sky*.46,.56),night);
        pigment = mix(pigment,sky*.7,amber);
        float2 floret = float2(focus.x + .19*focus.y,focus.y*1.29);
        float d = length(floret);
        if (d < rad+px) {
            float petal = i==0 ? 1. : .815+.185*cos(5.*atan2(floret.y,floret.x)+seed.x*18.);
            float mark = 1.-smoothstep(rad*petal-.69*px,rad*petal+.69*px,d);
            float heart = 1.-smoothstep(.17*rad,.36*rad+.38*px,d);
            float3 center = mix(float3(.942,.378,.033),sky*.33,night);
            float glow = (.88+.12*light)*(1.-rain*.29);
            col = mix(col,mix(pigment,center,heart*.93),mark*glow);
        } else if (i==1 && focus.y>0.) {
            float line = abs(focus.x + (.149+.123*wind)*focus.y);
            float stem = (1.-smoothstep(.00027,px*.52+.00083,line))*(1.-smoothstep(.004,.023,focus.y));
            col = mix(col,mix(body,rim,.41),stem*.54);
        }
    }
    return col;
}

// MARK: - Ridge orchard and windmill

static inline float windmillInk(float sd, float aa) {
    return 1. - smoothstep(-aa,aa,sd);
}

static inline float3 orchard(float3 col, float2 uv, float aspect, float px, float t, float gust,
                             float night, float amber, float damp, float3 meadow, float3 light) {
    float scale = min(1.04, aspect*1.05);
    float aa = px * .72 / scale;
    float base = midHillV(.242) + .004;
    float2 p = float2((uv.x-.242)*aspect, base-uv.y) / scale;
    float3 russet = mix(float3(.48,.074,.026),float3(.036,.038,.068),night);
    float3 walls = mix(float3(1.05,.83,.487),float3(.069,.146,.177),night);
    float3 ink = mix(float3(.051,.084,.082),float3(.007,.021,.047),night);
    float3 litWall = mix(walls+light*.12,light*.46,amber);
    float3 sails = mix(float3(1.19,1.04,.687),float3(.268,.467,.58),night);
    ink = mix(ink,meadow*.19,amber);
    russet = mix(russet,meadow*.39,amber);
    sails = mix(sails,light*.44,amber);
    float2 shade = (p - float2(.025,-.005))/float2(.053,.008);
    col *= 1. - .48*exp(-dot(shade,shade));

    // Varied pairs of columnar poplars break up the near ridge line.
    if (uv.y>.406) {
        float cell = uv.x * 51.;
        float id = floor(cell);
        float2 seed = hash22(float2(id,58.));
        float grove = .5+.5*sin(uv.x*61.+.62);
        float size = (.56+.44*seed.x)*(.38+.62*grove);
        float treeH = .073 * size * scale;
        float treeX = (id+.4+.19*seed.y)/51.;
        float root = midHillV(treeX) + .002;
        float h = (root-uv.y)/treeH;
        if (h>-.34 && h<1.16 && seed.x>.115
            && (id<9. || (id>18. && id<27.) || id>44.)) {
            float sway = (.012+.014*gust)*treeH*saturate(h*h);
            float dx = (uv.x-treeX)*aspect - sway;
            float body = .072+.059*seed.y;
            float r = min(aspect*.0069,treeH*body);
            float leaf = gradNoise2D(float2(uv.x*186.,uv.y*178.));
            float crown = sqrt(saturate(1.-meadowSquare(abs(h-.552)*2.236)));
            float width = r * (crown*(1.09-.44*h) + .23*(leaf-.5));
            float trunk = windmillInk(max(abs(dx)-r*.10,abs(h-.16)*treeH-.16*treeH),px*.66);
            float leaves = windmillInk(max(abs(dx)-width, (abs(h-.552)-.446)*treeH),px*.71);
            float shadeFace = smoothstep(-.59,.56,-dx/max(r,.0003)+.55*(leaf-.5)+h*.22);
            float3 dark = mix(ink,meadow,.24);
            float3 bright = mix(meadow*.92,light,.134);
            float3 crownCol = mix(dark,bright,shadeFace*(.42+.52*seed.x)*(.63+.37*leaf));
            float2 treeShadow = float2(dx/(.0063*scale),(root-uv.y+.001)/.002);
            col *= 1. - .26*exp(-dot(treeShadow,treeShadow));
            col = mix(col,ink,trunk*.76);
            col = mix(col,crownCol,leaves);
        }
    }

    // Rounded crowns and low hedgerows at the foot of the poplars. Keep the
    // cast shadows wider and flatter than the trees to give the slope depth.
    if (uv.y>.451) {
        const float2 trees[6] = {
            float2(.040,.037), float2(.087,.024), float2(.168,.019),
            float2(.416,.018), float2(.462,.013), float2(.949,.030)
        };
        float3 greens = mix(meadow*.73, float3(.181,.481,.112),.68*(1.-night)*(1.-damp*.54));
        greens = mix(greens,float3(.012,.095,.119),night*(1.-amber)*.76);
        for (int i=0; i<6; ++i) {
            float x = trees[i].x;
            float size = trees[i].y * scale;
            float dx = (uv.x-x)*aspect;
            if (abs(dx)>size*2.8) continue;
            float dy = midHillV(x) - uv.y + size*.21;
            if (dy>size*3.9 || dy< -size*.77) continue;
            float2 tp = float2(dx,dy)/size;
            float2 contact = (tp-float2(.71,.087))/float2(1.36,.18);
            float value = saturate(1.-dot(contact,contact));
            col *= 1.-.48*value;
            float trunk = windmillInk(max(abs(tp.x-.045*tp.y)-.087,abs(tp.y-.66)-.71),px/size*.56);
            col = mix(col,ink,trunk*.90);
            float2 pos = float2(tp.x-.096,tp.y-1.72);
            float cloud = length(pos*float2(1.,.82))-.95;
            cloud = min(cloud,length(pos-float2(-.48,-.24))-.615);
            cloud = min(cloud,length(pos-float2(.61,-.33))-.508);
            cloud = min(cloud,length(pos-float2(.221,.649))-.648);
            float moss = gradNoise2D(pos*3.+float(i));
            float small = gradNoise2D(pos*8.1);
            float big = gradNoise2D(pos*1.36+.31);
            float sd = cloud+.39*(moss-.5)+.25*(small-.5);
            float alpha = windmillInk(sd,px/size*.68);
            float lit = smoothstep(-.06,.26,-pos.x*.51 + pos.y*.38 + big-.5 + .81*(moss-.5)+.49*(small-.5));
            float3 leaf = mix(ink*.78,greens,(.17+.58*lit)*(.41+.89*big));
            leaf += light * .23 * lit * smoothstep(.45,.71,small+.28*(moss-.5)) * (1.-.77*night);
            col = mix(col,leaf,alpha);
        }
    }

    if (abs(p.x)>.074 || p.y<-.008 || p.y>.133) return col;
    float taper = .0234 - .109*p.y;
    float wall = windmillInk(max(abs(p.x)-taper,abs(p.y-.031)-.032),aa);
    float ridge = smoothstep(-.0022,.0011,p.x-.006);
    float3 facade = mix(litWall,mix(litWall,ink,.56),ridge);
    float window = windmillInk(max(abs(p.x+.003)-.0027,abs(p.y-.033)-.0045),aa);
    float door = windmillInk(max(abs(p.x+.003)-.0051,abs(p.y-.005)-.0075),aa);
    facade = mix(facade, mix(ink,float3(1.,.546,.167),night),max(window,door*.89));
    facade *= .82 + .18 * smoothstep(.0,.009, .059-p.y);
    col = mix(col,facade,wall);
    float2 aura = (p - float2(-.003,.022))/float2(.020,.027);
    col += float3(1.,.40,.055)*night*.13*exp(-dot(aura,aura));
    float roof = windmillInk(max(.058-p.y,abs(p.x)+p.y-.081),aa);
    float3 tile = russet * (1.31-.83*smoothstep(-.002,.005,p.x));
    col = mix(col,tile,roof);

    float2 d = p-float2(-.003,.059);
    float angle = .665 - t*(.231+.12*gust);
    float2 axis = float2(cos(angle), sin(angle));
    float2 arm = float2(dot(d,axis),dot(d,float2(-axis.y,axis.x)));
    if (abs(arm.x)<abs(arm.y)) arm = float2(arm.y,-arm.x);
    arm *= arm.x<0. ? -1. : 1.;
    float spar = windmillInk(max(abs(arm.y)-.00136, arm.x-.064),aa);
    float canvas = windmillInk(max(abs(arm.y-.0044)-.0053, abs(arm.x-.040)-.023),aa);
    float hub = windmillInk(length(d)-.0056,aa);
    float seam = smoothstep(.725, .86,fract((arm.x-.017)*111.));
    col = mix(col,sails*(1.-.22*seam),canvas*(.95-.15*damp));
    col = mix(col,ink,spar*.78);
    col = mix(col,russet*.58,hub);
    return col;
}

// MARK: - Meadow, bay and wind harps

fragment float4 meadowSkylightFragment(
    MeadowVertexOut in [[stage_in]],
    constant MeadowUniforms &u [[buffer(0)]]
) {
    float2 uv = in.uv;
    float2 fragCoord = in.position.xy;
    float aspect = u.resolution.x / max(u.resolution.y, 1.0);
    float pxY = 1.0 / max(u.resolution.y, 1.0);

    float t = u.time;
    float p = clamp(u.ebbProgress, 0.0, 1.0);
    float isNight = clamp(u.isNight, 0.0, 1.0);
    float isOled = clamp(u.isOledAmber, 0.0, 1.0);
    float isPlaying = clamp(u.isPlaying, 0.0, 1.0);
    float audio = clamp(u.audioEnergy, 0.0, 1.0);
    float compact = clamp(u.compactDetail, 0.0, 1.0);

    float wRain    = u.weatherA.x;
    float wStream  = u.weatherA.y;
    float wBreeze  = u.weatherA.z;
    float wThunder = u.weatherA.w;
    float wSea     = u.weatherB.x;
    float wMist    = u.weatherB.y;

    float wetness = clamp(wRain + wThunder * 0.9, 0.0, 1.0);

    // Convert palette sRGB -> Physical Linear RGB
    float3 skyZenithLin  = srgbToLinear(u.skyZenith.rgb);
    float3 skyMidLin     = srgbToLinear(u.skyMid.rgb);
    float3 skyHorizLin   = srgbToLinear(u.skyHorizon.rgb);
    float3 celCoreLin    = srgbToLinear(u.celestialCore.rgb);
    float3 celHaloLin    = srgbToLinear(u.celestialHalo.rgb);
    float3 cloudBodyLin  = srgbToLinear(u.cloudBody.rgb);
    float3 cloudRimLin   = srgbToLinear(u.cloudRim.rgb);
    float3 farMtnLin     = srgbToLinear(u.farMountain.rgb);
    float3 valleyMistLin = srgbToLinear(u.valleyMist.rgb);
    float3 distBayLin    = srgbToLinear(u.distantBay.rgb);
    float3 midHillLin    = srgbToLinear(u.midHill.rgb);
    float3 midRimLin     = srgbToLinear(u.midHillRim.rgb);
    float3 foreMdwLin    = srgbToLinear(u.foreMeadow.rgb);
    float3 foreGrassLin  = srgbToLinear(u.foreGrass.rgb);

    // Serene slow volumetric storm sheet-lightning pulse in distantThunder
    float stormCycle1 = pow(max(0.0, sin(t * 0.58 + 0.4)), 7.0);
    float stormCycle2 = pow(max(0.0, sin(t * 0.58 + 0.12)), 14.0) * 0.55;
    float lightningPulse = wThunder * mix(0.26, 0.14 + (stormCycle1 + stormCycle2) * 0.85, isPlaying);

    // Precompute analytical prairie ridges once per fragment for lossless opaque early-out
    float farV = farMountainV(uv.x);
    float midV = midHillV(uv.x);
    float clampedU = clamp(uv.x, 0.0, 1.0);
    float footSmoothV = .515 + .024*sin(uv.x*6.3-1.3) + .012*cos(uv.x*13.0)
                      + .018*ridgeLine(uv.x*12.3+8.6) + .009*ridgeLine(uv.x*31.);
    float foreV = foreMeadowV(uv.x);
    float aaHill = pxY * .73;

    bool skyVisible = (uv.y <= farV + aaHill * 2.5);
    bool behindMid  = (uv.y <= midV + aaHill * 2.5);
    bool behindFore = (uv.y <= foreV + .005 + aaHill * 2.5);

    float2 celUV = u.celestialUV;
    float oledZenithGate = (isOled > 0.5) ? smoothstep(0.08, 0.24, uv.y) : 1.0;
    float dayClarity = (1.0 - isNight) * (1.0 - isOled) * (1.0 - wMist * 0.80) * (1.0 - wThunder * 0.82);
    float duskGold = smoothstep(0.62, 0.96, p) * (1.0 - isNight) * (1.0 - isOled);

    // =========================================================================
    // 1–5. SKY, STARS, SUN/MOON, VOLUMETRIC CLOUDS, GOD RAYS & BIRDS (EARLY-OUT)
    // =========================================================================
    float3 skyCol = float3(0.0);

    if (skyVisible) {
        // 1. Cool zenith and atmospheric scattering near the horizon.

        float fair = (1. - wetness * .84 - wMist * .55) * (1.-isOled);
        float3 dayTop = mix(float3(.021,.215,.502),float3(.086,.106,.329), duskGold);
        float3 dayMiddle = mix(float3(.084,.584,.865),float3(.79,.325,.362), duskGold);
        float3 dayHorizon = mix(float3(.922,.942,.776),float3(1.15,.61,.298), duskGold);
        float3 zenith = mix(dayTop,float3(.008,.017,.094),isNight);
        float3 blue = mix(dayMiddle,float3(.024,.111,.262),isNight);
        float3 peach = mix(dayHorizon,float3(.124,.302,.466),isNight);
        zenith = mix(skyZenithLin*mix(.46,1.,isOled),zenith, fair);
        blue = mix(skyMidLin*mix(.64,1.,isOled),blue,fair);
        peach = mix(skyHorizLin,peach,fair);
        float2 dCelIso = (uv - celUV) * float2(aspect, 1.0);
        float celDist = length(dCelIso);
        float skyDepth = uv.y+.028*sin(uv.x*3.7+1.42);
        skyCol = mix(zenith,blue,smoothstep(-.04,.38,skyDepth));
        skyCol = mix(skyCol,peach,smoothstep(.20,.51,skyDepth));
        float celestialVeil = 1.0 - wRain * 0.24 - wThunder * 0.30 - wMist * 0.10;
        float3 glowTint = mix(mix(float3(1.,.584,.198),float3(1.,.429,.174),duskGold),celHaloLin,isNight);
        float glow = exp(-celDist * 6.8) * celestialVeil;
        skyCol = mix(skyCol,glowTint,glow*mix(.82,.24,isNight));
        skyCol += glowTint*glow*mix(.58,.19,isNight)*(1.-.69*isOled);
        // Strict OLED Amber #000000 zenith guarantee (top 9% fades cleanly to zero)
        if (isOled > 0.5) {
            skyCol *= oledZenithGate;
        }

        // 2. PINPOINT ANTI-ALIASED MULTI-MAGNITUDE STARS & NOCTURNAL STARDUST
        if (u.starOpacity > 0.01) {
            float starMask = smoothstep(farV + 0.01, farV - 0.14, uv.y) * u.starOpacity * oledZenithGate;
            starMask *= (1.0 - wThunder * 0.48 - wRain * 0.42 - wMist * 0.36);

            if (isOled < 0.5 && starMask > 0.02) {
                float2 nebP = float2(uv.x * 2.2 + uv.y * 1.4, uv.y * 3.6 - uv.x * 0.9);
                float band = exp(-meadowSquare((uv.y - 0.24 + (uv.x - 0.5) * 0.26) * 5.2));
                float dust = fbm2(nebP + float2(3.1, 1.7));
                skyCol += mix(celHaloLin, celCoreLin, 0.4) * band * smoothstep(0.35, 0.85, dust) * starMask * 0.065;
            }

            if (starMask > 0.01) {
                for (int tier = 0; tier < 2; ++tier) {
                    float scale = (tier == 0) ? 14.0 : 28.0;
                    float2 grid = uv * float2(scale * aspect, scale);
                    float2 cell = floor(grid);
                    float2 f = fract(grid);
                    float2 rnd = hash22(cell + float2(float(tier) * 73.1, 19.7));
                    float chance = (tier == 0) ? 0.78 : 0.72;
                    if (rnd.x > chance) {
                        float2 starPos = 0.22 + 0.56 * hash22(cell + float2(11.3, float(tier) * 41.9));
                        float2 ds = f - starPos;
                        float dist = length(ds);
                        float mag = (rnd.x - chance) / (1.0 - chance);
                        float rad = mix(0.022, 0.052, mag) * (tier == 0 ? 1.10 : 0.70);
                        float core = exp(-meadowSquare(dist / max(rad, 0.008)));
                        float glint = (tier == 0 && mag > 0.58)
                            ? (exp(-abs(ds.x) * 54.0) * exp(-abs(ds.y) * 10.0) + exp(-abs(ds.y) * 54.0) * exp(-abs(ds.x) * 10.0)) * 0.30 * mag
                            : 0.0;
                        float twinkle = mix(0.84, 0.58 + 0.42 * sin(t * (1.2 + rnd.y * 1.8) + rnd.x * 31.4), isPlaying);
                        float3 sTint = mix(celCoreLin, mix(celHaloLin, float3(0.86, 0.96, 1.0), 0.5), rnd.y * 0.45);
                        float starPower = (core * 1.12 + glint) * (0.45 + 0.55 * mag) * twinkle * starMask * (tier == 0 ? 1.0 : 0.50);
                        float moonClear = smoothstep(0.068, 0.118, celDist);
                        skyCol += sTint * starPower * moonClear;
                    }
                }
            }
        }

        // 3. LUMINOUS SCULPTED SUN / 3D CRESCENT MOON + GOSSAMER ACOUSTIC HALOS
        float celR = (compact > 0.5) ? 0.072 : 0.065;
        if (compact < 0.5) {
            float ringBreath = 1.0 + audio * 0.06;
            for (int ri = 0; ri < 2; ++ri) {
                float rTarget = celR * ((ri == 0) ? 1.76 : 2.52) * ringBreath;
                float ringW = .00049 + pxY * .36;
                float ringMask = exp(-meadowSquare((celDist - rTarget) / ringW));
                float ringAlpha = ((ri == 0) ? 0.085 : 0.048) * celestialVeil * mix(1.0, 0.70, isNight) * oledZenithGate;
                skyCol += celCoreLin * ringMask * ringAlpha;
            }
        }

        float aaCel = pxY * .67;
        float discMask = 1.0 - smoothstep(celR - aaCel, celR + aaCel, celDist);

        if (u.isCrescentMoon > 0.5) {
            if (discMask > 0.001) {
                float2 mLocal = dCelIso / celR;
                float2 mXY = float2(mLocal.x, -mLocal.y);
                float z2 = max(0.0, 1.0 - dot(mXY, mXY));
                float3 nMoon = normalize(float3(mXY, sqrt(z2)));

                float3 lMoon = normalize(float3(-0.75, -0.32, -0.54));
                float lit = smoothstep(-0.02, 0.20, dot(nMoon, lMoon));

                float limbWarm = smoothstep(-0.40, 0.72, mXY.y);
                float3 crescentCol = mix(celHaloLin * 1.08, celCoreLin * 1.28, 0.56 + 0.38 * limbWarm);
                float3 earthshine = skyCol + mix(celHaloLin * 0.032, float3(0.0), isOled);

                float3 moonRGB = mix(earthshine, crescentCol, lit);
                float outerRim = pow(1.0 - clamp(nMoon.z, 0.0, 1.0), 2.2) * lit;
                moonRGB += celCoreLin * outerRim * 0.32;

                float moonAlpha = discMask * mix(mix(0.22, 0.0, isOled), 1.0, lit) * celestialVeil;
                skyCol = mix(skyCol, moonRGB, moonAlpha);
            }
        } else {

            float corona = exp(-abs(celDist-celR)*39.) * .46 * celestialVeil;
            skyCol += glowTint * corona * .72;
            float3 sunCol = mix(float3(1.10,1.08,.922),float3(1.34,.86,.316),duskGold);
            sunCol *= 1.0 - smoothstep(-.03,.078,dCelIso.y)*float3(.0,.092,.27);
            skyCol = mix(skyCol,sunCol,discMask*celestialVeil);
        }

        // 4. The second density sample looks toward the sun to light the rim.
        float cloudDensity = 0.0;
        if (uv.y < 0.50) {
            CloudSample cs = sampleCloudField(uv, aspect, t, p, celUV, wRain, wBreeze, wThunder, wMist, isOled, true);
            cloudDensity = cs.density;

            if (cloudDensity > 0.004) {

                float2 lightVec = normalize(float2((celUV.x-uv.x)*aspect,-.46));
                float2 stepDir = lightVec * float2(.012/aspect,.012);
                CloudSample rim = sampleCloudField(uv + stepDir,aspect,t,p,celUV,wRain,wBreeze,wThunder,wMist,isOled,false);
                float opticalDepth = rim.thickness*.88 + cs.thickness*.52;
                float ledge = (cs.thickness-rim.thickness) * .21;
                float incident = cs.crown*.73 + ledge + .207*(1.-rim.density);
                float litFactor = saturate(incident + .153*(1.-rim.thickness)-.080*wetness);
                litFactor = mix(litFactor,.27+.40*litFactor,wetness*.84);
                float edgeLight = smoothstep(.31,.74,1.-rim.density) * smoothstep(.46,.89,litFactor);
                float3 shadowDay = mix(float3(.196,.422,.70),float3(.244,.156,.356),duskGold);
                float3 midDay = mix(float3(.60,.80,.966),float3(.955,.509,.414),duskGold);
                float3 warmDay = mix(float3(1.2,1.16,.918),float3(1.4,.88,.347),duskGold);
                float3 shadowCol = mix(shadowDay,float3(.034,.075,.161),isNight);
                float3 middle = mix(midDay,float3(.074,.238,.382),isNight);
                float3 crown = mix(warmDay,float3(.212,.411,.614),isNight);
                float weatherTint = saturate(wetness*.89+isOled);
                shadowCol = mix(shadowCol,cloudBodyLin*.48,weatherTint);
                middle = mix(middle,mix(cloudBodyLin,cloudRimLin,.34),weatherTint);
                crown = mix(crown,cloudRimLin*1.2,weatherTint);
                float3 cloudCol = mix(shadowCol,middle,.38*litFactor+.52*smoothstep(.267,.449,litFactor));
                cloudCol = mix(cloudCol,crown,smoothstep(.544,.741,litFactor)*.96);
                cloudCol += mix(celCoreLin,celHaloLin,.41)*edgeLight*mix(.25,.16,isNight);
                float3 rainShadow = mix(float3(.106,.203,.284),float3(.061,.057,.151),wThunder);
                float3 rainRim = mix(float3(.562,.721,.741),float3(.47,.338,.421),wThunder);
                float3 stormCol = mix(rainShadow,rainRim,litFactor);
                cloudCol = mix(cloudCol,stormCol,wetness*(1.-isNight)*.91);
                cloudCol *= mix(1.,.45+.31*litFactor,wThunder);
                if (lightningPulse > 0.01) {
                    float2 boltCenter1 = float2(0.62 + 0.05 * sin(t * 0.23), 0.25);
                    float2 boltCenter2 = float2(0.32 - 0.04 * cos(t * 0.19), 0.29);
                    float d1 = length((uv - boltCenter1) * float2(aspect * 1.15, 2.2));
                    float d2 = length((uv - boltCenter2) * float2(aspect * 1.35, 2.6));
                    float pocket1 = exp(-d1 * d1 * 6.5) * smoothstep(0.28, 0.92, cloudDensity);
                    float pocket2 = exp(-d2 * d2 * 8.0) * smoothstep(0.35, 0.95, cloudDensity) * 0.55;
                    float internalScatter = (pocket1 + pocket2) * (1.0 - opticalDepth * 0.45);
                    float3 stormAmber = srgbToLinear(float3(1.0, 0.76, 0.44));
                    cloudCol += stormAmber * lightningPulse * internalScatter * 1.35;
                }

                float horizBlend = smoothstep(0.40, 0.56, uv.y) * 0.32;
                cloudCol = mix(cloudCol, skyHorizLin, horizBlend);

                float alpha = clamp(cloudDensity * mix(0.96, 0.88, isNight) * (1.0 - isOled * 0.42), 0.0, 0.97);
                skyCol = mix(skyCol, cloudCol, alpha);
            }
        }

        // 5. ANALYTICAL CREPUSCULAR GOD RAYS (Zero 6-Step Cloud Raymarch)
        if (compact < 0.5) {
            float rayWeight = (1.0 - wRain * 0.74 - wThunder * 0.68) * (1.0 - isOled * 0.82);
            if (rayWeight > 0.04) {
                float ang = atan2(dCelIso.y, dCelIso.x);
                float shaftMod = 0.42
                               + 0.34 * sin(ang * 8.0 + t * 0.07)
                               + 0.24 * sin(ang * 15.0 - t * 0.05 + 1.4);
                float gapNoise = gradNoise2D(float2(ang * 3.2 + t * 0.04, celDist * 2.4 - t * 0.03));
                float cloudGap = (1.0 - cloudDensity * 0.72) * (0.48 + 0.52 * gapNoise);
                float radialFalloff = exp(-celDist * 1.55) * smoothstep(0.035, 0.15, celDist);
                float downwardBias = smoothstep(-0.14, 0.26, uv.y - celUV.y + 0.10);
                float godRay = cloudGap * shaftMod * radialFalloff * downwardBias * rayWeight;

                float3 dayWarmBeam = mix(celHaloLin * 1.12, srgbToLinear(float3(1.0, 0.90, 0.68)), 0.45);
                float3 rayCol = mix(dayWarmBeam, mix(celHaloLin, celCoreLin, 0.55), isNight);
                skyCol += rayCol * godRay * mix(0.42, 0.16, isNight) * (1.0 + audio * 0.18);
            }
        }

        // Distant calligraphic sky birds gliding serenely
        if (compact < 0.5 && wThunder < 0.55 && isOled < 0.5 && uv.y > 0.24 && uv.y < 0.44) {
            float3 birdCol = float3(.021,.084,.16);
            if (isNight > 0.5) birdCol = celCoreLin * 0.55;
            float birdAlpha = mix(0.81, 0.26, isNight) * (1.0 - wThunder * 1.5) * (1.0 - wMist * 0.55);
            for (int bi = 0; bi < 3; ++bi) {
                float bu0 = (bi == 0) ? 0.285 : ((bi == 1) ? 0.324 : 0.354);
                float bv0 = (bi == 0) ? 0.299 : ((bi == 1) ? 0.279 : 0.317);
                float bSpan = (bi == 0) ? 0.029 : ((bi == 1) ? 0.021 : 0.014);
                float bPh = float(bi) * 1.35;
                float travel = isPlaying * t * (0.0045 + wBreeze * 0.004);
                float bu = fract(bu0 + travel) * 0.88 + 0.06;
                float bv = bv0 + isPlaying * sin(t * 0.72 + bPh) * 0.005;
                float2 bp = float2((uv.x - bu) * aspect, uv.y - bv);
                if (abs(bp.x) < bSpan * 1.2 && abs(bp.y) < bSpan * 0.7) {
                    float flap = isPlaying ? sin(t * 2.4 + bPh) * 0.26 : 0.12;
                    float xNorm = abs(bp.x) / max(bSpan * 0.55, 1e-4);
                    float wingY = -sin(clamp(xNorm, 0.0, 1.0) * 3.14159265) * bSpan * (0.14 + flap * 0.22)
                                + xNorm * xNorm * bSpan * 0.06;
                    float dBird = abs(bp.y - wingY);
                    float wingMask = (1.0 - smoothstep(pxY * 0.2, pxY * .96, dBird)) * smoothstep(1.08, 0.82, xNorm);
                    skyCol = mix(skyCol, birdCol, wingMask * clamp(birdAlpha, 0.0, 0.82));
                }
            }
        }
    }

    float3 col = skyCol;

    // =========================================================================
    // 6. Successive mountain ranges, valley and pasture
    // =========================================================================
    if (behindMid) {

        // Distant cirques, broken snow shelves and valleys in the blue hour.
        float farMask = smoothstep(farV - aaHill, farV + aaHill, uv.y);
        if (farMask > 0.001) {
            float x = uv.x;
            float h = max(0., uv.y - farV);
            float level = max(0., uv.y - alpineMassif(x));
            float fold = x + level * .47;
            float planes = .73 * ridgeLine(fold * 32. + 6.) + .30 * ridgeLine(fold * 84. - 2.);
            float crags = gradNoise2D(float2(x * 42. - uv.y * 49., uv.y * 34.));
            float fine = gradNoise2D(float2(fold * 123., uv.y * 93.));
            float orientation = (alpineMassif(x + .003) - alpineMassif(x - .003)) * 136.;
            float towardSun = (.5-celUV.x) * 2.6;
            float facet = -.48 * orientation - 2.1 * planes + (crags - .5) * .64;
            float light = smoothstep(-.26,.19, facet * towardSun + .35*facet - .03);
            float shadow = mix(.04, .88, light) + .20 * (fine - .5);
            float midDay = (1.-isNight) * (1.-wetness*.76);
            float3 glacier = mix(float3(.081,.231,.396), float3(.29,.19,.36), duskGold);
            float3 rock = mix(farMtnLin * .52, glacier, midDay * .91);
            float3 sunward = mix(farMtnLin * .77, mix(float3(.28,.526,.69), float3(.89,.52,.38), duskGold), midDay * .76);
            float blueHour = isNight * (1.-isOled) * (1.-wMist*.72);
            rock = mix(rock,float3(.009,.038,.108),blueHour);
            sunward = mix(sunward,float3(.041,.142,.251),blueHour);
            float3 stone = mix(rock, sunward, saturate(shadow) * .72);
            float3 snow = mix(farMtnLin*.91, mix(float3(.50,.73,.84), float3(.77,.53,.54), duskGold), midDay);
            snow = mix(snow,float3(.127,.298,.488),blueHour);
            snow = mix(snow, mix(cloudRimLin, celHaloLin, .39), light * mix(.95,.30,isNight));
            float snowDepth = .365 - uv.y - .318*h + .056 * planes + .038*(fine-.5)
                            + .026*(crags-.5) + .009*light;
            float snowline = smoothstep(-.0016,.0021,snowDepth);
            float3 massif = mix(stone, snow, snowline * (.74 + .24*light));
            float gleam = exp(-h * 421.) * (.16 + .42*light);
            massif += mix(celCoreLin,celHaloLin,.58) * gleam * mix(.53,.11,isNight);
            float haze = smoothstep(.355,.555,uv.y + .021*(crags-.5)) * .43;
            float3 mist = mix(mix(valleyMistLin, skyHorizLin, .43),float3(.078,.167,.301),blueHour);
            float3 mtnCol = mix(massif, mist, saturate(haze+.070+wetness*.16+wMist*.21));
            float aureole = exp(-length((uv-celUV)*float2(aspect,1.)) * 6.);
            mtnCol += celHaloLin * aureole * mix(.40,.096,isNight) * (1.-.69*wetness);
            col = mix(col, mtnCol, farMask);

            // A nearer spur enters from the left. Narrow pools of light between
            // the headlands keep the coastal horizon open at small sizes.
            float front = .471 + .033*sin(x*8.4-.32) + .017*sin(x*17.-1.4)
                        + .014*ridgeLine(x*21.) + .005*ridgeLine(x*67.);
            float firMask = smoothstep(-aaHill,aaHill,uv.y-front+foothillTreeCanopy(x)*.46);
            float3 lower = mix(rock * .93, midHillLin, .19);
            lower = mix(lower, mist, .12 + .26*smoothstep(.0,.087,uv.y-front)+.17*wMist);
            col = mix(col, lower, firMask * .93);
        }

        // --- PLANE 2A: Perspective-Correct Turquoise Coastal Sea Bay (`.kilnOvertone`) ---
        float seaHorizonV = 0.515;
        if (wSea > 0.01 && uv.y > seaHorizonV - aaHill) {
            float seaMask = smoothstep(seaHorizonV - aaHill, seaHorizonV + aaHill * 1.5, uv.y) * wSea;
            float yNorm = clamp((uv.y - seaHorizonV) / 0.165, 0.0, 1.0);

            float zPersp = 1.0 / (yNorm + 0.11);
            float xPersp = (uv.x - 0.5) * aspect * zPersp * 0.58;

            float w1 = gradNoise2D(float2(xPersp * 2.4 + t * 0.18, zPersp * 1.55 - t * 0.52));
            float w2 = gradNoise2D(float2(xPersp * 6.5 - t * 0.26, zPersp * 3.80 - t * 0.92));
            float w3 = sin(zPersp * 4.4 - t * 1.65 + sin(xPersp * 1.8) * 1.4) * 0.5 + 0.5;
            float3 nSea = normalize(float3((w1 - 0.5) * 0.20 + (w2 - 0.5) * 0.12, 1.0, (w1 - 0.5) * 0.28 + (w3 - 0.5) * 0.24));

            float viewGrazing = clamp(0.16 + yNorm * 0.78, 0.0, 1.0);
            float fresnel = 0.05 + 0.95 * pow(1.0 - viewGrazing, 3.8);

            float3 deepOcean  = mix(distBayLin * 0.72, srgbToLinear(float3(0.11, 0.42, 0.54)), mix(0.38, 0.16, isNight) * (1.0 - isOled));
            float3 aquaShallow = mix(distBayLin * 1.12, srgbToLinear(float3(0.24, 0.68, 0.68)), mix(0.40, 0.12, isNight) * (1.0 - isOled));
            deepOcean = mix(deepOcean,mix(float3(.017,.218,.391),float3(.003,.04,.09),isNight),(.78-wetness*.33)*(1.-isOled));
            aquaShallow = mix(aquaShallow,mix(float3(.047,.539,.524),float3(.019,.101,.189),isNight),(.62-wetness*.23)*(1.-isOled));
            float3 waterBody = mix(deepOcean, aquaShallow, smoothstep(0.25, 0.96, yNorm));
            waterBody *= (0.86 + 0.28 * w3);

            float3 skyRefl = mix(skyHorizLin, mix(skyMidLin, srgbToLinear(float3(0.32, 0.64, 0.78)), 0.22 * dayClarity), 0.45 + nSea.z * 0.25);
            float3 seaCol = mix(waterBody, skyRefl, fresnel * 0.62);

            float horizDistToSun = abs(uv.x - celUV.x + nSea.x * 0.18);
            float colWidth = 0.036 + yNorm * 0.105;
            float shimmerColumn = exp(-meadowSquare(horizDistToSun / colWidth));
            float microSparkle = pow(clamp(w2 * 0.58 + w3 * 0.42, 0.0, 1.0), 2.4);
            float crispGlint = smoothstep(0.56, 0.90, w2 * 0.62 + w3 * 0.38);
            float3 glintCol = mix(celHaloLin, celCoreLin * 1.28, crispGlint);
            seaCol += glintCol * shimmerColumn * (0.24 + 0.95 * microSparkle + 0.65 * crispGlint) * mix(1.0, 0.88, isNight) * (1.0 - isOled * 0.35);

            for (int tier = 0; tier < 3; ++tier) {
                float surfPhase = isPlaying > 0.01
                    ? fract(t * 0.14 + float(tier) * 0.333)
                    : (0.20 + float(tier) * 0.28);
                float swellY = 0.20 + surfPhase * 0.68;
                float swellCurve = swellY + 0.042 * sin(uv.x * 8.8 + float(tier) * 2.1 + t * 0.24)
                                          + 0.020 * (gradNoise2D(float2(uv.x * 11.0, float(tier) * 5.0 + t * 0.14)) - 0.5);
                float distToCrest = yNorm - swellCurve;
                float crestBand = exp(-meadowSquare(distToCrest / 0.019)) * 0.92;
                float wakeBand  = exp(-meadowSquare((distToCrest + 0.032) / 0.048)) * smoothstep(0.02, -0.02, distToCrest) * 0.38;
                float lace = smoothstep(0.28, 0.76, gradNoise2D(float2(uv.x * 34.0 + float(tier) * 7.0, yNorm * 24.0 - t * 0.6)));
                float lifeFade = sin(surfPhase * 3.14159265);
                float foam = (crestBand + wakeBand) * (0.45 + 0.55 * lace) * lifeFade;
                float3 foamCol = mix(celCoreLin * 1.06, skyHorizLin, 0.20);
                seaCol = mix(seaCol, foamCol, clamp(foam * mix(0.80, 0.58, isNight), 0.0, 0.86));
            }

            float ripple = gradNoise2D(float2(uv.x*28.+t*.29, yNorm*38.-t*.62));
            float fleck = smoothstep(.59,.73,ripple+.28*(w1-.5)) * smoothstep(.00,.12,yNorm);
            seaCol += fleck*glintCol*(.18 + .88*shimmerColumn)*mix(.75,.52,isNight);
            float horizonHaze = exp(-yNorm * 13.0) * 0.44;
            seaCol = mix(seaCol, mix(skyHorizLin, valleyMistLin, 0.45), horizonHaze);

            col = mix(col, seaCol, seaMask);
        }

        // --- PLANE 2B: Foothills with 3D Sunlit Ridge Facets & Distant Horizon Pine/Cypress Silhouette ---
        float nonSea = 1.0 - wSea;
        if (nonSea > 0.01) {
            float footV = footSmoothV - foothillTreeCanopy(clampedU);
            float footMask = smoothstep(footV - aaHill, footV + aaHill, uv.y) * nonSea;
            if (footMask > 0.001) {

                float fall = uv.y - footSmoothV;
                float3 fShade = mix(farMtnLin,midHillLin,.6) * .56;
                fShade = mix(fShade, mix(float3(.028,.152,.202),float3(.123,.139,.212),duskGold), dayClarity*.84);
                fShade = mix(fShade,float3(.006,.037,.081),isNight*(1.-isOled)*.88);
                float3 fSun = mix(fShade,midHillLin,.34);
                float glades = smoothstep(.30,.68,gradNoise2D(float2(uv.x*13.+uv.y*12.,uv.y*22.)));
                float3 baseFoot = mix(fShade,fSun,glades);
                float fog = smoothstep(-.01,.143,fall)*.39 + .14*wMist;
                baseFoot = mix(baseFoot, valleyMistLin,fog);
                col = mix(col, baseFoot, footMask);
            }
        }

        // --- Volumetric Valley Mist Layer #1 ---
        if (uv.y > 0.42) {
            float fogN1 = fbm2(float2(uv.x * 3.2 - t * 0.022, uv.y * 8.5 + 1.4));
            float fogBand1 = exp(-meadowSquare((uv.y - (midV - 0.022)) / (0.068 + wMist * 0.055 + wetness * 0.028)));
            float fogAlpha1 = smoothstep(.42,.50,uv.y) * fogBand1 * (0.40 + 0.60 * fogN1) * (mix(0.21, 0.14, isNight) + wMist * 0.34 + wetness * 0.17) * (1.0 - wSea * 0.55) * (1.0 - isOled * 0.68);
            float3 valleyTint = mix(valleyMistLin, mix(celHaloLin, skyHorizLin, 0.55), 0.16 + wetness * 0.18);
            valleyTint = mix(valleyTint, srgbToLinear(float3(0.96, 0.74, 0.56)), duskGold * 0.32);
            col = mix(col, valleyTint, clamp(fogAlpha1, 0.0, 0.76));
        }
    }

    // --- PLANE 3: Midground pasture and shifting cloud shadows ---
    if (behindFore) {
        float midMask = smoothstep(midV - aaHill, midV + aaHill, uv.y);
        if (midMask > 0.001) {

            float y = max(0.,uv.y-midV);
            float d = saturate(y/.192);
            float blueHour = isNight*(1.-isOled);
            float2 stroke = float2(uv.x*7.+4.*y,y*42.+uv.x*1.12);
            float patches = gradNoise2D(stroke * float2(1.,.55));
            float brush = gradNoise2D(stroke * float2(4.,3.64));
            float roll = .56 + .21*sin(uv.x*12.86+y*54.+.34) + .15*sin(uv.x*6.-y*35.3);
            float swale = smoothstep(.3,.70,roll + (patches-.5)*.48+(brush-.5)*.28);
            float shadowDrift = t*(.012 + wBreeze*.014) + p*.16;
            float band = gradNoise2D(float2(uv.x*4.6-shadowDrift, y*14.8+1.18));
            float sunlight = smoothstep(.345,.568,band + (patches-.5)*.48+.05*swale);
            float3 warm = mix(float3(.435,.689,.161),float3(.684,.47,.122),duskGold);
            float3 shade = mix(float3(.043,.267,.177),float3(.063,.129,.179),duskGold);
            float dayPigment = saturate(dayClarity*(1.-wetness*.76)+.11*wMist*(1.-isNight));
            warm = mix(midHillLin,warm,dayPigment*.88);
            shade = mix(midHillLin*.49,shade,dayPigment*.96);
            warm = mix(warm,float3(.055,.22,.23),blueHour*.68);
            shade = mix(shade,float3(.006,.063,.119),blueHour*.66);
            float3 hillBase = mix(shade,warm,saturate(.38*swale+.66*sunlight+.25-d*1.05));
            hillBase *= (.84+.28*brush+.13*(patches-.50));
            float strip = smoothstep(.52,.665,brush+.22*(patches-.5));
            float3 straw = mix(midRimLin,celHaloLin,.36);
            hillBase += straw * ((strip*.11+.16*exp(-y*207.)) * (1.-d)*mix(1.,.40,isNight));
            hillBase = mix(hillBase, valleyMistLin, (.12+.30*wMist+.23*wetness)*d);
            float trackX = .242-.106*sin(y*11.) + .036*sin(y*34.);
            float width = .002 + y*.061;
            float path = (1.-smoothstep(.36*width,width+.002,abs(uv.x-trackX)+.003*(brush-.5)))
                       * smoothstep(.0,.014,y) * (1.-smoothstep(.10,.22,y));
            hillBase = mix(hillBase, mix(straw,midHillLin,.19),path*(1.-wStream)*.62);
            col = mix(col, hillBase, midMask);
        }
    }

    if (uv.y > .385 && uv.y < midV+.046 && compact < .5) {
        col = orchard(col,uv,aspect,pxY,t,wBreeze,isNight,isOled,wetness,midHillLin,celHaloLin);
    }

    // --- PLANE 4: Foreground meadow, broad washes first ---
    float tuft = .009 * (gradNoise2D(float2(uv.x*82.,6.41))-.5);
    float foreMask = smoothstep(foreV + tuft - aaHill, foreV + tuft + aaHill, uv.y);
    float gustLocal = windDepression(uv.x,t,isPlaying,wBreeze,wThunder);
    float3 grassShade = mix(foreGrassLin*.45, mix(float3(.006,.071,.069),float3(.004,.017,.037),isNight), (1.-isOled)*.83);
    float3 grassMid = mix(foreMdwLin, mix(float3(.062,.343,.153),float3(.014,.129,.152),isNight), (1.-isOled)*(.84-.49*wetness));
    float3 grassTip = mix(midRimLin,mix(float3(.591,.779,.192),float3(.119,.355,.334),isNight), (1.-isOled)*(.78-.41*wetness));
    grassTip = mix(grassTip,float3(.928,.508,.118),duskGold*.84);
    grassMid = mix(grassMid,float3(.179,.248,.103),duskGold*.73);
    grassShade = mix(grassShade,float3(.048,.031,.080),duskGold*.62);
    float direct = .0;
    float waterCover = .0;

    // Keep both harps in frame in the portrait print and square cover.
    float harpUnitV = min(.209*aspect, .174) * (compact > .5 ? 1.10 : 1.0);
    float harpCenter = mix(0.62, 0.698, smoothstep(0.55, 1.38, aspect));
    float sepIso = harpUnitV * 1.095;
    float trebleU = harpCenter - (sepIso * 0.52) / aspect;
    float bassU = harpCenter + (sepIso * 0.48) / aspect;
    // Seat each sill directly on its local gradient, including square prints.
    float trebleBase = foreMeadowV(trebleU) + harpUnitV * .366;
    float bassBase = foreMeadowV(bassU) + harpUnitV * .368;
    if (foreMask > 0.001) {
        float localY = max(0.0, uv.y - foreV);

        float2 patch = float2(uv.x*aspect+uv.y*.36,localY);
        float carpet = gradNoise2D(patch*float2(9.,21.)-gustLocal*.26);
        float fleck = gradNoise2D(patch*float2(53.,81.));
        float fur = gradNoise2D(patch*float2(156.,142.));
        float fold = .38*sin(uv.x*6.2+localY*32.+.7) + .24*sin(uv.x*21.-localY*34.);
        float illumination = .62 + .31*fold + .58*(carpet-.5)+.26*(fleck-.5)+.11*(fur-.5);
        float depth = smoothstep(.0,.305,localY);
        direct = smoothstep(.24,.87,illumination - .324*depth);
        float3 mdwCol = mix(grassShade,grassMid,saturate(direct*(1.-.32*depth)+.15*carpet));
        float warmth = smoothstep(.46,.91,illumination) * (.45+.52*fleck) * (1.-smoothstep(.02,.19,localY));
        mdwCol = mix(mdwCol,grassTip,warmth*.78);
        mdwCol += grassTip*.25*exp(-localY*186.);
        mdwCol *= (.65+.51*fleck+.29*fur);
        if (wetness>.04) {
            float sheen = smoothstep(.52,.74,fur) * smoothstep(.54,.75,fleck);
            mdwCol += celCoreLin * sheen * wetness *.38;
        }
        col = mix(col, mdwCol, foreMask);
    }

    // --- ORGANIC CRYSTALLINE ALPINE BROOK (`.streamWater` weight > 0.01) ---
    if (wStream > 0.01 && uv.y > midV - 0.005) {
        float startY = midHillV(0.35);
        float flowS = clamp((uv.y - startY) / max(1.0 - startY, 0.05), 0.0, 1.0);
        float brookCenterU = 0.35;
        float brookHalfW = 0.02;
        evalAlpineBrook(flowS, aspect, brookCenterU, brookHalfW);

        float signedOffset = uv.x - brookCenterU;
        float distToCenter = abs(signedOffset);
        // Smooth atmospheric dissolve into the sunlit distant valley saddle (zero abrupt ribbon start!)
        float entryFade = smoothstep(0.02, 0.24, flowS);
        // Organic mossy edge break-up so the shoreline blends naturally into emerald turf
        float edgeNoise = (gradNoise2D(float2(uv.x * 46.0, uv.y * 38.0 + 2.1)) - 0.5) * brookHalfW * 0.28;
        float distOrganic = max(0.0, distToCenter + edgeNoise);

        float bankOuter = brookHalfW * 2.05;
        float bankMask = (1.0 - smoothstep(brookHalfW * 0.72, bankOuter, distOrganic)) * entryFade * wStream;
        // Soft feathered water-to-moss bank blend (NO razor-sharp pasted sticker edge!)
        float edgeFeather = max(pxY * 4.0, brookHalfW * 0.24);
        float waterMask = (1.0 - smoothstep(brookHalfW - edgeFeather, brookHalfW + edgeFeather * 0.45, distOrganic)) * entryFade * wStream;

        if (bankMask > 0.002) {
            // Soft recessed moist emerald-moss bank shadow (deeper shaded left bank, softly lit right slope)
            float bankSide = smoothstep(-bankOuter, bankOuter, signedOffset);
            float moistDarken = mix(0.56, 0.80, bankSide);
            float3 mossTint = mix(col * moistDarken, foreGrassLin * 0.72, 0.30);
            col = mix(col, mossTint, bankMask * 0.78);
        }

        if (waterMask > 0.002) {
            waterCover = waterMask;
            float edgeProx = clamp(distOrganic / max(brookHalfW, 1e-4), 0.0, 1.0);

            float2 flowUV = float2(signedOffset * 23., flowS * 19.8 - t*(.7+isPlaying*.75));
            float f1 = gradNoise2D(flowUV*float2(1.2,1.47));
            float f2 = gradNoise2D(flowUV*float2(3.8,3.6) + float2(f1*1.4,-t*.35));
            float f3 = gradNoise2D(flowUV*float2(5.1,4.4) - float2(0.,t*.62));
            float fineCaustics = smoothstep(.52,.738,f2+.23*(f1-.5)) * (.37+.63*f3);
            float sparkle = smoothstep(.62,.743,f2*.54+f3*.46) * smoothstep(.14,.89,flowS);

            // Physical sky-tinted crystal brook: deep emerald-teal center reflecting luminous sky overhead
            float3 deepBrook = mix(foreMdwLin * 0.72, distBayLin * 0.92, 0.58);
            float3 mossyShallow = mix(foreGrassLin * 0.92, midHillLin * 0.88, 0.52);
            float3 brookBody = mix(deepBrook, mossyShallow, pow(edgeProx, 1.75));
            float3 skyRefl = mix(skyZenithLin * 0.92, skyHorizLin, 0.45 + 0.25 * flowS);

            float reflWeight = mix(0.52, 0.20, edgeProx) * (0.68 + 0.32 * f1);
            float3 waterCol = mix(brookBody, skyRefl, reflWeight);
            waterCol = mix(waterCol,mix(float3(.059,.462,.587),float3(.013,.091,.143),isNight),.52*(1.-isOled));
            waterCol += mix(skyHorizLin, celCoreLin * 1.15, 0.62) * fineCaustics * mix(0.32, 0.20, isNight);
            waterCol += celCoreLin * 1.38 * sparkle * mix(0.90, 0.60, isNight);

            // Soft organic bankside mist-foam whisper along mossy bends
            float bankFoam = smoothstep(0.74, 0.94, edgeProx) * smoothstep(0.48, 0.86, f2);
            waterCol = mix(waterCol, mix(celCoreLin, skyHorizLin, 0.35), bankFoam * mix(0.34, 0.22, isNight));

            // Atmospheric valley haze blending distant source seamlessly into the mid-hill mist
            waterCol = mix(mix(valleyMistLin, midHillLin, 0.35), waterCol, smoothstep(0.02, 0.28, flowS));
            col = mix(col, waterCol, waterMask * 0.94);
        }
    }

    // =========================================================================
    // 7. The near meadow curls into individual seeds at the skyline.
    // =========================================================================
    if (compact<.5 && uv.y>foreV-.097) {
        float dy = uv.y-foreV;
        float x = uv.x * aspect;
        if (dy<.067) {
            float skirt = saturate((abs(uv.x-harpCenter)*aspect/harpUnitV-1.07)*2.4);
            for (int i=0; i<3; ++i) {
                float fi = float(i);
                float freq = 108.-fi*28.;
                float slope = .154 + .21*fi + .31*gustLocal;
                float q = (x + dy*slope)*freq + fi*21.;
                float2 seed = hash22(float2(floor(q),fi+8.28));
                float root = .014+.041*seed.y;
                float h = (root-dy)/(.032+.074*seed.x*skirt);
                if (h<0. || h>1.16) continue;
                float dx = abs(fract(q)-(.31+.21*seed.y+.17*h*h));
                float rad = (.15+.12*seed.x)*max(0.,1.-h*h);
                float aa = min(.204,pxY*freq*.63);
                float blade = (1.-smoothstep(rad-aa,rad+aa,dx)) * smoothstep(.0,.26,h)*(1.-smoothstep(.90,1.,h));
                float3 bladeCol = mix(grassShade,grassMid,.35+.45*seed.x+.15*h);
                bladeCol = mix(bladeCol,grassTip,smoothstep(.22,1.,h)*(.31+.53*seed.y));
                if (seed.y>.85 && h>.80) {
                    float floret = length(float2(dx/(.12+.025*fi),(h-.964)*12.));
                    float tuft = 1.-smoothstep(.53,1.27,floret);
                    bladeCol = mix(bladeCol,celHaloLin,tuft*.82);
                    blade = max(blade,tuft);
                }
                col = mix(col,bladeCol,blade*.87*(1.-waterCover));
            }
        }
        if (dy>-.011 && waterCover<.999) {
            float3 grain = meadowBrush(col,uv,aspect,pxY,gustLocal,dy,direct,grassShade,grassMid,
                                      grassTip,celHaloLin,isNight,isOled,wetness);
            col = mix(col,grain,smoothstep(-.011,.014,dy)*(1.-waterCover));
        }
    }

    // Breathing light behind the pair during playback.
    if (isPlaying > 0.01) {
        float2 resonanceUV = float2((trebleU + bassU) * 0.5, min(trebleBase, bassBase) - harpUnitV * 0.36);
        float radiusFromCenter = length((uv - resonanceUV) * float2(aspect, 1.0));
        float breathWave = 0.88 + 0.12 * sin(t * 1.35);
        float auraGlow = exp(-meadowSquare(radiusFromCenter / (harpUnitV * (1.35 + audio * 0.26) * breathWave))) * mix(.062,.048,isNight) * isPlaying;
        float3 warmBreathCol = mix(celHaloLin, celCoreLin, 0.52);
        col += warmBreathCol * auraGlow * (1.0 - isOled * 0.45);

        if (compact < 0.5) {
            for (int ri = 0; ri < 2; ++ri) {
                float prog = fract(t * 0.24 + float(ri) * 0.5);
                float rad = harpUnitV * (0.72 + prog * (0.92 + audio * 0.22));
                // Broad gossamer Gaussian feathering (0.095*harpUnitV) -> soft dissolving breath mist instead of thin wireframe arc!
                float ringMask = exp(-meadowSquare((radiusFromCenter - rad) / (harpUnitV * 0.095)));
                float upperArc = smoothstep(0.08, -0.08, uv.y - resonanceUV.y);
                float fade = sin(prog * 3.14159265) * (1.0 - prog * 0.58) * isPlaying;
                col += warmBreathCol * ringMask * upperArc * fade * mix(0.068, 0.052, isNight) * (1.0 - isOled * 0.40);
            }
        }
    }

    // The concert and the older print camera share the same instrument.
    if (abs(uv.x-harpCenter)*aspect<1.32*harpUnitV) {
        bool brass=uv.x<harpCenter;
        float2 root=brass ? float2(trebleU,trebleBase) : float2(bassU,bassBase);
        float2 p=(uv-root)*float2(aspect,-1.)/harpUnitV;
        aeolian::Light light={pxY/harpUnitV,t,audio,isNight,wetness,celUV.x-harpCenter};
        col=aeolian::pavilion(col,p,brass,light);
    }

    // A few grass tips cross the contact line.
    float nearSeat = abs((uv.x-harpCenter)*aspect)/harpUnitV;
    if (compact<.5 && nearSeat<1.24 && abs(uv.y-trebleBase)<harpUnitV*.30) {
        float base = mix(trebleBase,bassBase,smoothstep(trebleU,bassU,uv.x));
        float h = (uv.y-base) / harpUnitV;
        float q = (uv.x*aspect + (uv.y-base)*(.38+.48*gustLocal))*158.;
        float2 seed = hash22(float2(floor(q),38.));
        float f = (.078+.024*seed.x-h) / (.089+.136*seed.y);
        float dx = abs(fract(q)-.46-.14*seed.x);
        float width = max(0.,.337*(1.-f*f));
        float alpha = smoothstep(.19,.54,f)*(1.-smoothstep(.82,1.,f));
        float cover = alpha*(1.-smoothstep(width-.12,width+.14,dx)) * (1.-smoothstep(.9,1.24,nearSeat));
        float3 leaf = mix(grassShade,grassTip,.14+.29*seed.y*f);
        col = mix(col,leaf,.87*cover);
    }

    // 9. Blades at the very front catch a trace of light beside the installation.
    // =========================================================================
    if (compact<.5 && uv.y>.76 && waterCover<.999) {
        float side = smoothstep(.22,.53,abs(uv.x-.49));
        for (int i=0; i<2; ++i) {
            float fi = float(i);
            float freq = 39.-fi*15.;
            float dy = 1.032-uv.y;
            float dir = 1.-2.*smoothstep(.34,.70,uv.x);
            float q = (uv.x*aspect - dir*dy*(.36+gustLocal*.21+.13*fi))*freq;
            float2 seed = hash22(float2(floor(q),fi+27.6));
            float length = .043+.078*seed.x+.112*side;
            float h = dy/length;
            if (h>1.) continue;
            float d = abs(fract(q)-(.33+.18*seed.x+.14*(h*h-h)));
            float width = (.18+.08*seed.y)*sqrt(max(.0,1.-h));
            float focus = .09+.094*fi;
            float mask = (1.-smoothstep(width-focus,width+focus,d))*(1.-smoothstep(.856,1.,h));
            float3 leaf = mix(grassShade,grassMid,h*.33+.12*seed.x);
            leaf = mix(leaf,grassTip,smoothstep(.63,1.,h)*.32);
            col = mix(col,leaf,mask*(.42+side*.37)*(1.-waterCover));
        }
    }

    // =========================================================================
    // 10. Weather and foreground light
    // =========================================================================

    // A. Multi-plane Volumetric Mountain Valley Fog Ribbon (`.mistWhite`)
    if (wMist > 0.01 && uv.y > 0.34) {
        float2 fogP1 = float2(uv.x * 2.4 - t * 0.032, uv.y * 5.6);
        float2 fogP2 = float2(uv.x * 3.8 + t * 0.022, uv.y * 8.2 + 3.7);
        float fn1 = fbm3(fogP1 + float2(gradNoise2D(fogP1 * 0.7) * 0.55, 0.0));
        float fn2 = fbm2(fogP2);

        float rib1 = exp(-meadowSquare((uv.y - (0.50 + 0.024 * sin(uv.x * 5.2 + t * 0.18))) / 0.088)) * fn1;
        float rib2 = exp(-meadowSquare((uv.y - (0.67 + 0.020 * cos(uv.x * 4.4 - t * 0.15))) / 0.082)) * fn2;
        float rib3 = exp(-meadowSquare((uv.y - (0.85 + 0.016 * sin(uv.x * 6.0 + t * 0.22))) / 0.072)) * fn1;

        float harpClear = 1.0 - 0.65 * exp(-meadowSquare((uv.x - harpCenter) * aspect / (harpUnitV * 1.55))
                                          -meadowSquare((uv.y - (trebleBase - harpUnitV * 0.35)) / (harpUnitV * 1.05)));
        float mistAlpha = smoothstep(.34,.40,uv.y) * (rib1 * 0.50 + rib2 * 0.42 + rib3 * 0.26 * harpClear) * wMist * mix(0.76, 0.52, isNight);
        // Warm mist carries the last light of the valley.
        float duskWarmth = smoothstep(0.65, 0.96, p) * (1.0 - isNight);
        float3 duskGlow = srgbToLinear(float3(0.96, 0.76, 0.56));
        float3 mistTint = mix(valleyMistLin, mix(celHaloLin, celCoreLin, 0.45), 0.28 + duskWarmth * 0.22);
        mistTint = mix(mistTint, duskGlow, duskWarmth * 0.24);
        col = mix(col, mistTint, clamp(mistAlpha, 0.0, 0.66));
    }

    // B. Slanted veils of rain (`.rainBrown` & `.distantThunder`)
    if (wetness > 0.01) {
        float rainHaze = smoothstep(0.95, 0.20, uv.y) * wetness * mix(0.044, 0.029, isNight) * (1.0 - isOled * 0.7);
        col = mix(col, mix(skyHorizLin, valleyMistLin, 0.5), rainHaze);

        float slant = mix(-0.18, -0.32, clamp(wThunder / max(wetness, 0.01), 0.0, 1.0));
        float2 rUV = float2(uv.x * aspect - uv.y * slant, uv.y);

        // Subtle silver-glass backlit rain tint
        float3 rainCol = mix(celCoreLin, skyHorizLin, 0.35) * (1.0 + lightningPulse * 0.55);
        int maxLayers = (compact > 0.5) ? 2 : 3;
        for (int rl = 0; rl < maxLayers; ++rl) {
            float cols = (rl == 0) ? 38.0 : ((rl == 1) ? 62.0 : 94.0);
            float rows = (rl == 0) ? 3.0  : ((rl == 1) ? 4.4  : 6.4);
            float spd  = (rl == 0) ? 2.5  : ((rl == 1) ? 1.9  : 1.35);
            float fall = isPlaying > 0.01 ? (t * spd) : (float(rl) * 0.37);

            float2 g = float2(rUV.x * cols, rUV.y * rows - fall);
            float2 id = floor(g);
            float2 f = fract(g);
            float2 rnd = hash22(id + float2(float(rl) * 31.7, 13.1));

            float xPos = 0.18 + 0.64 * rnd.x;
            float dx = (f.x - xPos) / cols;

            // Hair-fine tapered silver rain thread -> delicate glistening droplet head!
            float dropHead = 0.34 + 0.62 * rnd.y;
            float dropLen = (rl == 0) ? 0.31 : ((rl == 1) ? 0.246 : 0.18);
            float localY = (dropHead - f.y) / dropLen;
            if (localY >= -0.02 && localY <= 1.02) {
                float taper = clamp(1.0 - localY, 0.0, 1.0);
                float headDot = exp(-meadowSquare(localY / 0.08)) * 0.38;
                float streakW = mix(0.00028, (rl == 0 ? 0.00078 : 0.00050), pow(taper, 0.75)) + pxY * 0.31;
                float streakMask = exp(-meadowSquare(dx / streakW))
                                 * smoothstep(1.0, 0.08, localY)
                                 * smoothstep(-0.02, 0.02, localY);
                float layerAlpha = (rl == 0) ? 0.21 : ((rl == 1) ? 0.137 : 0.089);
                float densityCut = (rl == 0) ? 0.48 : ((rl == 1) ? 0.38 : 0.30);
                float visible = step(densityCut, hash12(id + float2(5.1, float(rl) * 19.0)));
                col += rainCol * streakMask * (0.42 + 0.58 * taper + headDot) * layerAlpha * wetness * visible * mix(1.0, 0.80, isNight);
            }
        }
    }

    // C. Feathered Luminous Wind-Stream Silk Ribbons (`.breezePink` — soft billowing silk wisps, zero stiff laser wires!)
    if (wBreeze > 0.01 && compact < 0.5) {
        for (int wb = 0; wb < 3; ++wb) {
            float baseV = 0.44 + float(wb) * 0.125;
            float spd = 0.11 + float(wb) * 0.022;
            float centerU = fract((isPlaying > 0.01 ? t * spd : 0.0) + float(wb) * 0.33 + 0.16) * 1.35 - 0.18;
            float du = uv.x - centerU;
            float ribbonSpan = 0.21 + float(wb % 2) * 0.06;
            if (abs(du) < ribbonSpan) {
                float along = du / ribbonSpan;
                float curl = sin(uv.x * 5.2 + t * 0.92 + float(wb) * 1.9) * 0.034
                           + cos(uv.x * 10.4 - t * 0.68 + float(wb)) * 0.012;
                float dv = uv.y - (baseV + curl);
                float env = pow(max(1e-4, 1.0 - along * along), 2.35);
                float thickness = 0.0042 + 0.0058 * env;
                float ribbon = exp(-meadowSquare(dv / thickness)) * env;
                float halo = exp(-meadowSquare(dv / (thickness * 3.2))) * env * 0.22;
                float harpYield = 1.0 - 0.85 * exp(-meadowSquare((uv.x - harpCenter) * aspect / (harpUnitV * 1.65))
                                                  -meadowSquare((uv.y - (trebleBase - harpUnitV * 0.30)) / (harpUnitV * 0.98)));
                float3 windCol = mix(celCoreLin, skyHorizLin, 0.34);
                col += windCol * (ribbon * 0.095 + halo * 0.048) * harpYield * wBreeze * mix(1.0, 0.54, isNight) * (1.0 - isOled * 0.68) * oledZenithGate;
            }
        }
    }

    // D. Drifting Sunlit Dandelion / Seed Fluff Bokeh Motes (airy sunlit pollen, soft & unobtrusive)
    if (compact < 0.5 && isOled < 0.5) {
        float moteBoost = mix(0.34, 0.82, wBreeze) * (1.0 - wetness * 0.74);
        if (moteBoost > 0.05) {
            for (int mi = 0; mi < 10; ++mi) {
                float mf = float(mi);
                float2 mSeed = hash22(float2(mf * 3.17, 11.4));
                float spd = (0.028 + mSeed.x * 0.024) * (1.0 + wBreeze * 0.9);
                float mu = fract(mSeed.x + (isPlaying > 0.01 ? t * spd : 0.0)) * 1.12 - 0.06;
                float mv = 0.42 + mSeed.y * 0.34 + sin(t * (0.7 + mSeed.y * 0.5) + mf * 2.1) * 0.025;
                float2 dm = (uv - float2(mu, mv)) * float2(aspect, 1.0);
                float d = length(dm);
                float r = 0.0020 + mSeed.y * 0.0020;
                float bokeh = exp(-meadowSquare(d / (r * 2.5))) * 0.26 + exp(-meadowSquare(d / r)) * 0.54;
                col += mix(celCoreLin, celHaloLin, 0.36) * bokeh * moteBoost * mix(0.44, 0.28, isNight);
            }
        }
    }

    // E. Dusk & Nocturnal Meadow Fireflies
    if (u.fireflyIntensity > 0.02 && compact < 0.5 && uv.y > 0.52) {
        for (int fi = 0; fi < 9; ++fi) {
            float ff = float(fi);
            float2 fSeed = hash22(float2(ff * 7.31, 41.9));
            float fu0 = 0.09 + ff * 0.098 + (fSeed.x - 0.5) * 0.04;
            float liftV = 0.045 + fSeed.y * 0.095;
            float fu = fu0 + isPlaying * sin(t * (0.65 + fSeed.x * 0.35) + ff * 1.9) * 0.022;
            float fv = foreMeadowV(fu) - liftV + isPlaying * cos(t * (0.55 + fSeed.y * 0.30) + ff * 2.3) * 0.016;
            float pulse = mix(0.75, 0.38 + 0.62 * (0.5 + 0.5 * sin(t * 1.45 + ff * 2.4)), isPlaying);
            float d = length((uv - float2(fu, fv)) * float2(aspect, 1.0));
            float halo = exp(-meadowSquare(d / 0.014)) * 0.34;
            float core = exp(-meadowSquare(d / 0.0030)) * 1.05;
            float3 ffCol = mix(celHaloLin, celCoreLin, 0.55);
            col += ffCol * (halo + core) * u.fireflyIntensity * pulse * (1.0 - wetness * 0.55);
        }
    }

    // =========================================================================
    // 11. SUBTLE ARTISTIC VIGNETTE + FILMIC TONEMAP + SUB-LSB DITHER
    // =========================================================================
    if (isOled < 0.5) {
        float2 vigUV = (uv - 0.5) * float2(1.0, 0.92);
        float vig = 1.0 - dot(vigUV, vigUV) * mix(0.12, 0.22, isNight);
        col *= clamp(vig, 0.82, 1.0);
    } else {
        // Guarantee strictly #000000 top zenith band on OLED Amber
        col *= oledZenithGate;
    }

    float3 mapped = filmicToneMap(col);
    float3 srgb = linearToSrgb(mapped);

    if (max(srgb.r, max(srgb.g, srgb.b)) > 0.0015) {
        srgb = clamp(srgb + triangularIGN(fragCoord), 0.0, 1.0);
    }

    return float4(srgb, 1.0);
}

#include "MeadowConcert.h"
#include "StarLoom.h"
#include "HarmonicHouse.h"
#include "LakePavilion.h"
#include "ScoreFlight.h"
#include "FieldRibbon.h"
#include "FieldRelics.h"
