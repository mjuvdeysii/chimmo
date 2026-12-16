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
    float3 high=mix(float3(.061,.211,.276),float3(.122,.155,.232),a.late);
    float3 middle=mix(float3(.403,.637,.685),float3(.692,.514,.468),a.late);
    float3 low=mix(float3(.987,.842,.672),float3(1.078,.636,.321),a.late);
    high=mix(high,float3(.011,.036,.079),n);
    middle=mix(middle,float3(.069,.153,.245),n);
    low=mix(low,float3(.273,.418,.498),n);
    float h=y-.027*x+.008*sin(14.*x);
    float3 col=mix(high,middle,smoothstep(.026,.274,h));
    col=mix(col,low,smoothstep(.144,.377,h));
    float3 overcast=mix(float3(.114,.188,.232),float3(.621,.716,.723),smoothstep(.064,.433,y));
    col=mix(col,overcast*(1.-.631*n),a.wet*.749);
    float transmission=1.-.633*a.wet-.206*a.mist;
    float halo=exp2(-r*9.47)*transmission*smoothstep(.011,.227,y);
    col=mix(col,a.light,halo*(.452-.088*n));
    col+=a.light*halo*(.169+.023*n);
    float corona=silk(r-radius,.035);
    col+=float3(1.,.936,.767)*corona*(.042+.017*n)*transmission;

    float travelled=a.t*(.0023+.0047*a.wind);
    float2 q=float2(x-travelled,y+.058*x-.036*cos(x*2.73+.329));
    float a0=wash(q*float2(3.99,16.97));
    float a1=wash(q*float2(9.13,51.6)+float2(3.14,a0*1.94));
    float a2=wash(q*float2(18.,136.)+float2(0.,1.64*a1+4.13*a0));
    float stream=.489*a0+.327*a1+.184*a2;
    float cover=smoothstep(.347,.794,stream);
    float glint=silk(stream-.599,.059)*smoothstep(.321,.891,a2);
    float clouds=smoothstep(.012,.231,y)*(1.-smoothstep(.313,.439,y));
    float detail=1.-smoothstep(.25,.84,a.px*322.6);
    float wisp=mix(.5,wash(q*float2(31.3,322.6)+1.445*a2+.8*a1),detail);
    glint+=.481*silk(stream+.053*wisp-.65,.037)*wisp;
    float3 cirrus=mix(float3(.987,.864,.761),a.light,.389+.367*halo);
    cirrus*=1.-.619*n;
    float thickness=(.218+.254*a.wet+.117*a.mist)*clouds;
    col=mix(col,cirrus,thickness*cover);
    col+=cirrus*glint*.124*clouds;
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
        float3 paper=mix(float3(1.,.997,.958),float3(.956,.976,.947),n);
        float3 sun=mix(paper,a.light,.146*smoothstep(-radius,radius,d.y));
        float maria=.028*wash(d*118.)+.019*wash(d*241.);
        sun-=maria*n;
        float filter=1.-a.wet*.41-a.mist*.113-cover*.16;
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
    float chop=mix(.32+.36*wave,wash(p*float2(1.167,1.247)+float2(.011*t,-1.13*forward)+wave*.732),broad);
    float fine=mix(.42+.16*wave,wash(p*float2(1.77,2.67)+float2(.171*t,1.42*forward)+chop*.719),lace);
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

// Foreshortened silvergrass. Each blade bends from a fixed root into
// the wind. The upper rachis carries staggered, backlit sprays of seed.
static inline float3 grass(float3 col,float2 uv,Air a) {
    float y=uv.y;
    if(y<.549) return col;
    float x=(uv.x-.5)*a.aspect;
    float border=smoothstep(.159,.51,abs(uv.x-.503));
    float3 green=mix(float3(.034,.112,.113),float3(.021,.062,.088),a.night);
    float3 reflected=mix(float3(.407,.477,.324),float3(.109,.261,.247),a.night);
    float fog=wash(float2(x*4.9,y*28.3));
    float shore=.721-.046*border+.014*fog-.027*clamp(x,-.43,.43);
    float mud=smoothstep(shore-.079,shore+.015,y);
    col=mix(col,green*(.67+.299*fog),mud);
    if(y>.858 || abs(uv.x-.5)<.054) return col;
    float breeze=.46+.31*a.wind+.19*sin(.754*a.t+x*7.);
    float dazzle=silk((uv.x-a.sun.x)*a.aspect,.246);
    float3 light=mix(float3(.898,.708,.424),a.light,.417);
    for (int i=0;i<3;i++) {
        float k=float(i);
        float base=shore+.021*k;
        float along=base-y;
        float freq=146.-36.*k;
        float height=(.046+.088*border)*(.531+.194*k);
        if(along<-.087 || along>height+.039) continue;
        float bend=breeze*(.374+.325*sin(12.*x+a.t*.611+3.551*k));
        float axis=x-along*(bend+along*1.47);
        float cell=axis*freq+16.739*k;
        float2 seed=hash22(float2(floor(cell),14.71*k));
        float z=along/(height*(.374+.637*seed.x));
        if(z>1.23) continue;
        float j=fract(cell)-.32-.26*seed.y;
        j+=.092*z*sin(3.77*z+seed.y*41.84);
        float d=abs(j);
        float edge=a.px*freq*1.756;
        float blade=stroke(d-(.061+.101*seed.y)*(1.-smoothstep(.0,.886,z)),edge);
        float stem=stroke(d-.059,edge)*smoothstep(.141,.461,z)*(1.-smoothstep(.843,1.114,z));
        float cover=max(blade,stem)*(1.-smoothstep(.182,1.86,-z));
        cover*=smoothstep(-.087,-.046,along);
        float density=smoothstep(.109,.359,abs(uv.x-.5)+.116*(seed.x-.5));
        float3 tone=mix(green*.382,reflected,saturate(seed.x*.43+.21*z-.11*k));
        float rim=silk(j-.066,.018+.317*edge);
        tone+=light*.193*rim*seed.x*saturate(z+.131);
        col=mix(col,tone,cover*.901*density);
        if(seed.y>.493 && z>.536) {
            float fine=1.-smoothstep(.093,.265,edge);
            float fiber=.736+fine*(.532*abs(sin(z*23.-d*5.26))-.338);
            float rachis=(.079+.148*seed.y)*silk(z-.864,.149)*fiber;
            float plume=stroke(d-rachis,edge)*smoothstep(.562,.721,z)*(1.-smoothstep(.891,1.021,z));
            float tint=seed.y*(.492+.369*dazzle)*(.702+.298*fiber);
            col=mix(col,mix(reflected,light,tint),plume*.843*density);
        }
    }
    return col;
}

// Rain and the corresponding capillary rings are evaluated only when
// that weather is present. Pulse amplitude follows the local sound bed.
static inline float3 shower(float3 col,float2 uv,Air a) {
    if(a.rain<.001 || uv.y>.766) return col;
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
    if(uv.y>waterline) {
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
        col=landscape(sky(uv,a),uv,a,.0);
        col=passage(col,uv,a);
        if(touch.y<.478 && touch.w>.001) {
            float2 q=(uv-touch.xy)*float2(a.aspect,1.);
            float edge=length(q);
            float diffuse=silk(edge,.058+.044*touch.z);
            float struck=silk(edge-.082*sqrt(max(.0,touch.z)),.0029);
            col+=a.light*touch.w*(.136*diffuse+.047*struck);
        }
    } else if(uv.y<.763) {
        col=lake(uv,a,touch);
        if(uv.y<.632) col=skiff(col,uv,a);
    } else col=blueInk;
    col=grass(col,uv,a);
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
