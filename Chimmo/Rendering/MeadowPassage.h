// Six planes of ink falling away from the lake. Each slope has a
// separate horizon, direction and atmospheric distance. Horizontal
// strata of vapour break the contours where the valleys meet.
static inline float summit(float x,float center,float left,float right) {
    float k=(x-center)*(x<center ? left : right);
    return exp2(-abs(k)*(.674+.678*abs(k)));
}
static inline float shoulder(float x,float seed,float footprint) {
    float n=drift(x*14.671+seed);
    n+=.476*drift(x*33.71+seed*7.614);
    n+=.213*drift(x*81.37+seed*4.76);
    n+=.109*drift(x*171.37+seed*16.83);
    n+=.046*drift(x*417.73+seed*3.96)*footprint;
    return n-.922;
}

// The outline of each stand is stitched from two rows of trees. Needles
// disappear into the wash at the point the canopy becomes subpixel.
static inline float firs(float x,float h,float density,float seed,float px) {
    float width=px*density;
    if(width>=.637) return .181*h;
    float q=x*density+seed;
    float2 pin=hash22(float2(floor(q),seed));
    float f=fract(q)-.323-.35*pin.x;
    float height=h*(.241+.507*pin.y);
    // The mean canopy gradually takes over as the projected tree spacing
    // drops below three pixels. A branch tuft must span two samples.
    float visibility=1.-smoothstep(.186,.637,width);
    float spine=1.-smoothstep(.041,.422,abs(f));
    float boughs=.783+.154*cos(17.*abs(f)+12.*pin.y)*(1.-smoothstep(.076,.223,width));
    return mix(.181*h,height*spine*boughs,visibility);
}

static inline float3 range(float3 col,float2 uv,float x,Air a,float farHaze,float nearHaze,
                           float gap,float reflection) {
    float y=uv.y;
    float n=a.night;
    float px=a.px*(1.+reflection*.51);
    float canopy=px*(a.width/a.aspect);
    float scale=saturate(.993/a.width);
    float detail=1.-smoothstep(.26,.941,canopy*417.73);
    float3 deep=mix(float3(.029,.134,.153),float3(.094,.124,.151),a.late);
    deep=mix(deep,float3(.018,.064,.101),n);
    float3 blue=mix(float3(.209,.493,.537),float3(.509,.381,.349),a.late);
    blue=mix(blue,float3(.093,.216,.296),n);
    float3 mist=mix(a.veil,float3(.671,.797,.778)*(1.-n*.51),.269+.239*a.mist);
    float angle=(uv.x-a.sun.x)*a.aspect/(.282+y-a.sun.y);
    float beam=.5+.31*sin(13.4*angle+.084*a.t)+.19*sin(31.1*angle-.113*a.t);
    float shaft=gap*beam*beam*(1.-.543*a.wet);
    float farSide=smoothstep(.291,.847,abs(x));
    float apron=min(.837,a.width*.577);
    float f0=.404-.108*summit(x,-.336,3.91,3.73)
                 -.018*summit(x,-.186,21.31,10.62)-.048*summit(x,.089,10.4,6.1)
                 -.084*summit(x,.289,6.53,3.07)-.061*farSide;
    float f1=.413-.081*summit(x,-.47,3.43,3.93)
                 -.062*summit(x,-.25,6.8,8.17)-.074*summit(x,.349,6.67,2.83)
                 -.031*summit(x,.151,14.3,17.)-.086*farSide;
    float f2=.449-.096*summit(x,.448,3.31,3.117)
                 -.048*summit(x,.226,4.87,12.17)-.023*summit(x,-.327,4.4,4.47)
                 -.135*summit(x,-.78,2.71,2.46)-.087*farSide;
    float f3=.471-.103*summit(x,-.477,2.41,2.91)
                 -.037*summit(x,-.177,8.22,5.73)-.048*summit(x,.237,7.93,5.117)
                 -.092*summit(x,.689,3.77,2.776)-.083*farSide;
    float f4=.499-.077*summit(x,.43,2.87,1.34)
                 -.021*summit(x,.171,8.37,4.33)-.039*summit(x,-.361,2.32,3.145)
                 -.041*farSide;
    float f5=.523-.071*summit(x,-.48,2.1,2.967)
                 -.021*summit(x,-.288,8.38,9.158)-.047*summit(x,.687,4.37,2.52)
                 -.037*farSide;
    float line[6]={f0,f1,f2,f3,f4,f5};
    float grain=wash(float2(x*22.6+y*7.33,y*51.1));
    float fracture=wash(float2(x*49.73+y*18.34,y*17.31)+grain*1.69);
    float relief=grain*.546+fracture*.454;
    float humid=.41*a.mist+.22*a.wet;
    // Accumulate from the near ridge. An opaque foot hides every
    // subsequent layer, particularly along the bank and in its reflection.
    float3 pigment=0.;
    float uncovered=1.;
    for(int i=5;i>=0;i--) {
        float layer=float(i);
        float depth=layer*.2;
        float part=line[i];
        if(y<part-.052) continue;
        float u=x*(1.01+.138*depth);
        float profile=shoulder(u,7.134*layer+7.94,detail);
        float ridge=part+(.031-.017*depth)*profile;
        float h=y-ridge;
        if (h<-.037) continue;
        float width=px*1.56+.0011*(1.-depth);
        float outline=h;
        if (i>1 && h<width && h>-.009-width) {
            float trees=firs(u,.007*depth*depth,374.-167.*depth,21.03+layer,canopy);
            if(i>3) trees=max(trees,firs(u,.011*depth*depth,184.7,11.3+layer,canopy));
            outline+=trees;
        }
        float mask=stroke(-outline,width);
        if(mask<=.001) continue;
        float phase=farHaze*(1.-depth)+nearHaze*depth;
        float cloud=smoothstep(.096,.876,phase);
        float low=1.-exp2(-max(0.,h)*(10.+depth*12.));
        float plume=silk((ridge+.033-.021*phase)-y,.027+.008*cloud)*cloud;
        float feet=(low*.817+plume*.351)*(.793-.421*depth);
        float fog=feet*(.972+.636*humid)+humid*.711;
        float fade=.589*(1.-depth)*(1.-depth)+.066;
        float field=saturate(.518+.326*(relief-.5)+.109*profile);
        float3 rock=mix(blue,deep,saturate(.042+depth*(1.123+.142*field)));
        rock+=a.light*(.096+.064*depth)*smoothstep(.286,.846,relief)*silk(h,.038)*(1.-depth)*gap;
        float distance=saturate(fade+fog*(1.-fade)+.061*shaft);
        rock=mix(rock,mist,distance);
        rock+=a.light*(.07+.084*apron)*shaft*(1.-.86*depth)*(1.-n*.67);
        rock+=blue*(.067+.076*scale)*depth*(relief-.48);
        pigment+=rock*(uncovered*mask);
        uncovered*=1.-mask;
        if(uncovered<.0005) break;
    }
    return pigment+uncovered*col;
}

// The closest peninsula carries isolated stone pines above the low wood.
static inline float3 pine(float3 col,float2 p,float size,float lean,float seed,float3 bark,float px) {
    p/=size;
    if(p.y<-.12 || p.y>1.19 || abs(p.x)>.73) return col;
    float aa=min(px/size,.121);
    float height=saturate(p.y);
    float center=lean*height*height+.039*sin(10.74*height+seed);
    float trunk=abs(p.x-center)-.027*(1.-height*.71);
    float ink=stroke(max(trunk,max(-p.y,p.y-.984)),aa);
    for(int k=0;k<5;k++) {
        float i=float(k);
        float at=.219+i*.143;
        float dir=(k&1)==1 ? -1. : 1.;
        float2 scatter=hash22(float2(seed,2.34+i));
        float width=(.38+.144*scatter.x)*(1.-.64*at);
        float2 root=float2(lean*at*at+.039*sin(10.74*at+seed),at);
        float2 q=p-root;
        q.x*=dir;
        float f=saturate(q.x/width);
        float limb=abs(q.y-(.044+.136*scatter.y)*f-.021*sin(f*4.4))-.013+.009*f;
        ink=max(ink,stroke(max(limb,max(-q.x,q.x-width)),aa));
        float2 tuft=(q-float2(width*.797,.061+.133*scatter.y))/float2(width,.134-.064*at);
        float knots=length(tuft)-.807;
        if(knots<1.16) {
            float fringes=wash(q*float2(25.,47.)+seed);
            float branch=1.-smoothstep(.393,1.63,aa*31.);
            float foliage=knots+branch*(.387*(fringes-.5)+.092*sin(q.x*43.));
            ink=max(ink,stroke(foliage,aa*9.78));
        }
    }
    float tip=length((p-float2(lean,.948))*float2(.77,1.92))-.109;
    ink=max(ink,stroke(tip+.031*sin(51.*p.x),1.36*aa));
    return mix(col,bark,ink);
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
        float tree=firs(d,.014*dark,159.,seed,canopy);
        tree=max(tree,firs(d,.011*dark,219.,seed+11.,canopy));
        float bank=h+tree+.0031*drift(d*83.3);
        float mask=stroke(shore-bank,px*1.62)*smoothstep(.155,.22,d);
        float3 land=mix(pineInk,bark,smoothstep(.001,.019,h-shore));
        col=mix(col,land,mask);
    }
    float2 p=float2(x*a.aspect/a.width,shore);
    float size=min(.119*a.aspect,.073);
    float left=-.331*a.aspect/a.width;
    float right=.369*a.aspect/a.width;
    col=pine(col,p-float2(left,.018),size,.167,15.11,barkInk,px);
    col=pine(col,p-float2(left-.386*size,.009),size*.61,-.177,4.575,barkInk,px);
    col=pine(col,p-float2(right,.008),size*.746,-.208,7.63,pineInk,px);
    return col;
}

static inline float3 landscape(float3 sky,float2 uv,Air a,float reflection) {
    float x=(uv.x-.5)*a.width;
    float y=uv.y;
    if(y<.221) return sky;
    float2 p=float2(x-a.t*(.004+.003*a.wind),y);
    float advect=wash(p*float2(3.011,22.71));
    float farHaze=wash(p*float2(5.617,53.)+advect*.887);
    float nearHaze=wash(p*float2(11.23,97.)+float2(.0,advect*2.17));
    float gap=exp2(-abs((uv.x-a.sun.x)*a.aspect)*6.3);
    float3 col=range(sky,uv,x,a,farHaze,nearHaze,gap,reflection);
    float vapor=silk(y-.426+.019*(advect-.5),.047)*(.144+.862*a.mist+.193*a.wet);
    col=mix(col,a.veil,saturate(vapor*(.371+.439*farHaze+.193*nearHaze)));
    float cloud=silk(y-.414+.031*x-.019*(advect-.5),.027)*smoothstep(.283,.8,.713*farHaze+.287*nearHaze);
    float3 fog=mix(a.veil,float3(.781,.863,.837)*(1.-.541*a.night),.47);
    col=mix(col,fog,cloud*.331);
    col=peninsula(col,uv,x,a,gap,reflection);
    float line=silk(y-waterline,.008+.028*a.mist);
    col=mix(col,a.veil,line*(.094+.257*a.mist)*(.25+gap));
    return col;
}
