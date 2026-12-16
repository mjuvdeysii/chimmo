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
    // weatherB: x=lake swell, y=fog, z,w reserved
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

// MARK: - Shared display dithering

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

// MARK: - Shared distance functions

static inline float meadowSquare(float x) {
    return x * x;
}

#include "MeadowConcert.h"

// The print renderer does not bind a touch buffer.
fragment float4 meadowSkylightFragment(MeadowVertexOut in [[stage_in]],
                                       constant MeadowUniforms &u [[buffer(0)]]) {
    estuary::Air sky=estuary::air(u.resolution,u.time,u.ebbProgress,u.isNight,
                                 u.audioEnergy,u.weatherA,u.weatherB.xy);
    return float4(estuary::render(in.uv,sky,float4(0.),u.isOledAmber,in.position.xy),1.);
}

#include "StarLoom.h"
#include "HarmonicHouse.h"
#include "LakePavilion.h"
#include "ScoreFlight.h"
#include "FieldRibbon.h"
#include "FieldRelics.h"
