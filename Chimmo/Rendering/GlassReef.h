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
    float3 ink = float3(.009,.025,.097);
    float3 ocean = float3(.013,.214,.351);
    float3 resin = float3(.017,.323,.305);
    float3 glint = float3(.213,.40,.334);
    float3 pearl = float3(.95,.91,.748);
    ocean += air.rain*float3(.026,-.103,-.052) + air.storm*float3(.081,-.172,-.126)
           + air.brook*float3(-.008,.066,-.122) + air.sea*float3(.005,-.103,.121)
           + air.fog*float3(.105,.026,-.04);
    resin += air.rain*float3(.08,-.166,-.047) + air.wind*float3(.354,-.079,-.226)
           + air.storm*float3(.22,-.218,-.032) + air.brook*float3(.066,.026,-.087)
           + air.sea*float3(.029,-.122,.129) + air.fog*float3(.208,-.10,-.109);
    glint += air.storm*float3(.232,-.158,.009)+air.wind*float3(.29,-.056,-.198);
    pearl -= air.storm*float3(.145,.564,.15)+air.wind*float3(0.,.1,.364)+air.rain*float3(.32,.21,.022);
    float light = silk(beam,.43)*silk(y-.335,.316);
    float3 water = mix(ink,ocean,silk(y-.39,.27));
    water += resin*light;
    // A deep shelf of lapis separates the translucent creatures from the
    // aperture. Glints in the glass retain their colour over bright water.
    float shade = smoothstep(.173,.378,y);
    water *= mix(float3(1.),float3(.74,.594,.793),shade);
    // Shafts fan out from the same moving aperture as the surface illumination.
    float a = beam+.006*sin(17.*beam-t*.27);
    float coarse = gradNoise2D(float2(13.*a,t*.142));
    float slit = gradNoise2D(float2(63.*a,t*.19-3.44));
    float flow = gradNoise2D(float2(147.*a+.36*coarse,t*.385));
    float caustic = max(0.,coarse*1.4+slit*.52+.29*flow-.76);
    float rays = .55*caustic+caustic*caustic;
    rays *= 1.+air.music*.324*silk(beam-.317*(air.pitch-.5),.13);
    water += glint*rays*silk(beam,.33)*silk(depth-.114,.317)*smoothstep(-.024,.057,depth);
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
        float ridge = silk(h+f*.42-.663,.055);
        float white = smoothstep(.55,.77,h+.12*f);
        float window = silk(y-.166,.075)*silk(u,.57)*(1.-smoothstep(.262,.333,y));
        float spark = silk(u,.192)*silk(depth,.042);
        float3 edge = float3(.123,.317,.297)+.83*(resin-float3(.017,.323,.305));
        water += edge*(ridge*.86+white+.39)*window;
        water += pearl*(f*.6+white+.65*ridge)*spark;
        water += float3(.24,.52,.42)*silk(u,.335)*silk(depth,.103)*.59*(1.-smoothstep(.26,.34,y));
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
            water += float3(.44,.679,.438)*weft*air.brook*silk(y-.42,.21);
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
static inline float3 reefCliffs(float2 uv,float2 metric,float px,float t,scorelight::Air air, float4 note, float phrase) {
    float y = uv.y;
    float x = (uv.x-.5)*metric.x;
    float shore = abs(uv.x-.497)*2.;
    float3 blue = float3(.016,.137,.226);
    float3 shadow = float3(.013,.046,.127);
    float3 deep = float3(.008,.018,.058);
    float3 foam = float3(.30,.89,.82);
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
        mask = smoothstep(cut-.002,cut+.002,y);
        if (y>.50) shelf = .793-.183*shore*shore+.034*cos(x*17.+1.8)+.091*(gradNoise2D(float2(x*24.,1.32))-.5);
    }
    float3 col = 0.;
    if (mask<1. && y<shelf+px) {
        float3 sea = reefWater(uv,metric,t,px,air);
        col = scorelight::cantabile(sea,uv-float2(0.,.081),metric.x/metric.y,px,t,foam,float3(1.,.827,.485),note,.73,phrase);
        if(y>.247 && y>.359-.19*shore*shore) {
            float ridge = .601-.255*shore*shore+.047*sin(x*11.+1.31)+.058*sin(x*19.9)
                        +.19*(fbm2(q*float2(7.15,1.65)+2.4)-.5);
            float high = smoothstep(ridge-.004,ridge+.004,y);
            float rim = silk(y-ridge,.037);
            col = mix(col,sea*.54+blue*.44+foam*.102*rim,high*.78);
        }
    }
    if (mask<=0. && y<shelf-px) return col;
    float face = fbm2(q*float2(24.,14.)-n*3.);
    if(y<shelf+px) {
        float lit = silk(y-cut,.092)*(.32+face);
        float3 mid = mix(shadow,blue,saturate(.35+lit*.61+(n-.5)*.82));
        mid += foam*lit*max(0.,face-.393)*.66;
        mid += foam*.16*silk(y-cut,.005)*(1.-shore*.31);
        col = mix(col,mid,mask);
    }
    if (y>shelf-px) {
        float3 stone = mix(deep,blue,.28*silk(y-shelf,.085)+.117*face);
        stone += float3(.19,.366,.461)*silk(y-shelf,.019)*face;
        col = mix(col,stone,smoothstep(shelf-px,shelf+px,y));
    }
    return col;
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
        if(j>=3) {
            float span = length(p-float2(0.,branch));
            buds=max(buds,silk(span,.012+e*.60));
            polyp=max(polyp,silk(span,.067));
        }
        float angle = .407+.151*sin(2.41*float(j)+seed)+.164*step(p.x,0.);
        p = float2(abs(p.x),p.y-branch*.92);
        p = float2(cos(angle)*p.x-sin(angle)*p.y,sin(angle)*p.x+cos(angle)*p.y);
        branch *= .769;
        radius *= .727;
    }
    float3 base = mix(float3(.046,.034,.118),coral,saturate(height*.74-.021));
    col += coral*polyp*.168;
    col = mix(col,base,wood*.89*smoothstep(-.011,.206,height));
    col += coral*light*.23*smoothstep(0.,.18,height) + float3(1.,.816,.522)*buds*.41;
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
    float3 seaBlue = float3(.049,.472,.612);
    float3 rose = float3(.85,.34,.434);
    float3 amethyst = float3(.443,.268,.691);
    float3 peach = float3(.91,.536,.312);
    col = reefFan(col,trunk,float(west?.252:.201)*height,px,t,west?.3:4.74,west?amethyst:seaBlue);
    float2 sprig = offset-float2(west?.16:.102,(west?.727:.708)*metric.y);
    col = reefFan(col,sprig,(west?.168:.188)*height,px,t,west?3.33:.94,west?rose:peach);
    // Eelgrass and anemone stamens rooted on the shelves in the foreground.
    if (y>.485) {
        for (int j=0;j<3;j++) {
            float layer = float(j);
            float freq = 24.+layer*17.;
            float land = .792-.55*shoulder*shoulder + .023*sin(14.*uv.x+.21*layer) + layer*.041;
            float h = (land-y)*metric.y;
            if (h<-.077 || h>.323) continue;
            float shift = sin(17.*h+t*.67+layer*2.)*.107*h;
            float stemX = uv.x*metric.x+.147*h+shift;
            float s = stemX*freq;
            float2 seed = hash22(float2(floor(s),52.+17.*layer));
            float root = .055*seed.y;
            float stem = (.073+.217*seed.x*seed.x)*height*(1.-layer*.16);
            float k = (h+root)/stem;
            if (k<-.05 || k>1.31) continue;
            float d = (fract(s)-.5)/freq;
            float focus = (1.-smoothstep(.98,1.,k))*smoothstep(-.043,.53,k)*smoothstep(.485,.596,y);
            float w = (.174+.219*seed.y)/freq*(1.-k*.85);
            float cut = filament(d,w,px)*focus;
            float3 blade = mix(float3(.016,.054,.155),seaBlue*.84,saturate(k*.75+.28*seed.x));
            blade = mix(blade,amethyst,.462*seed.y);
            blade += float3(.167,.24,.237)*filament(d-w*.67,.0007,px);
            col = mix(col,blade,cut*.82);
            float cap = length(float2(d,(k-1.)*stem*.69));
            float aperture = smoothstep(.392,.73,seed.x)*(.615+.231*sin(t*.63+56.*seed.x));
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
    if(y>.56 && y<.821) {
        float shelf = .745-.396*shoulder*shoulder+.022*sin(17.*uv.x);
        float depth = (y-shelf)*metric.y;
        float2 field = float2(uv.x*metric.x,depth)*33.;
        float2 seed = hash22(floor(field));
        float2 q = (fract(field)-.216-.568*seed);
        float d = length(q*float2(.93,1.17));
        float density = silk(depth,.061)*smoothstep(.18,.47,shoulder)*smoothstep(.34,.91,seed.x);
        float3 tint = mix(float3(1.,.41,.263),float3(.302,.509,1.),seed.y);
        col += tint*density*(silk(d,.144)*.49+silk(d-.133,.044)*.316);
    }
    return col;
}

// Tiny bubbles catch both the bright skylight and the darker colour of the deep.
static inline float3 reefPlankton(float3 col, float2 p,float px,float t) {
    for(int layer=0;layer<3;layer++) {
        float freq = layer==0 ? 34. : (layer==1 ? 12.4 : 6.65);
        float2 q = (p+float2(.003*t,(.017+.014*layer)*t))*freq;
        float2 cell = floor(q);
        float2 seed = hash22(cell+23.*layer);
        if ((layer==0 && seed.x<.59) || (layer!=0 && seed.y<=.49)) continue;
        float2 d = (fract(q)-.19-.62*seed)/freq;
        d.x += .084/freq*sin(34.*seed.x+t*.76+2.*p.y);
        float r = length(d);
        float power = .64+.35*cos(45.*seed.y+t*(.5+seed.x));
        float3 c = mix(float3(.37,.84,1.),float3(1.,.72,.47),seed.x*seed.x);
        if (layer==0) {
            col += c*power*silk(r,.00086+.42*px)*smoothstep(.59,.95,seed.x)*.47;
        } else {
            float radius = (.0011+.0065*seed.x*seed.x*seed.x)*(.73+.22*layer);
            float3 glint = float3(.83,.979,1.);
            float l = silk(length(d+.48*radius),.26*radius+.45*px);
            float outline = filament(r-radius, max(.36*px,.12*radius),px);
            col += (glint*l*.84+c*outline*.39+c*silk(r,1.8*radius)*.126)*power;
        }
    }
    return col;
}

// A pendant sea flower. The canopy is the front of an ellipsoid cut by a
// tilted, scalloped rim. The opening reveals the stamens and their filaments.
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
    float3 flame = float3(1.,.357,.172);
    float3 lilac = float3(.517,.226,1.);
    float3 mint = float3(.083,.964,.838);
    float3 pearl = float3(1.,.938,.749);
    float3 bright = mix(mint,lilac,smoothstep(.092,.575,tint));
    bright = mix(bright,flame,smoothstep(.513,.717,tint));
    if(active<0.) bright = float3(1.,.19,.24);
    float3 edge = mix(bright,pearl,.53);
    float3 ink = float3(.033,.023,.179);
    float glow = silk(length(p),.702)*(1.-smoothstep(1.28,1.61,length(p)));
    float shadow = silk(length((p-float2(0.,.41))*float2(.841,.64)),.764);
    col *= 1.-shadow*.404*(1.-smoothstep(1.28,1.61,abs(v.x)))*smoothstep(-1.669,-1.316,v.y);
    col += bright*glow*(.186+pulse*.437);
    // Three ribbons turn around the central axis and seven fine roots trail in the current.
    if(p.y>-.15 && p.y<3.78) {
        float h = p.y;
        float phase = h*3.27-t*1.39+seed;
        float current = .165*sin(h*1.29+t*.648+seed)*h-.031*h*h;
        float tx = p.x-current;
        float fade = smoothstep(-.12,.1,h)*(1.-smoothstep(2.12,3.62,h))*(1.-smoothstep(reach-.29,reach,abs(v.x)));
        float impulse = silk(h-3.21*(1.-pulse),.294)*pulse;
        if (abs(tx)<1.36) for(int j=0;j<7;j++) {
            float i=float(j)-3.;
            float length = 3.16-.362*abs(i)+.34*sin(i*6.64+seed);
            float a = phase*.93+i*2.34;
            float furl = .118*sin(a)+.061*sin(a*1.74+3.);
            float stalk = i*(.257-.11*smoothstep(.04,2.56,h)) + furl*(.5+.62*h);
            float d = tx-stalk;
            if (abs(d)>.25) continue;
            float width = .009 + .005*cos(a);
            float strand = filament(d,width,e);
            float knot = silk(d,.022+e*.41)*silk(fract(h*3.68-t*.276+i*.31)-.5,.118);
            float fall = 1.-smoothstep(length-.41,length,h);
            col += (edge*strand*.43 + bright*silk(d,.073)*.096 + pearl*knot*.48)*fade*fall*(.81+impulse);
            if(j==2 || j==4) {
                float flounce = .105+.093*sin(a*1.98);
                float ribbon = 1.-smoothstep(flounce-e,flounce+e,abs(d));
                float sheen = silk(d-flounce*.74,.029+e*.43);
                float height = fade*(1.-smoothstep(1.02,2.37,h));
                float fold = d/max(.018,flounce);
                float3 satin = mix(ink,bright,.456+.341*cos(a*1.98+.466*fold));
                satin += edge*silk(fold+.264,.17)*.23;
                col = mix(col,satin,ribbon*height*.62);
                col += (bright*sheen*.29+edge*filament(d+flounce,e*.63,e)*.44)*height;
            }
        }
    }
    // The bell, stamen, beat pearls and reflected wave fit one disc.
    if (dot(p,p)>2.33) return col;
    float wave = sin(t*1.31+seed);
    float rise = .681+.33*tint+.087*wave-.156*pulse;
    float2 q = float2(p.x,(p.y-.067)/rise);
    float r = length(q);
    if (abs(p.x)<1.047 && p.y> -1.26 && p.y<.55) {
        float arc = sqrt(max(.0001,1.-p.x*p.x));
        float facing = asin(clamp(p.x,-1.,1.));
        float segment = (facing/3.14159265+.5)*beats;
        float petal = cos(segment*6.2831853);
        float hem = .075+arc*(.211-.043*petal+.031*sin(4.*facing+t*.92));
        float back = .071-arc*(.209+.024*petal);
        float rear = 1.-smoothstep(.02-e,.02+e,abs(p.y-back));
        float opening = smoothstep(back-e,back+e,p.y)*(1.-smoothstep(hem-e,hem+e,p.y))*smoothstep(-e,e,1.-abs(p.x));
        col = mix(col,ink,.53*opening);
        col += bright*.315*rear*smoothstep(-e,e,1.-abs(p.x));
        float2 sun = float2(p.x*1.09,(p.y-.073)*3.6);
        float irradiance = silk(length(sun),.51);
        col += bright*irradiance*(.417+.24*pulse);
        col += bright*silk(length(sun)-.684,.19)*.201;
        float scallop = smoothstep(-.49,.03,p.y)*.022*petal*smoothstep(.0,.33,arc);
        float dist = r-1.+scallop;
        float mask = (1.-smoothstep(-e,e,dist))*(1.-smoothstep(hem-e,hem+e,p.y));
        float z = sqrt(max(.0,1.-dot(q,q)));
        float3 normal = float3(q,z);
        float ndl = saturate(dot(normal,normalize(float3(.327,-.78,.391))));
        float iridescence = .5+.5*sin(17.*r+2.*p.x-1.36*t);
        float3 skin = mix(ink,bright,.22+.7*ndl);
        skin = mix(skin,mint,.37*(1.-tint)*iridescence);
        float lip = pow(1.-z,2.15);
        float3 pigment = mix(skin,edge,lip*.92);
        // Meridian ribs converge at the point lit by the moving sun.
        float ribAngle = atan2(q.x,max(.006,z))+.046*sin(q.y*4.5+t*.64);
        float param = (ribAngle/3.141593+.5)*beats;
        float d = abs(fract(param+.5)-.5);
        float rib = silk(d,.045+e*1.2)*smoothstep(-1.,-.532,q.y);
        float shell = .627+.204*lip+.089*iridescence;
        // Refracted light pools just inside the bell. Each rib splits into
        // hairline veins higher up the dome, then gathers at a bead.
        float filigree = abs(d-.184-.123*sin(6.46*p.y+t*.376));
        float glint = silk(filigree,.026+.47*e)*smoothstep(-.769,-.216,q.y);
        float nacre = .5+.5*sin(9.76*q.y+4.2*q.x+1.348*t+.66*cos(6.28318*param));
        float3 shellHue = mix(float3(.249,.537,1.),float3(1.,.296,.569),nacre);
        pigment = mix(pigment,shellHue,.238*iridescence);
        pigment += edge*(.176*glint+.071*nacre);
        col = mix(col,pigment,mask*shell);
        float sheen = silk(r-.952,.057) + .61*silk(r-.79,.022)*ndl;
        float speck = silk(length((q-float2(.296,-.676))*float2(.74,1.76)),.127);
        float3 lace = bright*(.163*silk(d,.257)+.19*rib)+edge*(.236*sheen+.288*speck);
        float crescent = silk(r-.739,.024+e*.31)*silk(q.x-.391,.178)*smoothstep(.264,.55,-q.y);
        float3 specular = mix(mint,pearl,.64);
        col += (lace + specular*(.429*crescent+.211*speck+.148*rib))*mask;
        col += edge*filament(dist,.0068+e*.13,e)*.749*(1.-smoothstep(hem-.05,hem,p.y));
        float rim = silk(p.y-hem,.017+e*.49);
        col += (edge*rim*.432+bright*silk(p.y-hem,.081)*.192)*smoothstep(-e,e,1.-abs(p.x));
        // A suspended blossom opens with the note. The folded sepals
        // surround the amber seed, cupped inside the bell instead of on top.
        float2 stem = float2(p.x,(p.y+.071)*1.347);
        float phase = atan2(stem.y,stem.x+.00001)+.17*sin(.651*t+seed);
        float width = .158+.041*pulse;
        float petalR = length(stem)-width*(.857+.328*cos(phase*5.+seed));
        float throat = silk(petalR,.023+e*.472);
        float3 blush = mix(float3(1.,.274,.435),pearl,.226+pulse*.231);
        float core = silk(length(stem),.213);
        col = mix(col,ink,.274*core*mask);
        col += (blush*throat*.523+flame*core*.19)*mask;
        // One pearl for every onset in a bar, one warm travelling reflection.
        float meridian = (atan2(q.x,-min(-.001,q.y))/3.141593+.5)*beats;
        float tick = abs(floor(cycle.y)-floor(meridian));
        float shimmer = (1.-step(.1,tick))*pulse;
        float2 bead = float2((fract(meridian)-.5)*2.551/ beats,r-.817);
        float spot = length(bead);
        float gate = 1.-smoothstep(-.036,.014,q.y);
        float diameter = .027+e*.39+.036*shimmer;
        float halo = silk(spot,diameter*1.61);
        col = mix(col,ink,halo*.724*gate);
        float2 star = abs(bead);
        float crossRay = silk(star.x,.014+e*.45)*silk(star.y,.128)+silk(star.x,.097)*silk(star.y,.011+e*.54);
        col += pearl*crossRay*shimmer*gate*.573;
        col += (pearl*silk(spot,diameter)*.96+flame*halo*shimmer*.69)*gate;
    }
    // A tiny crown of suspended droplets refracts the moving skylight.
    if (r<.766 && r>.357 && q.y<-.05) {
        float2 grid = q*6.771;
        float2 seedlet = hash22(floor(grid)+seed);
        float2 fragmentPos = (fract(grid)-.237-.526*seedlet)*.148;
        float s = .0061+.011*seedlet.x+.28*e;
        float gleam = .48+.334*cos(8.96*r+t+12.7*seedlet.y);
        float bed = smoothstep(.359,.477,r)*(1.-smoothstep(.609,.764,r));
        col += edge*silk(length(fragmentPos),s)*bed*gleam*seedlet.y;
    }
    float seedLight = length((p-float2(0.,.018))*float2(.88,1.42));
    col += pearl*silk(seedLight,.058)*(.791+.273*pulse);
    col += flame*silk(seedLight,.211)*(.234+.48*pulse);
    float waveR = 1.415-.729*pulse;
    if(pulse>.01) col += edge*filament(length(p)-waveR,e*.52,e)*pulse*.247;
    if(abs(active)>.1) {
        float d = length(p);
        float theta = atan2(p.y,p.x);
        float gap = smoothstep(.0,.225,abs(cos(theta*2.)));
        col += (active<0.?bright:pearl)*filament(d-1.12,.007,e)*gap*.71;
    }
    return col;
}

// A spark rides a bowed current to the nearest neighbour. Opposing currents
// choose opposite sides of the same chord and meet at the flower, never at a grid.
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

fragment float4 glassReefFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                  constant float4 *board [[buffer(1)]]) {
    float2 uv = in.uv;
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    float px = 1./side;
    float t = f.time;
    scorelight::Air air = scorelight::read(f.climate);
    float3 col = reefCliffs(uv,metric,px,t,air,f.light,f.edition.x);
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
        float3 film = mix(float3(.039,.234,.267),float3(.292,.147,.426),smoothstep(-.853,.902,lens));
        col += film*(.191+.265*seam)*glow*(.65+.51*air.music);
    }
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
    for(int i=0;i<n;i++) {
        float4 link=board[3+i*3];
        if(link.w<2.) continue;
        float2 from=board[1+i*3].xy;
        col=reefDuet(col,(uv-from)*metric,(link.xy-from)*metric,link,px,t);
    }
    for(int i=0;i<n;i++) {
        float4 bud=board[1+i*3];
        float4 status=board[2+i*3];
        float2 local=(uv-bud.xy)*metric;
        float4 link=board[3+i*3];
        if(link.w==1.) col = reefCurrent(col,local,(link.xy-bud.xy)*metric,link.z,px);
        // Reject the whole moving bell before computing pulse, hue or
        // tentacle refraction. This bound includes the maximum tilt.
        if(local.y < -1.91*bud.z || local.y > 4.53*bud.z || abs(local.x)>4.49*bud.z) continue;
        float active = i==int(board[0].y) ? (board[0].z>0.?-1.:1.) : 0.;
        float distance = length((bud.xy-f.light.xy)*metric);
        float contact = f.light.z*silk(distance,.068);
        status.z = max(status.z,contact);
        float sprout = active>0. ? contact : 0.;
        bud.z *= 1.-.232*sprout*sprout;
        local.x -= current*max(0.,local.y-.33*bud.z);
        col = reefFlower(col,local,px,t,bud,status,active);
    }
    float2 drift = uv*metric;
    drift.x -= current*.46;
    drift.y += .03*air.brook*sin(t*1.21+uv.x*6.46);
    col = reefPlankton(col,drift,px,t);
    col *= 1.-.27*dot(uv-.5,uv-.5);
    col *= 1.-.71*smoothstep(.716,.916,uv.y);
    col *= .46+.54*smoothstep(.048,.161,uv.y);
    col = col/(1.+max(0.,col-.87)*.92);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
