// Acoustic impressions at the source coordinates used by FieldCanvas.
struct FieldRelic {
    float4 position [[position]];
    float2 local;
    float4 state [[flat]];
    float2 scale [[flat]]; // local pixel width, source
};

vertex FieldRelic fieldRelicVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                   constant LoomFrame &f [[buffer(0)]],
                                   const device float4 *items [[buffer(1)]]) {
    const float2 corners[6]={{-1,-1},{-1,1},{1,1},{-1,-1},{1,1},{1,-1}};
    float4 site=items[2*index];
    float4 state=saturate(items[2*index+1]);
    float radius=max(0.,site.z)*min(f.resolution.x,f.resolution.y);
    float2 uv=site.xy+corners[id]*radius/f.resolution;
    FieldRelic out;
    out.position=float4(2.*uv.x-1.,1.-2.*uv.y,0.,1.);
    out.local=corners[id];
    out.state=state;
    out.scale=float2(1./max(1.,radius),site.w);
    return out;
}

namespace fieldrelic {
// Static spectra of the local takes, ordered by FieldSound. Mean power of
// 4096-frame Hann windows in 48 log bands from 48 Hz to 13.2 kHz. The
// wind chime uses the six modal frequencies of the physical instrument.
// Only the live per-source envelope is needed from the render thread.
constant uchar spectrum[12][48] = {
    {0,1,1,1,1,1,1,1,1,1,1,2,1,1,2,2,3,6,9,12,17,25,31,33,38,30,29,24,25,32,49,77,109,114,130,132,173,255,193,157,105,59,13,11,8,6,8,7},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,2,2,3,4,5,7,11,14,21,28,40,44,46,51,50,49,48,46,45,42,41,66,255,173,41,23,19,15,12,5,3,4},
    {0,1,1,1,1,1,1,1,1,1,2,2,2,2,2,2,4,6,7,7,7,6,6,8,9,19,168,82,55,68,42,35,30,79,255,221,130,114,49,28,31,23,13,9,14,5,4,2},
    {0,84,118,152,255,163,211,244,143,104,98,73,66,58,52,52,49,51,43,49,44,39,39,36,40,36,34,35,34,34,35,38,40,42,41,43,46,51,55,55,60,68,70,69,58,36,23,19},
    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,17,255,21,253,139,166,89,248,245,80,42,81,55,84,76,83,87,35,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
    {0,16,28,41,81,74,78,126,181,188,213,255,223,196,198,177,153,168,211,209,171,167,147,141,131,104,100,143,109,131,100,117,111,112,106,120,198,122,124,124,119,130,108,79,52,45,33,27},
    {0,2,2,3,3,2,2,3,3,3,4,4,4,6,8,12,15,17,28,60,137,255,47,51,50,43,57,37,13,9,16,8,7,6,3,2,1,1,0,0,0,0,0,0,0,0,0,0},
    {0,2,2,2,2,1,1,2,2,2,2,2,2,2,2,3,5,9,13,21,82,108,119,207,255,203,171,141,81,63,79,71,58,43,35,36,37,37,33,25,16,11,7,4,2,1,0,0},
    {0,0,0,0,0,0,1,1,2,2,4,4,5,7,9,11,13,15,14,14,15,15,30,61,88,91,140,196,255,209,60,33,23,29,28,17,15,13,9,6,4,2,2,1,1,0,0,0},
    {0,2,3,3,6,7,8,11,13,14,18,19,20,21,29,68,235,255,102,92,179,236,196,86,164,236,196,68,23,22,20,14,12,11,10,9,9,8,7,5,4,3,2,1,1,0,0,0},
    {0,4,5,6,11,13,15,19,21,22,32,45,73,111,255,245,172,104,57,42,31,26,23,20,19,17,16,14,15,15,15,12,12,10,10,9,9,8,8,7,6,4,3,2,1,1,0,0},
    {0,62,88,122,206,183,176,229,230,238,246,241,247,230,255,186,206,205,165,163,171,167,165,149,152,155,148,128,129,136,140,115,118,98,105,100,99,100,90,71,62,61,58,55,53,34,17,11},
};
}

fragment float4 fieldRelicFragment(FieldRelic in [[stage_in]],constant LoomFrame &f [[buffer(0)]]) {
    float2 p=in.local;
    float r=length(p);
    if(r>.98) return 0.;
    float px=in.scale.x;
    float envelope=saturate(in.state.y);
    float selected=in.state.z;
    float volume=in.state.x;
    float amber=saturate(f.edition.y);
    float night=saturate(f.edition.x);
    int index=clamp(int(in.scale.y+.5),0,11);
    float theta=atan2(p.y,p.x+.00001);
    float t=fract(theta*.15915494+.25)*48.;
    float level=float(fieldrelic::spectrum[index][min(int(t),47)])/255.;
    float angle=abs(fract(t)-.5);
    float wave=.52+.48*cos(theta*2.+f.time*.37+float(index));
    float base=.337+selected*.039+.057*envelope;
    float extent=.042+level*(.29+.048*wave+.133*envelope);
    // A spoke covers a smaller angular interval at the rim. Integrate its
    // area near the hub where several spokes can land in a single pixel.
    float footprint=7.63944*px/max(base,r);
    float radial=filament((r-base)-.5*extent,extent*.5,px);
    float sector=filament(angle,.171,footprint);
    float rays=mix(sector,.342,smoothstep(.48,1.,footprint))*radial;
    float inner=filament(r-(base-.037),.41*px,px);
    float pin=filament(r,.049+.039*envelope,px);
    float note=filament(r-(.094+.174*envelope),.7*px,px)*(.19+.81*envelope);
    float mark=filament(r-.819,.5*px,px)*selected;
    float around=step(fract(theta*.15915494+.25),volume);
    float active=filament(r-.818,.92*px,px)*selected*around;
    float3 paper=mix(float3(.045,.137,.16),float3(.012,.033,.078),night);
    float3 dye=mix(float3(.965,.931,.824),float3(1.,.761,.40),selected);
    float vig=silk(r,.565);
    float etching=saturate(.94*rays+.44*inner+pin+note+.23*mark+active);
    float3 color=mix(paper,dye,etching);
    float a=max(.58*vig,saturate(.13*vig+etching));
    color=mix(color,dot(color,float3(.30,.58,.12))*float3(1.,.53,.13),amber);
    return float4(color,a*in.state.w*smoothstep(.083,.129,in.position.y/f.resolution.y));
}
