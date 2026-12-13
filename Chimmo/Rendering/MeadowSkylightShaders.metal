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

static inline float2 grad2(float2 ip) {
    float a = hash12(ip) * 6.28318530718;
    return float2(cos(a), sin(a));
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

static inline float fbm5(float2 p) {
    const float2x2 rot = float2x2(0.80, -0.60, 0.60, 0.80);
    float sum = 0.0;
    float amp = 0.51;
    for (int i = 0; i < 5; ++i) {
        sum += amp * gradNoise2D(p);
        p = rot * p * 2.02 + float2(13.7, 29.3);
        amp *= 0.49;
    }
    return sum;
}

// MARK: - Analytical Multi-Plane Prairie Ridge Geometry (Matching MeadowSkylightScene + Natural Alpine Relief)

static inline float farMountainV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.505 - 0.068 * sin(x * 3.14159265 * 1.18 + 0.18) - 0.026 * cos(x * 3.14159265 * 2.6 - 0.5);
    float detail = (gradNoise2D(float2(x * 6.8 + 1.3, 2.1)) - 0.5) * 0.036
                 + (gradNoise2D(float2(x * 15.0 + 4.7, 5.4)) - 0.5) * 0.012;
    return base + detail;
}

static inline float midHillV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.648 - 0.070 * sin(x * 3.14159265 * 0.92 - 0.25) + 0.022 * sin(x * 3.14159265 * 2.1 + 0.4);
    float detail = (gradNoise2D(float2(x * 4.2 + 2.8, 1.7)) - 0.5) * 0.013;
    return base + detail;
}

static inline float foothillV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.48 * farMountainV(x) + 0.52 * midHillV(x) + 0.012 * sin(x * 3.14159265 * 2.6 + 0.7);
    float detail = (gradNoise2D(float2(x * 5.8 + 3.4, 8.2)) - 0.5) * 0.014;
    return base + detail;
}

static inline float foreMeadowV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.775 + 0.052 * cos(x * 3.14159265 * 1.08 + 0.35) - 0.036 * exp(-pow((x - 0.71) / 0.22, 2.0));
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

// MARK: - Volumetric Sculpted Cumulus & Cirrus Cloud Field (Miyazaki / Makoto Shinkai Dramatic Skies)

static inline float sampleCloudDensity(
    float2 uv,
    float t,
    float progress,
    float wRain,
    float wBreeze,
    float wThunder,
    float wMist,
    float isOled
) {
    // Keep OLED top zenith completely cloud-free
    float oledGate = (isOled > 0.5) ? smoothstep(0.14, 0.30, uv.y) : 1.0;

    float speed = 0.007 + wBreeze * 0.011 + wThunder * 0.006;
    float drift = t * speed + progress * 0.16;

    // Layer 1: Sculptural towering Miyazaki/Shinkai cumulus banks (flat shadowed bases, billowy sunlit cauliflower crowns!)
    float baseLine = 0.44 + wThunder * 0.04 + wRain * 0.02;
    float topLine  = 0.05 - wThunder * 0.02;
    float altFrac = clamp((baseLine - uv.y) / max(baseLine - topLine, 0.10), 0.0, 1.0);
    // Crisp flat cloud base transitioning into soaring domed cumulus crowns
    float verticalProfile = smoothstep(0.0, 0.14, altFrac) * smoothstep(1.0, 0.18, altFrac);

    // Macro cumulus bank composition: dramatic sweeping towers flanking left & right sky with breathable open clear sky around sun/moon
    float macroBank = 0.55 + 0.45 * sin((uv.x - drift * 0.55) * 4.9 + 0.75) * cos((uv.x - drift * 0.35) * 2.2 - 0.3);
    macroBank = mix(macroBank, 0.85, clamp(wRain + wThunder, 0.0, 1.0));

    float2 q = float2(uv.x * 2.35 - drift, uv.y * 4.15);
    float2 warp = float2(
        fbm4(q * 0.85 + float2(1.4, 3.2)) - 0.5,
        fbm4(q * 0.85 + float2(5.7, 1.1)) - 0.5
    );
    float billow = fbm5(q + warp * 0.76);
    // Crisp billowing cauliflower lobes crowning the upper cumulus edge
    float puff1 = gradNoise2D(float2(uv.x * 6.2 - drift * 1.15, uv.y * 9.5 + 1.2));
    float puff2 = gradNoise2D(float2(uv.x * 12.4 - drift * 1.30, uv.y * 17.5 + 4.3));
    float cauliflower = (puff1 * 0.24 + puff2 * 0.11) * smoothstep(0.10, 0.72, altFrac);

    float cloudRaw = billow * 0.82 + cauliflower + (macroBank - 0.5) * 0.24;

    // Crisp sculptural threshold so daytime cumulus clouds have unmistakable 3D form & towering silhouettes!
    float threshold = 0.46 - wRain * 0.10 - wThunder * 0.13 - wMist * 0.04 + isOled * 0.18;
    float edgeSoft  = mix(0.105, 0.18, wMist + wRain * 0.45);
    float cumulus = smoothstep(threshold, threshold + edgeSoft, cloudRaw) * verticalProfile;

    // Layer 2: High sweeping wind-combed cirrus filaments catching sunlit altitude sheen
    float highMask = smoothstep(0.35, 0.12, uv.y) * smoothstep(0.01, 0.09, uv.y);
    float2 qc = float2(uv.x * 3.1 - drift * 1.55, uv.y * 12.0);
    float nCirrus = fbm4(qc + float2(fbm4(qc * 0.55) * 1.15, 0.0));
    float cirrusAmt = (0.44 + wBreeze * 0.36) * (1.0 - wThunder * 0.65) * (1.0 - isOled * 0.88);
    float cirrus = smoothstep(0.50, 0.74, nCirrus) * highMask * cirrusAmt;

    return clamp((cumulus * (0.96 + wThunder * 0.10) + cirrus) * oledGate, 0.0, 1.0);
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
    const int SEGS = 6;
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

    // 1. Plump, softly rounded Dehua porcelain cloud-sheep body (round serene dome, NO pointy peak!)
    float dCore  = sdEllipsoid(q - float3(0.0, -0.01, -0.02), float3(0.51, 0.44, 0.46));
    // Soft harmonious cloud-wool collar puffs framing a round cuddly silhouette
    float dCrownL = sdSphere(q - float3(-0.20,  0.24,  0.00), 0.25);
    float dCrownR = sdSphere(q - float3( 0.20,  0.24,  0.00), 0.25);
    float dCrownC = sdSphere(q - float3( 0.00,  0.26,  0.03), 0.25);
    float dFlankL = sdSphere(q - float3(-0.34,  0.02, -0.01), 0.26);
    float dFlankR = sdSphere(q - float3( 0.34,  0.02, -0.01), 0.26);
    float dCheekL = sdSphere(q - float3(-0.26, -0.17,  0.02), 0.26);
    float dCheekR = sdSphere(q - float3( 0.26, -0.17,  0.02), 0.26);

    float dWool = smin(dCore, dCrownC, 0.14);
    dWool = smin(dWool, dCrownL, 0.14);
    dWool = smin(dWool, dCrownR, 0.14);
    dWool = smin(dWool, dFlankL, 0.14);
    dWool = smin(dWool, dFlankR, 0.14);
    dWool = smin(dWool, dCheekL, 0.15);
    dWool = smin(dWool, dCheekR, 0.15);

    // Soft cushioned base sitting gently into the meadow
    dWool = smax(dWool, -(q.y + 0.44), 0.15);

    // 2. Smooth satin porcelain face nestled cleanly into front wool (graceful seamless blend, zero awkward lower bulge!)
    float dFace = sdEllipsoid(q - float3(0.0, -0.02, 0.17), float3(0.35, 0.28, 0.31));
    float dBody = smin(dWool, dFace, 0.055);

    // 3. Cute clearly visible tucked drooping porcelain ears below the golden horns
    float3 pe = float3(abs(q.x), q.y, q.z) - float3(0.51, 0.03, 0.06);
    float csE = 0.85, snE = 0.52;
    float2 earXY = float2(csE * pe.x - snE * pe.y, snE * pe.x + csE * pe.y);
    float3 peRot = float3(earXY.x, earXY.y, pe.z);
    float dEar = sdEllipsoid(peRot, float3(0.165, 0.088, 0.078));
    float dInnerEar = sdEllipsoid(peRot - float3(0.01, -0.004, 0.050), float3(0.105, 0.050, 0.042));
    float dEarFinal = smax(dEar, -dInnerEar * 0.25, 0.025);

    // 4. Iconic warm honey-gold curved arched horns matching AppIcon-Light.png!
    float3 ph = float3(abs(q.x), q.y, q.z);
    float dHorn = sdCurvedHorn(
        ph,
        float3(0.20, 0.40, 0.02),
        float3(0.49, 0.54, 0.07),
        float3(0.57, 0.26, 0.12),
        0.076,
        0.044
    );

    DuoHit hit;
    hit.dist = dBody;
    hit.matID = (dFace < dWool + 0.018 && q.z > 0.14 && q.y < 0.23 && q.y > -0.28) ? 2 : 1;
    hit.localP = q;

    if (dEarFinal < hit.dist) {
        hit.dist = dEarFinal;
        hit.matID = (dInnerEar < 0.024 && peRot.z > 0.015) ? 3 : 1;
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

    // 1. Iconic plump deep slate-indigo kiln-glazed dome body (AppIcon-Light/Dark.png)
    float dBody = sdEllipsoid(q - float3(0.0, 0.00, 0.0), float3(0.58, 0.49, 0.50));
    dBody = smax(dBody, -(q.y + 0.47), 0.16);

    // 2. Sculpted satin ivory-porcelain muzzle pillow
    float dMuzzle = sdEllipsoid(q - float3(0.0, -0.14, 0.34), float3(0.32, 0.185, 0.22));
    float dMerged = smin(dBody, dMuzzle, 0.045);

    // 3. Soft tucked glazed ceramic ears
    float3 pe = float3(abs(q.x), q.y, q.z) - float3(0.55, 0.13, 0.05);
    float csE = 0.89, snE = 0.45;
    float2 earXY = float2(csE * pe.x - snE * pe.y, snE * pe.x + csE * pe.y);
    float3 peRot = float3(earXY.x, earXY.y, pe.z);
    float dEar = sdEllipsoid(peRot, float3(0.155, 0.078, 0.072));
    float dInnerEar = sdEllipsoid(peRot - float3(0.01, -0.004, 0.048), float3(0.090, 0.040, 0.035));
    float dEarFinal = smax(dEar, -dInnerEar * 0.20, 0.024);

    // 4. Signature upturned slender ivory-porcelain crescent horns
    float3 ph = float3(abs(q.x), q.y, q.z);
    float dHorn = sdCurvedHorn(
        ph,
        float3(0.24, 0.41, 0.04),
        float3(0.49, 0.50, 0.07),
        float3(0.58, 0.77, 0.11),
        0.056,
        0.017
    );

    DuoHit hit;
    hit.dist = dMerged;
    hit.matID = (dMuzzle < dBody + 0.014 && q.z > 0.22 && q.y < 0.05) ? 6 : 5;
    hit.localP = q;

    if (dEarFinal < hit.dist) {
        hit.dist = dEarFinal;
        hit.matID = (dInnerEar < 0.022 && peRot.z > 0.014) ? 3 : 8;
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
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 3; ++i) {
        float h = 0.045 * float(i);
        float d = evalMieSDF(p + n * h, breath).dist;
        occ += max(0.0, (h - d)) * sca;
        sca *= 0.65;
    }
    return clamp(1.0 - occ * 2.0, 0.42, 1.0);
}

static inline float calcMouAO(float3 p, float3 n, float breath) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 3; ++i) {
        float h = 0.045 * float(i);
        float d = evalMouSDF(p + n * h, breath).dist;
        occ += max(0.0, (h - d)) * sca;
        sca *= 0.65;
    }
    return clamp(1.0 - occ * 2.0, 0.42, 1.0);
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
        // Dehua White-Celadon Porcelain Wool ("德化白瓷")
        albedo = srgbToLinear(mix(float3(0.992, 0.996, 0.990), float3(0.84, 0.93, 0.91), isNight * 0.42));
        roughness = 0.28;
        clearcoat = 0.82;
        sssAmount = 0.44;
    } else if (matID == 2) {
        // Mie Satin Porcelain Face
        albedo = srgbToLinear(mix(float3(0.975, 0.985, 0.976), float3(0.81, 0.90, 0.88), isNight * 0.42));
        roughness = 0.24;
        clearcoat = 0.68;
        sssAmount = 0.38;
    } else if (matID == 3) {
        // Translucent Rose-Porcelain Inner Ear
        albedo = srgbToLinear(mix(float3(0.94, 0.77, 0.73), float3(0.68, 0.55, 0.55), isNight * 0.48));
        roughness = 0.32;
        clearcoat = 0.45;
        sssAmount = 0.52;
        sssTint = srgbToLinear(float3(1.0, 0.74, 0.68));
    } else if (matID == 4) {
        // Mie Warm Honey-Gold Ceramic Horns (AppIcon-Light/Dark warm amber glaze)
        albedo = srgbToLinear(float3(0.92, 0.65, 0.30));
        roughness = 0.18;
        clearcoat = 0.95;
        sssAmount = 0.26;
        sssTint = srgbToLinear(float3(1.0, 0.78, 0.42));
    } else if (matID == 5 || matID == 8) {
        // Mou Deep Slate-Indigo Kiln-Glaze Ceramic ("青花霁蓝窑变瓷")
        float zenithGrad = smoothstep(-0.45, 0.48, localP.y);
        float3 botHex = srgbToLinear(float3(0.16, 0.26, 0.39));
        float3 topHex = srgbToLinear(float3(0.38, 0.52, 0.69));
        albedo = mix(botHex, topHex, zenithGrad);
        roughness = 0.15;
        clearcoat = 1.00;
        sssAmount = 0.12;
        sssTint = srgbToLinear(float3(0.55, 0.78, 0.88));
    } else if (matID == 6) {
        // Mou Luminous Milk-Porcelain Muzzle
        albedo = srgbToLinear(mix(float3(0.980, 0.992, 0.986), float3(0.83, 0.91, 0.90), isNight * 0.42));
        roughness = 0.22;
        clearcoat = 0.74;
        sssAmount = 0.34;
    } else {
        // Mou Slender Ivory-Porcelain Crescent Horns (matID == 7)
        albedo = srgbToLinear(float3(0.98, 0.995, 0.99));
        roughness = 0.17;
        clearcoat = 0.90;
        sssAmount = 0.30;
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
    bool isCatchlight = false;

    // Mie Facial Features (gracefully spaced, expressive obsidian porcelain eyes + rosy cheeks + serene smile)
    if (matID == 2 && localP.z > 0.18) {
        float2 cheekD = float2(abs(localP.x) - 0.215, localP.y + 0.048) / float2(0.088, 0.052);
        float blush = exp(-dot(cheekD, cheekD) * 1.6) * mix(0.26, 0.14, isNight) * (1.0 - isOled * 0.72);
        albedo = mix(albedo, srgbToLinear(float3(0.96, 0.64, 0.58)), blush);

        float2 ep = float2(abs(localP.x) - 0.148, localP.y - 0.025);
        if (blink < 0.38) {
            float dArc = sdArc2D(float2(ep.x, -(ep.y + 0.018)), 0.046, 1.15);
            float lineM = 1.0 - smoothstep(0.008, 0.017, dArc);
            albedo = mix(albedo, srgbToLinear(float3(0.10, 0.17, 0.16)), lineM * 0.88);
        } else {
            float eyeScaleY = clamp(blink, 0.38, 1.0);
            float dEye = length(float2(ep.x, ep.y / eyeScaleY));
            float eyeM = 1.0 - smoothstep(0.047, 0.056, dEye);
            if (eyeM > 0.01) {
                albedo = mix(albedo, srgbToLinear(float3(0.07, 0.13, 0.13)), eyeM);
                if (eyeM > 0.65) isEyePixel = true;
                float2 rawEp = float2(localP.x - sign(localP.x) * 0.148, localP.y - 0.025);
                float c1 = 1.0 - smoothstep(0.013, 0.021, length(rawEp - float2(-0.017, 0.018)));
                float c2 = 1.0 - smoothstep(0.005, 0.011, length(rawEp - float2( 0.017, -0.016)));
                if (c1 > 0.25 || c2 > 0.35) isCatchlight = true;
                albedo = mix(albedo, float3(1.18), max(c1 * 0.96, c2 * 0.45) * eyeM);
            }
        }

        // Delicate serene smile curve
        float dSmile = sdArc2D(float2(localP.x, -(localP.y + 0.036)), 0.050, 0.72);
        float smileM = 1.0 - smoothstep(0.006, 0.014, dSmile);
        albedo = mix(albedo, srgbToLinear(float3(0.32, 0.42, 0.40)), smileM * 0.56);
    }

    // Mou Facial Features
    if ((matID == 5 || matID == 6) && localP.z > 0.20) {
        float2 cheekD = float2(abs(localP.x) - 0.255, localP.y + 0.02) / float2(0.085, 0.052);
        float blush = exp(-dot(cheekD, cheekD) * 1.65) * mix(0.20, 0.12, isNight) * (1.0 - isOled * 0.72);
        albedo = mix(albedo, srgbToLinear(float3(0.92, 0.60, 0.56)), blush);

        float2 ep = float2(abs(localP.x) - 0.180, localP.y - 0.112);
        if (blink < 0.38) {
            float dArc = sdArc2D(float2(ep.x, ep.y - 0.016), 0.046, 1.10);
            float lineM = 1.0 - smoothstep(0.009, 0.018, dArc);
            albedo = mix(albedo, srgbToLinear(float3(0.90, 0.95, 0.94)), lineM * 0.86);
        } else {
            float eyeScaleY = clamp(blink, 0.38, 1.0);
            float dEye = length(float2(ep.x, ep.y / eyeScaleY));
            float rimM = 1.0 - smoothstep(0.051, 0.063, dEye);
            float eyeM = 1.0 - smoothstep(0.045, 0.053, dEye);
            albedo = mix(albedo, srgbToLinear(float3(0.88, 0.95, 0.94)), rimM * mix(0.26, 0.74, isNight));
            if (eyeM > 0.01) {
                albedo = mix(albedo, srgbToLinear(float3(0.06, 0.11, 0.12)), eyeM);
                if (eyeM > 0.65) isEyePixel = true;
                float2 rawEp = float2(localP.x - sign(localP.x) * 0.180, localP.y - 0.112);
                float c1 = 1.0 - smoothstep(0.013, 0.021, length(rawEp - float2(-0.016, 0.017)));
                float c2 = 1.0 - smoothstep(0.006, 0.012, length(rawEp - float2( 0.016, -0.015)));
                if (c1 > 0.25 || c2 > 0.35) isCatchlight = true;
                albedo = mix(albedo, float3(1.20), max(c1 * 0.96, c2 * 0.45) * eyeM);
            }
        }

        if (matID == 6) {
            float2 np = float2(abs(localP.x) - 0.105, localP.y + 0.150) / float2(0.032, 0.024);
            float nostM = 1.0 - smoothstep(0.75, 1.18, length(np));
            albedo = mix(albedo, srgbToLinear(float3(0.45, 0.56, 0.55)), nostM * 0.52);
        }
    }

    if (isCatchlight) {
        return mix(float3(1.18), celCoreLin * 1.18, isOled * 0.8);
    }

    roughness = mix(roughness, roughness * 0.55, wetness * 0.7);
    clearcoat = clamp(clearcoat + wetness * 0.25, 0.0, 1.15);

    // 1. Wrapped Diffuse Key Light from live Sun / Moon
    float NdotL = dot(N, L);
    float wrapDiff = clamp((NdotL + 0.40) / 1.40, 0.0, 1.0);
    float3 keyColor = mix(celCoreLin, celHaloLin, 0.20) * mix(1.06, 0.74, isNight) * (1.0 - isOled * 0.22);
    keyColor += srgbToLinear(float3(1.0, 0.76, 0.46)) * lightningPulse * 0.48;

    // 2. Warm Porcelain Subsurface Scattering
    float sssBack = pow(clamp(dot(V, -L) * 0.5 + 0.5, 0.0, 1.0), 2.2) * (1.0 - abs(NdotL)) * 0.52;
    float sssWrap = smoothstep(-0.45, 0.45, NdotL) * (1.0 - smoothstep(0.05, 0.85, NdotL));
    float3 sss = sssTint * keyColor * (sssWrap * 0.30 + sssBack * 0.26) * sssAmount;

    // 3. Hemisphere Environment Ambient (Sky overhead + Lush Meadow bounce underneath)
    float up = N.y * 0.5 + 0.5;
    float3 skyAmb = mix(skyHorizonLin, skyZenithLin, 0.42);
    float3 ambient = mix(meadowBounceLin * 0.78, skyAmb * 0.90 + float3(0.06), up) * mix(0.60, 0.44, isNight);
    if (isOled > 0.5) {
        ambient = srgbToLinear(float3(0.18, 0.11, 0.04)) * mix(0.28, 0.55, up);
    }

    // 4. Dual-Lobe Ceramic Clearcoat Specular + Schlick Fresnel Sky Reflection
    float3 H = normalize(L + V);
    float NdotV = clamp(dot(N, V), 0.001, 1.0);
    float NdotH = clamp(dot(N, H), 0.0, 1.0);

    float fresnel = 0.045 + 0.955 * pow(1.0 - NdotV, 4.2);
    float specBroad = pow(NdotH, mix(14.0, 48.0, 1.0 - roughness)) * (0.26 + clearcoat * 0.20);
    float specSharp = pow(NdotH, mix(68.0, 190.0, clamp(clearcoat, 0.0, 1.0))) * (0.44 * clearcoat);

    float3 Lsky = normalize(float3(-0.48, 0.72, 0.50));
    float3 Hsky = normalize(Lsky + V);
    float skyGlaze = pow(clamp(dot(N, Hsky), 0.0, 1.0), 28.0) * clearcoat * mix(0.30, 0.24, isNight);

    float3 R = reflect(-V, N);
    float3 envRefl = mix(meadowBounceLin * 0.45, mix(skyHorizonLin, celCoreLin, 0.35), smoothstep(-0.15, 0.65, R.y));
    if (isOled > 0.5) {
        envRefl = srgbToLinear(float3(0.82, 0.52, 0.18)) * smoothstep(0.0, 0.75, R.y) * 0.38;
    }

    float3 specColor = keyColor * (specBroad + specSharp) + mix(skyZenithLin, float3(1.0), 0.65) * skyGlaze * (1.0 - isOled * 0.65);
    if (isEyePixel) specColor *= 1.35;

    // 5. Delicate Back-Rim Light
    float rim = pow(1.0 - NdotV, 3.0) * smoothstep(-0.35, 0.65, dot(N, normalize(float3(L.x, 0.65, -0.35))));
    float3 rimLight = mix(celCoreLin, skyHorizonLin, 0.30) * rim * mix(0.38, 0.48, isNight) * (1.0 - isOled * 0.45);

    float3 col = albedo * (ambient * ao + keyColor * wrapDiff * mix(0.78, 1.0, ao))
               + sss * ao
               + specColor * mix(0.68, 1.0, ao)
               + envRefl * fresnel * clearcoat * mix(0.44, 0.52, isNight) * ao
               + rimLight;

    return max(col, float3(0.0));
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

    float maxRadius = isMie ? 0.96 : 1.06;
    if (abs(localXY.x) > maxRadius || localXY.y < -0.68 || localXY.y > (isMie ? 0.78 : 0.98)) {
        return float4(0.0);
    }

    float3 ro = float3(localXY.x * 0.88, localXY.y * 0.88 + 0.08, 3.2);
    float3 rd = normalize(float3(localXY.x * 0.12, localXY.y * 0.12 - 0.05, -1.0));

    float t = 1.65;
    float tMax = 4.65;
    float hitT = -1.0;
    int hitMat = 0;
    float3 hitLocalP = float3(0.0);

    for (int i = 0; i < 36; ++i) {
        float3 p = ro + rd * t;
        DuoHit h = isMie ? evalMieSDF(p, breath) : evalMouSDF(p, breath);
        if (h.dist < 0.0012) {
            hitT = t;
            hitMat = h.matID;
            hitLocalP = h.localP;
            break;
        }
        t += h.dist * 0.92;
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

    float edgeSoft = smoothstep(0.0, 0.09, dot(N, -rd));
    float alpha = mix(0.28, 1.0, edgeSoft);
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

// MARK: - Dense Clustered Wind-Swept Meadow Grass ("风吹草低见牛羊", Organic Tufts, Spotless Duo Cradle)

static inline float4 evaluateGrassStratum(
    float2 uv,
    float aspect,
    float t,
    float isPlaying,
    float isNight,
    float isOled,
    float wBreeze,
    float wThunder,
    float wMist,
    float wStream,
    float layerSeed,
    float colCount,
    float depthOffsetV,
    float heightScale,
    float widthScale,
    float duoAnchorU,
    float duoHalfSpanU,
    float duoBaseFloorV,
    bool isForeground,
    float3 rootColLin,
    float3 midColLin,
    float3 tipColLin,
    float3 plumeColLin,
    float3 celCoreLin,
    float3 celHaloLin,
    float2 celestialUV,
    float pxY
) {
    float hillV = foreMeadowV(uv.x);
    float rootEstimate = hillV + depthOffsetV;
    if (uv.y < rootEstimate - heightScale * 1.65 || uv.y > rootEstimate + 0.090) {
        return float4(0.0);
    }

    float colF = uv.x * colCount;
    float baseCol = floor(colF);

    float3 premulRGB = float3(0.0);
    float accumA = 0.0;

    float streamStartY = midHillV(0.35);

    for (int dc = -2; dc <= 2; ++dc) {
        float cIdx = baseCol + float(dc);
        float2 rnd = hash22(float2(cIdx, layerSeed * 19.37));
        float rnd3 = hash12(float2(cIdx * 1.73, layerSeed * 43.11));

        // Organic irregular clumping density so grass grows in natural wild tufts rather than evenly-spaced needles!
        float clumpU = (cIdx + 0.06 + rnd.x * 0.88) / colCount;
        if (clumpU < -0.02 || clumpU > 1.02) continue;

        float clumpField = gradNoise2D(float2(clumpU * 11.5 + layerSeed * 2.7, layerSeed * 5.3));
        // Skip ~22% of cells in open pockets so dense tufts contrast organically with velvety sunlit meadow clearings
        if (clumpField < 0.28 && rnd3 < 0.52) continue;

        float inDuo = exp(-pow((clumpU - duoAnchorU) / max(duoHalfSpanU, 0.055), 2.0));
        float clumpBoost = smoothstep(0.25, 0.82, clumpField);

        // Evaluate a natural 2-blade organic fanning tuft inside each clump!
        for (int sub = 0; sub < 2; ++sub) {
            float subF = float(sub);
            float2 sRnd = (sub == 0) ? rnd : hash22(float2(cIdx * 3.11 + 17.0, layerSeed * 29.7));
            float sRnd3 = (sub == 0) ? rnd3 : hash12(float2(cIdx * 5.23 + 9.0, layerSeed * 61.3));
            // Secondary tuft blade appears in lush clusters
            if (sub == 1 && clumpField < 0.38 && sRnd3 < 0.45) continue;

            float rootU = clumpU + (subF * 2.0 - 1.0) * (0.0022 + sRnd.x * 0.0038) / max(aspect, 0.6);
            float baseHillV = foreMeadowV(rootU);
            float rootV = baseHillV + depthOffsetV + (sRnd.y - 0.5) * 0.042 + (isForeground ? inDuo * 0.044 : 0.0);

            // Organic alpine brook bankside integration: keep inner channel clear, let lush bankside tufts overhang the mossy edges!
            float nearBrookBank = 0.0;
            if (wStream > 0.20 && rootV > streamStartY) {
                float flowS = clamp((rootV - streamStartY) / max(1.0 - streamStartY, 0.05), 0.0, 1.0);
                float bCenter = 0.35;
                float bHalfW = 0.02;
                evalAlpineBrook(flowS, aspect, bCenter, bHalfW);
                float dBrook = abs(rootU - bCenter);
                if (dBrook < bHalfW * 0.78 * wStream) continue;
                nearBrookBank = smoothstep(bHalfW * 1.85, bHalfW * 0.82, dBrook) * wStream;
            }

            float gust = windDepression(rootU, t, isPlaying, wBreeze, wThunder);
            float flutter = isPlaying * sin(t * (1.75 + sRnd3 * 1.35) + sRnd.x * 6.283) * 0.055;
            // Varied natural tuft splay: primary & companion blades fan subtly at different angles instead of robotic parallel lines!
            float tuftFan = (sub == 0) ? ((sRnd.y - 0.38) * 0.24) : ((sRnd.y - 0.62) * 0.34 - 0.08);
            float bendDir = 0.14 + tuftFan + gust * (0.48 + sRnd3 * 0.16) + flutter;

            float bladeH = heightScale * (0.52 + sRnd3 * 0.64) * (0.82 + 0.34 * clumpBoost + 0.18 * nearBrookBank) * (1.0 - gust * 0.18);
            if (isForeground && inDuo > 0.08) {
                // Softly cradle Mie & Mou's bottom bases without EVER poking needles across Mie's face or Mou's white muzzle!
                float maxAllowedRise = max(0.012, rootV - duoBaseFloorV);
                bladeH = min(bladeH * (1.0 - inDuo * 0.58), maxAllowedRise * 1.12);
            }
            float tipRise = bladeH * max(0.46, 1.0 - gust * 0.25);

            float dy = rootV - uv.y;
            if (dy < -0.002 || dy > tipRise * 1.25) continue;

            float s = clamp(dy / max(tipRise, 1e-4), 0.0, 1.0);
            float curvePow = 1.62 + sRnd.x * 0.42;
            float curveX = (bendDir * bladeH * pow(s, curvePow)) / aspect;
            float dxIso = (uv.x - (rootU + curveX)) * aspect;

            // Varied lush calligraphic leaf widths (broad velvety meadow leaves + slender swaying reeds)
            float widthVar = 0.75 + sRnd.y * 0.65;
            float halfW = widthScale * widthVar * pow(max(0.0, 1.0 - s * 0.92), 0.85);
            float aa = max(pxY * 1.45, 0.00105);
            float rootFade = smoothstep(0.0, 0.30, s);
            float tipFade  = smoothstep(1.04, 0.90, dy / max(tipRise, 1e-4));
            float inBlade = (1.0 - smoothstep(halfW - aa * 0.35, halfW + aa, abs(dxIso))) * rootFade * tipFade;

            if (inBlade > 0.004) {
                float sunAlign = exp(-abs(rootU - celestialUV.x) * 1.9);
                // Rich warm sunlit celadon-jade blade shading (alive & verdant, never dark gray!)
                float3 col = mix(rootColLin, midColLin, smoothstep(0.0, 0.52, s));
                col = mix(col, tipColLin, smoothstep(0.42, 1.0, s));
                // Warm golden-celadon backlit subsurface translucency glowing along sunlit tips
                float3 sssTipTint = mix(tipColLin, mix(celHaloLin, celCoreLin, 0.42), 0.52);
                col += sssTipTint * pow(s, 1.65) * (0.14 + 0.26 * sunAlign) * (1.0 - wMist * 0.38);
                // Extra lush sunlit warmth in wind-wave crests
                col *= (0.86 + sRnd.x * 0.26 + gust * 0.10);

                float a = inBlade * (isForeground ? 0.82 : 0.66) * mix(1.0, 0.72, inDuo * float(isForeground));
                premulRGB += col * a * (1.0 - accumA);
                accumA = clamp(accumA + a * (1.0 - accumA), 0.0, 1.0);
            }

            // Whisper-subtle sunlit meadow wildflower specks nestled sparsely inside daytime tufts (zero clutter, zero night/OLED!)
            if (isForeground && sub == 0 && isNight < 0.35 && isOled < 0.5 && inDuo < 0.22 && sRnd3 > 0.89 && clumpField > 0.45) {
                float flS = 0.68 + sRnd.x * 0.20;
                float flU = rootU + (bendDir * bladeH * pow(flS, curvePow)) / aspect;
                float flV = rootV - tipRise * flS;
                float flDist = length(float2((uv.x - flU) * aspect, uv.y - flV));
                float flRad = 0.0022 + sRnd.y * 0.0014;
                float blossom = exp(-pow(flDist / flRad, 2.0)) * 0.82 + exp(-pow(flDist / (flRad * 2.1), 2.0)) * 0.22;
                if (blossom > 0.01) {
                    float3 petalCol = mix(
                        srgbToLinear(float3(1.0, 0.97, 0.88)),
                        srgbToLinear(float3(0.99, 0.90, 0.64)),
                        sRnd.x
                    ) * (1.0 - isNight * 2.2) * (1.0 - wMist * 0.45);
                    float flA = clamp(blossom * 0.78, 0.0, 0.85);
                    premulRGB += petalCol * flA * (1.0 - accumA);
                    accumA = clamp(accumA + flA * (1.0 - accumA), 0.0, 1.0);
                }
            }

            // Feathery luminous reed panicle tuft on ~16% of tall companion blades outside duo window
            if (sub == 0 && sRnd3 > 0.84 && inDuo < 0.32) {
                float tipU = rootU + (bendDir * bladeH) / aspect;
                float tipV = rootV - tipRise;
                float2 dp = float2((uv.x - tipU) * aspect, uv.y - tipV);
                float2 tanDir = normalize(float2(bendDir * 1.45, -0.82));
                float2 normDir = float2(-tanDir.y, tanDir.x);
                float along = dot(dp, tanDir);
                float across = dot(dp, normDir);
                float plumeLen = bladeH * 0.25;
                float plumeEnv = exp(-pow((along - plumeLen * 0.20) / max(plumeLen * 0.50, 1e-4), 2.0))
                               * exp(-pow(across / max(plumeLen * (0.14 + max(0.0, along) * 0.85), 1e-4), 2.0));
                float wisp = 0.68 + 0.32 * sin(across * 360.0 + along * 110.0 + sRnd.x * 12.0);
                float plumeA = clamp(plumeEnv * wisp * (isForeground ? 0.56 : 0.40), 0.0, 0.72);
                if (plumeA > 0.005) {
                    float3 pCol = mix(plumeColLin, mix(celCoreLin, celHaloLin, 0.35) * 1.05, 0.44);
                    premulRGB += pCol * plumeA * (1.0 - accumA);
                    accumA = clamp(accumA + plumeA * (1.0 - accumA), 0.0, 1.0);
                }
            }
        }
    }

    if (accumA < 0.001) return float4(0.0);
    return float4(premulRGB / accumA, accumA);
}

// MARK: - Main Fragment Shader: AAA Volumetric Prairie Skylight & 3D Porcelain Diorama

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

    // =========================================================================
    // 1. PHYSICAL RAYLEIGH + MIE ATMOSPHERIC SKY
    // =========================================================================
    float skyT1 = smoothstep(0.0, 0.44, uv.y);
    float skyT2 = smoothstep(0.32, 0.72, uv.y);
    // Slightly deeper crisp daytime zenith azure-celadon so sunlit cream cumulus crowns POP with Shinkai clarity!
    float3 richSkyZenith = skyZenithLin * mix(0.84, 1.0, isNight) + srgbToLinear(float3(0.0, 0.04, 0.06)) * (1.0 - isNight) * (1.0 - wMist * 0.85) * (1.0 - wThunder * 0.8);
    float3 skyCol = mix(richSkyZenith, skyMidLin * mix(0.94, 1.0, isNight), skyT1);
    skyCol = mix(skyCol, skyHorizLin, skyT2);

    float2 celUV = u.celestialUV;
    float2 dCelIso = (uv - celUV) * float2(aspect, 1.0);
    float celDist = length(dCelIso);

    // Warm/luminous horizon Mie scattering glow beneath sun/moon
    float horizScatter = exp(-pow((uv.x - celUV.x) * aspect * 1.10, 2.0))
                       * exp(-pow((uv.y - 0.50) * 3.2, 2.0));
    skyCol += celHaloLin * horizScatter * mix(0.34, 0.16, isNight) * (1.0 - isOled * 0.85);

    // Multi-lobe atmospheric solar/lunar Mie aureole
    float celestialVeil = 1.0 - wRain * 0.24 - wThunder * 0.30 - wMist * 0.10;
    float mieWide  = exp(-celDist * mix(2.3, 3.0, isNight)) * mix(0.38, 0.22, isNight);
    float mieTight = exp(-celDist * 7.8) * mix(0.56, 0.30, isNight);
    skyCol += (celHaloLin * mieWide + celCoreLin * mieTight) * celestialVeil * (1.0 - isOled * 0.62);

    // Strict OLED Amber #000000 zenith guarantee (top 9% fades cleanly to zero)
    float oledZenithGate = (isOled > 0.5) ? smoothstep(0.08, 0.24, uv.y) : 1.0;
    if (isOled > 0.5) {
        skyCol *= oledZenithGate;
    }

    // =========================================================================
    // 2. PINPOINT ANTI-ALIASED MULTI-MAGNITUDE STARS & NOCTURNAL STARDUST
    // =========================================================================
    float farV = farMountainV(uv.x);
    if (u.starOpacity > 0.01 && uv.y < farV + 0.04) {
        float starMask = smoothstep(farV + 0.01, farV - 0.14, uv.y) * u.starOpacity * oledZenithGate;
        starMask *= (1.0 - wThunder * 0.48 - wRain * 0.42 - wMist * 0.36);

        if (isOled < 0.5 && starMask > 0.02) {
            float2 nebP = float2(uv.x * 2.2 + uv.y * 1.4, uv.y * 3.6 - uv.x * 0.9);
            float band = exp(-pow((uv.y - 0.24 + (uv.x - 0.5) * 0.26) * 5.2, 2.0));
            float dust = fbm4(nebP + float2(3.1, 1.7));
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
                    float core = exp(-pow(dist / max(rad, 0.008), 2.0));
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

    // =========================================================================
    // 3. LUMINOUS SCULPTED SUN / 3D CRESCENT MOON + GOSSAMER ACOUSTIC HALOS
    // =========================================================================
    float celR = (compact > 0.5) ? 0.072 : 0.065;
    if (uv.y < farV + 0.08) {
        // Ultra-delicate gossamer concentric acoustic rings (subtle poetic nod to AppIcon-Light/Dark)
        if (compact < 0.5) {
            float ringBreath = 1.0 + audio * 0.06;
            for (int ri = 0; ri < 2; ++ri) {
                float rTarget = celR * ((ri == 0) ? 1.76 : 2.52) * ringBreath;
                float ringW = 0.0010 + pxY * 1.1;
                float ringMask = exp(-pow((celDist - rTarget) / ringW, 2.0));
                float ringAlpha = ((ri == 0) ? 0.085 : 0.048) * celestialVeil * mix(1.0, 0.70, isNight) * oledZenithGate;
                skyCol += celCoreLin * ringMask * ringAlpha;
            }
        }

        float aaCel = pxY * 1.65;
        float discMask = 1.0 - smoothstep(celR - aaCel, celR + aaCel, celDist);

        if (u.isCrescentMoon > 0.5) {
            // Sculpted 3D Lunar Sphere -> Luminous Creamy-Gold Crescent + Whisper-Subtle Earthshine
            if (discMask > 0.001) {
                float2 mLocal = dCelIso / celR;
                float2 mXY = float2(mLocal.x, -mLocal.y);
                float z2 = max(0.0, 1.0 - dot(mXY, mXY));
                float3 nMoon = normalize(float3(mXY, sqrt(z2)));

                // Iconic graceful C-crescent matching AppIcon-Dark.png
                float3 lMoon = normalize(float3(-0.75, -0.32, -0.54));
                float lit = smoothstep(-0.02, 0.20, dot(nMoon, lMoon));

                float limbWarm = smoothstep(-0.40, 0.72, mXY.y);
                float3 crescentCol = mix(celHaloLin * 1.12, celCoreLin * 1.38, 0.56 + 0.38 * limbWarm);
                float3 earthshine = skyCol + mix(celHaloLin * 0.032, float3(0.0), isOled);

                float3 moonRGB = mix(earthshine, crescentCol, lit);
                float outerRim = pow(1.0 - clamp(nMoon.z, 0.0, 1.0), 2.2) * lit;
                moonRGB += celCoreLin * outerRim * 0.36;

                float moonAlpha = discMask * mix(mix(0.22, 0.0, isOled), 1.0, lit) * celestialVeil;
                skyCol = mix(skyCol, moonRGB, moonAlpha);
            }
        } else {
            // Luminous Radiant Pearlescent-Gold 3D Sun (inspired by AppIcon-Light.png!)
            float corona = exp(-pow(celDist / (celR * 2.05), 1.55)) * 0.52 * celestialVeil;
            skyCol += mix(celHaloLin, celCoreLin, 0.45) * corona;

            if (discMask > 0.001) {
                float2 sLocal = dCelIso / celR;
                float2 hlOff = sLocal - float2(-0.22, -0.25);
                float pearlGrad = clamp(length(hlOff) * 0.76, 0.0, 1.0);
                // Rich warm peach-apricot outer limb & luminous ivory-gold pearlescent center
                float3 warmLimb = mix(celHaloLin * 1.15, srgbToLinear(float3(0.96, 0.72, 0.46)), 0.38);
                float3 sunCol = mix(celCoreLin * 1.52, warmLimb, smoothstep(0.0, 1.0, pearlGrad));
                skyCol = mix(skyCol, sunCol, discMask * celestialVeil);
            }
        }
    }

    // =========================================================================
    // 4. VOLUMETRIC MULTI-OCTAVE CLOUDS + 2-TAP OPTICAL LIGHTING + LOCALIZED STORM LIGHTNING
    // =========================================================================
    float cloudDensity = 0.0;
    if (uv.y < 0.56) {
        cloudDensity = sampleCloudDensity(uv, t, p, wRain, wBreeze, wThunder, wMist, isOled);

        if (cloudDensity > 0.004) {
            // 2-tap directional optical depth toward live sun/moon (angled gently upward for natural sky-dome zenith bounce on cumulus crowns)
            float2 toCel = celUV - uv;
            float2 lightVec = normalize(toCel + float2(1e-4, -0.26 * (1.0 - wThunder * 0.7)));
            float2 stepDir = lightVec * float2(0.034 / aspect, 0.034);
            float dLight1 = sampleCloudDensity(uv + stepDir * 0.80, t, p, wRain, wBreeze, wThunder, wMist, isOled);
            float dLight2 = sampleCloudDensity(uv + stepDir * 2.10, t, p, wRain, wBreeze, wThunder, wMist, isOled);
            float opticalDepth = dLight1 * 0.95 + dLight2 * 0.70;

            // Physical Beer-Lambert transmittance + powder-sugar scattering + silver-lining Henyey-Greenstein lobe
            float transmittance = exp(-opticalDepth * mix(1.75, 2.75, wetness));
            float powder = 1.0 - exp(-cloudDensity * 2.9);
            float forwardScatter = exp(-celDist * 3.2) * mix(0.72, 0.42, isNight) * (1.0 - isOled * 0.65);

            // 3-zone Miyazaki/Shinkai volumetric cumulus lighting:
            // Fair-weather daytime: luminous sunlit cream-white puffy crowns + airy pastel celadon-mint shadowed bases!
            // Rain / Thunder: moody sculpted slate-indigo storm undersides!
            float topBias = smoothstep(0.44, 0.14, uv.y);
            float litFactor = clamp(transmittance * 0.62 + topBias * 0.44, 0.0, 1.0);
            litFactor = smoothstep(mix(0.10, 0.22, wetness), mix(0.72, 0.86, wetness), litFactor * (0.58 + 0.42 * powder) + forwardScatter * 0.36);

            float3 fairDayShadow = mix(skyZenithLin * 0.82, farMtnLin * 0.95, 0.28);
            float3 rainDayShadow = mix(skyZenithLin * 0.56, farMtnLin * 0.70, 0.46);
            float3 coolDayShadow = mix(fairDayShadow, rainDayShadow, clamp(wetness * 1.15, 0.0, 1.0));
            float3 stormDarkBase = srgbToLinear(float3(0.07, 0.08, 0.15));
            float3 shadowCol = mix(coolDayShadow, cloudBodyLin * 0.80, isNight);
            shadowCol = mix(shadowCol, stormDarkBase, wThunder * mix(0.46, 0.74, isNight));

            float3 midCloudCol = mix(shadowCol, mix(cloudBodyLin, cloudRimLin, 0.45) * 1.14, 0.66);
            float3 sunlitCol = mix(cloudRimLin * 1.58, mix(celCoreLin, celHaloLin, 0.18) * 1.72, 0.52 + forwardScatter * 0.32);
            if (wThunder > 0.5 && isNight > 0.5) {
                sunlitCol = mix(cloudRimLin * 0.78, celHaloLin * 0.88, 0.36);
            }

            float3 cloudCol = mix(shadowCol, midCloudCol, smoothstep(0.0, 0.42, litFactor));
            cloudCol = mix(cloudCol, sunlitCol, smoothstep(0.32, 0.96, litFactor));
            // Luminous warm silver-gold Mie silver lining around sun/moon
            cloudCol += mix(celCoreLin, celHaloLin, 0.42) * forwardScatter * (1.0 - cloudDensity * 0.38) * 0.72;

            // Localized volumetric sheet-lightning glowing INSIDE dark storm cloud pockets
            if (lightningPulse > 0.01) {
                float2 boltCenter1 = float2(0.62 + 0.05 * sin(t * 0.23), 0.25);
                float2 boltCenter2 = float2(0.32 - 0.04 * cos(t * 0.19), 0.29);
                float d1 = length((uv - boltCenter1) * float2(aspect * 1.15, 2.2));
                float d2 = length((uv - boltCenter2) * float2(aspect * 1.35, 2.6));
                float pocket1 = exp(-d1 * d1 * 6.5) * smoothstep(0.28, 0.92, cloudDensity);
                float pocket2 = exp(-d2 * d2 * 8.0) * smoothstep(0.35, 0.95, cloudDensity) * 0.55;
                float internalScatter = (pocket1 + pocket2) * (1.0 - opticalDepth * 0.32);
                float3 stormAmber = srgbToLinear(float3(1.0, 0.76, 0.44));
                cloudCol += stormAmber * lightningPulse * internalScatter * 1.35;
            }

            // Soft atmospheric aerial fade into horizon mist at very bottom of cloud deck
            float horizBlend = smoothstep(0.38, 0.56, uv.y) * 0.46;
            cloudCol = mix(cloudCol, skyHorizLin, horizBlend);

            float alpha = clamp(cloudDensity * mix(0.96, 0.88, isNight), 0.0, 0.97);
            skyCol = mix(skyCol, cloudCol, alpha);
        }
    }

    // =========================================================================
    // 5. REAL VOLUMETRIC CREPUSCULAR GOD RAYS (Soft Sunbeams Through Cloud Gaps)
    // =========================================================================
    if (compact < 0.5 && uv.y < 0.88) {
        float rayWeight = (1.0 - wRain * 0.74 - wThunder * 0.68) * (1.0 - isOled * 0.82);
        if (rayWeight > 0.04) {
            float rayAccum = 0.0;
            const int RAY_STEPS = 6;
            for (int rs = 1; rs <= RAY_STEPS; ++rs) {
                float frac = float(rs) / float(RAY_STEPS + 1);
                float2 sp = mix(uv, celUV, frac * 0.84);
                float cOcc = sampleCloudDensity(sp, t, p, wRain, wBreeze, wThunder, wMist, isOled);
                float mOcc = smoothstep(farMountainV(sp.x) - 0.02, farMountainV(sp.x) + 0.03, sp.y);
                rayAccum += (1.0 - cOcc * 0.90) * (1.0 - mOcc * 0.78);
            }
            rayAccum /= float(RAY_STEPS);

            float ang = atan2(dCelIso.y, dCelIso.x);
            float shaftMod = 0.42
                           + 0.34 * sin(ang * 8.0 + t * 0.07)
                           + 0.24 * sin(ang * 15.0 - t * 0.05 + 1.4);
            float radialFalloff = exp(-celDist * 1.55) * smoothstep(0.035, 0.15, celDist);
            float downwardBias = smoothstep(-0.14, 0.26, uv.y - celUV.y + 0.10);
            float godRay = rayAccum * shaftMod * radialFalloff * downwardBias * rayWeight;

            // Warm golden-cream daytime crepuscular sunbeams vs silvery-mint nocturnal moonbeams
            float3 dayWarmBeam = mix(celHaloLin * 1.18, srgbToLinear(float3(1.0, 0.90, 0.68)), 0.45);
            float3 rayCol = mix(dayWarmBeam, mix(celHaloLin, celCoreLin, 0.55), isNight);
            skyCol += rayCol * godRay * mix(0.46, 0.16, isNight) * (1.0 + audio * 0.18);
        }
    }

    // Distant calligraphic sky birds gliding serenely
    if (compact < 0.5 && wThunder < 0.55 && isOled < 0.5 && uv.y > 0.24 && uv.y < 0.44) {
        float3 birdCol = mix(farMtnLin, skyZenithLin, 0.22);
        if (isNight > 0.5) birdCol = celCoreLin * 0.55;
        float birdAlpha = mix(0.46, 0.26, isNight) * (1.0 - wThunder * 1.5) * (1.0 - wMist * 0.55);
        for (int bi = 0; bi < 3; ++bi) {
            float bu0 = (bi == 0) ? 0.285 : ((bi == 1) ? 0.324 : 0.354);
            float bv0 = (bi == 0) ? 0.352 : ((bi == 1) ? 0.334 : 0.362);
            float bSpan = (bi == 0) ? 0.017 : ((bi == 1) ? 0.013 : 0.010);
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
                float wingMask = (1.0 - smoothstep(pxY * 0.6, pxY * 1.9, dBird)) * smoothstep(1.08, 0.82, xNorm);
                skyCol = mix(skyCol, birdCol, wingMask * clamp(birdAlpha, 0.0, 0.6));
            }
        }
    }

    float3 col = skyCol;

    float3 sunDir3D = normalize(float3(
        clamp((celUV.x - 0.5) * 2.0, -0.85, 0.85),
        clamp(0.62 - celUV.y * 0.65, 0.22, 0.85),
        0.58
    ));

    // =========================================================================
    // 6. FIVE-PLANE 3D-LIT SCULPTED MOUNTAIN & MEADOW TOPOGRAPHY
    // =========================================================================
    float aaHill = pxY * 1.6;

    // --- PLANE 1: Far Mountain Range ---
    float farMask = smoothstep(farV - aaHill, farV + aaHill, uv.y);
    if (farMask > 0.001) {
        float dvdu = (farMountainV(uv.x + 0.004) - farMountainV(uv.x - 0.004)) / 0.008;
        float facet = (gradNoise2D(float2(uv.x * 16.0 + uv.y * 5.0, uv.y * 12.0)) - 0.5) * 0.65;
        float3 nFar = normalize(float3(-dvdu * 2.1 + facet * 0.50, 1.0, 0.68));
        float litFar = clamp(dot(nFar, sunDir3D) * 0.62 + 0.52, 0.24, 1.18);

        float depthBelowCrest = clamp((uv.y - farV) / 0.18, 0.0, 1.0);
        float3 mtnCol = farMtnLin * mix(0.72, 1.18, litFar);

        float crestRim = exp(-max(0.0, uv.y - farV) * 82.0) * smoothstep(0.0, 0.003, uv.y - farV + 0.001);
        float sunProximity = exp(-abs(uv.x - celUV.x) * 2.0);
        mtnCol += mix(cloudRimLin, celHaloLin, 0.50) * crestRim * (0.20 + 0.30 * sunProximity) * mix(1.0, 0.55, isNight);
        mtnCol += srgbToLinear(float3(1.0, 0.76, 0.44)) * crestRim * lightningPulse * 0.52;

        float fogAmt = smoothstep(0.0, 1.0, depthBelowCrest) * mix(0.56, 0.38, isNight) + wMist * 0.22;
        mtnCol = mix(mtnCol, valleyMistLin, clamp(fogAmt, 0.0, 0.80));

        col = mix(col, mtnCol, farMask);
    }

    // --- PLANE 2A: Perspective-Correct Turquoise Coastal Sea Bay (`.kilnOvertone`) ---
    float footV = foothillV(uv.x);
    float midV  = midHillV(uv.x);
    float seaHorizonV = 0.515;
    if (wSea > 0.01 && uv.y > seaHorizonV - aaHill && uv.y < midV + 0.04) {
        float seaMask = smoothstep(seaHorizonV - aaHill, seaHorizonV + aaHill * 1.5, uv.y) * wSea;
        float yNorm = clamp((uv.y - seaHorizonV) / 0.165, 0.0, 1.0);

        float zPersp = 1.0 / (yNorm + 0.11);
        float xPersp = (uv.x - 0.5) * aspect * zPersp * 0.58;

        // Dual-layer animated ocean swells + micro-ripples
        float w1 = gradNoise2D(float2(xPersp * 2.4 + t * 0.18, zPersp * 1.55 - t * 0.52));
        float w2 = gradNoise2D(float2(xPersp * 6.5 - t * 0.26, zPersp * 3.80 - t * 0.92));
        float w3 = sin(zPersp * 4.4 - t * 1.65 + sin(xPersp * 1.8) * 1.4) * 0.5 + 0.5;
        float3 nSea = normalize(float3((w1 - 0.5) * 0.20 + (w2 - 0.5) * 0.12, 1.0, (w1 - 0.5) * 0.28 + (w3 - 0.5) * 0.24));

        // Rich turquoise-cerulean ocean body + physical Fresnel grazing reflection (NOT washed-out silver!)
        float viewGrazing = clamp(0.16 + yNorm * 0.78, 0.0, 1.0);
        float fresnel = 0.05 + 0.95 * pow(1.0 - viewGrazing, 3.8);

        float3 deepOcean  = mix(distBayLin * 0.74, srgbToLinear(float3(0.14, 0.44, 0.50)), mix(0.32, 0.15, isNight));
        float3 aquaShallow = mix(distBayLin * 1.12, srgbToLinear(float3(0.28, 0.68, 0.66)), mix(0.36, 0.12, isNight));
        float3 waterBody = mix(deepOcean, aquaShallow, smoothstep(0.25, 0.96, yNorm));
        // Subtle wave crest shadow/light modulation
        waterBody *= (0.86 + 0.28 * w3);

        float3 skyRefl = mix(skyHorizLin, skyMidLin, 0.45 + nSea.z * 0.25);
        float3 seaCol = mix(waterBody, skyRefl, fresnel * 0.62);

        // Sparkling broken sun/moon glitter path across waves
        float horizDistToSun = abs(uv.x - celUV.x + nSea.x * 0.18);
        float colWidth = 0.036 + yNorm * 0.105;
        float shimmerColumn = exp(-pow(horizDistToSun / colWidth, 2.0));
        float microSparkle = pow(clamp(w2 * 0.58 + w3 * 0.42, 0.0, 1.0), 2.4);
        float crispGlint = smoothstep(0.56, 0.90, w2 * 0.62 + w3 * 0.38);
        float3 glintCol = mix(celHaloLin, celCoreLin * 1.35, crispGlint);
        seaCol += glintCol * shimmerColumn * (0.24 + 0.95 * microSparkle + 0.65 * crispGlint) * mix(1.0, 0.88, isNight) * (1.0 - isOled * 0.35);

        // 3 organic perspective-curved rolling whitecap surf foam bands
        for (int tier = 0; tier < 3; ++tier) {
            float surfPhase = isPlaying > 0.01
                ? fract(t * 0.14 + float(tier) * 0.333)
                : (0.20 + float(tier) * 0.28);
            float swellY = 0.20 + surfPhase * 0.68;
            float swellCurve = swellY + 0.042 * sin(uv.x * 8.8 + float(tier) * 2.1 + t * 0.24)
                                      + 0.020 * (gradNoise2D(float2(uv.x * 11.0, float(tier) * 5.0 + t * 0.14)) - 0.5);
            float distToCrest = yNorm - swellCurve;
            float crestBand = exp(-pow(distToCrest / 0.019, 2.0)) * 0.92;
            float wakeBand  = exp(-pow((distToCrest + 0.032) / 0.048, 2.0)) * smoothstep(0.02, -0.02, distToCrest) * 0.38;
            float lace = smoothstep(0.28, 0.76, gradNoise2D(float2(uv.x * 34.0 + float(tier) * 7.0, yNorm * 24.0 - t * 0.6)));
            float lifeFade = sin(surfPhase * 3.14159265);
            float foam = (crestBand + wakeBand) * (0.45 + 0.55 * lace) * lifeFade;
            float3 foamCol = mix(celCoreLin * 1.10, skyHorizLin, 0.20);
            seaCol = mix(seaCol, foamCol, clamp(foam * mix(0.80, 0.58, isNight), 0.0, 0.86));
        }

        float horizonHaze = exp(-yNorm * 13.0) * 0.52;
        seaCol = mix(seaCol, mix(skyHorizLin, valleyMistLin, 0.45), horizonHaze);

        col = mix(col, seaCol, seaMask);
    }

    // --- PLANE 2B: Foothills (blended smoothly when non-sea weight > 0) ---
    float nonSea = 1.0 - wSea;
    if (nonSea > 0.01) {
        float footMask = smoothstep(footV - aaHill, footV + aaHill, uv.y) * nonSea;
        if (footMask > 0.001) {
            float dvdu = (foothillV(uv.x + 0.004) - foothillV(uv.x - 0.004)) / 0.008;
            float3 nFoot = normalize(float3(-dvdu * 1.8, 1.0, 0.72));
            float litFoot = clamp(dot(nFoot, sunDir3D) * 0.56 + 0.54, 0.28, 1.15);

            float3 baseFoot = mix(farMtnLin, midHillLin, 0.48) * mix(0.76, 1.14, litFoot);
            float crestRim = exp(-max(0.0, uv.y - footV) * 86.0) * smoothstep(0.0, 0.003, uv.y - footV + 0.001);
            baseFoot += mix(midRimLin, celHaloLin, 0.25) * crestRim * mix(0.32, 0.20, isNight);

            float depthF = clamp((uv.y - footV) / 0.17, 0.0, 1.0);
            baseFoot = mix(baseFoot, valleyMistLin, depthF * mix(0.42, 0.28, isNight) + wMist * 0.18);
            col = mix(col, baseFoot, footMask);
        }
    }

    // --- Volumetric Valley Mist Layer #1 (enriched with cool rainy-valley humidity in rainBrown / distantThunder!) ---
    if (uv.y > 0.42 && uv.y < 0.72) {
        float fogN1 = fbm4(float2(uv.x * 3.2 - t * 0.022, uv.y * 8.5 + 1.4));
        float fogBand1 = exp(-pow((uv.y - (midV - 0.022)) / (0.068 + wMist * 0.055 + wetness * 0.028), 2.0));
        float fogAlpha1 = fogBand1 * (0.40 + 0.60 * fogN1) * (mix(0.32, 0.20, isNight) + wMist * 0.42 + wetness * 0.22) * (1.0 - wSea * 0.55) * (1.0 - isOled * 0.68);
        float3 valleyTint = mix(valleyMistLin, mix(celHaloLin, skyHorizLin, 0.55), 0.16 + wetness * 0.18);
        col = mix(col, valleyTint, clamp(fogAlpha1, 0.0, 0.76));
    }

    // --- PLANE 3: Midground Sunlit Pasture Slope + Drifting Cloud Shadows ---
    float midMask = smoothstep(midV - aaHill, midV + aaHill, uv.y);
    if (midMask > 0.001) {
        float dvdu = (midHillV(uv.x + 0.004) - midHillV(uv.x - 0.004)) / 0.008;
        float rollNoise = gradNoise2D(float2(uv.x * 6.5, (uv.y - midV) * 20.0 + 1.2));
        float3 nMid = normalize(float3(-dvdu * 1.65 + (rollNoise - 0.5) * 0.34, 1.0, 0.64));
        float litMid = clamp(dot(nMid, sunDir3D) * 0.58 + 0.52, 0.26, 1.20);

        float depthM = clamp((uv.y - midV) / 0.24, 0.0, 1.0);
        float3 hillBase = mix(mix(midHillLin, midRimLin, 0.14), mix(midHillLin, foreMdwLin, 0.58), depthM);
        hillBase *= mix(0.72, 1.18, litMid);

        // Drifting soft cloud shadows gliding smoothly across the pasture!
        float cloudProj = sampleCloudDensity(
            float2(uv.x + (uv.y - midV) * 0.35, 0.32 + (uv.y - midV) * 0.45),
            t, p, wRain, wBreeze, wThunder, wMist, isOled
        );
        float shadowBand = smoothstep(0.24, 0.80, cloudProj) * mix(0.28, 0.18, isNight) * (1.0 - wMist * 0.55);
        hillBase *= (1.0 - shadowBand);

        // Travelling sunlight wind-wave sheen across mid-hill
        float windWaveMid = sin(uv.x * 7.5 - t * (1.1 + wBreeze * 0.7) + uv.y * 8.0) * 0.5 + 0.5;
        hillBase += midRimLin * windWaveMid * (0.045 + wBreeze * 0.12) * (1.0 - depthM * 0.6) * (1.0 - isOled * 0.5);

        if (wetness > 0.05) {
            float dampSpec = pow(clamp(dot(nMid, normalize(sunDir3D + float3(0.0, 0.2, 1.0))), 0.0, 1.0), 14.0);
            hillBase += mix(skyHorizLin, celCoreLin, 0.35) * dampSpec * wetness * 0.16;
        }

        // Volumetric sunlit atmospheric rim along crest (soft & glowing, zero wire line!)
        float crestDist = max(0.0, uv.y - midV);
        float softRim = exp(-crestDist * 65.0) * smoothstep(-aaHill, aaHill * 2.5, uv.y - midV);
        float sunFace = 0.42 + 0.58 * exp(-abs(uv.x - celUV.x) * 1.8);
        hillBase += mix(midRimLin, celHaloLin, 0.28) * softRim * sunFace * mix(0.46, 0.34, isNight);
        hillBase += srgbToLinear(float3(1.0, 0.76, 0.44)) * softRim * lightningPulse * 0.45;

        float foreVLocal = foreMeadowV(uv.x);
        float lowMistBand = smoothstep(foreVLocal - 0.15, foreVLocal + 0.01, uv.y);
        float fogN2 = fbm4(float2(uv.x * 4.2 + t * 0.025, uv.y * 10.0 + 4.3));
        float lowMistAmt = lowMistBand * (0.45 + 0.55 * fogN2) * (mix(0.22, 0.14, isNight) + wMist * 0.36 + wetness * 0.20) * (1.0 - isOled * 0.72);
        hillBase = mix(hillBase, valleyMistLin, clamp(lowMistAmt, 0.0, 0.68));

        col = mix(col, hillBase, midMask);
    }

    // --- PLANE 4: Foreground Deep Celadon Meadow Knoll ---
    float foreV = foreMeadowV(uv.x);
    float foreMask = smoothstep(foreV - aaHill, foreV + aaHill, uv.y);

    // Character anchor & scale (aspect-safe across landscape, portrait & 1024x1024 square!)
    float duoUnitV = mix(0.142 * aspect * 1.38, 0.142, smoothstep(0.48, 1.02, aspect));
    duoUnitV = clamp(duoUnitV, 0.088, 0.152) * (compact > 0.5 ? 1.12 : 1.0);
    float duoAnchorU = mix(0.62, 0.698, smoothstep(0.55, 1.38, aspect));
    float sepIso = duoUnitV * 1.18;
    float mieU = duoAnchorU - (sepIso * 0.52) / aspect;
    float mouU = duoAnchorU + (sepIso * 0.48) / aspect;
    // Character seating directly on the knoll crest
    float mieGroundV = foreMeadowV(mieU) + duoUnitV * 0.24;
    float mouGroundV = foreMeadowV(mouU) + duoUnitV * 0.27;

    if (foreMask > 0.001) {
        float dvdu = (foreMeadowV(uv.x + 0.004) - foreMeadowV(uv.x - 0.004)) / 0.008;
        // Fine lush velvet meadow grass micro-texture across the entire foreground slope
        float grassMicro = fbm4(float2(uv.x * 24.0, (uv.y - foreV) * 34.0));
        float3 nFore = normalize(float3(-dvdu * 1.40 + (grassMicro - 0.5) * 0.28, 1.0, 0.64));
        float litFore = clamp(dot(nFore, sunDir3D) * 0.52 + 0.56, 0.28, 1.16);

        float depthK = clamp((uv.y - foreV) / 0.26, 0.0, 1.0);
        float3 mdwCol = mix(foreMdwLin, foreGrassLin, smoothstep(0.0, 0.90, depthK));
        mdwCol *= mix(0.76, 1.16, litFore);

        // Lush traveling wind-wave velvet grass-carpet sheen rolling across foreground slope
        float gustLocal = windDepression(uv.x + (uv.y - foreV) * 0.35, t, isPlaying, wBreeze, wThunder);
        float carpetRip = gradNoise2D(float2(uv.x * 38.0 - gustLocal * 1.4, (uv.y - foreV) * 52.0));
        float sheenPatch = smoothstep(0.26, 0.84, gustLocal) * (0.42 + 0.58 * grassMicro) * (0.72 + 0.28 * carpetRip);
        mdwCol += mix(midRimLin, celHaloLin, 0.28) * sheenPatch * (0.095 + wBreeze * 0.14) * (1.0 - depthK * 0.38) * (1.0 - isOled * 0.55);

        float foreCrest = exp(-max(0.0, uv.y - foreV) * 72.0) * smoothstep(-aaHill, aaHill * 2.5, uv.y - foreV);
        mdwCol += mix(midRimLin, celHaloLin, 0.22) * foreCrest * mix(0.36, 0.24, isNight);

        // Damp wet meadow gloss + feathered watery specular glints & tiny splash mist (NO wireframe ovals on grass!)
        if (wetness > 0.02) {
            float wetSheen = pow(clamp(dot(nFore, normalize(sunDir3D + float3(0.0, 0.25, 1.0))), 0.0, 1.0), 16.0);
            mdwCol += mix(skyHorizLin, celCoreLin, 0.4) * wetSheen * wetness * 0.18;

            if (compact < 0.5) {
                float2 ripGrid = float2(uv.x * 6.4 * aspect, (uv.y - foreV) * 22.0);
                float2 rCell = floor(ripGrid);
                float2 rF = fract(ripGrid);
                float2 rRnd = hash22(rCell + float2(17.3, 9.1));
                if (rRnd.x > 0.54 && uv.y > foreV + 0.045) {
                    float cyc = fract(t * (0.42 + rRnd.y * 0.22) + rRnd.x * 5.7);
                    float2 rCenter = 0.24 + 0.52 * hash22(rCell + float2(3.7, 29.4));
                    float2 dr = (rF - rCenter) * float2(1.0, 2.85);
                    float dist = length(dr);
                    // Feathered soft watery sheen disc + delicate rising splash-mist sparkle at drop impact!
                    float sheenRadius = 0.08 + cyc * 0.28;
                    float wetGlow = exp(-pow(dist / max(sheenRadius, 0.04), 2.0)) * pow(1.0 - cyc, 1.45) * 0.48;
                    float softWave = exp(-pow((dist - sheenRadius * 0.85) / 0.105, 2.0)) * (1.0 - cyc) * smoothstep(0.0, 0.18, cyc) * 0.34;
                    float impactLife = exp(-cyc * 7.5);
                    float2 splashD = (rF - (rCenter + float2(0.0, -0.05 * cyc))) * float2(1.6, 1.2);
                    float splashMist = exp(-dot(splashD, splashD) * 42.0) * impactLife * 0.85;
                    mdwCol += mix(celCoreLin, skyHorizLin, 0.42) * (wetGlow + softWave + splashMist) * wetness * mix(0.32, 0.24, isNight);
                }
            }
        }

        // Grounded soft ambient occlusion & contact shadow nestled right under Mie & Mou's bellies!
        float2 shMie = float2((uv.x - mieU) * aspect / (duoUnitV * 0.44), (uv.y - (mieGroundV - duoUnitV * 0.02)) / (duoUnitV * 0.105));
        float2 shMou = float2((uv.x - mouU) * aspect / (duoUnitV * 0.50), (uv.y - (mouGroundV - duoUnitV * 0.02)) / (duoUnitV * 0.115));
        float contactShadow = max(exp(-dot(shMie, shMie) * 1.45), exp(-dot(shMou, shMou) * 1.45));
        mdwCol *= (1.0 - contactShadow * mix(0.46, 0.60, isNight));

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
            float edgeProx = clamp(distOrganic / max(brookHalfW, 1e-4), 0.0, 1.0);
            float2 flowUV = float2(signedOffset / max(brookHalfW, 1e-3), flowS * 11.5 - t * (0.72 + isPlaying * 0.62));
            float f1 = fbm4(flowUV * float2(1.6, 2.5));
            float f2 = gradNoise2D(flowUV * float2(5.2, 8.8) + float2(f1 * 1.4, -t * 0.55));
            float f3 = gradNoise2D(flowUV * float2(11.0, 16.0) - float2(0.0, t * 0.9));
            // Fine glistening sunlight caustic threads & pinpoint dancing water sparkles
            float fineCaustics = pow(clamp(1.0 - abs(f2 - 0.5) * 3.8, 0.0, 1.0), 2.4) * (0.5 + 0.5 * f3);
            float sparkle = pow(clamp(f2 * 0.55 + f3 * 0.45, 0.0, 1.0), 5.2) * smoothstep(0.14, 0.95, flowS);

            // Physical sky-tinted crystal brook: deep emerald-teal center reflecting luminous sky overhead
            float3 deepBrook = mix(foreMdwLin * 0.72, distBayLin * 0.92, 0.58);
            float3 mossyShallow = mix(foreGrassLin * 0.92, midHillLin * 0.88, 0.52);
            float3 brookBody = mix(deepBrook, mossyShallow, pow(edgeProx, 1.75));
            float3 skyRefl = mix(skyZenithLin * 0.92, skyHorizLin, 0.45 + 0.25 * flowS);

            float reflWeight = mix(0.52, 0.20, edgeProx) * (0.68 + 0.32 * f1);
            float3 waterCol = mix(brookBody, skyRefl, reflWeight);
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
    // 7. BACK-LAYER LUSH CLUSTERED MEADOW GRASS (BEHIND MIE & MOU)
    // =========================================================================
    float3 backRoot = mix(foreMdwLin, midHillLin, 0.25);
    float3 backMid  = mix(foreMdwLin, midHillLin, 0.68);
    float3 backTip  = mix(midHillLin, midRimLin, 0.62);
    float3 plumeCol = mix(midRimLin, celHaloLin, 0.42);
    // Strict vertical ceiling for foreground grass directly in front of Mie & Mou so grass cradles only their lower bases!
    float duoBaseFloorV = min(mieGroundV, mouGroundV) - duoUnitV * 0.025;

    if (compact < 0.5) {
        float4 bg1 = evaluateGrassStratum(
            uv, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            1.0, 74.0, -0.006, 0.084, 0.0021,
            duoAnchorU, duoUnitV * 1.30 / aspect, duoBaseFloorV, false,
            backRoot, backMid, backTip, plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, bg1.rgb, bg1.a);

        float4 bg2 = evaluateGrassStratum(
            uv, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            2.0, 66.0, 0.012, 0.092, 0.0023,
            duoAnchorU, duoUnitV * 1.30 / aspect, duoBaseFloorV, false,
            foreMdwLin * 0.96, mix(foreMdwLin, midHillLin, 0.52), mix(midHillLin, midRimLin, 0.54), plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, bg2.rgb, bg2.a);
    }

    // Soft warm ethereal breath glow behind Mie & Mou when playing (feathered gossamer luminescence, zero crisp geometric rings!)
    if (isPlaying > 0.01) {
        float2 duoCenterUV = float2((mieU + mouU) * 0.5, min(mieGroundV, mouGroundV) - duoUnitV * 0.42);
        float duoD = length((uv - duoCenterUV) * float2(aspect, 1.0));
        float breathWave = 0.88 + 0.12 * sin(t * 1.35);
        float auraGlow = exp(-pow(duoD / (duoUnitV * (1.35 + audio * 0.26) * breathWave), 2.0)) * mix(0.16, 0.12, isNight) * isPlaying;
        float3 warmBreathCol = mix(celHaloLin, celCoreLin, 0.52);
        col += warmBreathCol * auraGlow * (1.0 - isOled * 0.45);

        if (compact < 0.5) {
            for (int ri = 0; ri < 2; ++ri) {
                float prog = fract(t * 0.24 + float(ri) * 0.5);
                float rad = duoUnitV * (0.72 + prog * (0.92 + audio * 0.22));
                // Broad gossamer Gaussian feathering (0.095*duoUnitV) -> soft dissolving breath mist instead of thin wireframe arc!
                float ringMask = exp(-pow((duoD - rad) / (duoUnitV * 0.095), 2.0));
                float upperArc = smoothstep(0.08, -0.08, uv.y - duoCenterUV.y);
                float fade = sin(prog * 3.14159265) * (1.0 - prog * 0.58) * isPlaying;
                col += warmBreathCol * ringMask * upperArc * fade * mix(0.068, 0.052, isNight) * (1.0 - isOled * 0.40);
            }
        }
    }

    // =========================================================================
    // 8. 3D RAYMARCHED SCULPTED DEHUA PORCELAIN "MIE" & KILN-GLAZE "MOU"
    // =========================================================================
    float mieBreath = isPlaying * sin(t * 2.05) + (1.0 - isPlaying) * sin(t * 0.85) * 0.25;
    float mouBreath = isPlaying * sin(t * 1.58 + 1.15) + (1.0 - isPlaying) * sin(t * 0.70 + 1.1) * 0.25;

    // Grounded cleanly into the knoll so their bellies rest directly over the contact shadow
    float2 mieCenterUV = float2(mieU, mieGroundV - duoUnitV * 0.33);
    float2 mouCenterUV = float2(mouU, mouGroundV - duoUnitV * 0.37);
    float3 meadowBounce = mix(foreMdwLin, midRimLin, 0.38);

    float4 mouRGBA = raymarchCharacter(
        false, uv, mouCenterUV, duoUnitV * 1.05, aspect,
        mouBreath, mouBlink, celUV, isNight, isOled, wetness,
        skyZenithLin, skyHorizLin, celCoreLin, celHaloLin, meadowBounce, lightningPulse
    );
    if (mouRGBA.a > 0.001) {
        col = mix(col, mouRGBA.rgb, mouRGBA.a);
    }

    float4 mieRGBA = raymarchCharacter(
        true, uv, mieCenterUV, duoUnitV * 0.96, aspect,
        mieBreath, mieBlink, celUV, isNight, isOled, wetness,
        skyZenithLin, skyHorizLin, celCoreLin, celHaloLin, meadowBounce, lightningPulse
    );
    if (mieRGBA.a > 0.001) {
        col = mix(col, mieRGBA.rgb, mieRGBA.a);
    }

    // =========================================================================
    // 9. DENSE CLUSTERED FRONT-LAYER MEADOW GRASS CARPET & BOKEH FRAMING REEDS
    // =========================================================================
    if (compact < 0.5) {
        float3 fgRoot1 = mix(foreGrassLin, foreMdwLin, 0.55);
        float3 fgMid1  = mix(foreMdwLin, midHillLin, 0.52);
        float3 fgTip1  = mix(midHillLin, midRimLin, 0.56);

        // Stratum 3: Softly cradling Mie & Mou's bottom bases (clamped strictly below faces/muzzles!)
        float4 fg1 = evaluateGrassStratum(
            uv, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            3.0, 72.0, 0.036, 0.092, 0.0023,
            duoAnchorU, duoUnitV * 1.48 / aspect, duoBaseFloorV, true,
            fgRoot1, fgMid1, fgTip1, plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, fg1.rgb, fg1.a);

        // Stratum 4: Mid-foreground lush clumped meadow waves + sunlit wildflower specks
        float4 fg2 = evaluateGrassStratum(
            uv, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            4.0, 58.0, 0.086, 0.106, 0.0027,
            duoAnchorU, duoUnitV * 1.32 / aspect, duoBaseFloorV + 0.015, true,
            foreGrassLin * 0.90, mix(foreGrassLin, foreMdwLin, 0.72), mix(foreMdwLin, midRimLin, 0.46), plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, fg2.rgb, fg2.a);

        // Stratum 5: Lower-foreground lush meadow carpet sweeping across the slope
        float4 fg3 = evaluateGrassStratum(
            uv, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            5.0, 46.0, 0.148, 0.120, 0.0031,
            duoAnchorU, duoUnitV * 1.08 / aspect, duoBaseFloorV + 0.045, true,
            foreGrassLin * 0.78, mix(foreGrassLin, foreMdwLin, 0.45), mix(foreMdwLin, midRimLin, 0.34), plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, fg3.rgb, fg3.a);

        // Soft creamy shallow-DOF bokeh foreground framing reeds at lower corners (varied organic silhouettes)
        if (uv.y > 0.72 && (uv.x < 0.24 || uv.x > 0.76)) {
            float3 bokehBase = foreGrassLin * 0.55;
            float3 bokehTip  = mix(foreMdwLin, midRimLin, 0.28) * 0.75;
            const float reedUs[6] = { 0.025, 0.068, 0.118, 0.878, 0.928, 0.972 };
            const float reedHs[6] = { 0.225, 0.162, 0.115, 0.120, 0.172, 0.235 };
            const float reedLn[6] = { 0.32,  0.22,  0.38,  0.34,  0.24,  0.30 };
            const float reedPh[6] = { 0.4,   1.7,   2.9,   0.9,   2.1,   3.4 };
            for (int r = 0; r < 6; ++r) {
                float ru = reedUs[r];
                float rh = reedHs[r];
                float dir = (ru < 0.5) ? 1.0 : -0.75;
                float gust = windDepression(ru, t, isPlaying, wBreeze, wThunder);
                float sway = isPlaying * sin(t * 1.55 + reedPh[r]) * 0.045;
                float bend = (reedLn[r] + gust * 0.28 + sway) * dir;

                float dy = 1.02 - uv.y;
                if (dy > 0.0 && dy < rh * 1.15) {
                    float s = clamp(dy / rh, 0.0, 1.0);
                    float cx = ru + (bend * rh * pow(s, 1.72)) / aspect;
                    float dxIso = (uv.x - cx) * aspect;
                    float halfW = 0.0055 * pow(max(0.0, 1.0 - s * 0.92), 0.78);
                    float bokehBlur = 0.0115;
                    float mask = (1.0 - smoothstep(halfW - bokehBlur * 0.3, halfW + bokehBlur, abs(dxIso)))
                               * smoothstep(rh * 1.05, rh * 0.82, dy);
                    float3 rCol = mix(bokehBase, bokehTip, pow(s, 1.2));
                    col = mix(col, rCol, mask * 0.46);
                }
            }
        }
    }

    // =========================================================================
    // 10. FOREGROUND AAA WEATHER PHYSICS (ALL 6 SOUNDSCAPES CLEARLY DISTINCT)
    // =========================================================================

    // A. Multi-plane Volumetric Mountain Valley Fog Ribbon (`.mistWhite`)
    if (wMist > 0.01) {
        float2 fogP1 = float2(uv.x * 2.4 - t * 0.032, uv.y * 5.6);
        float2 fogP2 = float2(uv.x * 3.8 + t * 0.022, uv.y * 8.2 + 3.7);
        float fn1 = fbm5(fogP1 + float2(fbm4(fogP1 * 0.7) * 0.6, 0.0));
        float fn2 = fbm4(fogP2);

        float rib1 = exp(-pow((uv.y - (0.50 + 0.024 * sin(uv.x * 5.2 + t * 0.18))) / 0.088, 2.0)) * fn1;
        float rib2 = exp(-pow((uv.y - (0.67 + 0.020 * cos(uv.x * 4.4 - t * 0.15))) / 0.082, 2.0)) * fn2;
        float rib3 = exp(-pow((uv.y - (0.85 + 0.016 * sin(uv.x * 6.0 + t * 0.22))) / 0.072, 2.0)) * fn1;

        float duoClear = 1.0 - 0.65 * exp(-pow((uv.x - duoAnchorU) * aspect / (duoUnitV * 1.55), 2.0)
                                          -pow((uv.y - (mieGroundV - duoUnitV * 0.35)) / (duoUnitV * 1.05), 2.0));
        float mistAlpha = (rib1 * 0.50 + rib2 * 0.42 + rib3 * 0.26 * duoClear) * wMist * mix(0.76, 0.52, isNight);
        // Warm horizon-kissed porcelain mist (absorbs golden dusk glow beautifully!)
        float duskWarmth = smoothstep(0.65, 0.96, p) * (1.0 - isNight);
        float3 duskGlow = srgbToLinear(float3(0.96, 0.76, 0.56));
        float3 mistTint = mix(valleyMistLin, mix(celHaloLin, celCoreLin, 0.45), 0.28 + duskWarmth * 0.22);
        mistTint = mix(mistTint, duskGlow, duskWarmth * 0.24);
        col = mix(col, mistTint, clamp(mistAlpha, 0.0, 0.66));
    }

    // B. Makoto-Shinkai Silky Fine Multi-Depth Diagonal Rain Curtain (`.rainBrown` & `.distantThunder`)
    if (wetness > 0.01) {
        float rainHaze = smoothstep(0.95, 0.20, uv.y) * wetness * mix(0.08, 0.05, isNight) * (1.0 - isOled * 0.7);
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
            float dropHead = 0.15 + 0.72 * rnd.y;
            float dropLen = (rl == 0) ? 0.52 : ((rl == 1) ? 0.44 : 0.36);
            float localY = (dropHead - f.y) / dropLen;
            if (localY >= -0.02 && localY <= 1.02) {
                float taper = clamp(1.0 - localY, 0.0, 1.0);
                float headDot = exp(-pow(localY / 0.08, 2.0)) * 0.38;
                float streakW = mix(0.00028, (rl == 0 ? 0.00078 : 0.00050), pow(taper, 0.75)) + pxY * 0.55;
                float streakMask = exp(-pow(dx / streakW, 2.0))
                                 * smoothstep(1.0, 0.08, localY)
                                 * smoothstep(-0.02, 0.02, localY);
                float layerAlpha = (rl == 0) ? 0.34 : ((rl == 1) ? 0.22 : 0.13);
                float densityCut = (rl == 0) ? 0.48 : ((rl == 1) ? 0.38 : 0.30);
                float visible = step(densityCut, hash12(id + float2(5.1, float(rl) * 19.0)));
                col += rainCol * streakMask * (0.42 + 0.58 * taper + headDot) * layerAlpha * wetness * visible * mix(1.0, 0.80, isNight);
            }
        }
    }

    // C. Feathered Luminous Wind-Stream Silk Ribbons (`.breezePink`)
    if (wBreeze > 0.01 && compact < 0.5) {
        for (int wb = 0; wb < 4; ++wb) {
            float baseV = 0.22 + float(wb) * 0.145;
            float spd = 0.11 + float(wb) * 0.022;
            float centerU = fract((isPlaying > 0.01 ? t * spd : 0.0) + float(wb) * 0.27 + 0.18) * 1.35 - 0.18;
            float du = uv.x - centerU;
            float ribbonSpan = 0.25 + float(wb % 2) * 0.08;
            if (abs(du) < ribbonSpan) {
                float along = du / ribbonSpan;
                float curl = sin(uv.x * 7.8 + t * 1.15 + float(wb) * 1.7) * 0.018
                           + cos(uv.x * 13.5 - t * 0.8 + float(wb)) * 0.006;
                float dv = uv.y - (baseV + curl);
                float env = pow(max(0.0, 1.0 - along * along), 1.80);
                float thickness = 0.0018 + 0.0032 * env;
                float ribbon = exp(-pow(dv / thickness, 2.0)) * env;
                float halo = exp(-pow(dv / (thickness * 3.8), 2.0)) * env * 0.22;
                float3 windCol = mix(celCoreLin, skyHorizLin, 0.22);
                col += windCol * (ribbon * 0.28 + halo * 0.14) * wBreeze * mix(1.0, 0.62, isNight) * (1.0 - isOled * 0.55) * oledZenithGate;
            }
        }
    }

    // D. Drifting Sunlit Dandelion / Seed Fluff Bokeh Motes
    if (compact < 0.5 && isOled < 0.5) {
        float moteBoost = mix(0.40, 0.95, wBreeze) * (1.0 - wetness * 0.74);
        if (moteBoost > 0.05) {
            for (int mi = 0; mi < 10; ++mi) {
                float mf = float(mi);
                float2 mSeed = hash22(float2(mf * 3.17, 11.4));
                float spd = (0.028 + mSeed.x * 0.024) * (1.0 + wBreeze * 0.9);
                float mu = fract(mSeed.x + (isPlaying > 0.01 ? t * spd : 0.0)) * 1.12 - 0.06;
                float mv = 0.44 + mSeed.y * 0.36 + sin(t * (0.7 + mSeed.y * 0.5) + mf * 2.1) * 0.025;
                float2 dm = (uv - float2(mu, mv)) * float2(aspect, 1.0);
                float d = length(dm);
                float r = 0.0026 + mSeed.y * 0.0026;
                float bokeh = exp(-pow(d / (r * 2.4), 2.0)) * 0.30 + exp(-pow(d / r, 2.0)) * 0.68;
                col += mix(celCoreLin, celHaloLin, 0.3) * bokeh * moteBoost * mix(0.56, 0.34, isNight);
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
            float halo = exp(-pow(d / 0.014, 2.0)) * 0.34;
            float core = exp(-pow(d / 0.0030, 2.0)) * 1.05;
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
