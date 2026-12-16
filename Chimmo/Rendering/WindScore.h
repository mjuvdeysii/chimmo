// A single line of music. The eye follows the illuminated edge between
// attacks. In the rests a narrow shadow keeps the staff visible against mist.
namespace windScore {
static inline float4 phrase(LoomInk s, float2 paper) {
    float2 p=s.point;
    float px=s.pixel;
    float u=saturate(p.x/max(s.span,px));
    float taper=4.*u*(1.-u);
    float rise=min(.0064,s.span*.058)*taper;
    float d=length(float2(p.x-s.span*u,p.y-rise));
    float travel=silk((u-s.state.y)*s.span,.019)*s.state.z;
    // Integrate a subpixel wire over the footprint. It should not disappear
    // halfway between rows as the score drifts.
    float halfWidth=.46*px+.00022+.00038*travel;
    float body=filament(d,halfWidth,1.25*px);
    // Applying coverage to both color and alpha used to turn a diagonal
    // hairline into alternating dark and light dots on the daytime sky.
    float3 metal=mix(float3(.232,.224,.154),float3(.983,.842,.571),paper.x);
    float3 glint=mix(float3(1.,.873,.504),float3(1.,.568,.162),paper.y);
    float3 pigment=mix(metal,glint,max(travel,paper.y));
    return float4(pigment,saturate((.57+.24*travel)*body+travel*.42*silk(d,.004)));
}

static inline float4 glyph(LoomInk s) {
    float r=length(s.point);
    if (r>.074) return 0.;
    float hit=saturate(s.state.z);
    float px=s.pixel;
    float2 p=s.point;
    float size=max(1.95*px,s.state.w*(.31+.14*hit));
    float2 q=float2(p.x*.931-p.y*.365,p.x*.365+p.y*.931);
    float d=length(q*float2(.84,1.19));
    float inset=filament(d,size,px);
    float lip=filament(d,size+1.07*px,px);
    float rim=filament(d-size*.88,.67*px,1.25*px);
    float core=filament(d,.37*size,px);
    float halo=hit*silk(r,.026);
    float contour=filament(r-(.017+.052*(1.-hit)),.41*px,px)*hit;
    float3 night=float3(.034,.114,.14);
    float3 ivory=float3(.998,.961,.801);
    float3 honey=float3(1.,.748,.365);
    float3 metal=mix(ivory,honey,.18+.55*hit+.015*s.state.y);
    float3 col=mix(metal,night,lip);
    col=mix(col,metal,saturate(rim+.29*inset+core+hit));
    float opacity=saturate(.84*lip+.24*rim+.51*halo+.70*contour);
    return float4(col,opacity);
}
}

fragment float4 windScoreFragment(LoomInk in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    float4 ink=in.state.x<.5 ? windScore::phrase(in,f.paper) : windScore::glyph(in);
    ink.a*=smoothstep(.083,.11,in.position.y/f.resolution.y);
    return ink;
}
