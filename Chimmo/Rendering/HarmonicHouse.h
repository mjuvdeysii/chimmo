// Harmonic House. A vaulted winter garden built in layers of coloured glass.
// The four living chords share the geometry of their touch anchors, in units
// of the short edge of the painting.
namespace hothouse {

constant float pi = 3.14159265;
constant float3 brass = float3(.93,.61,.256);
constant float3 ivory = float3(1.,.931,.699);
constant float3 ink = float3(.018,.094,.117);

static inline float edge(float d,float px) {
    return 1.-smoothstep(-.7*px,.7*px,d);
}

static inline float3 rib(float3 col,float d,float w,float px,float gleam) {
    if (abs(d)>w+px) return col;
    float u=d/w;
    float3 bronze=mix(float3(.114,.158,.145),float3(.489,.287,.098),gleam);
    float relief=.22+.31*saturate(.5-u)+.65*silk(u+.49,.21);
    float3 metal=mix(bronze*.45,brass,relief*(.33+.67*gleam));
    metal+=ivory*(.37*silk(u+.69,.09)+.18*silk(u-.77,.11))*gleam;
    return mix(col,metal,edge(abs(d)-w,px));
}

// Through the leaded glass, a pale city of cupolas on a lake.
static inline float3 distanceView(float2 uv,float2 metric,float t,float px,scorelight::Air air) {
    float x=(uv.x-.5)*metric.x;
    float y=uv.y;
    float2 p=(uv-float2(.485,.397))*metric;
    float radius=length(p);
    float3 heat=float3(1.,.628,.326);
    float3 zenith=float3(.066,.475,.575);
    float3 haze=float3(.982,.817,.592);
    float wet=air.rain+.87*air.storm+.61*air.sea;
    zenith+=float3(.073,-.124,-.07)*wet;
    haze-=float3(.155,.046,.007)*wet;
    float3 col=mix(zenith,haze,smoothstep(.18,.51,y));
    if (y<.6) {
        float wisps = gradNoise2D(float2(x*3.-t*.023,y*36.+.74*sin(x*6.7)));
        col+=float3(.099,.061,.041)*(wisps-.47);
        col=mix(col,heat,.48*silk(radius,.279));
        col+=ivory*(.304*silk(radius,.113)+.062*silk(radius,.292));
        col=mix(col,float3(1.42,1.23,.933),edge(radius-.062,px));
        float ring=filament(radius-.082,.00048,px)+filament(radius-.09,.00057,px);
        col+=ivory*.13*ring;
    }
    if (y>.316 && y<.572) {
        float ridge=.514-.104*abs(sin(2.83*x))+.03*sin(17.*x)+.038*gradNoise2D(float2(x*17.,81.));
        float fog=sin(36.*y+5.*x);
        float3 summit=mix(float3(.294,.558,.68),haze,.37+.19*fog+.11*air.fog);
        col=mix(col,summit,smoothstep(ridge-.002,ridge+.002,y));
        float bank=.537-.037*abs(sin(4.32*x+.22))+.022*gradNoise2D(float2(x*24.,71.));
        float ridge2=.527-.093*abs(sin(3.09*x+.32))+.013*sin(43.*x)+.023*gradNoise2D(float2(x*41.,67.));
        col=mix(col,mix(float3(.189,.473,.494),haze,.446),smoothstep(ridge2-.004,ridge2+.004,y));
        float3 forest=mix(float3(.178,.41,.437),haze,.28+.27*silk(x,.25));
        if (y>.405&&y<.596) {
            float b=x*45.;
            float rnd=hash12(float2(floor(b),.452));
            float u=abs(fract(b)-.5);
            float h=bank-.03*rnd;
            // Sunlit roofs, pillars and the occasional cupola.
            float roof=h-.009*saturate((.5-u)*2.);
            if (rnd>.78) {
                roof=h-.014*sqrt(saturate(1.-u*u*4.))-.012*silk(u,.059);
            }
            col=mix(col,mix(haze,forest,.52+.36*rnd),smoothstep(roof-.001,roof+.001,y));
            float light=edge(abs(u-.17)-.039,px*34.)*edge(abs(y-h-.006)-.003,px);
            col+=ivory*.43*light;
            col+=heat*.17*step(.638,rnd)*edge(abs(y-h+.002)-.0016,px);
        }
        float cypress=abs(fract(x*67.)-.5);
        float lit=hash12(float2(floor(x*67.),71.));
        float crest=bank+.012-.029*lit*silk(cypress,.287);
        col=mix(col,forest*.96,smoothstep(crest-.001,crest+.001,y));
        if (y>.527&&y<.572) {
            float d=y-.563+.003*cos(26.*x);
            float arch=length(float2((fract(x*19.7)-.5)*.0508,min(.0,d*1.28)));
            float viaduct=edge(.0189-arch,px)*edge(-.023-d,px);
            float3 shade=mix(float3(.081,.229,.286),haze,.18+.27*silk(x,.136));
            col=mix(col,shade,viaduct*.84);
            col+=haze*(.241*filament(d+.022,.001,px)+.185*filament(arch-.0197,.0009,px));
        }
    }
    if (y>.567) {
        float glint=gradNoise2D(float2(x*19.+.46*sin(y*72.+t*.53),y*351.+t*.21));
        float3 water=mix(float3(.399,.682,.671),float3(.014,.154,.203),smoothstep(.561,.722,y));
        water+=ivory*(.214+.66*smoothstep(.47,.78,glint))*silk(x+.043,.17)*silk(y-.57,.1);
        float spread=.076+.095*px*351./metric.y;
        float streak=silk(glint-.766,spread)*(.076/spread);
        water+=float3(.128,.216,.183)*streak*silk(y-.59,.118);
        float litEdge=(.62+.38*streak)*silk(y-.569,.0017);
        col=mix(col,water,smoothstep(.567,.572,y));
        col+=heat*.348*litEdge;
    }
    return col;
}

// The outside of the central arch is a fan vault. Radial ribs and inset
// teardrop tracery are cut in a continuous pane, with a secondary gilt lip.
static inline float3 panes(float3 col,float2 uv,float2 metric,float t,float px,scorelight::Air air) {
    float sx=uv.x-.5;
    float x=abs(sx);
    float y=(uv.y-.484)*1.63;
    float2 p=float2(x,min(0.,y));
    float r=length(p);
    float a=atan2(p.x,max(.001,-p.y));
    float breadth=smoothstep(.89,1.61,metric.x/metric.y);
    float steps=floor(8.+3.*breadth+.5);
    // Redistribute the panes by projected arc, preserving a fine tracery
    // at both ends of a wide, shallow arch.
    float arc=a+.285*breadth*sin(2.*a);
    float aperture=1.570796/steps;
    float da=abs(fract(arc/aperture)-.5)*aperture;
    float beam=.35+.62*silk(a-.91,.29);
    float fan=r-.445;
    float sun=.73+.27*sin(11.*a+.67);
    float aa=px*mix(.84,1.26,breadth);
    float3 mist=float3(.598,.884,.805);
    if (fan>-.101) {
        float stem=(.5*aperture-da)*r;
        float stripe=abs(fract((r-.44)*8.14+.5)-.5)*.12285;
        float3 leafGlass=mix(float3(.017,.164,.213),float3(.0,.369,.369),sun);
        if (fan>.0) {
            col=mix(col,leafGlass,.714+.26*smoothstep(.04,.22,fan));
            float2 u=float2(r-.505,da*r*.19635/aperture);
            float inlay=length(u*float2(.73,1.14));
            float inset=length(float2(u.x,.87*u.y+.039))-.067;
            float scroll=length(float2(.64*u.x-.015,u.y-.037))-.024;
            float3 crown=mix(float3(.091,.563,.413),float3(.154,.329,.529),sun*sun);
            float shade=.68+.27*silk(u.x-.021,.017);
            col=mix(col,crown*shade,edge(inlay-.041,aa));
            col=mix(col,float3(.052,.211,.232),.61*edge(inset,aa));
            col+=float3(.184,.197,.113)*silk(inset,.005);
            col=rib(col,inset,.00153,aa*1.43,.589);
            col+=mist*.18*edge(scroll,aa);
            col=rib(col,scroll,.00132,aa*1.43,.62);
            float jewel=abs(1.17*u.y)+abs(.733*u.x+.0067);
            col+=ivory*.17*silk(jewel,.026);
            col=mix(col,brass,edge(jewel-.0127,aa));
            col=mix(col,float3(.716,.232,.078),edge(jewel-.0098,aa));
            col+=ivory*.48*silk(jewel,.0067);
            col+=ivory*.61*silk(length(float2(.83*u.x+.002,1.13*u.y)),.0034);
            float line=filament(inlay-.041,.00166,aa);
            col=mix(col,brass*.75,line*.77);
        } else {
            col=mix(col,mist,.29*sun*smoothstep(-.101,-.021,fan));
        }
        float rail=min(stripe,stem);
        float inward=smoothstep(-.094,-.041,fan);
        col=mix(col,ink,.43*filament(rail,.00186,aa)*inward);
        col+=ivory*(.281*filament(rail-.0021,.00078,aa)*inward);
        float bead=filament(fan+.027,.0014,aa);
        col=mix(col,ink,.39*bead);
        col=rib(col,fan,.009,aa,.64*beam+.31*sun);
        float glint=.31+.64*silk(a-.463-.031*sin(t*.287),.126);
        float stud=length(float2(fan,fract(a*50.92958+.5)*.0087-.00435));
        col+=ivory*glint*.59*silk(stud,.0014);
        col=rib(col,fan+.018,.0023,aa,.72);
        // A pair of suspended pendant lenses hang from the upper edge.
        if (y<0. && fan<-.018) {
            float c=abs(x-.265)*mix(1.,2.2,breadth);
            float yy=y+.258;
            float cabochon=length(float2(c*1.52,yy*.72));
            float cord=filament(c,.00114,aa)*step(yy,0.);
            col=mix(col,brass*.72,max(cord,edge(cabochon-.012,aa)));
            col=mix(col,mist,edge(cabochon-.008,aa));
        }
    }
    if (y<.2) {
        // Fine terrace lines recur in the reflection.
        float arch=length(float2(abs(x-.35),min(0.,y+.033)))-.273;
        float pillar=abs(x-.193);
        float brace=min(abs(arch),pillar);
        float edgeLight=.141+.118*silk(x,.33);
        col=mix(col,float3(.132,.273,.253),(.65+.35*sun)*edgeLight*filament(brace,.0014,aa));
        col+=ivory*.13*filament(brace-.003,.001,aa);
    }
    if (air.rain>0.) col+=mist*.24*air.rain*scorelight::rain(uv*metric,t,px);
    return col;
}

// A bank of lancet leaves against the glass. Occlusion changes the value
// and the direction of the brushed highlights between successive planes.
static inline float3 thicket(float3 col,float2 uv,float2 metric,float t,float px) {
    float edgeX=abs(uv.x-.5);
    float y=uv.y;
    float height=.748-.275*powr(2.*edgeX,3.);
    // Reject the whole bank above its highest possible leaf.
    if ((y-height)*metric.y<-(.17+.27*edgeX)) return col;
    float x=(uv.x-.5)*metric.x;
    for(int i=0;i<3;i++) {
        float lane=float(i);
        float count=13.3-lane*2.4;
        float loc=x*count+.79*lane+.19*sin(.369*t+13.*x+2.*lane)+1.97*(uv.y-.6)*sin(x*9.1+lane);
        float id=floor(loc);
        float2 seed=hash22(float2(id,37.66-lane));
        float v=((y-height)*metric.y-.125*lane+(.17+.27*edgeX)*seed.y)/(.44+.15*seed.x);
        if (v<.0||v>3.65) continue;
        float u=(fract(loc)-.5+.12*sin(v*7.+seed.x));
        float mid=saturate(v);
        float leaf=.081+.28*seed.x;
        float shape=leaf*(sin(mid*3.14)*.71+mid*.31);
        float m=(abs(u)-shape)/count;
        float3 deep=float3(.009,.077,.132);
        float3 tip=mix(float3(.061,.423,.437),float3(.496,.704,.457),seed.y);
        float3 c=mix(tip,deep,saturate(v*.84+lane*.241));
        c*=.76+.24*smoothstep(-px*count,px*count,u);
        c+=ivory*(.114*filament(u/count,.0009,px)+.24*silk(m,.002))*(1.-mid);
        float opacity=edge(m,px*2.)*.76;
        col=mix(col,c,opacity);
        float mass=(y-height)*metric.y+.05-lane*.112;
        col=mix(col,deep*.61+.18*c,smoothstep(.0,.33,mass)*.83);
    }
    return col;
}

// Small, alternating leaflets at the near edge silhouette the lake.
// The movement of their midrib is shared with the pins on either side.
static inline float3 fern(float3 col,float2 uv,float2 metric,float t,float px) {
    float x=min(uv.x,1.-uv.x)*metric.x;
    if (x>.26 || uv.y<.477 || uv.y>.946) return col;
    float side=step(.5,uv.x);
    float rise=.846-uv.y;
    float bend=.016*cos(t*.536+side*3.63+5.*rise);
    float tip=.295+.035*side;
    float v=rise/tip;
    float axis=.047+.061*sin(4.97*v)+.074*v+bend;
    float x0=x-axis;
    float visibility=smoothstep(-.15,.43,v)*(1.-smoothstep(.94,1.,v));
    if (visibility<=0.) return col;
    float3 gilding=mix(float3(.036,.471,.449),float3(.963,.702,.234),v);
    float midrib=filament(x0,.00167,px);
    col=mix(col,gilding,midrib*.68*visibility);
    float branch=v*16.;
    for(int i=0;i<2;i++) {
        float signX=i==0 ? 1. : -1.;
        float k=round(branch*.5-.5*float(i)-.476/metric.y)*2.+float(i);
        float delta=(branch-k)*tip*metric.y/16.;
        float a=k/16.;
        float taper=max(.0,1.-a);
        float width=.094*taper+.024;
        float end=.047+.061*sin(4.97*a)+.074*a+.016*cos(t*.536+side*3.63+5.*a*tip);
        float h=(x-end)*signX/width;
        if (h<0. || h>1.) continue;
        float z=sin(pi*h);
        float d=abs(delta-.017*h-.005*z)-z*.0074*(1.-.43*a);
        float streak=silk(d,.0017);
        float3 shade=gilding*(.29+.32*h+.19*signX)+ivory*(.19*streak+.27*silk(h-.842,.082));
        col=mix(col,shade,edge(d,px)*visibility*.87);
    }
    return col;
}

// Fold the leaf along its curved midrib. Amber capillaries branch out
// towards the upper edge, just beneath a layer of celadon glaze.
static inline float3 leaf(float3 col,float2 q,float w,float v,float px,float shine) {
    float z=q.x/w;
    if (z<=0. || z>=1.) return col;
    float belly=sin(z*pi);
    float b=q.y+(.134+.251*shine)*w*belly+(.45-.19*shine)*q.x;
    float width=v*belly*(1.18-.44*z);
    float d=abs(b)-width;
    if (d>px) return col;
    float side=b/max(px,width);
    float vein=abs(fract((z-abs(b)/w*1.69)*8.+.13)-.5);
    float lineWidth=.076+min(.129,5.*px/w);
    float3 jade=mix(float3(.008,.183,.221),float3(.071,.635,.499),shine*(.41+.49*z));
    float lit=1.-smoothstep(-.07,.03,side);
    float3 coat=jade*(.71+lit*.39)+.12*lit*float3(.467,.93,.67);
    coat+=float3(.317,.55,.351)*(.17*silk(vein,lineWidth)*(.076/lineWidth)*belly+.33*silk(side+.42,.24));
    coat=mix(coat,brass*.79,filament(b,.00064,px)*(.61-.4*z));
    coat+=ivory*shine*(.42*silk(d,.0015)+.34*silk(b+.002,.0009)*belly);
    // A drop of dew gathers on the highest fold.
    if (shine>.61) {
        float2 point=float2(q.x-.56*w,b+.43*width);
        float drop=length(point);
        float lens=edge(drop-.0076,px);
        float3 clear=mix(coat*.47,ivory,silk(drop-.0071,.0018)*.58);
        clear+=ivory*.82*silk(length(point+float2(.0026,.0026)),.0028);
        coat=mix(coat,clear,lens);
    }
    return mix(col,coat,edge(d,px));
}

static inline float3 stem(float3 col,float2 q,float px,float i,float wind,float energy) {
    if (q.y<0. || abs(q.x)>.57) return col;
    float signX=fract(i*.5)>.2 ? -1. : 1.;
    float h=q.y;
    float curve=(.086+.011*sin(i))*sin(h*5.97+wind*h)+.065*h;
    float x=q.x*signX-curve;
    float w=.005+.004*saturate(h);
    float d=abs(x)-w;
    float3 stalk=mix(float3(.011,.137,.177),float3(.188,.596,.438),silk(x,w*.66));
    stalk+=ivory*(.37+.32*energy)*silk(x+.44*w,.0013);
    stalk+=brass*.61*silk(x-w*.84,.0011);
    col=mix(col,stalk,edge(d,px));
    if(h<.026) return col;
    // Curving whorls of leaves on either side of the stem.
    float row=floor((h+.026)/.183);
    for(int k=0;k<2;k++) {
        float lane=row+float(k);
        if (lane<1. || (i==1. && lane==2.)) continue;
        float side=fract(lane*.50)>.3 ? -1. : 1.;
        float along=lane*.183+.031*sin(i*9.73+lane*.88);
        float dist=along-h;
        if (dist>.19 || dist<-.011) continue;
        float width=.176+.052*sin(i*2.87+lane*5.67);
        float axis=(.086+.011*sin(i))*sin(along*5.97+wind*along)+.065*along;
        float2 uv=float2((q.x*signX-axis)*side,-dist);
        float freq=sin(lane*7.314+i*4.877);
        float v=.029+.013*freq;
        col=leaf(col,uv,width,v,px,.51+.43*cos(lane*3.+i));
    }
    return col;
}

// Four different corollas. Their silhouettes, pigment and engraved ribs
// read independently from the size of the unfurling petals.
struct Glaze {
    float3 root;
    float3 tint;
    float3 lip;
    float lobes;
    float bowl;
    float notch;
};

static inline Glaze paint(int chord) {
    if (chord==0) {
        return {float3(.291,.043,.062),float3(.826,.351,.284),float3(1.,.887,.674),5.,.89,.105};
    }
    if (chord==1) {
        return {float3(.067,.068,.183),float3(.485,.421,.666),float3(.875,.806,.867),7.,.092,.0};
    }
    if (chord==2) {
        return {float3(.027,.136,.157),float3(.248,.619,.596),float3(.897,.962,.844),6.,.13,.0};
    }
    return {float3(.319,.111,.046),float3(.892,.533,.123),float3(1.,.96,.671),9.,.64,.029};
}

// Each cup is projected independently. Petals cross at their actual
// silhouettes, retaining a narrow shadow where the lobes overlap.
static inline float3 petals(float3 col,float2 p,float rot,float px,Glaze glass,
                            float intensity,float layer,float breeze) {
    float n=glass.lobes;
    // The shorter ring wraps around the heart.
    float detail=1.-smoothstep(.075,.212,px*7.);
    for(int i=0;i<int(n);i++) {
        float mid=float(i)*(2.*pi/n)+rot;
        float sn=sin(mid);
        float cs=cos(mid);
        float along=dot(p,float2(cs,sn));
        if (along<.0 || along>1.193) continue;
        float sid=dot(p,float2(-sn,cs));
        float rim=.942+.072*cos(3.*mid+.652)+.078*sin(2.*mid-.17)+.038*cs;
        float u=along/rim;
        if (u>1.10) continue;
        float arch=4.*u*(1.-u);
        float twist=.038*sin(1.93+5.*u+mid*2.+breeze)*arch;
        float x=sid-twist;
        float notch=glass.notch*silk(x,.078);
        float tip=u+notch;
        float bell=1.-(1.-glass.bowl)*smoothstep(.61,1.172,tip);
        float width=(3.11/n)*(.32+.71*u)*bell*(.89+.17*layer);
        float v=x/max(.02,width);
        if (abs(v)>1.49) continue;
        float radial=length(float2(2.*tip-1.,v));
        float d=max((tip-1.)*rim,(radial-1.)*mix(.5,width,saturate(abs(v))));
        float3 shadow=mix(glass.root,ink,.24);
        if (d>.083) continue;
        col=mix(col,shadow,.34*silk(d,.032));
        if (d>px) continue;
        float across=v;
        float day=.53-.43*sn-.14*cs;
        float fold=.52+.43*sin(11.4*u+1.786*v+mid*.372);
        float bevel=silk(d+.019,.018);
        float foldLine=silk(2.37*v-.64*fold+.51*sin(u*7.3),.21);
        float caustic=silk(fold-.76,.102)*arch;
        float3 tint=mix(glass.root,glass.tint,smoothstep(.148,.793,u));
        tint=mix(tint,glass.lip,(.16+.56*day)*smoothstep(.57,1.,u));
        tint*=.584+.25*day+.126*layer+.16*fold+.12*foldLine;
        // A shallow flute runs down each petal between two rounded wings.
        float curved=v-.093*sin(7.*u+mid);
        float wing=silk(curved+.396,.24);
        tint+=glass.lip*(.149*wing*arch+.074*silk(across-.58,.32)+.056*caustic);
        tint+=glass.tint*(.226*bevel+.17*silk(u-.42,.12)*intensity);
        float warp=abs(x)+.038*arch;
        float fork=abs(warp-.55*width*arch);
        float relief=silk(x,.007)+.47*silk(fork,.009);
        float etching=silk(x+.007,.005)*arch;
        // Lateral veins branch from the rib and curve towards the tip.
        // Let backlight through the thin lamina between successive veins.
        float branches=(u-abs(v)*(.196-.064*u)+.036*v*v+.015*sn)*7.;
        float vessel=abs(fract(branches+.5)-.5);
        float flank=arch*smoothstep(.02,.18,abs(v))*(1.-smoothstep(.64,1.,abs(v)));
        // The pale and dark sides of each vein converge on inner petals.
        tint*=1.-flank*(detail*.113*silk(vessel,.066)+.086*abs(v));
        tint+=glass.lip*(.24*relief+.26*etching)*arch;
        tint+=ivory*(detail*.11*silk(vessel-.092,.081)*flank+.106*day*wing*arch);
        float3 gilt=mix(glass.lip*.63,ivory,day*.42+.19+intensity*.17);
        tint=mix(tint,gilt,.64*filament(d,.006,px));
        tint+=ivory*(.145*bevel*day+.089*intensity);
        col=mix(col,tint,edge(d,px)*(.86+.083*layer));
    }
    return col;
}

static inline float3 heart(float3 col,float2 p,float a,float r,float px,float glow,float t) {
    if (r>.435) return col;
    float spoke=fract(a*1.909859+.5)-.5;
    float alternate=cos(a*6.)*.026;
    float z=r-.308-alternate;
    float fil=filament(spoke*r*.524,.004,px)*smoothstep(-.012,.0,-z);
    col=mix(col,ivory,.77*fil);
    float pollen=length(float2(z,spoke*r*.524));
    col=mix(col,brass,edge(pollen-.026,px));
    col+=ivory*.76*silk(pollen,.017);
    // Tiny anthers arranged in two staggered crowns around the seed.
    float raylet=fract((a+.288)*3.819719+.5)-.5;
    float crown=r-.19-.016*cos(a*12.);
    float bead=length(float2(crown,raylet*.05));
    col=mix(col,float3(.623,.267,.037),edge(bead-.021,px));
    col+=ivory*.617*silk(bead,.013);
    float d=r-.17;
    float3 seed=mix(float3(.392,.119,.047),brass,saturate(.79-p.y*2.));
    seed=mix(seed,ink,.73*filament(d+.036,.008,px));
    seed=mix(seed,ivory,.93*filament(d+.018,.009,px));
    if (r<.14) {
        float2 focus=p+float2(.016,.025);
        seed=mix(float3(.935,.377,.049),float3(.43,.085,.034),silk(r-.126,.046));
        seed+=float3(1.,.604,.242)*silk(length(focus),.089)*(.57+.66*glow);
        seed+=ivory*.73*silk(length(focus+float2(.037,.034)),.023);
        seed+=ivory*.44*filament(r-.129,.0045,px);
        seed+=ivory*.34*silk(p.y+.073-.08*p.x,.012)*silk(p.x,.075);
    }
    col=mix(col,seed,edge(d,px));
    float sparkle=.51+.49*cos(t*1.53);
    float2 star=p+float2(.071,.097);
    float ray=silk(star.x,.009)*silk(star.y,.131)+silk(star.y,.009)*silk(star.x,.098);
    return col+ivory*(ray*(.22+.35*glow)*sparkle+.19*glow*silk(r,.173));
}

static inline float3 flower(float3 col,float2 q,int i,float4 bud,float4 cycle,
                            float scale,float px,float t,float breeze) {
    if (dot(q,q)>.081*scale*scale) return col;
    float arm=float(i);
    float beat=fract(cycle.x-arm*.25);
    float conducting=cycle.y*exp2(-beat*11.5)*(.69+.31*cycle.w);
    float active=cycle.z==arm ? 1. : 0.;
    float glow=max(conducting,active);
    float spread=bud.w;
    float radius=scale*(.121+.063*spread+.009*glow);
    float2 p=q/radius;
    p.x-=.044*sin(breeze+arm*4.)+.114*p.y*sin(3.1*arm+.6);
    p.y*=1.02+.24*(1.-spread);
    float r=length(p);
    float a=atan2(p.y,p.x+.00001);
    float rot=-1.68+.33*arm+.043*sin(t*.38+arm)+.48*spread;
    float width=px/radius;
    Glaze glass=paint(int(bud.z+.5));
    float shade=silk(length(p-float2(.09,.165)),.78);
    col=mix(col,ink,.61*shade);
    col+=glass.tint*((.15+.36*glow)*silk(r,.827));
    if (r<1.23) col=petals(col,p,rot,width,glass,glow,0.,breeze);
    col*=1.-.365*silk(r,.58);
    if (r<.984) col=petals(col,p/(.662+.105*spread),rot+pi/glass.lobes,width*1.33,glass,glow,1.,breeze);
    col+=float3(1.,.617,.223)*(.158+.398*glow)*silk(r,.43);
    col=heart(col,p,a,r,width,glow,t+arm);
    if (glow>.035) {
        // A brocade of particles leaves the flower on the downbeat.
        float section=(a+.31*arm-.49*beat)*1.432394;
        float sector=fract(section+.5)-.5;
        float phase=beat*(3.44+.67*cos(floor(section+.5)*4.18879));
        float petal=length(float2(r-.46-phase,sector*.698*r));
        float afterglow=(.19*silk(petal,.122)+.89*silk(petal,.024))*glow;
        float dust=filament(sector*r,.0028,width)*silk(r-.68-phase,.246);
        float falloff=1.-smoothstep(1.17,1.43,r);
        col+=ivory*falloff*(afterglow+.24*dust*glow);
    }
    return col;
}

static inline float3 pollen(float2 p,float t,float px) {
    float2 cell=p*float2(8.6,7.4)+float2(.21*sin(p.y*14.+t*.43),t*.22);
    float2 rand=hash22(floor(cell)+14.65);
    float2 q=(fract(cell)-.5-.66*(rand-.5))*float2(.116,.135);
    float d=length(q);
    float blink=.42+.37*sin(18.*rand.y+1.4*t);
    float bead=silk(d,.001+.0013*rand.x+.34*px)+.17*silk(d,.009);
    if (rand.y>.87) bead+=.42*(silk(q.x,.00086)*silk(q.y,.011)+silk(q.x,.008)*silk(q.y,.00086));
    return ivory*blink*bead;
}
} // namespace hothouse

fragment float4 harmonicHouseFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                      constant float4 *board [[buffer(1)]]) {
    float2 uv=in.uv;
    if (uv.y<.08 || uv.y>.97) return float4(0.,0.,0.,1.);
    float side=min(f.resolution.x,f.resolution.y);
    float px=1./side;
    float2 metric=f.resolution/side;
    float t=f.time;
    float aspect=f.resolution.x/f.resolution.y;
    float scale=mix(.68,1.,smoothstep(0.,.82,max(metric.x,metric.y)-1.));
    scorelight::Air air=scorelight::read(f.climate);
    float3 col=hothouse::distanceView(uv,metric,t,px,air);
    col=hothouse::panes(col,uv,metric,t,px,air);
    col=hothouse::thicket(col,uv,metric,t,px);
    col=hothouse::fern(col,uv,metric,t,px);
    // Dust and refracted daybreak descend from the left side of the vault.
    float x=(uv.x-.5)*metric.x;
    float u=x-.44*(uv.y-.37)*metric.y;
    float shafts=gradNoise2D(float2(u*15.1,t*.153))+.79*gradNoise2D(float2(u*50.,t*.12));
    float beam=silk(u+.116,.197)*silk(uv.y-.423,.249);
    col+=hothouse::ivory*beam*shafts*shafts*.143;
    float wind=sin(t*.537)*(.21+.59*air.wind);
    for(int i=0;i<4;i++) {
        float2 q=(uv-board[1+i].xy)*metric;
        col=hothouse::stem(col,q,px,float(i),wind,board[0].w);
    }
    for(int i=0;i<4;i++) {
        float4 bud=board[1+i];
        float2 q=(uv-bud.xy)*metric;
        col=hothouse::flower(col,q,i,bud,board[0],scale,px,t,t*.51+wind);
    }
    col+=hothouse::pollen(uv*metric,t,px);
    float tide=.68+.28*board[0].w;
    float fade=aspect<1.1 ? .218 : .245;
    col*=smoothstep(.08,fade,uv.y)*(1.-smoothstep(.696,.97,uv.y));
    // The same eight facets as the atlas gleam in the vaulted ceiling.
    if (uv.y<.253) {
        float2 lip=uv+float2(0.,aspect<1.1 ? .018 : .012);
        float3 copper=mix(hothouse::brass,hothouse::ivory,.20);
        col=scorelight::cantabile(col,lip,aspect,px,t,copper,hothouse::ivory,f.light,tide,f.edition.x);
        col*=smoothstep(.08,.105,uv.y);
    }
    col*=1.-.58*dot(uv-.5,uv-.5);
    col=col/(1.+max(0.,col-.911)*.735);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
