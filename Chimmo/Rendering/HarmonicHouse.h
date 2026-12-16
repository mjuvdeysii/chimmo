// Harmonic House. A vaulted winter garden built in layers of coloured glass.
// The four living chords share the geometry of their touch anchors, in units
// of the short edge of the painting.
namespace hothouse {

constant float pi = 3.14159265;
constant float3 brass = float3(.93,.61,.256);
constant float3 ivory = float3(1.,.931,.699);
constant float3 ink = float3(.018,.094,.117);
constant float3 mist = float3(.598,.884,.805);

static inline float edge(float d,float px) {
    return 1.-smoothstep(-.7*px,.7*px,d);
}

static inline float3 rib(float3 col,float d,float w,float px,float gleam) {
    if (abs(d)>w+px) return col;
    // Project the curved bronze into the pixel footprint. The two
    // specular edges merge into a satin highlight on the slender ribs.
    float u=d/w;
    float fine=saturate(w/(w+px));
    float3 bronze=mix(float3(.116,.179,.161),float3(.432,.288,.155),gleam);
    float sheen=silk(u+.41,.184+.81*(1.-fine));
    float relief=.121+.39*saturate(.5-u*.67)+.437*sheen;
    float3 metal=mix(bronze*.65,brass,relief*(.31+.64*gleam));
    metal+=ivory*(.35*sheen+.16*silk(u-.71,.25+.48*(1.-fine)))*gleam*fine;
    return mix(col,metal,edge(abs(d)-w,px));
}

// A horizontal lattice line uses only the lower pair of gradients.
static inline float ridgeNoise(float x,float y) {
    float2 p=float2(floor(x),y);
    float f=fract(x);
    float u=f*f*f*(f*(f*6.-15.)+10.);
    return mix(grad2(p).x*f,grad2(p+float2(1.,0.)).x*(f-1.),u)*.5+.5;
}

// Through the leaded glass, a pale city of cupolas on a lake.
static inline float3 distanceView(float2 uv,float2 metric,float t,float px,scorelight::Air air) {
    float x=(uv.x-.5)*metric.x;
    float y=uv.y;
    float2 p=(uv-float2(.485,.397))*metric;
    float radius=length(p);
    float3 heat=float3(1.,.648,.371);
    float3 zenith=float3(.066,.475,.575);
    float3 haze=float3(.982,.817,.592);
    float wet=air.rain+.87*air.storm+.61*air.sea;
    zenith+=float3(.073,-.124,-.07)*wet;
    haze-=float3(.155,.046,.007)*wet;
    // Work from the nearer ridge towards the sun, retaining the
    // fractional coverage at both soft mountain silhouettes.
    float3 col=0.;
    if(y<.572) {
        float far=0.,near=0.;
        if(y>.414) {
            float ridge=.527-.093*abs(sin(3.09*x+.32))+.013*sin(43.*x)+.023*ridgeNoise(x*41.,67.);
            near=smoothstep(ridge-.006,ridge+.006,y);
        }
        if(near<1.) {
            if(y>.375) {
                float ridge=.514-.104*abs(sin(2.83*x))+.03*sin(17.*x)+.038*ridgeNoise(x*17.,81.);
                far=smoothstep(ridge-.004,ridge+.004,y);
            }
            if(far<1.) {
                col=mix(zenith,haze,smoothstep(.18,.51,y));
                float wisps = gradNoise2D(float2(x*3.-t*.023,y*36.+.74*sin(x*6.7)));
                col+=float3(.099,.061,.041)*(wisps-.47);
                col=mix(col,heat,.48*silk(radius,.279));
                col+=ivory*(.304*silk(radius,.113)+.062*silk(radius,.292));
                col=mix(col,float3(1.25,1.093,.842),edge(radius-.062,px*1.45));
                float ring=filament(radius-.082,.00048,px)+filament(radius-.09,.00057,px);
                col+=ivory*.074*ring;
            }
            if(far>0.) {
                float fog=sin(36.*y+5.*x);
                float3 summit=mix(float3(.294,.558,.68),haze,.37+.19*fog+.11*air.fog);
                col=mix(col,summit,far);
            }
        }
        col=mix(col,mix(float3(.189,.473,.494),haze,.446),near);
    }
    if(y>.316 && y<.572) {
        if (y>.405) {
            float bank=.537-.037*abs(sin(4.32*x+.22))+.022*ridgeNoise(x*24.,71.);
            float3 forest=mix(float3(.178,.41,.437),haze,.28+.27*silk(x,.25));
            float b=x*36.7;
            float rnd=hash12(float2(floor(b),.452));
            float u=abs(fract(b)-.5);
            float h=bank-.03*rnd;
            // Sunlit roofs, pillars and the occasional cupola.
            float roof=h-.009*saturate((.5-u)*2.);
            if (rnd>.76) {
                roof=h-.014*sqrt(saturate(1.-u*u*4.))-.008*silk(u,.091);
            }
            float sunward=smoothstep(.39,.579,fract(b));
            float3 facade=mix(haze,forest,.661+.193*rnd-.143*sunward);
            col=mix(col,facade,smoothstep(roof-.00128,roof+.00128,y));
            float light=silk(u-.165,.034+px*14.)*silk(y-h-.006,.0028);
            col+=ivory*.29*light*(.27+.73*rnd);
            col+=heat*.163*step(.76,rnd)*silk(y-h+.001,.0024);
            float cypress=abs(fract(x*67.)-.5);
            float lit=hash12(float2(floor(x*67.),71.));
            float crest=bank+.012-.029*lit*silk(cypress,.287);
            col=mix(col,forest*.96,smoothstep(crest-.0017,crest+.0017,y));
        }
        // The low sun catches a layer of mist below the cupolas.
        col=mix(col,haze,(.114+.22*silk(x,.226))*silk(y-.542,.051));
        if (y>.527&&y<.572) {
            float d=y-.563+.003*cos(26.*x);
            float arch=length(float2((fract(x*19.7)-.5)*.0508,min(.0,d*1.28)));
            float viaduct=edge(.0189-arch,px)*edge(-.023-d,px);
            float3 shade=mix(float3(.089,.225,.274),haze,.21+.34*silk(x,.136));
            col=mix(col,shade,viaduct*.84);
            col+=haze*(.241*filament(d+.022,.001,px)+.185*filament(arch-.0197,.0009,px));
        }
    }
    if (y>.567) {
        float distance=smoothstep(.569,.769,y);
        float band=y*(325.-distance*17.)+t*.207;
        float glint=gradNoise2D(float2(x*16.8+.42*sin(y*68.+t*.53),band));
        float3 water=mix(float3(.447,.702,.669),float3(.021,.165,.208),smoothstep(.561,.733,y));
        float path=silk(x+.023,.147+.068*distance)*silk(y-.57,.102);
        water+=ivory*(.169+.441*smoothstep(.424,.788,glint))*path;
        float spread=.096+.104*px*325./metric.y;
        float streak=silk(glint-.756,spread)*(.082/spread);
        water+=float3(.133,.213,.186)*streak*silk(y-.59,.128);
        float litEdge=(.62+.32*streak)*silk(y-.569,.0021);
        col=mix(col,water,smoothstep(.567,.572,y));
        col+=heat*.348*litEdge;
    }
    return col;
}

// The outside of the central arch is a fan vault. Radial ribs and a
// leaf motif are set into a continuous pane with a secondary gilt lip.
static inline float3 panes(float3 col,float2 uv,float2 metric,float t,float px) {
    float sx=uv.x-.5;
    float x=abs(sx);
    float y=(uv.y-.484)*1.63;
    float2 p=float2(x,min(0.,y));
    float r=length(p);
    float fan=r-.445;
    // The open centre has no glass. Evaluate the curved terrace first:
    // only its narrow edge and the fan above it need a polar angle.
    float brace=1.;
    if (y<.2) {
        float arch=length(float2(abs(x-.35),min(0.,y+.033)))-.274;
        brace=min(abs(arch),abs(x-.193));
    }
    if (fan<=-.101 && brace>.0041+px) return col;
    float a=atan2(p.x,max(.001,-p.y));
    float breadth=smoothstep(.89,1.61,metric.x/metric.y);
    float sun=.73+.27*sin(11.*a+.67);
    float aa=px*mix(.94,1.17,breadth);
    if (fan>-.101) {
        float steps=floor(6.+3.*breadth+.5);
        // Redistribute the panes by projected arc, preserving a fine tracery
        // at both ends of a wide, shallow arch.
        float arc=a+.285*breadth*sin(2.*a);
        float aperture=1.570796/steps;
        float da=abs(fract(arc/aperture)-.5)*aperture;
        float beam=.35+.62*silk(a-.91,.29);
        float stem=(.5*aperture-da)*r;
        float stripe=abs(fract((r-.44)*8.14+.5)-.5)*.12285;
        float3 leafGlass=mix(float3(.022,.169,.204),float3(.044,.316,.319),sun);
        leafGlass+=mist*(.09*silk(fan-.031,.041)+.042*silk(da,.041));
        if (fan>.0 && fan<.217) {
            col=mix(col,leafGlass,.714+.26*smoothstep(.04,.22,fan));
            float2 u=float2(r-.505,da*r*.19635/aperture);
            float inlay=length(u*float2(.73,1.14));
            float inset=length(float2(u.x,.87*u.y+.039))-.067;
            float scroll=length(float2(.64*u.x-.015,u.y-.037))-.024;
            float3 crown=mix(float3(.076,.479,.415),float3(.161,.346,.441),sun*sun);
            float shade=.68+.27*silk(u.x-.021,.017);
            col=mix(col,crown*shade,edge(inlay-.041,aa));
            col=mix(col,float3(.052,.211,.232),.61*edge(inset,aa));
            col+=float3(.184,.197,.113)*silk(inset,.005);
            col=rib(col,inset,.00153,aa*1.43,.589);
            col+=mist*.18*edge(scroll,aa);
            col=rib(col,scroll,.00132,aa*1.43,.62);
            // Leaded leaves opening towards the sun. A cool front
            // glint and warm inner reflection follow the curve of the glass.
            float2 cab = float2((u.x+.004)*.748,u.y);
            float jewel=length(cab+float2(0.,.007));
            float cold=silk(cab.x-.007,.016);
            float3 amber=mix(float3(.557,.297,.107),float3(.078,.394,.395),cold*.89);
            amber+=ivory*(.251*silk(jewel-.018,.0021)+.197*silk(cab.x+.013,.0038));
            col+=brass*.12*silk(jewel,.046);
            // A carved guilloche leaf under a concave amber cabochon.
            float thorn=abs(cab.x)+.681*cab.y;
            float fibre=abs(fract(64.*thorn+.161)-.5)*(1./64.);
            float bole=length(float2(cab.x*.757,cab.y+.005))-.027;
            float3 vein=mix(float3(.091,.434,.424),float3(.865,.631,.286),sun*.737);
            col=mix(col,vein,edge(bole,aa)*(.57+.39*silk(fibre,.0014+aa*.51)));
            col=mix(col,brass*.72,filament(bole,.00134,aa));
            amber+=ivory*.57*silk(length(float2(cab.x+.009,cab.y+.011)),.0044);
            col=mix(col,amber,edge(jewel-.021,aa));
            col+=brass*.348*silk(cab.y,.0014+aa*.38)*silk(cab.x,.013);
            col=mix(col,brass*.77,.43*filament(inlay-.041,.00152,aa*1.29));
        } else if(fan>=.217) {
            col=mix(col,leafGlass,.714+.26*smoothstep(.04,.22,fan));
        } else {
            col=mix(col,mist,.29*sun*smoothstep(-.101,-.021,fan));
        }
        float rail=min(stripe,stem);
        float inward=smoothstep(-.023,.006,fan)*(1.-smoothstep(-.042,.007,y));
        col=mix(col,ink,.43*filament(rail,.00186,aa)*inward);
        col+=ivory*(.281*filament(rail-.0021,.00078,aa)*inward);
        float bead=filament(fan+.027,.0014,aa);
        col=mix(col,ink,.39*bead);
        col=rib(col,fan,.009,aa,.64*beam+.31*sun);
        float glint=.16+.48*silk(a-.463-.031*sin(t*.287),.174);
        col+=ivory*glint*.51*silk(fan+.003,.0031);
        col=rib(col,fan+.018,.0023,aa,.72);
        // The folded panes open up in small alternating pairs.
        if(y<-.038 && fan<-.006) {
            float lip=.039-.014*cos(arc*(2.*pi/aperture));
            float sep=fan+lip;
            float shade=1.-smoothstep(-.087,-.042,y);
            float3 dusk=leafGlass*(.93+.19*silk(fan+.061,.034));
            shade*=smoothstep(.006,.026,-fan);
            col=mix(col,dusk,.436*shade*edge(-sep,1.47*aa));
            col+=ivory*(.185*filament(sep,.00109,1.27*aa)+.093*silk(sep,.006))*shade;
        }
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
    if (y<.2 && brace<=.0041+px) {
        float edgeLight=.071+.061*silk(x,.33);
        col=mix(col,float3(.132,.273,.253),(.65+.35*sun)*edgeLight*filament(brace,.0014,aa));
        col+=ivory*.061*filament(brace-.003,.0011,aa);
    }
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
        if ((y-height)*metric.y+(.17+.27*edgeX)<.125*lane-.00001) break;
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
        float3 c=mix(tip,deep,saturate(v*.91+lane*.279));
        c*=.76+.24*smoothstep(-px*count,px*count,u);
        c+=ivory*(.082*silk(u/count,.0021)+.141*silk(m,.0032))*(1.-mid);
        float opacity=edge(m,px*2.32)*.68;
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
    float width=v*belly*(1.14-.374*z);
    float d=abs(b)-width;
    if (d>px) return col;
    float side=b/max(px,width);
    // The change in surface normal at the midrib is continuous. Tint
    // transmitted daylight separately from the curved strip of reflection.
    float lit=1.-smoothstep(-.116,.117,side);
    float3 shadow=float3(.009,.083,.119);
    float3 jade=mix(float3(.027,.229,.228),float3(.109,.607,.459),shine*.87);
    float scale=saturate(1.-side*side);
    float3 coat=mix(shadow,jade,(.234+.398*lit+.328*scale)*(.68+.31*z));
    float arc=side+.42-.127*sin(z*4.1);
    float back=silk(arc,.364);
    coat+=float3(.48,.847,.612)*(.127*lit+.146*back)*(.59+.41*shine);
    float route=(z-abs(b)/w*(1.46-.552*abs(side)))*6.2+.19;
    float vein=abs(fract(route)-.5);
    float lineWidth=.061+min(.142,4.93*px/w);
    float vessels=silk(vein,lineWidth)*(.101/lineWidth)*belly*(.44+.56*scale);
    coat+=float3(.622,.828,.512)*(.173*vessels+.24*silk(b,.00123+px*.52))*(.484+.516*shine);
    coat+=ivory*shine*(.194*silk(d,.00214)+.083*silk(b+.004,.0029)*belly);
    // A drop of dew gathers on the highest fold.
    if (shine>.763) {
        float2 point=float2(q.x-(.57+.042*shine)*w,b+.43*width);
        float drop=length(point);
        float lens=edge(drop-.0076,px);
        float3 clear=mix(coat*.47,ivory,silk(drop-.0071,.0018)*.58);
        clear+=ivory*.65*silk(length(point+float2(.0026,.0026)),.0035);
        coat=mix(coat,clear,lens);
    }
    return mix(col,coat,edge(d,px));
}

static inline float3 stem(float3 col,float2 q,float px,float i,float wind,float energy) {
    if (q.y<0. || abs(q.x)>.57) return col;
    float signX=fract(i*.5)>.2 ? -1. : 1.;
    float h=q.y;
    float root=q.x*signX;
    // Relative to the linear drift, the stalk moves at most .097,
    // an axil another .19*.065 and the blade extends at most .228.
    float drift=root-.065*h;
    if (abs(drift)>max(.338,.106+px)) return col;
    float wave=.086+.011*sin(i);
    float curve=wave*sin(h*5.97+wind*h)+.065*h;
    float x=root-curve;
    float w=.005+.004*saturate(h);
    float d=abs(x)-w;
    if (d<px) {
        float u=x/w;
        float3 stalk=mix(float3(.016,.119,.136),float3(.161,.522,.443),silk(u+.137,.783));
        float vein=silk(x+.41*w,.00146+.469*px);
        stalk+=ivory*(.192+.148*energy)*vein;
        stalk+=brass*.316*silk(x-w*.727,.00136+.4*px);
        col=mix(col,stalk,edge(d,1.12*px));
    }
    if(h<.026) return col;
    // Curving whorls of leaves on either side of the stem.
    float row=floor((h+.026)/.183);
    for(int k=0;k<2;k++) {
        float lane=row+float(k);
        if (lane<1. || (i==1. && lane==2.)) continue;
        float side=fract(lane*.50)>.3 ? -1. : 1.;
        // The far side cannot host a blade of this handedness.
        if (drift*side < -.110) continue;
        float along=lane*.183+.031*sin(i*9.73+lane*.88);
        float dist=along-h;
        if (dist>.19 || dist<-.011) continue;
        float axis=wave*sin(along*5.97+wind*along)+.065*along;
        float2 uv=float2((root-axis)*side,-dist);
        if (uv.x<=0. || uv.x>=.2281) continue;
        float width=.176+.052*sin(i*2.87+lane*5.67);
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
    float extent=(3.11/n)*(.89+.17*layer);
    // The shorter ring wraps around the heart.
    float detail=1.-smoothstep(.056,.229,px*5.16);
    for(int i=0;i<int(n);i++) {
        float mid=float(i)*(2.*pi/n)+rot;
        float sn=sin(mid);
        float cs=cos(mid);
        float along=dot(p,float2(cs,sn));
        if (along<.0 || along>1.193) continue;
        float sid=dot(p,float2(-sn,cs));
        // Even at the shortest rim, leave space for the full twist and shadow.
        if (abs(sid)>.1212+extent*(.32+.71*min(1.10,along/.7539))) continue;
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
        if (d>=.7*px) continue;
        // A folded petal is lit through its tissue on one side and by
        // the winter sky on the other. The small cup shades the outer one.
        float day=.53-.43*sn-.14*cs;
        float turned=v*.91+.118*sin(4.21*u+mid);
        float lamina=saturate(1.-turned*turned);
        float fold=sin(5.73*u+turned*.99+mid*.612);
        float crease=silk(turned+.32+.19*fold,.431);
        float3 tint=mix(glass.root,glass.tint,smoothstep(.108,.854,u));
        float light=.204+.458*day+.141*lamina;
        float rimLight=smoothstep(.553,1.,u)*light;
        tint=mix(tint,glass.lip,rimLight*.788);
        tint*=.586+.214*day+.081*layer+.141*lamina+.079*fold;
        float bevel=silk(d+.021,.024+px*.39);
        float thickness=silk(turned-.616,.271);
        tint+=glass.lip*(.163*crease+.072*thickness)*arch;
        tint+=glass.tint*(.092*bevel+.097*silk(u-.438,.196)*intensity);

        // Sweep branching veins towards the tip. Broaden their reflection
        // by the footprint so the inner corolla reads as veined satin.
        float shaft=x+.012*fold*arch;
        float fork=abs(shaft)-.58*width*arch;
        float stroke=.0078+.459*px;
        float relief=silk(shaft,stroke)+.586*silk(fork,stroke*1.18);
        float branches=(u-abs(v)*(.24-.06*u)+.051*v*v+.023*sn)*5.16;
        float vessel=abs(fract(branches+.5)-.5);
        float flank=arch*smoothstep(.052,.242,abs(v))*(.523+.477*lamina);
        tint*=1.-(.146*silk(vessel,.077+px)*detail+.069*abs(v))*flank;
        tint+=glass.lip*(.231*relief*arch+.166*bevel*(.43+.57*day));
        tint+=ivory*(detail*.128*silk(vessel-.117,.087+px)*flank+.058*day*crease*arch);
        // A thin lip, wider on the sunward side and gently absorbed
        // where two petals overlap.
        float3 gilt=mix(glass.lip*.761,ivory,day*.478+.229+intensity*.098);
        tint=mix(tint,gilt,.516*silk(d,.0086+px*.741));
        tint+=ivory*(.053*bevel*day+.076*intensity);
        col=mix(col,tint,edge(d,px)*(.86+.083*layer));
    }
    return col;
}

static inline float3 heart(float3 col,float2 p,float a,float r,float px,float glow,float t) {
    if (r>.435) return col;
    float spoke=fract(a*1.591549+.5)-.5;
    float alternate=cos(a*5.)*.026;
    float z=r-.286-alternate;
    float fil=silk(spoke*r*.628,.007+px*.451)*smoothstep(-.023,.0,-z);
    col=mix(col,ivory,.416*fil);
    float pollen=length(float2(z,spoke*r*.628));
    col=mix(col,brass,edge(pollen-.023,px));
    col+=ivory*.487*silk(pollen,.018+px*.37);
    // Translucent amber seed. Keep the warm core distinct from a cool
    // arc of reflected sky instead of stacking narrow concentric outlines.
    float d=r-.166;
    float3 seed=mix(float3(.234,.126,.063),brass,saturate(.77-p.y*2.941));
    seed*=.86+.14*silk(d,.041);
    float2 focus=p+float2(.019,.037);
    float3 resin=mix(float3(.963,.571,.166),float3(.373,.106,.033),silk(r-.137,.056));
    resin+=float3(1.,.745,.343)*silk(length(focus),.097)*(.269+.54*glow);
    resin+=ivory*.617*silk(length(focus+float2(.02,.028)),.031);
    resin+=ivory*.392*silk(d+.046,.011+px*.36);
    resin+=ivory*.3*silk(p.y+.067-.27*p.x,.018)*silk(p.x,.058);
    seed=mix(seed,resin,edge(r-.134,px));
    col=mix(col,seed,edge(d,px));
    float sparkle=.46+.39*cos(t*1.53);
    float2 star=p+float2(.071,.097);
    float ray=silk(star.x,.009)*silk(star.y,.131)+silk(star.y,.009)*silk(star.x,.098);
    return col+ivory*(ray*(.151+.31*glow)*sparkle+.19*glow*silk(r,.173));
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
    // A short travelling ring illuminates the inner petal tissue.
    float warmth=glow*silk(r-.32-1.21*(1.-glow),.28);
    float shade=silk(length(p-float2(.09,.165)),.78);
    col=mix(col,ink,.61*shade);
    col+=glass.tint*((.127+.307*glow)*silk(r,.827));
    if (r<1.23) col=petals(col,p,rot,width,glass,glow,0.,breeze);
    col*=1.-.365*silk(r,.58);
    if (r<.984) col=petals(col,p/(.662+.105*spread),rot+pi/glass.lobes,width*1.33,glass,glow,1.,breeze);
    col+=float3(1.,.617,.223)*(.126+.262*glow)*silk(r,.416);
    col+=glass.lip*warmth*.207*silk(r,.83);
    col=heart(col,p,a,r,width,glow,t+arm);
    if (glow>.035) {
        // The pulse travels along each filament on the downbeat.
        float section=(a+.31*arm-.49*beat)*1.432394;
        float sector=fract(section+.5)-.5;
        float phase=beat*(3.44+.67*cos(floor(section+.5)*4.18879));
        float petal=length(float2(r-.46-phase,sector*.698*r));
        float afterglow=(.16*silk(petal,.116)+.447*silk(petal,.029+width*.312))*glow;
        float dust=silk(sector*r,.0092+width*.417)*silk(r-.68-phase,.246);
        float falloff=1.-smoothstep(1.17,1.43,r);
        col+=ivory*falloff*(afterglow+.113*dust*glow);
    }
    return col;
}

// One glasswing follows the accents of the four living chords. It rests
// on the current corolla just outside the amber seed, then dips across
// the sun and lands on the next flower. The wings fold in perspective.
static inline float3 glasswing(float3 col,float2 uv,float2 metric,float t,float px,
                               float scale,constant float4 *board) {
    float4 bar=board[0];
    float clock=bar.x*4.;
    int index=clamp(int(clock),0,3);
    float4 first=board[index+1],next=board[((index+1)&3)+1];
    float leave=smoothstep(.14,.995,fract(clock));
    float soar=4.*leave*(1.-leave);
    // Shoulder of each cup, with opposite handedness across the aisle.
    float2 a=first.xy*metric+float2(first.x<.5 ? 1. : -1.,-.51)*(.121+.063*first.w)*scale;
    float2 b=next.xy*metric+float2(next.x<.5 ? 1. : -1.,-.51)*(.121+.063*next.w)*scale;
    float2 perch=mix(a,b,leave);
    perch.y-=scale*(.137*soar+.027+.022*sin(t*2.19));
    perch.x+=scale*(.083*soar*sin(t*1.12)+.018*cos(t*1.784));
    float2 p=(uv*metric-perch)/(.767*scale);
    if (max(abs(p.x),abs(p.y))>.126) return col;
    float swing=.729*sin(t*.913)+.576*(b.x-a.x)*soar;
    float2 up=float2(sin(swing),-cos(swing));
    float2 q=float2(abs(dot(p,float2(-up.y,up.x))),dot(p,up));
    float wing=.691+.226*sin(t*7.453+.97*sin(t*1.37))+.089*cos(t*3.6);
    float light=.56+.363*sin(t*2.17)+.21*bar.w;
    float2 u=float2(q.x/wing,q.y);
    float2 fore=float2(u.x-.041,.96*u.y-.014-.497*u.x);
    float2 aft=float2(u.x-.033,u.y+.003+.248*u.x);
    float front=length(fore*float2(1.,1.641))-.046;
    front+=.003*sin(151.*fore.y+31.*fore.x);
    float rear=length(aft*float2(1.14,1.36))-.034;
    rear+=.0025*sin(231.*u.x);
    float d=max(.002-u.x,min(front,rear));
    float e=px/(.767*scale);
    float margin=e*min(2.59,1./wing);
    float r2=dot(q,q);
    float3 gold=float3(1.,.805,.391);
    float fall=exp2(-r2*317.)*(1.-smoothstep(.011,.0157,r2));
    col+=gold*fall*(.064+.106*light);
    if (d<margin) {
        float streak=silk(u.y-.94*u.x,.0013+margin*.58);
        float vein=silk(u.y-.28*u.x,.0012+margin*.47)+silk(u.y+.56*u.x,.0014+margin*.39);
        float3 satin=mix(float3(.028,.202,.353),float3(.044,.702,.739),silk(u.x-.049,.023));
        satin=mix(satin,ivory,(.289+.31*light)*silk(u.x-.024,.032));
        satin=mix(satin,ink,.87*smoothstep(-.012,-.004,d));
        satin+=gold*(.514*silk(d+.003,.0011+margin*.49)+.431*streak+.315*vein);
        float eye=length(aft-float2(.014,-.002));
        satin=mix(satin,ivory,edge(eye-.007,margin));
        satin=mix(satin,ink,edge(eye-.0045,margin));
        float lobe=length(fore-float2(.016,.003));
        satin+=ivory*.256*silk(lobe-.011,.001+margin*.42);
        float arc=abs(u.y-.014)-u.x*.63;
        float line=fract(arc*51.+.27)-.5;
        satin*=1.-.147*silk(line,.061+margin*18.);
        col=mix(col,satin,.962*edge(d,margin));
    }
    float body=length(float2(q.x,max(0.,abs(q.y-.008)-.021)));
    col=mix(col,ink,edge(body-.0044,e));
    col+=ivory*silk(q.x,.0015+e*.49)*silk(q.y-.016,.014)*.72;
    float antenna=q.x-.009-1.14*(q.y-.042);
    col+=gold*silk(antenna,.0009+e*.44)*silk(q.y-.041,.009)*.52;
    return col;
}

static inline float3 pollen(float2 p,float t,float px) {
    // A small number of out-of-focus pollen grains in the lit plane.
    float2 cell=p*float2(5.41,4.88)+float2(.168*sin(p.y*12.+t*.347),t*.134);
    float2 rand=hash22(floor(cell)+14.65);
    if(rand.y<.42) return 0.;
    float2 q=(fract(cell)-.5-.637*(rand-.5))*float2(.185,.205);
    float d2=dot(q,q);
    if(d2>.00084) return 0.;
    float blink=.31+.172*sin(18.*rand.y+1.19*t);
    float w=.0018+.00183*rand.x+.49*px;
    float bead=exp2(-d2/(w*w))+.22*exp2(-d2*8140.);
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
    col=hothouse::panes(col,uv,metric,t,px);
    if (air.rain>0.) col+=hothouse::mist*.24*air.rain*scorelight::rain(uv*metric,t,px);
    col=hothouse::thicket(col,uv,metric,t,px);
    col=hothouse::fern(col,uv,metric,t,px);
    // Refracted daybreak descends from the left side of the vault.
    float x=(uv.x-.5)*metric.x;
    float u=x-.44*(uv.y-.37)*metric.y;
    float beam=silk(u+.116,.214)*silk(uv.y-.423,.224);
    if (beam>.003) {
        float temper=sin(t*.887+u*17.);
        float flute=cos(u*126.+.83*temper-.403*t);
        float comb=sin(u*41.+.366*flute-.39*temper);
        float shafts=smoothstep(-.89,.921,.61*comb+.39*flute);
        float3 tone=mix(hothouse::mist,hothouse::ivory,.51+.41*comb);
        col+=tone*(.063+.133*shafts*shafts)*beam;
    }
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
    col=hothouse::glasswing(col,uv,metric,t,px,scale,board);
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
