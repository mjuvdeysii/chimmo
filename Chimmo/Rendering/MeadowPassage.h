// Six planes of ink falling away from the lake. Each slope has a
// separate horizon, direction and atmospheric distance. Horizontal
// strata of vapour break the contours where the valleys meet.
static inline float summit(float x,float center,float left,float right) {
    float k=(x-center)*(x<center ? left : right);
    return exp2(-abs(k)*(.674+.678*abs(k)));
}
static inline float shoulder(float x,float seed,float footprint) {
    float rise=drift(x*12.271+seed);
    float gully=drift(x*29.71+seed*7.614+rise*.513);
    float ledge=drift(x*73.37+seed*4.76+gully*.674);
    float shelf=footprint==0. ? .5 : drift(x*166.37+seed*16.83+ledge*.569);
    return (rise-.5)+.494*(gully-.5)+.169*(ledge-.5)+.065*footprint*(shelf-.5);
}

// Individual crowns fuse into low domes in the distance. The drop in
// contrast is applied to the whole stand, not a row of equal-height teeth.
static inline float firs(float x,float h,float density,float seed,float px) {
    float width=px*density;
    if(width>=.53) return .22*h;
    float q=x*density+seed;
    float2 pin=hash22(float2(floor(q),seed));
    float center=.366+.268*pin.x;
    float f=abs(fract(q)-center)/(fract(q)<center ? center : 1.-center);
    float visibility=1.-smoothstep(.097,.53,width);
    float spine=1.-smoothstep(.041,1.,f);
    float spike=.091+spine*(.09+.296*pin.y);
    return mix(.22*h,h*spike,visibility);
}

// A foreground foot can stop the traversal. Compute the profile of
// each plane only when the ray reaches it. The layer is uniform across
// the lanes still in the loop, with no per-pixel array of six heights.
static inline float ridgeLine(int layer,float x,float farSide) {
    switch(layer) {
        case 5: return .523-.071*summit(x,-.48,2.1,2.967)
                       -.021*summit(x,-.288,8.38,9.158)-.047*summit(x,.687,4.37,2.52)
                       -.037*farSide;
        case 4: return .499-.077*summit(x,.43,2.87,1.34)
                       -.021*summit(x,.171,8.37,4.33)-.039*summit(x,-.361,2.32,3.145)
                       -.041*farSide;
        case 3: return .471-.103*summit(x,-.477,2.41,2.91)
                       -.037*summit(x,-.177,8.22,5.73)-.048*summit(x,.237,7.93,5.117)
                       -.092*summit(x,.689,3.77,2.776)-.083*farSide;
        case 2: return .449-.096*summit(x,.448,3.31,3.117)
                       -.048*summit(x,.226,4.87,12.17)-.023*summit(x,-.327,4.4,4.47)
                       -.135*summit(x,-.78,2.71,2.46)-.087*farSide;
        case 1: return .413-.081*summit(x,-.47,3.43,3.93)
                       -.062*summit(x,-.25,6.8,8.17)-.074*summit(x,.349,6.67,2.83)
                       -.031*summit(x,.151,14.3,17.)-.086*farSide;
        default: return .404-.108*summit(x,-.336,3.91,3.73)
                       -.018*summit(x,-.186,21.31,10.62)-.048*summit(x,.089,10.4,6.1)
                       -.084*summit(x,.289,6.53,3.07)-.061*farSide;
    }
}

static inline float4 range(float2 uv,float x,Air a,float farHaze,float nearHaze,
                           float gap,float reflection) {
    float y=uv.y;
    float n=a.night;
    float px=a.px*(1.+reflection*.51);
    float reach=y+1.19*px;
    if(reach<.266 && x>=-.60) return float4(0.,0.,0.,1.);
    float canopy=px*(a.width/a.aspect);
    float scale=saturate(.993/a.width);
    float detail=1.-smoothstep(.217,.869,canopy*166.37);
    float3 deep=mix(float3(.029,.151,.181),float3(.1,.126,.169),a.late);
    deep=mix(deep,float3(.018,.064,.101),n);
    float3 blue=mix(float3(.164,.448,.53),float3(.409,.304,.351),a.late);
    blue=mix(blue,float3(.093,.216,.296),n);
    float3 mist=mix(a.veil,float3(.671,.797,.778)*(1.-n*.51),.213+.239*a.mist);
    float angle=(uv.x-a.sun.x)*a.aspect/(.172+y-a.sun.y);
    float beam=.474+.279*sin(14.4*angle+.055*a.t)+.199*sin(37.1*angle-.043*a.t);
    float shaft=gap*beam*beam*(1.-.581*a.wet);
    float farSide=smoothstep(.291,.847,abs(x));
    float apron=min(.837,a.width*.577);
    // Bedded stone, with the nearest faces catchlit along the crest.
    // A second, finer fold travels at a different angle so a gully
    // cannot cross the whole painted valley as one line.
    float flank=(uv.x-a.sun.x)*a.aspect;
    float slope=flank*rsqrt(.023+flank*flank);
    float g=x-(y-.361)*slope*.484;
    float spine=wash(float2(g*24.71-y*7.34,y*27.13));
    float ledge=wash(float2(g*69.43+y*32.06,y*23.81)+spine*2.023);
    float relief=spine*.571+ledge*.429;
    float face=smoothstep(.29,.73,relief);
    float streak=silk(ledge-.519,.087)*face;
    float humid=.41*a.mist+.22*a.wet;
    // Accumulate from the near ridge. An opaque foot hides every
    // subsequent layer, particularly along the bank and in its reflection.
    float3 pigment=0.;
    float uncovered=1.;
    // Conservative ridge minima include .865 of the relief scale, the
    // tallest fir and the soft edge. The western spur of ridge 2 reaches
    // beyond the viewport in reflections, so test the reflected x here.
    // Keep the layer argument constant so the compiler folds each
    // ridgeLine switch and its projection coefficients into one case.
    #pragma unroll
    for(int i=5;i>=0;i--) {
        if((i==5 && reach<.422) || (i==4 && reach<.384) ||
           (i==3 && reach<.289) || (i==2 && abs(x)<=.535 && reach<.294) ||
           (i==1 && reach<.274) || (i==0 && reach<.266)) continue;
        float layer=float(i);
        float depth=layer*.2;
        float part=ridgeLine(i,x,farSide);
        float width=px*1.65+.00087*(1.-depth);
        // |shoulder| <= .864 and the tallest pine is .0086 * .477.
        float reliefScale=.031-.017*depth;
        float extent=.865*reliefScale+.00411*depth*depth+.719*width;
        if(y<part-min(.052,extent)) continue;
        float u=x*(1.01+.138*depth);
        float profile=shoulder(u,7.134*layer+7.94,detail);
        float ridge=part+reliefScale*profile;
        float h=y-ridge;
        if(h<-.037) continue;
        float outline=h;
        if (i>1 && h<width && h>-.009-width) {
            float trees=firs(u,.006*depth*depth,228.-116.*depth,21.03+layer,canopy);
            if(i>3) trees=max(trees,firs(u,.0086*depth*depth,119.7,11.3+layer,canopy));
            outline+=trees;
        }
        float mask=stroke(-outline,width);
        if(mask<=.001) continue;
        float phase=farHaze*(1.-depth)+nearHaze*depth;
        float cloud=smoothstep(.137,.891,phase);
        float low=1.-exp2(-max(0.,h)*(8.+depth*12.));
        float plume=silk((ridge+.033-.021*phase)-y,.027+.008*cloud)*cloud;
        float feet=(low*.817+plume*.351)*(.793-.421*depth);
        float fog=feet*(.94+.636*humid)+humid*.711;
        float fade=.538*(1.-depth)*(1.-depth)+.076;
        float facet=face*.493+streak*.293+.44*smoothstep(-.39,.15,profile);
        float3 rock=mix(blue,deep,saturate(.063+depth*1.08));
        float summitLight=(.39+.61*gap)*silk(h,.056)*(1.-.711*depth);
        float ridgeLight=silk(h,.0036+.002*depth)*(.236+.76*face);
        rock*=.992+.231*(relief-.55);
        rock+=a.light*(.103*facet*summitLight+.167*ridgeLight*gap)*(1.-.53*n);
        float distance=saturate(fade+fog*(1.-fade)+.061*shaft);
        rock=mix(rock,mist,distance);
        rock+=a.light*(.054+.067*apron)*shaft*(1.-.79*depth)*(1.-n*.72);
        rock+=blue*(.067+.076*scale)*depth*(relief-.48);
        pigment+=rock*(uncovered*mask);
        uncovered*=1.-mask;
        if(uncovered<.0005) break;
    }
    return float4(pigment,uncovered);
}

// The closest peninsula carries isolated stone pines above the low wood.
static inline float trunkAxis(float f,float lean,float seed) {
    return lean*f*f+.037*sin(9.71*f+seed)+.023*sin(5.18*f+.6*seed);
}
static inline float3 pine(float3 col,float2 p,float size,float lean,float seed,
                          float3 bark,float3 edge,float px) {
    p/=size;
    if(p.y<-.12 || p.y>1.21 || abs(p.x)>.81) return col;
    float aa=min(px/size,.124);
    float height=saturate(p.y);
    float center=trunkAxis(height,lean,seed);
    float trunk=abs(p.x-center)-.027*(1.-height*.768);
    float ink=stroke(max(trunk,max(-p.y,p.y-.989)),aa)*smoothstep(-.023,.206,p.y);
    float3 shade=bark+edge*.37*smoothstep(.0,.016,p.x-center);
    col=mix(col,shade,ink);
    for(int k=0;k<6;k++) {
        float i=float(k);
        float2 scatter=hash22(float2(seed,2.34+i));
        float at=.182+i*.125+.037*scatter.x;
        float dir=(k&1)==1 ? -1. : 1.;
        float width=(.334+.198*scatter.x)*(1.-.689*at);
        float2 q=p-float2(trunkAxis(at,lean,seed),at);
        q.x*=dir;
        if(q.x<-.163 || q.x>width+.352 || q.y<-.121 || q.y>.398) continue;
        float f=saturate(q.x/width);
        float drop=.076*sin(2.61*f+.3)*f;
        float lift=.043+.161*scatter.y;
        float limb=q.y-lift*f+drop;
        float fork=min(abs(limb),abs(limb-.147*(f-.466))+.021*(1.-smoothstep(.41,.47,f)));
        float bough=stroke(max(fork-.014+.009*f,max(-q.x,q.x-width)),aa);
        col=mix(col,bark,bough);
        float2 tuft=q-float2(width*.749,lift-.018);
        float radius=.166+.378*width-.079*at;
        float h=.096+.033*scatter.x;
        float u=tuft.x/radius;
        float v=(tuft.y+tuft.x*(.119-.22*scatter.y))/h;
        float spread=u*u;
        float taper=1.-smoothstep(.739,1.066,spread);
        if(taper>.0 && abs(v)<1.96) {
            float ripples=drift(3.11*u+seed+.746*i);
            float reduction=1.-smoothstep(.013,.055,aa);
            float fringe=(ripples-.49)*(.207+.256*reduction);
            fringe+=.119*reduction*(drift(9.81*u+seed)-.5);
            float plume=v-.144+spread*.806-fringe;
            float base=-v-.501+.267*spread+.184*ripples;
            float d=max(plume-.765,base);
            float crown=stroke(d,aa*1.38/h)*taper;
            float sheen=.131+.47*ripples+.497*smoothstep(-.731,.072,d)*step(base,plume);
            float3 pigment=bark+edge*sheen*(.42+.66*at);
            col=mix(col,pigment,crown);
        }
    }
    // The crown continues the trunk rather than capping it with a disk.
    float2 tip=(p-float2(trunkAxis(.96,lean,seed),.965))*float2(4.36,10.71);
    float d=length(tip)-.856+.213*(drift(12.3*p.x+seed)-.5);
    return mix(col,bark+.656*edge,stroke(d,aa*11.1));
}

// A timber listening pavilion on the spit. Heights are measured from
// the tide line. The lake looks through precisely these same openings.
static inline float3 landing(float3 col,float2 uv,Air a,float px) {
    if(uv.y<.389) return col;
    float size=min(.078*a.aspect,.045);
    float2 p=float2((uv.x-.5+.228/a.width)*a.aspect,waterline-uv.y)/size;
    if(p.x<-.96 || p.x>1.91 || p.y>1.96) return col;
    float e=min(.128,px/size);
    float x=abs(p.x), y=p.y;
    float3 wood=mix(float3(.062,.117,.124),blueInk,.29)*(1.-.44*a.night);
    float3 reed=mix(a.light,float3(.938,.621,.31),.42);
    // The jetty comes down from the rock in two short flights.
    float stepDown=saturate((p.x-.477)*1.61);
    float deck=.597-.373*stepDown-.127*smoothstep(.44,.86,-p.x);
    float along=max(-p.x-.862,p.x-1.773);
    float plank=max(abs(y-deck)-.037,along);
    float rail=max(abs(y-deck-.116)-.012,along);
    float post=abs(fract(p.x*3.61)-.49)/3.61;
    float piles=max(max(post-.021,y-deck-.151),along);
    float bank=smoothstep(-.885,-.529,p.x);
    float3 c=mix(col,wood,bank*stroke(min(plank,min(rail,piles)),e));
    c+=reed*.429*bank*stroke(max(abs(y-deck-.033)-.009,along),e);
    if(x<.792 && y>.54) {
        float lamp=.484+.448*a.night+.33*a.energy+.16*a.late;
        // The centre lantern swings in the wind, leaving a warm stain
        // in the paper screens. Posts and lintel occlude that light.
        float swing=(1.154-y)*(.056+.171*a.wind)*sin(a.t*1.42);
        float2 q=p-float2(.032+swing,.947);
        float glow=silk(length(q*float2(.84,1.)),.312);
        float3 flame=float3(1.16,.539,.166);
        float screen=max(x-.387,abs(y-.861)-.274);
        c=mix(c,wood*.716+.16*reed+.694*flame*glow*lamp,stroke(screen,e)*.863);
        c=mix(c,wood,.78*stroke(max(abs(q.x)-.011,abs(q.y-.107)-.127),e));
        float shade=length(q*float2(1.,.69))-.066;
        c=mix(c,mix(reed,float3(1.,.941,.724),.77*lamp),stroke(shade,e));
        float beam=max(abs(y-1.117)-.038,x-.489);
        float frame=max(min(abs(x-.412)-.029,abs(x-.243)-.015),abs(y-.86)-.265);
        float upper=max(abs(y-1.027)-.012,x-.444);
        c=mix(c,wood,stroke(min(upper,min(frame,beam)),e));
        c+=flame*glow*(.221*lamp);
        // The ridge ends lift. A reflected edge and a second underside
        // create a thin, continuous eave even on the smaller canvas.
        float roofY=1.538-.438*smoothstep(-.128,.593,x)+.241*x*x;
        float sill=1.125+.157*x*x;
        float roof=max(max(y-roofY,sill-y),x-.68);
        float edge=max(abs(y-sill)-.031,x-.726);
        float cap=max(abs(y-roofY)-.024,x-.687);
        float finial=max(x-.016,abs(y-1.558)-.14);
        float3 shingle=wood+float3(.024,.067,.079)*saturate(p.x+.542);
        float beamLight=silk((x-.25)+.831*(y-1.23),.028+e);
        shingle+=reed*(.154*beamLight+.116*silk(y-sill-.048,.031+e));
        c=mix(c,shingle,stroke(min(roof,finial),e));
        c+=reed*.65*stroke(length(float2(x,y-1.682))-.025,e);
        c=mix(c,wood,.793*stroke(max(abs(y-.728)-.013,x-.389),e));
        c=mix(c,wood,stroke(min(edge,cap),e));
        c+=reed*(.37+.31*p.x)*stroke(max(abs(y-roofY-.018)-.012,x-.688),e);
        c+=reed*.384*stroke(max(abs(y-sill+.021)-.011,x-.718),e);
        c+=flame*lamp*.213*silk(length(q),.154);
    }
    return mix(c,col,.136+.3*a.mist+.128*a.wet);
}

static inline float3 peninsula(float3 col,float2 uv,float x,Air a,float gap,float reflection) {
    if(uv.y<.349 || abs(x)<.114) return col;
    float px=a.px*(1.+reflection*.83);
    float shore=waterline-uv.y;
    float side=step(.0,x);
    float d=abs(x);
    float dark=smoothstep(.114,.301,d);
    float relief=.31+.63*drift(7.981*d+7.143*side);
    float h=.036*dark*relief*(1.-.344*side);
    h+=.048*smoothstep(.439,.913,d);
    float3 bark=mix(float3(.018,.097,.108),float3(.021,.051,.081),a.night);
    float3 pineInk=mix(bark,a.veil,.031+.237*a.mist+.077*gap);
    float3 barkInk=mix(bark,pineInk,.28+.38*a.mist);
    if (d>.155 && shore<h+.039) {
        float seed=34.38+32.13*side;
        float canopy=px*(a.width/a.aspect);
        float dome=drift(63.71*d+3.*side);
        float tree=firs(d,.0067*dark,127.,seed,canopy);
        tree=max(tree,firs(d,.007*dark,171.,seed+11.,canopy));
        float bank=h+tree+.0046*dome;
        float mask=stroke(shore-bank,px*1.62)*smoothstep(.155,.22,d);
        float glaze=.04+.423*dome+.433*relief;
        float3 land=mix(pineInk,bark,smoothstep(.001,.019,h-shore));
        land+=.023*glaze*a.light*silk(shore-h,.012);
        col=mix(col,land,mask);
    }
    float2 p=float2(x*a.aspect/a.width,shore);
    float size=min(.119*a.aspect,.073);
    float left=-.331*a.aspect/a.width;
    float right=.369*a.aspect/a.width;
    float3 edge=mix(a.light,a.veil,.528)*(.121-.049*a.night);
    col=pine(col,p-float2(left,.018),size,.167,15.11,barkInk,edge,px);
    col=pine(col,p-float2(left-.386*size,.009),size*.61,-.177,4.575,barkInk,edge*.76,px);
    col=pine(col,p-float2(right,.008),size*.746,-.208,7.63,pineInk,edge*.81,px);
    return col;
}

static inline float3 landscape(float3 background,float2 uv,Air a,float reflection) {
    float x=(uv.x-.5)*a.width;
    float y=uv.y;
    bool hills=y>=.221 && (a.width>=1.07 || y>=.253);
    float advect=0.,farHaze=0.,nearHaze=0.,gap=0.;
    float4 stone=float4(0.,0.,0.,1.);
    if(hills) {
        float2 p=float2(x-a.t*(.004+.003*a.wind),y+.0037*cos(x*9.4));
        advect=wash(p*float2(3.011,22.71));
        farHaze=wash(p*float2(6.617,57.)+advect*.887);
        nearHaze=wash(p*float2(16.23,113.)+float2(advect*.677,advect*1.51+farHaze));
        gap=exp2(-abs((uv.x-a.sun.x)*a.aspect)*6.3);
        stone=range(uv,x,a,farHaze,nearHaze,gap,reflection);
    }
    // Defer all four layers of clouds until the ray clears the stone.
    // Keep even fractional transmission at a silhouette. The water ray
    // has its own background and never needs the high-altitude sky.
    if(reflection==0. && y<.401 && stone.a>0.) background=sky(uv,a);
    if(!hills) return background;
    float3 col=stone.rgb+stone.a*background;
    float vapor=silk(y-.423+.019*(advect-.5),.047)*(.119+.831*a.mist+.193*a.wet);
    col=mix(col,a.veil,saturate(vapor*(.371+.439*farHaze+.193*nearHaze)));
    float cloud=silk(y-.414+.031*x-.019*(advect-.5),.025)*smoothstep(.273,.841,.641*farHaze+.359*nearHaze);
    float3 fog=mix(a.veil,float3(.781,.863,.837)*(1.-.541*a.night),.47);
    float belt=silk(y-.454-.012*advect+.003*nearHaze,.009);
    col=mix(col,fog,cloud*.298+belt*.114*farHaze);
    col=peninsula(col,uv,x,a,gap,reflection);
    col=landing(col,uv,a,a.px*(1.+reflection*.63));
    float line=silk(y-waterline,.008+.028*a.mist);
    col=mix(col,a.veil,line*(.094+.257*a.mist)*(.25+gap));
    return col;
}
