// Star Loom. All distances use the short side of the plate as one unit.
// The print, live instrument and film share the same camera and pigment curves.
struct LoomFrame {
    float2 resolution;
    float time;
    float energy;
    float4 light;    // x,y: last strike. z: impulse, w: opening
    float4 edition;  // barycentric weights for the three movements, train position
    float2 paper;    // night, amber
    float2 drift;
    float4 climate;  // soundscape index, intensity, chamber energy, pitch
};

static inline float3 pigment(float3 w, float3 jade, float3 apricot, float3 iris) {
    return w.x * jade + w.y * apricot + w.z * iris;
}

static inline float silk(float d, float r) {
    float q = d / r;
    return exp2(-q * q);
}

static inline float filament(float d, float width, float px) {
    return 1.0 - smoothstep(width - 0.56 * px, width + 0.68 * px, abs(d));
}

// Material responses shared by the four plates. Atmospheric layers are painted
// at their own depth, before the playable objects and etched line work.
namespace scorelight {
struct Air {
    float rain, brook, wind, storm, sea, fog;
    float music, pitch;
};

static inline Air read(float4 c) {
    int kind = int(c.x + .5);
    float a = sqrt(saturate(c.y));
    return {kind == 0 ? a : 0., kind == 1 ? a : 0., kind == 2 ? a : 0.,
            kind == 3 ? a : 0., kind == 4 ? a : 0., kind == 5 ? a : 0.,
            saturate(c.z)*a, saturate(c.w)};
}

// Distance is measured in units of the short side, so the reed-thin rain
// stays in proportion from a wide stage to a portrait print.
static inline float rain(float2 p, float t, float px) {
    float value = 0.;
    for (int i=0;i<2;++i) {
        float2 size = i==0 ? float2(56.,4.8) : float2(32.,3.2);
        float slant = i==0 ? .194 : .228;
        float2 q = float2(p.x+p.y*slant,p.y-(i==0?.61:1.02)*t)*size;
        q.y += fract(floor(q.x)*.75487766);
        float2 seed = hash22(floor(q)+float(i)*45.83);
        if(seed.y<.38) continue;
        float2 v = (fract(q)-float2(.22+.56*seed.x,.56+.31*seed.x))/size;
        float len = (.136+.33*seed.y)/size.y;
        float s = 1.+v.y/len;
        float edge = px*.46+.00056*seed.x;
        float streak = silk(v.x,edge)*smoothstep(.0,1.,s)*(1.-smoothstep(.97,1.01,s));
        float tip = silk(length(v),edge*1.45);
        value += (streak+.46*tip)*(.35+.59*seed.y);
    }
    return value;
}

// A drop impacting a plane. Age moves the ring out from the fixed point of contact.
static inline float impact(float2 p,float t,float px) {
    float2 q = p*float2(7.3,21.);
    q.x += fract(floor(q.y)*.61803399);
    float2 rnd = hash22(floor(q)+float2(21.,8.3));
    if (rnd.y < .53) return 0.;
    float phase = fract(t*(.57+.366*rnd.y)+8.6*rnd.x);
    float2 d = fract(q)-.5-.278*(float2(rnd.x,2.*rnd.y-1.)-.5);
    float r = length(d);
    float wave = r-.33*sqrt(phase);
    float light = silk(wave,.009+px*9.)+.41*silk(wave+.068,.013+px*5.);
    return light*smoothstep(0.,.083,phase)*(1.-smoothstep(.16,1.,phase));
}

// Long strands of caustics separate and rejoin around the current's centre.
static inline float braid(float2 p,float t,float px) {
    float n = sin(8.13*p.x-t*.86) + .47*cos(13.31*p.x+t*.67);
    float width = .036+.013*n;
    float v = p.y+.018*n+.007*cos(18.*p.x-t*1.21);
    float u = v/width;
    float core = silk(u,1.06);
    float ray = silk(v-width,.001+px)+.6*silk(v+.66*width,.0007+px);
    float fold = cos(4.11*u+1.43*n);
    float glint = silk(fold-.91,.102)*core;
    float glimmer = .63+.37*cos(16.2*p.x-3.14*t);
    return core*(.38+.19*fold)+(.53*ray+.83*glint)*glimmer;
}

// Wind sweeps three filaments through a single, finite brush stroke.
static inline float gust(float2 p,float t,float px,float offset) {
    float x = p.x-t*.17+offset;
    float lane = floor(x);
    float u = fract(x)-.5;
    float seed = hash12(float2(lane,offset+12.));
    float flow = p.y+(.036+.015*seed)*sin(5.13*p.x-t*.427+offset);
    float arc = (.045+.027*seed)*sin(6.28*u+2.6*seed);
    float d = flow+arc+.011*sin(u*9.36);
    float taper = 1.-smoothstep(.06,.495,abs(u));
    float hair = silk(d,px*.78+.00123*taper);
    float trail = silk(d-.22*arc,.001+px*.62)+.55*silk(d+.16*arc,px*.87);
    return (.67*hair+.29*trail+.176*silk(d,.019))*taper;
}

// The warm part of a thunderbank rolls slowly behind opaque cloud.
static inline float2 bank(float2 p,float t) {
    float2 q = float2(p.x*2.63-t*.046,p.y*6.31);
    float f = fbm3(q+float2(.0,.06*t));
    float d = p.y+.049*sin(p.x*6.77+t*.21)+.327*(f-.5)+.012*cos(p.x*28.-.29*t);
    float light = .33+.62*silk(p.x-.26*sin(.29*t),.368);
    float ember = light*(.65*silk(d,.077)+.35*silk(d,.007));
    return float2(1.-smoothstep(-.12,.034,d),ember);
}

// Alternate laps of a receding swell expose narrow, pearly crests.
static inline float swell(float2 p,float t,float px) {
    float phase = p.y*10.6-.32*t+.215*sin(12.1*p.x-t*.71+p.y*8.)
                +.073*sin(32.*p.x+1.04*t+11.3*p.y)+.089*cos(19.*p.x-11.7*p.y);
    float k = (fract(phase)-.5)/10.6;
    float lace = .53+.47*cos(28.*p.x+3.15*sin(phase*2.)+t);
    return silk(k,.021)*.36 + silk(k,.00164+px*.53)*(.25+.64*lace)
        + silk(k+.009,.001+px)*.31;
}

static inline float mist(float2 p,float t) {
    float n = fbm2(float2(p.x*2.57-t*.056,p.y*6.14));
    float v = p.y+.035*sin(5.7*p.x+t*.135)+.167*(n-.5);
    return (.8+.36*n)*(.64*silk(v,.091)+.21*silk(v+.078,.026)+.29*silk(v-.033,.012));
}
}

// Sketches retain the three original musical modes as times of day.
fragment float4 starLoomFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    scorelight::Air climate=scorelight::read(f.climate);
    float progress=dot(f.edition.xyz,float3(.36,.923,.543));
    float4 weather=float4(climate.rain,climate.brook,climate.wind,climate.storm);
    estuary::Air sky=estuary::air(f.resolution,f.time,progress,f.edition.z,f.energy,
                                 weather,float2(climate.sea,climate.fog));
    float4 touch=float4(f.light.xy,1.-saturate(f.light.z),saturate(f.light.z));
    return float4(estuary::render(in.uv,sky,touch,0.,in.position.xy),1.);
}

// One oriented quad per span, one per pearl. Work scales with the illuminated area.
struct LoomMark { float4 ends; float4 state; };
struct LoomInk {
    float4 position [[position]];
    float2 point;
    float4 state [[flat]];
    float span [[flat]];
    float pixel [[flat]];
};

vertex LoomInk loomInkVertex(uint v [[vertex_id]], uint i [[instance_id]],
                             constant LoomFrame &f [[buffer(0)]], const device LoomMark *marks [[buffer(1)]]) {
    const float2 corners[6] = {{0,-1},{0,1},{1,1},{0,-1},{1,1},{1,-1}};
    LoomMark mark = marks[i];
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    float2 edge = (mark.ends.zw-mark.ends.xy)*metric;
    float span = length(edge);
    bool dot = mark.state.x>0.;
    float2 axis = dot || span<.00001 ? float2(1.,0.) : edge/span;
    float radius = .041+.068*mark.state.z;
    if (mark.state.z>.012) radius = max(radius, .097-.078*mark.state.z);
    float width = mark.state.x>2.5 ? (mark.state.z > .001 ? .075 : .032) : (mark.state.x>1.5 ? .085 : (dot ? radius : .012));
    float2 p = corners[v]*float2(span+width*2.,width)-float2(width,0.);
    float2 uv = mark.ends.xy+(axis*p.x+float2(-axis.y,axis.x)*p.y)/metric;
    LoomInk out;
    out.position = float4(uv.x*2.-1.,1.-uv.y*2.,0.,1.);
    out.point = p;
    out.state = mark.state;
    out.span = span;
    out.pixel = 1./side;
    return out;
}

fragment float4 loomInkFragment(LoomInk in [[stage_in]]) {
    float2 p = in.point;
    float k = in.state.z;
    float px = in.pixel;
    float3 honey = float3(1.,.679,.243);
    float3 pearl = float3(1.,.979,.839);
    float3 ink = float3(.027,.147,.221);
    float alpha;
    float3 rgb;
    if (in.state.x<.5) {
        float s = saturate(p.x/max(in.span,.0001));
        // A slight gravitational bow keeps the thread taut between neighbouring stars.
        float curve = sin(s*3.141593)*min(in.span*.035,.005);
        float d = length(float2(p.x-s*in.span,p.y-curve));
        float hair = filament(d,.00091+px*.21,px);
        float gleam = silk(d,.0045);
        alpha = .26*gleam+.72*hair;
        rgb = mix(ink,mix(honey,pearl,.65+.35*k),hair);
    } else {
        float d = length(p);
        float r = (.0048+.0035*in.state.w)+.007*k;
        float spikes = silk(p.x,.00081+px*.3)*silk(p.y,r*2.9)
                     + silk(p.y,.00074+px*.25)*silk(p.x,r*2.1);
        float gleam = silk(d,r*2.43);
        float core = 1.-smoothstep(r-px,r+px,d);
        float wave = k>.012 ? filament(d-(.012+.078*(1.-k)),.00084,px)*k : 0.;
        float corona = filament(d-r*1.48,.001,px);
        alpha = saturate(gleam*.48 + core + spikes*.88 + wave*.74 + corona*.82);
        rgb = mix(honey,ink,corona*.88);
        rgb = mix(rgb,pearl,saturate(core+spikes+wave));
    }
    return float4(rgb,alpha*in.state.y);
}

#include "CelestialAtlas.h"
#include "PaperRail.h"
#include "GlassReef.h"

#include "WindScore.h"

#include "StarTransition.h"
