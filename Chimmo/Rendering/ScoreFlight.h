// Four voices glide through one sky. Each attack owns one small quad.
// There are no neighbours to fetch or positions to remember between frames.
struct ScoreFlight {
    float4 position [[position]];
    float2 offset;
    float4 envelope [[flat]]; // bearing, pulse, opacity, voice
    float4 plume [[flat]];    // wing scale, span of wake, bank, flex
    float2 profile [[flat]];  // breadth, articulation
};

vertex ScoreFlight scoreFlightVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                     constant LoomFrame &f [[buffer(0)]],
                                     const device float4 *notes [[buffer(1)]]) {
    const float2 corner[6]={{0,-1},{0,1},{1,1},{0,-1},{1,1},{1,-1}};
    float4 note=notes[index];
    float age=note.x;
    float pitch=saturate(note.y);
    float gain=saturate(note.z);
    int part=int(note.w+.5);
    bool lead=part==0;
    float side=min(f.resolution.x,f.resolution.y);
    float2 metric=f.resolution/side;
    float wide=smoothstep(.8,1.81,metric.x/metric.y);
    float attack=smoothstep(-.159,.047,age)*exp2(-max(0.,age)*2.67);
    float depth=smoothstep(-.95,.075,age)*(1.-smoothstep(.39,3.89,age));
    float halo=lead ? .49 : .16;
    float strength=smoothstep(.0,.124,gain)*(.372+.628*gain);
    float opacity=strength*(halo+.43*depth+.47*attack)*smoothstep(-1.91,-.39,age)
                 *(1.-smoothstep(2.12,3.98,age));
    float bearing=6.283185*(pitch*1.893+note.w*.27);
    float time=f.time;
    float x=.413+.167*age;
    float y=.195+.113*(.50-pitch);
    if (!lead) {
        x+=part==1 ? .047 : part==2 ? -.072 : -.031;
        y+=part==1 ? .009 : part==2 ? -.011 : .012;
    }
    // The passage first dips towards the lake, then rises over the ridge.
    // Altitude follows pitch throughout the turn, even at a caesura.
    float arc=x*6.62-time*.36;
    y+=.018*sin(arc)+.014*cos(x*11.41+time*.29+.41*note.w);
    y+=.034*smoothstep(.0,1.94,-age)-.037*smoothstep(.0,3.81,age);
    float2 uv=float2(x,y);
    float slope=(.128*cos(arc)-.14*sin(x*11.41+time*.29+.41*note.w)-.103)*metric.y/metric.x;
    float2 forward=normalize(float2(1.,slope));
    float2 normal=float2(-forward.y,forward.x);
    float grace=smoothstep(.243,.448,gain);
    float scale=lead ? (.016+.029*grace)*(.32+.64*depth+.194*attack) : 0.;
    float width=lead ? max(.016,scale*1.21) : .012+.005*depth;
    float length=lead ? (.051+.161*depth+.048*attack)*(.53+.47*grace)
                      : (.041+.06*depth)*(part==1 ? .61 : part==2 ? .94 : 1.21);
    length*=1.+.23*wide;
    float reach=lead ? max(.022,scale*.946) : .017;
    // Narrow the distant end of the wake so it costs little to draw
    // even through a tightly packed sequence of arpeggios.
    float2 p=corner[id]*float2(length+reach,width)-float2(length,0.);
    p.y*=lead ? mix(.386,1.166,corner[id].x) : 1.;
    uv+=(forward*p.x+normal*p.y)/metric;
    float birdTime=age*(5.07+.69*pitch)+1.37*bearing;
    float bank=sin(birdTime+.32*sin(birdTime-.39));
    float flex=sin(birdTime-.83);
    ScoreFlight out;
    out.position=float4(uv.x*2.-1.,1.-uv.y*2.,0.,1.);
    out.offset=p;
    out.envelope=float4(bearing+time*.83,attack,saturate(opacity),note.w);
    out.plume=float4(scale,length,bank,flex);
    out.profile=float2(width,grace);
    return out;
}

namespace skyflight {
constant float3 shell=float3(1.,.994,.862);
constant float3 leaf=float3(1.,.694,.274);
constant float3 ochre=float3(.621,.283,.094);
constant float3 night=float3(.18,.113,.143);

// Accumulate associated colour internally, then convert to straight alpha
// once at the pipeline boundary. Each feather remains visible against dawn.
static inline float4 lay(float4 under, float3 tint, float cover) {
    return mix(under,float4(tint,1.),saturate(cover));
}

static inline float soft(float d,float px) {
    return 1.-smoothstep(-.64*px,.69*px,d);
}

// Project a bent wing along the shoulder, wrist and outer primaries.
// The wrist turns before the tips, so the feathers trail at the top of a beat.
static inline float4 pinion(float4 col,float2 p,float2 along,float bank,float flex,
                            float px,float nearWing) {
    float span=length(along);
    float2 axis=along/span;
    float u=dot(p,axis)/span;
    if (u<=.0 || u>=1.) return col;
    float v=dot(p,float2(-axis.y,axis.x))*(2.*nearWing-1.);
    float bow=4.*u*(1.-u);
    float bend=(.181+.046*bank)*bow+(.052+.078*flex)*sin(6.283185*u)*bow;
    float taper=(.094+.298*u)*(1.-u*u);
    float leading=bend+.37*taper;
    float feather=smoothstep(.29,.88,u);
    float quill=fract(9.81*u+.24);
    float split=.047*quill*quill*feather;
    float aft=bend-taper+split;
    float d=max(aft-v,v-leading);
    if (d>px*1.71) return col;
    col=lay(col,night,.58*soft(d-.030,px));
    float cover=soft(d,px);
    float across=saturate((v-aft)/max(.009,leading-aft));
    float3 tint=mix(leaf,shell,.257+.691*nearWing);
    tint=mix(tint,ochre,.495*silk(across-.09,.29));
    tint+=shell*(.39*silk(v-leading+.011,.029)+.16*quill*feather);
    tint=mix(tint,leaf,.72*silk(v-bend+.025,.019)*bow);
    return lay(col,tint,cover*(.72+.28*nearWing));
}

static inline float4 swift(float4 col,float2 p,float bank,float flex,float px,float pulse) {
    // The lower wing is seen obliquely through the feathered breast.
    float2 farWing=float2(-.768+.062*bank,.603-.235*bank+.071*flex);
    col=pinion(col,p-float2(.064,.024),farWing,-bank,-flex,px,0.);
    // Forked streamers fold back from the rump to meet the two silk threads.
    float rear=saturate((-.193-p.x)/.906);
    float fork=.042+.149*rear*rear;
    float delta=p.y+.016*flex+.047*rear*bank;
    float vane=abs(abs(delta)-fork)-.049*(1.-rear);
    float ends=max(p.x+.152,-p.x-1.099);
    col=lay(col,mix(shell,leaf,.47*rear),soft(max(vane,ends),px));
    // Breast, throat, head and a fine forward point form one contour.
    float x=p.x;
    float arch=.091*silk(x+.017,.310)+.041*silk(x-.233,.153);
    float keel=.016+.045*silk(x,.361)-.128*silk(x-.299,.192);
    float body=max(abs(p.y-keel)-arch,max(-x-.401,x-.448));
    float head=length(p-float2(.289,-.078))-.111;
    float bill=max(abs(p.y+.083+.194*(x-.351))-(.621-x)*.211,.316-x);
    float contour=min(min(body,head),bill);
    col=lay(col,night,.68*soft(contour-.026,px));
    float3 tint=mix(leaf,shell,smoothstep(.051,.19,keel-p.y+.12));
    col=lay(col,tint,soft(contour,px));
    float2 nearWing=float2(-.645-.217*bank,-.774+.218*bank+.058*flex);
    col=pinion(col,p-float2(.138,.021),nearWing,bank,flex,px,1.);
    float gleam=silk(length(p-float2(.271,-.13)),.067);
    float eye=length(p-float2(.328,-.104));
    col=lay(col,night,.906*soft(eye-.023,px));
    col=lay(col,shell,gleam*(.45+.27*pulse));
    return col;
}
} // namespace skyflight

fragment float4 scoreFlightFragment(ScoreFlight in [[stage_in]],constant LoomFrame &f [[buffer(0)]]) {
    float2 p=in.offset;
    float y=in.position.y/f.resolution.y;
    float px=1./min(f.resolution.x,f.resolution.y);
    int part=int(in.envelope.w+.5);
    bool lead=part==0;
    float pulse=in.envelope.y;
    float fade=smoothstep(.083,.114,y)*(1.-smoothstep(.274,.335,y));
    float opacity=in.envelope.z*fade;
    if (opacity<.002) return float4(0.);
    float scale=in.plume.x;
    float distance=length(p);
    float t=in.envelope.x;
    float crown=in.profile.y;
    float3 gold=part==2 ? float3(.456,.919,.987)
                : part==3 ? float3(1.,.613,.412) : skyflight::leaf;
    float4 col=float4(0.);
    float tether=.324*scale;
    float u=saturate((-p.x-tether)/(in.plume.y-tether));
    if (u>0.) {
        float amp=.352*in.profile.x;
        float phase=u*6.02+t;
        float wave=sin(phase);
        float arc=amp*wave*u;
        float z=p.y-arc;
        float split=(.0027+scale*.152)*cos(8.719*u+t*.53);
        float left=z+split;
        float right=z-split;
        float taper=smoothstep(0.,.089,u)*(1.-u*u)*(1.-u*u);
        float goldLine=silk(left,.00068+.35*px);
        float upper=silk(right,.00056+.34*px);
        float veil=silk(z,.002+abs(split));
        float seed=abs(fract(u*5.1-t*.239)-.5);
        float star=silk(seed,.054)*silk(left,.0023);
        float body=(.76*goldLine+.47*upper+.215*veil+.88*star)*taper;
        float3 tint=mix(gold,skyflight::shell,.42*upper+.49*star);
        col=skyflight::lay(col,skyflight::ochre,.21*taper*silk(left-.0016,.0023));
        col=skyflight::lay(col,tint,body);
    }
    if (lead && crown>.002) {
        float radius=distance/scale;
        float light=(.289+.36*pulse)*silk(radius,.594)*(1.-smoothstep(.53,.925,radius));
        col=skyflight::lay(col,gold,light*crown);
        if (radius<1.251) {
            float4 bird=skyflight::swift(col,p/scale,in.plume.z,in.plume.w,px/scale,pulse);
            col=mix(col,bird,crown);
        }
    }
    if ((!lead || crown<.999) && distance<.017) {
        float bead=length(float2(p.x*.771,p.y));
        float glow=silk(distance,.0071);
        float sparkle=silk(bead,.00291+.0014*pulse);
        float cross=silk(p.x,.00071+.197*px)*silk(p.y,.005+.007*pulse)
                   +silk(p.y,.00067+.158*px)*silk(p.x,.008);
        float light=.47*glow+sparkle+.67*cross;
        float fall=1.-smoothstep(.009,.0167,distance);
        if (lead) fall*=1.-crown;
        col=skyflight::lay(col,skyflight::night,fall*.373*glow);
        col=skyflight::lay(col,mix(gold,skyflight::shell,saturate(.471*cross+.29*sparkle)),fall*light);
    }
    if (col.a<.001) return float4(0.);
    float narrowing=lead ? 1.-.62*u : 1.;
    float lateral=1.-smoothstep(.898,.998,abs(p.y)/(in.profile.x*narrowing));
    return float4(col.rgb/col.a,col.a*opacity*lateral);
}

// One travelling pair of fine wires per audible reply. Time is measured
// between the original attack and its answer, never by the display clock.
struct AnswerInk {
    float4 position [[position]];
    float2 xy;
    float4 gesture [[flat]];
    float2 span [[flat]];
};

vertex AnswerInk answerVertex(uint id [[vertex_id]], uint idx [[instance_id]],
                              constant LoomFrame &f [[buffer(0)]],
                              constant float4 *lines [[buffer(1)]]) {
    float4 path=lines[idx*2], g=lines[idx*2+1];
    float2 metric=f.resolution/min(f.resolution.x,f.resolution.y);
    float2 delta=(path.zw-path.xy)*metric;
    // An answer from the same lamp folds back in from its outer edge.
    if (dot(delta,delta)<.0036) {
        path.xy=path.zw+float2(path.z>.5 ? .083 : -.083,-.052)/metric;
        delta=(path.zw-path.xy)*metric;
    }
    float span=max(.094,length(delta));
    float2 dir=normalize(delta);
    float2 normal=float2(-dir.y,dir.x);
    float bend=(g.w<0.?1.:-1.)*(normal.y<0.?-1.:1.)*min(.14,.265*span);
    // Round off both ends without shading the bounding box of the chord.
    float u=mix(-.035,span+.035,float(id>>1u)/32.);
    float t=u/span;
    float height=4.*bend*t*(1.-t);
    float y=(id&1u)==0 ? -.033 : .033;
    float2 uv=mix(path.xy,path.zw,t)+normal*((height+y)/metric);
    AnswerInk out;
    out.position=float4(2.*uv.x-1.,1.-2.*uv.y,0.,1.);
    out.xy=float2(u,y);
    out.gesture=g;
    out.span=float2(span,bend);
    return out;
}

fragment float4 answerFragment(AnswerInk in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    float span=in.span.x, px=1./min(f.resolution.x,f.resolution.y);
    float4 g=in.gesture;
    float head=span*g.x, x=in.xy.x, y=in.xy.y;
    float along=x-head;
    float intensity=(.52+.44*saturate(abs(g.w)))*(1.-smoothstep(.07,.54,g.y));
    float across=clamp(x/span,0.,1.);
    float openness=sin(across*3.141593);
    float wave=sin(6.283185*(across*1.5-g.x*.81));
    float braid=openness*wave*(g.w<0.?.007:.0037);
    float stroke=.00045+.40*px;
    float line=silk(y-braid,stroke)+.56*silk(y+braid,stroke*.79);
    float wake=silk(along,.12)*(.6+.4*openness);
    float path=smoothstep(-px,px,x)*(1.-smoothstep(-px,px,along));
    float glow=(.096*silk(y,.007)+line*(.19+.51*wake))*path;
    float d=length(float2(along,y));
    float pearl=silk(d,.003+.58*px)+.39*silk(d,.011);
    float ray=silk(along,.0008+.31*px)*silk(y,.010)+silk(along,.015)*silk(y,stroke);
    float ring=silk(d-.025*smoothstep(0.,.51,g.y),stroke)*smoothstep(0.,.08,g.y);
    float3 dye=g.z<.5 ? float3(1.,.805,.44) : g.z<1.5 ? float3(.996,.574,.306) :
               g.z<2.5 ? float3(.389,.924,.968) : float3(.585,.982,.797);
    float3 ink=mix(dye,float3(1.,.981,.879),saturate(.83*pearl+ray*.37));
    float fade=smoothstep(.082,.12,in.position.y/f.resolution.y);
    return float4(ink,saturate(glow+pearl+ray*.49+ring*.51)*intensity*fade);
}
