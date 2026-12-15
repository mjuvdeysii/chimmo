// Star Loom. All distances use the short side of the plate as one unit.
// The print, live instrument and film share the same camera and pigment curves.
struct LoomFrame {
    float2 resolution;
    float time;
    float energy;
    float4 light;    // x,y: last strike. z: impulse, w: opening
    float4 edition;  // barycentric weights for the three movements, train position
    float2 blink;
    float2 drift;
    float4 climate;  // soundscape index, intensity, chamber energy, pitch
};

static inline float3 pigment(float3 w, float3 jade, float3 apricot, float3 iris) {
    return w.x * jade + w.y * apricot + w.z * iris;
}

static inline float silk(float d, float r) {
    float q = d / r;
    return exp2(-q * q);
}

static inline float filament(float d, float width, float px) {
    return 1.0 - smoothstep(width - 0.56 * px, width + 0.68 * px, abs(d));
}

// Material responses shared by the four plates. Atmospheric layers are painted
// at their own depth, before the playable objects and etched line work.
namespace scorelight {
struct Air {
    float rain, brook, wind, storm, sea, fog;
    float music, pitch;
};

static inline Air read(float4 c) {
    int kind = int(c.x + .5);
    float a = sqrt(saturate(c.y));
    return {kind == 0 ? a : 0., kind == 1 ? a : 0., kind == 2 ? a : 0.,
            kind == 3 ? a : 0., kind == 4 ? a : 0., kind == 5 ? a : 0.,
            saturate(c.z)*a, saturate(c.w)};
}

// Distance is measured in units of the short side, so the reed-thin rain
// stays in proportion from a wide stage to a portrait print.
static inline float rain(float2 p, float t, float px) {
    float value = 0.;
    for (int i=0;i<2;++i) {
        float2 size = i==0 ? float2(56.,4.8) : float2(32.,3.2);
        float slant = i==0 ? .194 : .228;
        float2 q = float2(p.x+p.y*slant,p.y-(i==0?.61:1.02)*t)*size;
        q.y += fract(floor(q.x)*.75487766);
        float2 seed = hash22(floor(q)+float(i)*45.83);
        if(seed.y<.38) continue;
        float2 v = (fract(q)-float2(.22+.56*seed.x,.56+.31*seed.x))/size;
        float len = (.136+.33*seed.y)/size.y;
        float s = 1.+v.y/len;
        float edge = px*.46+.00056*seed.x;
        float streak = silk(v.x,edge)*smoothstep(.0,1.,s)*(1.-smoothstep(.97,1.01,s));
        float tip = silk(length(v),edge*1.45);
        value += (streak+.46*tip)*(.35+.59*seed.y);
    }
    return value;
}

// A drop impacting a plane. Age moves the ring out from the fixed point of contact.
static inline float impact(float2 p,float t,float px) {
    float2 q = p*float2(7.3,21.);
    q.x += fract(floor(q.y)*.61803399);
    float2 rnd = hash22(floor(q)+float2(21.,8.3));
    if (rnd.y < .53) return 0.;
    float phase = fract(t*(.57+.366*rnd.y)+8.6*rnd.x);
    float2 d = fract(q)-.5-.278*(float2(rnd.x,2.*rnd.y-1.)-.5);
    float r = length(d);
    float wave = r-.33*sqrt(phase);
    float light = silk(wave,.009+px*9.)+.41*silk(wave+.068,.013+px*5.);
    return light*smoothstep(0.,.083,phase)*(1.-smoothstep(.16,1.,phase));
}

// Long strands of caustics separate and rejoin around the current's centre.
static inline float braid(float2 p,float t,float px) {
    float n = sin(8.13*p.x-t*.86) + .47*cos(13.31*p.x+t*.67);
    float width = .036+.013*n;
    float v = p.y+.018*n+.007*cos(18.*p.x-t*1.21);
    float u = v/width;
    float core = silk(u,1.06);
    float ray = silk(v-width,.001+px)+.6*silk(v+.66*width,.0007+px);
    float fold = cos(4.11*u+1.43*n);
    float glint = silk(fold-.91,.102)*core;
    float glimmer = .63+.37*cos(16.2*p.x-3.14*t);
    return core*(.38+.19*fold)+(.53*ray+.83*glint)*glimmer;
}

// Wind sweeps three filaments through a single, finite brush stroke.
static inline float gust(float2 p,float t,float px,float offset) {
    float x = p.x-t*.17+offset;
    float lane = floor(x);
    float u = fract(x)-.5;
    float seed = hash12(float2(lane,offset+12.));
    float flow = p.y+(.036+.015*seed)*sin(5.13*p.x-t*.427+offset);
    float arc = (.045+.027*seed)*sin(6.28*u+2.6*seed);
    float d = flow+arc+.011*sin(u*9.36);
    float taper = 1.-smoothstep(.06,.495,abs(u));
    float hair = silk(d,px*.78+.00123*taper);
    float trail = silk(d-.22*arc,.001+px*.62)+.55*silk(d+.16*arc,px*.87);
    return (.67*hair+.29*trail+.176*silk(d,.019))*taper;
}

// The warm part of a thunderbank rolls slowly behind opaque cloud.
static inline float2 bank(float2 p,float t) {
    float2 q = float2(p.x*2.63-t*.046,p.y*6.31);
    float f = fbm3(q+float2(.0,.06*t));
    float d = p.y+.049*sin(p.x*6.77+t*.21)+.327*(f-.5)+.012*cos(p.x*28.-.29*t);
    float light = .33+.62*silk(p.x-.26*sin(.29*t),.368);
    float ember = light*(.65*silk(d,.077)+.35*silk(d,.007));
    return float2(1.-smoothstep(-.12,.034,d),ember);
}

// Alternate laps of a receding swell expose narrow, pearly crests.
static inline float swell(float2 p,float t,float px) {
    float phase = p.y*10.6-.32*t+.215*sin(12.1*p.x-t*.71+p.y*8.)
                +.073*sin(32.*p.x+1.04*t+11.3*p.y)+.089*cos(19.*p.x-11.7*p.y);
    float k = (fract(phase)-.5)/10.6;
    float lace = .53+.47*cos(28.*p.x+3.15*sin(phase*2.)+t);
    return silk(k,.021)*.36 + silk(k,.00164+px*.53)*(.25+.64*lace)
        + silk(k+.009,.001+px)*.31;
}

static inline float mist(float2 p,float t) {
    float n = fbm2(float2(p.x*2.57-t*.056,p.y*6.14));
    float v = p.y+.035*sin(5.7*p.x+t*.135)+.167*(n-.5);
    return (.8+.36*n)*(.64*silk(v,.091)+.21*silk(v+.078,.026)+.29*silk(v-.033,.012));
}
}

static inline float3 loomSky(float2 uv, float2 metric, float px, constant LoomFrame &f) {
    float3 w = f.edition.xyz;
    float t = f.time;
    float x = uv.x, y = uv.y;
    float3 ink = pigment(w, float3(.025,.069,.156), float3(.087,.069,.193), float3(.034,.042,.135));
    float3 middle = pigment(w, float3(.066,.37,.455), float3(.513,.299,.488), float3(.205,.244,.525));
    float3 jade = pigment(w, float3(.37,.78,.743), float3(.995,.57,.464), float3(.393,.705,.922));
    float3 sun = pigment(w, float3(1.,.805,.555), float3(1.,.863,.576), float3(.96,.73,.845));
    scorelight::Air air = scorelight::read(f.climate);
    middle = mix(middle,float3(.133,.273,.436),air.rain*.88);
    middle = mix(middle,float3(.092,.415,.366),air.brook*.79);
    middle = mix(middle,float3(.39,.315,.481),air.wind*.83);
    middle = mix(middle,float3(.118,.069,.233),air.storm);
    middle = mix(middle,float3(.071,.22,.493),air.sea*.86);
    jade = mix(jade,float3(.31,.509,.641),air.rain*.83);
    jade = mix(jade,float3(.43,.869,.649),air.brook*.7);
    jade = mix(jade,float3(.979,.541,.41),air.wind*.84);
    jade = mix(jade,float3(.459,.279,.444),air.storm*.95);
    jade = mix(jade,float3(.217,.653,.867),air.sea*.9);
    jade = mix(jade,float3(.799,.774,.765),air.fog*.84);
    sun = mix(sun,float3(.828,.425,.351),air.storm);
    float3 light = float3(1.,.892,.668);
    float2 moon = float2(.54 - .14*w.y + .044*w.z, .319 + .015*w.y);
    float2 p = (uv - moon)*metric - f.drift;
    float r = length(p);
    float radius = min(.237, metric.y*.161) * (.965 + .035*f.light.w);
    float g = y + .019*sin(6.*x + 1.3) + .013*p.x;
    float3 sky = mix(ink, middle, smoothstep(.012,.44,g));
    sky = mix(sky, jade, smoothstep(.276,.551,g));
    sky = mix(sky, sun, smoothstep(.45,.598,g)*.896);
    float haze = silk(r - radius, .164);
    sky += (1.-sky)*(.28*jade*haze + sun*.27*silk(x-.38,.3)*smoothstep(.34,.57,y));

    // High, wind-folded veils. The lowest curl traces the leading edge of the aurora.
    if (y < .485) {
        float a = x + .051*sin(8.*y + t*.09) - y*.36;
        float v = .204 + .112*sin(a*4.86+1.25+t*.09) + .029*sin(a*11.-t*.126) - y;
        float veil = (.46 + .35*sin(21.*a + t*.21) + .18*sin(44.*a + t*.55));
        float curtain = smoothstep(-.008,.013,v)*exp(-abs(v)*16.) + .18*silk(v,.005);
        sky += jade*veil*curtain*(.15+.22*w.z+.09*f.energy)*smoothstep(.015,.1,y);
        for (int i=0; i<2; ++i) {
            float n = i==0 ? 13. : 32.;
            float2 grid = uv*metric*n;
            float2 id = floor(grid)+float(i)*38.;
            float2 seed = hash22(id);
            float2 d = (fract(grid)-.20-.60*seed)/n;
            float mag = hash12(id+17.);
            float size = (.36+mag*mag*.50)*px + (i==0?.00066:.00018);
            float core = silk(length(d),size) * (.48+.3*sin(t*(.32+seed.y)+mag*67.));
            if (i==0 && mag>.81) {
                core += silk(length(d), .008)*.18;
                core += .43*silk(d.x,px*.46)*silk(d.y,.009) + .35*silk(d.y,px*.49)*silk(d.x,.006);
            }
            sky += mix(light,float3(.59,.94,1.),seed.x)*core*mag*(i==0?.94:.53)*(1.-smoothstep(.22,.48,y));
        }
    }

    // The atmospheric score passes behind the planet and its brass circles.
    float2 zenith = float2((x-.5)*metric.x,(y-.244)*metric.y);
    float dusk = smoothstep(.04,.132,y);
    if (air.storm>0.) {
        float2 front = scorelight::bank(zenith,t);
        sky = mix(sky,float3(.094,.064,.191),.83*front.x*air.storm*dusk);
        sky += sun*.65*front.y*air.storm*dusk;
    }
    if (air.brook>0.) {
        float flow = scorelight::braid(float2(zenith.x,zenith.y+.35*zenith.x),t,px);
        sky += float3(.252,.973,.649)*flow*air.brook*.58*dusk;
    }
    if (air.wind>0.) {
        float gold = scorelight::gust(zenith,t,px,.2)+scorelight::gust(zenith+.117,t,px,.54);
        sky += light*gold*air.wind*.72*dusk;
    }
    if (air.fog>0.) {
        float vapor = scorelight::mist(zenith,t);
        sky = mix(sky,float3(.86,.76,.709),.51*vapor*air.fog*dusk);
    }

    // Ecliptic, lapidary ticks and the luminous pole. Distances are isotropic.
    float a = -.365 + .68*w.y - .128*w.z + .018*sin(t*.12);
    float2 dir = float2(cos(a),sin(a));
    float2 q = float2(dot(p,dir),dot(p,float2(-dir.y,dir.x)));
    float R = r/radius;
    float halo = silk(R-1.,.045)*.16 + silk(R-1.,.21)*.12;
    sky += sun*halo*(.84 + f.energy*.6 + air.music*.29);
    if (R>1.05 && R<1.32) {
        float angle = atan2(q.y,q.x);
        float clock = abs(fract(angle*22.91831+.5)-.5);
        float tick = 1.-smoothstep(.012,.074,clock);
        float radial = filament(r-1.175*radius,.32*px,px);
        float line = radial*.43 + .26*tick*filament(R-1.203,.014,px/radius);
        sky += light*line*smoothstep(.12,.72,abs(q.y/radius));
    }

    // A pearl planet seen through a thin atmosphere. Bands follow its surface normal.
    if (r<radius+px) {
        float2 h = q/radius;
        float z = sqrt(max(0.,1.-dot(h,h)));
        float3 normal = float3(h,z);
        float3 l = normalize(float3(-.54,-.77,.275));
        float incident = dot(normal,l);
        float roll = h.y + z*.246;
        float folds = fbm3(float2(h.x*2.6-t*.018+z,roll*8.2+t*.024));
        float band = roll + .094*(folds-.5) + .024*sin(h.x*6.+roll*5.-t*.06);
        float ribbon = .40*sin(24.*band) + .15*sin(91.*band+.25) + .43*sin(8.*band+1.2);
        float3 core = mix(ink,middle,.57+.25*z);
        float3 turquoise = pigment(w,float3(.37,.79,.76),float3(.947,.58,.476),float3(.531,.682,.988));
        float3 milk = mix(float3(1.,.951,.787),float3(.901,.94,1.),w.z);
        float lit = incident + (folds-.5)*.235 + ribbon*.062;
        float3 globe = mix(core,turquoise,smoothstep(-.44,.46,lit));
        globe = mix(globe,milk,smoothstep(.04,.92,lit));
        globe += (.038*ribbon + .115*(folds-.5))*(1.-abs(incident));
        float glaze = pow(1.-z,2.4);
        globe = mix(globe,mix(jade,milk,smoothstep(-.36,.76,incident)),.81*glaze);
        globe = mix(globe,sky,.18*smoothstep(-.1,1.,h.y));
        globe += light*.24*silk(R-1.,.016);
        sky = mix(sky,globe,1.-smoothstep(radius-px*.72,radius+px*.72,r));
    }

    // Front and back of the same tilted ring system, with one pearl in transit.
    float ringWidth = radius*1.99;
    float tilt = .237 + .065*w.z;
    float2 e = float2(q.x,q.y/tilt);
    float len = length(e);
    float E = len/ringWidth;
    float aa = px * mix(1.,1./tilt,abs(e.y)/max(len,.001));
    float face = max(smoothstep(-px,px,q.y),smoothstep(radius-px,radius+px,r));
    if (E < 1.295 && face>0.) {
        float dust = smoothstep(.69,.99,E)*(1.-smoothstep(.996,1.003,E));
        float gold = filament(len-ringWidth,aa*.45,aa);
        gold += .49*filament(len-ringWidth*.914,aa*.31,aa);
        gold += .51*filament(len-ringWidth*.744,aa*.31,aa);
        gold += .35*filament(len-ringWidth*1.20,aa*.38,aa);
        float sheen = .5+.5*sin(E*176.);
        float flare = silk(E-.985,.04);
        float3 ringColor = mix(light,mix(jade,float3(1.),.5),smoothstep(.7,.96,E)*.47);
        sky = mix(sky,ringColor,saturate((gold*.92 + dust*(.185+sheen*.105) + flare*.36)*face));
        sky += sun*.09*silk(E-.94,.19)*face;
    }
    float phase = .65-t*.063 + w.y*1.68;
    float2 sat = q-ringWidth*float2(cos(phase),tilt*sin(phase));
    if (cos(phase)>.56 || cos(phase)<-.56 || sin(phase)>0. || R>1.) {
        float dist = length(sat);
        float s = radius*.072;
        sky += sun*.34*silk(dist,2.1*s);
        float3 bead = mix(middle,light,smoothstep(-s,s,-sat.y-sat.x*.53+s*.52));
        sky = mix(sky,bead,1.-smoothstep(s-px,s+px,dist));
    }
    // Wisps that clear the middle of the composition for the hand-drawn score.
    if (y>.294) {
        float2 st = float2(x*4.+t*.009,y*24.);
        st.x += air.wind*.176*sin(.46*t);
        float edge = .482+.042*sin(x*3.+.18)-.09*abs(x-.5);
        float n = fbm3(st*float2(1.25,.56));
        float billow = fbm3(st*2.37+float2(n,.21));
        float d = y-edge+.145*(n-.5)+.045*(billow-.5);
        float alpha = smoothstep(-.004,.003,d)*(1.-smoothstep(.01,.108,d));
        float3 whisper = mix(sun,mix(middle,jade,.32),smoothstep(.0,.056,d+.05*(billow-.5)));
        sky = mix(sky,whisper,alpha*.82);
        sky += light*.125*silk(d-.002,.005);
        sky += sun*.24*silk(d+.029,.004)*smoothstep(.39,.62,n);
    }
    return sky;
}

// The viaduct and its reflection are evaluated in one folded coordinate system.
static inline float3 loomValley(float2 uv, float2 metric, float px, float3 color, constant LoomFrame &f) {
    float3 w = f.edition.xyz;
    float t = f.time;
    float3 gold = float3(1.,.78,.43);
    float3 mist = pigment(w,float3(.92,.82,.62),float3(1.,.84,.638),float3(.91,.73,.835));
    float3 far = pigment(w,float3(.256,.515,.541),float3(.604,.327,.39),float3(.355,.373,.663));
    float3 lake = pigment(w,float3(.066,.277,.331),float3(.222,.138,.291),float3(.09,.135,.36));
    scorelight::Air air = scorelight::read(f.climate);
    far = mix(far,float3(.216,.318,.479),.62*air.rain);
    lake = mix(lake,float3(.068,.156,.291),air.rain);
    lake = mix(lake,float3(.055,.351,.308),air.brook);
    lake = mix(lake,float3(.061,.188,.425),air.sea);
    far = mix(far,float3(.315,.186,.372),.76*air.storm);
    mist = mix(mist,float3(.835,.495,.544),.88*air.storm);
    lake = mix(lake,float3(.124,.083,.227),air.storm);
    float3 shade = lake*.45;
    float x = uv.x;
    float horizon = .602;
    float water = uv.y-horizon;
    float y = horizon-abs(water);
    float ripple = 0.;
    if (water>0.) {
        float depth = 1./(.068+water);
        float2 flow = float2(x*depth*2.2-t*.176, depth*2.44+t*.62);
        ripple = gradNoise2D(flow) + gradNoise2D(flow*2.53)*.43-.715;
        ripple += air.sea*.31*sin(x*23.+water*74.-t*1.26);
        y += ripple*(.012+.41*water);
        x += ripple*(.014+.37*water);
        color = mix(mist,lake,smoothstep(.0,.155,water));
    }
    float aa = px/metric.y;
    float X = (x-.5)*metric.x;
    float distant = .521 + .039*sin(6.7*X+1.12) + .023*sin(13.4*X-.3)
                   + .083*(fbm3(float2(X*8.4,1.56))-.5);
    float facet = fbm2(float2(X*14.+y*28., y*23.));
    float3 lit = mix(far,mist,.225+smoothstep(.49,.633,y)*.61+.35*(facet-.5));
    lit += .044*silk(y-distant,.002);
    color = mix(color,lit,smoothstep(distant-aa,distant+aa,y));
    float shoulder = .562+.028*sin(X*8.+.56)+.016*sin(X*22.) + .055*(fbm2(float2(X*12.,7.45))-.5);
    float3 slope = mix(far,mist,.61*smoothstep(.53,.619,y));
    color = mix(color,slope,smoothstep(shoulder-aa,shoulder+aa,y));
    // Warm windows, layered vaults and narrow piers.
    float deck = .555-.011*X;
    float2 local = float2(X,(y-deck)*metric.y);
    float span = min(.117,metric.y*.084);
    if (local.y>-.095 && local.y<.19) {
        float sx = (fract(local.x/span+.5)-.5)*span;
        float height = span*.54;
        float arch = length(float2(sx,min(0.,local.y-height)))-span*.424;
        float pier = max(arch, .001-abs(abs(sx)-span*.5));
        float3 stone = mix(shade, far,.22 + smoothstep(-.025,.16,local.y)*.64);
        stone += float3(.092,.064,.041)*smoothstep(-.012,.04,sx)*silk(arch,.009);
        stone += .06*filament(pier,.0035,px);
        stone += .12*filament(local.y-.006,.0011,px);
        float opacity = smoothstep(-px,px,local.y)*smoothstep(-px,px,pier);
        color = mix(color,stone,opacity);
        color = mix(color,shade,filament(local.y,.0029,px));
        float lamp = length(float2(abs(sx)-span*.5,local.y+.004));
        color += gold*(.28*silk(lamp,.009)+.81*silk(lamp,.0022));

        float front = f.edition.w*metric.x;
        float trainX = front-X;
        float car = span*.72;
        float trainY = local.y+car*.133;
        if (trainX>=0. && trainX<car*4.) {
            float place = fract(trainX/car);
            float roof = abs(trainY)-car*.114;
            float margin = (abs(place-.5)-.478)*car;
            float box = max(roof,margin);
            color = mix(color,mix(shade,float3(.66,.19,.117),.61),1.-smoothstep(-px,px,box));
            color = mix(color,shade,filament(trainY+car*.102,.00145,px));
            float windows = filament(trainY,car*.046,px)*filament(fract(place*6.)-.5,.28,px/car*6.);
            color = mix(color,float3(1.,.919,.648),.98*windows);
            color += gold*.23*silk(roof,.008);
        }
        float headlight = length(float2(trainX,trainY));
        color += gold*(.49*silk(headlight,.017)+.77*silk(headlight,.0045));
        color += gold*.12*silk(trainY,.012)*silk(trainX+.019,.048);
    }
    // Near shore. Stacks of spires and cypress trees frame the bridge.
    float bank = .618 - .156*abs(x-.46) + .028*sin(X*11.+2.)
                 + .041*(gradNoise2D(float2(X*17.,3.2))-.48);
    float cluster = smoothstep(.15,.45,abs(x-.44));
    float cell = X*84.;
    float seed = hash12(float2(floor(cell),56.));
    float leaf = (1.-smoothstep(.025,.42,abs(fract(cell)-.5)))*(.022*seed+.005)*cluster;
    float3 bankColor = mix(lake*.61,far*.94,smoothstep(-.042,.096,y-bank));
    // Tiny domed station at the western end of the viaduct and its mirrored lantern.
    float2 station = float2((x-.123)*metric.x,(y-.524)*metric.y);
    if (abs(station.x)<.069 && abs(station.y)<.112) {
        float scale = min(1.,metric.y*.663);
        float2 b = station/scale;
        float edge = px/scale;
        float dome = length(float2(b.x,min(b.y,0.)))-.026;
        float tower = max(abs(b.x)-.021,-b.y);
        float body = min(max(dome,b.y),tower);
        float cap = max(abs(b.x)-.004,abs(b.y+.027)-.009);
        float needle = max(abs(b.x)-.001,abs(b.y+.044)-.012);
        float3 stone = mix(shade,far,.22+.28*smoothstep(-.022,.02,b.x));
        float cut = smoothstep(edge,-edge,min(body,min(cap,needle)));
        color = mix(color,stone,cut);
        color += gold*filament(dome,edge*.61,edge)*.42*smoothstep(-.023,.009,b.x)*step(b.y,0.);
        color += gold*filament(b.y,.001,edge)*step(abs(b.x),.03)*.59;
        float win = filament(fract(b.x*88.+.5)-.5,.174,edge*88.)*filament(b.y-.011,.005,edge)*step(abs(b.x),.018);
        float beacon = length(b+float2(0.,.034));
        color += gold*(.72*win+silk(beacon,.013)*.61+silk(beacon,.003)*.8);
    }
    color = mix(color,bankColor,smoothstep(bank-leaf-aa,bank-leaf+aa,y));
    float2 homes = float2(X*82., y*94.*metric.y);
    float2 lights = hash22(floor(homes));
    float town = smoothstep(.58,.86,lights.x)*silk(y-bank-.016,.014)*cluster;
    color += gold*town*silk(length(fract(homes)-.28-.38*lights),.148)*.91;
    color = mix(color,mist,.19*silk(y-horizon,.008));
    if (water>0.) {
        color = mix(color,lake,.22+.77*smoothstep(.0,.154,water));
        float path = silk(x-.43+.12*ripple,.086+water*.74);
        color += gold*(.22+smoothstep(.082,.362,ripple)*.65)*path;
        color += mist*(.07+.34*path)*ripple;
        float2 plane = float2((uv.x-.5)*metric.x,water*metric.y);
        float edge = smoothstep(.0,.014,water);
        if (air.rain>0.) {
            float ring = scorelight::impact(plane,t,px);
            color += float3(.587,.758,.878)*ring*edge*air.rain;
        }
        if (air.sea>0.) {
            float lip = scorelight::swell(plane+float2(0.,ripple*.012),t,px);
            color += float3(.277,.597,.672)*lip*edge*air.sea;
        }
        if (air.brook>0.) {
            float d = plane.x+.29+.173*sin(11.*plane.y)+.041*ripple;
            color += float3(.421,.961,.69)*scorelight::braid(float2(plane.y,d),t,px)*edge*air.brook;
        }
    }
    if (air.fog>0.) {
        float veil = scorelight::mist(float2((uv.x-.5)*metric.x,water*metric.y),t);
        color = mix(color,float3(.885,.836,.778),.72*air.fog*veil*smoothstep(.39,.48,uv.y));
    }
    return color;
}

static inline float hillside(float x) {
    return .756-.054*cos((x-.698)*5.75)-.041*x;
}

static inline float3 loomHillside(float2 uv,float2 metric,float px,float3 col,constant LoomFrame &f) {
    float3 w = f.edition.xyz;
    float t = f.time;
    float3 grass = pigment(w,float3(.085,.317,.301),float3(.315,.221,.316),float3(.135,.247,.435));
    float3 tips = pigment(w,float3(.663,.817,.477),float3(.942,.548,.363),float3(.493,.747,.989));
    float3 warm = float3(1.,.773,.421);
    float hill = hillside(uv.x);
    float v = (uv.y-hill)*metric.y;
    float unit = min(.149,.091*metric.y);
    float alignX = mix(.662,.706,smoothstep(1.,1.6,metric.x));
    float x = (uv.x-alignX)*metric.x;
    float2 seat = float2(alignX,hillside(alignX)+unit*.125/metric.y);
    float height = (uv.y-seat.y)*metric.y;
    float2 anchor = float2(unit*.621/metric.x,0.);
    float ink = smoothstep(.0,.27,v);
    v = mix(height+.015,v,smoothstep(unit,unit*2.1,abs(x)));
    float3 midnight = float3(.017,.057,.092);
    if (v > -.02) {
        float edge = .013*(gradNoise2D(float2(uv.x*64.,4.4))-.5);
        float2 turf = float2(x*24.+v*7.,v*46.);
        float n = fbm2(turf+v*4.);
        float3 ground = mix(grass,midnight,saturate(.12+ink*.82+(n-.5)*.58));
        ground += tips*.24*silk(v,.014);
        float sh = length(float2((abs(x)-unit*.65)*1.9,height*9.))/unit;
        ground *= 1.-.87*silk(sh,.85);
        col = mix(col,ground,smoothstep(edge-px,edge+px,v));
    }
    if (abs(height)<unit*1.2 && abs(x)<unit*1.78) {
        for (int j=0;j<2;++j) {
            bool mie = j==1;
            float scale = mie?.968:1.03;
            float2 center = seat + (mie?-anchor:anchor);
            center.y -= (mie?.246:.278)*unit*scale/metric.y;
            float2 light = float2(.412+f.light.x*.24,.367);
            float4 figure = raymarchCharacter(
                mie,uv,center,unit*scale/metric.y,metric.x/metric.y,
                sin(t*(mie?1.78:1.59))*.61+f.light.z*.38,mie?f.blink.x:f.blink.y,
                light,.26,.0,.0,float3(.081,.19,.34),float3(.73,.634,.51),
                float3(.928,.851,.745),float3(.75,.634,.48),grass*.43,0.);
            float3 porcelain = linearToSrgb(filmicToneMap(figure.rgb));
            col = mix(col,porcelain,figure.a);
        }
    }
    // Several depths of narrow stems, little brass seed heads and fireflies.
    if (v>-.15 && v<.33) {
        scorelight::Air air = scorelight::read(f.climate);
        float breeze = air.wind*(.27+.223*sin(x*7.-t*2.09));
        float cover = smoothstep(unit*.93,unit*1.94,abs(x));
        for (int i=0;i<3;++i) {
            float layer = float(i);
            float freq = 126.-layer*30.;
            float wind = sin(x*14.+1.55*t+layer)*.14-.26+breeze;
            float s = (x+wind*v)*freq + 26.*layer;
            float2 seed = hash22(float2(floor(s),9.21+layer));
            float root = .054+.056*layer+.045*seed.x;
            float len = (.016+seed.y*.096)*cover+.034;
            float h = (root-v)/len;
            float d = (fract(s)-.5)/freq;
            float thickness = (.0014+.00052*layer)*(1.-.83*saturate(h));
            float blade = filament(d,thickness,px)*smoothstep(.0,.4,h)*(1.-smoothstep(.91,1.,h));
            float3 stem = mix(grass*.51,tips,(.15+.66*seed.x)*saturate(h*h));
            col = mix(col,stem,blade*(.73-.13*layer));
            if (seed.y>.53) {
                float flower = length(float2(d,(h-1.)*len*.61));
                float3 petal = mix(warm,float3(1.,.94,.772),seed.x);
                col = mix(col,petal,filament(flower,.00165+seed.y*.0011,px)*.93);
                col += warm*silk(flower,.009)*.13;
            }
        }
        float2 seeds = float2(x*9.,v*11.);
        float2 rand = hash22(floor(seeds));
        float2 mote = fract(seeds)-.5-.49*(rand-.5)-.136*sin(rand*45.+t*.86);
        float power = (.57+.43*cos(t*1.81+rand.x*62.))*smoothstep(.0,.34,rand.y);
        col += warm*power*(silk(length(mote),.026)*.9+silk(length(mote),.124)*.24);
    }
    return mix(col,midnight,smoothstep(.731,.912,uv.y)*.98);
}

fragment float4 starLoomFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    float2 uv = in.uv;
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    float px = 1./side;
    float3 col = float3(0.);
    if (uv.y < .604) col = loomSky(uv,metric,px,f);
    if (uv.y > .39 && uv.y < hillside(uv.x)+.076) col = loomValley(uv,metric,px,col,f);
    scorelight::Air air = scorelight::read(f.climate);
    if (air.rain>0. && uv.y<.64) {
        float dash = scorelight::rain(uv*metric,f.time,px);
        float opacity = smoothstep(.05,.147,uv.y)*(1.-smoothstep(.57,.64,uv.y));
        col = mix(col,float3(.811,.915,1.),dash*opacity*air.rain*.517);
    }
    if (uv.y > .49) col = loomHillside(uv,metric,px,col,f);
    // Each movement has a different airborne material and speed.
    if (f.edition.x>.002 && uv.y<.45) {
        float phase = fract(.067*f.time+.75);
        float2 origin = float2(1.16-.99*phase,.048+.345*phase);
        float2 ray = (uv-origin)*metric;
        float2 axis = normalize(float2(.99,-.345)*metric);
        float v = dot(ray,axis), u = dot(ray,float2(-axis.y,axis.x));
        float plume = silk(u,.0013+px*.32)*exp(-max(v,0.)*17.)*smoothstep(-.001,.004,v);
        float streak = (plume*.8+silk(length(ray),.004)*.9+silk(length(ray),.017)*.18);
        col += float3(.86,.97,1.)*streak*f.edition.x*silk(phase-.33,.15);
    }
    if (f.edition.y+f.edition.z>.002 && uv.y<.84) {
        float t = f.time;
        for (int i=0; i<2; ++i) {
            float2 g = (uv*metric - float2(-.014,.044)*t)*(i==0?4.2:7.8);
            float2 id = floor(g);
            float2 rand = hash22(id+float2(5.,31.));
            float2 center = .22+rand*.56+sin(28.*rand+t*(.5+rand.x))*.15;
            float2 d = (fract(g)-center)/(i==0?4.2:7.8);
            float r = .00165+.00155*rand.y;
            float snow = silk(length(d),r)*.88 + silk(length(d),r*2.3)*.15;
            float a = t*1.22+rand.y*16.;
            float2 leaf = float2(dot(d,float2(cos(a),sin(a))),dot(d,float2(-sin(a),cos(a))));
            leaf.y += 38.*leaf.x*leaf.x;
            float petal = 1.-smoothstep(.005-px,.005+px,length(leaf*float2(.72,1.45+.88*cos(a))));
            float fade = smoothstep(.49,.74,rand.x)*smoothstep(.84,.671,uv.y);
            float3 pigment = mix(float3(1.,.569,.505),float3(1.,.882,.704),rand.y);
            col = mix(col,pigment,petal*f.edition.y*fade*.82);
            col += float3(.82,.934,1.)*snow*f.edition.z*fade*.76;
        }
    }
    // Subtle warm light from the most recent note crosses the valley.
    float2 impact = (uv-f.light.xy)*metric;
    col += float3(.172,.126,.066)*f.light.z*silk(length(impact),.28);
    col *= 1.-.129*dot(uv-.5,uv-.5);
    col = col/(max(0.,col-.88)*.91+1.);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}

// One oriented quad per span, one per pearl. Work scales with the illuminated area.
struct LoomMark { float4 ends; float4 state; };
struct LoomInk {
    float4 position [[position]];
    float2 point;
    float4 state [[flat]];
    float span [[flat]];
    float pixel [[flat]];
};

vertex LoomInk loomInkVertex(uint v [[vertex_id]], uint i [[instance_id]],
                             constant LoomFrame &f [[buffer(0)]], const device LoomMark *marks [[buffer(1)]]) {
    const float2 corners[6] = {{0,-1},{0,1},{1,1},{0,-1},{1,1},{1,-1}};
    LoomMark mark = marks[i];
    float side = min(f.resolution.x,f.resolution.y);
    float2 metric = f.resolution/side;
    float2 edge = (mark.ends.zw-mark.ends.xy)*metric;
    float span = length(edge);
    bool dot = mark.state.x>0.;
    float2 axis = dot || span<.00001 ? float2(1.,0.) : edge/span;
    float radius = .041+.068*mark.state.z;
    if (mark.state.z>.012) radius = max(radius, .097-.078*mark.state.z);
    float width = mark.state.x>2.5 ? max(.085,mark.state.w*5.) : (mark.state.x>1.5 ? .085 : (dot ? radius : .012));
    float2 p = corners[v]*float2(span+width*2.,width)-float2(width,0.);
    float2 uv = mark.ends.xy+(axis*p.x+float2(-axis.y,axis.x)*p.y)/metric;
    LoomInk out;
    out.position = float4(uv.x*2.-1.,1.-uv.y*2.,0.,1.);
    out.point = p;
    out.state = mark.state;
    out.span = span;
    out.pixel = 1./side;
    return out;
}

fragment float4 loomInkFragment(LoomInk in [[stage_in]]) {
    float2 p = in.point;
    float k = in.state.z;
    float px = in.pixel;
    float3 honey = float3(1.,.679,.243);
    float3 pearl = float3(1.,.979,.839);
    float3 ink = float3(.027,.147,.221);
    float alpha;
    float3 rgb;
    if (in.state.x<.5) {
        float s = saturate(p.x/max(in.span,.0001));
        // A slight gravitational bow keeps the thread taut between neighbouring stars.
        float curve = sin(s*3.141593)*min(in.span*.035,.005);
        float d = length(float2(p.x-s*in.span,p.y-curve));
        float hair = filament(d,.00091+px*.21,px);
        float gleam = silk(d,.0045);
        alpha = .26*gleam+.72*hair;
        rgb = mix(ink,mix(honey,pearl,.65+.35*k),hair);
    } else {
        float d = length(p);
        float r = (.0048+.0035*in.state.w)+.007*k;
        float spikes = silk(p.x,.00081+px*.3)*silk(p.y,r*2.9)
                     + silk(p.y,.00074+px*.25)*silk(p.x,r*2.1);
        float gleam = silk(d,r*2.43);
        float core = 1.-smoothstep(r-px,r+px,d);
        float wave = k>.012 ? filament(d-(.012+.078*(1.-k)),.00084,px)*k : 0.;
        float corona = filament(d-r*1.48,.001,px);
        alpha = saturate(gleam*.48 + core + spikes*.88 + wave*.74 + corona*.82);
        rgb = mix(honey,ink,corona*.88);
        rgb = mix(rgb,pearl,saturate(core+spikes+wave));
    }
    return float4(rgb,alpha*in.state.y);
}

#include "CelestialAtlas.h"
#include "PaperRail.h"
#include "GlassReef.h"

#include "WindScore.h"

#include "StarTransition.h"
