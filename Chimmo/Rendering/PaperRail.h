// Paper Rail. A tabletop viewed through an oblique camera, with a cut-paper
// mountain theatre behind it. All distances on the table are in turntable diameters.
namespace paper {
constant float3 ink = float3(.076,.146,.187);
constant float3 teal = float3(.102,.299,.309);
constant float3 cream = float3(1.,.931,.761);
constant float3 brass = float3(.989,.673,.304);
constant float3 lacquer = float3(.865,.241,.104);
constant float3 umber = float3(.427,.175,.123);

static inline float cut(float distance, float px) {
    return 1.-smoothstep(-px*.68,px*.68,distance);
}
static inline float box(float2 p, float2 size, float round = 0.) {
    float2 d = abs(p)-size+round;
    return length(max(d,0.))+min(max(d.x,d.y),0.)-round;
}
static inline float stroke(float2 p, float2 start, float2 end) {
    float2 d = end-start;
    return length(p-start-d*saturate(dot(p-start,d)/max(dot(d,d),.00001)));
}

// Cast shadows sit immediately behind each cut silhouette. The thin lit edge
// separates neighbouring pieces even where their printed colours agree.
static inline float3 sheet(float3 under, float3 top, float d, float px, float depth) {
    under *= 1.-.25*silk(min(0.,d),depth);
    top += float3(.103,.081,.062)*silk(d,1.3*px);
    return mix(under,top,smoothstep(-px,px,d));
}
static inline float3 cloud(float3 col,float2 p,float3 paper,float phase,float px) {
    if (abs(p.y)>.08) return col;
    float lane = p.x*1.971 + phase;
    float2 rnd = hash22(float2(floor(lane),phase));
    float2 q = float2((fract(lane)-.5)*.51,p.y-.035*(rnd.y-.5));
    float d = box(q,float2(.113+.107*rnd.x,.007),.007);
    d = min(d,box(q+float2(.053,.011),float2(.043+.057*rnd.x,.007),.007));
    d = min(d,box(q+float2(.028,.022),float2(.046,.006),.006));
    d = min(d,box(q+float2(-.042,.014),float2(.057,.006),.006));
    d = min(d,box(q+float2(.101,-.015),float2(.065,.0022),.0022));
    d = min(d,box(q+float2(-.082,.026),float2(.028,.0024),.0024));
    float3 tint = mix(paper,paper*float3(.981,.93,.916),saturate(q.y*26.+1.));
    float alpha = cut(d,px);
    return mix(col,tint,alpha);
}

// Lacquered roof stacks nested in the lower ridges.
static inline float3 pagoda(float3 col,float2 p,float px,float t,float scale) {
    p /= scale;
    px /= scale;
    if (abs(p.x)>.107 || p.y<-.285 || p.y>.023) return col;
    float3 blue = float3(.058,.127,.158);
    float3 indigo = float3(.123,.212,.236);
    col = mix(col,blue,cut(box(p+float2(0.,.183),float2(.0034,.096)),px));
    for (int j=0;j<3;j++) {
        float u = float(j);
        float2 q = p+float2(0.,.06*(u+1.));
        float w = .093-u*.016;
        col = mix(col,indigo,cut(box(q-float2(0.,.011),float2(w*.632,.043)),px));
        float lights = filament(q.y-.032,.009,px)*filament((fract(q.x/.017)-.5)*.017,.0044,px)
                     * cut(abs(q.x)-w*.55,px);
        col = mix(col,brass,lights*(.51+.29*sin(u+.36*t)));
        float x = abs(q.x)/w;
        float eave = q.y+.023*x*x;
        float roof = max(abs(q.x)-w,max(-eave-.024+x*.018,eave-.017));
        col = mix(col,blue,cut(roof,px));
        col = mix(col,float3(.879,.422,.187),cut(roof,px)*filament(eave+.009-x*.007,.0021,px));
    }
    return col;
}

static inline float3 town(float3 col,float2 uv,float aspect,float pixel,float t) {
    float unit = min(aspect,1.);
    float px = pixel/unit;
    float x = (uv.x-.5)*aspect/unit;
    float y = uv.y;
    float shore = .672+.031*cos(10.*x-.27)+.008*sin(28.*x);
    if (y>.512 && y<.786) {
        float grid = 27.*x;
        float2 seed = hash22(float2(floor(grid),.738));
        float height = .028+.078*seed.x;
        float2 block = float2((fract(grid)-.5)/27.,(y-shore)/unit);
        float face = block.y+height-abs(block.x)*.62;
        float3 lit = mix(float3(.155,.229,.237),float3(.334,.254,.247),seed.y);
        col = mix(col,lit,smoothstep(-px,px,face));
        col = mix(col,float3(.11,.184,.201),filament(face,.0054,px));
        float window = filament(abs(block.x)-.007,.0029,px)
                     * filament((fract(block.y*55.)-.5)/55.,.0041,px);
        float lamp = .47+.33*seed.x+.118*sin(5.46*seed.x+.782*t);
        col = mix(col,brass,window*smoothstep(.007,.012,face)*lamp);
        col += lacquer*.19*lamp*silk(block.y+.47*height,.024);
        col += cream*.27*filament(face-.004,.0011,px);
        col = mix(col,float3(.132,.219,.228),smoothstep(shore-.013,shore+.013,y));
    }
    float2 hub = float2(.395,.687);
    if(aspect>1.) hub = float2(.458*aspect,.662);
    col = pagoda(col,float2(x-hub.x,(y-hub.y)/unit),px,t,1.03);
    if(aspect>1.) col = pagoda(col,float2(x+.424*aspect,y-.641),px,t,.70);
    return col;
}

// Two folded layers of indigo surf and gilt spindrift in the low valley.
static inline float3 breakers(float3 col,float x,float y,float px,float t) {
    for(int i=0;i<3;++i) {
        float layer = float(i);
        float phase = x*13.92+layer*2.47-t*(.49+.27*layer);
        float curl = sin(phase+.68*cos(phase));
        float edge = .483+.064*layer+.042*curl+.011*sin(3.*phase-.22*t);
        float d = y-edge;
        float3 sea = mix(float3(.079,.564,.612),float3(.028,.193,.349),saturate(.214*layer+4.2*d));
        float rim = .5+.5*cos(phase);
        sea = mix(sea,cream,.94*silk(d,.006+.012*rim));
        sea += float3(.169,.359,.273)*(filament(d-.028,.0014,px)+.49*filament(d-.036,.001,px));
        col = sheet(col,sea,d,px,.009);
        float beads = filament((fract(x*80.+t*.241)-.5)/80.,.0014,px);
        col = mix(col,cream,.77*rim*beads*silk(d+.011+.005*cos(x*178.),.004));
    }
    return col;
}

// A pleated paper aerostat. Its ribs taper into the throat, with a gold
// garland sewn between them. The burner answers the carriage bells below.
static inline float3 aerostat(float3 col,float2 p,float px,float radius,float3 dye,float pulse) {
    p /= radius;
    px /= radius;
    if (abs(p.x)>1.32 || p.y < -1.24 || p.y > 2.57) return col;
    float y = p.y;
    float2 side = float2(abs(p.x),y);
    float rope = stroke(side,float2(.846,.543),float2(.187,1.986));
    rope = min(rope,stroke(side,float2(.386,1.073),float2(.084,1.981)));
    col = mix(col,ink,cut(rope-.013,px)*.86);
    float basket = box(p-float2(0.,2.068),float2(.228,.167),.051);
    col = mix(col,ink,cut(basket-.026,px));
    col = mix(col,y<1.993?brass:mix(umber,lacquer,step(-.079,p.x)),cut(basket,px));
    col = mix(col,cream,cut(abs(p.x)+abs(y-2.063)-.067,px));
    float h = max(0.,y-.586);
    float radiusAtY = sqrt(max(0.,1.-pow(clamp(y,-1.,.586),2.)))-h*.738;
    float width = max(.17,radiusAtY);
    float sector = asin(clamp(p.x/width,-1.,1.))*2.8648+.458;
    float gore = abs(fract(sector)-.5);
    float d = y<0. ? length(p)-1. : max(side.x-radiusAtY,y-1.437);
    d += .086*gore*gore;
    float aa = clamp(px*2.8/width,.01,.8);
    float stripe = smoothstep(-aa,aa,-sin(sector*3.14159)*.31831);
    float3 textile = mix(dye,cream,stripe);
    float band = y+.17*p.x*p.x;
    float seam = band-.242+.49*gore*gore;
    float3 braid = mix(brass,ink,filament(seam+.108,.065,px*1.5));
    textile = mix(textile,braid,filament(seam+.085,.136,px*1.5));
    textile = mix(textile,dye*.81,cut(.889-band,px));
    textile = mix(textile,brass,filament(band-.94,.023,px));
    textile *= .69+.35*smoothstep(-.89,.663,p.x)-.13*gore;
    textile += cream*.118*silk(length((p-float2(.35,-.47))*float2(.87,1.14)),.44);
    textile += brass*(.061+.81*pulse)*silk(length(p-float2(0.,1.155)),.55);
    col = mix(col,ink,cut(d-.023,px)*.73);
    col = mix(col,textile,cut(d,px));
    col = mix(col,ink,cut(box(p-float2(0.,1.426),float2(.203,.058),.023),px));
    col += brass*(.29+.71*pulse)*silk(length(p-float2(0.,1.557)),.148);
    return col;
}

static inline float3 landscape(float2 uv,float aspect,float px,float t,float stage,float4 note,float phrase,
                                scorelight::Air air,float4 bells) {
    float x = (uv.x-.5)*aspect;
    float y = uv.y;
    float unit = min(1.,aspect);
    float u = x / unit;
    float pixel = px / unit;
    // First cut the two opaque forest silhouettes. This also prevents
    // drawing the town or the atmospheric layers beneath their shadows.
    float front = y-(.763+.074*cos(u*5.+2.)+.021*sin(18.*u));
    float back = y-(.687+.073*cos(u*7.1-.48)+.013*sin(u*19.2)+.007*cos(u*47.));
    float3 pine = float3(.104,.219,.232);
    float3 fir = float3(.044,.12,.153);
    float3 inkFog = float3(.037,.08,.108);
    float shade = smoothstep(.686,.949,y);
    if (front>px*6.) return mix(fir,inkFog,shade);
    if (back>px*6.) return mix(sheet(pine,fir,front,px,.017),inkFog,shade);
    float autumn = .5+.5*cos((stage-1.)*1.2);
    float3 dusk = mix(float3(.262,.433,.512),float3(.436,.284,.383),autumn);
    float3 apricot = mix(float3(.493,.644,.686),float3(1.,.552,.315),autumn);
    float3 gold = float3(1.,.835,.591);
    float amount = bells.x+bells.y+bells.z;
    dusk = dusk*(1.-amount)+pigment(bells.xyz,float3(.53,.226,.272),
                                  float3(.076,.276,.383),float3(.148,.112,.313));
    apricot = apricot*(1.-amount)+pigment(bells.xyz,float3(1.,.506,.153),
                               float3(.268,.689,.663),float3(.386,.32,.591));
    gold = mix(gold,float3(.864,.587,.607),bells.z);
    dusk = mix(dusk,float3(.147,.327,.407),air.rain);
    apricot = mix(apricot,float3(.496,.692,.747),air.rain);
    gold = mix(gold,float3(.827,.891,.846),air.rain);
    apricot = mix(apricot,float3(.301,.728,.679),air.brook*.82);
    apricot = mix(apricot,float3(.93,.376,.131),air.wind*.66);
    apricot = mix(apricot,float3(.173,.399,.579),air.sea*.86);
    apricot = mix(apricot,float3(.834,.807,.76),air.fog*.89);
    dusk = mix(dusk,float3(.17,.116,.243),air.storm);
    apricot = mix(apricot,float3(.356,.219,.338),air.storm);
    gold = mix(gold,float3(.716,.401,.302),air.storm);
    float3 sky = mix(float3(.048,.108,.167),dusk,smoothstep(.016,.156,y));
    sky = mix(sky,apricot,smoothstep(.076,.19,y));
    sky = mix(sky,gold,smoothstep(.161,.322,y));
    float3 col = sky;
    if (y<.171) {
        float2 stars = float2(u,y/unit)*17.;
        float2 rnd = hash22(floor(stars));
        float2 s = fract(stars)-.25-.50*rnd;
        float pulse = .49+.36*sin(t*.82+17.*rnd.x);
        col += cream*silk(length(s),.022)*pulse*smoothstep(.19,.76,rnd.x);
        col += apricot*silk(length(s),.087)*pulse*.18*smoothstep(.57,.83,rnd.y);
        col += dusk*.139*silk(y-.097-.08*u,.039)*cut(y-.14,.029);
    }
    if (y<.38) {
        // A printed sun with two narrow rims suspended over the summit.
        float2 s = float2(u-.243-(aspect>1.?.351:0.),(y-.211)/unit);
        float r = length(s);
        float rad = aspect>1.?.088:.124;
        col += float3(.226,.100,.037)*silk(r,rad*1.81);
        col += cream*.037*silk(s.y-.013,.041)*silk(s.x,.44);
        col += float3(.129,.099,.069)*(filament(r-rad*1.278,.22*pixel,pixel)
                                      +.64*filament(r-rad*1.37,.24*pixel,pixel));
        float glow = silk(r-rad,.014);
        col += brass*.16*glow;
        col = mix(col,float3(1.,.954,.773)+s.y*float3(0.,-.16,-.65),cut(r-rad,pixel));
        float2 layer = float2(u+t*.014,(y-.185)/unit);
        layer.x += air.wind*.062*sin(.86*t);
        col = mix(col,cloud(col,layer,float3(1.,.843,.663),3.,pixel),.48);
        if(air.storm>0.) {
            float hem = y-.194-unit*(.019*cos(u*9.-t*.31)+.012*sin(u*25.+t*.41));
            float lit = .54+.41*sin(u*6.2-t*.37);
            float3 shadow = mix(float3(.071,.076,.177),float3(.362,.214,.347),smoothstep(.052,.218,y));
            shadow += float3(.797,.351,.085)*lit*silk(hem,.035*unit);
            shadow += brass*.34*silk(hem,.004*unit);
            col = mix(col,shadow,air.storm*.864*cut(hem,px));
        }
        if(air.wind>0.) {
            float2 stroke = float2(u,(y-.219)/unit);
            float strands = scorelight::gust(stroke,t,pixel,.86);
            col = mix(col,cream,.82*strands*air.wind);
            // Four folded faces and bows on a single drifting kite.
            float2 k = float2(u-.037-.047*sin(t*.52),(y-.156)/unit+.023*cos(.89*t));
            float angle = .439+.19*sin(.74*t);
            k = float2(dot(k,float2(cos(angle),sin(angle))),dot(k,float2(-sin(angle),cos(angle))));
            if (abs(k.x)<.061 && abs(k.y)<.248) {
                float line = k.x-.197*k.y*sin(t*2.17-44.*k.y);
                float tail = filament(line,.0011,pixel)*smoothstep(.022,.047,k.y);
                float bow = abs(fract(k.y*21.)-.5)/21.;
                float ribbon = max(abs(line)-.009,bow-.0014-.438*abs(line));
                float3 silkPaper = mix(col,cream,tail);
                silkPaper = mix(silkPaper,lacquer,cut(ribbon,pixel)*step(.048,k.y));
                float d = abs(k.x)+max(-k.y*1.01,k.y*.694)-.037;
                float3 panel = k.x*k.y<0. ? cream : lacquer;
                if (k.x<0.) panel *= .802;
                panel = mix(panel,umber,filament(min(abs(k.x),abs(k.y)),.00034,pixel)*.603);
                silkPaper = sheet(silkPaper,panel,-d,pixel,.005);
                col = mix(col,silkPaper,air.wind);
            }
        }
        float edge = .235+.016*cos(u*18.4)+.008*cos(u*43.+.1);
        col = sheet(col,mix(apricot,float3(.62,.411,.419),.53),y-edge,px,.004);

        float z = u+.19+(aspect>1.?.423:0.);
        float side = abs(z);
        float fold = .009*abs(sin(24.*z+.36))+.003*cos(z*54.);
        float peak = .168 + unit*(max(0.,side-.046)*.61-.29*side*side+fold);
        float mountain = y-peak;
        float3 face = mix(dusk,float3(.88,.46,.303),smoothstep(-.07,.12,z));
        float crest = z/(.046+max(0.,(y-.166)/unit)*1.79);
        float facet = .14*abs(fract(crest*3.24)-.50)+.12*step(.38,fract(crest*5.86));
        face *= .74+facet+.13*smoothstep(-.57,.88,sin(13.*crest+.31));
        face = mix(face,float3(.952,.663,.469),smoothstep(.174,.342,y));
        float snow = .173+unit*(.036+.029*abs(fract(z*32.)-.5)+.022*abs(sin(58.*z))+.047*facet);
        float3 cap = mix(float3(.845,.651,.586),cream,smoothstep(-.1,.21,crest+facet*.51));
        cap *= .918+.56*facet;
        face = mix(face,float3(.095,.492,.487)+face*.37,bells.y*.82);
        face = mix(face,float3(.115,.101,.267)+face*.39,bells.z);
        cap = mix(cap,float3(.72,.722,.906)+cap*.14,bells.z);
        face = mix(face,float3(.286,.445,.529)+face*.27,air.rain*.89);
        face = mix(face,float3(.103,.493,.436)+face*.38,air.brook*.68);
        face = mix(face,float3(.129,.126,.244)+face*.27,air.storm*.84);
        cap = mix(cap,float3(.805,.699,.766),.58*air.storm);
        face = mix(face,cap,cut(y-snow,px));
        face += .094*silk(mountain,px*1.45);
        col = mix(col,face,smoothstep(-px,px,mountain)*cut(side-.622,pixel));
        col = mix(col,cloud(col,float2(u-t*.007,(y-.262)/unit),float3(1.,.851,.682),9.,pixel),.77);
    }

    if(air.brook>0. && y>.192 && y<.554) {
        // Snowmelt branches into a cascade, then runs behind the arches.
        float start = .168+unit*.051;
        float h = (y-start)/unit;
        float z = u+.19+(aspect>1.?.423:0.);
        float q = z-.225*h-.052*sin(h*12.);
        float width = .006+.058*saturate(h);
        float edges = abs(q)-width;
        float drop = .43+.31*cos(q*158.+h*34.-t*3.)+.15*sin(q*453.+h*11.-t*1.13);
        float3 silkFall = mix(float3(.153,.619,.642),cream,drop);
        float main = cut(edges,pixel);
        float branch = silk(q-.09-.064*cos(7.*h+.44),.76*width);
        float run = max(main,.79*branch)*smoothstep(.0,.081,h)*(1.-smoothstep(.435,.554,y));
        col = mix(col,silkFall,run*air.brook);
        col += cream*.27*filament(edges,.0022,pixel)*run*air.brook;
    }
    if(air.fog>0. && abs(y-.296)<.357*unit) {
        float fog = scorelight::mist(float2(u,(y-.296)/unit),t);
        col = mix(col,float3(.944,.86,.756),.92*air.fog*fog);
        col = mix(col,cloud(col,float2(u+.025*t,(y-.327)/unit),cream,7.,pixel),air.fog*.93);
    }
    // Vermilion rail bridge across the far valley.
    float edge = .301+.034*cos(u*7.1)+.017*sin(u*18.7+.5)+.007*sin(u*48.);
    float3 distance = mix(float3(.645,.369,.328),float3(.943,.643,.416),smoothstep(.284,.44,y));
    distance = mix(distance,float3(.222,.506,.517),bells.y*.66);
    distance = mix(distance,float3(.354,.286,.474),bells.z*.82);
    col = sheet(col,distance,y-edge,px,.014);
    if (y>.311 && y<.679) {
        float deck = .37+.033*u;
        float py = (y-deck)/unit;
        float tx = (u+.044)/.22;
        float local = (fract(tx)-.5)*.22;
        float arch = length(float2(local,min(0.,py-.132)))-.089;
        float3 bridge = mix(float3(.584,.239,.159),apricot,.39);
        bridge = mix(bridge,float3(.311,.239,.291),air.storm*.77);
        float pier = min(arch,py);
        bridge += float3(.114,.097,.065)*smoothstep(-.118,.121,local);
        bridge *= .78+.22*smoothstep(.0,.124,py);
        col = mix(col,bridge,smoothstep(-pixel,pixel,pier));
        col += float3(.21,.13,.074)*filament(arch-.008,.0024,pixel)*smoothstep(.0,.035,py);
        col += float3(.075,.051,.031)*filament(arch-.032,.0017,pixel)*smoothstep(.0,.049,py);
        col = mix(col,umber,filament(py,.0042,pixel)*.77);
        col = mix(col,cream,filament(py-.009,.0015,pixel)*.66);
        float poles = max(abs(local)-.002,abs(py+.015)-.018);
        col = mix(col,umber,cut(poles,pixel)*.83);
        col = mix(col,umber,filament(py+.029+.003*cos(tx*6.283),.00082,pixel)*.74);
        float localTrain = fract(.29+t*.025)*3.-1.5-u;
        if(localTrain>0. && localTrain<.28) {
            float car = fract(localTrain/.07)-.5;
            float railcar = box(float2(car*.07,py+.014),float2(.034,.011),.003);
            float3 paint = py<-.009?cream:lacquer;
            paint = mix(paint,teal,filament(py+.016,.0039,pixel)
                        *filament((fract(car*5.)-.5)*.014,.004,pixel));
            col = mix(col,paint,cut(railcar,pixel));
        }
    }
    if(air.brook>0.) {
        float v = (y-.459)/unit+.046*sin(5.1*u);
        float run = smoothstep(-.04,.065,v)*silk(v-.063,.167);
        float glint = scorelight::braid(float2(u,v-.076),t,pixel);
        col = mix(col,float3(.079,.514,.548)+cream*.54*glint,air.brook*run);
    }
    col = scorelight::cantabile(col,uv,aspect,pixel,t,cream,umber,note,.94,phrase);
    if (y<.40 && u<.0) {
        float harbor = -.38*smoothstep(1.,2.,aspect);
        float drift = .023*sin(t*.247+stage*.713);
        float2 p = float2(u+.367-harbor+drift,(y-.197)/unit+.024*cos(t*.36));
        float3 dye = mix(lacquer,float3(.717,.182,.418),bells.z);
        col = aerostat(col,p,pixel,.053,dye,bells.w);
        p = float2(u+.266-harbor+drift*.63,(y-.148)/unit-.017*cos(t*.52+.48));
        col = mix(col,aerostat(col,p,pixel,.024,teal*1.247,bells.w),.863);
    }
    float bank = .479+.047*sin(u*8.+.2)+.021*sin(u*19.+.2)+.013*sin(u*34.);
    float3 cedar = mix(float3(.328,.313,.323),float3(.792,.512,.371),smoothstep(.39,.654,y));
    float c = u*84.;
    float leaf = .015*hash12(float2(floor(c),2.5))*(1.-abs(fract(c)-.5)*2.);
    cedar = mix(cedar,float3(.142,.325,.382)+cedar*.24,bells.y*.82);
    cedar = mix(cedar,float3(.169,.139,.328)+cedar*.19,bells.z*.89);
    col = sheet(col,cedar,y-bank+leaf,px,.003);
    float fall = .501+.118*cos(u*4.+.5)+.012*sin(u*39.);
    col = sheet(col,mix(float3(.191,.258,.277),float3(.592,.368,.32),smoothstep(.38,.71,y)),y-fall,px,.009);
    col = mix(col,float3(.971,.712,.479),.39*silk(y-.661,.104));
    float rays = x/unit + .64*y;
    float beam = silk(rays-.247,.044)+.57*silk(rays-.164,.015)+.73*silk(rays-.499,.051);
    col += float3(.089,.068,.027)*beam*silk(y-.42,.229);
    if(air.sea>0. && y>.4) col = mix(col,breakers(col,u,y,px,t),air.sea);
    if(air.fog>0. && abs(y-.532)<.357*unit) {
        float haze = scorelight::mist(float2(u,(y-.532)/unit),t+.69);
        col = mix(col,float3(.874,.878,.817),.81*haze*air.fog);
        col = mix(col,cloud(col,float2(u-t*.018,(y-.591)/unit),cream,14.,pixel),.71*air.fog);
    }
    if(y>.35) col = town(col,uv,aspect,px,t);
    col = sheet(col,pine,back,px,.008);
    col = sheet(col,fir,front,px,.017);
    return mix(col,inkFog,shade);
}
}

namespace paper {
static inline bool valid(float2 cell) {
    return all(cell >= float2(0.)) && cell.x < 4. && cell.y < 5.;
}
static inline float4 tileAt(float2 cell, constant float4 *board) {
    return valid(cell) ? board[4 + int(cell.x) + 4*int(cell.y)] : float4(0.);
}
static inline float2 transform(float2 p,float4 a) {
    return p.x*a.xy + p.y*a.zw;
}
static inline float2 restore(float2 q,float4 a) {
    return float2(q.x*a.w-q.y*a.z,q.y*a.x-q.x*a.y)/(a.x*a.w-a.y*a.z);
}

// The lacquer base, sandstone drum and bronze lip are three distinct layers.
static inline float3 base(float3 col,float2 grid,float px,float4 axes,constant float4 *board) {
    float2 lift = restore(float2(0.,1.),axes);
    float2 cell = round(grid-lift*.186);
    float4 tile = tileAt(cell,board);
    if (!valid(cell) || tile.x==0.) return col;
    float2 p = grid-cell;
    float y = dot(p,normalize(lift));
    float2 axis = normalize(axes.xz);
    float x = dot(axis,p);
    float r = abs(x);
    float sun = .5+.5*x/.45;
    float m = length(p-.276*lift);
    float3 occlusion = mix(col,ink,.26*silk(m,.32)*(1.-smoothstep(.305,.457,m)));
    float3 stone = mix(ink,teal,sun);
    float shade = smoothstep(-.3,.38,x);
    stone += float3(.037,.086,.108)*shade;
    stone += float3(.043,.024,.015)*step(.0,sin(atan2(x,.28)*14.));
    float edge = length(p-lift*(.241-.091*r));
    col = mix(occlusion,stone,cut(max(edge-.323,-y),px));
    float shelf = length(p-lift*.13)-.425;
    float3 wall = mix(float3(.361,.187,.155),float3(.891,.438,.169),sun);
    if(tile.z>0.) wall = mix(ink,teal,sun*.78);
    wall += .291*brass*filament(shelf+.026,.009,px);
    col = mix(col,wall,cut(max(shelf,-y),px));
    float lip = length(p-lift*.057)-.448;
    col = mix(col,mix(umber,cream,sun*.91),cut(max(lip,-y),px));
    return col;
}

// Each chime is blown glass with a brass lip, a bead and a folded paper tail.
// The three cuts (round, faceted, fluted) also distinguish them without hue.
static inline float3 windBell(float3 col,float2 p,float mode,float px,float t,float strike) {
    if (abs(p.x)>.16 || abs(p.y)>.24) return col;
    float3 dye = mode<1.5 ? float3(.999,.509,.081)
               : mode<2.5 ? float3(.019,.789,.729) : float3(.716,.41,.967);
    p.x += (.11+p.y)*(.13*sin(t*2.7)+.36*sin(8.*strike)*strike);
    float2 body = p+float2(0.,.047);
    float belly = mode<1.5 ? length(body)-.084 : mode<2.5 ? abs(body.x)+.82*abs(body.y)-.095
                  : length(body*float2(.97,1.11))-.082-.016*sin(body.x*102.);
    float lid = max(belly,p.y-.0);
    float ribbon = max(max(abs(p.x)-.025,abs(p.y-.106)-.064),p.y-.139-abs(p.x)*.96);
    col *= 1.-.34*silk(length(body-float2(-.017,.019)),.115);
    col = mix(col,ink,cut(min(lid,ribbon)-.016,px));
    col = mix(col,mix(dye,cream,step(0.,p.x)*.49),cut(ribbon,px));
    float3 glaze = mix(dye*.49,dye,smoothstep(-.116,.009,p.x));
    glaze += cream*.51*silk(length(body-float2(.027,-.021)),.023);
    col = mix(col,glaze,cut(lid,px));
    col = mix(col,ink,cut(box(p,float2(.106,.021),.008),px));
    col = mix(col,brass,cut(box(p,float2(.097,.009),.007),px));
    col = mix(col,ink,cut(length(p-float2(0.,.035))-.033,px));
    col = mix(col,cream,cut(length(p-float2(0.,.032))-.019,px));
    col += (cream*.31+dye*.32)*strike*silk(length(body),.099);
    return col;
}

static inline float3 table(float3 col,float2 grid,float px,float4 axes,constant float4 *board,
                           float2 impact,float pulse,float t) {
    float2 cell = round(grid);
    float4 tile = tileAt(cell,board);
    if (tile.x==0.) return col;
    float2 p = grid-cell;
    float2 q = transform(p,axes);
    float r = length(p);
    bool station = tile.z>0.;
    bool on = tile.w>0.;
    float mode = board[25+int(board[24].x)+int(cell.y)][int(cell.x)];
    float strike = distance(cell,impact)<.06 ? pulse : 0.;
    float3 dye = mode<1.5 ? float3(.993,.469,.077) : mode<2.5 ?
                            float3(.012,.706,.676) : float3(.608,.354,.856);
    bool passed = on && board[3].w>=tile.w-1.;
    float near = smoothstep(-.54,.46,q.x-q.y);
    float3 stone = station ? mix(float3(.267,.502,.445),float3(.568,.79,.566),near)
                           : mix(float3(.84,.659,.452),float3(1.,.954,.804),near);
    float3 rim = mix(umber,cream,near);
    col = mix(col,rim,cut(r-.448,px));
    col = mix(col,stone,cut(r-.431,px));
    col = mix(col,ink,filament(r-.396,.013,px)*.64);
    col = mix(col,cream,filament(r-.369,.009,px)*.85);
    if (!station) {
        float dist = length(p+.022);
        col *= 1.-.29*silk(dist-.362,.027);
        float3 enamel = mix(float3(.903,.673,.441),float3(1.,.948,.804),near);
        enamel = mix(enamel,float3(.978,.674,.346),on?.34:0.);
        col = mix(col,enamel,cut(r-.356,px));
    }
    if (!station && r<.351) {
        float relief = .049*silk(r-.289,.064);
        col += float3(.92,.71,.45)*relief;
        col -= float3(.078,.067,.044)*filament(r-.296,.005,px);
    }
    if (r>.32 && r<.48) {
        float2 v = abs(p);
        float2 hole = float2(max(v.x,v.y),min(v.x,v.y));
        float pin = distance(hole,float2(.293,.262));
        col = mix(col,ink,cut(pin-.021,px));
        col = mix(col,cream,cut(length(hole-float2(.299,.268))-.013,px));
    }

    if (mode>0.) {
        col = mix(col,dye,filament(r-.397,.034,px));
        col = mix(col,cream,filament(r-.422,.006,px));
        col = mix(col,dye,.22*cut(r-.361,px));
        if (strike>0.) col += cream*strike*.57*filament(r-.425+.112*strike,.015,px);
    }
    // Active turntable rotates into its detent. A reduced-motion frame has no pulse.
    float sweep = 0.;
    if (!station && board[3].z<.5 && board[3].w<0. && distance(cell,impact)<.06)
        sweep = smoothstep(.36,.997,pulse);
    float theta = (tile.y-sweep)*1.570796327;
    float2 axis = float2(cos(theta),sin(theta));
    p = float2(dot(p,axis),dot(p,float2(-axis.y,axis.x)));
    float d = p.y;
    float along = p.x+.5;
    if (tile.x>1.) {
        d = length(p-.5)-.5;
        along = atan2(.5-p.x,.5-p.y)*.63662;
    }
    float stop = max(abs(p.x),abs(p.y))-.502;
    if (tile.z == 1. || tile.z == 3.) stop = max(stop,-.343-p.x);
    float fade = cut(stop,px);
    float a = abs(d);
    float3 road = mix(float3(.315,.209,.147),ink,.67);
    float3 edge = mix(umber,cream,.56);
    col *= 1.-fade*.29*silk(a,.173);
    col = mix(col,edge,fade*cut(a-.161,px));
    col = mix(col,road,fade*cut(a-.146,px));
    float sleeper = filament((fract(along*(tile.x>1.?6.:8.))-.5)*.129,.027,px);
    col = mix(col,float3(.648,.396,.231),fade*sleeper*cut(a-.114,px));
    float3 rail = on ? float3(1.,.885,.45) : float3(.795,.812,.754);
    col = mix(col,ink,filament(a-.077,.028,px)*fade);
    col = mix(col,rail,filament(a-.077,.015,px)*fade);
    if (on) {
        float glow = .76+.24*sin(t*3.4-6.28*along);
        col += float3(.336,.137,.017)*silk(a,.129)*glow*fade;
        col = mix(col,float3(1.,.957,.585),filament(d,.023,px)*fade);
        col += brass*filament(r-.418,.011,px)*.43;
        if (passed) {
            col += brass*.12*silk(r,.37);
            float wave = saturate((board[3].w-tile.w+1.)*2.2);
            col += cream*(.38*filament(r-wave*.427,.014,px)*(1.-wave));
        }
    }
    if (mode>0. && !station) {
        float2 normal = float2(-axis.y,axis.x);
        float2 anchor = tile.x>1. ? -.155*(axis+normal)
                         : normal*(transform(normal,axes).y>0. ? .283 : -.283);
        float2 local = q-transform(anchor,axes);
        col = windBell(col,local/.838,mode,px/.838,t+cell.x+3.*cell.y,strike);
    }
    return col;
}

// A model electric carriage, including its roof, cab windows and two lamps.
// Transform the vertical extrusion into train space to paint the visible faces.
static inline float3 carriage(float3 col,float2 grid,float px,float4 axes,float4 train) {
    float2 delta = grid-train.xy;
    if (dot(delta,delta)>.69) return col;
    float2 across = float2(-train.w,train.z);
    float2 up = restore(float2(0.,1.),axes);
    float2 v = float2(dot(up,train.zw),dot(up,across));
    float2 p = float2(dot(delta,train.zw),dot(delta,across));
    col *= 1.-.57*silk(max(0.,box(p-.041*v,float2(.384,.206),.083)),.058);
    float2 s = p*sign(v);
    float2 m = abs(v);
    float2 halfCar = float2(.369,.166);
    float2 axis = (halfCar-s)/max(m,.00001);
    float h = min(axis.x,axis.y);
    float2 front = s + m*h;
    bool cab = axis.x<axis.y;
    float edge = max(max(abs(front.x)-halfCar.x,abs(front.y)-halfCar.y),-h);
    edge = max(edge,h-.247);
    if (edge<px*1.5) {
        float x = cab ? front.y : front.x;
        float3 paint = mix(float3(.653,.101,.048),lacquer,cab?.46:1.);
        paint = mix(ink,paint,smoothstep(.021,.048,h));
        paint = mix(paint,cream,smoothstep(.097,.11,h));
        paint = mix(paint,brass,filament(h-.077,.005,px));
        float window = cab ? box(float2(x,h-.174),float2(.113,.049),.014)
                           : box(float2((fract((x+.36)*8.33)-.5)*.12,h-.176),float2(.043,.053),.008);
        // Thin painted frames hold warm sunset reflections in the windows.
        float glass = silk(h-.191+.37*x,.018)+.41*silk(h-.209+.37*x,.006);
        float3 pane = mix(ink,teal,smoothstep(.112,.23,h));
        pane += float3(.27,.353,.316)*glass + brass*.139*silk(h-.139,.022);
        paint = mix(paint,ink,cut(window-.009,px));
        paint = mix(paint,pane,cut(window,px));
        if (cab) paint = mix(paint,cream,filament(x,.008,px)*smoothstep(.11,.14,h));
        if (cab) paint += float3(.98,.787,.441)*silk(length(float2(abs(x)-.093,h-.071)),.028);
        col = mix(col,paint,cut(edge-.005,px));
    }
    p += .235*v;
    float roof = box(p,float2(.383,.176),.055);
    float3 shell = mix(float3(.578,.635,.594),cream,smoothstep(.0,.087,-roof));
    shell = mix(shell,ink,filament(roof+.012,.012,px));
    shell = mix(shell,lacquer,cut(box(float2(abs(p.x)-.309,p.y),float2(.022,.15)),px)*.94);
    float hatch = box(float2(abs(p.x)-.137,p.y),float2(.092,.079),.009);
    shell = mix(shell,teal,cut(hatch-.008,px)*.63);
    shell = mix(shell,cream,cut(hatch+.017,px)*.77);
    shell *= 1.-.32*filament((fract(p.y*29.)-.5)/29.,.006,px)*cut(hatch+.024,px);
    float2 bolt = abs(p)-float2(.259,.11);
    shell = mix(shell,umber,cut(length(bolt)-.013,px));
    shell = mix(shell,brass,cut(length(bolt+.004)-.008,px));
    float crest = abs(p.x)+.55*abs(p.y);
    shell = mix(shell,lacquer,cut(crest-.031,px));
    shell += cream*.54*filament(crest-.013,.006,px);
    col = mix(col,shell,cut(roof,px));
    return col;
}

// A cream station house, bell-tower and cloth pennant. Roof edges are
// hand-curved, the clock and lanterns are independent of the rotating decks.
static inline float3 station(float3 col,float2 p,float4 house,float px,float t,float run,float mode) {
    bool terminus = house.z == 3.;
    bool start = house.z == 1.;
    bool live = house.w > 0.;
    float k = terminus ? 1.18 : (start?.83:.98);
    p /= k;
    px /= k;
    if (abs(p.x)>.36 || p.y>.102 || p.y<-.924) return col;
    float3 lantern = float3(1.,.692,.236);
    float3 glass = live ? float3(.997,.787,.346):float3(.095,.263,.30);
    float arrive = run<0. || !live ? 0. : silk(run+1.-house.w,.42);
    col *= 1.-.48*silk(length(p*float2(1.,3.6)),.154);
    float2 q = p;
    q.y += .24;
    float3 paint = terminus ? lacquer:teal;
    if (start) paint = float3(.76,.178,.066);
    float extent = terminus?.163:.177;

    float flagpole = terminus ? -.643 : -.44;
    if (mode>0.) {
        // Hang tuned station chimes from the roof mast, clear of the train.
        float2 hook = float2(.066,flagpole-.118);
        float post = min(stroke(p,hook,hook+float2(0.,.291)),
                         stroke(p,hook,hook+float2(.157,0.)));
        col = mix(col,ink,cut(post-.014,px));
        col = mix(col,brass,cut(post-.005,px));
        float2 bell = p-hook-float2(.124,.112);
        col = windBell(col,bell/.84,mode,px/.84,t+house.x,arrive);
    } else {
        float sway = .012*sin(t*2.8+p.x*15.);
        col = mix(col,ink,cut(box(p-float2(.071,flagpole+.09),float2(.008,.113)),px));
        float2 fp = p-float2(.071,flagpole+sway);
        float flag = max(abs(fp.y)-.043+fp.x*.11,max(-fp.x,fp.x-.137+abs(fp.y)*.83));
        col = mix(col,live?float3(.996,.778,.199):float3(.97,.263,.076),cut(flag,px));
        col = mix(col,cream,cut(length(p-float2(.067,flagpole-.029))-.017,px));
    }

    float base = box(p-float2(0.,-.043),float2(extent+.019,.049),.017);
    col = mix(col,ink,cut(base,px));
    if (terminus) {
        col = mix(col,umber,cut(box(q+float2(0.,.101),float2(.105,.138)),px));
        col = mix(col,cream,cut(box(q+float2(-.027,.101),float2(.077,.138)),px));
        float2 face = q+float2(-.027,.153);
        // A handful of musical seconds on the miniature clock.
        float turn = max(run,0.)*1.0472;
        float2 hand = float2(sin(turn),-cos(turn))*.044;
        col = mix(col,brass,cut(length(face)-.078,px));
        col = mix(col,ink,cut(length(face)-.067,px));
        col = mix(col,mix(cream,brass,arrive*.64),cut(length(face)-.056,px));
        col = mix(col,umber,cut(min(stroke(face,float2(0.),float2(.03,.005)),
                                   stroke(face,float2(0.),hand))-.007,px));
        float eave = q.y+.249+.036*pow(abs(q.x)/.145,2.);
        col = mix(col,paint,cut(max(abs(q.x)-.146+max(0.,-eave-.013)*1.55,abs(eave)-.038),px));
        col = mix(col,ink,cut(max(abs(q.x)-.147,abs(eave-.038)-.012),px));
    }
    float wall = box(p+float2(0.,.128),float2(extent,.101),.004);
    float3 paper = p.x<-.088?float3(.633,.33,.188):cream;
    col = mix(col,paper,cut(wall,px));
    float window = box(float2(abs(p.x-.042)-.054,p.y+.117),float2(.036,.066));
    col = mix(col,ink,cut(window-.009,px));
    glass += cream*(.093+.21*silk(p.y+.141-.42*p.x,.015));
    col = mix(col,glass,cut(window+.006,px));
    col = mix(col,umber,cut(max(abs(p.x-.042)-.09,abs(p.y+.135)-.007),px));
    col = mix(col,ink,cut(box(p+float2(.13,.121),float2(.019,.041)),px));
    float roof = q.y+.023*pow(abs(q.x)/.221,2.);
    float roofD = max(abs(q.x)-.222+max(0.,-roof)*1.06,abs(roof)-.056);
    col = mix(col,mix(paint,ink,.47),cut(roofD-.012,px));
    float3 roofTile = mix(paint,float3(.998,.574,.297),.22*smoothstep(-.11,.17,q.x));
    roofTile *= 1.-.19*filament((fract(q.x*27.)-.5)/27.,.005,px);
    col = mix(col,roofTile,cut(roofD,px));
    col = mix(col,ink,cut(max(abs(q.x)-.226,abs(roof-.057)-.014),px));
    col = mix(col,brass,cut(max(abs(q.x)-.177,abs(roof+.055)-.008),px));
    float2 lamp = p-float2(-.168,-.118);
    col = mix(col,lantern,cut(box(lamp,float2(.022,.038),.019),px));
    col += lantern*(.23+.54*arrive)*silk(length(lamp),.062);
    col += lantern*.31*arrive*silk(length(p+float2(.0,.086)),.151);
    return col;
}

static inline float3 cedar(float3 col,float2 p,float size,float3 leaf,float px) {
    p/=size;
    px/=size;
    float trunk = box(p+float2(0.,.084),float2(.014,.102));
    col = mix(col,ink,cut(trunk,px));
    float y = p.y+.38;
    float d = max(-y,max(abs(p.x)-y*.374,y-.304));
    d = min(d,max(-y+.078,max(abs(p.x)-y*.509,y-.245)));
    d = min(d,max(-y,max(abs(p.x)-y*.639,y-.164)));
    float3 tint = mix(leaf*.56,leaf,smoothstep(-.013,.009,p.x));
    return mix(col,tint,cut(d,px));
}

// Two small gardens outside the right of way. Layered paper strata taper
// down to a swinging brass weight and a cloth streamer.
static inline float3 grove(float3 col,float2 p,float px,float t,bool mill) {
    if (abs(p.x)>.53 || abs(p.y)>.946) return col;
    float sway = .018*sin(1.1*t+p.x);
    p.y -= sway;
    float d = length(float2(p.x,p.y*2.71));
    float plate = abs(p.x)+.71*max(0.,p.y-.084)-.377;
    float tip = max(plate,max(p.y-.477,-p.y));
    float3 shade = mix(teal*.49,teal,step(.01,p.x));
    float facet = fract((p.x/max(.13,.613-p.y)) * 4.4);
    shade *= .84+.31*facet;
    shade += float3(.117,.052,.021)*step(.67,facet);
    shade = mix(shade,umber,filament(p.y+.234*p.x-.247,.026,px)*.56);
    shade += float3(.315,.189,.114)*filament(p.y+.234*p.x-.219,.008,px);
    float pull = p.x + (p.y-.38)*.179*sin(1.52*t+.4);
    col = mix(col,brass,cut(max(abs(pull)-.008,abs(p.y-.514)-.125),px));
    col = mix(col,brass,cut(abs(pull)*1.3+abs(p.y-.623)-.053,px));
    col = mix(col,shade,cut(tip,px));
    float wall = length(float2(p.x,p.y*2.71-.205));
    col = mix(col,umber,cut(wall-.387,px));
    col = mix(col,brass,cut(wall-.369,px));
    col = mix(col,float3(.315,.503,.291),cut(d-.389,px));
    col = mix(col,float3(.736,.739,.396),cut(d-.336,px));
    col = cedar(col,p+float2(.218,.025),1.148,teal*1.36,px);
    col = cedar(col,p+float2(.271,-.036),.665,teal*.89,px);
    col = cedar(col,p+float2(.107,-.019),.792,teal*1.26,px);
    if(mill) {
        p.x -= .079;
        float tower = max(abs(p.x)-.141-p.y*.146,abs(p.y+.153)-.211);
        col = mix(col,mix(float3(.813,.488,.242),cream,step(-.04,p.x)),cut(tower,px));
        col = mix(col,teal,cut(box(p+float2(.018,.012),float2(.041,.079),.027),px));
        col = mix(col,umber,cut(max(abs(p.x)-.164,abs(p.y+.298)-.019),px));
        float roof = max(abs(p.x)*.91-p.y-.469,p.y+.316);
        col = mix(col,lacquer,cut(roof,px));
        float2 prop = p+float2(0.,.326);
        float phase = t*.57+.22;
        float2 dir = float2(cos(phase),sin(phase));
        float2 rotor = float2(dot(prop,dir),dot(prop,float2(-dir.y,dir.x)));
        float2 wing = abs(rotor);
        wing = float2(max(wing.x,wing.y),min(wing.x,wing.y));
        col = mix(col,umber,cut(box(wing-float2(.158,0.),float2(.171,.009)),px));
        float sail = box(wing-float2(.237,0.),float2(.116,.039),.003);
        col = mix(col,cream,cut(sail,px));
        col = mix(col,lacquer,cut(sail,px)*filament(wing.x-.309,.012,px));
        col = mix(col,ink,cut(length(prop)-.049,px));
        col = mix(col,brass,cut(length(prop)-.031,px));
    } else {
        col = cedar(col,p+float2(-.11,.026),1.428,teal*1.1,px);
        float2 c = p-float2(.139,-.108);
        col = mix(col,ink,cut(box(c-float2(0.,.125),float2(.019,.073)),px));
        col = mix(col,lacquer*.81,cut(length(c+float2(.066,.027))-.132,px));
        col = mix(col,lacquer,cut(length(c-float2(.04,-.084))-.116,px));
        col = mix(col,mix(lacquer,brass,.54),cut(length(c-float2(.096,.007))-.088,px));
        col = mix(col,brass,cut(length(c-float2(.008,-.026))-.063,px));
        float2 falls = p-float2(-.062,.193);
        float width = .046+.012*sin(falls.y*28.-1.2*t);
        float water = cut(abs(falls.x)-width,px)*smoothstep(-.135,-.082,falls.y)
                    *(1.-smoothstep(.094,.542,falls.y));
        col = mix(col,mix(float3(.348,.742,.673),cream,.42+.24*sin(falls.x*151.+falls.y*9.-1.48*t)),water);
    }
    return col;
}

// A quiet pair of golden chrysanthemums over the ridge on reaching the terminus.
static inline float3 festival(float3 col,float2 uv,float aspect,float px,float seconds) {
    if (seconds<0. || seconds>2.27 || uv.y>.457) return col;
    float side = min(aspect,1.);
    for (int index=0;index<2;index++) {
        float age = seconds-.42*float(index);
        if (age<0. || age>1.78) continue;
        float2 source = index==0 ? float2(.257,.185) : float2(.73,.163);
        float2 p = (uv-source)*float2(aspect,1.)/side;
        p.y -= .032*age*age;
        if (length(p)>.216) continue;
        float angle = atan2(p.y,p.x)+float(index);
        float cycle = (fract(angle*3.81972+.5)-.5)*.261799;
        float r = length(p);
        float reach = (.164+.025*cos(12.*angle))*(1.-exp(-2.7*age));
        float width = max(px/side,.0021);
        float dot = silk(r-reach,width*1.8);
        float streak = silk(r-reach+.018,.021)*.44;
        float ray = (dot+streak)*silk(r*cycle,width*.75);
        col += mix(brass,cream,.58)*(ray+.26*silk(r-reach,.011))
             *smoothstep(.0,.11,age)*(1.-smoothstep(.29,1.78,age));
    }
    return col;
}

static inline float3 railway(float3 col,float2 uv,float aspect,float px,constant LoomFrame &f,
                             constant float4 *board) {
    float4 axes = board[0];
    float scale = board[1].z;
    float2 metric = float2(aspect,1.);
    float2 midpoint = float2(1.5,2.);
    float2 grid = restore((uv-board[1].xy)*metric/scale,axes)+midpoint;
    float2 impact = restore((f.light.xy-board[1].xy)*metric/scale,axes)+midpoint;
    if (any(grid<float2(-1.85)) || any(grid>float2(4.85,5.85))) return col;
    if (uv.y>.794) return col;
    px = px/scale;
    float millTime = f.time+scorelight::read(f.climate).wind*.71*sin(.72*f.time);
    if(board[8].x==0. && board[9].x==0.) {
        col = grove(col,transform(grid-float2(.16,1.21),axes),px,millTime,true);
    }
    if(board[19].x==0. && board[18].x==0.) {
        col = grove(col,transform(grid-float2(2.872,3.22),axes),px,f.time,false);
    }
    scorelight::Air air = scorelight::read(f.climate);
    col = base(col,grid,px,axes,board);
    col = table(col,grid,px,axes,board,impact,f.light.z,f.time);
    if(air.music>0. && tileAt(round(grid),board).x>0.) {
        float2 p = grid-round(grid);
        float glint = filament(length(p)-.425,.008,px)*silk(p.x+.33-.69*air.pitch,.127);
        col += cream*glint*air.music;
    }
    float2 plane = transform(grid-midpoint,axes);
    for (int i=0; i<int(board[24].x); i++) {
        float4 house = board[25+i];
        float mode = float((int(board[24].z) >> (2*i)) & 3);
        col = station(col,plane-house.xy,house,px,f.time,board[3].w,mode);
    }
    float2 signal = transform(grid-board[3].xy,axes);
    if (board[3].z<.5) {
        col = mix(col,ink,cut(length(signal)-.088,px));
        col = mix(col,cream,cut(length(signal)-.070,px));
        col = mix(col,float3(.974,.126,.039),cut(length(signal)-.051,px));
        col += lacquer*(.20+.13*sin(f.time*3.4))*silk(length(signal),.142);
    }
    float2 engine = grid-board[2].xy;
    float head = dot(engine,board[2].zw);
    if (head>.33 && head<.824 && board[3].w>=0.) {
        float beam = dot(engine,float2(-board[2].w,board[2].z));
        col += cream*.249*silk(abs(beam)-.087,head*.167)*silk(head-.35,.192);
    }
    col = carriage(col,grid,px,axes,board[2]);
    return col;
}
}

fragment float4 paperRailFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                   constant float4 *board [[buffer(1)]]) {
    float aspect = f.resolution.x/f.resolution.y;
    float px = 1./f.resolution.y;
    scorelight::Air air = scorelight::read(f.climate);
    float4 bells = board[30+int(board[24].x)];
    float3 col = paper::landscape(in.uv,aspect,px,f.time,board[1].w,f.light,f.edition.x,air,bells);
    if(air.rain>0.) {
        float scale = min(aspect,1.);
        float2 p = in.uv*float2(aspect,1.)/scale;
        float fade = smoothstep(.068,.186,in.uv.y)*(1.-smoothstep(.642,.782,in.uv.y));
        float rain = scorelight::rain(p,f.time,px/scale);
        col = mix(col,float3(.871,.967,1.),rain*air.rain*fade*.75);
    }
    // Cut-paper flecks crossing the valley at two speeds, always behind the controls.
    if (in.uv.y>.137 && in.uv.y<.793) {
        float2 q = in.uv*float2(aspect,1.)/min(aspect,1.);
        q.x += .047*sin(5.*q.y+f.time*.87)-f.time*.046;
        q.x += air.wind*.172*sin(f.time*.82+q.y*2.3);
        q.y -= f.time*.058;
        float2 grid = q*4.3;
        float2 rnd = hash22(floor(grid));
        float2 p = fract(grid)-.15-rnd*.70;
        float flip = sin(22.*rnd.x+f.time*(.71+rnd.y));
        float angle = 6.283*rnd.y + .78*flip;
        float2 dir = float2(cos(angle),sin(angle));
        p = float2(dot(p,dir),dot(p,float2(-dir.y,dir.x)));
        p.y += 2.94*p.x*p.x;
        float fleck = length(p*float2(.71+.17*flip,1.81+.85*flip));
        float fade = smoothstep(.14,.27,in.uv.y)*(1.-smoothstep(.698,.787,in.uv.y));
        float alpha = paper::cut(fleck-.024,px*4.3/min(aspect,1.))*fade;
        float3 leaf = mix(paper::cream,paper::brass,rnd.y);
        leaf = mix(leaf,mix(paper::lacquer,paper::brass,rnd.x),air.wind);
        col = mix(col,leaf,alpha*.81*(1.-.88*air.rain-.53*air.storm));
    }
    if (board[3].z>.5) col = paper::festival(col,in.uv,aspect,px,board[3].w-board[24].y);
    col = paper::railway(col,in.uv,aspect,px,f,board);
    // Keep the mountain paper warm beneath the carriage's moving highlights.
    col = col/(1.+.765*max(0.,col-.946));
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
