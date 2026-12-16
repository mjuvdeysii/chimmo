// Fine silk between the thirty-two samples of a brushstroke. A warm knot
// every fourth joint keeps the line legible across both clouds and shadow.
struct FieldThread {
    float4 position [[position]];
    float2 local;
    float4 segment [[flat]];
};

vertex FieldThread fieldThreadVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                      constant LoomFrame &f [[buffer(0)]],
                                      const device float4 *segments [[buffer(1)]],
                                      constant uint *beads [[buffer(2)]]) {
    const float2 corners[6] = {{0,-1},{0,1},{1,1},{0,-1},{1,1},{1,-1}};
    float4 ends = segments[index] * f.resolution.xyxy;
    float2 d = ends.zw - ends.xy;
    float width = max(1.f, min(f.resolution.x,f.resolution.y) * .00175f);
    float len = max(length(d), .01f);
    float2 axis = d / len;
    uint knot = index % 31;
    uint bit = max(1u, knot / 4u) - 1u;
    bool lit = knot != 0 && knot % 4 == 0 && (beads[index / 31] & (1u << bit)) != 0;
    float margin = (lit ? 10.f : 4.7f) * width;
    float2 offset = float2(mix(-margin, len + margin, corners[id].x), corners[id].y * margin);
    float2 uv = (ends.xy + offset.x * axis + offset.y * float2(-axis.y,axis.x)) / f.resolution;
    FieldThread out;
    out.position = float4(uv.x*2.f-1.f,1.f-uv.y*2.f,0.f,1.f);
    out.local = offset / width;
    out.segment = float4(len / width, float(knot), float(index / 31) == f.edition.z ? 1.f : 0.f, lit ? 1.f : 0.f);
    return out;
}

fragment half4 fieldThreadFragment(FieldThread in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    float2 p = in.local;
    float end = in.segment.x;
    float d = length(float2(max(0.f,max(-p.x,p.x-end)), p.y));
    bool pearl = fmod(in.segment.y,4.f) < .5f;
    float radius = length(p);
    if (pearl) d = min(d, radius - 1.89f);
    if (in.segment.y > 29.5f) d = min(d, length(p-float2(end,0)) - .96f);
    float core = 1.f-smoothstep(.14f,1.16f,d);
    float wash = 1.f-smoothstep(.85f,2.8f,d);
    float3 gold = mix(float3(1,.92,.68),float3(.99,.56,.16),f.edition.y);
    float3 ink = mix(float3(.04,.16,.23),gold,core);
    float alpha = (core*.68f + wash*.21f) * (pearl && radius < 3.1f ? .90f : .48f + .52f * in.segment.z);
    if (in.segment.w > .5f && radius < 10.f) {
        float ray = abs(p.x) * abs(p.y);
        float spark = (1.f-smoothstep(.1f,3.f,ray)) * (1.f-smoothstep(4.f,10.f,radius));
        float disc = 1.f-smoothstep(3.2f,4.48f,radius);
        float glow = exp2(-.065f * radius * radius);
        float3 gem = mix(float3(.96,.42,.057), gold, max(glow, spark));
        ink = mix(ink, gem, max(spark, max(disc, glow)));
        alpha = max(alpha, max(spark, max(disc, glow)));
    }
    return half4(half3(ink),half(alpha));
}
