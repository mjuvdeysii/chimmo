// The line above the estuary. An oblique camera looks across a brass
// instrument. All distances on the table are in turntable diameters.
namespace paper {
constant float3 ink = float3(.031,.088,.107);
constant float3 teal = float3(.101,.258,.249);
constant float3 cream = float3(1.,.931,.761);
constant float3 brass = float3(.925,.698,.401);
constant float3 lacquer = float3(.591,.237,.139);
constant float3 umber = float3(.272,.17,.117);

static inline float cut(float distance, float px) {
    return 1.-smoothstep(-px*.826,px*.826,distance);
}
static inline float box(float2 p, float2 size, float round = 0.) {
    float2 d = abs(p)-size+round;
    return length(max(d,0.))+min(max(d.x,d.y),0.)-round;
}
static inline float stroke(float2 p, float2 start, float2 end) {
    float2 d = end-start;
    return length(p-start-d*saturate(dot(p-start,d)/max(dot(d,d),.00001)));
}

// The silk envelope catches the last direct sun above the viaduct.
// Each switch chime relights the burner. The suspended basket trails
// the envelope a little when the air changes direction.
static inline float3 aerostat(float3 col,float u,float y,float aspect,float px,
                              float t,float stage,float wide,float wind,float beat) {
    if(y<.141 || y>.349) return col;
    float unit=min(1.,aspect);
    // Near square layouts swing the locomotive towards the upper left.
    // Give the basket a clear interval beside the turning miniature.
    float edge=smoothstep(.59,.94,aspect)*(1.-smoothstep(1.146,1.95,aspect));
    float origin=-(.305+.114*edge)*aspect/unit+(.047-.028*edge)*sin(.062*t+stage*.43);
    float s=min(.039,unit*.054);
    float level=.226-.014*wide+.009*wind+.008*sin(.138*t+.78);
    float2 p=float2(u-origin,(y-level)/unit)*(unit/s);
    if(abs(p.x)>1.286 || p.y < -1.13 || p.y>2.061) return col;
    float e=px*unit/s;
    p.x-=p.y*(.042*sin(.63*t)+.097*wind);
    float3 dark=float3(.173,.118,.123);
    float3 dye=mix(float3(.767,.241,.128),float3(.081,.439,.416),smoothstep(.14,.874,sin(stage*1.573)));
    // The lower panels taper to a narrow mouth. Shared coordinates keep
    // the stitched seams and gilded scallops on the same surface.
    float shoulder=1.-smoothstep(.032,1.347,p.y);
    float spread=.198+.789*shoulder;
    float tip=min(.0,p.y);
    float r=length(float2(p.x/spread,tip));
    float phi=asin(clamp(p.x/max(.011,spread*sqrt(max(.0,1.-tip*tip))),-1.,1.));
    float gores=phi*2.226+.206+.174*sin(.13*t);
    float fold=abs(fract(gores)-.5);
    float hull=max((r-.984+.067*fold*fold)*spread,p.y-1.308);
    float fire=.26+.231*powr(.5+.5*cos(t*1.1),4.)+.57*beat;
    if(hull<1.6*e) {
        float day=saturate(.34+.583*p.x-.427*p.y);
        float alternate=step(.5,fract(gores*.5));
        float3 light=mix(cream,float3(1.,.722,.398),.44);
        float3 cloth=mix(dye,light,alternate*.849);
        float seam=fold*fold;
        float scallop=abs(p.y-.316+.478*seam);
        cloth=mix(cloth,teal,cut(scallop-.124,e));
        cloth=mix(cloth,brass,cut(abs(scallop-.146)-.027,e));
        cloth=mix(cloth,dark,.73*cut(p.y+.893,e));
        cloth*=.684+.438*day-.619*seam;
        cloth=mix(cloth,dark,.614*smoothstep(.16,1.266,p.y));
        float z=sqrt(max(.0,1.-r*r));
        cloth+=light*(.336*silk(p.x-.312,.62)*z*day+.457*silk(r-.96,.04+e)*day);
        cloth+=float3(1.,.427,.121)*fire*silk(p.y-.867,.496)*(.48+.931*z);
        cloth=mix(cloth,dark,.134*silk(.5-fold,.052+e));
        col=mix(col,cloth,cut(hull,e));
    }
    if(p.y>.841) {
        float tether=max(abs(abs(p.x)-.288+.089*p.y)-.017,abs(p.y-1.464)-.234);
        float basket=box(p-float2(0.,1.737),float2(.164,.143),.048);
        float rim=box(p-float2(0.,1.648),float2(.186,.033),.014);
        col=mix(col,dark,cut(min(min(tether,basket),rim),e));
        col+=brass*.53*cut(rim,e);
        col+=brass*.42*cut(max(abs(p.y-1.753)-.057,abs(p.x-.027)-.109),e);
        col+=cream*.389*fire*silk(p.x,.084)*silk(p.y-1.369,.096);
        col+=float3(1.,.449,.177)*fire*silk(p.x,.227)*silk(p.y-1.348,.287);
    }
    return col;
}

// A ribbon of houses seen through the passes. Their stepped roofs sit
// at fixed contour heights, so the windows do not slide as fog blows by.
static inline float3 hamlet(float3 col,float u,float y,float unit,float px,
                           float wood,float3 mist,float3 sunset,float beat) {
    float h=(y-wood)/unit;
    if(h<-.164 || h>.064) return col;
    float row=u*9.91;
    float id=floor(row);
    float2 seed=hash22(float2(id,34.63));
    if(seed.x<.329) return col;
    float center=(id+.5)/9.91;
    float root=.634+.057*sin(7.6*center+.4)+.021*cos(19.*center);
    float2 p=float2(u-center,(y-root)/unit+.007+.008*seed.x);
    float x=(seed.y>.616 ? -p.x : p.x)+.008*seed.y;
    // A narrow smithy, a pitched roof, a low lean-to at its sunny wall.
    float height=.029+.052*seed.y*seed.y;
    float width=.014+.013*seed.x;
    float slope=abs(x+.003)*(.437+.364*seed.y);
    float eave=p.y+height-slope;
    float wing=p.y+height*.593-.237*abs(x-width);
    float d=min(max(-eave,abs(x)-width),max(-wing,abs(x-width)-.013));
    float chimney=max(abs(x+.48*width)-.002,-height-.007-p.y);
    d=min(d,chimney);
    if(d>px || p.y>.051) return col;
    float3 slate=mix(ink,mist,.083+.11*seed.y);
    float3 plaster=mix(slate,sunset,.24*smoothstep(-.003,.002,x));
    float sill=x>width ? wing : eave;
    float3 wall=mix(plaster,slate*.743,cut(sill-.005,px));
    wall+=brass*.147*silk(sill-.004,.0015+px)*step(.0,x);
    float2 pane=float2(x,p.y+height-.021)*float2(91.,68.);
    float2 q=(fract(pane)-.5)/float2(91.,68.);
    float window=box(q,float2(.002,.0037),.0006);
    float lamp=smoothstep(.263,.798,hash12(floor(pane)+id));
    lamp*=smoothstep(.006,.013,sill)*(.492+.43*beat+.196*seed.x);
    wall+=brass*lamp*(.784*cut(window,px)+.326*silk(length(q),.005));
    float fade=smoothstep(-.164,-.104,h)*(1.-smoothstep(.014,.051,p.y));
    return mix(col,wall,.697*cut(d,px)*fade);
}

// At an integer y the upper lattice pair has zero weight. Reuse the
// same quintic fade and the exact two contributing x-gradients.
static inline float rowGradient(float x,float y) {
    float2 p=float2(floor(x),y);
    float f=fract(x);
    float u=f*f*f*(f*(f*6.-15.)+10.);
    return mix(grad2(p).x*f,grad2(p+float2(1.,0.)).x*(f-1.),u)*.5;
}

// The railway crosses the same estuary at a higher altitude. Screen-space
// positions of the switches are entirely independent of the valley behind it.
static inline float3 landscape(float2 uv,float aspect,float px,float t,float stage,float4 note,float phrase,
                                scorelight::Air air,float4 bells) {
    float unit=min(1.,aspect), pixel=px/unit;
    float u=(uv.x-.5)*aspect/unit, y=uv.y;
    float wide=smoothstep(.95,1.83,aspect);
    float sunX=mix(.263,.64,wide);
    float2 sun=float2(u-sunX,(y-.224)/unit);
    float3 water=float3(.051,.133,.141);
    if(y>.844) return ink*.44;
    float autumn=.5+.5*cos((stage-1.)*1.2);
    float3 dusk=mix(float3(.128,.283,.319),float3(.26,.249,.296),autumn);
    float3 dawn=mix(float3(.677,.78,.733),float3(.98,.654,.431),autumn);
    float3 hue=pigment(bells.xyz,float3(.147,.031,-.064),float3(-.128,.081,.06),float3(.01,-.102,.117));
    float3 sky=dusk*(1.-.48*air.storm)+.46*hue;
    float3 amber=mix(dawn+hue,float3(.482,.653,.659),.71*air.rain+.21*air.sea);
    amber=mix(amber,float3(.541,.764,.682),air.brook*.52);
    amber=mix(amber,float3(.474,.379,.441),.77*air.storm);
    float3 col=mix(float3(.041,.104,.143),sky,smoothstep(.063,.154,y));
    col=mix(col,amber,smoothstep(.114,.259,y));
    float3 mist=mix(amber,cream,.38+.26*air.fog);
    if(y<.397) {
        float r=length(sun);
        float rad=.074+.016*unit;
        float glow=silk(r,rad*2.6);
        col+=float3(.261,.194,.108)*glow*(1.+.37*bells.w);
        col+=float3(.061,.036,.023)*silk(r,rad*5.12);
        float2 layer=float2(u*2.65+t*(.013+air.wind*.047),y*42.+sin(u*3.2));
        float vapor=fbm2(layer);
        float veil=smoothstep(.442,.782,vapor)*silk(y-.19,.097);
        float3 disc=mix(float3(1.,.987,.878),float3(1.,.864,.648),smoothstep(-rad,rad,sun.y));
        float bloom=silk(r-rad,.032);
        col=mix(col,disc,cut(r-rad,pixel)*(.98-.56*air.storm));
        col+=cream*bloom*.072;
        // A thin ribbon of sunlit cirrus grazes the lower limb.
        float wisp=silk(y-.24+.031*u+.048*(vapor-.5),.012);
        col=mix(col,mist,veil*.44+.153*wisp);
        col+=float3(.056,.038,.026)*wisp*glow;
        if(y>.16 && y<.269 && u<-.074 && u>-.42) {
            float flock=u+.274-.031*sin(.271*t);
            for(int i=0;i<4;i++) {
                float j=float(i), span=.016-.0015*j;
                float x=abs(flock-.044*j)/span;
                float v=(y-.196)/unit-.021*sin(2.24*j)-.07*flock;
                float wing=span*x*(.83-.48*x+.43*sin(t*1.6-j*2.31));
                col=mix(col,ink,.79*filament(v+wing,.0013,pixel)*(1.-smoothstep(.38,1.,x)));
            }
        }
    }
    // Treetops can displace the first bank down by at most .052, even
    // allowing a unit gradient to span a complete cell diagonal. Leave
    // the full filtering footprint outside that conservative bound.
    float near=.508+.043*sin(8.3*u)+.026*cos(14.*u);
    bool behindBank=y>=near+.052+px*1.19+pixel*.782;
    // Test the viaduct and the ridges front to back. At a fractional
    // edge we still paint every layer behind the stone, including the mist.
    bool span = y>.311 && y<.622 && !behindBank;
    float py = (y-(.37+.033*u))/unit;
    float tx = (u+.044)/.22;
    float local = (fract(tx)-.5)*.22;
    float archY=min(0.,py-.132);
    float arch=length(float2(local,archY))-.089;
    float inner=length(float2(local-.009,archY-.005))-.089;
    float coverage=min(max(arch,inner),py);
    if(y>.184 && y<.622 && !behindBank && !(span && coverage>=pixel)) {
        float tint=fbm2(float2(10.*u-13.*y,4.4*y));
        float v=y-.342+.026*cos(9.1*u)+.018*sin(u*18.+.5)+.047*(tint-.5);
        v+=unit*.035*rowGradient(51.*u+2.4*y,2.);
        if (v<1.22*px) {
            float n=fbm3(float2(u*7.1,stage*.247));
            float middle=y-.294+.035*cos(8.1*u+.9)+.017*sin(17.5*u+1.2)+.039*(tint-.5);
            float bluffEdge=middle+.029*(n-.5);
            float backlight=silk(u-.041,.283);
            if (bluffEdge<px) {
                float key=u+.16;
                float ridge=.196+unit*(.116*abs(sin(key*4.6))+.113*abs(key));
                ridge+=unit*(.194*(n-.5)+.032*(gradNoise2D(float2(u*86.,1.5))-.5));
                // The distant crags taper into mist before they reach the pixel grid.
                float crest=gradNoise2D(float2(234.*u,1.71))-.5;
                ridge+=unit*.012*crest*(1.-smoothstep(.093,.49,234.*pixel));
                float rock=y-max(.186,ridge);
                float valleyDepth=y-.196-unit*(.106*abs(sin(key*4.6))+.09*abs(key));
                float3 stone=mix(dusk,amber,.204+.239*smoothstep(-.14,.19,key)+.37*(tint-.5));
                stone=mix(stone,mist,.81*smoothstep(-.014,.167,valleyDepth+.041*(tint-.5)));
                float rim=silk(rock,.0062)+.37*silk(rock,.032);
                stone+=float3(.184,.127,.073)*rim*backlight;
                col=mix(col,stone,smoothstep(-1.6*px,1.6*px,rock));
            }
            float3 bluff=mix(dusk,amber,.268+.398*smoothstep(0.,.088,middle));
            bluff+=mist*backlight*.081*silk(middle-.024,.029);
            col=mix(col,bluff,smoothstep(-px,px,bluffEdge));
        }
        float3 ridgeInk=mix(water,amber,.292+.353*smoothstep(.01,.123,v));
        ridgeInk+=float3(.119,.079,.056)*silk(u-sunX+.059,.25)*silk(v,.054);
        col=mix(col,ridgeInk,smoothstep(-1.22*px,1.22*px,v));
        float haze=fbm2(float2(2.96*u+t*.029,y*52.+sin(u*5.4)));
        col=mix(col,mist,silk(y-.304,.084)*haze*(.583+.274*air.fog));
    }
    col=aerostat(col,u,y,aspect,pixel,t,stage,wide,air.wind,max(bells.w,note.z));
    // Stone viaduct. The second arch is the oblique face of the soffit.
    if (span) {
        float bevel=filament(arch-.0063,.0041,pixel);
        float trestle=smoothstep(-.001,.033,py);
        float sunward=.5+.5*sin(local*28.55993);
        float foot=smoothstep(.008,.273,py);
        float3 stone=mix(water,dusk,.54);
        stone=mix(stone,float3(.311,.239,.291),air.storm*.77);
        float3 edgeLight=float3(.234,.143,.072);
        float3 bridge=stone+edgeLight*(.17+.23*sunward)*trestle;
        bridge*=.746+.234*smoothstep(.003,.081,py);
        float glint=silk(arch-.011,.014)*trestle;
        bridge+=edgeLight*(.326*bevel+.417*glint)*(.264+sunward);
        float fascia=filament(py-.017,.002,pixel)+.7*filament(py-.023,.001,pixel);
        bridge+=edgeLight*.318*fascia;
        // A joint in the stone follows the arch into the vertical piers.
        // Broad keystones carry a little reflected light from the valley.
        if(abs(arch-.02)<.021) {
            float angle=atan2(local,max(.0001,-archY));
            float bond=abs(fract(4.139*angle+.5)-.5);
            bridge*=1.-.141*silk(bond,.082)*smoothstep(.0,.021,-archY)*silk(arch-.014,.021);
            bridge+=brass*.212*silk(local,.014)*silk(arch-.013,.015);
        }
        float3 soffit=mix(ink*.796,umber,.16+.274*sunward);
        bridge=mix(bridge,soffit,1.-smoothstep(-pixel,pixel,inner));
        bridge=mix(bridge,mist,.267*foot+.129*silk(u-sunX,.297)*trestle);
        col=mix(col,bridge,smoothstep(-pixel,pixel,coverage));
        col=mix(col,umber,filament(py,.0042,pixel)*.77);
        col=mix(col,cream,filament(py-.009,.0015,pixel)*.56);
        float poles = max(abs(local)-.002,abs(py+.015)-.018);
        col = mix(col,umber,cut(poles,pixel)*.83);
        col = mix(col,umber,filament(py+.029+.003*cos(tx*6.283),.00082,pixel)*.74);
        float localTrain = fract(.29+t*.025)*3.-1.5-u;
        if(localTrain>-.003 && localTrain<.283 && abs(py+.014)<.011+sqrt(pixel*pixel+.000007)) {
            float car = fract(localTrain/.07)-.5;
            float railcar = box(float2(car*.07,py+.014),float2(.034,.011),.003);
            // Account for the travel of the distant carriages during a
            // display interval. Keep their outline sharp along the rails.
            float pane=sqrt(pixel*pixel+.000007);
            float3 paint = mix(cream,lacquer,smoothstep(-.009-pixel,-.009+pixel,py));
            paint = mix(paint,teal,.79*filament(py+.016,.0039,pixel)
                        *filament((fract(car*5.)-.5)*.014,.004,pane));
            float ends=cut(abs(localTrain-.14)-.139,pane);
            col = mix(col,paint,ends*cut(railcar,mix(pixel,pane,smoothstep(.36,.47,abs(car)))));
        }
    }
    if(y>.338) {
        float wood=.634+.057*sin(7.6*u+.4)+.021*cos(19.*u);
        float detail=fbm2(float2(14.3*u,2.));
        float forest=hash12(float2(floor(196.*u),3.91));
        float canopy=1.-smoothstep(.047,.48,abs(fract(196.*u)-.5));
        // Integrate height and silhouette together. Averaging only the
        // silhouette leaves a discontinuity at every tree boundary.
        float crowd=smoothstep(.12,.58,196.*pixel);
        float tree=mix(canopy*(.0019+.0052*forest),.00225,crowd);
        float treetops=tree+.056*(detail-.5);
        float bankAA=px*1.19+pixel*mix(.463,.782,forest)*(1.-crowd);
        float valleyDrift=.5+rowGradient(49.*u,17.);
        float front=y-wood+treetops+.023*(valleyDrift-.5);
        if (front<bankAA) {
            float3 first=mix(water,mist,.146*smoothstep(.421,.682,y));
            col=mix(col,first,smoothstep(-bankAA,bankAA,y-near+treetops+.016*(valleyDrift-.5)));
            float skyLight=silk(y-.588,.119)*(.26+.63*air.fog)*smoothstep(.347,.454,y);
            float valley=gradNoise2D(float2(2.1*u+.022*t,y*28.));
            col=mix(col,mist,valley*skyLight);
            col+=float3(.131,.078,.032)*silk(u-.055+.52*(y-.42),.306)*silk(y-.497,.107)*smoothstep(.342,.417,y);
            col=hamlet(col,u,y,unit,pixel,wood,mist,amber,max(bells.w,note.z));
        }
        col=mix(col,mix(water,ink*.44,smoothstep(.644,.833,y)),smoothstep(-bankAA,bankAA,front));
        if(front<.047 && front>-.054) {
            float2 id=float2(u*68.,(y+.014*detail)*139.);
            float2 seed=hash22(floor(id));
            float2 d=fract(id)-.5;
            float glow=silk(d.x,.221)*silk(d.y,.159);
            // Cluster warm windows in the folds of the foothills.
            float lamps=smoothstep(.887,.993,seed.y)*silk(front+.015,.016);
            float village=.24+.76*silk(valleyDrift-.518,.125);
            col+=brass*(.626*glow+.12*silk(length(d),.38))*lamps*village;
        }
        // Narrow brushstrokes of light on the water below the line.
        if(y>.688) {
            float2 q=float2(3.4*u,141.*y-.83*t);
            float tide=gradNoise2D(q);
            float haze=silk(u-.155+.093*tide,.193);
            col+=mist*silk(tide-.713,.082)*haze*(.113+.083*air.sea)*silk(y-.742,.041);
        }
    }
    float ray=u+.75*(y-.22)-sunX;
    col+=cream*(.14*silk(ray,.104)+.047*silk(ray+.153,.033))*silk(y-.409,.176);
    col=mix(col,ink*.44,smoothstep(.767,.841,y));
    col=scorelight::cantabile(col,uv,aspect,pixel,t,cream,brass,note,.94,phrase);
    return col;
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
    stone += brass*.128*silk(x-.177,.059);
    float edge = length(p-lift*(.241-.091*r));
    col = mix(occlusion,stone,cut(max(edge-.323,-y),px));
    float shelf = length(p-lift*.13)-.425;
    float3 wall = mix(ink,float3(.443,.352,.23),sun);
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
    float3 dye = mode<1.5 ? float3(.941,.587,.214)
               : mode<2.5 ? float3(.216,.702,.608) : float3(.584,.458,.732);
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
    float3 dye = mode<1.5 ? float3(.917,.527,.175) : mode<2.5 ?
                            float3(.183,.618,.551) : float3(.552,.439,.696);
    bool passed = on && board[3].w>=tile.w-1.;
    float near = smoothstep(-.54,.46,q.x-q.y);
    float3 stone=mix(ink,station?teal:float3(.478,.382,.24),near);
    float inner=dot(p,float2(.759,-.648));
    float bar=inner+.44*r*r;
    float light=silk(bar-.233,.092)+.44*silk(inner+.27,.053);
    float edgeLight=silk(inner-.319,.043)+.71*silk(inner+.369,.076);
    stone+=brass*(.153*light+.18*edgeLight);
    float3 rim=mix(umber,brass,near)+(.46*edgeLight+.186*light)*cream;
    col = mix(col,rim,cut(r-.448,px));
    col = mix(col,stone,cut(r-.431,px));
    col = mix(col,ink,filament(r-.396,.013,px)*.64);
    col = mix(col,cream,filament(r-.369,.009,px)*.85);
    if (!station) {
        float dist = length(p+.022);
        col *= 1.-.29*silk(dist-.362,.027);
        float3 enamel=mix(float3(.064,.184,.192),float3(.763,.803,.672),near);
        float fresnel=smoothstep(.195,.359,r);
        enamel*=1.-.295*fresnel;
        enamel+=cream*(.104*light+.136*edgeLight*fresnel);
        enamel+=float3(.042,.086,.103)*silk(inner+.137,.143);
        enamel=mix(enamel,float3(.832,.622,.342),on?.245:0.);
        col = mix(col,enamel,cut(r-.356,px));
    }
    if (!station && r<.351) {
        float relief = .049*silk(r-.289,.064);
        col += cream*relief;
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
    float3 road = mix(float3(.151,.113,.086),ink,.77);
    float3 edge = mix(umber,brass,.64+.27*near);
    col *= 1.-fade*.29*silk(a,.173);
    col = mix(col,edge,fade*cut(a-.161,px));
    col = mix(col,road,fade*cut(a-.146,px));
    float sleeper = filament((fract(along*(tile.x>1.?6.:8.))-.5)*.129,.027,px);
    col = mix(col,float3(.342,.273,.221),fade*sleeper*cut(a-.114,px));
    float3 rail=on ? float3(.956,.768,.399) : float3(.728,.824,.783)*(.793+.242*near);
    // A warm face, a cool bevel and a narrow specular shoulder pick out
    // individual rails even on a curve, without clipped parallel bands.
    float flange=smoothstep(.064,.089,a);
    rail*=.782+.21*flange;
    rail+=cream*(.143+.216*light)*silk(a-.082,.0063+.46*px);
    col=mix(col,ink,filament(a-.077,.028,px)*fade);
    col=mix(col,rail,filament(a-.077,.016,px*1.2)*fade);
    if (on) {
        float glow = .76+.24*sin(t*3.4-6.28*along);
        col += float3(.163,.094,.032)*silk(a,.129)*glow*fade;
        col = mix(col,float3(1.,.842,.557)+glow*cream*.092,filament(d,.012,px*1.22)*fade);
        col += brass*filament(r-.418,.011,px)*.43;
        if (passed) {
            col += brass*.081*silk(r,.37);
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
        float3 paint = mix(float3(.356,.158,.124),lacquer,cab?.46:1.);
        paint = mix(ink,paint,smoothstep(.021,.048,h));
        paint = mix(paint,cream,smoothstep(.097,.11,h));
        paint = mix(paint,brass,filament(h-.077,.005,px));
        float window = cab ? box(float2(x,h-.174),float2(.113,.049),.014)
                           : box(float2((fract((x+.36)*8.33)-.5)*.12,h-.176),float2(.043,.053),.008);
        // Thin painted frames hold warm sunset reflections in the windows.
        float glass = silk(h-.191+.37*x,.018)+.41*silk(h-.209+.37*x,.006);
        float3 pane = mix(ink,teal,smoothstep(.112,.23,h));
        pane += float3(.27,.353,.316)*glass + brass*.139*silk(h-.139,.022);
        pane+=brass*(.167+.324*silk(h-.14,.04))*smoothstep(.003,.246,x);
        paint = mix(paint,ink,cut(window-.009,px));
        paint = mix(paint,pane,cut(window,px));
        if (cab) paint = mix(paint,cream,filament(x,.008,px)*smoothstep(.11,.14,h));
        if (cab) paint += float3(.98,.787,.441)*silk(length(float2(abs(x)-.093,h-.071)),.028);
        col = mix(col,paint,cut(edge-.005,px));
    }
    p += .235*v;
    float roof = box(p,float2(.383,.176),.055);
    float3 shell = mix(teal,float3(.63,.711,.646),smoothstep(.0,.087,-roof));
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
    if (start) paint = float3(.482,.206,.127);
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
        col = mix(col,live?float3(.944,.754,.42):float3(.773,.277,.112),cut(flag,px));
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
    float3 paper=mix(float3(.362,.269,.231),cream*(.719+.181*smoothstep(-.11,.14,p.x)),smoothstep(-.088-px,-.088+px,p.x));
    paper*=1.-.30*silk(p.y+.191,.031);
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
    roofTile *= .826+.141*smoothstep(.054,-.046,roof)-.17*filament((fract(q.x*27.)-.5)/27.,.005,px);
    roofTile+=brass*.318*silk(roof+.029,.012)*smoothstep(-.184,.204,q.x);
    col = mix(col,roofTile,cut(roofD,px));
    col = mix(col,ink,cut(max(abs(q.x)-.226,abs(roof-.057)-.014),px));
    col = mix(col,brass,cut(max(abs(q.x)-.177,abs(roof+.055)-.008),px));
    float2 lamp = p-float2(-.168,-.118);
    col = mix(col,lantern,cut(box(lamp,float2(.022,.038),.019),px));
    col += lantern*(.23+.54*arrive)*silk(length(lamp),.062);
    col += lantern*.31*arrive*silk(length(p+float2(.0,.086)),.151);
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

static inline float3 railway(float3 col,float2 grid,bool covered,float aspect,float px,constant LoomFrame &f,
                             constant float4 *board) {
    float4 axes = board[0];
    float scale = board[1].z;
    float2 metric = float2(aspect,1.);
    float2 midpoint = float2(1.5,2.);
    float2 impact = restore((f.light.xy-board[1].xy)*metric/scale,axes)+midpoint;
    if (any(grid<float2(-1.85)) || any(grid>float2(4.85,5.85))) return col;
    px = px/scale;
    scorelight::Air air = scorelight::read(f.climate);
    if (!covered) col = base(col,grid,px,axes,board);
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
        col = mix(col,float3(.944,.329,.137),cut(length(signal)-.051,px));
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
    if(in.uv.y<.081 || in.uv.y>.926) return float4(0.,0.,0.,1.);
    // The bronze lip is opaque up to the inside of its antialiasing
    // interval. Only the gaps between discs can show the estuary or base.
    float boardScale = board[1].z;
    float2 grid = paper::restore((in.uv-board[1].xy)*float2(aspect,1.)/boardScale,board[0])+float2(1.5,2.);
    float2 cell = round(grid);
    bool covered = in.uv.y<=.794 && length(grid-cell)<.448-px/boardScale && paper::tileAt(cell,board).x>0.;
    float3 col = 0.;
    if (!covered) {
        float4 bells = board[30+int(board[24].x)];
        col = paper::landscape(in.uv,aspect,px,f.time,board[1].w,f.light,f.edition.x,air,bells);
        if(air.rain>0. && in.uv.y<.782) {
            float scale = min(aspect,1.);
            float2 p = in.uv*float2(aspect,1.)/scale;
            float fade = smoothstep(.068,.186,in.uv.y)*(1.-smoothstep(.642,.782,in.uv.y));
            float rain = scorelight::rain(p,f.time,px/scale);
            col = mix(col,float3(.871,.967,1.),rain*air.rain*fade*.75);
        }
        // Leave the air still in calm weather. A few copper leaves lift
        // briefly in a crosswind, then settle into the lower mist.
        if (air.wind>.016 && in.uv.y>.328 && in.uv.y<.793) {
            float2 q = in.uv*float2(aspect,1.)/min(aspect,1.);
            q.x += .047*sin(5.*q.y+f.time*.87)-f.time*.046;
            q.x += air.wind*.172*sin(f.time*.82+q.y*2.3);
            q.y -= f.time*.058;
            float2 windCell = q*3.8;
            float2 rnd = hash22(floor(windCell));
            float2 p = fract(windCell)-.15-rnd*.70;
            float flip = sin(22.*rnd.x+f.time*(.71+rnd.y));
            float angle = 6.283*rnd.y + .78*flip;
            float2 dir = float2(cos(angle),sin(angle));
            p = float2(dot(p,dir),dot(p,float2(-dir.y,dir.x)));
            p.y += 2.94*p.x*p.x;
            float fleck = length(p*float2(.71+.17*flip,1.81+.85*flip));
            float fade = smoothstep(.328,.449,in.uv.y)*(1.-smoothstep(.698,.787,in.uv.y));
            float alpha = paper::cut(fleck-.013,px*4.3/min(aspect,1.))*fade;
            float3 leaf = mix(paper::lacquer,paper::brass,rnd.x);
            col = mix(col,leaf,alpha*.41*air.wind);
        }
        if (board[3].z>.5) col = paper::festival(col,in.uv,aspect,px,board[3].w-board[24].y);
    }
    if (in.uv.y<=.794) col = paper::railway(col,grid,covered,aspect,px,f,board);
    // Keep the mountain paper warm beneath the carriage's moving highlights.
    col = col/(1.+.765*max(0.,col-.946));
    col*=smoothstep(.081,.155,in.uv.y)*(1.-smoothstep(.749,.926,in.uv.y));
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
