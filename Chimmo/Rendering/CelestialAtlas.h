// A hinged brass astrolabe above a gilded mineral landscape.
// Use screen-space distance for the fine divisions, body-space distance for the enamel.
static inline float atlasRule(float d, float px) {
    return 1. - smoothstep(.07*px, 1.09*px, abs(d));
}

static inline float atlasMark(float angle, float count, float radius) {
    return abs(fract(angle*count+.5)-.5)*6.2831853*radius/count;
}

static inline float3 atlasMountains(float2 st, float px, float t, float3 sky, float3 gold, float finish, scorelight::Air air) {
    float x = st.x, y = st.y;
    float horizon = .713;
    if (y<.443) return sky;
    float glow = silk(x-.41,.24);
    float tide = max(y-horizon,0.);
    float wave = gradNoise2D(float2(x*38.+t*.24,y*472.-t*.42))-.5;
    float py = horizon-abs(y-horizon) + wave*tide*.58;
    float swell = sin(16.*x-1.19*t)+.32*sin(29.*x-.56*t);
    if(air.sea>0.) py += air.sea*.038*swell*smoothstep(0.,.081,tide);
    float3 ink = float3(.021,.056,.151);
    float3 vermilion = float3(.964,.292,.148);
    float3 pigment = sky + float3(.052,.287,.295)*silk(y-.642,.112);
    pigment += gold*(.62*glow+.18)*silk(py-horizon,.072);
    for (int layer=0;layer<4;++layer) {
        float l = float(layer);
        float u = x + .56*l + t*.00054*(1.+l);
        float side = abs(x-.46);
        float valley = .674 + l*.032 - side*(.265 + l*.04);
        float mountain = .033*sin(u*13.+1.)+.022*cos(u*29.+.47*l);
        float fold = fbm3(float2(u*16.,l*17.+3.));
        float h = valley + mountain + .096*(fold-.5);
        float z = py-h;
        if (z<-.008) continue;
        float face = fbm2(float2(u*91.-py*32.,py*17.+.834));
        float3 blue = mix(float3(.095,.412,.491),ink,.31*l);
        float3 jade = mix(float3(.43,.796,.677),float3(.026,.229,.295),l*.29);
        float surface = saturate(.63+.47*sin(u*22.)+2.4*(face-.53));
        float3 color = mix(blue,jade,surface*exp(-8.*max(0.,z)));
        float veins = abs(fract(face*6.+z*16.)-.5);
        color += gold*.128*exp(-z*26.)*silk(veins,.052);
        color = mix(color,float3(.45,.72,.674),.44*smoothstep(.002,.116,z)*(1.-l*.23));
        float gilt = silk(z,.002)+.34*silk(z,.006);
        color = mix(color,gold,gilt*(.3+.54*surface));
        if(air.brook>0. && layer < 3) {
            // Rivulets follow the stone faces down to the lake and into its reflection.
            float channel = x-(layer==0 ? .618 : layer==1 ? .304 : .839);
            channel += .017*sin(py*18.+l)+.014*(face-.47);
            float run = .55+.45*cos(89.*py-4.24*t+face*3.);
            float water = silk(channel,.011+z*.017)*(.38+.34*run)+.29*silk(channel+.009,.002);
            color += float3(.33,.79,.68)*air.brook*(water+.22*silk(channel,.046))*smoothstep(.0,.018,z);
        }
        color = mix(color,float3(.26,.23,.41)+color*.35,air.storm*.49);
        color = mix(color,float3(.218,.441,.538)+color*.32,air.rain*.36);
        color = mix(color,float3(.101,.296,.694)+color*.36,air.sea*.38);
        pigment = mix(pigment,color,smoothstep(-px,px,z));
    }
    if (tide>0.) {
        pigment = mix(pigment,ink,.43+smoothstep(0.,.13,tide)*.51);
        pigment += gold*glow*(.28+wave*.66)*silk(tide,.082);
        pigment += float3(.53,.92,1.)*smoothstep(.22,.33,wave)*.28;
    }
    if(air.rain>0. && tide>0.) {
        float circles = scorelight::impact(float2(x,tide*2.6),t,px*2.);
        pigment += float3(.439,.811,.91)*air.rain*circles*.58*smoothstep(.0,.009,tide);
    }
    if(air.sea>0. && tide>0.) {
        float foam = scorelight::swell(float2(x,tide*3.7),t,px*2.);
        float lit = silk(tide-.052,.082)*smoothstep(.0,.013,tide)*air.sea;
        pigment += float3(.16,.522,.836)*lit*(.15+.64*foam);
    }
    if(air.fog>0.) {
        float fog = scorelight::mist(float2(x,(y-.667)*2.79),t);
        pigment = mix(pigment,float3(.746,.85,.836),.79*air.fog*fog);
    }
    // A lacquer skiff with a sail of beaten gold on the unbroken ribbon of water.
    float bx = .43 + .084*sin(t*.123) + finish*.061;
    float2 b = float2(x-bx, y-.731-.00085*sin(t*1.46));
    b.y += air.sea*(.0071*sin(t*1.51)+.0022*sin(t*2.17));
    b.x += air.wind*smoothstep(.0,.077,-b.y)*(.009+.007*sin(1.69*t));
    if (abs(b.x)<.087 && abs(b.y)<.089) {
        float hull = abs(b.y+2.54*b.x*b.x)-.0041;
        float sail = max(max(-b.x-.004,b.x-(b.y+.071)*.55),max(-.073-b.y,b.y+.011));
        float mast = max(abs(b.x+.006)-.00098,abs(b.y+.045)-.042);
        float3 cloth = mix(vermilion,gold,smoothstep(-.003,.028,b.x));
        pigment = mix(pigment,cloth,1.-smoothstep(-px,px,sail));
        pigment = mix(pigment,ink,1.-smoothstep(-px,px,min(mast,max(hull,abs(b.x)-.042))));
        pigment += gold*.79*silk(hull+.005,.001)*step(abs(b.x),.042);
        float lantern = length(b-float2(-.022,-.011));
        pigment += gold*(silk(lantern,.003)+.35*silk(lantern,.012));
    }
    return mix(sky,pigment,smoothstep(.445,.527,y));
}

fragment float4 atlasFragment(MeadowVertexOut in [[stage_in]],
                              constant LoomFrame &f [[buffer(0)]],
                              constant float4 *settings [[buffer(1)]]) {
    float aspect = f.resolution.x/f.resolution.y;
    float2 uv = in.uv;
    float radius = min(.436*aspect,.26);
    float2 p = (uv-float2(.5,.424))*float2(aspect,1.)/radius;
    float px = 1./(radius*f.resolution.y);
    float r = length(p);
    float t = f.time;
    scorelight::Air air = scorelight::read(f.climate);
    float angle = atan2(p.y,p.x)/6.283185307 + .25;
    float sheet = settings[0].x;
    float finale = settings[0].w;
    float solved = settings[0].y*smoothstep(.0,1.48,finale);
    float progress = settings[0].z;
    float3 leaf = float3(1.,.752,.355);
    float3 paper = float3(1.,.945,.726);
    float3 night = float3(.014,.033,.106);
    float3 teal = float3(.066,.637,.692);
    float3 sky = mix(night,float3(.068,.201,.358),silk(uv.y-.51,.36));
    // Mineral wash. Two speeds and a variable brush width keep the current coherent.
    float2 q = p*float2(.58,.87) + float2(.21*sheet,-.02*t);
    float vapor = fbm3(q+float2(.12*t*.13,5.7));
    float2 warp = float2(.5-vapor, .5-fbm2(q*1.75+3.04));
    float plume = fbm4(q*1.85+warp*2.24);
    float lat = p.y+.81*p.x-.42+.92*(vapor-.5);
    float band = silk(lat,.65)+.54*silk(lat-.26,.156);
    float edge = silk(plume-.54,.086)*band;
    sky += mix(float3(.103,.074,.244),teal,plume)*band*(.21+1.09*plume);
    sky += float3(.12,.503,.385)*edge*plume;
    sky += float3(.175,.103,.315)*silk(p.x-.75*p.y+.42,.9)*vapor;
    for (int i=0;i<3;++i) {
        float scale = i==0 ? 5. : i==1 ? 13. : 34.;
        float2 g = p*scale + float(i)*21.03;
        float2 id = floor(g);
        float2 seed = hash22(id);
        float mag = hash12(id+37.34);
        float2 d = (fract(g)-.17-seed*.66)/scale;
        float light = silk(length(d),px*(.31+.74*mag));
        if (i==0 && mag>.61) {
            light += silk(length(d),.023)*.16 + silk(d.x,px*.56)*silk(d.y,.032)*.36 +
                     silk(d.y,px*.56)*silk(d.x,.021)*.32;
        }
        float phase = .69 + .31*sin(t*(.6+seed.y)+mag*14.);
        sky += mix(paper,float3(.716,.906,1.),mag)*mag*phase*light*(i==2?.066+edge*.46:.98);
    }
    float2 metric = f.resolution/min(f.resolution.x,f.resolution.y);
    float pixel = 1./min(f.resolution.x,f.resolution.y);
    float2 carrier = (uv-float2(.5,.175))*metric;
    if (f.climate.y>0.) {
        float outside = smoothstep(.761,1.12,r);
        float tint = .23+.77*outside;
        if (air.rain>0.) {
            float gray = dot(sky,float3(.23,.54,.23));
            sky = mix(sky,float3(.45,.849,1.11)*gray+float3(.039,.087,.116),air.rain*.719);
            sky += float3(.49,.84,.98)*scorelight::rain(carrier,t,pixel)*tint*air.rain*.49;
        } else if (air.brook>0.) {
            float2 u = float2(.947*carrier.x+.32*carrier.y,.947*carrier.y-.32*carrier.x);
            float current = scorelight::braid(u,t,pixel);
            sky += float3(.123,.791,.582)*air.brook*(.86*tint*current+.22*silk(u.y,.173));
        } else if (air.wind>0.) {
            float silkA = scorelight::gust(carrier,t,pixel,.603);
            float silkB = scorelight::gust(carrier-float2(0.,.131),t,pixel,1.529);
            sky += float3(.87,.869,.565)*air.wind*tint*(.51*silkA+.27*silkB+.18*silk(carrier.y,.176));
        } else if (air.storm>0.) {
            float2 cloud = scorelight::bank(carrier,t);
            float3 indigo = sky*float3(.88,.39,.85)+float3(.08,.029,.078);
            sky = mix(sky,indigo,air.storm*(.65+.31*cloud.x));
            sky += air.storm*tint*(float3(.206,.09,.237)*cloud.x+float3(.738,.346,.135)*cloud.y);
        } else if (air.sea>0.) {
            float crest = scorelight::swell(carrier,t,pixel);
            sky = mix(sky,sky*float3(.69,.805,1.11)+float3(.023,.03,.141),air.sea*.85);
            sky += float3(.164,.554,.813)*crest*outside*air.sea*.42*silk(carrier.y,.218);
        } else {
            float haze = scorelight::mist(carrier,t)+.68*scorelight::mist(carrier-.48,-t*.61);
            sky = mix(sky,float3(.744,.811,.893),air.fog*.74*haze*tint);
        }
    }
    sky *= smoothstep(0.,.16,uv.y)*.76+.24;
    // On the resolving chord a fan of falling stars crosses the sky. The trails
    // are indexed by their lanes so even the widest camera shades one per pixel.
    if (settings[0].y>.5) {
        float2 v = float2(-.8,.6);
        float2 flow = float2(dot(p,v),dot(p,v.yx*float2(1.,-1.)));
        float lane = floor(flow.y*4.5);
        float2 seed = hash22(float2(lane,sheet+13.));
        float dt = (finale-.47*seed.y)*(1.04+seed.x*.62);
        float d = (fract(flow.y*4.5)-.23-seed.x*.52)/4.5;
        float along = flow.x+2.94-dt*3.41;
        float head = length(float2(d,along));
        float trail = silk(d,px*.84)*silk(along,.86)*smoothstep(.0,-px,along);
        float light = .62*silk(head,.034)+.62*silk(head,.01)+.9*trail;
        float gleam = smoothstep(.0,.54,dt)*smoothstep(2.05,1.12,dt);
        sky += mix(paper,leaf,seed.y)*gleam*(light+.17*silk(d,.019)*silk(along,.31));
        float dawn = silk(uv.y-.61,.19)*solved;
        sky += float3(.63,.175,.047)*dawn;
    }
    sky = atlasMountains(uv,1./f.resolution.y,t,sky,leaf,solved,air);
    // Silver latitude arcs and suspension chains behind the dial.
    float meridian = length(p-float2(.0,-1.58));
    float3 brass = mix(float3(.63,.362,.159),paper,saturate(.58+.29*cos(angle*18.+.42)+.21*sin(3.*angle+t*.25)));
    sky += brass*.31*(atlasRule(meridian-1.86,px)+atlasRule(meridian-1.92,px));
    if (uv.y<.61 && r>1.036) {
        float u = abs(p.x);
        for (int i=0;i<3;++i) {
            float anchor = .741+float(i)*.17;
            float fall = -.91 + .292*float(i)+.142*sign(p.x);
            float x = u - anchor;
            float y = p.y-fall;
            x += air.wind*sin(t*.82+4.13*anchor)*.088*smoothstep(-1.3,.0,y)*sign(p.x);
            float pearl = length(float2(x,y));
            float diamond = abs(x)+.55*abs(y);
            float fade = smoothstep(-1.05,-.14,y);
            sky += brass*.61*atlasRule(x,px)*step(y,0.)*fade;
            sky += brass*.88*(atlasRule(diamond-.038,px)+silk(pearl,.014));
            sky += leaf*.168*silk(pearl,.061);
        }
    }
    if (r<1.074) {
        float inside = smoothstep(1.035,1.014,r);
        float3 disk = sky*.46 + mix(night,float3(.016,.122,.158),smoothstep(.74,.98,r));
        disk += teal*.043*silk(r-.51,.23);
        float limb = atlasRule(r-.974,px)+.62*atlasRule(r-.921,px)+.46*atlasRule(r-.892,px);
        float major = atlasMark(angle, 24., r);
        float minor = atlasMark(angle, 144., r);
        float scale = atlasRule(major,px)*filament(r-.95,.021,px) +
                      .62*atlasRule(minor,px)*filament(r-.961,.007,px);
        float bead = length(float2(major,r-.899));
        float compass = atlasMark(angle,4.,r) + .58*abs(r-.948);
        float hoop = silk(r-1.,.016);
        float groove = atlasRule(r-1.024,px)+atlasRule(r-.986,px);
        disk += brass*(limb*.84 + scale*.74 + .8*silk(bead,.009) + .48*hoop + .72*groove);
        disk = mix(disk,brass,.92*smoothstep(.048,.039,compass));
        disk += paper*.43*atlasRule(compass-.046,px);
        if (air.music>0.) {
            float reflection = cos(6.2831853*(angle-air.pitch));
            disk += paper*air.music*silk(r-.96,.037)*smoothstep(.61,.99,reflection);
        }
        float winding = fract(angle+1.);
        disk += mix(leaf,paper,.45)*silk(r-.998,.011)*smoothstep(winding-.005,winding+.005,progress);
        disk += leaf*.21*silk(r-.96,.068)*solved;
        sky = mix(sky,disk,inside);
        sky += brass*.55*atlasRule(r-1.051,px);
    }
    if (settings[0].y>.5) {
        float burst = smoothstep(0.,.24,finale)*smoothstep(2.12,.72,finale);
        float ray = atlasMark(angle+.002*sin(4.*t),96.,r);
        float wave = 1.+.72*finale;
        float halo = silk(r-wave,.015)+.34*silk(r-wave,.13);
        float beams = silk(ray,px)*silk(r-1.09,.24)*smoothstep(.97,1.055,r);
        sky += leaf*burst*(.49*halo+.64*beams);
    }
    // A lunar bead measures the player's progress around the circumference.
    float phi = 6.2831853*(progress-.25);
    float2 b = p-1.006*float2(cos(phi),sin(phi));
    float d = length(b);
    sky += leaf*.36*silk(d,.103);
    sky = mix(sky,night,smoothstep(.087,.077,d));
    sky += paper*.88*atlasRule(d-.078,px);
    float phase = smoothstep(-.004,.004,length(b-float2(.021+.108*progress,-.009))-.056);
    sky += leaf*phase*smoothstep(.059,.052,d);
    float2 touch = (uv-f.light.xy)*float2(aspect,1.)/radius;
    sky += leaf*.118*f.light.z*silk(length(touch),.31);
    sky = mix(sky,night,smoothstep(.733,.922,uv.y)*.95);
    sky /= 1.+.86*max(sky-.91,0.);
    return float4(saturate(sky+triangularIGN(in.position.xy)),1.);
}

// Span quads use x along the thread. For a node the origin is the centre of the jewel.
fragment float4 atlasInkFragment(LoomInk in [[stage_in]]) {
    float2 p = in.point;
    float px = in.pixel;
    float act = in.state.z;
    float3 salt = float3(.84,.99,1.);
    float3 gold = float3(1.,.76,.338);
    float3 amber = float3(.927,.405,.124);
    float3 navy = float3(.022,.068,.153);
    if (in.state.x<.5) {
        float u = p.x/max(in.span,px);
        float d = abs(p.y);
        float lit = smoothstep(u-.012,u+.012,in.state.y);
        float line = filament(d,.00096+px*.42,px);
        float glow = silk(d,.006);
        float glint = silk(u-in.state.y,.04)*step(.005,in.state.y);
        float glimmer = .5+.5*cos(u*in.span*415.);
        float3 color = mix(salt*(.79+.15*glimmer),mix(amber,gold,line),lit);
        float a = line*(.79+lit*.2)+glow*(.12+lit*.38)+glint*glow;
        return float4(mix(color,salt,glint),saturate(a));
    }
    float r = length(p);
    float visited = in.state.y;
    float locator = in.state.w;
    float size = .0175+.003*visited+.004*act;
    float2 b = p/size;
    float a = atan2(b.y,b.x);
    float3 jewel = mix(float3(.036,.315,.566),float3(.971,.405,.086),visited);
    float facet = .5+.5*cos(floor((a+3.14159265)*1.91)*.5236+1.13);
    float3 glow = mix(float3(.102,.822,.944),gold,max(visited,locator*.72));
    float3 col = mix(jewel,salt,saturate(.08+facet*.17+.18*(1.-b.y)));
    float cover = smoothstep(size+px,size-px,r);
    float rim = atlasRule(r-size*1.30,px);
    float3 glass = mix(navy,col,cover);
    glass += salt*.78*silk(length(b+float2(.32,.35)),.25);
    glass += mix(salt,gold,visited)*rim;
    float ray = silk(p.x,px*.78)*silk(p.y,.053)+silk(p.y,px*.78)*silk(p.x,.039);
    float diamond = abs(p.x)+abs(p.y);
    float filigree = atlasRule(diamond-.041,px);
    float beacon = filament(r-.055-.014*act,px*.88,px);
    float highlight = locator*(.92*filigree+.85*beacon);
    float3 rgb = mix(glow,glass,smoothstep(size*1.48,size*1.25,r));
    float alpha = smoothstep(size*1.49,size*1.21,r) + highlight + (.51+.41*act)*silk(r,.038);
    rgb = mix(rgb,gold,highlight);
    rgb += salt*ray*.42*smoothstep(.77,1.48,r/size);
    return float4(rgb,saturate(alpha+.54*ray));
}
