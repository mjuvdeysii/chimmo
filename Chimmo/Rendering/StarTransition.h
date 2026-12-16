// A shallow lens travels across two painted planes. All distances are in
// short-side units, including the width of the gold laid along its meniscus.
namespace starRipple {
static inline float sparks(float angle, float radius, float d, float t, float px) {
    float field = angle*38. + t*1.16;
    float lane = floor(field);
    // Close the polar seam by identifying the last lane with the first.
    float2 seed = hash22(float2(lane - 38.*floor(lane/38.),35.29));
    float lag = .009 + (.023+.205*t)*seed.x;
    float along = d-lag;
    float lateral = (fract(field) - .244 - .512*seed.y)*(.16534698*radius)
                    + along*(.124+.21*seed.x);
    float size = max(.79*px, .0015+.0025*seed.x);
    float glow = silk(lateral,size*3.85)*silk(along,size*4.35);
    float core = silk(lateral,size)*silk(along,size*1.42);
    float wake = silk(lateral,.00049+.54*px)*silk(along,.011+.052*seed.y)
                 * smoothstep(-.006,.004,along);
    float life = silk(t-.16-.46*seed.y,.159)*smoothstep(.18,.42,radius);
    return (.79*core+.18*glow+.53*wake)*life;
}
}

fragment float4 starTransitionFragment(MeadowVertexOut in [[stage_in]],
                                       constant float4 &state [[buffer(0)]],
                                       texture2d<float> previous [[texture(0)]],
                                       texture2d<float> current [[texture(1)]]) {
    constexpr sampler glass(coord::normalized, address::clamp_to_edge, filter::linear);
    float2 uv = in.uv;
    float t = state.z;
    if (t <= 0.) return previous.sample(glass,uv);
    if (t >= 1.) return current.sample(glass,uv);

    float2 size = float2(previous.get_width(),previous.get_height());
    float px = 1./min(size.x,size.y);
    float2 metric = size*px;
    float2 origin = state.xy;
    float2 p = (uv-origin)*metric;
    float r = length(p);
    float2 radial = p/max(.0001,r);
    float cover = length(max(origin,1.-origin)*metric);
    float ease = t*(1.38+t*(.24-.62*t));
    float radius = mix(-.064,cover+.17,ease);
    float d = radius-r;
    if (d < -.26) return previous.sample(glass,uv);
    if (d > .42) return current.sample(glass,uv);

    // Surface tension and two slowly precessing harmonics break the symmetry.
    float a = atan2(radial.y,radial.x+.000001);
    float tension = smoothstep(.02,.37,r);
    float longWave = sin(a*3.+t*2.19);
    float shortWave = sin(a*7.-t*3.71+.96*longWave);
    d += tension*(.026*longWave+.009*shortWave);
    float breath = smoothstep(.005,.112,t)*(1.-smoothstep(.649,.958,t));
    float gate = smoothstep(-.109,.108,d);
    float front = silk(d,.054);
    float back = silk(d-.073,.037);
    float slope = (42.*d*front-24.*(d-.073)*back)*breath;
    float3 n = normalize(float3(radial*slope,1.));
    float3 through = refract(float3(0.,0.,-1.),n,.75);
    float2 bend = through.xy*(.078/-through.z)/metric;
    float3 old = previous.sample(glass,uv+bend).rgb;
    float3 live = current.sample(glass,uv+bend*.68).rgb;
    // Linear-light mixing keeps the wet edge luminous between dark and day scenes.
    float3 color = sqrt(mix(old*old,live*live,gate));
    float shine = saturate(dot(n,normalize(float3(-.33,-.26,.932))));
    float gleam = shine*shine;
    gleam *= gleam;
    gleam *= gleam;
    float rim = front*(.07+.162*gleam)+back*.066;
    float first = d-.011*shortWave;
    float second = d-.032-.023*longWave;
    float threadA = filament(first,.00081+.21*px,px);
    float threadB = filament(second,.00041+.19*px,px);
    float filigree = (.78*threadA+.52*threadB)*(.19+.73*gleam);
    float sparks = starRipple::sparks(a*.15915494+.5,r,d,t,px);
    float3 gold = float3(1.,.768,.384);
    float3 celadon = float3(.49,.911,.859);
    float3 veil = mix(celadon,gold,.57+.42*longWave);
    float3 light = veil*rim + mix(gold,float3(1.,.965,.788),gleam)*filigree;
    light += float3(1.,.831,.518)*(sparks+.093*silk(first,.011));
    color *= 1.-.089*breath*back;
    color += (1.-color)*saturate(light*breath);
    return float4(color,1.);
}

// Live-only coverage resolve. Reconstruct the direction of high-contrast
// contours from four neighbours. Only sample along the contour, never across
// the whole image. No frame history, so moving lights leave no afterimage.
fragment half4 starEdgeFragment(MeadowVertexOut in [[stage_in]],
                                texture2d<half> scene [[texture(0)]]) {
    constexpr sampler linear(coord::pixel, address::clamp_to_edge, filter::linear);
    constexpr half3 luma = half3(.25h,.625h,.125h);
    float2 p = in.uv*float2(scene.get_width(),scene.get_height());
    half3 c = scene.sample(linear,p).rgb;
    half3 n = scene.sample(linear,p+float2(0,-1)).rgb;
    half3 s = scene.sample(linear,p+float2(0, 1)).rgb;
    half3 w = scene.sample(linear,p+float2(-1,0)).rgb;
    half3 e = scene.sample(linear,p+float2( 1,0)).rgb;
    half y = dot(c,luma);
    half2 a = half2(dot(n,luma),dot(w,luma));
    half2 b = half2(dot(s,luma),dot(e,luma));
    half2 high = max(a,b);
    half2 low = min(a,b);
    half hi = max(high.x,high.y);
    half lo = min(low.x,low.y);
    half span = max(hi,y) - min(lo,y);
    if (span < .024h) return half4(c,1.h);

    // A line has two neighbours at its own brightness even if it is just
    // one pixel wide. Only attenuate isolated over/undershoots.
    half spike = saturate(max(y-hi,lo-y)/span);
    half2 axis = (a-b)*half2(1.h,-1.h);
    half d = max(abs(axis.x),abs(axis.y));
    half strength = smoothstep(.025h,.125h,span);
    half3 ink = c;
    if (d > .012h) {
        float2 offset = float2(axis * (.86h/d));
        half3 pair = (scene.sample(linear,p+offset).rgb+scene.sample(linear,p-offset).rgb)*.5h;
        half bend = abs(dot(pair,luma)-y)/span;
        half edge = smoothstep(.12h,.77h,d/span);
        ink = mix(c,pair,.68h*edge*(1.h-smoothstep(.32h,.65h,bend)));
    }
    ink = mix(ink,(n+s+w+e)*.25h,.36h*spike);
    return half4(mix(c,ink,strength),1.h);
}

// Two complementary quarter-pixel offsets form a square lattice rotated 45
// degrees. Offset only the artwork UVs. Textures, taps and HUD stay registered.
vertex MeadowVertexOut fieldSampleVertex(uint id [[vertex_id]],
                                         constant float2 &offset [[buffer(0)]]) {
    float2 p = float2(float((id << 1u) & 2u), float(id & 2u));
    MeadowVertexOut out;
    out.position = float4(2.f*p-1.f,0.f,1.f);
    out.uv = float2(p.x,1.f-p.y) + offset;
    return out;
}

// Reconstruct in the rotated grid, without accumulating a recursive history.
// Each output pixel can use only the current and immediately preceding sample.
// The two drawings at opposite corners always come from the same exposure.
fragment half4 fieldResolveFragment(MeadowVertexOut in [[stage_in]],
                                    constant float4 &state [[buffer(0)]],
                                    texture2d<half> paint [[texture(0)]],
                                    texture2d<half> prior [[texture(1)]]) {
    constexpr sampler point(coord::pixel, address::clamp_to_edge, filter::nearest);
    constexpr sampler linear(coord::pixel, address::clamp_to_edge, filter::linear);
    float2 p = in.uv * state.xy - state.z;
    half3 current = paint.sample(linear, p).rgb;
    if (state.w < .5) return half4(current,1.h);

    float2 base = floor(p)+.5;
    float2 f = p-base;
    float2 side = select(float2(-1.f),float2(1.f),f>=0.f);
    bool horizontal = abs(f.x)>abs(f.y);
    float2 major = horizontal ? float2(side.x,0.f) : float2(0.f,side.y);
    float2 across = side-major;
    half2 dist = half2(abs(f));
    half u = dist.x+dist.y;
    half v = abs(dist.x-dist.y);
    float2 mid = base+major*.5+2.f*state.z;
    half3 a = paint.sample(point,base).rgb;
    half3 b = prior.sample(point,mid+.5*across).rgb;
    half3 c = prior.sample(point,mid-.5*across).rgb;
    half3 d = paint.sample(point,base+major).rgb;
    half3 fine = mix(mix(a,b,u),mix(c,d,u),v);

    // The same still pixel must be independent of which diagonal arrived
    // last. Account for unresolved fine stripes with a symmetric wider footprint.
    half3 previous = prior.sample(linear,p+2.f*state.z).rgb;
    half3 delta = abs(current-previous);
    half contrast = smoothstep(.065h,.31h,max(delta.r,max(delta.g,delta.b)));
    half3 ink = mix(fine,(current+previous)*.5h,.12h+.33h*contrast);
    return half4(ink,1.h);
}
