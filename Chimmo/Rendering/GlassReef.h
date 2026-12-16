// Glass Reef. Sunlight enters the garden through the underside of the sea.
// All strokes are measured against the short edge, independent of orientation.
static inline float3 reefWater(float2 uv, float2 metric, float t, float px, scorelight::Air air) {
    float x = (uv.x-.5)*metric.x;
    float y = uv.y;
    float source = .103 + .039*sin(t*.103);
    // The wind tilts the whole light cone. The ocean's surface sways rather
    // than translating the animals' bodies away from their touch targets.
    source += air.wind*.13*sin(t*.47) + air.brook*.14;
    float ridgeOffset = 0.;
    if (air.sea>0.) {
        ridgeOffset = air.sea*(.033*sin(10.*x-1.24*t)+.013*sin(21.*x-.83*t));
        y -= ridgeOffset*silk(y-.173,.099);
    }
    float u = x-source;
    float depth = y-.17;
    float beam = (u + .445*depth)/(.59 + 1.49*y);
    beam -= air.wind*depth*(.49+.14*cos(t*.46));
    beam += ridgeOffset*.45;
    float3 ink = float3(.008,.024,.046);
    float3 ocean = float3(.037,.201,.272);
    float3 resin = float3(.026,.247,.241);
    float3 glint = float3(.195,.32,.313);
    float3 pearl = float3(.846,.869,.763);
    ocean += air.rain*float3(.026,-.103,-.052) + air.storm*float3(.081,-.172,-.126)
           + air.brook*float3(.029,.044,-.059) + air.sea*float3(.002,-.071,.064)
           + air.fog*float3(.105,.026,-.04);
    resin += air.rain*float3(.08,-.166,-.047) + air.wind*float3(.184,-.049,-.096)
           + air.storm*float3(.131,-.119,-.018) + air.brook*float3(.049,.011,-.042)
           + air.sea*float3(.028,-.083,.077) + air.fog*float3(.208,-.10,-.109);
    glint += air.storm*float3(.232,-.158,.009)+air.wind*float3(.137,-.033,-.109);
    pearl -= air.storm*float3(.145,.564,.15)+air.wind*float3(0.,.1,.364)+air.rain*float3(.32,.21,.022);
    float light = silk(beam,.43)*silk(y-.335,.316);
    float3 water = mix(ink,ocean,silk(y-.39,.27));
    water += resin*light;
    // A deep shelf of lapis separates the translucent creatures from the
    // aperture. Glints in the glass retain their colour over bright water.
    float shade = smoothstep(.173,.378,y);
    water *= mix(float3(1.),float3(.74,.594,.793),shade);
    // Shafts fan out from the same moving aperture as the surface illumination.
    // Adjacent shafts share the same aperture. Scattering widens them at
    // depth and gently cools their shadow side, without streaks of dust.
    if (depth>-.032) {
        float a = beam+.008*sin(14.*beam-t*.27);
        float coarse = gradNoise2D(float2(11.3*a,t*.136));
        float slit = gradNoise2D(float2(52.*a+.34*coarse,t*.176-3.44));
        float spread = smoothstep(.074,.434,depth);
        float caustic = smoothstep(.332,.849,coarse*.671+mix(slit,.5,spread*.813)*.329);
        float rays = .064+.43*caustic+.668*caustic*caustic;
        rays *= 1.+air.music*.324*silk(beam-.317*(air.pitch-.5),.13);
        float cone = silk(beam,.325)*silk(depth-.094,.29);
        water += glint*rays*cone*smoothstep(-.032,.074,depth);
    }
    water += float3(.012,.024,.038)*silk(beam+.096,.236)*silk(depth-.273,.236);
    // Ripples receding in perspective. Folded surface normals form bright seams.
    if (y < .34) {
        float scale = 1./(.53-y);
        float2 q = float2(u*scale*1.72,4.32*scale);
        float s = t*.18;
        float2 bend = float2(sin(q.y*1.61+s)+sin(q.x*3.1-q.y*.57-s),
                             sin(q.x*2.66+q.y*.81+s*1.4)+sin(q.y*2.1-s));
        q += bend*.127 + float2(-s*.122,s*.064);
        float f = fbm2(q*1.76);
        float h = fbm2(q*float2(2.2,3.31)+float2(f*.86,s*.13));
        float band=.061+min(.068,1.42*scale*scale*px/metric.y);
        float ridge = silk(h+f*.42-.663,band)*(.055/band);
        float white = smoothstep(.529,.794,h+.12*f);
        float window = silk(y-.166,.075)*silk(u,.57)*(1.-smoothstep(.262,.333,y));
        float spark = silk(u,.192)*silk(depth,.042);
        float3 edge = float3(.165,.237,.229)+.71*(resin-float3(.026,.247,.241));
        water += edge*(ridge*.619+white*.73+.28)*window;
        water += pearl*(f*.573+white*.556+.354*ridge)*spark;
        water += float3(.216,.334,.307)*silk(u,.335)*silk(depth,.103)*.59*(1.-smoothstep(.26,.34,y));
        // Rain hits the *outside* of the ceiling. Its expanding rims
        // focus light on the underside of the breaking capillary waves.
        if (air.rain>0.) {
            float rim = scorelight::impact(float2(u+.009*bend.x,depth*1.66),t,px);
            float well = air.rain*silk(depth,.094)*(1.-smoothstep(.27,.336,y));
            water *= 1.-.45*well;
            water += float3(.58,.766,.935)*rim*well;
        }
        if (air.storm>0.) {
            float2 cloud = scorelight::bank(float2(x,depth*1.62+.012*bend.x),t);
            float veil = air.storm*(1.-smoothstep(.256,.335,y));
            water *= 1.-veil*(.23+.49*cloud.x);
            water += float3(.683,.272,.184)*cloud.y*veil;
        }
        if (air.sea>0.) {
            float foam = scorelight::swell(float2(u,depth*1.61+.003*bend.y),t,px);
            water += float3(.26,.466,.47)*foam*silk(depth,.083)*air.sea*(1.-smoothstep(.27,.336,y));
        }
        water *= .40+.60*smoothstep(.014,.153,y);
    }
    if (air.brook>0.) {
        float2 stream = float2(depth*metric.y*1.13,u+depth*1.61-.179*sin(10.*depth));
        float wall = stream.y+.03*sin(t*.466+9.*depth);
        if (abs(wall)<.35) {
            float weft = scorelight::braid(float2(stream.x,wall*.63),t,px);
            water += float3(.39,.562,.403)*weft*air.brook*silk(y-.42,.21);
        }
    }
    if (air.fog>0.) {
        float upper = (y-.32)*metric.y*.76;
        float lower = (y-.55)*metric.y*.71;
        float mist = 0., milk = 0.;
        if (abs(upper)<.354) mist = scorelight::mist(float2(x,upper),t);
        if (abs(lower)<.354) milk = scorelight::mist(float2(-x,lower),-t);
        water = mix(water,float3(.858,.851,.843),(.49*mist+.22*milk)*air.fog);
    }
    return water;
}

// Slabs of basalt in four planes, with grazing blue light and copper coralline rims.
// Below the staff, these layers are affine in the moving water colour.
// Cache only the reflected rock light (rgb) and water transmission (a).
// The direct path still evaluates every layer for prints, cuts and low power.
template<bool bake>
static inline float4 reefCliffs(float2 uv,float2 metric,float px,float t,scorelight::Air air, float4 note, float phrase) {
    float y = uv.y;
    float x = (uv.x-.5)*metric.x;
    float shore = abs(uv.x-.497)*2.;
    float3 blue = float3(.019,.121,.161);
    float3 shadow = float3(.014,.049,.082);
    float3 deep = float3(.009,.024,.039);
    float3 foam = float3(.301,.681,.639);
    // Resolve the silhouette before tracing the glass ceiling or the
    // shafts behind opaque rock. The same ridge drives depth and colour.
    float2 q = float2(x,y*metric.y);
    float n = .5;
    float cut = 1.;
    float mask = 0.;
    float shelf = 1.;
    if (y>.474 || (y>.247 && shore>.448)) {
        float2 side = float2(x-.013*sin(y*13.),.53+.152*y);
        n = fbm2(side*float2(6.4,3.45)+.211);
        cut = .733-.361*pow(shore,3.1)+.066*sin(11.7*x-.21)+.21*(n-.5);
        mask = smoothstep(cut-.009,cut+.009,y);
        if (y>.50) shelf = .793-.183*shore*shore+.034*cos(x*17.+1.8)+.091*(gradNoise2D(float2(x*24.,1.32))-.5);
    }
    float4 col = 0.;
    if (mask<1. && y<shelf+px) {
        float3 sea = bake ? float3(0.) : reefWater(uv,metric,t,px,air);
        col = bake ? float4(0.,0.,0.,1.) :
            float4(scorelight::cantabile(sea,uv-float2(0.,.081),metric.x/metric.y,px,t,foam,float3(1.,.827,.485),note,.73,phrase),0.);
        if(y>.247 && y>.359-.19*shore*shore) {
            float ridge = .624-.255*shore*shore+.047*sin(x*11.+1.31)+.058*sin(x*19.9)
                        +.19*(fbm2(q*float2(7.15,1.65)+2.4)-.5);
            float high = smoothstep(ridge-.026,ridge+.026,y);
            float rim = silk(y-ridge,.037);
            col = mix(col,float4(sea*.66+blue*.28+foam*.048*rim,.66),high*.82);
        }
    }
    if (mask<=0. && y<shelf-px) return col;
    float face = fbm2(q*float2(24.,14.)-n*3.);
    if(y<shelf+px) {
        float lit = silk(y-cut,.129)*(.366+face);
        float3 mid = mix(shadow,blue,saturate(.35+lit*.61+(n-.5)*.82));
        mid += foam*lit*max(0.,face-.358)*.38;
        mid += foam*.116*silk(y-cut,.011)*(1.-shore*.31);
        col = mix(col,float4(mid,0.),mask);
    }
    if (y>shelf-px) {
        float3 stone = mix(deep,blue,.28*silk(y-shelf,.085)+.117*face);
        stone += float3(.147,.267,.297)*silk(y-shelf,.019)*face;
        col = mix(col,float4(stone,0.),smoothstep(shelf-px,shelf+px,y));
    }
    return col;
}

// The viewport starts above the attachment so the sample positions, including
// the quarter-pixel offset, match the live stage exactly. No resampling here.
fragment half4 reefBasaltFragment(MeadowVertexOut in [[stage_in]], constant float2 &size [[buffer(0)]]) {
    float side = min(size.x,size.y);
    return half4(reefCliffs<true>(in.uv,size/side,1./side,0.,scorelight::Air{},float4(0.),0.));
}

// Delicate sea fans at the two edges of the ravine. Reflecting the local frame
// around each fork gives a branching skeleton without a ray march or a texture.
static inline float3 reefFan(float3 col,float2 p,float scale,float px,float t,float seed,float3 coral) {
    p /= scale;
    if(abs(p.x)>.83 || p.y < -1.5 || p.y>.12) return col;
    p = float2(p.x,-p.y);
    float height = p.y;
    p.x += height*(.078*sin(4.7*height+seed+t*.43)+.087*sin(2.4*height+seed));
    float e = px/scale;
    float branch = .365;
    float radius = .038;
    float wood = 0.;
    float light = 0.;
    float buds = 0.;
    float polyp = 0.;
    for(int j=0;j<6;j++) {
        float d = length(float2(p.x,p.y-clamp(p.y,0.,branch)));
        float r = radius*(1.-.23*saturate(p.y/branch));
        wood = max(wood,1.-smoothstep(r-e,r+e,d));
        light = max(light,silk(d-r*.61,e*.39+r*.35)*saturate(p.x/r+.31));
        if(j>=4) {
            float span = length(p-float2(0.,branch));
            buds=max(buds,silk(span,.017+e*.74));
            polyp=max(polyp,silk(span,.067));
        }
        float angle = .407+.151*sin(2.41*float(j)+seed)+.164*step(p.x,0.);
        p = float2(abs(p.x),p.y-branch*.92);
        p = float2(cos(angle)*p.x-sin(angle)*p.y,sin(angle)*p.x+cos(angle)*p.y);
        branch *= .769;
        radius *= .727;
    }
    float3 base = mix(float3(.046,.034,.118),coral,saturate(height*.74-.021));
    col += coral*polyp*.087;
    col = mix(col,base,wood*.89*smoothstep(-.011,.206,height));
    col += coral*light*.18*smoothstep(0.,.18,height) + float3(1.,.816,.522)*buds*.126;
    return col;
}

static inline float3 reefGarden(float3 col,float2 uv,float2 metric,float px,float t) {
    float shoulder = abs(uv.x-.49);
    float y = uv.y;
    if(y<.318 || y>.969) return col;
    bool west = uv.x<.5;
    float2 offset = float2(west ? uv.x : 1.-uv.x,y)*metric;
    float height = min(1.,metric.y*.69);
    float2 trunk = offset-float2(.067,(west?.669:.654)*metric.y);
    float3 seaBlue = float3(.106,.371,.427);
    float3 rose = float3(.451,.268,.216);
    float3 amethyst = float3(.267,.281,.347);
    float3 peach = float3(.521,.358,.238);
    col = reefFan(col,trunk,float(west?.252:.201)*height,px,t,west?.3:4.74,west?amethyst:seaBlue);
    float2 sprig = offset-float2(west?.16:.102,(west?.727:.708)*metric.y);
    col = reefFan(col,sprig,(west?.168:.188)*height,px,t,west?3.33:.94,west?rose:peach);
    // Eelgrass and anemones rooted on the shelves in the foreground.
    if (y>.485) {
        for (int j=0;j<2;j++) {
            float layer = float(j);
            float freq = 21.8+layer*9.3;
            float land = .792-.55*shoulder*shoulder + .023*sin(14.*uv.x+.21*layer) + layer*.066;
            float h = (land-y)*metric.y;
            if (h<-.077 || h>.323) continue;
            float shift = sin(13.*h+t*.64+layer*2.)*.162*h;
            float stemX = uv.x*metric.x+.147*h+shift;
            float s = stemX*freq;
            float2 seed = hash22(float2(floor(s),52.+17.*layer));
            float root = .055*seed.y;
            float stem = (.073+.217*seed.x*seed.x)*height*(1.-layer*.16);
            float k = (h+root)/stem;
            if (k<-.05 || k>1.31) continue;
            float belly = saturate(1.-k);
            float bend = .105*sin(5.68*k+seed.x*9.14);
            float d = (fract(s)-.5+bend)/freq;
            float focus = smoothstep(.0,.09,belly)*smoothstep(-.043,.53,k)*smoothstep(.485,.596,y);
            float w = (.204+.142*seed.y)/freq*(.06+.97*sqrt(belly));
            float cut = filament(d,w,px*1.67)*focus;
            float3 blade = mix(float3(.016,.052,.079),seaBlue*.84,saturate(k*.71+.26*seed.x));
            blade = mix(blade,amethyst,.42*seed.y);
            float bladeSide = d/max(px,w);
            blade *= .62+.42*smoothstep(-.58,.31,bladeSide);
            blade += float3(.067,.118,.118)*silk(d-w*.58,w*.26+px);
            col = mix(col,blade,cut*(.49+.24*layer));
            if (seed.x<=.651) continue;
            float cap = length(float2(d,(k-1.)*stem*.69));
            float aperture = smoothstep(.651,.93,seed.x)*(.234+.102*sin(t*.63+56.*seed.x));
            float3 fire = mix(rose,float3(1.,.825,.474),seed.y);
            col += fire*aperture*smoothstep(.485,.611,y)*(filament(cap,.0021+.0013*seed.y,px)+.25*silk(cap,.014));
            if (layer==0. && cap<.018 && aperture>.087) {
                float2 floret = float2(abs(d)-.0044,(k-1.)*stem-.0052);
                float petal = length(floret*float2(1.34,.75));
                float mask = filament(petal,.0043,px)*aperture*smoothstep(.485,.611,y);
                col += fire*mask*.549;
            }
        }
    }
    // Shadow gathers at the roots, where small luminous discs colonise the rock.
    if(y>.56 && y<.821 && shoulder>.18) {
        float shelf = .745-.396*shoulder*shoulder+.022*sin(17.*uv.x);
        float depth = (y-shelf)*metric.y;
        float2 field = float2(uv.x*metric.x,depth)*33.;
        float2 seed = hash22(floor(field));
        float2 q = (fract(field)-.216-.568*seed);
        float d = length(q*float2(.93,1.17));
        float density = silk(depth,.061)*smoothstep(.18,.47,shoulder)*smoothstep(.34,.91,seed.x);
        float3 tint = mix(float3(1.,.41,.263),float3(.302,.509,1.),seed.y);
        col += tint*density*(silk(d,.157)*.274+silk(d-.133,.067)*.117);
    }
    return col;
}

// One distant plane of softly focused plankton, one near plane of
// hollow bubbles. Leave open water between the two at the musical staff.
static inline float3 reefPlankton(float3 col, float2 p,float px,float t,float exposure) {
    for (int layer=0;layer<2;++layer) {
        float freq = layer==0 ? 13.8 : 5.1;
        float2 q = (p+float2(.003*t,(.019+.024*layer)*t))*freq;
        // The lowest lit cell centre is .226 + .548 * .728.
        // Subtract the full support radius in cell space before hashing.
        if (fract(q.y)<(layer==0 ? .297 : .503)) continue;
        float2 seed = hash22(floor(q)+23.*layer);
        if (seed.y<.728) continue;
        float2 d = (fract(q)-.226-.548*seed)/freq;
        d.x += .082/freq*sin(34.*seed.x+t*.76+2.*p.y);
        float rr = dot(d,d);
        if (rr>.00056) continue;
        float power = exposure*(.63+.278*cos(45.*seed.y+t*(.5+seed.x)))*smoothstep(.728,.855,seed.y);
        if (layer==0) {
            float core=.00174+.00136*seed.x+.44*px;
            float3 tint=mix(float3(.378,.72,.821),float3(.986,.778,.508),seed.x);
            col+=tint*(.161*exp2(-rr/(core*core))+.032*exp2(-rr*14800.))*power;
        } else {
            float r = length(d);
            float radius=.003+.0067*seed.x*seed.x;
            float2 spot = d + float2(.39,.54)*radius;
            float core = .228*radius+.62*px;
            float glint = exp2(-dot(spot,spot)/(core*core));
            float rim = silk(r-radius,.184*radius+.68*px);
            float sky = saturate(.49-(d.y+.37*d.x)/radius);
            col*=1.-.163*power*filament(r,.84*radius,px);
            col+=power*(float3(.786,.947,.956)*(.443*glint+.162*sky*rim)
                 +float3(.334,.798,.793)*(.121*rim+.084*silk(r,1.64*radius)));
        }
    }
    return col;
}

// A pendant sea jellyfish. The bell is the front of an ellipsoid cut by a
// tilted, scalloped rim. Two folded oral arms hang between seven fine tentacles.
static inline float3 reefFlower(float3 col,float2 local,float px,float t,float4 crown,float4 cycle,float active) {
    float pulse = cycle.z;
    float seed = dot(crown.xy,float2(13.,32.));
    float breadth = crown.z*(1.+pulse*.137);
    float2 v = local/breadth;
    float reach = 1.65 + .24*max(0.,v.y);
    if (abs(v.x)>reach || v.y< -1.67 || v.y>3.97) return col;
    float angle = .104*sin(t*.48+seed)+.127*cos(seed);
    float2 p = float2(v.x*cos(angle)-v.y*sin(angle),v.y*cos(angle)+v.x*sin(angle));
    float e = min(.05,px/breadth);
    float beats = crown.w;
    float tint = saturate(cycle.w/12.+.142*cos(1.570796*cycle.x+.43));
    float3 flame = float3(.981,.458,.217);
    float3 lilac = float3(.653,.431,.846);
    float3 mint = float3(.174,.751,.722);
    float3 pearl = float3(.981,.938,.817);
    float3 bright = mix(mint,lilac,smoothstep(.092,.575,tint));
    bright = mix(bright,flame,smoothstep(.513,.717,tint));
    if(active<0.) bright = float3(1.,.19,.24);
    float3 edge = mix(bright,pearl,.44);
    float3 ink = float3(.013,.044,.088);
    float radiusSquared = dot(p,p);
    float glow = exp2(-radiusSquared/(.702*.702))*(1.-smoothstep(1.28,1.61,sqrt(radiusSquared)));
    float shadow = silk(length((p-float2(0.,.41))*float2(.841,.64)),.764);
    col *= 1.-shadow*.272*(1.-smoothstep(1.28,1.61,abs(v.x)))*smoothstep(-1.669,-1.316,v.y);
    col += bright*glow*(.047+pulse*.231);
    // Twisting frills catch the surface light along the two oral arms.
    if(p.y>-.12 && p.y<3.501) {
        float h = p.y;
        float phase = h*3.27-t*.868+seed;
        float current = .136*sin(h*1.29+t*.573+seed)*h-.029*h*h;
        float tx = p.x-current;
        float fade = smoothstep(-.12,.1,h)*(1.-smoothstep(2.12,3.62,h))*(1.-smoothstep(reach-.29,reach,abs(v.x)));
        float impulse = silk(h-3.21*(1.-pulse),.294)*pulse;
        // The three harmonics of each tendril have a combined amplitude
        // of .159. Keep the .163 support and rounding slack on either side.
        float spacing=.257-.11*smoothstep(.04,2.56,h);
        float curl=.5+.62*h;
        float span=.164+.159*curl;
        if (abs(tx)<1.36) for(int j=0;j<7;j++) {
            float i=float(j)-3.;
            if (abs(tx-i*spacing)>span) continue;
            float length = 3.16-.362*abs(i)+.34*sin(i*6.64+seed);
            if (h>=length) continue;
            float a = phase*(.771+.069*i)+i*2.34;
            float furl = .091*sin(a)+.042*sin(a*1.92+3.)+.026*sin(3.87*a+seed);
            float stalk = i*spacing + furl*curl;
            float d = tx-stalk;
            if (abs(d)>.163) continue;
            float width = (.0088+.0027*cos(a))*(1.-.141*h);
            // A filament narrower than one sample loses opacity, not continuity.
            float spread = sqrt(width*width+.656*e*e);
            float strand = silk(d,spread)*(width/spread);
            float knot = silk(d,.022+e*.41)*silk(fract(h*3.68-t*.276+i*.31)-.5,.118);
            float fall = 1.-smoothstep(length-.41,length,h);
            col += (edge*strand*.481 + bright*silk(d,.059)*.078 + pearl*knot*.087)*fade*fall*(.81+impulse);
            if(h<2.37 && (j==2 || j==4)) {
                float flounce = .073+.023*sin(a*1.98)+.014*cos(a*5.8+.45*sin(a*3.71));
                float ribbon = 1.-smoothstep(flounce-e,flounce+e,abs(d));
                float sheen = silk(d-flounce*.76,.019+e*.43);
                float height = fade*(1.-smoothstep(1.02,2.37,h));
                float fold = d/max(.018,flounce);
                float ruffle = sin(5.37*a+1.156*fold+2.03*sin(a*2.47));
                float3 satin = mix(ink,bright,.413+.216*cos(a*1.98+.466*fold)+.173*ruffle);
                satin += edge*silk(fold+.264,.31)*.21;
                col = mix(col,satin,ribbon*height*.583);
                col += (bright*sheen*.232+edge*silk(d+flounce,.009+.62*e)*(.191+.09*ruffle))*height;
            }
        }
    }
    // The bell, ring canal, beat pearls and reflected wave fit one disc.
    if (radiusSquared>2.33) return col;
    float wave = sin(t*1.31+seed);
    float rise = .614+.314*tint+.073*wave-.139*pulse;
    float2 q = float2(p.x,(p.y-.067)/rise);
    float r = length(q);
    if (abs(p.x)<1.047 && p.y> -1.26 && p.y<.55) {
        float arc = sqrt(max(.0001,1.-p.x*p.x));
        float facing = asin(clamp(p.x,-1.,1.));
        float segment = (facing/3.14159265+.5)*beats;
        float petal = cos(segment*6.2831853);
        float hem = .075+arc*(.182-.018*petal+.013*sin(4.*facing+t*.92)+.005*arc*cos(27.*facing+seed));
        float back = .071-arc*(.196+.017*petal);
        float rear = silk(p.y-back,.019+.61*e);
        float opening = smoothstep(back-e,back+e,p.y)*(1.-smoothstep(hem-e,hem+e,p.y))*smoothstep(-e,e,1.-abs(p.x));
        col = mix(col,ink,.369*opening);
        col += edge*.178*rear*smoothstep(-e,e,1.-abs(p.x));
        float2 sun = float2(p.x*1.09,(p.y-.073)*3.6);
        float irradiance = silk(length(sun),.51);
        col += bright*irradiance*(.171+.191*pulse);
        col += bright*silk(length(sun)-.684,.084)*.114;
        float scallop = smoothstep(-.49,.03,p.y)*.009*petal*smoothstep(.0,.33,arc);
        float dist = r-1.+scallop;
        float mask = (1.-smoothstep(-e,e,dist))*(1.-smoothstep(hem-e,hem+e,p.y));
        float z = sqrt(max(.0,1.-dot(q,q)));
        float3 normal = float3(q,z);
        float ndl = saturate(dot(normal,normalize(float3(.327,-.78,.391))));
        // Short paths through the mesoglea transmit the surrounding water.
        // At grazing angles the upper surface reflects the daylight above.
        float grazing = (1.-z)*(1.-z);
        float3 reflected = mix(float3(.483,.712,.788),pearl,.596*ndl);
        if (mask>0.) {
            float3 dye = mix(ink,bright,.195+.48*ndl+.124*pulse);
            // The back rim is seen through thicker tissue near the apex.
            // Warm transmitted light rolls into a cold, shallow reflection.
            float3 film = mix(dye,reflected,grazing*.594);
            float thickness = .236+.148*ndl+.28*grazing;
            float heel = silk(q.y+.196-.12*q.x,.298);
            float turn = silk(q.x-.369*q.y+.271,.49);
            col *= 1.-mask*(.162+.17*heel)*z;
            col = mix(col,film,mask*thickness);
            col += mask*bright*(.161*heel*turn+.067*ndl*z+.073*grazing);
            float ribbon = silk(q.y+.531+.108*q.x-.286*q.x*q.x,.146);
            col += reflected*(.108*ribbon*(.19+.81*turn)+.063*heel)*mask*ndl;

            // Radial canals divide twice as they approach the marginal ring.
            float radius = saturate(1.+q.y);
            float ribAngle = atan2(q.x,max(.006,z))+.028*sin(q.y*4.53+t*.614);
            float param = (ribAngle/3.141593+.5)*beats;
            float d = abs(fract(param+.5)-.5);
            float fork = .247*smoothstep(.219,.726,radius);
            float split = .104*smoothstep(.534,.981,radius);
            float hair = abs(abs(d-fork)-split);
            // The canal pattern compresses at grazing angles on the bell.
            float nominal=.021+1.14*e;
            float span=min(.119,max(nominal,e*beats*.098/max(.152,z)));
            float rib = silk(hair,span)*(nominal/span)*smoothstep(.047,.277,radius);
            float filamentBed = silk(d-fork,.109)*smoothstep(.142,.781,radius);
            float ray = silk(r-.911,.049+e)*ndl;
            float lens = silk((r-.764)-.022*cos(7.7*facing),.023+.51*e)
                         * silk(q.x-.328,.194)*smoothstep(.291,.53,-q.y);
            float3 lace = bright*(.061*filamentBed+.084*ndl)+edge*(.191*ray+.146*rib);
            // A pressure front descends from the apex after the bell sounds.
            // The glass between the canals picks up its opposite colour.
            float front=ribAngle*.297+.183*petal;
            float height=q.y+.87-1.12*(1.-pulse)+.063*front;
            float arcLight=silk(height,.103+e);
            float glaze=silk(height-.061,.014+e);
            float3 fringe=mix(float3(.369,.887,.914),float3(.996,.733,.346),turn);
            float3 band=(fringe*(.193*arcLight+.241*glaze)+edge*arcLight*.417*rib)*pulse;
            col += (lace + reflected*(.432*lens+.127*grazing)+band)*mask;
        }
        float outer = silk(dist+.004,.0076+e*.544);
        col += (reflected*.247+edge*.135)*outer*(1.-smoothstep(hem-.048,hem,p.y));
        float side = smoothstep(.0,.163,arc);
        float hemline = silk(p.y-hem,.011+e*.617);
        float ring = silk(p.y-hem+.042*arc,.019+e*.32);
        col += side*(edge*(.369*hemline+.149*ring)+bright*silk(p.y-hem,.065)*.131);

        if (mask>0.) {
            // Four translucent horseshoe folds seen obliquely through the bell.
            float2 anatomy = float2(p.x+.044*z,(p.y+.145)*1.654);
            float theta = seed*1.83+.17*wave;
            anatomy = float2(anatomy.x*cos(theta)+anatomy.y*sin(theta),
                             anatomy.y*cos(theta)-anatomy.x*sin(theta));
            anatomy.x += .023*sin(17.1*anatomy.y+seed);
            float2 fold = abs(anatomy)-float2(.153,.137);
            float arcTurn = smoothstep(-.094,.034,fold.x+fold.y);
            float openingLight = silk(length(fold)-.113-.021*pulse,.021+e*.429);
            float focus = silk(length(anatomy),.331);
            col = mix(col,ink,.36*focus*mask);
            col += (edge*openingLight*.207*arcTurn+bright*focus*(.154+.156*pulse))*mask;
        }
        if (q.y<.014) {
            // One pearl for every onset in a bar, one warm travelling reflection.
            float meridian = (atan2(q.x,-min(-.001,q.y))/3.141593+.5)*beats;
            float tick = abs(floor(cycle.y)-floor(meridian));
            float shimmer = (1.-step(.1,tick))*pulse;
            float2 bead = float2((fract(meridian)-.5)*2.551/ beats,r-.817);
            float spot = length(bead);
            float gate = 1.-smoothstep(-.036,.014,q.y);
            float diameter = .019+e*.472+.03*shimmer;
            float halo = silk(spot,diameter*1.61);
            col = mix(col,ink,halo*.429*gate);
            float2 star = abs(bead);
            float crossRay = silk(star.x,.014+e*.45)*silk(star.y,.128)+silk(star.x,.097)*silk(star.y,.011+e*.54);
            col += pearl*crossRay*shimmer*gate*.573;
            col += (pearl*silk(spot,diameter)*.639+flame*halo*shimmer*.69)*gate;
        }
    }
    float seedLight = length((p-float2(-.057,-.017))*float2(.88,1.42));
    col += pearl*silk(seedLight,.043)*(.181+.362*pulse);
    col += bright*silk(seedLight,.164)*(.141+.216*pulse);
    float waveR = 1.415-.729*pulse;
    if(pulse>.01) col += edge*filament(length(p)-waveR,e*.52,e)*pulse*.247;
    if(abs(active)>.1) {
        float d = length(p);
        float theta = atan2(p.y,p.x);
        float gap = smoothstep(.0,.225,abs(cos(theta*2.)));
        float trail = sqrt(.000104+.52*e*e);
        col += (active<0.?bright:pearl)*silk(d-1.12,trail)*gap*(.0068/trail);
    }
    return col;
}

// A spark rides a bowed current to the nearest neighbour. Opposing currents
// choose opposite sides of the same chord and meet at the bell.
static inline float3 reefCurrent(float3 col,float2 local,float2 chord,float age,float px) {
    if(age<0. || age>1. || any(abs(local-.5*chord)>.5*abs(chord)+.349)) return col;
    float span = length(chord);
    if(span<.042) return col;
    float3 mote = float3(1.,.856,.486);
    float reach = silk(age-.74,.103)*silk(length(local-chord),.126);
    col += mote*.167*reach;
    float2 axis = chord/span;
    float s = dot(axis,local)/span;
    float lateral = dot(float2(-axis.y,axis.x),local);
    float arc = min(.118,span*.24);
    if(s<-.21 || s>1.22 || abs(lateral)>arc+.063) return col;
    float bow = arc*sin(clamp(s,0.,1.)*3.14159265);
    float fraction = saturate(age/.743);
    float z = (s-fraction)*span;
    float d = lateral-bow;
    float head = length(float2(d,z));
    float fade = smoothstep(.0,.127,age)*(1.-smoothstep(.71,1.,age));
    float tail = silk(z,.113)*smoothstep(-.037,0.,-z)*smoothstep(-.014,.047,s);
    float3 glimmer = float3(.385,.927,.978);
    float beam = filament(d,.0011,px)*.61 + silk(d,.009)*.195;
    float aura = silk(head,.021)*.29 + silk(head,.005)*.95;
    return col + (mote*aura + glimmer*beam*tail)*fade;
}

// A single spun gold thread for imitation, two crossing silk strands for
// contrary motion. The glissando takes exactly half a beat of the caller.
// Opposing voices bow to opposite sides, even on reciprocal links.
static inline float3 reefDuet(float3 col,float2 local,float2 chord,float4 link,float px,float t) {
    float sq = dot(chord,chord);
    if (sq<.001) return col;
    // Reject pixels outside the whole arc before dividing in chord space.
    if (any(abs(local-.5*chord)>.5*abs(chord)+.219)) return col;
    float along = dot(local,chord)/sq;
    if (along<0. || along>1.) return col;
    float span = sqrt(sq);
    float lateral = dot(local,float2(-chord.y,chord.x))/span;
    float arc = min(.123,span*.246);
    if (abs(lateral)>arc+.097) return col;
    float bow = sin(along*3.14159265);
    float wave = sin(10.*along-t*1.236+chord.x*3.);
    float d = lateral+bow*(arc+.014*wave);
    if (abs(d)>.073) return col;
    bool mirror = link.w==3. || link.w==5.;
    bool detach = link.w==6.;
    bool preview = link.w>=4.;
    float stepTime = preview ? fract(t*.79) : link.z;
    float twist = mirror ? sin(along*11.96-t*1.261)*.0128*bow : 0.;
    float z = abs(d)-abs(twist);
    float3 brass = float3(1.,.673,.296);
    float3 rose = float3(.986,.367,.694);
    float3 pearl = float3(1.,.979,.846);
    float3 ice = float3(.492,.934,1.);
    float3 dye = detach ? float3(1.,.22,.188) : mirror ? mix(rose,ice,smoothstep(-.002,.002,d-twist)) : brass;
    float3 ink = float3(.025,.038,.162);
    float opacity = preview ? 1. : .74;
    float taper = smoothstep(.022,.235,bow)*opacity;
    if (detach) taper *= smoothstep(.16,.35,abs(along-.5));
    float w = .00088+px*.267;
    float strand = filament(z,w,px);
    float halo = silk(z,.0073);
    col = mix(col,ink,taper*(.38*halo+.32*strand));
    col += (dye*strand*.843+pearl*halo*.113)*taper;
    // The slow capillary glimmer still indicates direction while silent.
    float phase = (along*span*.99-t*.047)*10.96;
    float bead = length(float2(z,(fract(phase)-.5)*.091));
    col += (pearl*silk(bead,.00231+.37*px)*.62+dye*silk(bead,.008)*.24)*taper;
    if (stepTime>=0. && stepTime<1.17 && !detach) {
        float x = (along-stepTime)*span;
        float head = length(float2(d-twist,x));
        float tail = silk(x,.119)*smoothstep(-.036,.0,-x);
        float spark = silk(head,.0056+.38*px)+.456*silk(head,.019);
        float flare = silk(x,.0021)*silk(d-twist,.027)+silk(x,.039)*silk(d-twist,.0019);
        col += (pearl*(spark+.423*flare)+dye*tail*(strand*.51+halo*.274))*taper;
    }
    return col;
}

// Two schools trade places in the shaft of light. Translate the flock
// along a continuous arc, then flex each spine about its own centre.
// A strike opens a short-lived lane between the two halves of the shoal.
static inline float3 reefShoal(float3 col, float2 uv,float2 metric,float px,float t,
                               float4 hit,float energy) {
    if (uv.y<.239 || uv.y>.652) return col;
    float2 world=(uv-float2(.5,.397))*metric;
    float reach=metric.x+.87;
    float swim=t*.069/reach+.557;
    float travel=fract(swim);
    bool far=(int(floor(swim))&1)!=0;
    float scale=far ? .68 : 1.;
    float flow=far ? -1. : 1.;
    float x=(travel-.5)*reach;
    float y=.034*sin(1.59*t*.31)+.014*cos(.86*t);
    if(far) y+=.056;
    float2 local=float2(flow*world.x-x,world.y-y);
    if(local.x<-.303 || local.x>.138 || abs(local.y)>.247) return col;
    float2 aim=(hit.xy-.5)*metric;
    aim.y+=.103*metric.y;
    float seek=length(aim-float2(x*flow,y));
    float shock=hit.z*silk(seek-.31*(1.-hit.z),.33);
    float tilt=-.136+.097*sin(t*.424);
    float fade=smoothstep(.239,.277,uv.y)*(1.-smoothstep(.55,.652,uv.y));
    for(int j=0;j<7;++j) {
        float i=float(j);
        float row=j==0 ? 0. : ((j&1)==1 ? 1. : -1.);
        float lane=floor((1.+i)*.5);
        float2 p=local/scale;
        p.x+=lane*.067+.02*row+.012*cos(1.51*t+i*6.944);
        if(abs(p.x)>.064) continue;
        p.y-=row*(.009+.018*lane+.043*shock)+tilt*local.x+.011*cos(t*1.53-i*1.161);
        if(abs(p.y)>.027) continue;
        float len=.022-.0015*lane+.0027*cos(2.47*i);
        float2 z=p/len;
        float bend=sin(t*5.2+i*7.12+1.21*z.x);
        float taper=saturate(.42-.64*z.x);
        z.y+=.357*bend*taper*taper;
        float body=length(float2(z.x-.057,z.y*2.94))-.89;
        float fork=abs(z.y)+.642*(z.x+.579);
        float tail=max(fork,max(z.x+.657,max(-z.x-1.412,-z.x-1.021-.862*abs(z.y))));
        float e=px/(scale*len);
        float alpha=1.-smoothstep(-.92*e,.84*e,min(.49*body,tail));
        float lamp=.5+.5*cos(.911*t-i*.88);
        float3 amber=float3(.996,.751,.354);
        float3 flank=mix(float3(.031,.152,.231),amber,.417+.287*lamp);
        float beam=silk(z.y+.074,.084+.43*e)*silk(z.x,.636);
        flank+=float3(.621,.812,.719)*beam*(.42+.31*energy);
        float2 eye=z-float2(.557,-.017);
        flank*=1.-.78*silk(length(eye),.088+.35*e);
        col=mix(col,flank,alpha*fade*(far?.384:.737));
    }
    return col;
}

static inline float4 reefStage(MeadowVertexOut in, constant LoomFrame &f,
                               constant float4 *board, float3 col, uint coverage) {
    float2 uv = in.uv;
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    float px = 1./side;
    float t = f.time;
    scorelight::Air air = scorelight::read(f.climate);
    float current = air.wind*(.24+.12*sin(5.*uv.y-t*1.14))
                  + air.sea*.122*sin(t*1.22-uv.y*6.7);
    // Loops of refracted light gather in the deep ravine. Distortions run
    // in opposite directions around the same swaying sea grass.
    if (uv.y>.538 && uv.y<.809) {
        float2 q = (uv-float2(.5,.683))*metric;
        float y = q.y+.137*abs(q.x)+.041*sin(q.x*8.7-t*.427);
        float glow = silk(y,.136)*smoothstep(.538,.606,uv.y)*(1.-smoothstep(.712,.809,uv.y));
        float lens = sin(q.x*37.-t*.873+1.59*sin(16.*y+q.x*8.7));
        float light = cos(y*57.-.614*t+1.316*sin(16.*q.x+t*.53));
        float seam = silk(lens+light,.13);
        float3 film = mix(float3(.066,.171,.189),float3(.167,.129,.188),smoothstep(-.853,.902,lens));
        col += film*(.191+.265*seam)*glow*(.65+.51*air.music);
    }
    col = reefShoal(col,uv,metric,px,t,f.light,f.energy);
    col = reefGarden(col,uv,metric,px,t);
    int n = clamp(int(board[0].x),0,8);
    if (n == 0) {
        // A distant bloom only suggests what can be planted here.
        float2 c = float2(.445+.094*sin(.192*t),.415+.032*sin(t*.46));
        float4 bud = float4(c,.164,7.);
        float3 ghost = reefFlower(col,(uv-c)*metric,px,t,bud,float4(0.,0.,.12+.12*sin(.73*t),8.),0.);
        col = mix(col,ghost,.53+.06*sin(.619*t));
    }
    // Thread behind the bells, so a strand can never obscure a third player.
    uint valid = (1u<<uint(n))-1u;
    // Walk the visible instruments in their original paint order. This
    // preserves overlaps and the spark immediately behind its own bell.
    for(uint set=(coverage>>16)&valid;set!=0;set&=set-1) {
        int i=int(ctz(set));
        float4 link=board[3+i*3];
        if(link.w<2.) continue;
        float2 from=board[1+i*3].xy;
        col=reefDuet(col,(uv-from)*metric,(link.xy-from)*metric,link,px,t);
    }
    for(uint set=(coverage|(coverage>>8))&valid;set!=0;set&=set-1) {
        int i=int(ctz(set));
        float4 bud=board[1+i*3];
        float4 status=board[2+i*3];
        float2 local=(uv-bud.xy)*metric;
        float4 link=board[3+i*3];
        if((coverage&(256u<<i))!=0 && link.w==1.) col = reefCurrent(col,local,(link.xy-bud.xy)*metric,link.z,px);
        // Reject the whole moving bell before computing pulse, hue or
        // tentacle refraction. This bound includes the maximum tilt.
        if((coverage&(1u<<i))==0 || local.y < -1.91*bud.z || local.y > 4.53*bud.z) continue;
        float active = i==int(board[0].y) ? (board[0].z>0.?-1.:1.) : 0.;
        float distance = length((bud.xy-f.light.xy)*metric);
        float contact = f.light.z*silk(distance,.068);
        status.z = max(status.z,contact);
        float sprout = active>0. ? contact : 0.;
        bud.z *= 1.-.232*sprout*sprout;
        local.x -= current*max(0.,local.y-.33*bud.z);
        // The dome expands by at most 13.7%. Test its actual swept width
        // after advection. The tentacle envelope grows with depth alone.
        if(abs(local.x)>1.884*bud.z+.24*max(0.,local.y)) continue;
        col = reefFlower(col,local,px,t,bud,status,active);
    }
    float2 drift = uv*metric;
    drift.x -= current*.46;
    drift.y += .03*air.brook*sin(t*1.21+uv.x*6.46);
    float exposure = smoothstep(.072,.187,uv.y)*(1.-smoothstep(.639,.821,uv.y));
    if (exposure>0.) col = reefPlankton(col,drift,px,t,exposure);
    col *= 1.-.27*dot(uv-.5,uv-.5);
    col *= 1.-.71*smoothstep(.716,.916,uv.y);
    col *= .46+.54*smoothstep(.048,.161,uv.y);
    col = col/(1.+max(0.,col-.87)*.92);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}

fragment float4 glassReefFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                  constant float4 *board [[buffer(1)]]) {
    float side = min(f.resolution.x,f.resolution.y);
    float3 base = reefCliffs<false>(in.uv,f.resolution/side,1./side,f.time,scorelight::read(f.climate),f.light,f.edition.x).rgb;
    return reefStage(in,f,board,base,0xffffffu);
}

fragment float4 reefLiveFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                 constant float4 *board [[buffer(1)]], constant uint *bins [[buffer(2)]],
                                 texture2d<half> basalt [[texture(0)]]) {
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    scorelight::Air air = scorelight::read(f.climate);
    uint2 p = uint2(in.position.xy);
    uint top = uint(f.resolution.y)-basalt.get_height();
    float3 base;
    if (p.y<top) {
        base = reefCliffs<false>(in.uv,metric,1./side,f.time,air,f.light,f.edition.x).rgb;
    } else {
        float4 rock = float4(basalt.read(uint2(p.x,p.y-top)));
        base = rock.rgb;
        if (rock.a>0.) base += rock.a*reefWater(in.uv,metric,f.time,1./side,air);
    }
    uint2 tile = min(uint2(in.uv*32.),uint2(31));
    return reefStage(in,f,board,base,bins[tile.x]&bins[tile.y+32]);
}
