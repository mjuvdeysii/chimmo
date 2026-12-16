// A hinged brass astrolabe above a gilded mineral landscape.
// Use screen-space distance for the fine divisions, body-space distance for the enamel.
static inline float atlasRule(float d, float px) {
    return 1. - smoothstep(.07*px, 1.09*px, abs(d));
}

static inline float atlasMark(float angle, float count, float radius) {
    return abs(fract(angle*count+.5)-.5)*6.2831853*radius/count;
}

// A pleated silk aurora. Horizontal harmonics are shared by the coloured
// curtain and the bright hem, so both move with the same advancing fold.
static inline float3 atlasCurtain(float2 p, float t, float sheet, float2 chord, float px) {
    float phase = t*.084+.32*sheet;
    float x = p.x+.22*sin(phase);
    float s = sin(x*1.39-.28+phase);
    float crease = .35*sin(x*5.67+phase*1.42)+.21*sin(x*12.43-phase);
    float base = -.994+.231*s+.114*sin(3.21*x+.62*phase)+.044*crease;
    float3 mint = float3(.193,.627,.593);
    float3 lilac = float3(.365,.392,.598);
    float3 copper = float3(.94,.518,.284);
    float3 silkLight = mix(mint,lilac,.49+.47*sin(1.7*x+phase));
    silkLight = mix(silkLight,copper,chord.x*.72);
    silkLight = mix(silkLight,float3(.31,.57,1.),chord.y*.73);
    float3 c = 0.;
    for(int i=0;i<2;++i) {
        float h = float(i);
        float y = base-p.y-.128*h+.093*h*sin(2.93*x+.82*t*.21);
        float cove = x+.17*y+.17*crease*(.5+y);
        float wisps = .56+.25*sin(cove*42.+t*.45)+.19*cos(cove*79.-t*.29);
        float density = (.47+.34*s+.17*cos(5.32*cove+phase))*(1.-.27*h);
        float water = silk(y,.127+.28*wisps)*smoothstep(-.07,.056,y);
        float ridge = silk(y,.019+px)+.22*silk(y,.064);
        c += mix(silkLight,lilac,.37*h)*density*(ridge*.42+water*(.51+.44*wisps));
        c += float3(.68,.95,.91)*silk(y,px*1.24)*density*.27;
    }
    return c;
}

// Eight little facets carry the same phrase through all three places.
// The five silk threads drift with the air or water behind the subjects.
// A note sends two glints out from its horizontal position.
namespace scorelight {
static inline float3 cantabile(float3 sky, float2 uv, float aspect, float px, float t,
                              float3 gilt, float3 pearl, float4 note, float tide, float phrase) {
    float unit = min(1.,aspect);
    float y = (uv.y-.151)/unit;
    if (abs(y)>.092) return sky;
    float x = (uv.x-.5)*aspect/unit;
    float sway = sin(5.32*x+.191*t);
    float drift = sin(10.4*x-.264*t+.31);
    float lift = .024*sway +.010*drift-.007*cos(x*2.86);
    float pitch = .0107+.0014*drift;
    float h = (y-lift)/pitch;
    if (abs(h)>4.8) return sky;
    float gap = abs(uv.x-note.x)*aspect/unit;
    float ring = (1.-note.z)*.63;
    float pulse = sqrt(note.z)*silk(gap-ring,.141);
    float breath = .52+.42*sin(8.*x-t*.32);
    float glimmer = (.34+.66*breath)+pulse*1.7;
    float edge = (h-clamp(round(h),-2.,2.))*pitch;
    float line = .846*silk(edge,px*.736);
    float close = silk(h,2.5);
    float headroom = saturate(1.-dot(sky,float3(.22,.45,.21)));
    sky += gilt*(headroom*glimmer)*(line*(.09+.21*close)+close*.036);
    sky += pearl*headroom*pulse*close*.31;

    // The first pitch occupies the low three bits. The value seven
    // indicates a rest. Zero in the float lane means an empty sky.
    if (phrase<1.) return sky;
    float slots = uv.x*8.;
    uint slot = min(uint(slots),7u);
    uint pitchIndex = ((uint(phrase)-1u) >> (3u*slot)) & 7u;
    if (pitchIndex==7u) return sky;
    float2 d = float2((fract(slots)-.5)*.125*aspect/unit,
                      (h+(float(pitchIndex)-3.)*.5)*pitch);
    float gem = abs(d.x)+abs(.56*d.y);
    float size = .0063+.0019*pulse;
    float3 metal = mix(gilt,pearl,saturate(.42+.29*breath+.29*clamp(d.x/px,-1.,1.)*clamp(d.y/px,-1.,1.)+pulse*.36));
    // Let each facet retain a shadow even in the bright skylight.
    metal *= .61+.39*headroom+.18*smoothstep(-px,px,d.x);
    float body = 1.-smoothstep(size-px,size+px,gem);
    float twinkle = .34+.29*breath+.56*pulse;
    float aura = silk(gem,.013)*twinkle;
    sky += pearl*headroom*.47*aura;
    sky = mix(sky,metal,saturate(body*(twinkle+.49*tide)));
    sky += gilt*.44*pulse*silk(d.x,.0015)*silk(d.y,.029)*(1.-smoothstep(3.1,4.7,abs(h)));
    return sky;
}
}

// The engraved star is cut from alternating planes of brass. Work in
// a single sector so the number of points can change with the chart.
static inline float3 atlasMedallion(float r, float angle,
                                     float sheet, float px, float2 wind, float3 metal) {
    float n = 6.+2.*fmod(sheet,4.);
    float theta = fract((angle+.016*sheet)*n+.5)-.5;
    float a = theta*6.2831853/n;
    float2 q = r*float2(cos(a),sin(a));
    float2 v = q*float2(1.,n/8.);
    float blade = max(abs(v.y)+.164*v.x-.131,.24-v.x);
    float side = smoothstep(-px,px,q.y);
    float mask = 1.-smoothstep(-px,px,blade);
    // Counter-cut bands share the cusp of each brass blade. Project
    // the groove width through the blade's slope to keep one unbroken cut.
    float roll=.196*sin(a*n+.637*r);
    float band=r+.154*roll;
    float carve=abs(fract(13.*band+.5)-.5)/13.;
    float fleck=atlasRule(carve,px*1.29)*smoothstep(.346,.77,r);
    float3 c = metal*mask*(.012+.079*side+.054*silk(r-.56,.206)+.174*fleck);
    c += metal*(.19*atlasRule(blade,px)+.113*atlasRule(q.y,px)*mask);
    float opening = min(.4,wind.x+wind.y);
    // Convert a radial error into normal distance at each point on the
    // scallop. The same radial width used to leave gaps on steep flanks.
    float petalCos=cos(theta*6.2831853);
    float tilt=n*n*(1.-petalCos*petalCos);
    float flower = r - (.513+.212*petalCos);
    float petal = .47+.16*sin(angle*12.566+sheet*.09);
    c += metal*(.118+.11*opening)*atlasRule(flower,px*sqrt(1.+.166*tilt))*petal;
    float lat = r-.734+.067*petalCos;
    c += metal*(.14*atlasRule(lat,px)+.073*atlasRule(lat+.019,px));
    float seals = length(float2(r-.81,atlasMark(angle+.016*sheet,n,r)));
    c += metal*(.43*atlasRule(seals-.012,px)+.17*silk(seals,.035));
    float pivot = atlasRule(r-.216,px)+.6*atlasRule(r-.191,px);
    float petals = atlasRule(r-(.107+.054*petalCos),px*sqrt(1.+.297*tilt));
    c += metal*(.28*pivot + .19*petals + .079*silk(r,.19));
    return c;
}

static inline float3 atlasBrass(float angle,float radial,float t) {
    // A satin rim reflects a broad warm key and a cooler strip from the
    // opposite side. The two highlights follow the curvature of the bezel.
    float turn = angle*6.2831853;
    float bevel=(radial-1.)*36.;
    float key=cos(turn+.73+.053*sin(t*.17)+bevel*.38);
    float facing=.5+.5*key;
    float flash=silk(key-.74,.156)+.64*silk(key+.87,.132);
    float3 metal=mix(float3(.221,.114,.061),float3(.894,.626,.317),.21+.72*facing);
    metal+=float3(.204,.269,.287)*silk(key+.76,.367);
    return mix(metal,float3(1.,.953,.779),flash*.626);
}

// A low world slowly precesses just beyond the quadrant. The front
// and back of the same inclined ring have opposite occlusion orders.
// Rotate in a physical coordinate frame so a wide view keeps a round limb.
static inline float3 atlasOccultation(float3 sky,float2 uv,float aspect,float pixel,
                                       float t,float sheet,float progress,float pulse) {
    float wide=smoothstep(.49,1.77,aspect);
    float2 root=float2(.188+.068*wide,.228+.081*wide);
    float size=min(.103*aspect,.088);
    float2 p=(uv-root)*float2(aspect,1.)/size;
    if(abs(p.x)>2.283 || abs(p.y)>1.932) return sky;
    float e=pixel*min(1.,aspect)/size;
    float tilt=-.348+.115*sin(.083*t+.94*sheet);
    float2 axis=float2(cos(tilt),sin(tilt));
    float2 q=float2(dot(p,axis),dot(p,float2(-axis.y,axis.x)));
    float d2=dot(q,q);
    float r=sqrt(d2);
    float limb=1.-smoothstep(1.-e,1.+e,r);
    float phase=.53*sin(.38*sheet+.127*t)+.33*progress;
    float3 light=normalize(float3(.809,-.703,phase));
    float3 copper=float3(.953,.592,.348);
    float3 pearl=float3(1.,.964,.852);
    float3 blue=float3(.253,.685,.837);
    float exposure=saturate(.54+.51*dot(q,light.xy));
    // Keep the arc cool near the dark pole. Together the collar and its
    // broad scattering veil cover the AA transition at the terminator.
    float halo=silk(r-1.,.162)+.466*silk(r-.91,.479);
    sky+=mix(blue,copper,exposure)*halo*(.093+.21*exposure);
    if(limb>0.) {
        float z=sqrt(max(0.,1.-d2));
        float3 normal=float3(q,z);
        float lit=dot(normal,light);
        float day=smoothstep(-.08,.932,lit);
        float belt=q.y-.239*z+.054*sin(2.7*q.x+t*.264+.71*sin(7.83*q.y));
        float winds=sin(belt*16.46)+.36*sin(48.2*belt+.17*sin(t*.83));
        float3 shadow=float3(.043,.089,.207)+blue*.131*(1.-z);
        float3 high=mix(copper,pearl,.417+.203*winds);
        high=mix(high,float3(.409,.417,.678),smoothstep(.01,.677,belt+.077*winds)*.721);
        float3 rock=mix(shadow,high,day);
        float umbra=(q.y+.176*z);
        float occlusion=smoothstep(.117,.196,umbra)*(1.-smoothstep(.229,.313,umbra));
        rock*=1.-.292*occlusion*smoothstep(-.036,.37,lit);
        rock+=blue*.146*silk(lit-.061,.243);
        rock+=mix(blue,pearl,exposure)*(.14+.37*day)*silk(r-1.,.014+.81*e);
        sky=mix(sky,rock,limb);
    }
    if(abs(q.y)<.571) {
        float ring=length(float2(q.x,q.y*4.63));
        float width=e*(1.+3.63*saturate(abs(q.y)*2.61));
        float dust=filament(ring-1.442,.202,width);
        float fine=(.014+.194*e)/(.014+.867*width);
        float veins=silk(ring-1.722,.011+.642*width)+.53*silk(ring-1.929,.016+.636*width);
        float density=dust*(.52+.213*cos(ring*34.)-.254*silk(ring-1.426,.061));
        float eclipse=smoothstep(-.97,-.257,q.x-.17*q.y);
        float gleam=silk(ring-1.595,.128)*(.43+.34*pulse);
        float3 hue=mix(blue,pearl,.178+.79*eclipse);
        float front=smoothstep(-e,e,q.y);
        float backlit=1.-limb*(1.-front);
        sky=mix(sky,hue,saturate(density+veins*fine)*backlit);
        sky+=copper*gleam*(.347+.351*eclipse)*backlit;
    }
    return sky;
}

static inline float3 atlasSky(float2 uv,float2 p,float r,float px,float aspect,float solved,
                              scorelight::Air air,constant LoomFrame &f,constant float4 *settings);

static inline float3 atlasMountains(float2 st, float px, float t, float aspect, float3 gold, float finish,
                                     scorelight::Air air,float2 p,float r,float dialPx,
                                     constant LoomFrame &f,constant float4 *settings) {
    float x = st.x, y = st.y;
    float horizon = .713;
    float glow = silk(x-.41,.24);
    float tide = max(y-horizon,0.);
    // Narrow highlights become a wider glint on the distant horizon.
    float footprint = smoothstep(.15,.75,472.*px);
    float wave = tide>0. ? gradNoise2D(float2(x*38.+t*.24,y*472.-t*.42))-.5 : 0.;
    float py = horizon-abs(y-horizon) + wave*tide*(.58-.277*footprint);
    if(air.sea>0. && tide>0.) {
        float swell = sin(16.*x-1.19*t)+.32*sin(29.*x-.56*t);
        py += air.sea*.038*swell*smoothstep(0.,.081,tide);
    }
    float3 ink = float3(.021,.056,.151);
    float3 vermilion = float3(.964,.292,.148);
    float haze=silk(py-horizon,.112);
    // Work towards the horizon. Once a ridge fills a pixel there is
    // no need to sample grain or veins on the faces hidden behind it.
    float3 stone = 0.;
    float uncovered = 1.;
    float aa = max(px,.84*px/aspect);
    // A quintic fade favours the nearer corner on either axis. Its
    // weighted squared distance is at most .25 per axis, so a unit
    // gradient's contribution to gradNoise2D is >= .5-.5*sqrt(.5).
    // The four octave weights sum to .975, giving a maximum upward
    // displacement below .035. Keep a margin plus the whole edge.
    float crestBound=.036+min(.008,aa);
    for (int layer=y>.445 ? 3 : -1;layer>=0;--layer) {
        float l = float(layer);
        float u = x + .56*l + t*.00054*(1.+l);
        float side = abs(x-.46);
        float valley = .674 + l*.032 - side*(.265 + l*.04);
        float mountain = .033*sin(u*13.+1.)+.022*cos(u*29.+.47*l);
        if (py < valley+mountain-crestBound) continue;
        float fold = fbm4(float2(u*13.2,l*17.+3.));
        float h = valley + mountain + .096*(fold-.5);
        float z = py-h;
        if (z<-.008 || z<=-aa) continue;
        // Group small ridges into connected rock planes under the rim.
        float ravine=.53*sin(9.*u+5.*l)+.47*sin(23.*u);
        float face=fbm2(float2(u*32.+z*(11.*ravine-3.),py*15.+.834));
        float3 blue = mix(float3(.095,.412,.491),ink,.31*l);
        float3 jade = mix(float3(.43,.796,.677),float3(.026,.229,.295),l*.29);
        float surface = saturate(.551+.376*sin(u*19.+l*.49)+1.84*(face-.5));
        float3 color = mix(blue,jade,surface*exp(-8.*max(0.,z)));
        float veins = abs(fract(face*2.6+z*4.2)-.5);
        float veinWidth=.052+min(.127,42.*px/aspect);
        color += gold*.053*exp(-z*13.)*silk(veins,veinWidth)*(.052/veinWidth);
        color = mix(color,float3(.45,.72,.674),.44*smoothstep(.002,.116,z)*(1.-l*.23));
        float rim=.00173+.38*px/aspect;
        float gilt = silk(z,rim)*(.002/rim)+.34*silk(z,.006);
        color = mix(color,mix(gold,float3(.955,.825,.523),glow),gilt*(.229+.393*surface));
        float airDepth=(1.-.28*l)*haze;
        color=mix(color,float3(.543,.718,.706),.399*airDepth);
        float ledge=smoothstep(.43,.554,face);
        color+=float3(.039,.063,.056)*ledge*silk(z-.041,.052);
        color=mix(color,float3(.394,.638,.674),(.174-.047*l)*silk(py-horizon,.027));
        color+=float3(.207,.135,.069)*airDepth*silk(x-.461,.17);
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
        float cover = smoothstep(-aa,aa,z);
        stone += color*(uncovered*cover);
        uncovered *= 1.-cover;
        if (uncovered<=0.) break;
    }
    // Resolve the mineral wash only where it shows through the rock.
    // The foothills still fade into the full sky on the approach to shore.
    float3 sky = 0.;
    if (y<.527 || uncovered>0.) {
        sky = atlasSky(st,p,r,dialPx,aspect,finish,air,f,settings);
    }
    if (y<=.445) return sky;
    float3 pigment = mix(sky,float3(.678,.759,.719),.594*haze);
    pigment = mix(pigment,float3(1.03,.914,.714),(.656*glow+.193)*silk(py-horizon,.074));
    pigment = stone+pigment*uncovered;
    if (tide>0.) {
        pigment=mix(pigment,ink,.437+smoothstep(0.,.121,tide)*.51);
        pigment+=float3(.328,.558,.662)*silk(tide,.009)*(.117+.213*glow);
        pigment += gold*glow*(.28+wave*.66)*silk(tide,.082);
        pigment += float3(.53,.92,1.)*smoothstep(.22-.032*footprint,.33+.044*footprint,wave)*.28;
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
    // Fine curling reflections in the lee of the prow are tied to the sail.
    // A lacquer skiff with a sail of beaten gold on the unbroken ribbon of water.
    float wide = smoothstep(.62,1.74,aspect);
    float bx = .43 + .084*sin(t*.123) + finish*.061 - .219*wide;
    float2 b = float2((x-bx)*aspect*1.42, y-.731-.00085*sin(t*1.46));
    b.y += air.sea*(.0071*sin(t*1.51)+.0022*sin(t*2.17));
    b.x += air.wind*smoothstep(.0,.077,-b.y)*(.009+.007*sin(1.69*t));
    if (b.y>.0 && b.y<.091 && abs(b.x)<.21) {
        float2 wake = float2(b.x*.51,b.y*1.67);
        float waves = sin(length(wake)*339.-t*2.7+wave*1.8);
        float sheen = silk(b.y,.052)*silk(b.x,.109)*smoothstep(.64,1.,waves);
        pigment += float3(.969,.683,.243)*sheen*.251;
        float mast = silk(b.x + .009 + wave*.066 + b.y*.2,.011);
        pigment = mix(pigment,vermilion,saturate(mast*(.22+.18*waves)*silk(b.y,.049)));
    }
    if (abs(b.x)<.087 && abs(b.y)<.089) {
        float hull = abs(b.y+3.94*b.x*b.x)-.0043;
        float sail = max(max(-b.x-.004,b.x-(b.y+.071)*.55),max(-.073-b.y,b.y+.011));
        float mast = max(abs(b.x+.006)-.00098,abs(b.y+.045)-.042);
        float3 cloth = mix(vermilion,gold,smoothstep(-.003,.028,b.x));
        float pole = b.x+.006;
        float flag = abs(b.y+.081-.0018*sin(267.*pole-t*2.1))-(.005+.223*pole);
        float pennant = max(flag,max(pole,-.022-pole));
        pigment = mix(pigment,gold,1.-smoothstep(-px,px,pennant));
        float batten = abs(fract(82.*(b.y-.087*b.x)+.5)-.5);
        cloth *= .84+.21*batten-.28*silk(batten,.066);
        float jib = max(max(b.x+.009,-b.x-(b.y+.074)*.396),max(-.059-b.y,b.y+.014));
        pigment = mix(pigment,mix(gold,float3(1.,.981,.764),batten),1.-smoothstep(-px,px,jib));
        pigment = mix(pigment,cloth,1.-smoothstep(-px,px,sail));
        // A second gilded lozenge, small enough to fit the main sail.
        float seal = abs(b.x-.009)+.55*abs(b.y+.035);
        pigment = mix(pigment,float3(1.,.933,.64),1.-smoothstep(.004-px,.004+px,seal));
        pigment = mix(pigment,ink,1.-smoothstep(-px,px,min(mast,max(hull,abs(b.x)-.042))));
        pigment += gold*.79*silk(hull+.005,.001)*step(abs(b.x),.042);
        float lantern = length(b-float2(-.022,-.011));
        pigment += gold*(silk(lantern,.003)+.35*silk(lantern,.012));
    }
    return mix(sky,pigment,smoothstep(.445,.527,y));
}

static inline float3 atlasSky(float2 uv,float2 p,float r,float px,float aspect,float solved,
                              scorelight::Air air,constant LoomFrame &f,constant float4 *settings) {
    float t = f.time;
    float sheet = settings[0].x;
    float4 voices = settings[1];
    float finale = settings[0].w;
    float3 night = float3(.014,.033,.106);
    float3 leaf = float3(1.,.752,.355);
    float3 paper = float3(1.,.945,.726);
    float3 teal = float3(.158,.538,.589);
    float3 sky = mix(night,float3(.068,.201,.358),silk(uv.y-.51,.36));
    // Mineral wash. Two speeds and a variable brush width keep the current coherent.
    // The lake erases the star field under its blue glaze.
    if (uv.y<.787) {
        float2 q = p*float2(.58,.87) + float2(.21*sheet,-.02*t);
        float vapor = fbm2(q+float2(.12*t*.13,5.7));
        float2 warp = float2(.5-vapor, .5-gradNoise2D(q*1.75+3.04));
        float plume = fbm2(q*1.85+warp*2.24);
        float lat = p.y+.81*p.x-.42+.92*(vapor-.5);
        float band = silk(lat,.65)+.54*silk(lat-.26,.156);
        float edge = silk(plume-.54,.086)*band;
        sky += mix(float3(.139,.137,.204),teal,plume)*band*(.21+1.09*plume);
        sky += float3(.12,.503,.385)*edge*plume;
        sky += float3(.134,.175,.246)*silk(p.x-.75*p.y+.42,.9)*vapor;
        // Stars are luminous points of varying size. Let the upper sky
        // breathe between them and let the atmosphere hide them at dawn.
        if (uv.y<.548) {
            float2 grid=p*6.8;
            float2 cell=floor(grid);
            float2 seed=hash22(cell);
            float mag=hash12(cell+37.34);
            float2 d=(fract(grid)-.159-seed*.682)/6.8;
            float radius2=dot(d,d);
            if (mag>.277 && radius2<.0036) {
                float size=.00134+.00298*mag+.255*px;
                float spread=size*size+px*px*.297;
                float light=exp2(-radius2/spread)*(size*size/spread);
                if(mag>.898) {
                    light+=exp2(-radius2/.000586)*.159
                          +silk(d.x,px*.71)*silk(d.y,.025)*.32
                          +silk(d.y,px*.71)*silk(d.x,.019)*.27;
                }
                float phase=.68+.19*sin(t*(.52+seed.y)+mag*14.);
                float glow=smoothstep(.278,1.,mag)*(1.-smoothstep(.192,.548,uv.y));
                sky+=mix(paper,float3(.696,.879,1.),seed.x)*phase*light*glow;
            }
        }
        float2 metric = f.resolution/min(f.resolution.x,f.resolution.y);
        float pixel = 1./min(f.resolution.x,f.resolution.y);
        float2 carrier = (uv-float2(.5,.175))*metric;
        if (uv.y<.499) {
            sky=atlasOccultation(sky,uv,aspect,pixel,t,sheet,settings[0].z,f.light.z);
        }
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
        // The highest possible base is -.624. Above this bound the
        // curtain has no body, and its soft hem is less than 1/65535.
        if (p.y<-.39 && r>.68) {
            sky += .74*atlasCurtain(p,t,sheet,voices.xy,px)*smoothstep(.68,1.19,r)*smoothstep(.137,-.37,p.y);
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
        sky = scorelight::cantabile(sky,uv,aspect,pixel,t,leaf,paper,f.light,.92,f.edition.x);
        sky = mix(sky,night,smoothstep(.715,.787,uv.y));
    }
    return sky;
}

fragment float4 atlasFragment(MeadowVertexOut in [[stage_in]],
                              constant LoomFrame &f [[buffer(0)]],
                              constant float4 *settings [[buffer(1)]]) {
    float aspect = f.resolution.x/f.resolution.y;
    float2 uv = in.uv;
    float3 night = float3(.014,.033,.106);
    // Below the water, only the inky wash behind the controls remains.
    if (uv.y>.905) return float4(night+triangularIGN(in.position.xy),1.);
    float radius = min(.436*aspect,.26);
    float2 p = (uv-float2(.5,.424))*float2(aspect,1.)/radius;
    float px = 1./(radius*f.resolution.y);
    float r = length(p);
    float t = f.time;
    scorelight::Air air = scorelight::read(f.climate);
    float angle = atan2(p.y,p.x)/6.283185307 + .25;
    float sheet = settings[0].x;
    float4 voices = settings[1];
    float finale = settings[0].w;
    float solved = settings[0].y*smoothstep(.0,1.48,finale);
    float progress = settings[0].z;
    float3 leaf = float3(1.,.752,.355);
    float3 paper = float3(1.,.945,.726);
    float3 teal = float3(.158,.538,.589);
    float3 sky = 0.;
    // Opaque enamel and its bezel cover the entire centre of the dial.
    if (r>=1.025) {
        sky = atlasMountains(uv,1./f.resolution.y,t,aspect,leaf,solved,air,p,r,px,f,settings);
    }
    // The observer's projected parallels follow the axis of this chart.
    // They continue behind the brass dial, with a clear sky above the pole.
    float3 brass=mix(float3(.47,.326,.192),paper,saturate(.41+.23*cos(angle*18.84956+.42)+.18*sin(6.283185*angle+t*.25)));
    if (r>1.036 && uv.y<.62) {
        float pole = .33*sin(.72*sheet);
        float2 q = p - float2(pole,-1.62);
        float k = length(q);
        float latitude = abs(fract(k*3.2+.5)-.5)/3.2;
        float veil = smoothstep(.12,.29,uv.y)*(1.-smoothstep(.44,.62,uv.y));
        float meridians = atlasRule(latitude,px)*.116 + atlasRule(k-1.56,px)*.163;
        float engraving = atlasRule(abs(q.x)*.863-abs(q.y)*.505,px) + atlasRule(q.x,px);
        sky += brass * (meridians + engraving*.116)*veil;
    }
    // An inclined armillary orbit runs behind the clock. Its satellites
    // counter-rotate with the two optional voices in the moving score.
    if (r>1.025 && r<1.96) {
        float tilt = -.35+.071*sin(sheet*4.+t*.12);
        float2 a = float2(cos(tilt),sin(tilt));
        float2 o = float2(dot(p,a), dot(p,float2(-a.y,a.x)))*float2(1.,1.98);
        float l = length(o);
        float annulus = atlasRule(l-1.587,1.5*px)+.38*atlasRule(l-1.618,1.5*px);
        float rot = .47 + t*.068 + sheet*2.07 + .049*(voices.z-voices.w);
        float2 moon = (o-1.587*float2(cos(rot),sin(rot)))*float2(1.,.505);
        float pearl = length(moon);
        float3 arm = brass*.31*annulus+leaf*(.22*silk(pearl,.172)+.96*atlasRule(pearl-.074,px));
        sky += arm*smoothstep(1.04,1.15,r);
        float3 gem = mix(float3(.137,.353,.525),paper,smoothstep(-.034,.071,-moon.x-moon.y));
        sky = mix(sky,gem,1.-smoothstep(.043,.043+px,pearl));
    }
    if (r<1.074) {
        float winding = fract(angle+1.);
        float3 alloy = 0.;
        if (r>=.866 || 1.047-r<1.09*px) alloy = atlasBrass(angle,r,t);
        float3 high = float3(.995,.494,.209);
        float3 low = float3(.457,.403,.934);
        float3 patina = mix(float3(.019,.137,.192),float3(.204,.065,.081),voices.x);
        patina = mix(patina,float3(.069,.052,.223),voices.y);
        float3 disk = mix(night,patina,smoothstep(.239,1.04,r));
        disk+=float3(.073,.094,.148)*(.715-.314*p.y+.328*p.x);
        disk*=1.-.28*smoothstep(.71,.884,r);
        float light = sin(6.2831853*(angle+.16*sheet));
        disk += mix(teal,float3(.528,.193,.783),.5+.5*light)*silk(r-.86,.157)*.14;
        if (r<.866) {
            disk += atlasMedallion(r,angle,sheet,px,voices.xy,mix(leaf,paper,.38));
            // Diffuse window shapes appear beneath the engraved inlay.
            float g = p.y + .35*p.x + .097*sin(p.x*3.+t*.087);
            float curved=g+.214*r*r;
            disk+=float3(.122,.186,.269)*(.197*silk(curved+.573,.32)+.09*silk(curved-.341,.123));
            disk+=float3(.019,.092,.102)*silk(p.y-.643,.387);
            // A bevel on the inner glass catches the light from the low
            // planet. A touch sends one reflection across the enamel.
            float lowLight=saturate(.528-.684*p.x-.201*p.y);
            float3 glass=mix(float3(.079,.141,.312),float3(.423,.897,1.),lowLight);
            float lip=silk(r-.846,.015)+.43*silk(r-.831,.061);
            disk+=glass*lip*(.141+.204*lowLight);
            float shoulder=smoothstep(-.052,.046,curved+.511);
            disk+=glass*(1.-shoulder)*.078;
            if(f.light.z>.002) {
                float2 source=(f.light.xy-float2(.5,.424))*float2(aspect,1.)/radius;
                float ring=length(p-source)-1.692*(1.-sqrt(f.light.z));
                disk+=mix(leaf,glass,.48)*f.light.z*(.141*silk(ring,.071)+.213*silk(ring,.016));
            }
            disk += float3(.145,.348,.524)*(.104*silk(g+.62,.085)+.046*silk(g+.76,.022));
        } else {
            float band = smoothstep(.851,.882,r)*smoothstep(.994,.962,r);
            disk = mix(disk,float3(.009,.038,.086)+patina*.42,band);
            float major = atlasMark(angle, 24., r);
            float minor = atlasMark(angle, 120., r);
            float scale = atlasRule(major,px)*filament(r-.94,.026,px) +
                          .57*atlasRule(minor,px)*filament(r-.957,.009,px);
            float bead = length(float2(major,r-.896));
            float groove = atlasRule(r-.878,px) + .72*atlasRule(r-.911,px);
            disk += (brass*.67+paper*.33)*(scale*.77+groove*.68+silk(bead,.009));
            float hoop = smoothstep(.974,.981,r)*smoothstep(1.031,1.026,r);
            disk = mix(disk,alloy*(.77+.167*cos((r-.987)*196.)),hoop);
            disk += paper*(.349*atlasRule(r-.981,px)+.369*atlasRule(r-1.021,px));
            float ridge = abs(r-.999);
            disk = mix(disk,float3(.013,.027,.064),smoothstep(.013,.008,ridge));
            disk += mix(leaf,paper,.45)*silk(ridge,.007)*smoothstep(winding-.005,winding+.005,progress);
            float compass = atlasMark(angle,4.,r) + .62*abs(r-.944);
            disk = mix(disk,alloy*.82+paper*.19,smoothstep(.054,.045,compass));
            disk += paper*.53*atlasRule(compass-.051,px);
            float crystal = smoothstep(.032,.021,compass);
            disk = mix(disk,mix(night,teal,.28+.25*light),crystal);
            if (air.music>0.) {
                float reflection = cos(6.2831853*(angle-air.pitch));
                disk += paper*air.music*silk(r-.96,.037)*smoothstep(.61,.99,reflection);
            }
            float angleA = abs(fract(angle-.19*voices.z+.5)-.5);
            float angleB = abs(fract(angle+.19*voices.w+.5)-.5);
            disk += .65*high*silk(angleA,.083)*silk(r-.924,.047)*saturate(voices.z);
            disk += .77*low*silk(angleB,.083)*silk(r-.924,.047)*saturate(voices.w);
            disk += leaf*.21*silk(r-.96,.068)*solved;
        }
        float inside = smoothstep(1.038,1.026,r);
        sky *= 1.-.69*silk(r-1.039,.016);
        sky = mix(sky,disk,inside);
        sky += alloy*.81*atlasRule(r-1.047,px);
    }
    if (settings[0].y>.5 && finale<2.12) {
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
    if (d<.08) {
        float light = smoothstep(-.004,.004,length(b-float2(.021+.108*progress,-.009))-.056);
        float lunar = fbm2(b*36.+sheet);
        float3 matter = mix(float3(.88,.482,.17),paper,.417+lunar*.312-.23*b.y/.078);
        sky += matter*light*smoothstep(.059,.052,d);
        sky += brass*.52*atlasRule(d-.066,px);
    }
    float2 touch = (uv-f.light.xy)*float2(aspect,1.)/radius;
    sky += leaf*.118*f.light.z*silk(length(touch),.31);
    sky = mix(sky,night,smoothstep(.733,.905,uv.y));
    sky /= 1.+.84*max(sky-.888,0.);
    return float4(saturate(sky+triangularIGN(in.position.xy)),1.);
}

// Spun silver when unplayed. Two strands of gold follow the travelling note.
fragment float4 atlasInkFragment(LoomInk in [[stage_in]], constant LoomFrame &f [[buffer(0)]]) {
    float2 p = in.point;
    float px = in.pixel;
    float act = in.state.z;
    float3 ivory = float3(1.,.952,.741);
    float3 frost = float3(.828,.978,1.);
    float3 gold = float3(1.,.713,.294);
    float3 navy = float3(.009,.026,.082);
    if (in.state.x<.5) {
        if(p.x < 0. || p.x > in.span || abs(p.y)>.019) return float4(0.);
        float u = p.x/max(in.span,px);
        float d = abs(p.y);
        float lit = smoothstep(u-.012,u+.012,in.state.y);
        float line = filament(d,.00093+px*.37,px);
        float braid = sin(p.x*71.+f.time*.36);
        float wire = atlasRule(p.y-.00221*braid,px)*lit;
        float glow = silk(d,.0063);
        float glint = silk(p.x-in.span*in.state.y,.012)*step(.005,in.state.y);
        float gleam = .5+.5*cos(p.x*172.-f.time*1.62);
        float3 color = mix(frost*(.73+.24*gleam),mix(gold,ivory,line*.42+.29*gleam),lit);
        float a = line*(.78+lit*.21)+glow*(.084+lit*.32)+glint*glow+.42*wire;
        return float4(mix(color,frost,glint),saturate(a));
    }

    float r = length(p);
    if (r>.079) return float4(0.);
    float visited = in.state.y;
    float locator = in.state.w;
    bool trill = in.state.x>2.1 && in.state.x<2.3;
    bool echo = in.state.x>=2.3;
    // A returning bass or coda lights its own star after the cursor has moved on.
    float2 center = in.position.xy - p * min(f.resolution.x, f.resolution.y);
    float struck = f.light.z * (1. - smoothstep(1., 3., length(center - f.light.xy*f.resolution)));
    act = max(act,struck);
    float size = .020+.003*visited+.003*act;
    float2 q = p/size;
    float d = length(q);
    float theta = 0.;
    if (locator>.5 || d<1.44) theta = atan2(q.y,q.x)/6.283185307;
    float3 light = mix(float3(.196,.809,.893),gold,visited);
    if (trill) light = float3(1.,.468,.185);
    if (echo) light = float3(.638,.544,1.);
    float3 col = light;
    float alpha = (.47+.27*act)*silk(r,.032);
    float ray = silk(p.x,px*.88)*silk(p.y,.052)+silk(p.y,px*.88)*silk(p.x,.046);
    col += ray*.49;
    alpha += ray*.53;
    // Two opposing crescents and three ascending sparks are legible even in
    // monochrome. The tuning remains visible between passes of the shuttle.
    if (trill) {
        float2 wings = float2(abs(p.x),p.y);
        float stair = length(wings-float2(.026,-.026));
        float third = length(p-float2(0.,-.046));
        float flare = max(filament(stair,.0048,px),filament(third,.0052,px));
        float arcLight = atlasRule(length(p)-.037,px)*smoothstep(.0,-.026,p.y);
        alpha += .72*arcLight+flare+.48*silk(third,.012);
        col = mix(col,ivory,flare);
    } else if (echo) {
        float edge = atlasRule(r-.036,px)+.76*atlasRule(r-.043,px);
        float crescent = edge*smoothstep(-.01,.028,p.y);
        float pearl = filament(length(p-float2(0.,.045)),.0043,px);
        col = mix(col,frost,pearl);
        alpha += crescent+pearl;
    }
    if (struck>.02) {
        float ring = atlasRule(r-.071+.041*struck,px);
        float spectrum = .62*ring*sqrt(struck);
        col = mix(col,ivory,spectrum);
        alpha += spectrum;
    }
    if (locator>.5) {
        float dial = .055+.008*act;
        float angle = theta+.022*f.time;
        float tick = atlasMark(angle,8.,r);
        float arc = atlasRule(r-dial,px)*(.77+.23*sin(angle*25.1327));
        float pointer = smoothstep(.009,.004,tick+.81*abs(r-dial));
        float orbit = length(float2(tick,r-dial));
        float3 c = mix(light,ivory,smoothstep(.007,.0,orbit));
        col = mix(col,c,saturate(arc+pointer));
        alpha += .87*arc+pointer+.36*silk(orbit,.012);
    }
    if (d<1.44) {
        float scale = px/size;
        float side = .5+.5*cos(6.2831853*(theta+.128));
        float facet = cos(theta*6.2831853+.6284);
        float rim = saturate(.4+.43*facet+.22*cos(theta*18.85));
        float3 brass = mix(float3(.418,.174,.034),ivory,rim);
        float3 body = mix(navy,brass,smoothstep(.83,.93,d)*smoothstep(1.21,1.09,d));
        // A polished crown over a darker pavilion. Eight planes catch
        // moving light, with a narrow caustic on the transmitted side.
        float turn=theta*6.2831853;
        float facetAngle=floor(8.*theta+.5)*.785398;
        float briolette=.5+.5*cos(facetAngle+2.521+.267*sin(.37*f.time));
        float crown=d*cos(turn-facetAngle);
        float3 jewel=mix(navy,light,.197+.214*side+.266*briolette);
        jewel*=1.-.491*silk(crown-.507,.082);
        jewel+=light*(.107+.262*briolette)*silk(crown-.718,.119);
        jewel+=frost*.62*silk(length(q+float2(.307,.416)),.129);
        jewel+=ivory*.329*silk(length(q-float2(.183,.512)),.257);
        jewel+=ivory*.22*silk(crown-.661,.038+.31*scale)*briolette;
        float2 a = abs(q);
        float star = a.x*a.y+.055*a.x+.039*a.y;
        float flame = (1.-smoothstep(.035,.059+scale*.13,star))*smoothstep(.77,.47,d);
        if (trill) {
            float chevron = abs(q.y-.73*a.x+.26);
            flame = smoothstep(.189,.061,chevron)*smoothstep(.52,.31,a.x);
        } else if (echo) {
            float moon = max(d-.45,.391-length(q-float2(.158,-.185)));
            flame = smoothstep(scale,0.,moon);
        }
        jewel = mix(jewel,ivory,.96*flame);
        body = mix(body,jewel,smoothstep(.858,.774,d));
        body += mix(frost,ivory,visited)*atlasRule(r-size*1.18,px)*.66;
        col = mix(col,body,smoothstep(1.34,1.15,d));
        alpha = max(alpha,smoothstep(1.35,1.22,d));
    }
    return float4(saturate(col),saturate(alpha));
}
