// Far shore. The concert, its print and the sketch use one camera.
// Heights increase down the image. A reflected sample travels through
// the very same ridges as a direct ray, displaced by the water normal.
namespace estuary {
constant float waterline=.483;
constant float3 blueInk=float3(.033,.116,.151);

struct Air {
    float2 sun;
    float3 light, veil;
    float px, aspect, width, t;
    float night, late, wet, wind, rain, swell, brook, mist, lightning, energy;
};

// The landscape is composed in display pigment space. Use a cubic
// interpolant between adjacent washes rather than a screen-space grain.
static inline float wash(float2 p) {
    float2 i=floor(p);
    float2 f=fract(p);
    f=f*f*(3.-2.*f);
    float4 h=fract((i.x+i.y*157.+float4(0.,1.,157.,158.))*.1031);
    h*=h+33.33;
    h=fract(2.*h*h);
    float2 row=mix(h.xz,h.yw,f.x);
    return mix(row.x,row.y,f.y);
}
static inline float drift(float x) {
    float2 h=fract((floor(x)+float2(0.,1.))*.1031);
    h*=h+33.33;
    h=fract(2.*h*h);
    float f=fract(x);
    return mix(h.x,h.y,f*f*(3.-2.*f));
}
static inline float silk(float d,float width) {
    return exp2(-meadowSquare(d/width));
}
static inline float stroke(float d,float px) {
    return 1.-smoothstep(-.713*px,.718*px,d);
}
static inline Air air(float2 resolution,float t,float progress,float night,
                      float energy,float4 weather,float2 airMass) {
    Air a;
    a.px=1./max(1.,resolution.y);
    a.aspect=resolution.x*a.px;
    a.width=max(.936,1.189*a.aspect);
    a.t=t;
    a.night=saturate(night);
    float p=saturate(progress);
    a.late=smoothstep(.483,.956,p)*(1.-a.night);
    a.sun=float2(.308+.347*p,.273+.033*a.late-.011*sin(3.14159*p)-.023*a.night);
    a.wind=saturate(weather.z+weather.w*.861+airMass.x*.4);
    a.rain=saturate(weather.x+.593*weather.w);
    a.wet=saturate(a.rain+weather.w*.368);
    a.brook=saturate(weather.y);
    a.swell=saturate(airMass.x);
    a.mist=saturate(airMass.y);
    a.energy=saturate(energy);
    float storm=max(0.,sin(.711*t)+.071*cos(2.134*t));
    a.lightning=weather.w*.207*smoothstep(.907,1.013,storm);
    a.light=mix(float3(1.05,.806,.532),float3(1.157,.589,.227),a.late);
    a.light=mix(a.light,float3(.723,.883,.961),a.night);
    a.light=mix(a.light,float3(.539,.626,.651),a.wet*.62);
    a.veil=mix(float3(.914,.848,.724),float3(1.025,.702,.429),a.late);
    a.veil=mix(a.veil,float3(.254,.424,.517),a.night);
    a.veil=mix(a.veil,float3(.523,.643,.664)*(1.-.439*a.night),.653*a.wet);
    return a;
}

// High-altitude layers. Slow advection is independent of the much faster
// wind over the water. Fine cloud strands pass in front of the solar disc.
static inline float3 sky(float2 uv,Air a) {
    float2 d=(uv-a.sun)*float2(a.aspect,1.);
    float x=(uv.x-.5)*a.aspect;
    float y=uv.y;
    float r=length(d);
    float radius=min(.069*a.aspect,.044);
    float n=a.night;
    float3 high=mix(float3(.066,.225,.288),float3(.129,.163,.257),a.late);
    float3 middle=mix(float3(.403,.637,.685),float3(.692,.514,.468),a.late);
    float3 low=mix(float3(.984,.858,.728),float3(.996,.655,.411),a.late);
    high=mix(high,float3(.011,.036,.079),n);
    middle=mix(middle,float3(.069,.153,.245),n);
    low=mix(low,float3(.273,.418,.498),n);
    // Thin air is cooler across the light than directly towards it.
    // A single continuously turning wash replaces a stack of straight bands.
    float h=y-.034*x+.016*sin(8.41*x+.64);
    float height=smoothstep(-.006,.41,h);
    float3 col=mix(mix(high,middle,height),mix(middle,low,height),height);
    float across=smoothstep(.033,.388,abs(d.x));
    col=mix(col,middle,.216*across*smoothstep(.088,.279,y));
    float3 overcast=mix(float3(.114,.188,.232),float3(.621,.716,.723),smoothstep(.064,.433,y));
    col=mix(col,overcast*(1.-.631*n),a.wet*.749);
    float transmission=1.-.633*a.wet-.206*a.mist;
    float halo=exp2(-r*8.53)*transmission*smoothstep(.011,.227,y);
    col=mix(col,a.light,halo*(.508-.081*n));
    col+=a.light*halo*(.183+.014*n);
    float corona=silk(r-radius,.021+.022*n);
    col+=float3(1.,.945,.829)*corona*(.059+.039*n)*transmission;

    // Shear each altitude independently. Broad rolling banks are cooler
    // underneath, with a comb of cirrus catching light along the upper edge.
    float wind=a.t*(.0023+.0047*a.wind);
    float2 q=float2(x-wind,y+.093*x-.023*cos(4.172*x+.774));
    float a0=wash(q*float2(6.84,19.07)+float2(-.36*q.y+.735,1.09));
    float a1=wash(q*float2(12.17,47.6)+float2(.53*q.y-.371*wind+3.217,1.493*a0+.373));
    float a2=wash(q*float2(28.34,129.4)+float2(.841*a0,1.19*a1+2.337*a0));
    float detail=1.-smoothstep(.233,.756,a.px*219.);
    float curl=.336*a0+.397*a1+.267*a2;
    float filament=wash(q*float2(58.27,219.)+float2(-wind,1.522*a2+2.71*a1));
    float cover=smoothstep(.368,.836,curl);
    float clouds=smoothstep(.015,.166,y)*(1.-smoothstep(.317,.438,y));
    float folds=saturate(.196+.369*a1+.233*a0+.52*(a2-.267));
    float3 lead=mix(float3(.176,.371,.446),float3(.42,.279,.426),a.late)*(1.-.757*n);
    float3 cirrus=mix(float3(.958,.909,.836),a.light,.24+.54*halo);
    cirrus=mix(cirrus,float3(.484,.619,.713),n);
    float flare=(halo*.247+(.626+.057*across)*(.57+.43*smoothstep(.05,.217,y)))*(1.-.663*n);
    float shadow=cover*(.134+.319*a.wet)*(1.-.641*n);
    float haze=smoothstep(.261,.813,folds)*(.693+.33*detail*(filament-.54));
    float hem=silk(curl-(.571+.078*filament),.054)*smoothstep(.416,.83,a1);
    float streak=silk(curl+.122*a2+.048*filament-.661,.022)*detail*filament;
    col=mix(col,lead,shadow*clouds);
    col=mix(col,cirrus,clouds*flare*(cover*haze+.327*hem+.194*streak));
    // Warm filaments run along the shear through cooler, receding vapour.
    float trace=silk(curl-.546-.083*a1+.054*filament,.087);
    col+=cirrus*trace*(.046+.084*halo)*clouds*(.37+.63*a1);
    col+=a.lightning*(.42+.64*a0);
    if(n>.01 && y<.359 && r>radius+.002) {
        float2 f=float2(x,y)*37.39;
        float2 star=hash22(floor(f));
        if(star.x>.58) {
            float2 p=fract(f)-.121-.758*hash22(floor(f)+1.63);
            // Integrate the unresolved core over its projected pixel.
            float focus=mix(1784.,263.,star.y);
            float focusGain=1./(1.+.12*focus*meadowSquare(37.39*a.px));
            float point=focusGain*exp2(-dot(p,p)*focus*focusGain);
            float pulse=.827+.173*cos(a.t*1.084+star.y*38.13);
            float grain=(.682*point+.123*exp2(-dot(p,p)*52.))*pulse*n*transmission;
            col+=float3(.973,.973,.895)*grain*(1.-cover*.856)*(1.-smoothstep(.185,.337,y));
        }
    }
    if(r<radius+.023) {
        float edge=stroke(r-radius,a.px);
        float3 paper=mix(float3(1.,.998,.941),float3(.93,.974,.977),n);
        float radial=saturate(r/radius);
        float3 sun=mix(paper,a.light,.197*smoothstep(-radius,radius,d.y));
        sun*=1.-.038*radial*radial*radial;
        if(n>0.) {
            float shelf=wash(float2(d.x+d.y,d.y-d.x)*63.);
            float maria=.067*smoothstep(.43,.78,shelf+.136*wash(d*169.))+.023*wash(d*259.);
            sun-=maria*n;
        }
        float filter=1.-a.wet*.41-a.mist*.113-cover*(.105+.178*smoothstep(.457,.931,a1));
        col=mix(col,sun,edge*filter);
        col+=a.light*.034*silk(r-radius,.005)*transmission;
    }
    return col;
}

#include "MeadowPassage.h"

// Projecting the surface into receding bands keeps distant ripples fine
// and close ones broad. Light and the reflected shore share a wave field.
static inline float3 lake(float2 uv,Air a,float4 touch) {
    float h=uv.y-waterline;
    float x=(uv.x-.5)*a.aspect;
    float t=a.t;
    float d=(uv.x-a.sun.x)*a.aspect;
    float plane=max(.0,h);
    float q=1./(.091+plane);
    float w=1.+.682*a.wind+.37*a.brook+.45*a.wet;
    float2 p=float2(x*5.941*q,35.241*log2(.114+plane));
    float forward=t*(.832+.687*a.swell);
    // Perspective compresses the last rows of ripples near the bank.
    // The derivative of log2(depth) gives their frequency in pixels. Fold
    // unresolved octaves back towards the mean before bending the image.
    float footprint=50.843*a.px/(.114+plane);
    float broad=1.-smoothstep(.246,.964,1.247*footprint);
    float lace=1.-smoothstep(.241,.989,2.67*footprint);
    float wave=wash(p*float2(.623,.511)+float2(-.37*t,.467*forward));
    float chop=broad==0. ? .32+.36*wave : mix(.32+.36*wave,wash(p*float2(1.167,1.247)+float2(.011*t,-1.13*forward)+wave*.732),broad);
    float fine=lace==0. ? .42+.16*wave : mix(.42+.16*wave,wash(p*float2(1.77,2.67)+float2(.171*t,1.42*forward)+chop*.719),lace);
    float ripple=(wave-.5)*.466+(chop-.5)*.347+(fine-.5)*.187;
    float strike=.0;
    float crest=.0;
    if (touch.w>.001 && touch.y>=.478 && abs(uv.y-touch.y)<.162 && abs(uv.x-touch.x)*a.aspect<.36) {
        float2 v=(uv-touch.xy)*float2(a.aspect,2.37);
        float r=length(v);
        float k=max(.0,touch.z);
        // The contact patch has finite size, so the first crest has
        // finite speed. Integrate the crest over both pixel and travel.
        float distance=sqrt(k+.126);
        float front=.016+(distance-.354965)*.142;
        float band=r-front+.005*ripple;
        float fall=touch.w*(1.-smoothstep(.0,2.,k));
        float blur=meadowSquare(a.px*.873)+meadowSquare(.00129/distance);
        float spread=sqrt(.0031*.0031+blur);
        float circle=sin(233.*band)*silk(band,.046)*smoothstep(.0,.031,r);
        ripple+=.203*circle*fall;
        float peaks=silk(band,spread)+.385*silk(band+.026,.89*spread)+.17*silk(band-.021,1.44*spread);
        strike=fall*(.39+.61*smoothstep(0.,.087,k))*(.00287/spread)*peaks;
        crest=fall*(.479*silk(band,.024)+.426*silk(r,.017));
    }
    float amplitude=min(.062,plane*.335)*w;
    float offset=ripple*amplitude;
    float2 sample=float2(uv.x+offset*.491/a.aspect,waterline-plane+offset);
    float3 under=mix(float3(.331,.583,.619),float3(.788,.467,.314),a.late);
    under=mix(under,float3(.087,.222,.314),a.night);
    // A changing normal can cover several neighbouring trees at once.
    // Resolve the reflected contour at the width of that moving footprint.
    Air reflected=a;
    reflected.px+=min(.00235,.097*amplitude*footprint);
    float3 mirror=landscape(under,sample,reflected,1.);
    float3 body=mix(float3(.058,.292,.332),float3(.052,.158,.211),a.night);
    body=mix(body,float3(.147,.218,.201),a.late*.72);
    float depth=smoothstep(.0,.216,plane);
    float3 water=mix(mirror,body,.249+.702*depth);
    float gap=silk(d,.103+.271*plane);
    float slope=.221*a.swell*sin(plane*57.-.67*t+2.4*x);
    float sparkle=.599*chop+.228*fine+.173*wave;
    float facet=smoothstep(.465,.812,sparkle);
    float rim=silk(d+ripple*.041,.018+plane*.148);
    float calm=(1.-.639*a.wet)*(1.-.361*a.mist);
    float light=calm*(.176+.161*facet)*gap;
    water=mix(water,a.veil,light);
    water+=a.light*(.024+.085*facet)*gap*(1.-.44*a.night);
    float path=rim*(.34+.66*calm)*(.849+.193*a.energy);
    float flakes=smoothstep(.518,.793,sparkle+.069*slope);
    float3 spec=mix(float3(1.21,1.036,.716),float3(.698,.868,.941),a.night);
    water+=spec*(.026+.417*flakes+.106*silk(sparkle-.709,.087))*path;
    water+=float3(.113,.184,.211)*ripple*(.712+.371*depth);
    water+=a.light*(.56*strike+.28*crest);
    water+=a.veil*.096*silk(plane,.0021)*calm;
    // Resolve the contact between upright and reflected dark masses.
    return mix(mirror,water,smoothstep(.0,2.31*a.px,plane));
}

// A narrow skiff at rest. The reflection is drawn with the same hull
// and oar, broken up along the vertical as each wave passes underneath.
static inline float3 skiff(float3 col,float2 uv,Air a) {
    float x=.694+.031*sin(a.t*.041+.741);
    float size=min(.056*a.aspect,.039);
    float2 p=(uv-float2(x,.566))*float2(a.aspect,1.)/size;
    if(abs(p.x)>1.638 || abs(p.y)>1.) return col;
    float px=a.px/size;
    p.y-=.017*sin(a.t*1.79);
    if(p.y>.0) {
        float w=length(p*float2(.874,5.93))+.188*p.x;
        float spread=sqrt(.073*.073+3.36*px*px);
        float sheet=(silk(w-.817,spread)+.33*silk(w-1.121,spread))*(.073/spread);
        col=mix(col,a.light,.276*sheet);
    }
    float y=p.y;
    if(y>0.) {
        float shift=mix(.5,wash(p*float2(2.3,18.17)+a.t),1.-smoothstep(.33,1.35,px*18.17));
        px*=1.47;
        p.x+=.268*(shift-.5);
        p.y=-1.34*y+.12*(shift-.5);
    }
    float profile=p.y+.059+.121*p.x*p.x;
    float hull=max(abs(profile)-.074+.086*p.x*p.x,abs(p.x)-.882);
    float lip=max(abs(profile+.058-.052*p.x*p.x)-.017,abs(p.x)-.879);
    float oar=max(abs(p.y+.168-.337*(p.x+.274))-.018,abs(p.x+.417)-.428);
    float seat=max(length((p-float2(.079,-.138))*float2(.693,.896))-.164,-p.y-.296);
    float post=max(abs(p.x-.391)-.015,abs(p.y+.319)-.189);
    float3 dark=float3(.068,.058,.052)*(1.-.414*a.night);
    float3 boat=mix(col,dark,stroke(min(min(hull,lip),min(oar,min(post,seat))),px));
    float reed=stroke(abs(p.y+.311-.349*powr(abs(p.x-.079),1.67))-.014,px);
    reed*=stroke(abs(p.x-.078)-.205,px);
    float lath=stroke(abs(p.y+.213)-.067,px)*stroke(abs(p.x-.084)-.122,px);
    float weave=.063+.047*sin(53.*p.x);
    boat+=float3(1.,.764,.349)*(.334*reed+lath*weave);
    float glaze=stroke(lip,px);
    boat=mix(boat,float3(.826,.514,.193),glaze*.63);
    float2 lantern=p-float2(.391,-.462);
    float r=length(lantern*float2(1.,.776));
    boat=mix(boat,float3(.958,.5,.147),stroke(r-.048,px)*(.64+.36*a.night));
    boat+=float3(1.21,.576,.131)*(.66*silk(r,.154)+.187*silk(r,.382))*a.night;
    return mix(col,boat,y>.0 ? .389*silk(y,.461) : .936);
}

// Elliptical floating leaves. The gap between the lobes casts its own
// small shadow into the water and interrupts the bright rim.
static inline float3 pad(float3 water,float2 p,float scale,float yaw,float3 reed,float e) {
    p/=scale;
    if(abs(p.x)>1.22 || abs(p.y)>.487) return water;
    e/=scale;
    float2 q=float2(p.x,4.11*p.y-.231*p.x);
    float r=length(q);
    float wedge=p.x*.249-abs(q.y-yaw*p.x);
    float d=max(r-1.,wedge);
    float shade=length(q-float2(.02,-.423));
    float cover=stroke(d,3.7*e);
    water*=1.-.393*stroke(shade-.968,3.7*e);
    float3 leaf=mix(float3(.029,.152,.165),reed,saturate(.483+.193*q.x+.287*q.y));
    float vein=silk(q.y+.527*p.x,.031+e)*saturate(1.-r);
    leaf+=float3(.044,.122,.07)*vein;
    water=mix(water,leaf,.962*cover);
    float edge=silk(d+.041,.05+e)*smoothstep(-.11,.67,q.y);
    return water+reed*(.521*edge);
}

// A ring from a played note slowly opens the nearer lily. Distance is
// measured in the same compressed plane as the wake, not screen units.
static inline float3 lilies(float3 water,float2 uv,Air a,float4 touch) {
    if(uv.y<.556 || uv.y>.671) return water;
    bool west=uv.x<.5;
    float size=min(.047*a.aspect,.029)*(west?1.:.743);
    float2 center=west ? float2(.222,.623) : float2(.861,.606);
    float2 p=(uv-center)*float2(west?a.aspect:-a.aspect,-1.)/size;
    if(abs(p.x)>2.87 || abs(p.y)>1.49) return water;
    float e=min(.132,a.px/size);
    float time=a.t*(.873+.097*a.swell)+(west?.53:5.61);
    p+=float2(.079*sin(.463*time),.031*sin(1.53*time));
    float dusk=.463*a.night+.177*a.wet;
    float3 reed=mix(float3(.257,.466,.298),float3(.693,.456,.193),a.late)*(1.-dusk);
    float wake=length(float2(p.x*.638,p.y*2.69));
    float gloss=silk(wake-1.142-.092*sin(1.4*time),.044+e)+.371*silk(wake-1.361,.044+e);
    water=mix(water,a.veil,gloss*(.031+.117*silk(p.x-.329,1.15)));
    if(west) {
        water=pad(water,p-float2(-1.268,.127),.747,-.41,reed,e);
        water=pad(water,p-float2(.951,.246),.673,.221,reed*.93,e);
        water=pad(water,p-float2(-.312,-.158),1.12,-.396,reed*1.091,e);
    } else {
        water=pad(water,p-float2(.112,.107),1.072,.431,reed*.839,e);
        water=pad(water,p-float2(1.361,-.226),.788,-.272,reed,e);
        water=pad(water,p-float2(-1.872,-.326),.493,-.169,reed*.94,e);
        p.x+=.271;
    }
    if(abs(p.x)>1.334 || abs(p.y)>.989) return water;
    float bloom=0.;
    if(touch.w>.001 && touch.y>=.478) {
        float distance=length((center-touch.xy)*float2(a.aspect,2.37));
        float age=touch.z-min(1.17,distance*2.8);
        bloom=touch.w*smoothstep(-.08,.26,age)*(1.-smoothstep(.53,1.77,age))*silk(distance,.216);
    }
    float wind=.089*sin(time*.761)+.101*a.wind;
    p.x+=wind*p.y;
    float sun=.423+.161*sin(time*.384)+.119*a.energy+.301*bloom;
    float fold=saturate(sun-.273*a.night+.084*a.swell-(west?0.:.317));
    float3 ivory=mix(float3(.991,.897,.693),float3(.718,.846,1.),a.night);
    float3 petal=mix(float3(.842,.432,.324),float3(.766,.731,.933),a.night);
    float3 dye=mix(petal,ivory,west?.264:.536)*(1.-.427*a.night-.13*a.wet);
    float lamp=.43*a.night+.58*bloom+.114*a.energy;
    float rad=length(float2(p.x,p.y*2.74+.31));
    water+=ivory*(.074+.167*lamp)*silk(rad-.817,.138);
    water+=dye*.219*silk(rad,.511);
    if(p.y<-.126) return water;
    // Inner cup and two successively wider whorls. Each petal has a
    // tapered tip, a dark fold at the base and a translucent sunward rim.
    float2 b=float2(p.x,p.y+.041);
    if(!west) b.x=1.26*b.x+.34*b.y;
    for(int i=0;i<3;i++) {
        float k=float(i);
        float spread=(.17+.329*k)*(.654+.572*fold);
        float2 axis=float2(spread,.762-.214*k-.102*fold);
        float2 v=float2(abs(b.x+.046*k*b.y),b.y);
        float h=saturate(dot(axis,v)/dot(axis,axis));
        float dist=length(v-axis*h);
        float width=(.66+.33*fold)*(.158-.022*k)*h*(1.-h)*(5.83-3.051*h);
        float edge=dist-width;
        float3 silkTone=mix(dye*.433,ivory*(.934-.226*a.night),smoothstep(.066,.967,h));
        silkTone+=dye*.27*silk(edge+.018,.013+e);
        silkTone+=ivory*lamp*.53*silk(h-.493,.365);
        water=mix(water,silkTone,stroke(edge,e));
    }
    float heart=length(b-float2(.0,.189));
    water+=float3(1.,.649,.291)*(.499+lamp)*silk(heart,.136);
    return water+ivory*(.038+.233*lamp)*silk(heart,.373);
}

// Foreshortened silvergrass. Each blade bends from a fixed root into
// the wind. The upper rachis carries staggered, backlit sprays of seed.
struct Bank {
    float border, fog, shore;
};

static inline Bank bank(float2 uv,Air a) {
    float border=smoothstep(.159,.51,abs(uv.x-.503));
    float x=(uv.x-.5)*a.aspect;
    float fog=wash(float2(x*4.9,uv.y*28.3))*(1.-smoothstep(.762,.84,uv.y));
    return {border,fog,.721-.046*border+.014*fog-.027*clamp(x,-.43,.43)};
}

static inline float3 grass(float3 col,float2 uv,Air a,Bank ground) {
    float y=uv.y;
    float x=(uv.x-.5)*a.aspect;
    float border=ground.border;
    float3 green=mix(float3(.034,.112,.113),float3(.021,.062,.088),a.night);
    if(y>=.84) return green*.67;
    float3 reflected=mix(float3(.407,.477,.324),float3(.109,.261,.247),a.night);
    float fog=ground.fog;
    float shore=ground.shore;
    float mud=smoothstep(shore-.079,shore+.015,y);
    col=mix(col,green*(.67+.299*fog),mud);
    if(y>.837 || abs(uv.x-.5)<.054) return col;
    // Both limits of a blade vary linearly with the bank index.
    float span=.059+.094*border;
    if(y>shore+.0931 || y<shore-.0171-max(.53*span,.988*span-.036)) return col;
    // Each patch has its own height and lean. The stem and its plume
    // share a moving centreline to keep the seed head attached in the wind.
    float breeze=.343+.266*a.wind+.164*sin(.754*a.t+x*7.);
    float dazzle=silk((uv.x-a.sun.x)*a.aspect,.246);
    float3 light=mix(float3(.899,.732,.437),a.light,.439);
    float cluster=drift(28.42*x+19.643);
    for(int i=0;i<3;i++) {
        float k=float(i);
        float along=shore+.018*k-y;
        float freq=121.-36.*k;
        float height=(.059+.094*border)*(.53+.229*k);
        // No blade coverage below the root or above the final seed.
        if(along<=-.057 || along>height+.017) continue;
        float gust=.552+.36*sin(11.73*x+a.t*.611+3.551*k);
        float bend=breeze*gust+.071-.13*cluster;
        float axis=x-along*(bend+along*1.73);
        float cell=axis*freq+16.739*k;
        float2 seed=hash22(float2(floor(cell),14.71*k));
        float z=along/(height*(.384+.511*seed.x+.13*cluster));
        if(z>=1.052) continue;
        float j=fract(cell)-.321-.254*seed.y;
        j+=.129*z*sin(3.47*z+seed.y*41.84);
        float d=abs(j);
        float edge=a.px*freq*1.87;
        float bloom=smoothstep(.428,.534,seed.y);
        float lamina=saturate(1.-meadowSquare((z-.244)/.638));
        float blade=(.102+.149*seed.x)*(.81-.376*bloom)*lamina;
        float width=max(blade,(.037+.017*bloom)*(1.-smoothstep(.682,.996,z)));
        float cover=stroke(d-width,edge)*smoothstep(-.057,-.019,along);
        cover*=1.-smoothstep(.846,1.018,z);
        float density=smoothstep(.106,.33,abs(uv.x-.5)+.118*(seed.x-.5));
        float body=saturate(seed.x*.527+.231*z-.127*k);
        float3 tone=mix(green*.441,reflected,body);
        float ridge=silk(j-.046,.021+edge*.313);
        tone+=light*(.079+.187*seed.y)*ridge*saturate(z+.18);
        col=mix(col,tone,cover*.931*density);
        if(bloom>.001 && z>.584) {
            float plume=saturate(1.-meadowSquare((z-.82)/.226));
            float strand=sin(z*36.2-d*7.34+seed.x*4.7);
            float fine=1.-smoothstep(.092,.249,edge);
            float widthSeed=plume*(.116+.076*seed.y)*(.815+.181*fine*strand);
            float seedCover=stroke(d-widthSeed,edge*1.17)*smoothstep(.584,.839,z);
            seedCover*=1.-smoothstep(.916,1.052,z);
            float tint=seed.y*(.493+.369*dazzle)*(.834+.119*fine*strand);
            float3 seedColor=mix(reflected,light,tint)+.164*light*ridge;
            col=mix(col,seedColor,bloom*seedCover*.771*density);
        }
    }
    return col;
}

// Rain and the corresponding capillary rings are evaluated only when
// that weather is present. Pulse amplitude follows the local sound bed.
static inline float3 shower(float3 col,float2 uv,Air a) {
    if(a.rain<.001 || uv.y>=.761) return col;
    // The shutter sees a streak over part of the frame. Leave a dark
    // margin at both ends of a cell so adjacent drops never swap in view.
    float2 p=float2(uv.x*a.aspect+.167*uv.y,uv.y-a.t*.443);
    float2 grid=p*float2(88.,13.24);
    float column=hash12(float2(floor(grid.x),7.235));
    grid.y+=column*(3.691-a.t*2.781);
    float2 seed=hash22(floor(grid));
    float2 q=fract(grid)-float2(.24,.422)-float2(.52,.156)*seed;
    float width=sqrt(.056*.056+.148*meadowSquare(88.*a.px));
    float drop=silk(q.x,width)*silk(q.y,.194)*(.55+.45*column)*(.0301/width);
    drop*=1.-smoothstep(.296,.418,abs(q.y));
    col+=float3(.127,.181,.193)*drop*a.rain*seed.y*(1.-smoothstep(.687,.761,uv.y));
    if(uv.y>waterline && uv.y<.717) {
        float2 cells=uv*float2(a.aspect*27.,69.);
        cells.y+=3.281*hash12(float2(floor(cells.x),7.124));
        float2 center=hash22(floor(cells));
        float age=fract(a.t*(1.427+.773*center.x)+center.y*16.28);
        float radius=length(fract(cells)-.278-.444*center);
        float blur=sqrt(.018*.018+.16*meadowSquare(62.*a.px));
        float splash=silk(radius-.266*age,blur)*(.018/blur)*smoothstep(0.,.104,age)*(1.-age)*center.x;
        col+=a.veil*.254*splash*a.rain*(1.-smoothstep(.622,.717,uv.y));
    }
    return col;
}

// A loose formation crosses the break between ridges, fading back
// into the valley as the mist thickens. Each bird has two tapered strokes.
static inline float3 passage(float3 col,float2 uv,Air a) {
    if(a.night>.986 || uv.y<.171 || uv.y>.313) return col;
    float phase=fract(.012*a.t+.194);
    float2 center=float2(1.17-1.38*phase,.246-.017*sin(12.36*phase));
    float2 p=(uv-center)*float2(a.aspect,1.);
    float size=min(.019*a.aspect,.011);
    if(abs(p.x-.021)>.113 || abs(p.y)>.043) return col;
    float group=.0;
    for(int i=0;i<5;i++) {
        float k=float(i);
        float x=k*(.017+.0017*sin(k*4.917));
        float y=(i==0 ? .0 : (i==1 || i==3 ? 1. : -.661)*x*.447);
        float beat=sin(3.191*a.t+4.11*k)+.371*sin(1.83*a.t+k*19.7);
        float scalar=size*(.97-.083*k);
        float2 q=(p-float2(x,y+.0017*beat))/scalar;
        float d=abs(q.x);
        float wing=q.y+(.214+.23*beat)*d+.107*sin(4.03*d)+.06*q.x;
        float ink=max(abs(wing)-(.073-.069*d),d-1.);
        group=max(group,stroke(ink,1.4*a.px/scalar)*(.81-.064*k));
    }
    float haze=(1.-.928*a.mist)*(1.-smoothstep(.006,.789,a.wet))*(1.-a.night);
    return mix(col,blueInk,group*haze*(1.-smoothstep(.931,.989,phase)));
}

static inline float3 render(float2 uv,Air a,float4 touch,float amber,float2 pixel) {
    if (amber>.5 && uv.y<=.082) return 0.;
    float3 col;
    if (uv.y<waterline) {
        col=landscape(a.veil,uv,a,.0);
        col=passage(col,uv,a);
        if(touch.y<.478 && touch.w>.001) {
            float2 q=(uv-touch.xy)*float2(a.aspect,1.);
            float edge=length(q);
            float diffuse=silk(edge,.058+.044*touch.z);
            float struck=silk(edge-.082*sqrt(max(.0,touch.z)),.0029);
            col+=a.light*touch.w*(.136*diffuse+.047*struck);
        }
    } else {
        // Skip the reflected landscape once the shore fully covers it.
        Bank ground=(uv.y>.549 && uv.y<.84) ? bank(uv,a) : Bank{0.,0.,.721};
        col=uv.y<ground.shore+.015 ? lake(uv,a,touch) : blueInk;
        if(uv.y<.632) col=skiff(col,uv,a);
        if(uv.y>.549) {
            col=lilies(col,uv,a,touch);
            col=grass(col,uv,a,ground);
        }
    }
    col=shower(col,uv,a);
    float2 lens=(uv-.5)*float2(.833,.991);
    col*=1.-.154*dot(lens,lens);
    // Ink pools under the controls. The horizon keeps the highest contrast.
    float shade=smoothstep(.588,.756,uv.y);
    float3 bottom=mix(float3(.027,.087,.103),float3(.011,.039,.062),a.night);
    col=mix(col,bottom,.336*shade+.653*smoothstep(.726,.916,uv.y));
    col*=1.-.273*smoothstep(.763,.99,uv.y);
    col*=.762+.238*smoothstep(.031,.183,uv.y);
    col=col/(1.+.86*max(0.,col-.964));
    if(amber>.001) {
        float tone=dot(col,float3(.274,.615,.111));
        float3 copper=float3(.927,.508,.218)*tone;
        col=mix(col,copper,amber);
    }
    col+=triangularIGN(pixel);
    if(amber>.5) col*=smoothstep(.082,.246,uv.y);
    return saturate(col);
}
} // namespace estuary

fragment float4 meadowConcertFragment(MeadowVertexOut in [[stage_in]],
                                      constant MeadowUniforms &u [[buffer(0)]],
                                      constant float4 &touch [[buffer(1)]]) {
    estuary::Air sky=estuary::air(u.resolution,u.time,u.ebbProgress,u.isNight,
                                 u.audioEnergy,u.weatherA,u.weatherB.xy);
    return float4(estuary::render(in.uv,sky,touch,u.isOledAmber,in.position.xy),1.);
}
