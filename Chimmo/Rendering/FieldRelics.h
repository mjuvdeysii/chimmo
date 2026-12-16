// A movable watercolour miniature per open voice. Draw over the landscape,
// using short-side units for a consistent scale at any point in the sky.
struct FieldRelic {
    float4 position [[position]];
    float2 local;
    float4 state [[flat]];
    float2 scale [[flat]]; // local pixel width, source
};

vertex FieldRelic fieldRelicVertex(uint id [[vertex_id]], uint index [[instance_id]],
                                   constant LoomFrame &f [[buffer(0)]],
                                   const device float4 *items [[buffer(1)]]) {
    const float2 corners[6]={{-1,-1},{-1,1},{1,1},{-1,-1},{1,1},{1,-1}};
    float4 site=items[2*index];
    float4 state=saturate(items[2*index+1]);
    float radius=max(0.,site.z)*min(f.resolution.x,f.resolution.y);
    float2 uv=site.xy+corners[id]*radius/f.resolution;
    FieldRelic out;
    out.position=float4(2.*uv.x-1.,1.-2.*uv.y,0.,1.);
    out.local=corners[id];
    out.state=state;
    out.scale=float2(1./max(1.,radius),site.w);
    return out;
}

namespace fieldrelic {
constant float3 ink=float3(.058,.071,.134);
constant float3 cream=float3(1.,.978,.862);
constant float3 honey=float3(1.,.719,.246);
constant float3 silver=float3(.881,.993,1.);
constant float3 ice=float3(.315,.943,.998);

struct Air {
    float px,t,motion,energy,night;
};

// Only the fragment return is straight alpha. Keep translucent pigments
// associated while mixing a feather, a petal or a reflection into the wash.
static inline void lay(thread float4 &v,float3 tint,float coverage) {
    v=mix(v,float4(tint,1.),saturate(coverage));
}
static inline float cover(float d,float px) {
    return 1.-smoothstep(-.63*px,.68*px,d);
}
static inline float2 turn(float2 p,float angle) {
    float s=sin(angle), c=cos(angle);
    return float2(c*p.x+s*p.y,c*p.y-s*p.x);
}
static inline float2 axis(float2 p,float2 a,float2 b) {
    float2 v=b-a;
    float2 q=p-a;
    float inv=rsqrt(dot(v,v));
    return float2(dot(q,v)*inv*inv,dot(q,float2(-v.y,v.x))*inv);
}
static inline float rod(float2 p,float2 a,float2 b) {
    float2 d=b-a;
    return length(p-a-d*saturate(dot(p-a,d)/dot(d,d)));
}
static inline void gleam(thread float4 &v,float2 p,float3 light,float size,float pulse) {
    float2 q=p/size;
    float r=dot(q,q);
    lay(v,light,(.32*exp2(-r*.089)+.42*exp2(-r*.91))*pulse);
    float cross=exp2(-min(abs(q.x),abs(q.y))*19.-r*.25);
    lay(v,cream,(exp2(-r*4.6)+cross*.66)*pulse);
}
static inline void leaf(thread float4 &v,float2 p,float2 a,float2 b,float w,float px) {
    float2 q=axis(p,a,b);
    if (q.x<=0. || q.x>=1.) return;
    float bow=4.*q.x*(1.-q.x);
    float y=q.y/w+.32*bow;
    float edge=abs(y)-bow;
    float vein=1.-smoothstep(.0,.13,abs(y));
    float3 green=mix(float3(.042,.306,.286),float3(.771,.889,.352),.38*q.x+.41*step(y,0.)+.21*vein);
    lay(v,green,cover(w*edge,px));
}

// The long upper coverts lift away from the back just before the bill
// opens. A pair of tail feathers balances the feet on the moving twig.
static inline void bluebird(thread float4 &v,float2 p,Air a) {
    float px=a.px,t=a.t;
    float3 navy=float3(.041,.129,.259);
    float3 blue=float3(.025,.414,.751);
    float2 g=p;
    g.y-=.411+.094*g.x-.17*g.x*g.x;
    g.y+=.018*sin(9.2*g.x)+.006*sin(31.*g.x);
    float barb=.044-.021*g.x+.018*silk(g.x-.461,.054)+.021*silk(g.x+.522,.049);
    float branch=max(abs(g.y)-barb,abs(g.x-.33*g.y)-.79);
    lay(v,ink,.74*cover(branch-.009,px));
    float bark=silk(g.y+.413*barb,.024)*(.72+.16*sin(16.*g.x)+.11*sin(g.y*171.));
    lay(v,mix(float3(.306,.131,.113),float3(.951,.635,.287),bark),cover(branch,px));
    float2 fork=float2(.426,.414);
    lay(v,float3(.34,.223,.141),cover(rod(p,fork,float2(.69,.163))-.019,px));
    leaf(v,p,float2(.604,.248),float2(.88,.097),.069,px);
    leaf(v,p,float2(.586,.241),float2(.535,.022),.061,px);
    leaf(v,p,float2(-.463,.339),float2(-.777,.584),.087,px);
    float beat=sin(t*5.11);
    float trill=a.energy*(.68+.32*sin(t*19.));
    for (int k=0;k<2;k++) {
        float x=.145*float(k);
        float2 foot=float2(x-.034,.366+.024*float(k));
        float d=min(rod(p,foot,foot+float2(-.046,-.183)),rod(p,foot,foot+float2(.059,.023)));
        lay(v,ink,cover(d-.021,px));
        lay(v,honey,cover(d-.012,px));
    }
    p.y+=.015*beat*a.motion+.039*trill;
    float2 tail=axis(p,float2(-.213,.025),float2(-.842,.227+.048*beat*a.motion));
    float forkLine=abs(tail.y)-.059-.022*tail.x;
    float tips=max(max(-tail.x,tail.x-.963-.048*sign(tail.y)+.712*abs(forkLine+.041)),forkLine);
    lay(v,navy,cover(tips-.008,px));
    lay(v,mix(navy,ice,.39*silk(forkLine+.024,.024)+.13),cover(tips,px));
    float2 head=p-float2(.263,-.207);
    float gape=.008+.044*trill;
    float bill=abs(abs(head.y+.077+.164*(head.x-.16))-gape*(head.x-.142)*4.2)-.286*(.387-head.x);
    bill=max(.11-head.x,bill);
    lay(v,ink,cover(bill-.009,px));
    lay(v,mix(honey,cream,.61*step(head.y,-.103)),cover(bill,px));
    float2 chest=turn(p-float2(.01,.012),-.376)/float2(.401,.267);
    float body=(length(chest)-1.)*.279;
    float dome=length(head)-.216;
    float d=smin(body,dome,.116);
    float fluff=sin(66.*chest.x+21.*chest.y+sin(22.*chest.y));
    float fluff2=sin(171.*p.x+17.*p.y+sin(137.*p.y));
    float grain=.019*fluff+.011*fluff2;
    d+=.057*grain;
    float creamLine=chest.y-.183+.338*chest.x;
    float3 tint=mix(blue,ice,saturate(.41-.90*(p.y+.126)));
    tint=mix(tint,float3(1.,.625,.232),smoothstep(-.55,-.14,creamLine));
    tint=mix(tint,cream,smoothstep(.02,.561,creamLine));
    float stripe=abs(head.y+.017+.144*head.x);
    tint=mix(tint,navy,(1.-smoothstep(.055,.091,stripe))*smoothstep(.046,.169,p.x));
    tint+=.22*silk(head.y+.11,.021)*smoothstep(.166,.274,p.x);
    tint*=.736+.236*smoothstep(-.014,.124,-d)+grain;
    tint+=silver*(.19*silk(head.y+.167,.046)*silk(head.x,.147)+.143*silk(d+.022,.016));
    tint+=cream*.093*silk(chest.y-.53,.21);
    lay(v,ink,cover(d-.009,px)*.67);
    lay(v,tint,cover(d,px));
    float2 eye=head-float2(.066,-.027);
    lay(v,cream,cover(length(eye)-.048,px));
    lay(v,ink*.49,cover(length(eye)-.039,px));
    lay(v,silver,cover(length(eye+float2(.011,.017))-.015,px));
    float lift=-.071+a.energy*(.951-.485*beat);
    float2 wing=turn(p-float2(.054,-.019),lift);
    float u=-wing.x;
    float y=wing.y+.058*sin(6.28*u);
    float plume=.137*sqrt(saturate(1.-meadowSquare((u-.077)/.223)));
    float feather=abs(y)-max(plume,.147-.23*u);
    float rw=max(feather,max(length(float2(min(0.,u),y))-.135,u-.613+.322*abs(y)));
    rw+=.006*smoothstep(.17,.31,u)*sin(62.*u-14.*y);
    float rib=fract(y*23.+2.05*u);
    float3 wash=mix(navy,blue,saturate(.96+.89*y-1.519*u));
    wash+=.096*silk(rw+.051,.011)*smoothstep(.042,.29,u);
    float band=abs(u-.246-.032*sin(48.*y)-.532*y);
    wash+=silver*.513*silk(band,.021);
    wash+=ice*.273*silk(u-.072,.156)*silk(y+.024,.058);
    wash+=ice*(.347*silk(y+.076,.046)+.203*silk(rib-.5,.143)*smoothstep(.119,.438,u));
    lay(v,navy,.755*cover(rw-.006,px));
    lay(v,wash,cover(rw,px)*smoothstep(-.155,-.127,u));
    gleam(v,p-float2(.729,-.355),honey,.045,trill);
}


// Late summer. The seed heads lean into the air while the fireflies
// follow different orbits. The cricket sits on the nearest bent leaf.
static inline void reeds(thread float4 &v,float2 p,Air a) {
    float px=a.px,t=a.t;
    float4 under=v;
    float breeze=.086*sin(t*1.83)*a.motion+.137*a.energy;
    float3 olive=float3(.197,.369,.196);
    float3 oat=float3(1.,.826,.409);
    for(int i=0;i<5;i++) {
        float k=float(i)-2.;
        float h=.671-.104*abs(k)-.103*sin(k*7.);
        float u=(.604-p.y)/(h+.604);
        if (u<-.014 || u>1.014) continue;
        float x=.083*k+(.128*k+breeze)*u*u;
        float y=p.x-x;
        if(abs(y)>.174) continue;
        float blade=.015-.01*u;
        float color=.157+.716*u;
        lay(v,ink,.57*cover(abs(y)-blade-.009,px));
        lay(v,mix(olive,oat,color),cover(abs(y)-blade,px));
        float seed=(u-.691)*3.23;
        if (seed<0.) continue;
        float husk=sqrt(saturate(1.-meadowSquare(2.*seed-1.)));
        float awn=fract(5.71*seed-10.8*abs(y));
        float silkiness=smoothstep(.0,.76,awn);
        float f=abs(y)-husk*.065*(.46+.574*silkiness);
        lay(v,olive,.611*cover(f-.008,px));
        float3 plume=mix(float3(.879,.524,.18),cream,saturate(seed+.55*silkiness-.22));
        lay(v,plume,cover(f,px));
        lay(v,cream,.58*cover(abs(y)-.009,px));
    }
    for (int i=0;i<8;i++) {
        float side=(i&1)==0 ? -1. : 1.;
        float h=.349+.049*float(i);
        float u=(.628-p.y)/h;
        if(u<=0. || u>=1.) continue;
        float spread=.816-.069*float(i);
        float dy=p.x-(side*(.038*float(i)+spread*u*sqrt(u))+.57*u*u*breeze);
        float d=abs(dy)-.069*(1.-u*u);
        float vein=.14*silk(dy,.009);
        float3 green=mix(float3(.031,.191,.154),float3(.627,.892,.348),saturate(.81*u+.16*side*sign(dy)+vein));
        lay(v,ink,.62*cover(d-.006,px));
        lay(v,green,cover(d,px));
    }
    float base=p.y+.217*p.x*p.x+.021*sin(p.x*27.);
    v=mix(v,under,smoothstep(.516,.618,base));
    leaf(v,p,float2(-.197,.548),float2(.218,.648),.091,px);
    leaf(v,p,float2(.117,.593),float2(-.47,.637),.069,px);
    float2 c=turn(p-float2(.296,.234),-.372);
    float twitch=.058*sin(t*16.)*a.energy;
    float legs=min(rod(c,float2(.047,.026),float2(.152,-.134)),
                   rod(c,float2(.152,-.134),float2(.241,.116)));
    legs=min(legs,rod(c,float2(-.074,.021),float2(-.143,.117)));
    float antenna=rod(c,float2(-.113,-.011),float2(-.314,-.178+twitch));
    float shell=length(c*float2(.419,1.))-.066;
    float face=length(c+float2(.107,0.))-.063;
    lay(v,ink,cover(min(min(legs-.017,antenna-.008),min(face,shell)),px));
    float spec=exp2(-meadowSquare((c.y+.018)/.033));
    lay(v,mix(olive,cream,.198+.396*spec),cover(min(legs-.008,shell+.018),px));
    lay(v,honey,cover(length(c+float2(.124,.022))-.015,px));
    for (int i=0;i<7;i++) {
        float j=float(i);
        float angle=2.39996*j+.476*t;
        float2 at=float2(.621*cos(angle),-.126+.418*sin(angle*1.33+j));
        at+=float2(.037*sin(t*.9+j),.071*cos(angle*2.1));
        float blink=.61+.38*cos(j*5.43+2.307*t);
        float2 q=p-at;
        if(dot(q,q)>.216) continue;
        float flash=(.53+.73*a.energy)*blink;
        float3 gold=mix(float3(.756,.991,.327),honey,.31+.23*sin(j));
        lay(v,ink,.739*cover(length(q)-.032,px));
        gleam(v,q,gold,.046+.023*blink,flash+(.29+.051*j)*a.motion);
    }
}

// Shared waterline. A broad wash carries the ripples while the far bank
// vanishes into the background. Ring phase is also the drop's impact time.
static inline void pool(thread float4 &v,float2 p,float px,float age,float impulse) {
    float2 q=p*float2(1.,3.87);
    float r=length(q);
    if (r>.936) return;
    float wave=.007*sin(21.41*q.x-6.28318*age+q.y*2.616)+.004*sin(34.*q.y+6.28318*age);
    r+=wave;
    float sheen=.5+.5*sin(26.*r-6.28318*age+wave*43.);
    float3 water=mix(float3(.032,.179,.293),float3(.127,.776,.822),.363*sheen+.259*r);
    water+=ice*.147*silk(p.x,.226)*silk(r-.438,.291);
    float fade=1.-smoothstep(.501,.929,r);
    lay(v,water,fade*.911);
    float arc=.071+.35*smoothstep(-.25,.64,q.x)+.4*smoothstep(-.17,.17,p.y);
    float outflow=.16+.722*sqrt(age);
    float d=min(abs(r-.718),abs(r-.465));
    arc*=.861+.35*sin(8.*p.x-5.3*p.y+7.12*age);
    lay(v,ice,arc*.764*cover(d-.015,px*2.6));
    lay(v,silver,arc*(1.-age)*impulse*cover(abs(r-outflow)-.024,px*2.6));
}

// Fragrant water lily. Behind the stamens the cups are translucent. On
// the forward whorl each petal curls down and hides part of its neighbour.
static inline void lily(thread float4 &v,float2 p,Air a) {
    float t=a.t,px=a.px;
    pool(v,p-float2(0.,.491),px,fract(t*.39),a.motion);
    float swell=.018*sin(t*2.669)*a.motion;
    p.y-=swell;
    float2 leaf=(p-float2(-.228,.319))/float2(.554,.175);
    float r=length(leaf);
    if (r<1.07) {
        float notch=min(0.,abs(leaf.y-.362*leaf.x)+.383*leaf.x);
        float d=(r-1.)*.211-notch;
        float3 edge=float3(.674,.858,.318);
        float veins=r>.004 ? silk(sin(atan2(leaf.y,leaf.x)*7.),.168) : 0.;
        float3 jade=mix(float3(.051,.312,.228),edge,.494*r+.27*veins);
        lay(v,ink,cover(d-.026,px));
        lay(v,jade,cover(d,px));
        lay(v,edge,.573*cover(abs(d)-.009,px));
    }
    float3 pink=float3(.925,.357,.533);
    float3 rose=float3(.674,.177,.298);
    float open=.915+.073*sin(t*.903)+a.energy*.169;
    for(int i=0;i<11;i++) {
        bool front=i>5;
        float k=front ? float(i)-8. : float(i)-2.5;
        if (i==6) {
            float2 heart=p-float2(0.,.013);
            float d=length(heart*float2(1.,1.92))-.237;
            lay(v,rose,cover(d-.012,px));
            lay(v,honey,cover(d,px));
            float m=length(float2(fract(heart.x*17.+.5)-.5,(heart.y+.061)*14.))-.341;
            lay(v,cream,cover(m,px*12.)*cover(d,px));
        }
        float2 tip=front ? float2(.279*k*open,.216-.144*abs(k))
                          : float2(.236*k*open,-.575+.077*k*k);
        float2 root=front ? float2(k*.062,.027) : float2(k*.031,.27);
        float2 q=axis(p,root,tip);
        float u=q.x;
        if (u<-.014 || u>1.014) continue;
        float fold=(.21*abs(k)-.22);
        float swell=4.*u*(1.-u);
        float y=q.y+.027*fold*swell;
        float w=(front ? .177 : .157)*swell*(1.11-.41*u);
        float d=max(abs(y)-w,max(-u,u-1.));
        float lit=saturate(.07+u*.911+.103*cos(y*43.+k)+y*.647);
        float3 glaze=mix(pink,cream,sqrt(lit));
        glaze=mix(rose,glaze,smoothstep(.0,.331,u));
        glaze+=.094*silk(y-.017,.018);
        glaze*=.887+.101*smoothstep(.0,.061,-d)+.024*cos(144.*y+sin(4.*u));
        glaze+=cream*.134*silk(d+.006,.014)*u;
        lay(v,rose,.616*cover(d-.006,px));
        lay(v,glaze,cover(d,px));
    }
    gleam(v,p-float2(-.576,.345),silver,.052,.997);
    gleam(v,p-float2(.283,-.278),honey,.048,.224+.681*a.energy);
}


// Sawn ash poles have separate bark, faces and concentric end grain.
// The heart of the fire displaces the two thinner sheets above the logs.
static inline void hearth(thread float4 &v,float2 p,Air a) {
    float t=a.t,px=a.px;
    float3 coal=float3(.218,.067,.082);
    float3 hot=float3(1.,.294,.054);
    float pulse=.71+.119*sin(12.83*t)+.129*sin(17.431*t+1.05)+.34*a.energy;
    float2 z=p*float2(1.29,1.119);
    lay(v,hot,.61*pulse*exp2(-dot(z,z)*3.98));
    for (int i=0;i<3;i++) {
        float k=float(i);
        float2 q=turn(p-float2(.0,.303+.102*k),i==1 ? -.307 : .284);
        if(i==0) q.x=-q.x;
        float bark=max(abs(q.y)-.112,abs(q.x)-.509);
        float rings=length((q-float2(-.51,0.))*float2(1.43,1.));
        float cut=rings-.123;
        float grain=.319+.137*sin(115.*q.y+2.*sin(9.*q.x))+.271*smoothstep(.0,.064,-q.y);
        grain+=.068*sin(q.x*31.+q.y*13.)+.053*sin(q.x*52.-q.y*16.);
        float3 wood=mix(coal,float3(.73,.342,.177),grain);
        wood+=hot*.747*silk(q.y+.091,.029)*silk(q.x,.41);
        wood*=.83+.174*silk(q.y,.061);
        lay(v,ink,.847*cover(min(bark,cut)-.009,px));
        lay(v,wood,cover(bark,px));
        lay(v,coal,cover(cut,px));
        lay(v,mix(float3(.741,.314,.128),cream,.41+.16*sin(rings*152.)),cover(cut+.021,px));
    }
    float h=.391-p.y;
    if (h>0.) {
        for(int i=0;i<4;i++) {
            float stem=i==0 ? -.232 : i==1 ? .233 : .0;
            float height=i==2 ? 1.01 : i==3 ? .574 : .713+.184*sin(5.4*t+float(i)*1.79);
            float u=h/(height*(.718+.228*pulse));
            if(u>=1.) continue;
            float phase=t*4.07-float(i)*1.623;
            float drift=.067*sin(phase-u*7.27)+.035*cos(phase*1.88-11.*u)+.027*sin(14.21*u-2.19*phase);
            float x=p.x-stem*(1.+.436*u)-u*drift*1.41;
            float w=(i==2 ? .302 : .157)*sqrt(saturate(1.-meadowSquare(2.*u-1.)))*(1.27-1.19*u);
            float edge=abs(x)-w;
            float3 lava=mix(hot,honey,smoothstep(.0,.126,-edge));
            if(i==3) lava=mix(honey,cream,saturate(-10.*edge+.147));
            lay(v,hot,.56*silk(edge,.087)*pulse*(1.-smoothstep(.719,1.,u)));
            lava+=cream*.136*silk(x,.073);
            lay(v,lava,cover(edge,px+.013+.043*u*u)*(1.-smoothstep(.806,1.,u)));
        }
    }
    for(int i=0;i<9;i++) {
        float n=float(i);
        float age=fract(t*(.467+fmod(n,3.)*.115)+n*.618);
        float x=.418*sin(2.451*n+.67*t)+.103*age*sin(9.8*age+n);
        float2 q=p-float2(x,.222-1.007*age);
        q.x+=q.y*.32;
        q.y*=.541;
        if (dot(q,q)<.048) gleam(v,q,honey,.038,1.26*pulse*(1.-age*age));
    }
}

// A blown-glass wind bell hangs by a knotted loop. The clapper and the
// creased strip of paper lag behind the swinging rim by different amounts.
static inline void chime(thread float4 &v,float2 p,Air a) {
    float px=a.px,t=a.t;
    float arc=.159*a.motion*sin(2.6*t)+a.energy*.211*cos(t*3.17+.638);
    float3 jade=float3(.073,.625,.671);
    float3 teal=float3(.032,.163,.224);
    float2 loop=(p+float2(.0,.694))*float2(1.48,1.);
    float threadDist=abs(length(loop)-.136);
    lay(v,teal,cover(threadDist-.034,px));
    lay(v,honey,cover(threadDist-.016,px));
    lay(v,teal,cover(length(loop-float2(.0,.076))-.069,px));
    lay(v,honey,cover(length(loop-float2(.0,.076))-.052,px));
    float2 q=turn(p+float2(0.,.602),arc*.436)-float2(.0,.286);
    float2 clapper=turn(q+float2(0.,.24),-.52*arc+.197*sin(2.6*t-.38));
    float cord=max(abs(clapper.x)-.011,abs(clapper.y-.327)-.331);
    float2 b=clapper-float2(.0,.544);
    lay(v,ink,.79*cover(cord-.014,px));
    lay(v,cream,cover(cord,px));
    float2 tag=turn(b-float2(.0,.087),arc*1.262-.131);
    float u=tag.y/.591;
    tag.x-=.029*sin(u*5.46-t*2.403)*u;
    float paper=max(abs(tag.x)-.114,max(-tag.y,tag.y-.591+.31*tag.x));
    float3 fibre=mix(float3(.858,.385,.177),cream,.747-.177*sin(tag.x*34.+u*4.2));
    fibre=mix(fibre,float3(.83,.17,.172),.68*cover(abs(tag.x-.077)-.019,px));
    float wisp=tag.x+.016+.043*sin(12.*u);
    fibre=mix(fibre,teal,.787*cover(abs(wisp)-.011,px)*smoothstep(.129,.274,u)*(1.-smoothstep(.72,.93,u)));
    lay(v,teal,.719*cover(paper-.008,px));
    lay(v,fibre,cover(paper,px));
    float bead=length(b);
    lay(v,ink,cover(bead-.084,px));
    lay(v,mix(honey,cream,saturate(.46-9.*(b.x+b.y))),cover(bead-.069,px));
    float2 glass=q*float2(.968,1.);
    float rim=length(float2(glass.x,(glass.y-.28)*5.8));
    float radius=.397;
    float dist=max(length(glass)-.403,glass.y-.288);
    float lip=rim-.308;
    float3 sky=mix(float3(.514,.925,.865),float3(.454,.741,.926),a.night);
    float3 enamel=mix(teal,sky,saturate(.53-.92*q.y+1.06*q.x));
    float luster=silk(dist+.046,.037)+.811*silk(dist+.136,.039)*saturate(-6.*q.y);
    lay(v,teal,cover(dist-.019,px)*.623);
    float3 glassColor=enamel+.316*luster*silver+.198*jade;
    float glint=exp2(-abs(glass.x+.311+.089*q.y)*64.-4.*abs(q.y));
    glassColor+=cream*.412*glint+.118*silk(q.x-.306,.021);
    glassColor+=.176*silver*silk(length(glass)-.341,.009);
    float pattern=abs(q.y-.186-.021*sin(q.x*19.));
    glassColor=mix(glassColor,cream,.47*cover(pattern-.011,px));
    lay(v,glassColor,cover(dist,px)*(.707+.193*luster));
    // Small gold inlays follow the curve of the blown glass.
    if (q.y>-.028 && q.y<.25 && dist<.0) {
        float x=q.x-.009;
        float2 petal=float2(x-round(x*5.023)*.199,q.y-.093+.062*q.x*q.x);
        float dist2=dot(petal,petal);
        if(dist2<.007) {
            float r=sqrt(dist2);
            float angle=r>.001 ? atan2(petal.y,petal.x) : 0.;
            float edge=r-.046-.013*cos(5.*angle+4.6*q.x);
            lay(v,honey,.847*cover(abs(edge)-.01,px));
            lay(v,cream,cover(r-.016,px));
        }
    }
    float2 shine=turn(q-float2(-.187,-.128),.537);
    float flash=length(shine*float2(2.41,1.))-.126;
    lay(v,silver,.86*cover(flash,px+.028));
    lay(v,silver,cover(abs(length(glass)-radius)-.013,px)*(1.-smoothstep(.238,.295,q.y)));
    lay(v,teal,.787*cover(lip,px*3.));
    lay(v,honey,.923*cover(abs(lip)-.046,px*3.));
    lay(v,cream,.947*cover(abs(lip-.041)-.019,px*3.));
    gleam(v,q-float2(.274,.038),silver,.067,.674+.625*a.energy);
    gleam(v,b+float2(.011,.024),cream,.036,.879);
}

// Faceted quartz makes a narrow grotto. The gleam on each face is a
// reflection of the same short-lived flash at the point of impact.
static inline void geode(thread float4 &v,float2 p,float2 foot,float2 peak,float w,float focus,float px) {
    float2 q=axis(p,foot,peak);
    if (q.x<-.047 || q.x>1.077 || abs(q.y)>w+.049) return;
    float y=q.y/w;
    float edge=max(abs(q.y)-w,max(-q.x*.61,(q.x-.998)*.48+.136*abs(y)));
    float u=q.x;
    float side=step(.107,y);
    float ridge=.647-.138*y;
    float cap=step(ridge,u);
    float3 dusk=float3(.077,.118,.284);
    float3 blue=mix(float3(.164,.287,.582),float3(.137,.787,.819),focus);
    float3 tint=mix(dusk,blue,.36+.593*side);
    tint+=silver*.128*silk(u+.246*y-.546,.106);
    tint+=silver*.047*silk(u+.246*y-.39,.038);
    tint=mix(tint,mix(blue,silver,.16+.51*(1.-side)),cap*.927);
    tint+=.157*ice*silk(y-.107,.089);
    tint+=.079*silk(u-ridge,.017);
    tint*=.647+.391*smoothstep(.0,.59,u);
    lay(v,ink,cover(edge-.017,px));
    lay(v,tint,cover(edge,px));
    lay(v,ice,cover(abs(edge)-.009,px)*(.331+.374*focus));
}
static inline void cavern(thread float4 &v,float2 p,Air a) {
    float t=a.t,px=a.px;
    float age=fract(t*.743+.142);
    float strike=silk(age,.17)*(.369+.773*a.energy);
    float light=.207+.237*a.energy+.433*strike;
    float3 basalt=float3(.098,.14,.241);
    float3 sapphire=float3(.026,.347,.531);
    float2 q=p/float2(.689,.741);
    q.y+=.077;
    float r=length(q);
    float chips=.041*sin(19.48*q.x+3.61*q.y)+.027*sin(21.*q.y+6.*q.x);
    float arch=max(max(r-.917+chips,.487-r+.057*sin(13.*q.x)),p.y-.386);
    float glow=exp2(-r*r*4.);
    lay(v,basalt,.733*glow);
    lay(v,ink,.878*cover(arch-.018,px));
    float shade=.337+.19*sin(19.3*q.x-6.31*q.y)+chips+.138*cos(41.*q.x+17.*q.y);
    float3 stone=mix(basalt,sapphire,shade)+ice*.234*silk(arch+.021,.048);
    stone+=silver*.149*silk(arch+.025,.019)*smoothstep(-.086,.416,-q.y);
    lay(v,stone,cover(arch,px));
    geode(v,p,float2(.56,.425),float2(.363,-.477),.157,light,px);
    geode(v,p,float2(.424,.46),float2(.792,-.078),.142,light+.256,px);
    geode(v,p,float2(-.619,.277),float2(-.343,-.548),.133,light,px);
    geode(v,p,float2(-.536,.492),float2(-.794,-.123),.146,light+.367,px);
    geode(v,p,float2(-.593,.467),float2(-.251,-.152),.121,light+.374,px);
    geode(v,p,float2(.0,-.653),float2(.014,-.34),.079,light+.312,px);
    pool(v,p-float2(.0,.423),px,age,1.);
    float travel=saturate((age-.633)/.367);
    float2 drop=p-float2(.014,-.334+.092*age+.674*travel*travel);
    float size=.037+.044*age;
    float tear=length(drop*float2(1.,.741))+.311*max(.0,-drop.y)-size;
    lay(v,sapphire,cover(tear-.017,px));
    lay(v,ice,cover(tear,px));
    gleam(v,drop+float2(.019,.023),silver,.049,.713+.33*age);
    float2 splash=p-float2(.0,.414);
    gleam(v,splash,ice,.143,strike);
    gleam(v,float2(abs(splash.x)-.406*age,splash.y+.992*age-2.06*age*age),silver,.038,strike);
    gleam(v,p-float2(-.387,-.366),ice,.048,.721+.379*sin(t));
    gleam(v,p-float2(.621,.246),ice,.064,.572+.431*a.energy);
}
} // namespace fieldrelic

fragment float4 fieldRelicFragment(FieldRelic in [[stage_in]],constant LoomFrame &f [[buffer(0)]]) {
    using namespace fieldrelic;
    float2 p=in.local;
    float border=1.-smoothstep(.851,.999,max(abs(p.x),abs(p.y)));
    // Only this draw repurposes edition.xy for dusk and OLED amber.
    float night=saturate(f.edition.x);
    float amber=saturate(f.edition.y);
    float fade=mix(1.,smoothstep(.083,.208,in.position.y/f.resolution.y),amber);
    float opacity=in.state.w*border*fade;
    if (opacity<.001) return float4(0.);
    int kind=int(in.scale.y+.5);
    float volume=in.state.x;
    float pulse=in.state.y;
    float selected=in.state.z;
    Air a={in.scale.x,f.time,.337+.663*volume,pulse,night};
    float4 v=0.;
    float2 shadow=(p-float2(.026,.479))*float2(2.03,7.21);
    lay(v,ink,exp2(-dot(shadow,shadow))*(kind==4 ? .085 : .428));
    float3 lantern=kind==3 || kind==1 ? honey : kind==2 ? float3(1.,.757,.548) : ice;
    float luster=.037+.061*volume+.058*pulse+.372*selected;
    lay(v,lantern,luster*exp2(-dot(p,p)*3.164));
    switch (kind) {
        case 0: bluebird(v,p,a); break;
        case 1: reeds(v,p,a); break;
        case 2: lily(v,p,a); break;
        case 3: hearth(v,p,a); break;
        case 4: chime(v,p,a); break;
        case 5: cavern(v,p,a); break;
    }
    if (v.a<.002) return float4(0.);
    float3 rgb=v.rgb/v.a;
    rgb*=mix(float3(1.),float3(.791,.868,.992),night*(kind==3 ? .274 : 1.));
    float value=dot(rgb,float3(.312,.546,.142));
    rgb=mix(rgb,value*float3(1.04,.596,.231),amber);
    return float4(saturate(rgb),saturate(opacity*v.a));
}
