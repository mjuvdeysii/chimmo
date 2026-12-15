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

static inline float foothillSmoothV(float u) {
    float x = clamp(u, 0.0, 1.0);
    float base = 0.48 * farMountainV(x) + 0.52 * midHillV(x) + 0.012 * sin(x * 3.14159265 * 2.6 + 0.7);
    float detail = (gradNoise2D(float2(x * 5.8 + 3.4, 8.2)) - 0.5) * 0.014;
    return base + detail;
}

static inline float foothillTreeCanopy(float u) {
    float x = clamp(u, 0.0, 1.0);
    // Delicate irregular distant horizon pine/cypress micro-undulation for unmistakable painterly landscape scale
    float pine1 = 0.5 + 0.5 * sin(x * 168.0 + 0.4);
    float pine2 = 0.5 + 0.5 * sin(x * 294.0 + 1.9);
    float spire = pow(pine1 * 0.62 + pine2 * 0.38, 1.35);
    float groveMask = smoothstep(0.18, 0.85, gradNoise2D(float2(x * 22.0 + 1.7, 3.9)));
    return spire * groveMask * 0.0045;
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

struct CloudSample {
    float density;     // Crisp painterly outer cloud silhouette alpha (0..1)
    float thickness;   // Broad continuous internal optical thickness for smooth 3D volumetric shading (no hard rim bands!)
    float crown;       // Sunlit cauliflower crown height weight (0..1)
};

static inline CloudSample sampleCloudField(
    float2 uv,
    float aspect,
    float t,
    float progress,
    float2 celUV,
    float wRain,
    float wBreeze,
    float wThunder,
    float wMist,
    float isOled,
    bool includeCirrus
) {
    CloudSample res = { 0.0, 0.0, 0.0 };

    // Keep OLED top zenith completely cloud-free
    float oledGate = (isOled > 0.5) ? smoothstep(0.14, 0.30, uv.y) : 1.0;
    if (oledGate <= 0.001) return res;

    float baseLine = 0.46 + wThunder * 0.04 + wRain * 0.02;
    if (uv.y >= baseLine) return res;

    float speed = 0.0065 + wBreeze * 0.010 + wThunder * 0.006;
    float drift = t * speed + progress * 0.14;
    float overcast = clamp(wRain * 0.68 + wThunder * 0.90 + wMist * 0.22, 0.0, 1.0);

    // Aspect-corrected sky coordinates so cumulus billows are organically round, never squashed pancakes
    float2 pIso = float2(uv.x * aspect, uv.y);
    // Wide wrap period guarantees the periodic seam stays far off-screen where Gaussian weight < 0.001 (ZERO wrap seams!)
    float span = max(aspect + 2.2, 3.6);
    float halfSpan = span * 0.5;

    // 2-octave wind-curl domain warp applied BEFORE massif envelopes -> organic billowing Ghibli cumulus, ZERO clay-balloon ovals!
    float2 envWarp = float2(
        fbm2(pIso * 2.15 - float2(drift * 1.15, 0.0)) - 0.5,
        fbm2(pIso * 2.35 + float2(4.7, 2.3)) - 0.5
    );
    float2 pWarped = pIso + envWarp * float2(0.24, 0.13);
    float yW = pWarped.y;

    // 3 organic Miyazaki cumulus massifs evaluated at domain-warped pWarped (asymmetric towers + wind-trailed shoulders)
    float x1 = fmod(pWarped.x - (0.14 * aspect + drift * 0.85) + span * 4.0 + halfSpan, span) - halfSpan;
    float b1Base = exp(-dot(float2(x1 / 0.37, (yW - 0.365) / 0.090), float2(x1 / 0.37, (yW - 0.365) / 0.090)));
    float b1Peak = exp(-dot(float2((x1 + 0.07) / 0.22, (yW - 0.268) / 0.102), float2((x1 + 0.07) / 0.22, (yW - 0.268) / 0.102)));
    float b1Wing = exp(-dot(float2((x1 - 0.20) / 0.21, (yW - 0.342) / 0.070), float2((x1 - 0.20) / 0.21, (yW - 0.342) / 0.070)));
    float b1 = max(max(b1Base * 0.86, b1Peak * 0.94), b1Wing * 0.72);

    float x2 = fmod(pWarped.x - (0.83 * aspect + drift * 0.62) + span * 4.0 + halfSpan, span) - halfSpan;
    float b2Base = exp(-dot(float2(x2 / 0.43, (yW - 0.365) / 0.092), float2(x2 / 0.43, (yW - 0.365) / 0.092)));
    float b2Peak = exp(-dot(float2((x2 - 0.04) / 0.24, (yW - 0.252) / 0.110), float2((x2 - 0.04) / 0.24, (yW - 0.252) / 0.110)));
    float b2Spire = exp(-dot(float2((x2 + 0.19) / 0.20, (yW - 0.298) / 0.092), float2((x2 + 0.19) / 0.20, (yW - 0.298) / 0.092)));
    float b2 = max(max(b2Base * 0.88, b2Peak * 0.96), b2Spire * 0.84);

    float x3 = fmod(pWarped.x - (0.55 * aspect + drift * 0.44) + span * 4.0 + halfSpan, span) - halfSpan;
    float b3 = exp(-dot(float2(x3 / 0.24, (yW - 0.300) / 0.068), float2(x3 / 0.24, (yW - 0.300) / 0.068))) * 0.66;

    // Use warped yW for zenith breathing so top summits billow organically with ZERO flat horizontal tabletop!
    float topZenithBreath = mix(smoothstep(0.015, 0.10, yW) * smoothstep(0.005, 0.050, uv.y), 1.0, overcast);
    float bankBias = max(max(b1, b2), b3) * topZenithBreath;
    // Organic sky-wide storm/rain cloud cover seamlessly continuing past the top frame edge
    float stormCover = smoothstep(baseLine, baseLine - 0.14, uv.y) * overcast * 0.84;
    bankBias = max(bankBias, stormCover);

    // Gentle wide fair-weather sky clearing around the sun disc (modulated by wind warp so wisps curl organically around sun!)
    float celDist = length((uv - celUV) * float2(aspect, 1.0));
    float celDistW = celDist + envWarp.x * 0.064;
    float sunClear = mix(smoothstep(0.085, 0.29, celDistW), 1.0, clamp(overcast * 1.2 + wMist * 0.5, 0.0, 1.0));
    bankBias *= (0.28 + 0.72 * sunClear);

    float highMask = smoothstep(0.36, 0.10, uv.y) * smoothstep(0.025, 0.11, uv.y);
    float cirrusAmt = (0.34 + wBreeze * 0.28) * (1.0 - wThunder * 0.78) * (1.0 - wRain * 0.45) * (1.0 - isOled * 0.88);

    // Strictly continuous early-out: bankEnv == 0.0 at bankBias <= 0.03 -> ZERO boundary seams or white ribbons!
    if (bankBias <= 0.03 && (!includeCirrus || highMask <= 0.001 || cirrusAmt <= 0.01)) {
        return res;
    }

    float cumulus = 0.0;
    float thickness = 0.0;
    float crown = 0.0;

    if (bankBias > 0.03) {
        // Pure plump Ghibli cumulus billows via unfolded multi-scale domain-warped gradient fBM (ZERO ridged pits/spikes!)
        float2 q = float2(pIso.x * 3.45 - drift * 1.30, uv.y * 3.65);
        float2 qW = q + envWarp * float2(1.05, 0.88);
        float billowRaw = fbm3(qW);
        float billow = clamp((billowRaw - 0.25) / 0.50, 0.0, 1.0);
        // Gentle convex cotton-puff rounding (plump full cumulus domes, smooth graceful shadow valleys — never dark pinholes!)
        float plump = pow(max(billow, 1e-4), 0.84);

        float altFrac = clamp((baseLine - uv.y) / max(baseLine - 0.07, 0.12), 0.0, 1.0);
        float p1 = clamp((gradNoise2D(float2(pIso.x * 7.4 - drift * 1.50, uv.y * 7.8 + 1.2) + envWarp * 0.85) - 0.22) / 0.56, 0.0, 1.0);
        float p2 = clamp((gradNoise2D(float2(pIso.x * 14.5 - drift * 1.85, uv.y * 15.2 + 4.3) + envWarp * 0.58) - 0.22) / 0.56, 0.0, 1.0);
        float pFine = includeCirrus
            ? clamp((gradNoise2D(float2(pIso.x * 26.0 - drift * 2.15, uv.y * 27.5 + 7.9)) - 0.22) / 0.56, 0.0, 1.0)
            : 0.5;

        float cauliflower = ((p1 - 0.48) * 0.32 + (p2 - 0.48) * 0.18 + (pFine - 0.50) * 0.08) * smoothstep(0.05, 0.48, altFrac);

        // Dense majestic cumulus core (ZERO Swiss-cheese holes!) + billowing organic perimeter carving & trailing sky wisps!
        float baseTrim = (1.0 - smoothstep(0.0, 0.20, altFrac)) * 0.26;
        float bankEnv = smoothstep(0.03, 0.22, bankBias);
        float perimeterErosion = 1.0 - smoothstep(0.36, 0.72, bankBias);
        float carveWeight = mix(0.22, 0.96, perimeterErosion);
        float rawField = bankBias * 0.88 + ((plump - 0.48) * 0.46 + cauliflower * 0.92) * carveWeight - baseTrim;
        float cloudField = max(0.0, rawField) * bankEnv;

        float threshold = 0.37 - wRain * 0.11 - wThunder * 0.16 - wMist * 0.06 + isOled * 0.09;
        float edgeSoft  = mix(0.062, 0.155, clamp(wMist + wRain * 0.45 + isOled * 0.58 + (1.0 - altFrac) * 0.34, 0.0, 1.0));
        cumulus = smoothstep(threshold, threshold + edgeSoft, cloudField);
        // Lush continuous internal billowing volume so every sub-dome rolls organically from sunlit ivory into cool periwinkle shadow!
        float internalRelief = ((plump - 0.48) * 0.24 + (p1 - 0.48) * 0.18 + (p2 - 0.48) * 0.08) * bankEnv;
        thickness = smoothstep(threshold - 0.12, threshold + 0.60, cloudField + internalRelief);
        crown = clamp(altFrac * 0.40 + plump * 0.34 + p1 * 0.18 + p2 * 0.08, 0.0, 1.0);
    }

    float cirrus = 0.0;
    if (includeCirrus && highMask > 0.001 && cirrusAmt > 0.01 && cumulus < 0.85) {
        // Delicate sweeping diagonal high-altitude mare's-tail cirrus brushed across the upper cerulean sky
        float2 qc = float2(
            pIso.x * 1.40 + uv.y * 2.65 - drift * 1.55,
            uv.y * 10.8 - pIso.x * 2.35
        );
        float nCirrus = fbm2(qc + float2(envWarp.x * 1.35, envWarp.y * 0.55));
        float fineStroke = gradNoise2D(qc * float2(1.3, 2.7) + float2(envWarp.x * 1.5, 1.9));
        float streak = smoothstep(0.48, 0.76, nCirrus) * (0.50 + 0.50 * smoothstep(0.32, 0.78, fineStroke));
        float celCirrusClear = smoothstep(0.06, 0.20, celDist);
        cirrus = streak * highMask * cirrusAmt * (1.0 - cumulus * 0.88) * celCirrusClear;
    }

    res.density   = clamp((cumulus * (0.98 + wThunder * 0.06) + cirrus) * oledGate, 0.0, 1.0);
    res.thickness = clamp((thickness + cirrus * 0.26) * oledGate, 0.0, 1.0);
    res.crown     = clamp(max(crown, smoothstep(0.02, 0.22, cirrus) * 0.94), 0.0, 1.0);
    return res;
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
    const int SEGS = 4;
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

    // Soft cushioned base stays strictly anchored to meadow plane p.y = -0.44 while upper body breathes gently
    dWool = smax(dWool, -(p.y + 0.44), 0.15);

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

    // 1. Iconic plump deep slate-indigo kiln-glazed dome body (anchored cleanly on meadow plane p.y = -0.47)
    float dBody = sdEllipsoid(q - float3(0.0, 0.00, 0.0), float3(0.58, 0.49, 0.50));
    dBody = smax(dBody, -(p.y + 0.47), 0.16);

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
        albedo = srgbToLinear(mix(float3(0.905, 0.928, 0.902), float3(0.75, 0.83, 0.81), isNight * 0.45));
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
        float3 botHex = srgbToLinear(float3(0.14, 0.23, 0.37));
        float3 topHex = srgbToLinear(float3(0.32, 0.47, 0.63));
        albedo = mix(botHex, topHex, zenithGrad);
        roughness = 0.24;
        clearcoat = 0.58;
        sssAmount = 0.10;
        sssTint = srgbToLinear(float3(0.55, 0.78, 0.88));
    } else if (matID == 6) {
        // Mou Luminous Milk-Porcelain Muzzle
        albedo = srgbToLinear(mix(float3(0.91, 0.935, 0.91), float3(0.76, 0.84, 0.82), isNight * 0.45));
        roughness = 0.28;
        clearcoat = 0.44;
        sssAmount = 0.32;
    } else {
        // Mou Slender Ivory-Porcelain Crescent Horns (matID == 7)
        albedo = srgbToLinear(float3(0.92, 0.945, 0.925));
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
    bool isCatchlight = false;

    // Mie Facial Features (gracefully spaced, expressive obsidian porcelain eyes + rosy cheeks + serene smile)
    if (matID == 2 && localP.z > 0.18) {
        float2 cheekD = float2(abs(localP.x) - 0.215, localP.y + 0.048) / float2(0.088, 0.052);
        float blush = exp(-dot(cheekD, cheekD) * 1.6) * mix(0.30, 0.16, isNight) * (1.0 - isOled * 0.72);
        albedo = mix(albedo, srgbToLinear(float3(0.92, 0.56, 0.50)), blush);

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
                albedo = mix(albedo, float3(1.05), max(c1 * 0.96, c2 * 0.45) * eyeM);
            }
        }

        // Delicate serene smile curve
        float dSmile = sdArc2D(float2(localP.x, -(localP.y + 0.036)), 0.050, 0.72);
        float smileM = 1.0 - smoothstep(0.006, 0.014, dSmile);
        albedo = mix(albedo, srgbToLinear(float3(0.26, 0.36, 0.34)), smileM * 0.65);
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
        return mix(float3(1.04), celCoreLin * 1.04, isOled * 0.8);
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
    if (isEyePixel) specColor *= 1.35;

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

    float maxRadius = isMie ? 0.96 : 1.06;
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
    int hitMat = 0;
    float3 hitLocalP = float3(0.0);

    for (int i = 0; i < 22; ++i) {
        float3 p = ro + rd * t;
        DuoHit h = isMie ? evalMieSDF(p, breath) : evalMouSDF(p, breath);
        if (h.dist < 0.0018) {
            hitT = t;
            hitMat = h.matID;
            hitLocalP = h.localP;
            break;
        }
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
    float hillV,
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
    float depthSpreadV,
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
    float rootEstimate = hillV + depthOffsetV;
    if (uv.y < rootEstimate - heightScale * 1.65 - depthSpreadV * 0.5 || uv.y > rootEstimate + depthSpreadV * 0.65 + 0.075) {
        return float4(0.0);
    }

    float colF = uv.x * colCount;
    float baseCol = floor(colF);

    float3 premulRGB = float3(0.0);
    float accumA = 0.0;

    float streamStartY = (wStream > 0.20) ? midHillV(0.35) : 1.0;

    for (int dc = -1; dc <= 1; ++dc) {
        float cIdx = baseCol + float(dc);
        float2 rnd = hash22(float2(cIdx, layerSeed * 19.37));
        float rnd3 = hash12(float2(cIdx * 1.73, layerSeed * 43.11));

        // Organic irregular clumping density so grass grows in thick, natural Ghibli meadow tufts
        float clumpU = (cIdx + 0.06 + rnd.x * 0.88) / colCount;
        if (clumpU < -0.02 || clumpU > 1.02) continue;

        float clumpField = gradNoise2D(float2(clumpU * 11.5 + layerSeed * 2.7, layerSeed * 5.3));
        // Minimal empty skip rate for thick, abundant, breezy Studio Ghibli grassland
        if (clumpField < 0.12 && rnd3 < 0.28) continue;

        // Hoist per-clump terrain height, wind gust, and sun alignment outside sub-blade loop (2x fewer ridge/trig evals!)
        float baseHillV = foreMeadowV(clumpU);
        float gust = windDepression(clumpU, t, isPlaying, wBreeze, wThunder);
        float sunAlign = exp(-abs(clumpU - celestialUV.x) * 1.9);
        float inDuo = exp(-pow((clumpU - duoAnchorU) / max(duoHalfSpanU, 0.055), 2.0));
        float clumpBoost = smoothstep(0.16, 0.76, clumpField);

        // Evaluate a natural 2-blade organic fanning tuft inside each clump
        for (int sub = 0; sub < 2; ++sub) {
            float subF = float(sub);
            float2 sRnd = (sub == 0) ? rnd : hash22(float2(cIdx * 3.11 + 17.0, layerSeed * 29.7));
            float sRnd3 = (sub == 0) ? rnd3 : hash12(float2(cIdx * 5.23 + 9.0, layerSeed * 61.3));
            // Secondary tuft blade fills out clusters organically
            if (sub == 1 && clumpField < 0.16 && sRnd3 < 0.22) continue;

            float rootU = clumpU + (subF * 2.0 - 1.0) * (0.0020 + sRnd.x * 0.0036) / max(aspect, 0.6);
            float rootV = baseHillV + depthOffsetV + (sRnd.y - 0.5) * depthSpreadV + (isForeground ? inDuo * 0.016 : 0.0);

            float dy = rootV - uv.y;
            if (dy < -0.002 || dy > heightScale * 1.48) continue;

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

            float flutter = isPlaying * sin(t * (1.75 + sRnd3 * 1.35) + sRnd.x * 6.283) * 0.052;
            // Varied natural tuft splay: primary & companion blades fan organically in wind waves
            float tuftFan = (sub == 0) ? ((sRnd.y - 0.38) * 0.25) : ((sRnd.y - 0.62) * 0.35 - 0.08);
            float bendDir = 0.14 + tuftFan + gust * (0.48 + sRnd3 * 0.16) + flutter;

            float bladeH = heightScale * (0.58 + sRnd3 * 0.58) * (0.86 + 0.32 * clumpBoost + 0.18 * nearBrookBank) * (1.0 - gust * 0.18);
            if (isForeground && inDuo > 0.08) {
                // Gently cradle the bottom 8-12% of Mie & Mou's bellies while staying strictly below Mie's smile & Mou's muzzle
                float maxAllowedRise = max(0.008, rootV - duoBaseFloorV);
                bladeH = min(bladeH * (1.0 - inDuo * 0.44), maxAllowedRise * 1.04);
            }
            float tipRise = bladeH * max(0.46, 1.0 - gust * 0.25);

            if (dy > tipRise * 1.24) continue;

            float s = clamp(dy / max(tipRise, 1e-4), 0.0, 1.0);
            float curvePow = 1.62 + sRnd.x * 0.42;
            float curveX = (bendDir * bladeH * pow(s, curvePow)) / aspect;
            float dxIso = (uv.x - (rootU + curveX)) * aspect;

            // Crisp tapered botanical grass blade silhouette (broad velvety base -> slender pointed tip)
            float widthVar = 0.78 + sRnd.y * 0.58;
            float halfW = widthScale * widthVar * pow(max(0.0, 1.0 - s * 0.92), 0.84);
            float aa = max(pxY * 1.15, 0.00075);
            // Seamless root fade matching the painted emerald meadow turf underneath (zero floating blade roots!)
            float rootFade = smoothstep(0.0, 0.38, s);
            float tipFade  = smoothstep(1.03, 0.90, dy / max(tipRise, 1e-4));
            float inBlade = (1.0 - smoothstep(halfW - aa * 0.35, halfW + aa, abs(dxIso))) * rootFade * tipFade;

            if (inBlade > 0.004) {
                // Rich velvety botanical emerald-celadon blade body + warm sunlit spring chlorophyll vitality
                float daySun = (1.0 - isNight) * (1.0 - isOled) * (1.0 - wMist * 0.55);
                float3 col = mix(rootColLin, midColLin, smoothstep(0.0, 0.54, s));
                col = mix(col, tipColLin, smoothstep(0.56, 1.0, s));
                col = mix(col, srgbToLinear(float3(0.18, 0.48, 0.28)), 0.24 * daySun * smoothstep(0.10, 0.75, s));
                col += srgbToLinear(float3(0.08, 0.20, 0.02)) * smoothstep(0.20, 0.90, s) * daySun * (0.22 + 0.22 * sRnd.x);
                // Warm golden-jade backlit translucency strictly on the slender upper 30% tips (never chalky!)
                float tipBacklit = pow(s, 2.15) * smoothstep(0.66, 1.0, s);
                float3 sssTipTint = mix(tipColLin, mix(celHaloLin, srgbToLinear(float3(0.95, 0.90, 0.42)), 0.46 * daySun), 0.50);
                col += sssTipTint * tipBacklit * (0.24 + 0.38 * sunAlign) * (1.0 - wMist * 0.38);
                // Natural botanical tonal depth + sunlit wind-wave warmth
                col *= (0.90 + sRnd.x * 0.22 + gust * 0.10);

                float a = inBlade * (isForeground ? 0.88 : 0.72) * mix(1.0, 0.82, inDuo * float(isForeground));
                premulRGB += col * a * (1.0 - accumA);
                accumA = clamp(accumA + a * (1.0 - accumA), 0.0, 1.0);
            }

            // Delicate painterly daytime meadow wildflowers (tiny warm ivory daisies & buttercup-gold specks, outside Mie & Mou's cradle, zero night/OLED!)
            if (isForeground && sub == 0 && isNight < 0.30 && isOled < 0.5 && inDuo < 0.22 && sRnd3 > 0.84 && clumpField > 0.40) {
                float flS = 0.52 + sRnd.x * 0.30;
                float flU = rootU + (bendDir * bladeH * pow(flS, curvePow)) / aspect;
                float flV = rootV - tipRise * flS;
                float2 flDp = float2((uv.x - flU) * aspect, uv.y - flV);
                float flDist = length(flDp);
                float flRad = 0.0036 + sRnd.y * 0.0020;
                if (flDist < flRad * 2.5) {
                    float flAng = atan2(flDp.y, flDp.x) + sRnd.x * 6.283;
                    float petalMod = 0.82 + 0.18 * cos(flAng * 5.0);
                    float rNorm = flDist / max(flRad * petalMod, 1e-4);
                    float petalMask = 1.0 - smoothstep(0.54, 1.10, rNorm);
                    float softHalo = exp(-rNorm * rNorm * 0.75) * 0.22;
                    float coreMask = 1.0 - smoothstep(0.18, 0.46, flDist / max(flRad, 1e-4));

                    float isButtercup = step(0.54, sRnd.y);
                    float3 daisyPetal = srgbToLinear(float3(1.0, 0.98, 0.90));
                    float3 daisyHeart = srgbToLinear(float3(0.99, 0.78, 0.22));
                    float3 buttercupCol = srgbToLinear(float3(1.0, 0.86, 0.34));
                    float3 buttercupHeart = srgbToLinear(float3(0.94, 0.64, 0.16));

                    float3 petalCol = mix(
                        mix(daisyPetal, daisyHeart, coreMask * 0.86),
                        mix(buttercupCol, buttercupHeart, coreMask * 0.52),
                        isButtercup
                    );
                    float dayFade = (1.0 - smoothstep(0.05, 0.30, isNight)) * (1.0 - wMist * 0.48) * (1.0 - wThunder * 0.35);
                    float flA = clamp((petalMask * 0.90 + softHalo) * dayFade * (0.80 + 0.20 * sunAlign), 0.0, 0.92);
                    if (flA > 0.01) {
                        premulRGB += petalCol * flA * (1.0 - accumA);
                        accumA = clamp(accumA + flA * (1.0 - accumA), 0.0, 1.0);
                    }
                }
            }

            // Feathery luminous reed panicle tuft on ~14% of tall companion blades outside duo window
            if (sub == 0 && sRnd3 > 0.86 && inDuo < 0.34) {
                float tipU = rootU + (bendDir * bladeH) / aspect;
                float tipV = rootV - tipRise;
                float2 dp = float2((uv.x - tipU) * aspect, uv.y - tipV);
                float2 tanDir = normalize(float2(bendDir * 1.45, -0.82));
                float2 normDir = float2(-tanDir.y, tanDir.x);
                float along = dot(dp, tanDir);
                float across = dot(dp, normDir);
                float plumeLen = bladeH * 0.24;
                float plumeEnv = exp(-pow((along - plumeLen * 0.20) / max(plumeLen * 0.50, 1e-4), 2.0))
                               * exp(-pow(across / max(plumeLen * (0.14 + max(0.0, along) * 0.85), 1e-4), 2.0));
                float wisp = 0.68 + 0.32 * sin(across * 360.0 + along * 110.0 + sRnd.x * 12.0);
                float plumeA = clamp(plumeEnv * wisp * (isForeground ? 0.48 : 0.34), 0.0, 0.64);
                if (plumeA > 0.005) {
                    float3 pCol = mix(plumeColLin, mix(celCoreLin, celHaloLin, 0.40), 0.36);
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

    // Precompute analytical prairie ridges once per fragment for lossless opaque early-out
    float farV = farMountainV(uv.x);
    float midV = midHillV(uv.x);
    float clampedU = clamp(uv.x, 0.0, 1.0);
    float footSmoothV = 0.48 * farV + 0.52 * midV
                      + 0.012 * sin(clampedU * 3.14159265 * 2.6 + 0.7)
                      + (gradNoise2D(float2(clampedU * 5.8 + 3.4, 8.2)) - 0.5) * 0.014;
    float foreV = foreMeadowV(uv.x);
    float aaHill = pxY * 1.6;

    bool skyVisible = (uv.y <= farV + aaHill * 2.5);
    bool behindMid  = (uv.y <= midV + aaHill * 2.5);
    bool behindFore = (uv.y <= foreV + aaHill * 2.5);

    float2 celUV = u.celestialUV;
    float oledZenithGate = (isOled > 0.5) ? smoothstep(0.08, 0.24, uv.y) : 1.0;
    float dayClarity = (1.0 - isNight) * (1.0 - isOled) * (1.0 - wMist * 0.80) * (1.0 - wThunder * 0.82);
    float duskGold = smoothstep(0.62, 0.96, p) * (1.0 - isNight) * (1.0 - isOled);

    // =========================================================================
    // 1–5. SKY, STARS, SUN/MOON, VOLUMETRIC CLOUDS, GOD RAYS & BIRDS (EARLY-OUT)
    // =========================================================================
    float3 skyCol = float3(0.0);

    if (skyVisible) {
        // 1. PHYSICAL RAYLEIGH + MIE ATMOSPHERIC SKY (Luminous Summer Cerulean-Celadon Zenith -> Warm Ivory-Apricot Horizon!)
        float skyT1 = smoothstep(0.0, 0.44, uv.y);
        float skyT2 = smoothstep(0.30, 0.70, uv.y);
        float3 richSkyZenith = mix(
            skyZenithLin * mix(0.60, 1.0, isNight),
            srgbToLinear(float3(0.16, 0.52, 0.76)),
            0.48 * dayClarity * (1.0 - duskGold * 0.65)
        );
        float3 richSkyMid = mix(
            skyMidLin * mix(0.86, 1.0, isNight),
            srgbToLinear(float3(0.42, 0.75, 0.88)),
            0.34 * dayClarity * (1.0 - duskGold * 0.70)
        );
        float3 warmHorizBase = mix(
            skyHorizLin,
            srgbToLinear(float3(1.0, 0.94, 0.80)),
            0.40 * dayClarity * (1.0 - duskGold * 0.50)
        );
        warmHorizBase = mix(warmHorizBase, srgbToLinear(float3(0.98, 0.70, 0.50)), duskGold * 0.40);

        skyCol = mix(richSkyZenith, richSkyMid, skyT1);
        skyCol = mix(skyCol, warmHorizBase, skyT2);

        float2 dCelIso = (uv - celUV) * float2(aspect, 1.0);
        float celDist = length(dCelIso);

        // Warm sunlit ivory-apricot horizon Mie scattering glow beneath sun/moon (cool zenith vs warm sun harmony!)
        float horizScatter = exp(-pow((uv.x - celUV.x) * aspect * 0.92, 2.0))
                           * exp(-pow((uv.y - 0.48) * 2.8, 2.0));
        float3 horizScatterCol = mix(celHaloLin, srgbToLinear(float3(1.0, 0.87, 0.64)), 0.46 * dayClarity);
        horizScatterCol = mix(horizScatterCol, srgbToLinear(float3(1.0, 0.64, 0.44)), duskGold * 0.48);
        skyCol += horizScatterCol * horizScatter * mix(0.42, 0.16, isNight) * (1.0 - isOled * 0.85);

        // Multi-lobe atmospheric solar/lunar Mie aureole
        float celestialVeil = 1.0 - wRain * 0.24 - wThunder * 0.30 - wMist * 0.10;
        float mieWide  = exp(-celDist * mix(2.3, 3.0, isNight)) * mix(0.36, 0.22, isNight);
        float mieTight = exp(-celDist * 7.8) * mix(0.50, 0.30, isNight);
        skyCol += (celHaloLin * mieWide + celCoreLin * mieTight) * celestialVeil * (1.0 - isOled * 0.62);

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
                float band = exp(-pow((uv.y - 0.24 + (uv.x - 0.5) * 0.26) * 5.2, 2.0));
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

        // 3. LUMINOUS SCULPTED SUN / 3D CRESCENT MOON + GOSSAMER ACOUSTIC HALOS
        float celR = (compact > 0.5) ? 0.072 : 0.065;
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
            float corona = exp(-pow(celDist / (celR * 2.05), 1.55)) * 0.44 * celestialVeil;
            skyCol += mix(celHaloLin, celCoreLin, 0.45) * corona;

            if (discMask > 0.001) {
                float2 sLocal = dCelIso / celR;
                float2 hlOff = sLocal - float2(-0.22, -0.25);
                float pearlGrad = clamp(length(hlOff) * 0.76, 0.0, 1.0);
                float3 warmLimb = mix(celHaloLin * 1.08, srgbToLinear(float3(0.96, 0.72, 0.46)), 0.38);
                float3 sunCol = mix(celCoreLin * 1.24, warmLimb, smoothstep(0.0, 1.0, pearlGrad));
                skyCol = mix(skyCol, sunCol, discMask * celestialVeil);
            }
        }

        // 4. SCULPTURAL MIYAZAKI / SHINKAI CUMULUS CLOUDS + CONTINUOUS VOLUMETRIC LIGHTING + STORM LIGHTNING
        float cloudDensity = 0.0;
        if (uv.y < 0.50) {
            CloudSample cs = sampleCloudField(uv, aspect, t, p, celUV, wRain, wBreeze, wThunder, wMist, isOled, true);
            cloudDensity = cs.density;

            if (cloudDensity > 0.004) {
                // Tight directional optical-depth tap (0.024 -> smaller than one cauliflower lobe -> ZERO uniform flat rim band!)
                float2 toCel = celUV - uv;
                float2 lightVec = normalize(toCel + float2(1e-4, -0.48 * (1.0 - wThunder * 0.65)));
                float2 stepDir = lightVec * float2(0.024 / aspect, 0.024);
                CloudSample csLight = sampleCloudField(uv + stepDir, aspect, t, p, celUV, wRain, wBreeze, wThunder, wMist, isOled, false);

                // Smooth Beer-Lambert attenuation blending local thickness + directional occlusion so lighting rolls organically over every puff!
                float opticalDepth = csLight.thickness * 1.30 + cs.thickness * 0.42 + max(0.0, csLight.thickness - cs.thickness) * 1.95;
                float transmittance = exp(-opticalDepth * mix(1.38, 2.35, wetness));
                float thinEdge = (1.0 - cs.thickness * 0.72) * smoothstep(0.04, 0.55, cloudDensity);
                float forwardScatter = exp(-celDist * 3.0) * smoothstep(0.07, 0.24, celDist) * mix(0.56, 0.34, isNight) * (1.0 - isOled * 0.65);

                // True 3-Zone Makoto Shinkai Chiaroscuro: organic roll-off from warm cream crown -> airy pearl -> periwinkle underside!
                float litRaw = clamp(transmittance * 0.62 + cs.crown * 0.44 + forwardScatter * 0.22, 0.0, 1.0);
                float litFactor = smoothstep(mix(0.18, 0.26, wetness), mix(0.86, 0.93, wetness), litRaw);

                float3 fairDayShadow = mix(skyZenithLin * 0.70, srgbToLinear(float3(0.28, 0.46, 0.66)), 0.48 * (1.0 - duskGold * 0.45));
                fairDayShadow = mix(fairDayShadow, srgbToLinear(float3(0.36, 0.32, 0.50)), duskGold * 0.46);
                float3 rainDayShadow = mix(skyZenithLin * 0.46, srgbToLinear(float3(0.24, 0.36, 0.48)), 0.42);
                float3 coolDayShadow = mix(fairDayShadow, rainDayShadow, clamp(wetness * 1.15, 0.0, 1.0));
                float3 stormDarkBase = srgbToLinear(float3(0.07, 0.08, 0.16));
                float3 shadowCol = mix(coolDayShadow, cloudBodyLin * 0.72, isNight);
                shadowCol = mix(shadowCol, stormDarkBase, wThunder * mix(0.48, 0.76, isNight));
                if (isOled > 0.5) {
                    shadowCol = cloudBodyLin * 0.72;
                }

                float3 midBase = mix(cloudBodyLin, cloudRimLin, 0.70) * 1.06;
                midBase = mix(midBase, srgbToLinear(float3(0.96, 0.78, 0.66)), duskGold * 0.40);
                float3 midCloudCol = mix(shadowCol, midBase, 0.74);

                float3 warmCrownTint = mix(srgbToLinear(float3(1.0, 0.95, 0.85)), srgbToLinear(float3(1.0, 0.74, 0.52)), duskGold * 0.75);
                float3 sunlitCol = mix(cloudRimLin * 1.16, warmCrownTint, 0.44 * (1.0 - isNight) * (1.0 - isOled) + duskGold * 0.24);
                if (isNight > 0.5 || isOled > 0.5) {
                    sunlitCol = mix(cloudRimLin * 1.12, mix(celCoreLin, celHaloLin, 0.28) * 1.16, 0.44 + forwardScatter * 0.20);
                }
                if (wThunder > 0.5 && isNight > 0.5) {
                    sunlitCol = mix(cloudRimLin * 0.78, celHaloLin * 0.88, 0.36);
                }

                float3 cloudCol = mix(shadowCol, midCloudCol, smoothstep(0.0, 0.50, litFactor));
                cloudCol = mix(cloudCol, sunlitCol, smoothstep(0.42, 0.95, litFactor));

                // Golden Hour peach-rose alpenglow kissing cloud bases softly from below
                float baseAlpenglow = (1.0 - smoothstep(0.10, 0.65, cs.crown)) * duskGold * (1.0 - wThunder * 0.60);
                cloudCol += srgbToLinear(float3(0.98, 0.56, 0.42)) * baseAlpenglow * 0.28;

                // Soft backlit golden silver-lining along sun-facing wisps
                float3 silverLiningTint = mix(mix(celCoreLin, celHaloLin, 0.35), srgbToLinear(float3(1.0, 0.92, 0.74)), 0.46 * dayClarity);
                cloudCol += silverLiningTint * (forwardScatter * (0.40 + 0.60 * thinEdge) + thinEdge * litFactor * 0.16 * dayClarity) * 0.50;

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
    }

    float3 col = skyCol;

    float3 sunDir3D = normalize(float3(
        clamp((celUV.x - 0.5) * 2.0, -0.85, 0.85),
        clamp(0.62 - celUV.y * 0.65, 0.22, 0.85),
        0.58
    ));

    // =========================================================================
    // 6. FIVE-PLANE 3D-LIT SCULPTED MOUNTAIN & MEADOW TOPOGRAPHY (EARLY-OUT)
    // =========================================================================
    if (behindMid) {
        // --- PLANE 1: Far Mountain Range (Crisp 3D Sunlit Ridge Facets vs Misty Celadon Shadow Valleys) ---
        float farMask = smoothstep(farV - aaHill, farV + aaHill, uv.y);
        if (farMask > 0.001) {
            float dvdu = (farMountainV(uv.x + 0.0035) - farV) / 0.0035;
            float facet = (gradNoise2D(float2(uv.x * 16.0 + uv.y * 5.2, uv.y * 12.0)) - 0.5) * 0.86;
            float3 nFar = normalize(float3(-dvdu * 2.60 + facet * 0.68, 1.0, 0.58));
            float litFar = clamp(dot(nFar, sunDir3D) * 0.78 + 0.44, 0.12, 1.24);

            float depthBelowCrest = clamp((uv.y - farV) / 0.18, 0.0, 1.0);
            float3 farBase = mix(farMtnLin, srgbToLinear(float3(0.28, 0.49, 0.65)), 0.40 * dayClarity * (1.0 - duskGold * 0.55));
            float3 mtnShadow = mix(farBase * 0.54, srgbToLinear(float3(0.18, 0.35, 0.54)), 0.44 * dayClarity * (1.0 - duskGold * 0.40));
            mtnShadow = mix(mtnShadow, srgbToLinear(float3(0.26, 0.24, 0.40)), duskGold * 0.40);
            if (isNight > 0.5 || isOled > 0.5) {
                mtnShadow = mix(farMtnLin * 0.60, skyZenithLin * 0.58, 0.24 * (1.0 - isOled));
            }
            float3 mtnSunlit = mix(farBase * 1.18, mix(cloudRimLin, srgbToLinear(float3(1.0, 0.88, 0.70)), 0.52 * dayClarity), 0.28 * (1.0 - isNight * 0.5));
            mtnSunlit = mix(mtnSunlit, srgbToLinear(float3(0.96, 0.66, 0.48)), duskGold * 0.38);
            float3 mtnCol = mix(mtnShadow, mtnSunlit, smoothstep(0.18, 0.90, litFar));

            float crestRim = exp(-max(0.0, uv.y - farV) * 82.0) * smoothstep(0.0, 0.003, uv.y - farV + 0.001);
            float sunProximity = exp(-abs(uv.x - celUV.x) * 1.85);
            float3 farRimCol = mix(mix(cloudRimLin, celHaloLin, 0.50), srgbToLinear(float3(1.0, 0.85, 0.62)), 0.56 * dayClarity);
            farRimCol = mix(farRimCol, srgbToLinear(float3(1.0, 0.66, 0.46)), duskGold * 0.56);
            mtnCol += farRimCol * crestRim * (0.30 + 0.42 * sunProximity) * mix(1.0, 0.55, isNight) * (1.0 - isOled * 0.35);
            mtnCol += srgbToLinear(float3(1.0, 0.76, 0.44)) * crestRim * lightningPulse * 0.52;

            float fogAmt = smoothstep(0.0, 1.0, depthBelowCrest) * mix(0.48, 0.36, isNight) + wMist * 0.22;
            float3 farMistTint = mix(valleyMistLin, srgbToLinear(float3(0.76, 0.87, 0.93)), 0.34 * dayClarity * (1.0 - duskGold * 0.60));
            farMistTint = mix(farMistTint, srgbToLinear(float3(0.95, 0.72, 0.56)), duskGold * 0.36);
            mtnCol = mix(mtnCol, farMistTint, clamp(fogAmt, 0.0, 0.74));

            col = mix(col, mtnCol, farMask);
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
            float3 waterBody = mix(deepOcean, aquaShallow, smoothstep(0.25, 0.96, yNorm));
            waterBody *= (0.86 + 0.28 * w3);

            float3 skyRefl = mix(skyHorizLin, mix(skyMidLin, srgbToLinear(float3(0.32, 0.64, 0.78)), 0.22 * dayClarity), 0.45 + nSea.z * 0.25);
            float3 seaCol = mix(waterBody, skyRefl, fresnel * 0.62);

            float horizDistToSun = abs(uv.x - celUV.x + nSea.x * 0.18);
            float colWidth = 0.036 + yNorm * 0.105;
            float shimmerColumn = exp(-pow(horizDistToSun / colWidth, 2.0));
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
                float crestBand = exp(-pow(distToCrest / 0.019, 2.0)) * 0.92;
                float wakeBand  = exp(-pow((distToCrest + 0.032) / 0.048, 2.0)) * smoothstep(0.02, -0.02, distToCrest) * 0.38;
                float lace = smoothstep(0.28, 0.76, gradNoise2D(float2(uv.x * 34.0 + float(tier) * 7.0, yNorm * 24.0 - t * 0.6)));
                float lifeFade = sin(surfPhase * 3.14159265);
                float foam = (crestBand + wakeBand) * (0.45 + 0.55 * lace) * lifeFade;
                float3 foamCol = mix(celCoreLin * 1.06, skyHorizLin, 0.20);
                seaCol = mix(seaCol, foamCol, clamp(foam * mix(0.80, 0.58, isNight), 0.0, 0.86));
            }

            float horizonHaze = exp(-yNorm * 13.0) * 0.52;
            seaCol = mix(seaCol, mix(skyHorizLin, valleyMistLin, 0.45), horizonHaze);

            col = mix(col, seaCol, seaMask);
        }

        // --- PLANE 2B: Foothills with 3D Sunlit Ridge Facets & Distant Horizon Pine/Cypress Silhouette ---
        float nonSea = 1.0 - wSea;
        if (nonSea > 0.01) {
            float footV = footSmoothV - foothillTreeCanopy(clampedU);
            float footMask = smoothstep(footV - aaHill, footV + aaHill, uv.y) * nonSea;
            if (footMask > 0.001) {
                float dvdu = (foothillSmoothV(uv.x + 0.0035) - footSmoothV) / 0.0035;
                float footFacet = (gradNoise2D(float2(uv.x * 14.0 - uv.y * 3.5, uv.y * 12.0 + 4.1)) - 0.5) * 0.55;
                float3 nFoot = normalize(float3(-dvdu * 2.1 + footFacet * 0.45, 1.0, 0.68));
                float litFoot = clamp(dot(nFoot, sunDir3D) * 0.64 + 0.50, 0.20, 1.20);

                float3 footRaw = mix(farMtnLin, midHillLin, 0.48);
                float3 footCool = mix(footRaw, srgbToLinear(float3(0.26, 0.48, 0.56)), 0.24 * dayClarity * (1.0 - duskGold * 0.50));
                float3 footShadow = mix(footCool * 0.66, srgbToLinear(float3(0.18, 0.36, 0.46)), 0.28 * dayClarity * (1.0 - duskGold * 0.40));
                if (isNight > 0.5 || isOled > 0.5) {
                    footShadow = mix(footRaw * 0.70, farMtnLin * 0.78, 0.24);
                }
                float3 footSunlit = mix(footCool * 1.16, mix(midRimLin, srgbToLinear(float3(0.96, 0.88, 0.70)), 0.32 * dayClarity), 0.18 * (1.0 - isNight * 0.5));
                footSunlit = mix(footSunlit, srgbToLinear(float3(0.90, 0.66, 0.50)), duskGold * 0.30);
                float3 baseFoot = mix(footShadow, footSunlit, smoothstep(0.20, 0.94, litFoot));

                float crestRim = exp(-max(0.0, uv.y - footV) * 86.0) * smoothstep(0.0, 0.003, uv.y - footV + 0.001);
                float sunAlignF = 0.45 + 0.55 * exp(-abs(uv.x - celUV.x) * 2.0);
                float3 footRimCol = mix(mix(midRimLin, celHaloLin, 0.28), srgbToLinear(float3(1.0, 0.88, 0.68)), 0.36 * dayClarity);
                footRimCol = mix(footRimCol, srgbToLinear(float3(1.0, 0.68, 0.48)), duskGold * 0.48);
                baseFoot += footRimCol * crestRim * sunAlignF * mix(0.36, 0.20, isNight) * (1.0 - isOled * 0.35);

                float depthF = clamp((uv.y - footV) / 0.17, 0.0, 1.0);
                baseFoot = mix(baseFoot, valleyMistLin, depthF * mix(0.40, 0.28, isNight) + wMist * 0.18);
                col = mix(col, baseFoot, footMask);
            }
        }

        // --- Volumetric Valley Mist Layer #1 ---
        if (uv.y > 0.42) {
            float fogN1 = fbm2(float2(uv.x * 3.2 - t * 0.022, uv.y * 8.5 + 1.4));
            float fogBand1 = exp(-pow((uv.y - (midV - 0.022)) / (0.068 + wMist * 0.055 + wetness * 0.028), 2.0));
            float fogAlpha1 = fogBand1 * (0.40 + 0.60 * fogN1) * (mix(0.32, 0.20, isNight) + wMist * 0.42 + wetness * 0.22) * (1.0 - wSea * 0.55) * (1.0 - isOled * 0.68);
            float3 valleyTint = mix(valleyMistLin, mix(celHaloLin, skyHorizLin, 0.55), 0.16 + wetness * 0.18);
            valleyTint = mix(valleyTint, srgbToLinear(float3(0.96, 0.74, 0.56)), duskGold * 0.32);
            col = mix(col, valleyTint, clamp(fogAlpha1, 0.0, 0.76));
        }
    }

    // --- PLANE 3: Midground Sunlit Jade-Meadow Pasture + Cool Drifting Cloud Shadow Pools ---
    if (behindFore) {
        float midMask = smoothstep(midV - aaHill, midV + aaHill, uv.y);
        if (midMask > 0.001) {
            float dvdu = (midHillV(uv.x + 0.0035) - midV) / 0.0035;
            float rollNoise = gradNoise2D(float2(uv.x * 6.5, (uv.y - midV) * 20.0 + 1.2));
            float3 nMid = normalize(float3(-dvdu * 1.75 + (rollNoise - 0.5) * 0.38, 1.0, 0.64));
            float litMid = clamp(dot(nMid, sunDir3D) * 0.60 + 0.50, 0.24, 1.20);

            float depthM = clamp((uv.y - midV) / 0.24, 0.0, 1.0);
            float3 midWarmBase = mix(midHillLin, midRimLin, 0.10);
            midWarmBase = mix(midWarmBase, srgbToLinear(float3(0.34, 0.62, 0.42)), 0.34 * dayClarity * (1.0 - duskGold * 0.50));
            float3 hillBase = mix(midWarmBase, mix(midHillLin, foreMdwLin, 0.58), depthM);
            float3 hillShadowCol = mix(hillBase * 0.66, srgbToLinear(float3(0.14, 0.36, 0.44)), 0.30 * dayClarity);
            float3 hillSunCol = hillBase * 1.18 + srgbToLinear(float3(0.12, 0.16, 0.02)) * dayClarity * 0.34;
            hillBase = mix(hillShadowCol, hillSunCol, smoothstep(0.24, 1.16, litMid));

            // Gentle drifting soft cool-teal cloud shadow pools so light & shadow breathe across the valley!
            float shadowDrift = t * (0.012 + wBreeze * 0.014) + p * 0.16;
            float cloudProj = fbm2(float2(uv.x * 2.4 - shadowDrift + (uv.y - midV) * 0.60, (uv.y - midV) * 4.8 + 1.8));
            float shadowPool = smoothstep(0.32, 0.74, cloudProj) * mix(0.42, 0.18, isNight) * (1.0 - wMist * 0.55) * (1.0 - isOled * 0.65);
            float3 poolTint = mix(hillBase * 0.58, srgbToLinear(float3(0.12, 0.32, 0.42)), 0.36 * dayClarity);
            hillBase = mix(hillBase, poolTint, shadowPool);

            // Travelling sunlight wind-wave sheen across mid-hill
            float windWaveMid = sin(uv.x * 7.5 - t * (1.1 + wBreeze * 0.7) + uv.y * 8.0) * 0.5 + 0.5;
            hillBase += midRimLin * windWaveMid * (0.045 + wBreeze * 0.12) * (1.0 - depthM * 0.6) * (1.0 - isOled * 0.5);

            if (wetness > 0.05) {
                float dampSpec = pow(clamp(dot(nMid, normalize(sunDir3D + float3(0.0, 0.2, 1.0))), 0.0, 1.0), 14.0);
                hillBase += mix(skyHorizLin, celCoreLin, 0.35) * dampSpec * wetness * 0.16;
            }

            float crestDist = max(0.0, uv.y - midV);
            float softRim = exp(-crestDist * 65.0) * smoothstep(-aaHill, aaHill * 2.5, uv.y - midV);
            float sunFace = 0.42 + 0.58 * exp(-abs(uv.x - celUV.x) * 1.8);
            float3 midRimTint = mix(mix(midRimLin, celHaloLin, 0.30), srgbToLinear(float3(1.0, 0.90, 0.68)), 0.32 * dayClarity);
            midRimTint = mix(midRimTint, srgbToLinear(float3(1.0, 0.70, 0.48)), duskGold * 0.46);
            hillBase += midRimTint * softRim * sunFace * mix(0.48, 0.34, isNight);
            hillBase += srgbToLinear(float3(1.0, 0.76, 0.44)) * softRim * lightningPulse * 0.45;

            float lowMistBand = smoothstep(foreV - 0.15, foreV + 0.01, uv.y);
            if (lowMistBand > 0.002) {
                float fogN2 = fbm2(float2(uv.x * 4.2 + t * 0.025, uv.y * 10.0 + 4.3));
                float lowMistAmt = lowMistBand * (0.45 + 0.55 * fogN2) * (mix(0.20 * (1.0 - dayClarity * 0.36), 0.14, isNight) + wMist * 0.36 + wetness * 0.20) * (1.0 - isOled * 0.72);
                hillBase = mix(hillBase, valleyMistLin, clamp(lowMistAmt, 0.0, 0.68));
            }

            col = mix(col, hillBase, midMask);
        }
    }

    // --- PLANE 4: Foreground Painted Ghibli Velvet Emerald Meadow Knoll ---
    float foreMask = smoothstep(foreV - aaHill, foreV + aaHill, uv.y);

    // Character anchor & scale (aspect-safe across landscape, portrait & 1024x1024 square!)
    float duoUnitV = mix(0.142 * aspect * 1.38, 0.142, smoothstep(0.48, 1.02, aspect));
    duoUnitV = clamp(duoUnitV, 0.088, 0.152) * (compact > 0.5 ? 1.12 : 1.0);
    float duoAnchorU = mix(0.62, 0.698, smoothstep(0.55, 1.38, aspect));
    float sepIso = duoUnitV * 1.18;
    float mieU = duoAnchorU - (sepIso * 0.52) / aspect;
    float mouU = duoAnchorU + (sepIso * 0.48) / aspect;
    // Character seating directly on the knoll crest + exact analytical raymarched belly-bottom coordinates
    float mieGroundV = foreMeadowV(mieU) + duoUnitV * 0.24;
    float mouGroundV = foreMeadowV(mouU) + duoUnitV * 0.27;
    float2 mieCenterUV = float2(mieU, mieGroundV - duoUnitV * 0.305);
    float2 mouCenterUV = float2(mouU, mouGroundV - duoUnitV * 0.340);
    // Exact screen-space UV y of Mie (p.y = -0.44) & Mou (p.y = -0.47) bottom rims -> zero floating gap!
    float mieBottomV = mieCenterUV.y + duoUnitV * 0.246;
    float mouBottomV = mouCenterUV.y + duoUnitV * 0.278;

    if (foreMask > 0.001) {
        float localY = max(0.0, uv.y - foreV);
        float dvdu = (foreMeadowV(uv.x + 0.0035) - foreV) / 0.0035;
        float gustLocal = windDepression(uv.x + localY * 0.35, t, isPlaying, wBreeze, wThunder);

        // Studio Ghibli painted velvet turf: directional wind-combed gouache brush strokes + sunlit chartreuse-emerald meadow patches
        float meadowPatch = gradNoise2D(float2(uv.x * 7.4 - gustLocal * 0.45, localY * 15.0 + 2.3));
        float turfStroke  = gradNoise2D(float2(uv.x * 58.0 - localY * 24.0 - gustLocal * 1.50, localY * 88.0));
        float turfGrain   = gradNoise2D(float2(uv.x * 135.0 - localY * 32.0, localY * 145.0));

        float3 nFore = normalize(float3(-dvdu * 1.45 + (meadowPatch - 0.5) * 0.28 + (turfStroke - 0.5) * 0.24, 1.0, 0.64));
        float litFore = clamp(dot(nFore, sunDir3D) * 0.54 + 0.54, 0.26, 1.18);

        float depthK = clamp(localY / 0.26, 0.0, 1.0);
        // Rich velvety botanical emerald-celadon turf mottled with warm sunlit spring-jade patches (never pale monochrome!)
        float3 deepTurf = mix(foreMdwLin, foreGrassLin, smoothstep(0.0, 0.88, depthK));
        float dayWarmth = (1.0 - isNight) * (1.0 - isOled) * (1.0 - wMist * 0.65);
        deepTurf = mix(deepTurf, srgbToLinear(float3(0.13, 0.38, 0.26)), 0.36 * dayWarmth * (1.0 - duskGold * 0.45));
        float3 sunlitPatchCol = mix(foreMdwLin, midHillLin, 0.54);
        sunlitPatchCol = mix(sunlitPatchCol, srgbToLinear(float3(0.36, 0.62, 0.36)), 0.38 * dayWarmth * (1.0 - duskGold * 0.40));
        float patchMask = smoothstep(0.24, 0.78, meadowPatch) * (0.58 + 0.42 * turfStroke) * (1.0 - depthK * 0.26);
        float3 mdwCol = mix(deepTurf, sunlitPatchCol, patchMask * 0.66);
        // Velvety painted micro-grass texture woven directly into the hillside slope
        mdwCol *= (0.86 + 0.18 * turfStroke + 0.10 * turfGrain) * mix(0.74, 1.16, litFore);

        // Travelling sunlit emerald-jade wind-wave sheen rolling across the painted velvet carpet
        float sheenPatch = smoothstep(0.28, 0.84, gustLocal) * (0.45 + 0.55 * turfStroke) * (0.75 + 0.25 * meadowPatch);
        float3 waveSheenCol = mix(mix(midHillLin, midRimLin, 0.45), celHaloLin, 0.26);
        mdwCol += waveSheenCol * sheenPatch * (0.085 + wBreeze * 0.13) * (1.0 - depthK * 0.42) * (1.0 - isOled * 0.55);

        float foreCrest = exp(-localY * 72.0) * smoothstep(-aaHill, aaHill * 2.5, uv.y - foreV);
        float3 foreRimTint = mix(mix(midRimLin, celHaloLin, 0.24), srgbToLinear(float3(1.0, 0.88, 0.66)), 0.28 * dayWarmth);
        foreRimTint = mix(foreRimTint, srgbToLinear(float3(1.0, 0.68, 0.48)), duskGold * 0.44);
        mdwCol += foreRimTint * foreCrest * mix(0.36, 0.22, isNight);

        // Damp wet meadow gloss + feathered watery specular glints & tiny splash mist (NO wireframe ovals on grass!)
        if (wetness > 0.02) {
            float wetSheen = pow(clamp(dot(nFore, normalize(sunDir3D + float3(0.0, 0.25, 1.0))), 0.0, 1.0), 16.0);
            mdwCol += mix(skyHorizLin, celCoreLin, 0.4) * wetSheen * wetness * 0.18;

            if (compact < 0.5) {
                float2 ripGrid = float2(uv.x * 6.4 * aspect, localY * 22.0);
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

        // Dual-Lobe Grounded Seating Shadow under Mie & Mou (ZERO floating shadow gap!)
        // (a) Tight dark belly-contact AO crease directly hugging their true visual bottom rims
        float2 aoMie = float2((uv.x - mieU) * aspect / (duoUnitV * 0.42), (uv.y - (mieBottomV - duoUnitV * 0.004)) / (duoUnitV * 0.068));
        float2 aoMou = float2((uv.x - mouU) * aspect / (duoUnitV * 0.48), (uv.y - (mouBottomV - duoUnitV * 0.004)) / (duoUnitV * 0.068));
        float contactAO = max(exp(-dot(aoMie, aoMie) * 1.55), exp(-dot(aoMou, aoMou) * 1.55));

        // (b) Softer wider cast meadow shadow shifted subtly opposite the live sun
        float castShiftX = clamp(-(celUV.x - duoAnchorU) * duoUnitV * 0.22, -0.025, 0.025);
        float2 castMie = float2((uv.x - (mieU + castShiftX)) * aspect / (duoUnitV * 0.56), (uv.y - (mieBottomV + duoUnitV * 0.022)) / (duoUnitV * 0.115));
        float2 castMou = float2((uv.x - (mouU + castShiftX)) * aspect / (duoUnitV * 0.62), (uv.y - (mouBottomV + duoUnitV * 0.024)) / (duoUnitV * 0.125));
        float castShadow = max(exp(-dot(castMie, castMie) * 1.35), exp(-dot(castMou, castMou) * 1.35));

        float combinedShadow = clamp(
            contactAO * mix(0.56, 0.70, isNight) + castShadow * mix(0.28, 0.36, isNight) * (1.0 - contactAO * 0.55),
            0.0, 0.78
        );
        mdwCol *= (1.0 - combinedShadow);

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
    float3 backRoot = mix(foreMdwLin, midHillLin, 0.22);
    float3 backMid  = mix(foreMdwLin, midHillLin, 0.72);
    float3 backTip  = mix(midHillLin, midRimLin, 0.34);
    float3 plumeCol = mix(midHillLin, mix(midRimLin, celHaloLin, 0.50), 0.62);
    // Lift foreground grass ceiling gently so soft velvet blades nestle around bottom 8-12% of Mie & Mou's bellies (strictly below smile & muzzle!)
    float duoBaseFloorV = min(mieBottomV, mouBottomV) - duoUnitV * 0.052;

    if (compact < 0.5) {
        float4 bg1 = evaluateGrassStratum(
            uv, foreV, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            1.0, 82.0, 0.002, 0.056, 0.094, 0.0029,
            duoAnchorU, duoUnitV * 1.30 / aspect, duoBaseFloorV, false,
            backRoot, backMid, backTip, plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, bg1.rgb, bg1.a);
    }

    // Soft warm ethereal breath glow behind Mie & Mou when playing (feathered gossamer luminescence, zero crisp geometric rings!)
    if (isPlaying > 0.01) {
        float2 duoCenterUV = float2((mieU + mouU) * 0.5, min(mieBottomV, mouBottomV) - duoUnitV * 0.36);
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

    // =========================================================================
    // 9. DENSE CLUSTERED FRONT-LAYER MEADOW GRASS CARPET & BOKEH FRAMING REEDS
    // =========================================================================
    if (compact < 0.5) {
        // Rich verdant emerald-celadon blade shading (seamless turf roots -> lively emerald body -> sunlit golden-jade tips)
        float3 fgRoot1 = mix(foreGrassLin, foreMdwLin, 0.62);
        float3 fgMid1  = mix(foreMdwLin, midHillLin, 0.72);
        float3 fgTip1  = mix(midHillLin, midRimLin, 0.36);

        // Stratum 2: Softly cradling the lower 8-12% of Mie & Mou's seated bases (strictly below smile & muzzle)
        float4 fg1 = evaluateGrassStratum(
            uv, foreV, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            3.0, 80.0, 0.040, 0.074, 0.100, 0.0031,
            duoAnchorU, duoUnitV * 1.46 / aspect, duoBaseFloorV, true,
            fgRoot1, fgMid1, fgTip1, plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, fg1.rgb, fg1.a);

        // Stratum 3: Sweeping lush foreground velvet meadow carpet + sunlit wildflower specks
        float3 fgRoot2 = mix(foreGrassLin, foreMdwLin, 0.42);
        float3 fgMid2  = mix(foreMdwLin, midHillLin, 0.58);
        float3 fgTip2  = mix(midHillLin, midRimLin, 0.32);
        float4 fg2 = evaluateGrassStratum(
            uv, foreV, aspect, t, isPlaying, isNight, isOled, wBreeze, wThunder, wMist, wStream,
            5.0, 74.0, 0.132, 0.114, 0.124, 0.0036,
            duoAnchorU, duoUnitV * 0.88 / aspect, duoBaseFloorV + 0.032, true,
            fgRoot2, fgMid2, fgTip2, plumeCol, celCoreLin, celHaloLin, celUV, pxY
        );
        col = mix(col, fg2.rgb, fg2.a);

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
    if (wMist > 0.01 && uv.y > 0.34) {
        float2 fogP1 = float2(uv.x * 2.4 - t * 0.032, uv.y * 5.6);
        float2 fogP2 = float2(uv.x * 3.8 + t * 0.022, uv.y * 8.2 + 3.7);
        float fn1 = fbm3(fogP1 + float2(gradNoise2D(fogP1 * 0.7) * 0.55, 0.0));
        float fn2 = fbm2(fogP2);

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
                float ribbon = exp(-pow(dv / thickness, 2.0)) * env;
                float halo = exp(-pow(dv / (thickness * 3.2), 2.0)) * env * 0.22;
                float duoYield = 1.0 - 0.85 * exp(-pow((uv.x - duoAnchorU) * aspect / (duoUnitV * 1.65), 2.0)
                                                  -pow((uv.y - (mieBottomV - duoUnitV * 0.30)) / (duoUnitV * 0.98), 2.0));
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
                float bokeh = exp(-pow(d / (r * 2.5), 2.0)) * 0.26 + exp(-pow(d / r, 2.0)) * 0.54;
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

#include "StarLoom.h"
