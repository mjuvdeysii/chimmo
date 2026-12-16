// MARK: - Wind score. A separate, full-height stage for the concert and film.
//
// Use fractions of the image height for physical lengths throughout this pass.
// Composing in that space lets the camera see farther along the lake when the
// phone turns, while the twins and the windmill retain their proportions.

struct ConcertView {
    float2 uv;
    float2 sun;
    float aspect;
    float px;
    float t;
    float wide;
    float night;
    float amber;
    float wet;
    float late;
    float gleam;
    float gust;
    float unit;
    float seat;
    float center;
    float wooded;
    float tower;
};

static inline ConcertView concertCamera(float2 uv, constant MeadowUniforms &u) {
    ConcertView c;
    c.uv = uv;
    c.px = 1. / max(1., u.resolution.y);
    c.aspect = u.resolution.x * c.px;
    c.wide = smoothstep(.56, 1.63, c.aspect);
    c.t = u.time;
    c.night = saturate(u.isNight);
    c.amber = saturate(u.isOledAmber);
    c.wet = saturate(u.weatherA.x + u.weatherA.w);
    c.late = smoothstep(.53, .97, u.ebbProgress) * (1. - c.night);
    c.gleam = u.weatherA.w * (.09 + .59 * pow(saturate(sin(c.t * .48)), 12.) * u.isPlaying);
    c.gust = uv.y<.38 ? 0. : windDepression(uv.x, c.t, .28+.72*u.isPlaying, u.weatherA.z, u.weatherA.w);
    c.sun = float2(.221 + .557 * u.ebbProgress, .406 - .032 * sin(3.14159 * u.ebbProgress));
    c.unit = min(.274 * c.aspect, .181);
    c.seat = .622 + .024 * smoothstep(.50, .84, c.aspect);
    c.center = mix(.561, .518, c.wide);
    float forest = saturate(dot(u.weatherA,float4(1.))+u.weatherB.y);
    // Keep a navigable inlet between the forested shoulders in every season.
    c.wooded = forest*smoothstep(.177,.368,abs(uv.x-.492));
    c.tower = mix(.134,.242,c.wide);
    return c;
}

// Pigment blooms. Four independent corners are hashed in parallel. The coarse
// wash and the fine granulation follow the same flow, with no screen-space grain.
static inline float concertWash(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    f = f*f*(3.-2.*f);
    float4 grid = i.x + i.y*157. + float4(0.,1.,157.,158.);
    float4 h = fract(grid*.1031);
    h *= h+33.33;
    h = fract((h+h)*h);
    float2 row = mix(h.xz, h.yw, f.x);
    return mix(row.x,row.y,f.y);
}

static inline float3 concertGlow(ConcertView c) {
    float3 day = mix(float3(1.18,.502,.144),float3(1.16,.23,.087),c.late);
    return mix(day,float3(.243,.754,1.),c.night);
}

static inline float3 concertClouds(float3 sky, ConcertView c, constant MeadowUniforms &u) {
    float y = c.uv.y;
    if (y<.089) return sky;
    float x = (c.uv.x-.5)*c.aspect;
    float2 p = float2(x,y);
    float drift = c.t*(.003+.004*u.weatherA.z+.004*u.weatherA.w);
    float2 q = p-float2(drift,0.);
    float across = smoothstep(.26,.48,abs(c.uv.x-.5));
    float high = concertWash(q*float2(3.1,23.) + float2(y*5.,x*6.));
    float filaments = concertWash(q*float2(5.2,57.) + float2(0.,x*15.+high*1.36));
    float cloudStreak = smoothstep(.52,.95,high*.72+filaments*.28);
    float3 veil = mix(float3(.86,.74,.78),float3(.163,.307,.52),c.night);
    float window = smoothstep(.089,.28,y)*(1.-smoothstep(.307,.451,y));
    sky += veil*cloudStreak*window*(.058+.126*across);
    if (y < .168) return sky;
    float2 air = float2(concertWash(q*5.71+1.8),concertWash(q*8.11+7.1))-.5;
    float2 pin = float2(.5*c.aspect - abs(x+.013*air.x),y);
    pin.x += .024*air.x+.021*sin(c.t*.085+.8);
    pin.y += .013*air.y + .041*(1.-smoothstep(-.045,.045,x));
    float bank = cloudLobe(pin,float2(-.024,.347),float2(.081,.138));
    bank = max(bank,cloudLobe(pin,float2(.051,.357),float2(.050,.066)));
    bank = max(bank,cloudLobe(pin,float2(.011,.309),float2(.044,.051)));
    bank = max(bank,cloudLobe(pin,float2(.092,.406),float2(.081,.061)));
    bank = max(bank,cloudLobe(pin,float2(.205,.448),float2(.245,.056)));
    bank = max(bank,cloudLobe(pin,float2(.313,.424),float2(.080,.044)));
    float rain = .161*c.wet;
    float behind = y-.431 + .059*air.x + .049*air.y;
    bank = max(bank,behind*.60 + rain*(.56+.62*air.y));
    if (bank<-.032) return sky;
    float2 wool = (q + air*.021)*float2x2(.912,.407,-.407,.912);
    float a = concertWash(wool*24.+air*.74);
    float b = concertWash(q*62.+a*.86+air*.83);
    float e = concertWash(wool*148.+b*.84+air*1.7);
    float d = bank + .034*(a-.5)+.0134*(b-.5)+.006*(e-.5);
    float mask = smoothstep(-.0018,.0018,d);
    float side = (c.uv.x-c.sun.x)*c.aspect;
    float light = exp(-abs(side)*6.1);
    float relief = .79 - 9.*d + .19*(b-.5) + .13*(e-.5) + .39*(a-.5);
    float crown = smoothstep(.18,.82,relief);
    float feather = smoothstep(.78,.93,crown);
    float3 shade = mix(float3(.076,.226,.421),float3(.217,.096,.231),c.late);
    shade = mix(shade,float3(.016,.050,.121),c.night);
    float3 blush = mix(float3(.726,.596,.569),float3(.894,.257,.168),c.late);
    blush = mix(blush,float3(.06,.184,.289),c.night);
    float3 rim = mix(float3(1.34,1.096,.736),float3(1.34,.623,.232),c.late);
    rim = mix(rim,float3(.225,.588,.674),c.night);
    float3 bankCol = mix(shade,blush,saturate(crown*.84+.42*light));
    bankCol = mix(bankCol,rim,feather*(.47+light*.38));
    bankCol += rim*(.41+.24*e)*exp(-abs(d)*437.);
    float3 storm = mix(float3(.026,.057,.119),float3(.212,.327,.388),crown);
    storm *= 1.-.52*c.night;
    storm += float3(.92,.441,.221)*c.gleam*(1.-crown)*(.5+.5*air.x);
    bankCol = mix(bankCol,storm,c.wet*.88);
    float sunGap = length((c.uv-c.sun)*float2(c.aspect,1.));
    float opacity = mask*(.936-.61*light + .15*c.wet)*smoothstep(.012,.093,sunGap);
    float overcast = smoothstep(.171,.264,y);
    return mix(sky,bankCol,saturate(opacity)*overcast);
}

// A humpback in the cirrus. Positions are in half lengths, with the
// flukes and the two long pectorals following the spine out of phase.
static inline float3 concertCloudWhale(float3 sky, ConcertView c, float song) {
    float wide = smoothstep(.67,1.36,c.aspect);
    float size = min(.241*c.aspect,.134+.026*wide);
    float x = .53+.073*cos(c.t*.053+.78)+.147*wide;
    float y = .173+.005*wide+.008*sin(c.t*.19);
    float2 p = (c.uv-float2(x,y))*float2(c.aspect,1.)/size;
    if (p.x< -1.24 || p.x>1.46 || abs(p.y)>.848) return sky;
    float beat = .741*c.t;
    float tide = .086*sin(beat-1.12);
    float stroke = smoothstep(-.37,.971,p.x);
    float lift = .115*p.x+.056*sin(.37*c.t)*p.x;
    p.y -= lift;
    p.y += stroke*(.231+tide+.054*sin(beat-2.*p.x));
    if (p.y>.708 || (p.y<-.562 && (p.x>-.136 || p.x<-.721))) return sky;
    float2 surface = p*float2(3.86,8.2);
    float cloud = concertWash(surface-float2(c.t*.109,0.));
    float rime = concertWash(surface*2.59+cloud*1.89);
    float fleck = concertWash(surface*6.87+rime*1.24);
    float vapor = .47*cloud+.33*rime+.2*fleck;
    float aa = c.px/size;
    float silk = .061*(vapor-.5)*(.208+.792*smoothstep(-1.,-.781,p.x));
    float bulge = (p.x+.47)/.53;
    float head = sqrt(saturate(1.-meadowSquare(min(0.,bulge))));
    float width = head*(.232-.204*smoothstep(-.409,.937,p.x));
    float underside = .017-.058*stroke+.028*sin(4.2*p.x+.74)*head;
    float v = p.y-underside;
    float body = max(abs(v)-width,p.x-.948);
    if (bulge<0.) body = .232*(length(float2(bulge,v/.232))-1.);
    float dorsal = max(abs(p.x-.332-.823*(-v-.1))-.082-.58*(v+.09),abs(v+.094)-.067);
    // Two curved, uneven flukes unfold around the notch of the tail.
    float2 f = p-float2(.892,-.041);
    f.y += .15*f.x*sin(beat-.93);
    float r = abs(f.y)*(.952+.076*sin(beat)+.24*sign(f.y));
    float arch = f.x-.114*r-3.75*r*r+.012*sin(r*14.);
    float fluke = max(abs(arch)-.044-.057*sin(12.9*r)+.145*r,r-.248);
    float contour = smin(smin(body,dorsal,.063),fluke,.056)+silk;
    float swing = .69+.187*cos(beat*.617);
    float2 fin = p-float2(-.402,.114);
    float reach = fin.y+swing*fin.x;
    float edge = fin.y-swing*fin.x-.171*reach+.139*reach*reach;
    float paddle = max(abs(edge)-.082+.108*reach,max(-reach,reach-.739))+.57*silk;
    float farFin = max(abs(fin.x-.016-.068*fin.y-.791*fin.y*fin.y)-.082+.226*fin.y,abs(fin.y-.142)-.204);
    float d = min(contour,min(paddle,farFin));
    // Brief silver exhalation. The plume thins as it detaches from the back.
    float density = smoothstep(0.,.78,song)*(1.-.141*wide);
    float breath = fract(.049*c.t+.702);
    if (breath<.282 && p.x<-.136 && p.x>-.721 && p.y<-.226) {
        float age = breath*3.546;
        float h = -.24-p.y;
        float drift = p.x+.535-h*(.113+.437*age);
        float plume = .011+.213*h+.011*age;
        float jets = exp(-meadowSquare((abs(drift)-.133*h)/plume));
        float envelope = smoothstep(-.014,.064,h)*(1.-smoothstep(.22,.42,h));
        float mist = concertWash(float2(drift*47.,h*16.-age*6.3));
        float wash = smoothstep(.012,.153,age)*(1.-smoothstep(.28,.942,age));
        wash *= 1.-smoothstep(.013,.16,h-.408*age);
        wash *= smoothstep(-.112,.013,h-.17*smoothstep(.58,.913,age));
        sky += float3(.457,.753,.921)*density*jets*envelope*wash*(.029+.424*mist);
    }
    if (d>.164) return sky;
    float haze = smoothstep(-.084,.114,-d);
    float rim = exp(-abs(contour-.003)*57.);
    float back = saturate(.45+1.96*v+.58*(vapor-.5));
    float3 pearl = mix(float3(1.05,1.32,1.41),float3(.202,.726,1.17),c.night);
    float3 light = mix(float3(1.38,.992-.27*c.late,.641-.263*c.late),float3(.378,.716,1.38),c.night);
    float3 sea = mix(float3(.016,.118,.253),float3(.004,.092,.241),c.night);
    float3 paint = mix(sea,pearl,.024+.31*back*back+.104*vapor);
    float current = concertWash(float2(p.x*4.5-c.t*.21,(v-.547*width)*79.+1.514*cloud));
    paint += pearl*(.091+.137*current)*smoothstep(.41,.882,vapor);
    float jaw = v-.656*width+.041;
    float vents = smoothstep(-.994,-.89,p.x)*(1.-smoothstep(-.431,-.082,p.x));
    float grooves = .5+.5*cos(174.*jaw+1.86*cloud);
    paint += light*(.138+.32*grooves)*smoothstep(-.082,.0,jaw)*vents;
    paint += pearl*.167*smoothstep(.45,.83,rime)*smoothstep(.59,.92,fleck);
    float veil = 1.-smoothstep(-aa-.006,aa+.006,contour);
    float nearWing = 1.-smoothstep(-aa-.004,aa+.004,paddle);
    float distant = 1.-smoothstep(-aa-.003,aa+.003,farFin);
    float3 col = mix(sky,sea+.167*pearl,.53*distant);
    col = mix(col,paint,veil*(.497+.297*cloud));
    col += mix(pearl,light,back)*rim*(.093+.614*vapor);
    col = mix(col,sea*.86+pearl*(.026+.21*vapor),nearWing*.843*smoothstep(.0,.236,reach));
    col += pearl*.32*exp(-abs(paddle)*69.)*smoothstep(.0,.312,reach);
    col += pearl*haze*(.027+.071*rime);
    return mix(sky,col,density);
}

static inline float3 concertSky(ConcertView c, constant MeadowUniforms &u) {
    float2 uv = c.uv;
    float x = (uv.x-.5)*c.aspect;
    float y = uv.y;
    float h = y+.021*sin(4.8*uv.x+1.);
    float3 top = mix(float3(.005,.038,.138),float3(.032,.027,.111),c.late);
    float3 mid = mix(float3(.023,.364,.654),float3(.284,.189,.389),c.late);
    float3 bottom = mix(float3(1.06,.809,.553),float3(1.08,.341,.213),c.late);
    top = mix(top,float3(.0012,.0032,.022),c.night);
    mid = mix(mid,float3(.014,.061,.174),c.night);
    bottom = mix(bottom,float3(.19,.394,.474),c.night);
    float3 sky = mix(top,mid,smoothstep(.053,.323,h));
    sky = mix(sky,bottom,smoothstep(.282,.48,h));
    float3 storm = mix(float3(.018,.044,.098),float3(.314,.433,.511),smoothstep(.12,.50,h));
    storm = mix(storm,storm*float3(.83,.65,.94),u.weatherA.w);
    sky = mix(sky,storm*(1.-.74*c.night),c.wet*.867);
    float2 delta = (uv-c.sun)*float2(c.aspect,1.);
    float d = length(delta);
    float r = min(.09*c.aspect,.056);
    float halo = exp(-d*8.);
    float3 glow = concertGlow(c);
    float3 light = mix(float3(1.51,1.27,.716),float3(1.04,1.18,1.21),c.night);
    float transmission = (1.-.60*c.wet)*(1.-.24*u.weatherB.y);
    float cone = smoothstep(.135,.421,y);
    sky = mix(sky,glow,halo*(.82-.58*c.night)*transmission*cone);
    sky += glow*halo*(.88-.58*c.night)*transmission*cone;

    if (c.night>.02 && c.amber<.98) {
        // Layered curtains of boreal light, opening above the mountain pass.
        float phase = x*5.6 + 1.2*sin(x*4.62+c.t*.086) + .47*sin(x*8.75-c.t*.146);
        float ribbon = y-.195-.037*sin(phase)-.088*x;
        float breadth = .088+.032*sin(phase+1.5);
        float silk = exp(-meadowSquare((ribbon+.5*breadth)/breadth));
        float2 brush = float2(x+.274*y+c.t*.009, y*.122);
        float fringe = concertWash(brush*18.6)+.47*concertWash(brush*79.2);
        float border = exp(-abs(ribbon+.006)*128.);
        float intensity = silk*(.399+.527*fringe)*(1.-smoothstep(-.035,.024,ribbon));
        intensity += border*.346*fringe;
        float3 jade = mix(float3(.01,.703,.456),float3(.431,.127,.713),saturate(phase*.23+.48));
        sky += intensity*jade*(.075+.216*smoothstep(.048,.26,y))*c.night*transmission*(1.-c.amber);
    }
    if (u.weatherB.y>.001 && y>.012 && y<.37) sky = concertCloudWhale(sky,c,u.weatherB.y);
    sky = concertClouds(sky,c,u);
    // The moon and its daylight counterpart share the same edge and aureole.
    float edge = 1.-smoothstep(r-c.px*.72,r+c.px*.72,d);
    float crescent = smoothstep(r-.81*c.px,r+.81*c.px,length(delta+r*float2(-.472,.28)));
    float moon = mix(1.,crescent,u.isCrescentMoon);
    float3 disc = mix(light,glow,saturate(.41+.47*delta.y/r)*.47*(1.-c.night));
    sky += glow*exp(-abs(d-r)*43.)*transmission*(.391-.259*c.night);
    sky = mix(sky,disc,edge*transmission*moon);
    float rim = d-r*(1.76+u.audioEnergy*.085);
    sky += light*exp(-abs(rim)*1250.)*.105*transmission;
    if (c.night>.02 && y<.41 && d>r+.004) {
        float2 tile = float2(x,y)*34.;
        float2 seed = hash22(floor(tile));
        if (seed.x>.52) {
            float2 f = fract(tile)-.19-.62*hash22(floor(tile)+1.17);
            float blink = .59+.31*sin(c.t*1.68+14.7*seed.x);
            float core = exp(-dot(f,f)*mix(1287.,253.,seed.y));
            float rays = exp(-min(abs(f.x),abs(f.y))*57.-length(f)*8.)*smoothstep(.71,.98,seed.y);
            float star = (core+.56*rays)*blink*transmission*(.019+.623*c.night);
            sky += light*star*(1.-smoothstep(.27,.41,y));
        }
    }
    return sky;
}

// A few swift silhouettes drift through the gap between the silver ridge
// and the kites. On clear nights a brief meteor crosses the high sky.
static inline float3 concertFlight(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    float2 uv = c.uv;
    float clear = (1.-c.wet)*(1.-.85*u.weatherB.y);
    if (clear<.001) return rgb;
    if (c.night>.5) {
        float sweep = fract(c.t/29.+.68);
        if (sweep<.067 && uv.y<.317) {
            float travel = sweep*14.93;
            float2 trace = float2(.85-.80*travel,.069+.22*travel);
            float2 offset = (uv-trace)*float2(c.aspect,1.);
            float2 axis = normalize(float2(.80*c.aspect,-.22));
            float tail = dot(offset,axis);
            float d = dot(offset,float2(-axis.y,axis.x));
            float line = exp(-abs(d)*1422.-max(0.,tail)*23.)*smoothstep(-.002,.002,tail);
            float head = exp(-dot(offset,offset)*47821.);
            float fade = smoothstep(.0,.16,travel)*(1.-smoothstep(.59,.99,travel));
            rgb += float3(.561,.809,1.02)*fade*(head*.86+line*.58)*clear*u.isPlaying;
        }
        return rgb;
    }
    if (uv.y<.341 || uv.y>.439) return rgb;
    float center = fract(.263+c.t*(.013+.01*u.weatherA.z))*1.36-.176;
    float scale = min(c.aspect*1.68,1.);
    for (int i=0;i<3;++i) {
        float index = float(i);
        float2 shift = float2(index*.019, i==1 ? -.014 : i==2 ? .008 : 0.)*scale;
        float2 bird = (uv-float2(center,.396))*float2(c.aspect,1.) - shift;
        bird.y += .013*sin(c.t*.27+index*.31);
        float span = (.012-.002*index)*scale;
        if (abs(bird.x)>span+c.px || abs(bird.y)>span) continue;
        float x = abs(bird.x)/span;
        float tilt = .173*sin(.81*c.t+index*2.);
        float wave = .235+.246*sin(c.t*3.94+index*1.92);
        float wing = -.21*sin(x*3.14159) - wave*x + .136*x*x;
        float ink = abs(bird.y/span + tilt*bird.x/span-wing);
        float shape = (1.-smoothstep(.72,1.04,x))*(1.-smoothstep(.012,.051+c.px/span,ink));
        rgb = mix(rgb,float3(.006,.034,.061),shape*.84*clear);
    }
    return rgb;
}

// The ridge narrows as the camera looks along the valley. The folds in the rock
// run down from the snow cornice and dissolve into haze at water level.
static inline float3 concertAlps(float3 back, ConcertView c, float skyline, float relief, float summit) {
    float2 uv = c.uv;
    float h = (uv.y-skyline) / relief;
    float aa = c.px*.74 / relief;
    float fold = uv.x + .371*h;
    float crags = ridgeLine(fold*42.) + .51*ridgeLine(fold*87.+2.);
    float gullies = concertWash(float2(fold*133.,h*67.));
    float3 peak = mix(float3(.016,.116,.223),float3(.113,.071,.204),c.late);
    float3 snow = mix(float3(.721,.862,.971),float3(.913,.487,.503),c.late);
    float3 valley = mix(float3(.442,.609,.672),float3(.936,.445,.266),c.late);
    peak = mix(peak,float3(.009,.031,.106),c.night);
    snow = mix(snow,float3(.19,.454,.646),c.night);
    valley = mix(valley,float3(.038,.169,.245),c.night);
    float slope = (alpineMassif(uv.x+.002)-alpineMassif(uv.x-.002))*217.;
    float facing = smoothstep(-.109,.18,(-slope*.46+crags+gullies*.39-.18)*(.56-c.sun.x)*4.7);
    float3 rock = peak*(.98+.42*gullies+.22*crags);
    rock = mix(rock,snow,.31*facing);
    float ice = (summit+.046 - uv.y) / relief + .048*crags + .032*(gullies-.5)-.34*h;
    float3 iceColor = mix(snow*.66,snow + concertGlow(c)*.329,facing);
    float3 mountain = mix(rock,iceColor,smoothstep(-aa,aa,ice)*.839);
    float haze = smoothstep(summit,.537,uv.y + .009*(gullies-.5));
    mountain = mix(mountain,valley,haze*.63+.08);
    mountain += concertGlow(c)*exp(-max(0.,h)*366.)*(.18+.26*facing);
    float3 color = mix(back,mountain,smoothstep(-aa,aa,h));
    float front = .486+.021*sin(uv.x*8.4-.28)+.009*sin(uv.x*15.4)
                + .008*ridgeLine(uv.x*32.)-foothillTreeCanopy(uv.x)*.55;
    float foothill = smoothstep(front-c.px,front+c.px,uv.y);
    float3 pine = mix(peak*float3(.44,.85,.692), valley, .064+.269*smoothstep(.0,.049,uv.y-front));
    return mix(color,pine,foothill);
}

static inline float3 concertBay(ConcertView c, constant MeadowUniforms &u) {
    float distance = max(0.,c.uv.y-.494);
    float x = (c.uv.x-.5)*c.aspect;
    float ground = smoothstep(.0,.075,distance);
    float perspective = 1./(distance+.025);
    float2 track = float2(x*1.46*perspective,-1.797*perspective);
    float drift = (.16+.84*u.weatherB.x)*c.t;
    float wave = concertWash(track+float2(.32,.61)*drift);
    float facets = concertWash(track*float2(2.8,1.29)-float2(.65,1.52)*drift);
    float shaft = (c.uv.x-c.sun.x)*c.aspect + (wave-.5)*.126;
    float gold = exp(-meadowSquare(shaft/(.034+.83*distance)));
    float3 pearl = mix(float3(.574,.716,.752),float3(.907,.409,.261),c.late);
    float3 deep = mix(float3(.016,.237,.323),float3(.163,.131,.257),c.late);
    pearl = mix(pearl,float3(.046,.152,.256),c.night);
    deep = mix(deep,float3(.007,.046,.108),c.night);
    float3 lake = mix(pearl,deep,saturate(.49 + ground*.58+.45*(wave-.5)));
    float broken = smoothstep(.46,.746,wave*.66+facets*.34);
    lake += mix(pearl,concertGlow(c),.22)*broken*.29;
    lake += concertGlow(c)*gold*(.34+broken*1.41)*(1.-.61*c.wet);
    float trees = concertWash(float2(x*31.,c.uv.y*18.));
    float fold = .024+.013*sin(x*13.+.49)+.005*cos(x*46.3)+.007*ridgeLine(x*38.);
    float copse = smoothstep(-.001,.001,distance-fold+foothillTreeCanopy(x)*.76);
    float3 grove = mix(deep*float3(.37,.357,.284),pearl,saturate(.052+.081*trees+.167*ground));
    float3 mist = mix(deep*.383,pearl,saturate(.184+.176*trees+ground*.26));
    float3 forest = mix(mist,grove,copse);
    float promontory = 1.-smoothstep(.036,.041,distance-.013*sin(x*15.));
    float calm = saturate(1.-c.wooded-u.weatherB.x);
    float bay = 1.-c.wooded;
    float island = 1.-smoothstep(.121,.247,abs(x));
    float point = calm*copse*promontory*(1.-island);
    float3 shaded = mix(lake,grove,point);
    return mix(forest,shaded,bay);
}

// The lateen rig tacks across the inlet. Its reflection uses the same
// hull and canvas, folded back into the broken bands of the water.
static inline float3 concertSkiff(float3 lake, ConcertView c, constant MeadowUniforms &u) {
    if (c.uv.y<.461 || c.uv.y>.566) return lake;
    float phase = c.t*.057;
    float track = .405-.052*c.wide+.072*sin(phase-.92);
    float scale = .043*min(1.,c.aspect*2.15);
    float2 p = (c.uv-float2(track,.517))*float2(c.aspect,1.)/scale;
    if (abs(p.x)>1.48) return lake;
    float aa = c.px*.64/scale;
    float wind = .36*u.weatherA.z+.48*u.weatherB.x+.23*c.wet;
    float3 ink = mix(float3(.029,.021,.036),float3(.002,.004,.018),c.night);
    float3 honey = float3(1.44,.654,.125);
    float3 pearl = mix(float3(1.36,1.09,.68),float3(.46,.69,.719),c.night);
    float heave = sin(c.t*1.21)*(.008+.019*wind);
    p.y -= heave;
    float y = p.y;
    float2 q = float2(p.x,y*2.19);
    float wake = length(q) + .33*p.x;
    float flow = .86+wind;
    if (y>0.) {
        float ripple = concertWash(float2(p.x*4.1,p.y*27.3-c.t*1.92))-.5;
        float wave = sin(22.3*wake-2.4*c.t+p.y*3.+5.67*ripple);
        float glimmer = smoothstep(.49,.98,wave)*exp(-3.62*y-2.31*abs(p.x))*(.55+.78*ripple);
        lake += (.52*pearl+.37*honey)*glimmer*(.74-.29*c.wet);
        p.x += (.043+y*.36)*flow*(2.48*ripple+.41*sin(72.*y+c.t));
        p.y = -1.12*y+.037*wave;
    }
    if (abs(p.x)>.81 || p.y< -1.16) return lake;
    p.x += (.023+.037*wind)*sin(1.11*c.t+.41)*p.y;
    float3 boat = lake;
    float mast = max(abs(p.x+.064)-.012,abs(p.y+.485)-.47);
    float sail = p.y+.876;
    float bulge = (.055+.051*wind)*sin(3.83*sail);
    float leech = p.x-.51*sail-bulge+.023;
    float foot = p.y+.164-.117*p.x+.034*cos(5.*p.x);
    float main = max(max(-p.x-.043,leech),foot);
    float reef = saturate((p.x+.046)/max(.04,.48*sail+bulge));
    float fold = smoothstep(.0,.91,reef);
    float batten = abs(fract(7.*foot+.48*reef)-.5);
    float3 rose = mix(float3(.486,.046,.017),float3(.958,.249,.047),fold);
    float3 linen = mix(rose,pearl,saturate(.14+.62*fold-.18*batten));
    linen *= .94-.599*c.night+.137*sin(reef*7.9);
    linen += honey*.67*exp(-dot(p*float2(2.7,2.1),p*float2(2.7,2.1)))*c.night;
    linen *= .78+.22*smoothstep(.0,.16,batten);
    boat = mix(boat,linen,1.-smoothstep(-aa,aa,main));
    float jib = max(max(p.x+.104,-p.x-.37*sail-.059-.028*sin(sail*4.9)),p.y+.144-.14*p.x);
    boat = mix(boat,pearl*(.69+.25*fold-.29*c.night),1.-smoothstep(-aa,aa,jib));
    float ribbon = abs(p.y+.903+.024*sin(24.*p.x-2.9*c.t));
    float flag = max(ribbon-.047,max(p.x+.064,-p.x-.218+ribbon));
    boat = mix(boat,honey*.92,1.-smoothstep(-aa,aa,flag));
    float hull = max(abs(p.y+.046+.293*p.x*p.x)-.056+.127*p.x*p.x,abs(p.x)-.53);
    boat = mix(boat,ink,1.-smoothstep(-aa,aa,min(mast,hull)));
    float rail = abs(p.y+.093+.204*p.x*p.x);
    boat += honey*.67*(1.-smoothstep(.004,.012+aa,rail))*smoothstep(.525,.418,abs(p.x));
    float2 lamp = p-float2(-.183,-.145);
    boat += honey*(1.31*exp(-627.*dot(lamp,lamp))+.41*exp(-29.*dot(lamp,lamp)))*(.72+c.night);
    float opacity = y>0. ? .487*exp(-3.79*y) : 1.;
    return mix(lake,boat,opacity*(1.-.49*c.wet));
}

// The inclined upper arm and flexing tips of a pair of egrets catch
// the last light. At the far bank each leaves a pale, fragmented echo.
static inline float3 concertEgrets(float3 lake, ConcertView c) {
    float x = .696+.082*sin(c.t*.095+.267);
    if(c.uv.y<.437 || c.uv.y>.557 || abs(c.uv.x-x)>.184 || c.night>.94) return lake;
    float scale = .016*min(1.,c.aspect*2.);
    float aa = c.px/scale;
    float3 silver = mix(float3(1.77,1.64,1.29),float3(1.94,.913,.423),c.late);
    for (int i=0;i<2;i++) {
        float wingbeat = c.t*2.37+float(i)*2.56;
        float2 p = float2((c.uv.x-x)*c.aspect, c.uv.y-.494);
        bool echo = p.y>0.;
        if (echo) {
            p.x += sin(p.y*693.+c.t)*.004;
            p.y *= -1.;
        }
        p.y += .019 + .0036*sin(c.t*.63+float(i)*.45);
        p = p/scale-float2(-2.25,.52)*float(i);
        if (abs(p.x)>1.26 || abs(p.y)>1.14) continue;
        float r = abs(p.x);
        float h = .439*sin(wingbeat)+.141;
        float wing = .222*sin(r*3.1416) + h*r + .066*p.x + .037*sin(wingbeat+4.81*r);
        float w = .047*(1.-r)+.044*sin(r*3.1416);
        float span = max(abs(p.y+wing)-w, r-.983);
        float keel = length(float2(p.x*1.1,p.y*2.4))-.219;
        float neck = length((p-float2(.146,-.056))*float2(1.,2.68))-.125;
        float bill = max(abs(p.x-.276)-.103,abs(p.y+.071)-.026);
        float3 iris = mix(float3(.032,.093,.124),silver,smoothstep(.98,.63,r));
        if(bill<0.) iris = float3(1.,.446,.084);
        float veil = (1.-smoothstep(-aa*.74,aa*.74,min(min(span,keel),min(neck,bill))))*(1.-c.wet*.748);
        lake = mix(lake,iris,veil*(echo ? .213 : .90)*(1.-c.night));
    }
    return lake;
}

// An old landing on the opposite shore. Each roof shares the reflected
// footprint of its window, broken up by wind across the intervening lake.
static inline float3 concertLanding(float3 lake, ConcertView c) {
    if (c.uv.y<.473 || c.uv.y>.521) return lake;
    float unit = min(1.,c.aspect*2.);
    float2 p = (c.uv-float2(.624,.494))*float2(c.aspect,1.)/unit;
    if (abs(p.x)>.054) return lake;
    float aa = .65*c.px/unit;
    float night = max(c.night,.73*c.late);
    float3 wood = mix(float3(.058,.129,.136),float3(.007,.018,.046),night);
    float3 roof = mix(float3(.274,.083,.026),float3(.021,.038,.078),night);
    float3 lime = mix(float3(.913,.706,.382),float3(.041,.087,.096),night);
    float3 flame = float3(1.74,.557,.093);
    float3 quay = lake;
    if (p.y>.0) {
        float eddy = .61+.39*sin(1438.*p.y-2.19*c.t+82.*p.x);
        p.x += eddy*(.0011+p.y*.182);
        quay = mix(lake,wood,.17);
    }
    float stone = max(abs(p.x+.003)-.034,abs(p.y+.001)-.0016);
    quay = mix(quay,wood,1.-smoothstep(-aa,aa,stone));
    float id = round(p.x*64.);
    if (abs(id)<=1.) {
        float size = id<0.?.69:(id>0.?.81:1.);
        float x = p.x-id*.015625;
        float y = abs(p.y)/size;
        float wall = max(abs(x)-.0047*size,y-.0068);
        float ridge = y+.68*abs(x)/size;
        float tile = max(abs(x)-.0066*size,abs(ridge-.0109)-.0014);
        float mask = p.y>0. ? .257 : 1.;
        quay = mix(quay,x<0.?lime:mix(lime,wood,.66),mask*(1.-smoothstep(-aa,aa,wall)));
        quay = mix(quay,roof,mask*(1.-smoothstep(-aa,aa,tile)));
        float pane = max(abs(x+.0014)-.00136,abs(y-.0038)-.00147);
        quay = mix(quay,wood,mask*(1.-smoothstep(-aa,aa,pane)));
        float lantern = exp(-meadowSquare((x+.0014)/.0021)-meadowSquare((y-.0038)/.0028));
        float reflection = exp(-abs(x+.0014)*528.-y*144.);
        float shine = p.y>0. ? .39+.36*cos(y*1180.+c.t*2.4+x*281.) : .31;
        quay += flame*night*(lantern + reflection*shine);
    }
    float fade = p.y>0. ? (1.-smoothstep(.001,.021,p.y)) : 1.;
    return mix(lake,quay,fade*(.81-.36*c.wet)*(1.-smoothstep(.032,.054,abs(p.x))));
}

static inline float3 concertValley(ConcertView c, constant MeadowUniforms &u) {
    float2 uv = c.uv;
    if (uv.y<.338) return concertSky(c,u);
    float x = (uv.x-.5)*c.aspect;
    float2 beam = (uv-c.sun)*float2(c.aspect,1.);
    float dr = length(beam);
    float tower = c.tower;
    float orchardScale = max(c.aspect,.559);
    float orchardX = .242 + (uv.x - tower)*c.aspect / orchardScale;
    float bank = midHillV(orchardX);
    float nearBase = midHillV(.242);
    float edge = smoothstep(.067,.159,abs(uv.x-tower)*c.aspect);
    float hill = .565 + (bank - nearBase)*(1.-.676*edge)+.009*edge*sin(x*14.3);
    float rise = uv.y-hill;
    float3 rgb = float3(0.);
    if (rise<c.px) {
        float wooded = c.wooded;
        float skylineY = .488+.013*cos(x*14.+2.31)+.006*ridgeLine(x*24.+12.)-.43*foothillTreeCanopy(x);
        float lakeY = mix(.494,skylineY,wooded);
        if (uv.y<lakeY+c.px) {
            float summit = mix(.405,.371,c.wide);
            float relief = min(.891,.91*c.aspect);
            float skyline = summit+(farMountainV(uv.x)-.291)*relief;
            if (uv.y < skyline+c.px) rgb = concertSky(c,u);
            if (uv.y > skyline-c.px) rgb = concertAlps(rgb,c,skyline,relief,summit);
        }
        if (uv.y>lakeY-c.px) {
            float3 bay = concertBay(c,u);
            rgb = mix(rgb,bay,smoothstep(lakeY-c.px,lakeY+c.px,uv.y));
        }
        rgb = concertLanding(rgb,c);
        rgb = concertSkiff(rgb,c,u);
        rgb = concertEgrets(rgb,c);
        float fog = exp(-meadowSquare((uv.y-.497)/(.039+u.weatherB.y*.069)));
        float3 mist = mix(float3(.462,.69,.766),float3(.061,.181,.286),c.night);
        rgb = mix(rgb,mist,fog*(.067+u.weatherB.y*.432+.106*c.wet));
    }
    float3 shade = mix(float3(.019,.151,.115),float3(.005,.051,.079),c.night);
    float3 meadow = mix(float3(.486,.684,.189),float3(.69,.381,.124),c.late);
    meadow = mix(meadow,float3(.046,.243,.237),c.night);
    float3 straw = mix(float3(.922,.863,.381),float3(.127,.349,.366),c.night);
    if (rise>-c.px) {
        float2 spot = float2(x+rise*.74,rise);
        float carpet = concertWash(spot*float2(13.,52.)+c.gust*.16);
        float trim = concertWash(spot*float2(62.,186.));
        float d = .67 + .28*sin(x*18.+rise*87.) + .22*sin(x*7.-rise*45.);
        float light = smoothstep(.08,.9,d+.49*(carpet-.45)+.21*(trim-.5)-rise*7.);
        float3 yoke = mix(shade,meadow,light*(.76+.24*trim));
        yoke += straw*(.16*exp(-max(0.,rise)*214.)+.07*trim);
        float lane = uv.x-tower-.028*sin(rise*73.)+.056*sin(rise*32.);
        float track = 1.-smoothstep(.001,.004+max(.0,rise)*.17,abs(lane));
        yoke = mix(yoke,straw,track*smoothstep(.0,.006,rise)*.71*(1.-u.weatherA.y));
        rgb = mix(rgb,yoke,smoothstep(-c.px,c.px,rise));
    }
    float orchardV = bank + rise;
    if (rise>-.145 && rise<.02 && orchardX<1. && (orchardX<.427 || orchardX>.514)) {
        float3 grove = orchard(rgb,float2(orchardX,orchardV),orchardScale,c.px,c.t,c.gust,c.night,0.,c.wet,
                      mix(shade,meadow,.39),straw);
        float meadowGap = smoothstep(.31,.427,orchardX)*(1.-smoothstep(.514,.57,orchardX));
        rgb = mix(grove,rgb,meadowGap);
    }
    if (uv.y>.342) {
        float ray = beam.x/(.42+beam.y);
        float shaft = .49 + .32*sin(ray*38.+.112*c.t)+.19*sin(ray*66.-.14*c.t);
        float lit = smoothstep(.342,.482,uv.y) * (1.-.62*c.wet);
        rgb += concertGlow(c)*exp(-dr*7.)*lit*(.08+.36*shaft*shaft)*(1.-.56*c.night);
    }
    return rgb;
}

// The score rests above a small meadow island. Its slope is independent of
// framing, so the contact shadows keep meeting the ground on both devices.
static inline float concertCrest(ConcertView c) {
    float x = (c.uv.x - c.center)*c.aspect;
    float lane = abs(c.uv.x-c.tower)*c.aspect;
    float knoll = .008*sin(7.3*x-.76)-.006*sin(15.4*x+.46)+.008*sin(22.*x+.7);
    return c.seat-.024 + knoll + .019*exp(-meadowSquare(lane/.098));
}

// Wild oat panicles catch the light before the rest of the hillside.
// Inverse shear makes each blade a single continuous stroke across cells.
static inline float3 concertOats(float3 rgb, ConcertView c, float rise,
                                float3 ink, float3 leaf, float3 glint) {
    float x = c.uv.x*c.aspect;
    float apart = smoothstep(.96,1.45,abs(x-c.center*c.aspect)/c.unit);
    float opening = abs(c.uv.x-c.tower)*c.aspect;
    apart *= .057+.943*smoothstep(.055,.142,opening);
    float wind = .045 + .37*c.gust;
    for (int k = 0; k < 3; ++k) {
        float i = float(k);
        float freq = 163.-i*47.;
        float slope = .088 + .241*i + wind;
        float coord = (x + rise*slope - .31*rise*rise)*freq + 8.7*i;
        float2 seed = hash22(float2(floor(coord),i+7.1));
        float height = .019 + .009*i + .054*seed.x*apart;
        float h = (.014+.03*seed.y-rise)/height;
        if (h<0. || h>1.13) continue;
        float dx = fract(coord)-(.34+.195*seed.y+.128*h*h);
        float aa = min(.24,c.px*freq*.66);
        float radius = (.154+.098*seed.y)*sqrt(saturate(1.-h*h));
        float alpha = (1.-smoothstep(radius-aa,radius+aa,abs(dx)))*smoothstep(.02,.25,h)*(1.-smoothstep(.92,1.,h));
        float3 paint = mix(ink,leaf,.38+.47*seed.x+.14*seed.y);
        paint = mix(paint,glint,(.11+.46*seed.y)*smoothstep(.24,.987,h));
        if (k==2 && seed.y>.53 && h>.58) {
            float2 plume = float2(dx/.15,(h-.881)*5.24);
            float spikes = .13*sin(32.*plume.y+sign(dx));
            float head = 1.-smoothstep(.72,1.24,length(plume)-spikes);
            paint = mix(paint,glint*(.84+.37*seed.x),head);
            alpha = max(alpha,head);
        }
        rgb = mix(rgb,paint,alpha*.96);
    }
    return rgb;
}

static inline float3 concertMeadow(float3 rgb, ConcertView c, float rise) {
    float2 uv = c.uv;
    float x = (uv.x-.5)*c.aspect;
    float3 ink = mix(float3(.002,.055,.056),float3(.002,.009,.037),c.night);
    float3 leaf = mix(float3(.042,.321,.142),float3(.122,.189,.118),c.late);
    float3 gold = mix(float3(.606,.799,.166),float3(.946,.448,.082),c.late);
    float3 glint = mix(float3(1.08,.911,.446),float3(1.18,.591,.198),c.late);
    leaf = mix(leaf,float3(.014,.128,.149),c.night);
    gold = mix(gold,float3(.066,.342,.311),c.night);
    glint = mix(glint,float3(.386,.72,.532),c.night);
    float3 horizon = mix(gold,glint,.71);
    float depth = smoothstep(.016,.182,rise);
    float mound = .006*ridgeLine(uv.x*61.);
    float front = smoothstep(mound-.001,mound+.001,rise);
    float light = .0;
    if (front>.001 && uv.y<.807) {
        float2 pitch = float2(x + .426*uv.y,rise);
        float crush = concertWash(pitch*float2(13.,18.)-c.gust*.31);
        float moss = concertWash(pitch*float2(71.,66.)+crush);
        float silk = concertWash(pitch*float2(174.,127.)+moss*.79);
        float fan = sin(x*21.+rise*27.-c.gust*1.3);
        float fold = sin(x*14.-rise*38.);
        float l = .619 + .123*fan + .097*fold + .48*(crush-.5)+.28*(moss-.5)+.15*(silk-.5);
        light = smoothstep(.21,.905,l-.339*depth);
        float3 grass = mix(ink,leaf,saturate(.86*light+.32*moss));
        float beam = smoothstep(.46,.91,l)*(.37+.49*silk)*(1.-smoothstep(.02,.135,rise));
        grass = mix(grass,gold,beam*.91);
        grass += glint*.246*exp(-max(0.,rise)*236.);
        grass *= (.71+.28*moss+.22*silk);
        rgb = mix(rgb,mix(grass,ink,smoothstep(.73,.807,uv.y)),front);
    } else if (uv.y>=.807) {
        rgb = ink;
    }
    if (rise<.05) rgb = concertOats(rgb,c,rise,ink,leaf,horizon);
    if (rise>-.004 && uv.y<.807) {
        float3 grain = meadowBrush(rgb,uv,c.aspect,c.px,c.gust,rise,light,ink,leaf,gold,
                                  glint,c.night,c.amber,c.wet);
        rgb = mix(rgb,grain,smoothstep(-.004,.016,rise)*(1.-smoothstep(.73,.807,uv.y)));
    }
    if (uv.y>.625) {
        float canopy = concertWash(float2(x*5.,uv.y*16.)-.08*c.gust);
        float shadow = smoothstep(.638,.739,uv.y+.018*(canopy-.5)+.013*sin(x*18.));
        float3 dark = mix(float3(.003,.043,.042),float3(.001,.009,.024),smoothstep(.68,.987,uv.y));
        rgb *= 1.-.948*shadow;
        rgb = mix(rgb,dark*(.79+.49*canopy),smoothstep(.70,.943,uv.y)*.76);
    }
    return rgb;
}

static inline float4 concertDuo(ConcertView c, constant MeadowUniforms &u) {
    float2 pos = (c.uv - float2(c.center, c.seat)) * float2(c.aspect, 1.) / c.unit;
    if (abs(pos.x)>1.18 || pos.y< -1.076 || pos.y>.08) return 0.;
    float4 clay = 0.;
    float t = c.t;
    float3 sky = srgbToLinear(u.skyZenith.rgb);
    float3 horizon = srgbToLinear(u.skyHorizon.rgb);
    float3 core = srgbToLinear(u.celestialCore.rgb);
    float3 halo = srgbToLinear(u.celestialHalo.rgb);
    float3 bounce = srgbToLinear(mix(u.foreMeadow.rgb, u.midHillRim.rgb, .38));
    float moonlight = c.night;
    core = mix(core,float3(.833,1.036,1.128),.82*moonlight);
    halo = mix(halo,float3(.27,.821,1.006),.64*moonlight);
    horizon = mix(horizon,float3(.25,.596,.859),.71*moonlight);
    float motion = .34 + .66*u.isPlaying + .21*u.audioEnergy;
    if (abs(pos.x - .548) < .628 && pos.y > -1.076 && pos.y < .08) {
        float2 anchor = float2(c.center + .548*c.unit/c.aspect, c.seat - .278*c.unit);
        float4 coat = raymarchCharacter(false,c.uv,anchor,c.unit*1.05,c.aspect,
            motion*sin(1.58*t+1.15),u.weatherB.w,c.sun,c.night,0.,c.wet,sky,horizon,core,halo,bounce,c.gleam);
        clay = float4(coat.rgb*coat.a,coat.a);
    }
    if (abs(pos.x + .548) < .586 && pos.y > -.769 && pos.y < .08) {
        float2 anchor = float2(c.center - .548*c.unit/c.aspect, c.seat - .246*c.unit);
        float4 coat = raymarchCharacter(true,c.uv,anchor,c.unit*.96,c.aspect,
            motion*sin(2.05*t),u.weatherB.z,c.sun,c.night,0.,c.wet,sky,horizon,core,halo,bounce,c.gleam);
        clay = mix(clay,float4(coat.rgb,1.),coat.a);
    }
    return clay;
}

static inline float3 concertShadows(float3 rgb, ConcertView c) {
    float2 pos = (c.uv - float2(c.center, c.seat)) * float2(c.aspect, 1.) / c.unit;
    if (abs(pos.x) > 1.68 || pos.y < -1.12 || pos.y > .54) return rgb;
    float2 seat = float2(abs(pos.x) - .548, pos.y);
    float2 tight = seat * float2(2.76, 13.);
    float2 soft = float2(abs(pos.x - .113) - .548, pos.y - .036) * float2(1.77, 6.8);
    float shade = exp(-dot(soft,soft))*.55;
    float contact = exp(-dot(tight,tight))*.68;
    rgb *= (1.-shade) * (1.-contact);
    return rgb;
}

// Cupped anemones seen obliquely. Each corolla, stem and pair of leaves
// move through a common curved coordinate system, including under wind.
static inline float3 concertAnemones(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    float y = c.uv.y;
    if (y < .607 || y > .79) return rgb;
    float edge = smoothstep(.329,.478,abs(c.uv.x-.528));
    float falloff = 1.-smoothstep(.698,.789,y);
    float distance = abs(c.uv.x-c.center)*c.aspect;
    float flank = smoothstep(1.01,1.55,distance/c.unit);
    for (int row=0; row<3; ++row) {
        float i = float(row);
        float step = .020+.021*i;
        float base = c.seat + .041+.024*i+.014*i*i;
        float height = base-y;
        if (height>.023+.022*i || height<-.084-.012*i) continue;
        float breeze = (.28+.22*c.gust);
        float s = ((c.uv.x-.5)*c.aspect - height*(breeze+.74*height))/step+11.*i;
        float2 seed = hash22(float2(floor(s),42.19+i));
        if (seed.x < .31-.131*flank) continue;
        float2 place = hash22(float2(floor(s)+11.1,63.17+i));
        float2 q = float2((fract(s)-.33-.34*place.x)*step, y-base+(seed.y-.5)*(.028+.024*i));
        float petal = (.003+.0038*i)*(.72+.54*place.y);
        float r = q.y/petal;
        float shade = 1.-smoothstep(.636,.771,y);
        float3 gold = mix(float3(.927,.449,.055),float3(.598,.941,.919),c.night);
        if (r>0.) {
            float a = c.px*.74;
            float bend = q.x + .26*q.y*q.y;
            float stem = (1.-smoothstep(.00027-a,.00057+a,abs(bend)))*(1.-smoothstep(.021,.068,q.y));
            float v = q.y/(.028+.011*i) - .38 - .28*place.x;
            float2 z = float2(abs(bend)/step+.232*v-.049, v+.11*sign(bend));
            float blade = 1.-smoothstep(.81,1.16,length(z*float2(21.,5.1)));
            float3 foliage = mix(float3(.008,.068,.047),float3(.315,.472,.133),shade)*(.238+.38*seed.y);
            foliage = mix(foliage,float3(.019,.176,.162)*(.16+.84*shade),c.night);
            rgb = mix(rgb,foliage,max(stem,blade)*.88*falloff);
        }
        float2 p = float2(q.x-.31*q.y,q.y*(1.13+.54*seed.y))/petal;
        float rad = length(p);
        float lit = saturate(shade+edge*.153+.049);
        if (rad<1.46) {
            float angle = atan2(p.y,p.x)+12.41*place.x;
            float fillet = cos(angle*(seed.x>.68 ? 7. : 5.));
            float rim = .781+.21*fillet;
            float aa = c.px*.78/petal;
            float cover = 1.-smoothstep(rim-aa,rim+aa,rad);
            float3 petalCol = seed.x>.76 ? float3(1.26,.307,.137) : float3(1.27,1.174,.926);
            if (place.x<.23) petalCol = float3(.98,.731,.139);
            petalCol = mix(petalCol,mix(float3(.068,.398,.523),float3(.786,.546,.154),seed.x),c.night);
            petalCol *= .63+.29*rad+.189*fillet-.132*p.y;
            float center = 1.-smoothstep(.132,.287+aa*.48,rad);
            float3 body = mix(petalCol,gold,center);
            rgb = mix(rgb,body*lit*(1.-.417*c.wet),cover*falloff);
        }
        float glow = exp(-rad*rad*.677)*(1.-smoothstep(.355,.49,abs(fract(s)-.5)))*lit*(.59+.41*sin(seed.x*19.+c.t*1.18));
        rgb += gold*glow*falloff*(.098*c.night + .132*u.audioEnergy)*(1.-c.wet*.82);
    }
    return rgb;
}

// Silhouettes form a shallow near plane. The darker blades blur slightly and
// turn inwards at the edge of the frame, like a lens focused on the singers.
static inline float3 concertLeaves(float3 rgb, ConcertView c) {
    if (c.uv.y<.695) return rgb;
    float border = smoothstep(.256,.514,abs(c.uv.x-.51));
    float reach = .061 + .144*border;
    float x = c.uv.x*c.aspect;
    for (int l=0;l<3;++l) {
        float i = float(l);
        float dy = .90+.084*i - c.uv.y;
        if (dy < 0. || dy > reach) continue;
        float side = 1.-2.*smoothstep(.31,.69,c.uv.x);
        float curve = (.39-.081*i+.178*c.gust)*dy+1.04*dy*dy;
        float freq = 68.-21.*i;
        float s = (x-side*curve)*freq;
        float2 seed = hash22(float2(floor(s),i+116.1));
        float h = dy/(reach*(.32+.68*seed.x));
        float d = abs(fract(s)-(.29+.28*seed.y+.17*h*h));
        float radius = (.24+.09*seed.x)*sqrt(saturate(1.-h*h));
        float blur = .119+.035*i;
        float mass = (1.-smoothstep(radius-blur,radius+blur,d))*smoothstep(0.,.19,h)*(1.-smoothstep(.86,1.,h));
        float3 green = mix(float3(.0006,.006,.017),float3(.006,.084,.068),saturate(h)*.65*seed.y);
        green *= 1.-.37*c.night;
        rgb = mix(rgb,green,mass*(.096+.537*border));
    }
    return rgb;
}

static inline float3 concertFootlight(float3 rgb, ConcertView c) {
    float2 uv = c.uv;
    float2 p = (uv-float2(c.center,c.seat))*float2(c.aspect,1.)/c.unit;
    if (abs(p.x)<1.34 && abs(p.y)<.189) {
        float q = (uv.x*c.aspect+(uv.y-c.seat)*(.281+.44*c.gust))*161.;
        float2 seed = hash22(float2(floor(q),9.82));
        float h = (.089+.032*seed.x-p.y)/(.104+.134*seed.y);
        float dx = abs(fract(q)-.45-.16*seed.x);
        float width = max(0.,.346*(1.-h*h));
        float alpha = smoothstep(.18,.48,h)*(1.-smoothstep(.87,1.,h));
        float cover = alpha*(1.-smoothstep(width-.13,width+.13,dx))*(1.-smoothstep(1.01,1.32,abs(p.x)));
        float3 grass = mix(float3(.015,.081,.053),float3(.293,.523,.126),.08+.64*seed.y*saturate(h));
        grass = mix(grass,float3(.01,.07,.097)*(.86+.76*seed.x),c.night);
        rgb = mix(rgb,grass,cover*.89);
    }
    return rgb;
}

// Spring water starts under the orchard, then glides around the left side
// of the knoll. Narrow strokes run across the flow to follow the surface.
static inline float3 concertBrook(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    float y = c.uv.y;
    if (u.weatherA.y < .001 || y<.552 || y>.817) return rgb;
    float along = y-.55;
    float phase = along*33.;
    float tower = c.tower;
    float center = tower+.024*sin(phase*2.)-.045*sin(phase+.278)+.053;
    float ripple = concertWash(float2(phase*3.7,16.6));
    float across = (c.uv.x-center)*c.aspect;
    float width = (.0008+.026*meadowSquare(along/.158))*(.898+.197*ripple);
    if (abs(across)>width*1.71) return rgb;
    float normalized = abs(across) / width;
    float fade = smoothstep(.562,.59,y)*(1.-smoothstep(.66,.786,y))*u.weatherA.y;
    float shore = 1.-smoothstep(.951,1.58,normalized);
    float edge = 1.-smoothstep(.835,1.14,normalized);
    float ripples = concertWash(float2(across*103.,phase*8.8-c.t*2.94));
    float spark = concertWash(float2(across*208.,phase*19.5-c.t*3.48)+ripples);
    float3 deep = mix(float3(.023,.365,.431),float3(.011,.091,.148),c.night);
    float3 light = mix(float3(.843,.954,.871),float3(.163,.523,.759),c.night);
    float3 water = mix(deep,light,saturate(.61*ripples+.41*spark-.26*normalized));
    water += light*smoothstep(.70,.953,spark*.59+ripples*.41);
    water *= 1.-smoothstep(.64,.75,y);
    rgb *= 1.-shore*.621*fade;
    return mix(rgb,water,fade*edge);
}

// Wind-borne seeds during the day become dancing glowworms at dusk. Their
// position follows the breeze, their luminosity follows the envelope.
static inline float3 concertPollen(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    float y = c.uv.y;
    if (y < .321 || y > .775 || c.wet>.995) return rgb;
    float breeze = u.weatherA.z;
    float x = (c.uv.x-.5)*c.aspect;
    float fire = saturate(c.night+.83*c.late);
    float altitude = smoothstep(.321,.468,y)*(1.-smoothstep(.66,.775,y));
    float backdrop = smoothstep(.411,.783,length(float2(abs((c.uv.x-c.center)*c.aspect/c.unit)-.548,(c.seat-y)/c.unit-.36)));
    for (int k=0;k<2;++k) {
        float layer = float(k);
        float speed = (.012+.025*layer)*(.68+breeze*1.7);
        float2 air = float2(x-speed*c.t,y);
        float2 grid = air*mix(12.7,8.4,layer);
        float2 seed = hash22(floor(grid)+19.1*layer);
        if (seed.x<.713-.246*breeze-.226*fire) continue;
        float2 pos = .274+.452*hash22(floor(grid)+23.23);
        float clock = c.t*(.67+seed.y)+13.*seed.x;
        float2 offset = fract(grid)-pos-.091*float2(sin(clock),cos(clock*1.1));
        float d = dot(offset,offset);
        if (d>.082) continue;
        float sparkle = .50+.37*sin(clock)+.33*u.audioEnergy;
        float core = exp(-d*(2243.-layer*1321.));
        float aura = exp(-d*126.)*.196;
        float3 tint = mix(float3(1.38,1.016,.461),float3(.392,1.167,.913),fire*seed.y);
        float amount = (.379+.62*fire+.44*breeze)*sparkle*altitude*(1.-c.wet)*backdrop;
        rgb += tint * (core+aura) * amount;
    }
    return rgb;
}

static inline float3 concertWeather(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    float2 uv = c.uv;
    float2 iso = float2(uv.x*c.aspect,uv.y);
    // Shade the valley in wet weather, leaving the porcelain in soft fill.
    if (c.wet>.001) {
        float cloudCover = smoothstep(.33,.572,uv.y)*c.wet;
        rgb *= 1.-float3(.498,.382,.262)*cloudCover;
        float shine = smoothstep(.039,.225,uv.y)*(1.-smoothstep(.607,.838,uv.y));
        float3 glint = mix(float3(.638,.871,1.07),float3(.23,.49,.78),c.night);
        iso.x += (.17+.131*u.weatherA.w)*uv.y;
        for (int layer=0;layer<2;++layer) {
            float i = float(layer);
            float column = iso.x*(55.+38.*i);
            float start = hash12(float2(floor(column),41.58+19.*i));
            float2 grid = float2(column,iso.y*(4.91+2.37*i) + start - c.t*(3.21-.84*i));
            float2 seed = hash22(floor(grid)+i*1.317);
            float2 pos = fract(grid)-float2(.084+.832*start,.296+.679*seed.y);
            if (seed.x < .271 || pos.y<-.263 || pos.y>.032) continue;
            float stroke = smoothstep(-.146-.117*seed.x,-.017,pos.y)*(1.-smoothstep(-.026,.009,pos.y));
            float streak = exp(-meadowSquare(pos.x*23.))*stroke;
            rgb += glint*streak*(.162-.077*i)*shine*c.wet;
        }
        rgb += float3(.866,.506,.238)*c.gleam*.117*shine;
    }
    if (u.weatherB.y>.001 && uv.y>.24 && uv.y<.713) {
        float2 air = iso*float2(4.01,22.);
        float wind = c.t*.085;
        float vapor = concertWash(air-float2(wind,0.));
        float ribbon = concertWash(air*float2(3.,2.)+float2(-wind*1.36,vapor));
        float pools = smoothstep(.24,.438,uv.y)*(1.-smoothstep(.518,.673,uv.y));
        float wisps = smoothstep(.474,.944,.56*vapor+.44*ribbon);
        float mist = (.162+.385*wisps)*pools*u.weatherB.y;
        float3 fog = mix(float3(.821,.864,.856),float3(.078,.224,.287),c.night);
        rgb = mix(rgb,fog,mist);
    }
    return rgb;
}

#include "MeadowPassage.h"

// Wind puts a little slack in the travelling thread. Paint it behind the duo
// but in front of the lake. The moving flecks keep the direction legible.
static inline float3 concertTether(float3 color, ConcertView c, float4 ends) {
    float2 measure = float2(c.aspect, 1.);
    float2 axis = (ends.zw-ends.xy)*measure;
    float span = length(axis);
    if (span < 3.*c.px) return color;
    axis /= span;
    float2 pos = (c.uv-ends.xy)*measure;
    float u = dot(pos,axis)/span;
    float y = dot(pos,float2(-axis.y,axis.x));
    if (u<0. || u>1. || abs(y)>.047) return color;
    float sway = sin(u*3.14159)*min(span*.117,.034);
    float dist = abs(y-sway*(.82+.165*sin(2.1*c.t+u*4.9)));
    float d = (fract(u*2.-c.t*1.16)-.5)*span;
    float pulse = exp(-d*d*1283.);
    float line = 1.-smoothstep(.05*c.px,1.1*c.px+.00034,dist);
    float diffuse = exp(-meadowSquare(dist/(.0018+.0021*pulse)));
    float3 light = mix(float3(1.9,.87,.21),float3(3.1,2.05,.89),pulse);
    return mix(color,light,line*.88) + float3(.97,.44,.088)*diffuse*(.21+.74*pulse);
}

fragment float4 meadowConcertFragment(MeadowVertexOut in [[stage_in]], constant MeadowUniforms &u [[buffer(0)]],
                                      constant float4 &tether [[buffer(1)]]) {
    if (u.isOledAmber>.5 && in.uv.y<=.082) return float4(0.,0.,0.,1.);
    ConcertView c = concertCamera(in.uv,u);
    // The opaque ceramic cores fully replace water, clouds and grass.
    // Only translucent silhouette texels still need the landscape below.
    float4 coat = concertDuo(c,u);
    float3 rgb = coat.rgb;
    if (coat.a<1.) {
        float rise = c.uv.y<.428 ? -.28 : c.uv.y-concertCrest(c);
        rgb = rise < .006 ? concertValley(c,u) : float3(0.);
        if (c.uv.y < .439) rgb = concertFlight(rgb,c,u);
        if (rise > -.098) rgb = concertMeadow(rgb,c,rise);
        rgb = concertBrook(rgb,c,u);
        rgb = concertWeather(rgb,c,u);
        if (tether.y > 0.) rgb = concertTether(rgb,c,tether);
        rgb = coat.rgb + (1.-coat.a)*concertShadows(rgb,c);
    }
    rgb = concertFootlight(rgb,c);
    rgb = concertAnemones(rgb,c,u);
    rgb = concertLeaves(rgb,c);
    rgb = concertPollen(rgb,c,u);
    if (u._pad0 > -.999 && c.uv.y>.566 && c.uv.y<.9) {
        float3 miniatures = meadowPassage::passage(rgb,c,u);
        rgb = mix(miniatures,rgb,smoothstep(0.,1.,-u._pad0));
    }
    float2 edge = (c.uv-.5)*float2(1.13,1.);
    rgb *= 1.-.387*dot(edge,edge);
    if (c.amber>.001) {
        float luma = dot(rgb,float3(.31,.59,.10));
        float3 copper = luma*float3(1.02,.341,.061);
        copper += luma*luma*float3(.051,.119,.048);
        rgb = mix(rgb,copper,c.amber);
    }
    float3 result = linearToSrgb(filmicToneMap(rgb));
    float luma = dot(result,float3(.239,.647,.114));
    result = mix(float3(luma),result,1.+.078*(1.-c.amber));
    result += triangularIGN(in.position.xy);
    if (c.amber > .5) result *= smoothstep(.082,.246,c.uv.y);
    return float4(saturate(result),1.);
}
