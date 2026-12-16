// The miniature worlds share the meadow's linear-light exposure, lens and wind.
// All distances below are fractions of a model's half-width, in physical pixels.
namespace meadowPassage {

constant float3 brass = float3(.864,.373,.057);
constant float3 gold = float3(1.38,.821,.253);
constant float3 candle = float3(1.76,1.37,.759);
constant float3 bronze = float3(.178,.042,.014);
constant float3 patina = float3(.021,.087,.087);
constant float3 ink = float3(.005,.012,.023);

static inline float cut(float d, float px) {
    return 1. - smoothstep(-.68*px,.68*px,d);
}

static inline float bloom(float d, float radius) {
    return exp(-meadowSquare(d/radius));
}

static inline float2 rot(float2 p, float angle) {
    float2 axis = float2(cos(angle),sin(angle));
    return float2(dot(p,axis),dot(p,float2(-axis.y,axis.x)));
}

static inline float box(float2 p, float2 size, float fillet) {
    float2 q = abs(p) - size + fillet;
    return length(max(q,0.)) + min(max(q.x,q.y),0.) - fillet;
}

static inline float line(float2 p, float2 a, float2 b) {
    float2 v = b-a;
    float along = saturate(dot(p-a,v)/max(.0001,dot(v,v)));
    return length(p-a-v*along);
}

// Distance in the projected normal, so even a nearly edge-on ring keeps its gauge.
static inline float oval(float2 p, float2 radius) {
    float2 q = p/radius;
    float r = length(q);
    return (r-1.)*max(.002,r) / max(.002,length(q/radius));
}

static inline float3 jewel(float3 col, float2 q, float radius, float3 paint, float px) {
    float2 p = q/radius;
    float r2 = dot(p,p);
    if (r2>2.) return col;
    float z = sqrt(saturate(1.-r2));
    float lit = saturate(.55*z-.48*p.x-.624*p.y);
    float3 body = paint*(.19+.86*lit) + brass*(.14+.22*p.y)*(1.-z);
    body += candle*bloom(length(p+float2(.294,.383)),.337)*.78;
    return mix(col,body,cut(length(q)-radius,px));
}

static inline float3 spark(float2 p, float size, float3 tint) {
    float2 q = abs(p)/size;
    float core = exp(-dot(q,q)*2.7);
    float rays = exp(-min(q.x,q.y)*10.-max(q.x,q.y)*1.43);
    return tint*(core+rays*.91);
}

// Two engraved bronze hoops, a moving ecliptic and a map suspended in glass.
static inline float3 astrolabe(float3 rgb, float2 p, float px, float time, float focus) {
    float2 base = p-float2(0.,.777);
    if (abs(base.x)<.55 && abs(base.y)<.35) {
        float foot = oval(base,float2(.458,.113));
        float ledge = oval(base+float2(0.,.054),float2(.413,.094));
        float3 metal = mix(bronze,brass,.147+.761*bloom(base.x+.107,.167));
        rgb = mix(rgb,mix(metal,ink,.47),cut(foot,px));
        rgb = mix(rgb,gold,cut(abs(foot)-.011,px)*.71);
        rgb = mix(rgb,mix(patina,brass,.082+.316*bloom(base.x+.187,.186)),cut(ledge,px));
        rgb = mix(rgb,gold,cut(abs(ledge)-.014,px)*.86);
        float plinth = max(abs(base.x)-(.09+1.32*meadowSquare(base.y+.31)),abs(base.y+.158)-.131);
        rgb = mix(rgb,metal*1.32,cut(plinth,px));
        rgb = jewel(rgb,base+float2(0.,.076),.047,float3(.019,.421,.417),px);
        rgb = mix(rgb,brass,cut(box(base+float2(0.,.108),float2(.198,.028),.027),px));
        rgb = jewel(rgb,base+float2(0.,.215),.082,gold,px);
    }
    float2 q = p+float2(0.,.139);
    float r = length(q);
    float2 axis = rot(q,.363);
    float shaft = box(axis,float2(.019,.837),.015);
    rgb = mix(rgb,brass,cut(shaft,px));
    rgb = jewel(rgb,float2(axis.x,abs(axis.y)-.816),.058,gold,px);
    // A cast cradle curves round only the lower hemisphere.
    float arch = abs(r-.741)-.035;
    if (axis.y>-.021) {
        float3 alloy = mix(bronze,gold,.29+.31*cos(axis.x*13.15)+.37*bloom(r-.728,.012));
        rgb = mix(rgb,alloy,cut(arch,px));
    }
    rgb = jewel(rgb,float2(abs(axis.x)-.735,axis.y),.072,brass,px);
    if (r<.695) {
        float3 blue = mix(float3(.007,.031,.089),float3(.014,.236,.363),saturate(.61-.73*q.y-.28*q.x));
        float2 speck = rot(q,.543)*10.742;
        float2 seed = hash22(floor(speck));
        float dust = bloom(length(fract(speck)-.203-.594*seed),.067+.088*seed.y);
        blue += float3(.264,.533,.756)*dust*seed.x*seed.x;
        blue += float3(.054,.35,.551)*bloom(r-.623,.041);
        float glass = cut(r-.634,px);
        rgb = mix(rgb,blue,glass*.916);
        float meridian = oval(axis,float2(.338+.14*sin(time*.49),.642));
        float equator = oval(axis,float2(.638,.296));
        rgb = mix(rgb,gold,cut(min(abs(meridian),abs(equator))-.008,px)*.46);
        float3 alloy = mix(bronze,gold,.46+.346*sin(13.*axis.x+2.1*axis.y)+.18*bloom(r-.648,.011));
        rgb = mix(rgb,alloy,cut(abs(r-.652)-.026,px));
        if (r>.546) {
            float scale = fract(atan2(axis.y,axis.x)*5.729578);
            float tick = max(abs(r-.599)-.027,abs(scale-.5)*.102-.009);
            rgb = mix(rgb,gold,cut(tick,px)*.83);
        }

        // Slowly turning six-star trail, with individual engraved settings.
        const float2 chart[6] = {
            float2(-.453,.024), float2(-.27,-.298), float2(-.022,-.163),
            float2(.072,.129), float2(.376,.004), float2(.281,-.315)
        };
        float2 v = rot(q,.22*sin(time*.29)-.034);
        float chord = 2.;
        float3 light = float3(0.);
        for (int i=0; i<6; ++i) {
            if (i>0) chord = min(chord,line(v,chart[i-1],chart[i]));
            float2 d = v-chart[i];
            float size = i==2 || i==4 ? .068 : .047;
            float pulse = .74+.22*sin(time*2.29-1.69*float(i))+.38*focus;
            light += spark(d,size,candle)*pulse;
            light += gold*bloom(length(d),size*1.94)*.29*pulse;
        }
        rgb = mix(rgb,candle,cut(chord-.009,px)*.71);
        float glaze = bloom(r-.572,.024)*bloom(q.x+.38,.164)*(1.-smoothstep(-.27,.0,q.y));
        rgb += light+float3(.443,.927,1.011)*glaze*.427;
    }
    float2 path = rot(q,-.35+.093*sin(.46*time));
    float hoop = oval(path,float2(.91,.272));
    float face = smoothstep(-.02,.02,path.y);
    float visible = max(face,smoothstep(.646,.683,r));
    float gleam = .363+.261*sin(path.x*12.)+.26*bloom(hoop+.02,.011);
    rgb = mix(rgb,mix(bronze,gold,gleam),cut(abs(hoop)-.026,px)*visible);
    float orbit = .494*time+1.18;
    float2 traveler = path-float2(.91*cos(orbit),.272*sin(orbit));
    float3 bead = jewel(rgb,traveler,.076,gold,px);
    rgb = mix(rgb,bead+gold*bloom(length(traveler),.148)*.28,visible);
    return rgb;
}

// The driving rods share the wheel angle. Sleepers move at the tangential
// speed of the large wheels, giving the engine a continuous short run.
static inline float3 gear(float3 rgb, float2 q, float radius, float roll, float px) {
    float ring = length(q);
    if (ring>radius+px) return rgb;
    float2 p = rot(q,roll/radius);
    float3 rim = mix(float3(.071,.062,.064),gold,saturate(.25-.53*q.y/radius));
    rgb = mix(rgb,rim,cut(ring-radius,px));
    float3 enamel = float3(.396,.019,.012);
    float spoke = min(min(abs(p.x),abs(p.y)),.7071*abs(abs(p.x)-abs(p.y)));
    float3 hub = mix(ink,enamel,cut(spoke-.016,px));
    hub = mix(hub,enamel,smoothstep(.653,.763,ring/radius));
    rgb = mix(rgb,hub,cut(ring-.84*radius,px));
    rgb = mix(rgb,brass,cut(abs(ring-.921*radius)-.009,px)*.9);
    return jewel(rgb,q,.269*radius,gold,px);
}

static inline float3 steam(float3 rgb, float2 p, float time, float day) {
    if (p.y>-.529) return rgb;
    for (int puff=0; puff<5; ++puff) {
        float a = fract(time*.441+.2*float(puff));
        float drift = a*(.63+.51*a);
        float2 center = float2(.427-drift,-.571-.602*a-.114*sin(a*3.64));
        float size = .055+.213*a;
        float2 q = (p-center)/size;
        if (dot(q,q)>3.7) continue;
        float d = length(q)-.719;
        d = min(d,length(q-float2(.38,.167))-.567);
        d = min(d,length(q+float2(.317,.374))-.603);
        float opacity = smoothstep(.0,.107,a)*(1.-smoothstep(.324,.99,a));
        float veil = 1.-smoothstep(-.568,.481,d);
        float3 vapor = mix(float3(.297,.403,.541),float3(1.061,.931,.731),saturate(day*.24+.36-.53*q.y));
        rgb = mix(rgb,vapor,veil*opacity*.667);
    }
    return rgb;
}

static inline float3 engine(float3 rgb, float2 p, float px, float time, float night, float focus) {
    float travel = time*.477;
    p.y -= .062*p.x;
    float3 red = float3(.751,.042,.016);
    float3 scarlet = float3(1.156,.102,.042);
    float3 claret = float3(.209,.009,.016);
    float3 slate = float3(.045,.093,.127);
    float3 steel = float3(.224,.346,.376);
    float3 fire = float3(1.697,.537,.069);

    if (p.y>.364) {
        float sleeper = (fract((p.x+travel+.58*(p.y-.57))/.229)-.5)*.229;
        float fade = 1.-smoothstep(.902,1.393,abs(p.x));
        float beams = box(float2(sleeper,p.y-.551),float2(.069,.168),.014);
        rgb = mix(rgb,bronze,cut(beams,px)*fade);
        rgb = mix(rgb,mix(steel,brass,.31),cut(beams+.027,px)*fade*.72);
        float rail = abs(abs(p.y-.543)-.096);
        rgb = mix(rgb,ink,cut(rail-.038,px)*fade);
        rgb = mix(rgb,mix(steel,gold,.69),cut(rail-.013,px)*fade);
    }
    // A small suspension bounce only moves the cab and boiler.
    p.x -= .039*sin(time*1.314);
    float bob = .009*sin(travel*27.);
    p.y += bob;
    rgb = steam(rgb,p,time,1.-night);
    // Cowcatcher and buffers.
    float2 shield = p-float2(.806,.379);
    float grill = max(abs(shield.x-.34*shield.y)-.157,abs(shield.y)-.132);
    float rib = 1.-smoothstep(.18,.39,abs(fract((shield.x-.34*shield.y)*14.)-.5));
    rgb = mix(rgb,mix(claret,red,rib),cut(grill,px));
    rgb = mix(rgb,gold,cut(box(shield-float2(.038,.122),float2(.172,.016),.011),px));

    float plank = box(p-float2(-.042,.224),float2(.91,.076),.024);
    rgb = mix(rgb,claret,cut(plank,px));
    rgb = mix(rgb,brass,cut(box(p-float2(-.042,.188),float2(.934,.027),.014),px));
    rgb = mix(rgb,ink,cut(box(p-float2(-.082,.342),float2(.774,.047),.034),px));

    // Cab, recessed paired panes and the enamel barrel roof.
    float2 cab = p-float2(-.629,-.128);
    float cabin = box(cab,float2(.268,.319),.041);
    float3 siding = mix(red,claret,smoothstep(-.149,.287,cab.y)*.58+.33*smoothstep(.123,.138,cab.x));
    rgb = mix(rgb,siding,cut(cabin,px));
    rgb = mix(rgb,brass,cut(abs(cabin+.023)-.012,px));
    float2 window = cab+float2(.034,.059);
    float pane = box(window,float2(.184,.151),.049);
    rgb = mix(rgb,ink,cut(pane-.014,px));
    rgb = mix(rgb,gold,cut(pane,px));
    float3 lantern = mix(fire,candle,smoothstep(-.151,.057,window.y));
    rgb = mix(rgb,lantern,cut(pane+.029,px));
    rgb = mix(rgb,bronze,cut(box(window,float2(.015,.144),.013),px));
    rgb = jewel(rgb,cab-float2(.184,.156),.029,gold,px);
    float2 roof = cab+float2(0.,.337);
    roof.y -= .52*roof.x*roof.x;
    float awning = box(roof,float2(.354,.083),.067);
    float3 canopy = mix(ink,slate,saturate(.25-roof.y*8.3));
    canopy += steel*.71*bloom(roof.y+.045,.019);
    rgb = mix(rgb,canopy,cut(awning,px));
    rgb = mix(rgb,brass,cut(box(roof-float2(.0,.066),float2(.351,.016),.016),px));
    rgb += fire*bloom(length(window),.249)*(.118+night*.163);

    // Gold steam dome, copper funnel and a fluted smokebox.
    float2 stack = p-float2(.422,-.383);
    float width = .084-.193*stack.y;
    float chimney = max(abs(stack.x)-width,abs(stack.y)-.176);
    float3 pipe = mix(ink,steel,bloom(stack.x+.031,.051)*.72);
    rgb = mix(rgb,pipe,cut(chimney,px));
    rgb = mix(rgb,brass,cut(box(stack+float2(.0,.143),float2(.131,.026),.01),px));
    rgb = mix(rgb,slate,cut(box(stack+float2(.0,.184),float2(.146,.033),.027),px));
    rgb = mix(rgb,gold,cut(box(stack+float2(.0,.216),float2(.137,.009),.008),px));
    rgb = jewel(rgb,p-float2(.005,-.261),.111,brass,px);
    rgb = mix(rgb,gold,cut(box(p-float2(.005,-.216),float2(.141,.031),.012),px));
    float2 barrel = p-float2(.122,-.031);
    float tank = box(barrel,float2(.496,.239),.064);
    float3 lacquer = mix(scarlet,claret,smoothstep(-.151,.182,barrel.y));
    lacquer += float3(.463,.197,.091)*bloom(barrel.y+.143,.045);
    float2 band = float2(abs(barrel.x)-.252,barrel.y);
    float3 straps = mix(ink,brass,saturate(.54-2.*barrel.y));
    lacquer = mix(lacquer,straps,cut(abs(band.x)-.035,px));
    lacquer = mix(lacquer,gold,cut(abs(band.x+.027)-.009,px));
    rgb = mix(rgb,lacquer,cut(tank,px));
    float badge = oval(barrel,float2(.084,.069));
    rgb = mix(rgb,bronze,cut(badge,px));
    rgb = mix(rgb,gold,cut(abs(badge+.008)-.011,px));
    rgb += spark(barrel,.038,gold)*.697;
    rgb = mix(rgb,brass,cut(box(barrel-float2(0.,.117),float2(.488,.018),.014),px));
    float2 snout = p-float2(.627,-.024);
    float rim = oval(snout,float2(.162,.254));
    rgb = mix(rgb,mix(steel,ink,smoothstep(-.241,.197,snout.y)),cut(rim,px));
    rgb = mix(rgb,mix(gold,bronze,saturate(.63+snout.y*2.5)),cut(abs(rim+.021)-.019,px));
    rgb = jewel(rgb,snout,.065,brass,px);
    float2 beacon = p-float2(.746,-.159);
    float flare = length(beacon*float2(1.23,1.));
    rgb = mix(rgb,bronze,cut(flare-.101,px));
    rgb = mix(rgb,candle,cut(flare-.068,px));

    p.y -= bob;
    rgb = gear(rgb,p-float2(-.642,.421),.201,travel,px);
    rgb = gear(rgb,p-float2(-.169,.421),.201,travel,px);
    rgb = gear(rgb,p-float2(.264,.459),.163,travel,px);
    rgb = gear(rgb,p-float2(.61,.481),.141,travel,px);
    float phi = travel/.201;
    float2 rod = p-float2(-.405,.421)-.093*float2(cos(phi),sin(phi));
    rgb = mix(rgb,bronze,cut(box(rod,float2(.276,.041),.038),px));
    rgb = mix(rgb,gold,cut(box(rod,float2(.27,.025),.023),px));
    rgb = jewel(rgb,float2(abs(rod.x)-.237,rod.y),.044,steel,px);

    float power = .82+.24*night+.43*focus;
    rgb += fire*bloom(flare,.148)*power;
    float forward = smoothstep(.0,.116,beacon.x)*(1.-smoothstep(.107,.652,beacon.x));
    rgb += gold*forward*bloom(beacon.y-.19*beacon.x,.075+.177*max(0.,beacon.x))*power*.28;
    return rgb;
}

// A bell of opal glass shelters a small luminous bloom. The light travels
// through the veil into the trailing threads on each contraction.
static inline float3 medusa(float3 rgb, float2 p, float px, float time, float focus) {
    float3 violet = float3(.329,.096,.937);
    float3 iris = float3(.581,.426,1.241);
    float3 cyan = float3(.071,.611,1.132);
    float3 frost = float3(.533,1.197,1.372);
    float3 heart = float3(1.337,.527,.776);
    float wave = sin(time*1.66);
    p.y += .112+.084*sin(time*1.017);
    p = rot(p,-.105+.067*cos(.562*time));
    float radius = .852-.034*wave;
    float height = .666+.049*wave;
    float2 q = p/float2(radius,height);
    float dist = length(q);
    float pulse = .64+.27*wave+.43*focus;

    // Light filtering through the near side of the bell.
    rgb += violet*bloom(dist,.973)*.146;
    if (abs(p.x)>.84) {
        // Transparent pearls drift on the upstroke.
        float2 bubbles = float2(abs(p.x)*3.224,(p.y+.211*time+.174*sign(p.x))*2.59);
        float2 seed = hash22(floor(bubbles)+6.432);
        float2 offset = (fract(bubbles)-.321-.358*seed)*float2(.31,.386);
        float alpha = bloom(abs(p.x)-1.019,.189)*bloom(p.y+.062,.571)*smoothstep(.84,.932,abs(p.x));
        float ring = abs(length(offset)-(.019+.027*seed.x));
        rgb += (iris*.416*cut(ring-.008,px)+frost*.721*bloom(length(offset+.019),.012+px*.33))*alpha;
    }
    float arc = sqrt(saturate(1.-q.x*q.x));
    float facing = atan2(q.x,max(.003,arc));
    float lobe = cos(facing*14.);
    float hem = arc*(.132+.034*lobe+.021*sin(4.*facing+time));
    float back = -arc*(.134+.027*lobe);
    float under = cut(abs(p.x)-radius,px)*cut(back-p.y,px)*cut(p.y-hem,px);
    rgb = mix(rgb,float3(.019,.061,.273),.91*under);
    rgb += iris*bloom(p.y-back,.034)*under*.69;
    if (p.y>-.25 && p.y<1.325 && abs(p.x)<1.269) {
        float h = p.y;
        float swing = h*.16*sin(3.22*h-.944*time) + .178*h*h;
        for (int i=-3;i<=3;++i) {
            float j = float(i);
            float a = 8.54*h-1.72*time+2.33*j;
            float end = 1.204-.123*abs(j)+.063*sin(j*3.63);
            float bias = j*(.202-.109*h)+swing;
            float x = p.x-bias-(.041+.049*h)*sin(a)-.019*cos(a*1.84);
            if (abs(x)>.196) continue;
            float fade = smoothstep(-.21,.069,h)*(1.-smoothstep(end-.19,end,h));
            float3 glow = mix(iris,frost,.53+.44*sin(j*1.161+a*.417));
            if (abs(i)==1) {
                float ribbon = .051+.032*sin(1.73*a);
                float alpha = fade*(1.-smoothstep(.37,.819,h));
                float3 cloth = mix(violet,cyan,.47+.43*sin(a*1.73+.87));
                rgb = mix(rgb,cloth,cut(abs(x)-ribbon,px)*.73*alpha);
                rgb += glow*cut(abs(x+.93*ribbon)-.009,px)*alpha*.39;
            }
            float bead = length(float2(x,(fract(1.87*h-time*.47+.383*j)-.5)*.539));
            float bright = bloom(fract(h*.69-time*.263+.055*j)-.5,.138);
            float width = .011+.004*cos(a)+.004*bright;
            rgb += glow*fade*(cut(abs(x)-width,px)*.572+bloom(x,.055)*.133)*(.92+.47*bright);
            rgb += frost*fade*bloom(bead,.024+.23*px)*(.52+.63*bright);
        }
    }

    if (dist<1.143 && p.y<.344) {
        float z = sqrt(saturate(1.-dot(q,q)));
        float n = saturate(-.63*q.x-.684*q.y+.31*z);
        float edge = meadowSquare(1.-z);
        float filigree = atan2(q.x,max(z,.017))+.032*sin(q.y*5.48-time*.871);
        float segment = abs(fract(filigree*2.22817)-.5);
        float d = (dist-1.)*height;
        float mask = cut(max(d,p.y-hem),px);
        float3 shade = mix(float3(.019,.038,.442),cyan,n*.994);
        shade += violet*(.345+.247*sin(q.x*4.-q.y*4.3));
        shade = mix(shade,frost,.73*edge);
        float rib = bloom(segment,.058+.43*px)*smoothstep(-.984,-.566,q.y);
        float veil = .692+.217*edge+.074*sin(16.1*dist+time);
        float shine = bloom(length((q+float2(.394,.704))*float2(.846,1.87)),.165);
        shade += iris*(.441*rib+.118*bloom(segment,.232));
        shade += frost*(.537*shine+.316*bloom(dist-.926,.042));
        rgb = mix(rgb,shade,veil*mask);
        float gloss = bloom(dist-.828,.023)*bloom(q.x+.414,.211)*(1.-smoothstep(-.58,-.41,q.y));
        rgb += frost*gloss*.51;
        float rim = cut(abs(d)-.011,px)*cut(p.y-hem,px);
        float lace = bloom(p.y-hem,.019+.46*px)*cut(abs(p.x)-radius,px);
        rgb += frost*(rim*.617+lace*.741);
        // A ray of light fractures into pearls at the lip.
        float beads = length(float2(segment*.364,p.y-hem+.067));
        rgb += frost*bloom(beads,.018+px*.55)*mask;
        float petals = abs(length(float2(abs(p.x)-.123,(p.y+.099)*1.4))-.115);
        rgb += heart*bloom(petals,.047)*mask*.423*pulse;
    }
    float center = length((p+float2(.0,.075))*float2(.819,1.23));
    rgb += heart*bloom(center,.174)*.637*pulse;
    rgb += candle*bloom(center,.051)*pulse;
    return rgb;
}

// The trail lives in one ground plane. Its height and the wind cross between
// the three models without restarting at a local origin.
static inline float3 trail(float3 rgb, float2 p, float travel, float px, ConcertView c) {
    float path = .622+.185*smoothstep(.03,.93,abs(travel));
    path += .179*sin(1.48*p.x+.372*sin(p.x*2.64))+.035*sin(3.7*p.x+.52);
    float d = p.y-path;
    float mask = 1.-smoothstep(.831,1.231,abs(travel));
    if (abs(d)>.641 || mask<.001) return rgb;
    float light = .59+.19*sin(p.x*1.947-c.t*.684);
    float pigment = concertWash(float2(p.x*3.37,d*16.));
    float scatter = smoothstep(.241,.866,pigment);
    float glow = bloom(d,.243)*(.271+scatter*.523);
    float dust = bloom(d+.056*pigment-.021,.064)*(.26+.64*scatter);
    rgb += mask*(glow*float3(.062,.075,.024)+dust*gold*.074)*light;

    float2 plot = float2(p.x*4.891-.69*d,p.y*6.63+p.x*.812);
    float2 seed = hash22(floor(plot)+15.236);
    if (seed.x<.489) return rgb;
    float2 place = hash22(floor(plot)+9.761);
    float2 dew = (fract(plot)-.174-.652*place)*float2(.207,.151);
    float twinkle = .52+.411*sin(c.t*(1.3+seed.x)+seed.y*61.);
    float fireflies = bloom(d,.231)*mask*twinkle*1.192;
    float grain = length(dew);
    float bead = .009+.009*seed.x+.211*px;
    rgb += (gold*bloom(grain,.046)*.148+candle*bloom(grain,bead))*fireflies;
    return rgb;
}

// At the front the blades cross the lower edge of a sleeper or the foot
// of the bronze pedestal. Their rims pick up the nearby lantern light.
static inline float3 tuft(float3 rgb, float2 p, float px, float depth, float trim, float3 lamp, ConcertView c) {
    float fringe = smoothstep(.08,.478,p.y)*(1.-smoothstep(.917,1.625,p.y));
    if (fringe<.002) return rgb;
    fringe *= smoothstep(trim-.14,trim+.052,p.y);
    float green = 1.-.629*c.night;
    float slope = .19*sin(1.78*p.x+.612)+.109*sin(4.716*p.x-.428);
    float patch = concertWash(float2(p.x*1.55,6.3));
    for (int layer=0;layer<3;++layer) {
        float i = float(layer);
        float plane = depth+.189*i-.06+slope*(1.-.337*i);
        float dy = plane-p.y;
        float bend = (.258-.285*i+.297*c.gust+.105*sin(p.x))*dy+.421*dy*dy;
        float freq = 8.61-1.736*i;
        float cell = (p.x-bend)*freq+1.72*i;
        float2 seed = hash22(float2(floor(cell),i+16.092));
        float h = (dy+.242*seed.x)/((.217+.53*seed.y)*(.614+.721*patch));
        if (h<0. || h>1.) continue;
        float x = fract(cell)-(.377+.202*seed.y+(.184-.259*seed.x)*h*h);
        float width = (.092+.238*seed.x)*sqrt(saturate(1.-h*h));
        float tip = smoothstep(.063,.472,h)*(1.-smoothstep(.866,1.,h));
        float mask = cut((abs(x)-width)/freq,px+.005*i)*tip*fringe;
        float3 leaf = mix(float3(.002,.017,.021),float3(.044,.166,.073),h*h*green*seed.x*(.29+.791*patch));
        leaf += float3(.012,.029,.009)*h*green*smoothstep(-.067,.185,x);
        float face = .102+.478*smoothstep(-.09,.192,x)*seed.y;
        leaf += lamp*face*h*h;
        rgb = mix(rgb,leaf,mask);
    }
    return rgb;
}

static inline float3 awakening(float3 rgb, float2 p, float time, float3 light, float px) {
    // Dust drawn into the moving air when the kite approaches.
    float2 field = (p+float2(.112*sin(3.*p.y+time),time*.451))*3.13;
    float2 seed = hash22(floor(field)+42.719);
    float2 local = (fract(field)-.219-.562*seed)*.319;
    float fade = bloom(abs(p.x)-.93,.323)*bloom(p.y+.196,.672);
    float lit = fade*(.63+.37*sin(time*4.2+seed.y*12.73));
    return rgb+lit*(spark(local,.014+.048*seed.x+.33*px,candle)+light*.22*bloom(length(local),.089));
}

// pad0 carries the destination under the finger. Zero leaves the entire
// miniature performance visible during export and hands-free playback.
static inline float3 passage(float3 rgb, ConcertView c, constant MeadowUniforms &u) {
    bool wide = c.aspect>1.;
    float centerY = wide ? .734 : .748;
    float unit = wide ? .08 : .09*c.aspect;
    float y = (c.uv.y-centerY)/unit;
    if (y< -1.69 || y>1.65) return rgb;
    float spacing = wide ? .38 : .30;
    float side = clamp(round((c.uv.x-.5)/spacing),-1.,1.);
    float x = (c.uv.x-.5-spacing*side)*c.aspect/unit;
    float px = c.px/unit;
    float focus = 1.-step(.4,abs(u._pad0-(side+2.)));
    float2 p = float2(x,y);
    float2 plane = float2((c.uv.x-.5)*c.aspect/unit,y);
    float travel = (c.uv.x-.5)/spacing;
    float envelope = 1.-smoothstep(1.227,1.631,max(abs(x),abs(y)));
    float3 tint = side<-.5 ? float3(.91,.642,.352) : side<.5 ? float3(.92,.542,.254) : float3(.27,.707,.75);
    float edge = bloom(x,1.021)*envelope;
    float h = side<-.5 ? .863 : side<.5 ? .583+.062*x : .952;
    float haze = edge*bloom(y,.863);
    rgb *= 1.-haze*.53;
    rgb += tint*haze*(.032+focus*.137);
    float3 lamp = tint*bloom(x,1.192)*envelope*(.48+1.22*focus);
    if (y>-.196) {
        rgb = trail(rgb,plane,travel,px,c);
        float flicker = .691+.139*sin(c.t*1.527+.92*side);
        float3 spill = lamp*bloom(y-h,.193);
        rgb += spill*.194*flicker;
        float foot = side<-.5 ? .561 : 1.116;
        float shadow = bloom(y-h-.031,.143)*bloom(x,foot)*envelope;
        rgb = mix(rgb,ink*.17,shadow*(side>.5 ? .34 : .978));
        if (side>.5) {
            float ripples = sin(62.*(y-h)+2.7*x*x+c.t*1.62);
            rgb += spill*(.067+.046*ripples);
        }
    }

    float2 offset = float2(0.,focus*.081);
    float zoom = mix(.84,1.056,focus);
    float2 local = (p+offset-float2(0.,h*(1.-zoom)))/zoom;
    if (abs(local.x)<1.55 && abs(local.y)<1.53) {
        float3 base = rgb;
        if (side<-.5) rgb = astrolabe(rgb,local,px/zoom,c.t,focus);
        else if (side<.5) rgb = engine(rgb,local,px/zoom,c.t,c.night,focus);
        else rgb = medusa(rgb,local,px/zoom,c.t,focus);
        float fade = smoothstep(-1.53,-1.337,local.y)*smoothstep(c.seat-.027,c.seat+.017,c.uv.y);
        // Cool the unlit side at dusk without muting the lamp or the stars.
        float3 tinting = float3(1.)+float3(.074,-.071,-.129)*c.late;
        tinting += float3(-.164,-.067,.053)*c.night+float3(.117,.179,.224)*c.gleam;
        float light = (1.-.139*c.night-.062*c.wet)*(1.-.078*saturate(y));
        // Patinated brass, lacquered spruce and sea glass share the light
        // of the valley. The moving score brings their original colour back.
        float grain = dot(rgb, float3(.245,.66,.095));
        float3 metal = side < -.5 ? float3(1.,.785,.493) :
                       side < .5 ? float3(.68,.83,.78) : float3(.475,.898,1.);
        float3 glaze = mix(rgb, grain * metal, .64) * .68;
        if (side == 0.) {
            float enamel = saturate((rgb.r - rgb.g) * 1.4);
            glaze = mix(glaze, float3(.059,.291,.285)*grain + float3(.014,.028,.024),
                        enamel*(1.-smoothstep(.23,.68,grain)));
        }
        float glint = smoothstep(.49,1.5,grain);
        // The model routines return the meadow unchanged outside their
        // silhouettes. Never apply patina to those background pixels.
        float matte = smoothstep(.004,.052,length(rgb-base));
        fade *= matte * (1.-smoothstep(1.24,1.522,max(abs(local.x),abs(local.y))));
        float3 burnished = mix(glaze, rgb * .81, glint);
        rgb = mix(base,mix(burnished,rgb,focus),fade*mix(light*tinting,float3(1.),focus));
    }
    float depth = 1.057-.132*edge*float(side==0.);
    float trim = (side<-.5 ? .847 : side<.5 ? .571 : .936)*edge;
    rgb = tuft(rgb,plane,px,depth,trim,lamp,c);
    if (focus>.01) rgb = mix(rgb,awakening(rgb,p,c.t,tint,px),envelope);
    return rgb;
}
} // namespace meadowPassage
