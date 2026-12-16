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
    // weatherB: x=kilnOvertone(sea), y=mistWhite, z=mieBlink(0..1), w=mouBlink(0..1)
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

// MARK: - 3D Signed Distance Field Primitives & Operations

static inline float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

static inline float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

static inline float sdSphere(float3 p, float r) {
    return length(p) - r;
}

static inline float sdEllipsoid(float3 p, float3 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

static inline float sdCapsule(float3 p, float3 a, float3 b, float ra, float rb) {
    float3 pa = p - a;
    float3 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
    return length(pa - ba * h) - mix(ra, rb, h);
}

static inline float sdCurvedHorn(float3 p, float3 p0, float3 p1, float3 p2, float r0, float r1) {
    float d = 1e5;
    float3 prev = p0;
    float prevR = r0;
    const int SEGS = 8;
    for (int i = 1; i <= SEGS; ++i) {
        float t = float(i) / float(SEGS);
        float omt = 1.0 - t;
        float3 cur = omt * omt * p0 + 2.0 * omt * t * p1 + t * t * p2;
        float curR = mix(r0, r1, pow(t, 0.85));
        d = min(d, sdCapsule(p, prev, cur, prevR, curR));
        prev = cur;
        prevR = curR;
    }
    return d;
}

// MARK: - Sculpted 3D Dehua Porcelain "Mie" (Sheep) & Deep Indigo Kiln-Glaze "Mou" (Cow) SDF

struct DuoHit {
    float dist;
    int matID;     // 1=MieWool, 2=MieFace, 3=InnerEar, 4=MieHorn, 5=MouBody, 6=MouMuzzle, 7=MouHorn, 8=MouEar
    float3 localP;
};

static inline DuoHit evalMieSDF(float3 p, float breath) {
    float3 q = p;
    q.y -= breath * 0.022;
    q.x /= (1.0 + breath * 0.011);
    q.y /= (1.0 - breath * 0.011);

    // A slight inward turn lets each face look toward the other.
    q.xz = float2(.994*q.x-.109*q.z, .109*q.x+.994*q.z);
    float3 side = float3(abs(q.x),q.y,q.z);

    // 1. Plump, softly rounded Dehua porcelain cloud-sheep body (round serene dome, NO pointy peak!)

    float core = sdEllipsoid(q - float3(0.,-.045,-.016),float3(.49,.409,.425));
    float crown = sdSphere(q - float3(0.,.331,.051),.212);
    float tuft = sdSphere(side - float3(.262,.261,.038),.202);
    float flank = sdSphere(side - float3(.367,.054,.0),.208);
    float cheek = sdSphere(side - float3(.343,-.147,.064),.216);
    float chin = sdSphere(side - float3(.191,-.232,.073),.216);
    float fringeL = sdEllipsoid(q-float3(-.124,.267,.248),float3(.161,.145,.151));
    float fringeR = sdEllipsoid(q-float3(.131,.276,.252),float3(.161,.141,.153));
    float fringe = smin(fringeL,fringeR,.049);
    float dWool = smin(core,crown,.057);
    dWool = smin(dWool,tuft,.050);
    dWool = smin(dWool,flank,.056);
    dWool = smin(dWool,cheek,.068);
    dWool = smin(dWool,chin,.086);
    dWool = smin(dWool,fringe,.057);

    // Soft cushioned base stays strictly anchored to meadow plane p.y = -0.44 while upper body breathes gently
    dWool = smax(dWool, -(p.y + 0.44), 0.15);

    // 2. Smooth satin porcelain face nestled cleanly into front wool (graceful seamless blend, zero awkward lower bulge!)
    float dFace = sdEllipsoid(q - float3(0.,-.034,.207),float3(.381,.294,.295));
    float dBody = smin(dWool,dFace,.039);

    // 3. Cute clearly visible tucked drooping porcelain ears below the golden horns
    float3 pe = float3(abs(q.x), q.y, q.z) - float3(.522,.107,.159);
    float csE = 0.85, snE = 0.52;
    float2 earXY = float2(csE * pe.x - snE * pe.y, snE * pe.x + csE * pe.y);
    float3 peRot = float3(earXY.x, earXY.y, pe.z);
    float dEar = sdEllipsoid(peRot, float3(0.165, 0.088, 0.078));
    float dInnerEar = sdEllipsoid(peRot - float3(0.01, -0.004, 0.050), float3(0.105, 0.050, 0.042));
    float dEarFinal = smax(dEar, -dInnerEar * .61, .018);

    // 4. Iconic warm honey-gold curved arched horns matching AppIcon-Light.png!
    float3 ph = float3(abs(q.x), q.y, q.z);
    // Every capsule centre lies in the Bezier control hull, and its
    // radius is at most the root radius. Only march the eight segments
    // if this conservative bound can beat the nearer body or ear.
    float3 gap = max(0.,max(float3(.224,.252,.171)-ph,ph-float3(.548,.596,.19)));
    float dHorn = min(dBody,dEarFinal);
    float reach = max(0.,dHorn)+.07601;
    if (dot(gap,gap)<=reach*reach) {
        dHorn = sdCurvedHorn(
            ph,
            float3(.224,.365,.171),
            float3(.485,.596,.185),
            float3(.548,.252,.190),
            0.076,
            0.044
        );
    }

    DuoHit hit;
    hit.dist = dBody;
    hit.matID = (dFace < dWool + 0.018 && q.z > 0.14 && q.y < 0.23 && q.y > -0.28) ? 2 : 1;
    hit.localP = q;

    if (dEarFinal < hit.dist) {
        hit.dist = dEarFinal;
        hit.matID = (dInnerEar < .024 && peRot.z > 0.0) ? 3 : 1;
    }
    if (dHorn < hit.dist) {
        hit.dist = dHorn;
        hit.matID = 4;
    }
    return hit;
}

static inline DuoHit evalMouSDF(float3 p, float breath) {
    float3 q = p;
    q.y -= breath * 0.018;
    q.x /= (1.0 + breath * 0.009);
    q.y /= (1.0 - breath * 0.009);

    q.xz = float2(.994*q.x+.109*q.z, -.109*q.x+.994*q.z);

    // 1. Iconic plump deep slate-indigo kiln-glazed dome body (anchored cleanly on meadow plane p.y = -0.47)
    float dBody = sdEllipsoid(q - float3(0.0, 0.00, 0.0), float3(0.58, 0.49, 0.50));
    dBody = smax(dBody, -(p.y + 0.47), 0.16);

    // 2. Sculpted satin ivory-porcelain muzzle pillow
    float dMuzzle = sdEllipsoid(q - float3(0.0, -0.14, 0.34), float3(.314,.179,.229));
    float dMerged = smin(dBody, dMuzzle, 0.045);

    // 3. Soft tucked glazed ceramic ears
    float3 pe = float3(abs(q.x), q.y, q.z) - float3(.552,.159,.053);
    float csE = 0.89, snE = 0.45;
    float2 earXY = float2(csE * pe.x - snE * pe.y, snE * pe.x + csE * pe.y);
    float3 peRot = float3(earXY.x, earXY.y, pe.z);
    float dEar = sdEllipsoid(peRot, float3(0.155, 0.078, 0.072));
    float dInnerEar = sdEllipsoid(peRot - float3(0.01, -0.004, 0.048), float3(0.090, 0.040, 0.035));
    float dEarFinal = smax(dEar, -dInnerEar * .61, .018);

    // 4. Signature upturned slender ivory-porcelain crescent horns
    float3 ph = float3(abs(q.x), q.y, q.z);
    // Every capsule centre lies in the Bezier control hull, and its
    // radius is at most the root radius. Only march the eight segments
    // if this conservative bound can beat the nearer body or ear.
    float3 gap = max(0.,max(float3(.24,.41,.04)-ph,ph-float3(.58,.77,.11)));
    float dHorn = min(dMerged,dEarFinal);
    float reach = max(0.,dHorn)+.05601;
    if (dot(gap,gap)<=reach*reach) {
        dHorn = sdCurvedHorn(
            ph,
            float3(0.24, 0.41, 0.04),
            float3(0.49, 0.50, 0.07),
            float3(0.58, 0.77, 0.11),
            0.056,
            0.017
        );
    }

    DuoHit hit;
    hit.dist = dMerged;
    hit.matID = (dMuzzle < dBody + 0.014 && q.z > 0.22 && q.y < 0.05) ? 6 : 5;
    hit.localP = q;

    if (dEarFinal < hit.dist) {
        hit.dist = dEarFinal;
        hit.matID = (dInnerEar < .022 && peRot.z > 0.0) ? 3 : 8;
    }
    if (dHorn < hit.dist) {
        hit.dist = dHorn;
        hit.matID = 7;
    }
    return hit;
}

static inline float3 calcMieNormal(float3 p, float breath) {
    const float h = 0.0022;
    const float2 k = float2(1.0, -1.0);
    return normalize(
        k.xyy * evalMieSDF(p + k.xyy * h, breath).dist +
        k.yyx * evalMieSDF(p + k.yyx * h, breath).dist +
        k.yxy * evalMieSDF(p + k.yxy * h, breath).dist +
        k.xxx * evalMieSDF(p + k.xxx * h, breath).dist
    );
}

static inline float3 calcMouNormal(float3 p, float breath) {
    const float h = 0.0022;
    const float2 k = float2(1.0, -1.0);
    return normalize(
        k.xyy * evalMouSDF(p + k.xyy * h, breath).dist +
        k.yyx * evalMouSDF(p + k.yyx * h, breath).dist +
        k.yxy * evalMouSDF(p + k.yxy * h, breath).dist +
        k.xxx * evalMouSDF(p + k.xxx * h, breath).dist
    );
}

static inline float calcMieAO(float3 p, float3 n, float breath) {
    const float h = 0.065;
    float d = evalMieSDF(p + n * h, breath).dist;
    return clamp(1.0 - max(0.0, h - d) * 5.2, 0.45, 1.0);
}

static inline float calcMouAO(float3 p, float3 n, float breath) {
    const float h = 0.065;
    float d = evalMouSDF(p + n * h, breath).dist;
    return clamp(1.0 - max(0.0, h - d) * 5.2, 0.45, 1.0);
}

static inline float sdArc2D(float2 p, float r, float halfAngle) {
    p.x = abs(p.x);
    float2 sc = float2(sin(halfAngle), cos(halfAngle));
    return (sc.y * p.x > sc.x * p.y)
        ? length(p - sc * r)
        : abs(length(p) - r);
}

// Unified PBR Ceramic / Dehua Porcelain Shading
static inline float3 shadePorcelainCharacter(
    int matID,
    float3 localP,
    float3 N,
    float3 V,
    float3 L,
    float ao,
    float blink,
    float isNight,
    float isOled,
    float wetness,
    float3 skyZenithLin,
    float3 skyHorizonLin,
    float3 celCoreLin,
    float3 celHaloLin,
    float3 meadowBounceLin,
    float lightningPulse
) {
    float3 albedo;
    float roughness = 0.26;
    float clearcoat = 0.78;
    float sssAmount = 0.34;
    float3 sssTint = srgbToLinear(float3(1.0, 0.90, 0.76));

    if (matID == 1) {
        // Dehua White-Celadon Porcelain Wool ("德化白瓷", creamy ivory porcelain with rich 3D shading, zero clipping)
        albedo = srgbToLinear(mix(float3(0.925, 0.945, 0.915), float3(0.78, 0.855, 0.835), isNight * 0.45));
        roughness = 0.30;
        clearcoat = 0.54;
        sssAmount = 0.40;
    } else if (matID == 2) {
        // Mie Satin Porcelain Face
        albedo = srgbToLinear(mix(float3(.988,.914,.804),float3(.796,.816,.838), isNight * 0.45));
        roughness = 0.28;
        clearcoat = 0.46;
        sssAmount = 0.36;
    } else if (matID == 3) {
        // Translucent Rose-Porcelain Inner Ear
        albedo = srgbToLinear(mix(float3(0.89, 0.71, 0.67), float3(0.64, 0.51, 0.51), isNight * 0.48));
        roughness = 0.34;
        clearcoat = 0.38;
        sssAmount = 0.45;
        sssTint = srgbToLinear(float3(1.0, 0.74, 0.68));
    } else if (matID == 4) {
        // Mie Warm Honey-Gold Ceramic Horns (AppIcon-Light/Dark warm amber glaze)
        albedo = srgbToLinear(float3(0.89, 0.61, 0.27));
        roughness = 0.22;
        clearcoat = 0.72;
        sssAmount = 0.24;
        sssTint = srgbToLinear(float3(1.0, 0.78, 0.42));
    } else if (matID == 5 || matID == 8) {
        // Mou Deep Slate-Indigo Kiln-Glaze Ceramic ("青花霁蓝窑变瓷")
        float zenithGrad = smoothstep(-0.45, 0.48, localP.y);
        float3 botHex = srgbToLinear(float3(.064,.126,.229));
        float3 topHex = srgbToLinear(float3(.232,.372,.554));
        albedo = mix(botHex, topHex, zenithGrad);
        roughness = 0.24;
        clearcoat = 0.58;
        sssAmount = 0.10;
        sssTint = srgbToLinear(float3(0.55, 0.78, 0.88));
    } else if (matID == 6) {
        // Mou Luminous Milk-Porcelain Muzzle
        albedo = srgbToLinear(mix(float3(.959,.873,.742), float3(.84,.816,.766), isNight * 0.45));
        roughness = 0.28;
        clearcoat = 0.44;
        sssAmount = 0.32;
    } else {
        // Mou Slender Ivory-Porcelain Crescent Horns (matID == 7)
        albedo = srgbToLinear(float3(.964,.952,.89));
        roughness = 0.22;
        clearcoat = 0.56;
        sssAmount = 0.26;
    }

    // OLED Amber harmonic palette override
    if (isOled > 0.5) {
        float lum = dot(albedo, float3(0.2126, 0.7152, 0.0722));
        float3 warmAmber = srgbToLinear(float3(0.86, 0.58, 0.25));
        float3 deepAmber = srgbToLinear(float3(0.24, 0.14, 0.06));
        albedo = mix(deepAmber, warmAmber, clamp(lum * 1.15, 0.0, 1.0));
        if (matID == 5 || matID == 8) {
            albedo *= 0.60;
        }
    }

    bool isEyePixel = false;
    bool isMieFace = matID == 2;
    bool isMouFace = matID == 5 || matID == 6;
    if ((isMieFace || isMouFace) && localP.z>.19) {
        float2 pt = localP.xy;
        float2 anchor = isMieFace ? float2(.153,.013) : float2(.192,.132);
        float2 ep = float2(abs(pt.x),pt.y)-anchor;
        float2 cheekPos = isMieFace ? float2(.226,-.070) : float2(.318,.019);
        float2 cheek = (float2(abs(pt.x),pt.y)-cheekPos)/float2(.080,.044);
        float blush = exp(-dot(cheek,cheek)*.89) * mix(.77,.45,isNight) * (1.-isOled*.83);
        float3 rose = isMieFace ? float3(1.,.338,.291) : float3(.71,.238,.185);
        albedo = mix(albedo,rose,blush);
        if (blink < .38) {
            float smile = sdArc2D(float2(ep.x,ep.y+.033),.057,.98);
            float line = 1.-smoothstep(.009,.021,smile);
            albedo = mix(albedo,isMieFace?float3(.009,.017,.018):float3(.85,.804,.62),line);
        } else {
            float2 pupil = float2(pt.x - sign(pt.x)*anchor.x,pt.y-anchor.y);
            pupil.y /= max(.38,blink)*1.115;
            float radius = length(pupil);
            float iris = 1.-smoothstep(.055,.069,radius);
            if (radius<.084) {
                float edge = 1.-smoothstep(.061,.080,radius);
                if (isMouFace) albedo = mix(albedo,float3(.846,.768,.604),edge*.79);
                float3 eye = mix(float3(.004,.007,.012),float3(.067,.048,.038),smoothstep(.0,.06,-pupil.y));
                albedo = mix(albedo,eye,iris);
                isEyePixel = iris>.66;
                float catchlight = 1.-smoothstep(.012,.024,length(pupil-float2(-.018,.022)));
                float reflected = 1.-smoothstep(.002,.012,length(pupil-float2(.021,-.022)));
                if (catchlight>.012 || reflected>.012) {
                    float3 inlay = mix(float3(1.05),celCoreLin,isOled);
                    float3 glass = mix(float3(.009,.018,.026),inlay,max(catchlight,reflected*.46));
                    return glass;
                }
            }
        }
        if (isMieFace) {
            float d = sdArc2D(float2(pt.x,-(pt.y+.046)),.058,.892);
            float line = 1.-smoothstep(.009,.019,d);
            albedo = mix(albedo,float3(.031,.041,.048),line);
        } else if (matID==6) {
            float2 np = float2(abs(pt.x)-.101,pt.y+.118)/float2(.030,.039);
            float nostril = 1.-smoothstep(.62,1.16,length(np));
            albedo = mix(albedo,float3(.073,.047,.044),nostril*.9);
            float d = sdArc2D(float2(pt.x,-(pt.y+.157)),.064,.85);
            albedo = mix(albedo,float3(.070,.061,.049),1.-smoothstep(.009,.020,d));
        }
    }

    roughness = mix(roughness, roughness * 0.62, wetness * 0.7);
    clearcoat = clamp(clearcoat + wetness * 0.18, 0.0, 0.92);

    // 1. Energy-Conserving Wrapped Diffuse Key Light from live Sun / Moon
    float NdotL = dot(N, L);
    float wrapDiff = clamp((NdotL + 0.40) / 1.40, 0.0, 1.0);
    float3 keyColor = mix(celCoreLin, celHaloLin, 0.22) * mix(0.84, 0.66, isNight) * (1.0 - isOled * 0.22);
    keyColor += srgbToLinear(float3(1.0, 0.76, 0.46)) * lightningPulse * 0.40;

    // 2. Warm Porcelain Subsurface Scattering
    float sssBack = pow(clamp(dot(V, -L) * 0.5 + 0.5, 0.0, 1.0), 2.2) * (1.0 - abs(NdotL)) * 0.52;
    float sssWrap = smoothstep(-0.45, 0.45, NdotL) * (1.0 - smoothstep(0.05, 0.85, NdotL));
    float3 sss = sssTint * keyColor * (sssWrap * 0.20 + sssBack * 0.18) * sssAmount;

    // 3. Hemisphere Environment Ambient (Sky overhead + Lush Meadow bounce underneath)
    float up = N.y * 0.5 + 0.5;
    float3 skyAmb = mix(skyHorizonLin, skyZenithLin, 0.42);
    float3 ambient = mix(meadowBounceLin * 0.68, skyAmb * 0.76 + float3(0.035), up) * mix(0.49, 0.38, isNight);
    if (isOled > 0.5) {
        ambient = srgbToLinear(float3(0.18, 0.11, 0.04)) * mix(0.28, 0.55, up);
    }

    // 4. Dual-Lobe Ceramic Clearcoat Specular + Schlick Fresnel Sky Reflection
    float3 H = normalize(L + V);
    float NdotV = clamp(dot(N, V), 0.001, 1.0);
    float NdotH = clamp(dot(N, H), 0.0, 1.0);

    float fresnel = 0.045 + 0.955 * pow(1.0 - NdotV, 4.2);
    float specBroad = pow(NdotH, mix(14.0, 48.0, 1.0 - roughness)) * (0.12 + clearcoat * 0.10);
    float specSharp = pow(NdotH, mix(68.0, 190.0, clamp(clearcoat, 0.0, 1.0))) * (0.17 * clearcoat);

    float3 Lsky = normalize(float3(-0.48, 0.72, 0.50));
    float3 Hsky = normalize(Lsky + V);
    float skyGlaze = pow(clamp(dot(N, Hsky), 0.0, 1.0), 28.0) * clearcoat * mix(0.09, 0.09, isNight);

    float3 R = reflect(-V, N);
    float3 envRefl = mix(meadowBounceLin * 0.45, mix(skyHorizonLin, celCoreLin, 0.35), smoothstep(-0.15, 0.65, R.y));
    if (isOled > 0.5) {
        envRefl = srgbToLinear(float3(0.82, 0.52, 0.18)) * smoothstep(0.0, 0.75, R.y) * 0.38;
    }

    float3 specColor = keyColor * (specBroad + specSharp) + mix(skyZenithLin, float3(1.0), 0.55) * skyGlaze * (1.0 - isOled * 0.65);
    if (isEyePixel) specColor *= .05;

    // 5. Delicate Back-Rim Light
    float rim = pow(1.0 - NdotV, 3.0) * smoothstep(-0.35, 0.65, dot(N, normalize(float3(L.x, 0.65, -0.35))));
    float3 rimLight = mix(celCoreLin, skyHorizonLin, 0.30) * rim * mix(0.18, 0.28, isNight) * (1.0 - isOled * 0.45);

    float3 col = albedo * (ambient * ao + keyColor * wrapDiff * mix(0.76, 1.0, ao))
               + sss * ao
               + specColor * mix(0.68, 1.0, ao)
               + envRefl * fresnel * clearcoat * mix(0.19, 0.26, isNight) * ao
               + rimLight;

    // Gentle soft-shoulder porcelain highlight compression preventing clipped flat white without muddying ivory tones
    col = max(col, float3(0.0));
    col = col / (1.0 + col * 0.08);
    return col;
}

// Raymarch Mie or Mou inside tight bounding box with silky sub-pixel silhouette AA
static inline float4 raymarchCharacter(
    bool isMie,
    float2 screenUV,
    float2 charAnchorUV,
    float unitV,
    float aspect,
    float breath,
    float blink,
    float2 celestialUV,
    float isNight,
    float isOled,
    float wetness,
    float3 skyZenithLin,
    float3 skyHorizonLin,
    float3 celCoreLin,
    float3 celHaloLin,
    float3 meadowBounceLin,
    float lightningPulse
) {
    float2 dIso = (screenUV - charAnchorUV) * float2(aspect, 1.0);
    float2 localXY = float2(dIso.x, -dIso.y) / max(unitV * 0.92, 1e-4);

    float pixel = clamp(fwidth(screenUV.y) * 1.34 / max(unitV,.01),.002,.063);
    float maxRadius = isMie ? .756 : .808;
    if (abs(localXY.x) > maxRadius || localXY.y < -0.68 || localXY.y > (isMie ? 0.78 : 0.98)) {
        return float4(0.0);
    }

    float3 ro = float3(localXY.x * 0.88, localXY.y * 0.88 + 0.08, 3.2);
    float3 rd = normalize(float3(localXY.x * 0.12, localXY.y * 0.12 - 0.05, -1.0));

    // Analytical bounding-sphere reject before raymarching (zero wasted march steps outside silhouette sphere)
    float bSph = dot(ro, rd);
    float cSph = dot(ro, ro) - (isMie ? 0.92 : 1.04);
    float discSph = bSph * bSph - cSph;
    if (discSph < 0.0) return float4(0.0);
    float sqrtDisc = sqrt(discSph);

    float t = max(1.65, -bSph - sqrtDisc);
    float tMax = min(4.65, -bSph + sqrtDisc);
    float hitT = -1.0;
    float nearest = pixel*.78;
    int hitMat = 0;
    float3 hitLocalP = float3(0.0);

    for (int i = 0; i < 30; ++i) {
        float3 p = ro + rd * t;
        DuoHit h = isMie ? evalMieSDF(p, breath) : evalMouSDF(p, breath);
        if (h.dist < nearest) {
            nearest = h.dist;
            hitT = t;
            hitMat = h.matID;
            hitLocalP = h.localP;
        }
        if (h.dist < .00135) break;
        t += h.dist * 0.95;
        if (t > tMax) break;
    }

    if (hitT < 0.0) {
        return float4(0.0);
    }

    float3 hitP = ro + rd * hitT;
    float3 N = isMie ? calcMieNormal(hitP, breath) : calcMouNormal(hitP, breath);
    float ao = isMie ? calcMieAO(hitP, N, breath) : calcMouAO(hitP, N, breath);

    float2 celOff = (celestialUV - charAnchorUV) * float2(aspect, 1.0);
    float3 L = normalize(float3(
        clamp(celOff.x * 1.45, -0.85, 0.85),
        clamp(-celOff.y * 1.25 + 0.35, 0.25, 0.95),
        0.72
    ));

    float3 shaded = shadePorcelainCharacter(
        hitMat, hitLocalP, N, -rd, L, ao, blink,
        isNight, isOled, wetness,
        skyZenithLin, skyHorizonLin, celCoreLin, celHaloLin, meadowBounceLin, lightningPulse
    );

    // For grazing rays fade the closest approach over one pixel. A direct
    // intersection estimates the distance inside the edge from its normal.
    float facing = saturate(dot(N,-rd));
    float signedEdge = nearest<.00135 ? -.205*facing*facing : nearest;
    float alpha = 1.-smoothstep(-.53*pixel,.69*pixel,signedEdge);
    return float4(shaded, alpha);
}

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

// MARK: - Meadow, bay and porcelain figures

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
    float mieBlink = u.weatherB.z;
    float mouBlink = u.weatherB.w;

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

    // Keep both figures in frame in the portrait print and square cover.
    float duoUnitV = min(.209*aspect, .174) * (compact > .5 ? 1.10 : 1.0);
    float duoAnchorU = mix(0.62, 0.698, smoothstep(0.55, 1.38, aspect));
    float sepIso = duoUnitV * 1.095;
    float mieU = duoAnchorU - (sepIso * 0.52) / aspect;
    float mouU = duoAnchorU + (sepIso * 0.48) / aspect;
    // Character seating directly on the knoll crest + exact analytical raymarched belly-bottom coordinates
    float mieGroundV = foreMeadowV(mieU) + duoUnitV * .425;
    float mouGroundV = foreMeadowV(mouU) + duoUnitV * .43;
    float2 mieCenterUV = float2(mieU, mieGroundV - duoUnitV * 0.305);
    float2 mouCenterUV = float2(mouU, mouGroundV - duoUnitV * 0.340);
    // Exact screen-space UV y of Mie (p.y = -0.44) & Mou (p.y = -0.47) bottom rims -> zero floating gap!
    float mieBottomV = mieCenterUV.y + duoUnitV * 0.246;
    float mouBottomV = mouCenterUV.y + duoUnitV * 0.278;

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
            float skirt = saturate((abs(uv.x-duoAnchorU)*aspect/duoUnitV-1.07)*2.4);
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
        float2 duoCenterUV = float2((mieU + mouU) * 0.5, min(mieBottomV, mouBottomV) - duoUnitV * 0.36);
        float duoD = length((uv - duoCenterUV) * float2(aspect, 1.0));
        float breathWave = 0.88 + 0.12 * sin(t * 1.35);
        float auraGlow = exp(-meadowSquare(duoD / (duoUnitV * (1.35 + audio * 0.26) * breathWave))) * mix(.062,.048,isNight) * isPlaying;
        float3 warmBreathCol = mix(celHaloLin, celCoreLin, 0.52);
        col += warmBreathCol * auraGlow * (1.0 - isOled * 0.45);

        if (compact < 0.5) {
            for (int ri = 0; ri < 2; ++ri) {
                float prog = fract(t * 0.24 + float(ri) * 0.5);
                float rad = duoUnitV * (0.72 + prog * (0.92 + audio * 0.22));
                // Broad gossamer Gaussian feathering (0.095*duoUnitV) -> soft dissolving breath mist instead of thin wireframe arc!
                float ringMask = exp(-meadowSquare((duoD - rad) / (duoUnitV * 0.095)));
                float upperArc = smoothstep(0.08, -0.08, uv.y - duoCenterUV.y);
                float fade = sin(prog * 3.14159265) * (1.0 - prog * 0.58) * isPlaying;
                col += warmBreathCol * ringMask * upperArc * fade * mix(0.068, 0.052, isNight) * (1.0 - isOled * 0.40);
            }
        }
    }

    if (uv.y>foreV-.05 && uv.y<foreV+.14) {
        // Shadows are applied after the individual blades so the ground stays in contact.
        // (a) Tight dark belly-contact AO crease directly hugging their true visual bottom rims
        float2 aoMie = float2((uv.x - mieU) * aspect / (duoUnitV * 0.47), (uv.y - (mieBottomV - duoUnitV * 0.026)) / (duoUnitV * 0.087));
        float2 aoMou = float2((uv.x - mouU) * aspect / (duoUnitV * 0.48), (uv.y - (mouBottomV - duoUnitV * 0.004)) / (duoUnitV * 0.068));
        float contactAO = max(exp(-dot(aoMie, aoMie) * 1.55), exp(-dot(aoMou, aoMou) * 1.55));

        // (b) Softer wider cast meadow shadow shifted subtly opposite the live sun
        float castShiftX = clamp(-(celUV.x - duoAnchorU) * duoUnitV * 0.22, -0.025, 0.025);
        float2 castMie = float2((uv.x - (mieU + castShiftX)) * aspect / (duoUnitV * 0.56), (uv.y - (mieBottomV + duoUnitV * 0.022)) / (duoUnitV * 0.115));
        float2 castMou = float2((uv.x - (mouU + castShiftX)) * aspect / (duoUnitV * 0.62), (uv.y - (mouBottomV + duoUnitV * 0.024)) / (duoUnitV * 0.125));
        float castShadow = max(exp(-dot(castMie, castMie) * 1.35), exp(-dot(castMou, castMou) * 1.35));

        float combinedShadow = clamp(
            contactAO * mix(.72, .75, isNight) + castShadow * mix(.41, .45, isNight) * (1.0 - contactAO * 0.55),
            0.0, 0.78
        );
        col *= 1.-combinedShadow;
    }

    // =========================================================================
    // 8. Mie and Mou
    // =========================================================================
    float mieBreath = isPlaying * sin(t * 2.05) + (1.0 - isPlaying) * sin(t * 0.85) * 0.25;
    float mouBreath = isPlaying * sin(t * 1.58 + 1.15) + (1.0 - isPlaying) * sin(t * 0.70 + 1.1) * 0.25;

    float3 meadowBounce = mix(foreMdwLin, midRimLin, 0.38);
    // Preserve calibrated daytime porcelain exposure; kiss Mie & Mou's sunlit rim with peach-rose alpenglow at Golden Hour!
    float3 duoSkyZenith = mix(skyZenithLin, srgbToLinear(float3(0.28, 0.56, 0.70)), 0.14 * dayClarity);
    float3 duoHalo = mix(celHaloLin, srgbToLinear(float3(1.0, 0.72, 0.50)), duskGold * 0.36);

    float4 mouRGBA = raymarchCharacter(
        false, uv, mouCenterUV, duoUnitV * 1.05, aspect,
        mouBreath, mouBlink, celUV, isNight, isOled, wetness,
        duoSkyZenith, skyHorizLin, celCoreLin, duoHalo, meadowBounce, lightningPulse
    );
    if (mouRGBA.a > 0.001) {
        col = mix(col, mouRGBA.rgb, mouRGBA.a);
    }

    float4 mieRGBA = raymarchCharacter(
        true, uv, mieCenterUV, duoUnitV * 0.96, aspect,
        mieBreath, mieBlink, celUV, isNight, isOled, wetness,
        duoSkyZenith, skyHorizLin, celCoreLin, duoHalo, meadowBounce, lightningPulse
    );
    if (mieRGBA.a > 0.001) {
        col = mix(col, mieRGBA.rgb, mieRGBA.a);
    }

    // A few tips cross the contact line, leaving both faces undisturbed.
    float nearSeat = abs((uv.x-duoAnchorU)*aspect)/duoUnitV;
    if (compact<.5 && nearSeat<1.24 && abs(uv.y-mieBottomV)<duoUnitV*.30) {
        float base = mix(mieBottomV,mouBottomV,smoothstep(mieU,mouU,uv.x));
        float h = (uv.y-base) / duoUnitV;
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

    // 9. Blades at the very front catch a trace of light beside the duo.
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

        float duoClear = 1.0 - 0.65 * exp(-meadowSquare((uv.x - duoAnchorU) * aspect / (duoUnitV * 1.55))
                                          -meadowSquare((uv.y - (mieGroundV - duoUnitV * 0.35)) / (duoUnitV * 1.05)));
        float mistAlpha = smoothstep(.34,.40,uv.y) * (rib1 * 0.50 + rib2 * 0.42 + rib3 * 0.26 * duoClear) * wMist * mix(0.76, 0.52, isNight);
        // Warm horizon-kissed porcelain mist (absorbs golden dusk glow beautifully!)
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
                float duoYield = 1.0 - 0.85 * exp(-meadowSquare((uv.x - duoAnchorU) * aspect / (duoUnitV * 1.65))
                                                  -meadowSquare((uv.y - (mieBottomV - duoUnitV * 0.30)) / (duoUnitV * 0.98)));
                float3 windCol = mix(celCoreLin, skyHorizLin, 0.34);
                col += windCol * (ribbon * 0.095 + halo * 0.048) * duoYield * wBreeze * mix(1.0, 0.54, isNight) * (1.0 - isOled * 0.68) * oledZenithGate;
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
