// A phrase is strung across the sky like a row of paper kites.
// Each instance is bounded by its own quad. The hills receive no extra full-screen pass.
namespace windScore {
static inline float gate(float d, float px) { return 1. - smoothstep(-.68*px, .68*px, d); }

static inline float3 paper(float n) {
    if (n < 1.) return float3(.95,.297,.148);
    if (n < 2.) return float3(.98,.607,.172);
    if (n < 3.) return float3(.16,.668,.559);
    if (n < 4.) return float3(.045,.41,.531);
    if (n < 5.) return float3(.45,.316,.695);
    if (n < 6.) return float3(.883,.297,.369);
    return float3(.096,.527,.63);
}

static inline float4 cord(LoomInk s) {
    float2 p = s.point;
    float px = s.pixel;
    float u = saturate(p.x/max(s.span,px));
    float bend = sin(3.141593*u)*min(.008,s.span*.083);
    float d = length(float2(p.x-s.span*u,p.y-bend));
    float silkThread = filament(d,.00078+.15*px,px);
    float shadow = filament(d,.00168+.19*px,px);
    float spark = silk((u-s.state.y)*s.span,.017)*s.state.z;
    float3 dye = mix(float3(.073,.162,.247),float3(1.,.965,.792),silkThread);
    dye += float3(.92,.52,.108)*spark;
    return float4(dye,saturate(.32*shadow+.48*silkThread+spark*.63*silk(d,.006)));
}

static inline float4 kite(LoomInk s, float t) {
    float2 p = s.point;
    float px = s.pixel;
    float pitch = s.state.y;
    float pulse = s.state.z;
    float radius = s.state.w * (1. + pulse*.23);
    float seed = pitch * 3.92 + 411.*radius;
    float3 ink = float3(.068,.107,.198);
    float3 fold = paper(pitch);
    float3 bone = float3(1.,.982,.829);
    float3 honey = float3(1.,.756,.29);
    float theta = .24 + .16*sin(seed+t*1.57) + pulse*.13;
    float2 c = float2(cos(theta),sin(theta));
    p = float2(dot(p,c),dot(p,float2(-c.y,c.x)));
    float2 q = p / radius;
    float aa = px/radius;
    float v = q.y;
    float u = abs(q.x);
    float ridge = v + .226;
    float diamond = max(u + ridge*.581, u-ridge*1.071) - .838;
    float r = length(p);
    float ring = filament(r-(.027+.051*(1.-pulse)),.0011,px)*pulse;
    float a = silk(r,.039)*.42*pulse + ring;
    float3 col = mix(honey,bone,ring);
    if (v>.91 && v<3.89) {
        float h = v-1.14;
        float wave = sin(t*3.16+seed+h*3.)*.15 + .063*sin(t*5.2-h*4.2);
        float x = q.x-h*(.16+wave);
        float fade = 1.-smoothstep(1.9,2.70,h);
        float string = filament(x,.038,aa);
        float b = fract(h*1.32)-.56;
        float bow = max(abs(x)-.246,abs(b)-abs(x)*.64-.05);
        float hem = gate(bow,aa)*step(.21,h);
        float alpha = fade*max(string*.88,hem);
        col = mix(col,mix(ink,mix(fold,bone,.36),hem),alpha);
        a = max(a,alpha);
    }
    if (diamond<aa*3.) {
        float3 dye = mix(fold*.63,fold,smoothstep(-.48,.72,q.x));
        dye = mix(dye,bone,step(0.,q.x)*.15 + step(ridge,0.)*.22);
        float wing = abs(abs(q.x)-.55+.31*ridge);
        dye = mix(dye,bone,.43*filament(wing,.021,aa)*step(.0,ridge));
        float seam = min(abs(q.x),abs(ridge));
        dye = mix(dye,bone,.56*filament(seam,.022,aa));
        dye = mix(dye,bone,.96*filament(diamond+.058,.029,aa));
        dye += honey*pulse*.24;
        dye = mix(dye,bone,gate(length(float2(q.x,ridge))-.098,aa));
        float edge = gate(diamond-aa*.58,aa);
        col = mix(col,mix(ink,dye,gate(diamond,aa)),edge);
        a = max(a,edge);
    }
    return float4(saturate(col),saturate(a));
}
}

fragment float4 windScoreFragment(LoomInk in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    return in.state.x<.5 ? windScore::cord(in) : windScore::kite(in,f.time);
}
