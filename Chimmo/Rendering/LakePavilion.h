// Lake Pavilion. Fold the sight line at the distant quay so a second
// render pass is never needed for the reflection.
namespace pavilion {
constant float3 gilt = float3(.921,.721,.429);
constant float3 milk = float3(1.,.944,.779);
constant float3 dusk = float3(.047,.108,.131);
constant float3 onyx = float3(.014,.048,.067);

static inline float edge(float d,float px) {
    return 1.-smoothstep(-.76*px,.81*px,d);
}

static inline float crossLight(float2 p,float arm,float px) {
    float2 v = abs(p);
    return silk(min(v.x,v.y),px*.53+.00046)*silk(max(v.x,v.y),arm);
}

// Keep the glass, its reflected patch of light and its bank of
// windows in tune as the four instruments fade in or out.
static inline float3 lampTint(int i) {
    if(i==0) return float3(.366,.787,.681);
    if(i==1) return float3(.952,.611,.236);
    if(i==2) return float3(.492,.655,.873);
    return float3(.873,.446,.352);
}

// Four silk curtains continue the four voices into the high sky.
// The stop positions track the actual lamp abscissae. Cross the colours
// smoothly in between, keeping the fine fringe locked to the broad fold.
static inline float3 canopy(float3 col,float x,float y,float h,float t,
                            float mist,float width,constant float4 *board) {
    if(y<.156 || y>.568) return col;
    // Resolve the broad fold before shading its fringe. Even the widest
    // penumbra is over three falloff widths away beyond this edge.
    float lean=x+.257*y+.067*sin(8.62*x-.124*t);
    float breath=sin(2.79*lean+.193*t);
    float veil=sin(7.79*lean-.296*t+1.19*breath);
    float span=y-.329-.047*veil-.051*breath;
    if (span>.252) return col;
    float wave=sin(19.45*lean-1.84*veil+.169*t);
    float fold=span-.011*wave;
    float admission=smoothstep(.156,.294,y)*(1.-smoothstep(.476,.568,y));

    // Adjacent weights form a partition of unity. All four lamp colours
    // and voice levels live in uniform registers, without indexing into
    // a different board cell in each fragment.
    float pitch=max(.001,board[2].x-board[1].x);
    float stop=clamp((x/width-board[1].x+.5)/pitch,0.,3.);
    float4 weights=smoothstep(0.,1.,1.-abs(stop-float4(0.,1.,2.,3.)));
    float level=dot(weights,float4(board[1].z,board[2].z,board[3].z,board[4].z));
    float attack=dot(weights,float4(board[1].w,board[2].w,board[3].w,board[4].w));
    float3 dye=lampTint(0)*weights.x+lampTint(1)*weights.y+lampTint(2)*weights.z+lampTint(3)*weights.w;
    float penumbra=silk(fold+.061,.099);
    float lining=.0853*penumbra+.2054*silk(fold+.019,.042);
    float hem=.156*silk(fold,.011);
    float nap=.64+.216*wave+.144*cos(89.7*lean-.117*t+2.39*wave);
    float pulse=attack*silk(fold+.131*(1.-attack),.054);
    float strength=(lining+hem)*nap*(.37+.916*level)+.184*pulse;
    float3 tint=mix(float3(.137,.988,.627),dye,.59);
    tint+=float3(.263,.115,.614)*silk(fold+.089,.064);
    float2 disk=float2(x,(y-.253)*h);
    float halo=exp2(-dot(disk,disk)/(.112*.112));
    return col+tint*strength*admission*(1.-.676*halo)*(1.-.61*mist);
}

static inline float3 vault(float x,float y,float h,float px,float t,scorelight::Air air,float width,constant float4 *board) {
    float3 horizon = float3(.965,.652,.421);
    float3 blue = float3(.276,.451,.493);
    float storm = .54*air.storm+.28*air.rain;
    float3 col = mix(float3(.018,.053,.082),float3(.063,.182,.233),smoothstep(.094,.33,y));
    col = mix(col,blue,smoothstep(.25,.51,y));
    col = mix(col,horizon,smoothstep(.406,.612,y+.016*sin(x*4.)));
    col += float3(.171,.121,.083)*silk(y-.485,.05);
    col = mix(col,col*float3(.72,.63,.79),storm);

    col=canopy(col,x,y,h,t,storm,width,board);
    if (y<.466) {
        float2 grid=float2(x,y*h)*10.;
        float2 seed=hash22(floor(grid));
        float2 d=(fract(grid)-.179-.642*seed)*.1;
        float r2=dot(d,d);
        if(r2<.00075 && seed.x>.31) {
            float size=.00113+.431*px;
            float lit=exp2(-r2/(size*size));
            if(seed.x>.916) lit+=.58*crossLight(d,.006,px)+.146*exp2(-r2/.00008);
            float gleam=.657+.151*sin(seed.x*47.+t*(.52+seed.y));
            col+=mix(milk,float3(.51,.81,1.),seed.y)*(lit*gleam*seed.x*(1.-smoothstep(.27,.466,y)));
        }
    }
    if (y<.546) {
        // Thin caustic aureole around a moon still lit by the earth.
        float2 m = float2(x,(y-.253)*h);
        float r = length(m);
        float radius = mix(.038,.060,smoothstep(1.,2.,h));
        float3 halo = float3(.669,.727,.612);
        col += halo*(.121*silk(r,.262)+.192*silk(r,.097))*(1.-smoothstep(.467,.546,y));
        if(r<radius+.144) {
            float inner = length(m-float2(-.366,-.294)*radius);
            float phase = edge(r-radius,px);
            float crescent = edge(radius*.93-inner,px);
            float terminator=inner-radius*.93;
            // Outside the lunar disc use a broad directional glow. Masking
            // the halo by the terminator would leave a second dark circle.
            float incidence=dot(m,float2(.77,.64))/radius;
            float3 earth=mix(float3(.131,.237,.287),float3(.211,.339,.384),smoothstep(-.94,.79,incidence));
            float3 disc=mix(earth,milk,crescent);
            disc+=float3(.064,.083,.095)*silk(terminator,.011);
            col=mix(col,disc,phase);
            float aura=smoothstep(-.414,.744,incidence);
            col+=halo*((.222*silk(r-radius,.013)+.073*silk(r-radius,.045))*aura);
            col+=halo*.016*silk(r-radius*1.42,.007);
        }
    }

    if(y>.256 && y<.598) {
        // Ribbon clouds. Wind pulls the top of each sheet ahead of its base.
        float2 q = float2(x*3.-(.034+air.wind*.025)*t,y*18.+.45*sin(x*4.8));
        float veil = fbm2(q*float2(1.,1.46));
        float lace = smoothstep(.454,.731,veil);
        float fold = silk(veil-.589,.074);
        float sunlit = silk(y-.445,.128)*smoothstep(.256,.323,y)*(1.-smoothstep(.511,.598,y));
        float3 cloud = mix(float3(.361,.476,.52),float3(.963,.738,.542),sunlit);
        col = mix(col,cloud,(.294*lace+.108*fold)*sunlit);
        if (air.fog>0.) col = mix(col,float3(.764,.771,.867),air.fog*sunlit*.35);
    }
    if(y>.195 && y<.406) {
        float2 wing = float2(x,(y-.323)*h);
        wing.x -= -.296+.116*sin(t*.119);
        wing.y -= .037*sin(t*.27)+.17*wing.x;
        if(abs(wing.x)<.125 && abs(wing.y)<.12) {
            for(int i=0;i<5;++i) {
                float j=float(i);
                float2 p = wing - float2(.043*(j-2.),.033*sin(j*2.28));
                float w = .013+.0024*sin(j*5.21);
                float u = abs(p.x)/w;
                if(u>=1.) continue;
                float k = (.24+.59*cos(t*2.16-j*4.6))*u-.68*u*u;
                col = mix(col,onyx,filament(p.y-w*k,.00115,px)*(1.-smoothstep(.62,1.,u))*.82);
            }
        }
    }
    return col;
}

static inline float3 fjord(float x,float y,float h,float px,float t,scorelight::Air air,float width,constant float4 *board) {
    float x0=abs(x);
    float peak=.212*x0/(.38+x0);
    float3 mist=float3(.826,.657,.511);
    float3 ranges=0.;
    float trans=1.;
    // A unit-gradient lattice has noise <= .5 + sqrt(.5)/2: the
    // weighted squared distance to a cell corner is at most .25 per
    // axis with the quintic weights. The three octaves sum to .98.
    // Bound the entire ridge before looking up any gradients. Include
    // the full tree line, its footprint and the last crag in this bound.
    float treeline=(.0164+1.74*px)/h;
    float reach=y-.465+peak*.49+.072+treeline;
    int first=y<.217 ? -1 : min(2,int(floor((reach+.0361)/.074)));
    for(int i=first;i>=0;--i) {
        float j=float(i);
        float level=y-.465-.074*j+peak*.49;
        if(level<-.158) continue;
        float swell=.036*sin(9.*x+3.*j);
        if(level+swell<-.072-treeline) continue;
        float u=x*3.17+j*7.54;
        float n=fbm3(float2(u,1.7+j));
        float v=level+.184*(n-.5)+swell;
        if(v<-.042 || v<-.0096-treeline) continue;
        // The crag follows an integer lattice row. The other two
        // corners of the noise cell have exactly zero weight.
        float cellX=u*8.5;
        float f=fract(cellX);
        float blend=f*f*f*(f*(f*6.-15.)+10.);
        float2 cell=float2(floor(cellX),j);
        float crag=mix(grad2(cell).x*f,grad2(cell+float2(1.,0.)).x*(f-1.),blend)*.5;
        v+=.027*crag;
        float margin=px*(1.74-.133*j);
        float canopy=0.;
        float forest=0.;
        if(i>0 && abs(v)<.051) {
            float frequency=i==1?213.:149.;
            float cell=x*frequency;
            float seed=hash12(float2(floor(cell),j));
            float slope=1.-smoothstep(.041,.478,abs(fract(cell)-.5));
            float band=smoothstep(.113,.499,frequency*px);
            float size=i==1?.0069:.0126;
            canopy=mix(slope*(.319+.681*seed),.316,band)*size;
            margin+=.59*frequency*px*size*(1.-band);
            forest=silk(v,.026);
        }
        float cover=smoothstep(-margin,margin,v*h+canopy);
        if(cover<.001) continue;
        float3 base=mix(float3(.347,.448,.479),dusk,j*.44);
        float tint=gradNoise2D(float2(x*14.-y,4.76*y-2.2*x0));
        float3 rock=base*(.724+.227*tint+.085*sin(8.*u+19.*y));
        float light=silk(x+.14*j-.28,.13+.087*j);
        rock+=mist*(.093*light+.077*crag)*silk(v,.082);
        float wisp=gradNoise2D(float2(u*.78+.021*t,y*44.+j));
        float bank=silk(v-.044,.055)*(.28+.83*wisp)*(.49-.161*j);
        rock=mix(rock,mist,bank*.824+smoothstep(.012,.141,v)*(.465-.202*j));
        rock*=1.-.119*forest;
        if(i==2 && v>.002) {
            // Street lights settle in pockets along the shore. Their halos
            // overlap at a distance, with a dark path between settlements.
            float2 grid=float2(x*58.,(y+.018*sin(12.*x))*h*68.);
            float2 seed=hash22(floor(grid));
            float2 local=fract(grid)-.359-.282*seed;
            float glow=silk(local.x,.181)*silk(local.y,.136);
            float lights=smoothstep(.676,.974,seed.x)*(.82+.09*sin(97.*seed.y+t));
            float density=.166+.72*silk(v-.017-.023*tint,.026);
            float amber=lights*density*smoothstep(.002,.014,v);
            rock+=mix(gilt,milk,.46*seed.x)*amber*(glow+.342*silk(length(local),.39));
        }
        ranges+=rock*(trans*cover);
        trans*=1.-cover;
        if(trans<=0.) break;
    }
    // The folded view can encounter the same opaque shore twice.
    // Clouds, moon and stars contribute only through an open skyline.
    if(trans>0.) ranges+=vault(x,y,h,px,t,air,width,board)*trans;
    return ranges;
}

// The shell springs from a series of lit lancets. Distances here are
// measured in units of the hall's half span, positive up from the water.
static inline float3 hall(float3 col,float2 p,float px,float vertical,float eave,float roof,
                          bool roofSolid,bool roseSolid,constant float4* board) {
    float phase=board[0].x, volume=board[0].w;
    float x = abs(p.x), y = p.y;
    if(y>1.13) return col;
    float3 bronze = float3(.612,.317,.174);
    float3 lapis = float3(.036,.151,.175);
    float3 flint = float3(.174,.348,.335);
    float signLight = .66+.39*smoothstep(-.79,.27,p.x);
    bool deck=y<.093 && x<1.024;
    bool lancets=x<=.973 && y>.081 && y<eave;
    if(y<.184 && !deck && !lancets) {
        float u=fract(x*6.7)-.5;
        float arch = length(float2(u*1.08,max(.0,y-.022)*7.1))-.354;
        float3 viaduct=mix(onyx,lapis,.01+.47*y/.13);
        viaduct+=gilt*(.31*filament(arch-.047,.015,px*6.7)+.59*filament(y-.093,.002,px));
        float post = edge(abs(u)-.014,px*6.7);
        float bulb=length(float2(u/6.7,y-.122));
        viaduct += .438*gilt*post;
        col = mix(col,viaduct,max(edge(-arch,px*6.7)*edge(y-.096,px),post*edge(y-.12,px)));
        col += gilt*(.85*silk(bulb,.006)+.19*silk(bulb,.028));
    }
    if(x>1.074) return col;
    if(deck && !lancets) {
        col = mix(onyx,lapis,fract(y*43.));
        col += gilt*.6*filament(fract(y*43.)-.16,.063,px*43.);
    }

    if(lancets && !roofSolid && !roseSolid) {
        float w=13.;
        float c=fract(x*w+.5)-.5;
        float center = (x-c/w);
        float head = .38+.131*center*center-.208*sin(3.53*center)-.027;
        float d=length(float2(c,max(0.,y-head+.041)*w))-.395;
        float amount=saturate((y-.081)/max(.022,head-.081));
        int pane=p.x<0. ? int(x<.633) : 2+int(x>=.633);
        float4 part=board[pane+1];
        float3 tint=lampTint(pane);
        float3 window=mix(float3(.734,.331,.147),milk,silk(amount-.36,.48));
        float response=(.24*part.z+.43*part.w)*(.35+.65*amount);
        window=mix(window,tint,response)+.16*tint*part.w;
        float glint = .64+.18*sin(center*52.+.3)+.23*silk(c,.239);
        float3 walls=mix(lapis*.626,window*glint*(.926-.37*amount),edge(d,px*w));
        walls*=1.-.27*filament(abs(c)-.224,.022,px*w);
        walls*=1.-.28*filament(fract(y*28.)-.5,.024,px*28.);
        walls+=gilt*(.76*filament(d-.031,.021,px*w)+.55*filament(y-.094,.005,px));
        walls+=float3(.239,.086,.041)*silk(y-.136,.052);
        col=walls;
    }
    if(!roseSolid && x<.979 && y>=eave-.012 && y<roof+.021) {
        float v = saturate((y-eave)/max(.01,roof-eave));
        float rib = x*(7.+v*2.)+v*.437;
        float u = fract(rib);
        float sheen = silk(u-.76,.138);
        float3 enamel = mix(onyx,lapis,.49+v*.48);
        // The lanterns leave warm grazing reflections on patinated ribs.
        float3 reflection=float3(0.);
        if(y>.17) {
            int lamp=clamp(int(floor(2.+p.x*1.93)),0,3);
            float4 f=board[lamp+1];
            float x0=(float(lamp)-1.5)*.524;
            float shine=silk(p.x-x0+.043*v,.096)*silk(v-.78,.41);
            reflection=lampTint(lamp)*shine*(.076+.19*f.z+.17*f.w);
        }
        enamel+=reflection;
        enamel += flint*(.081+.41*sheen+.047*cos(v*54.))*signLight;
        enamel += .422*gilt*filament(u-.063,.017,px*9.);
        col = mix(col,enamel,edge(y-roof,px*1.39));
        col += gilt*(.86*filament(y-roof,.004,px*1.39)+.41*filament(y-roof+.019,.002,px*1.39));
        col = mix(col,onyx,filament(y-eave,.012,px));
        col += gilt*(.97*filament(y-eave-.012,.006,px)+.35*filament(y-eave,.004,px));
    }
    // A rose of champagne glass over a fan of pipes and two swept brass ribs.
    float2 v = float2(x,y-.453);
    float2 lens = v*float2(1.,1./vertical)*max(1.,vertical*.752);
    float radius = length(lens);
    float dist = length(float2(x+.115,max(0.,v.y)))-.442;
    if(dist<.045 && y>.093) {
        float3 wall;
        float wheel = radius-.205;
        if(radius>=.23) {
            wall=lapis;
            float key = fract(x*33.+.5)-.5;
            float shaft = smoothstep(.239,.486,abs(key));
            float3 pipes = mix(float3(.708,.369,.169),milk,smoothstep(.28,.496,y)*.79);
            float3 gold = mix(pipes,bronze,shaft*.62+.24)*(.767+.21*signLight);
            float streak=.083+px*16.;
            gold+=milk*.268*silk(key-.146,streak)*(.125/streak);
            gold+=gilt*.094*silk(p.x-.157,.137);
            // At the crown each rank has its own brass fret and
            // sapphire fanlight. A downbeat climbs the sounding pipe.
            int rank=clamp(int(floor((p.x+.332)*6.024)),0,3);
            float4 note=board[rank+1];
            float fan=.707-.213*x-.116*cos(19.*x);
            float node=silk(y-.124-.486*(1.-note.w),.063);
            float3 enamel=lampTint(rank);
            gold+=enamel*(.437*node*note.w+.115*note.z*silk(key,.213));
            if(y>fan-.81*px) {
                float angle=atan2(x,max(.009,y-.536));
                float keel=abs(fract(angle*5.09+.5)-.5);
                float ray=keel*length(float2(x,y-.536))*.196;
                wall=mix(onyx,mix(lapis,enamel,.365),.375+.376*silk(keel-.5,.27));
                wall+=gilt*.65*filament(ray,.0036,px);
                wall+=milk*(.22+.396*note.w)*silk(y-fan-.022,.057);
            }
            wall=mix(wall,gold,edge(y-fan,px));
            wall+=gilt*(.336*filament(y-fan,.0043,1.77*px)+.604*filament(y-fan+.041,.003,1.77*px));
            wall=mix(wall,onyx,.627*silk(y-fan+.021,.012));
            wall*=.794+.102*cos(22.*y-.424);
            wall*=.907+.074*cos(39.*x);
            wall=mix(wall,bronze*.49,filament(abs(key)-.24,.045,px*33.)*silk(y-.157,.045));
            wall+=gilt*.86*filament(y-.109,.006,px);
            wall+=gilt*.84*filament(y-.142,.0032,px);
            float beam=smoothstep(-.004,.061,y-.093)*silk(y-.23,.271);
            wall+=float3(.146,.106,.081)*beam*silk(x-.125,.136);
            wall = mix(wall,onyx,edge(wheel-.032,px));
        } else {
            float angle = atan2(lens.x,lens.y);
            float rose=abs(cos(angle*8.));
            float crownRim=.107+.079*rose;
            float heart=.062+.021*abs(sin(angle*8.));
            // The lead runs around two petal profiles. Convert each radial
            // distance into a perpendicular distance before antialiasing it.
            float innerEdge=(radius-heart)*rsqrt(1.+5.36*rose*rose);
            float outerEdge=(radius-crownRim)*rsqrt(1.+21.6*(1.-rose*rose));
            int voice=int(v.y<0.)*2+int(p.x>0.);
            float3 enamel=lampTint(voice);
            float4 note=board[voice+1];
            float fall=smoothstep(.053,.211,radius);
            float3 glass=mix(float3(.043,.273,.287),milk,.391+.39*rose);
            float3 petals=mix(float3(.661,.278,.129),milk,.442+.439*sin(radius*28.-.725));
            glass=mix(glass,petals,edge(outerEdge,px));
            // Each quadrant is a window into the corresponding voice.
            float3 tint=mix(enamel*.64,milk,.034+.269*note.z+.254*note.w);
            glass=mix(glass,tint,.811-.254*rose);
            glass*=.743+.24*fall+.214*note.w;
            float cut=min(abs(outerEdge),min(abs(wheel),rose*radius*.123));
            glass=mix(glass,dusk,edge(cut-.0038,px));
            glass=mix(glass,dusk*.61,edge(innerEdge,px));
            glass+=gilt*.725*filament(innerEdge,.0033,px);
            glass+=milk*.618*filament(radius-.218,.005,px);
            float2 axis=float2(sin(phase*6.2831853),cos(phase*6.2831853));
            float2 hand=lens*float2(sign(p.x),1.);
            float lead=dot(hand,axis);
            float elbow=dot(hand,float2(-axis.y,axis.x));
            float ray=filament(elbow,.0038,px)*smoothstep(-.017,.013,lead);
            glass+=milk*(.678*ray+.414*silk(elbow,.009)*smoothstep(.015,.067,lead));
            glass+=milk*(.71*silk(radius,.019)+.27*silk(radius,.042));
            float jewel=length(hand-axis*.173);
            glass+=gilt*(silk(jewel,.018)+.47*silk(jewel,.067));
            glass+=enamel*note.w*.419*silk(radius-.115,.067);
            float bead=length(float2(radius-.177,rose*.037));
            glass+=milk*silk(bead,.0037+px*.43)*(.273+.519*note.z);
            glass+=enamel*(.051+.379*note.w)*silk(radius-.193,.009);
            wall=glass;
        }
        wall = mix(wall,onyx,edge(-dist-.023,px));
        wall += gilt*(.86*filament(dist+.024,.005,px)+.97*filament(dist,.0054,px));
        wall += gilt*.5*filament(dist+.054,.0022,px);
        col = mix(col,wall,edge(dist-.011,px));
    }
    // A continuous aureole at the edge of the rose's recess.
    col+=gilt*(.133+volume*.192)*silk(radius,.268)*smoothstep(.089,.143,y);
    if(abs(x-.971)<.059 && y<.807 && y>.087) {
        float u=x-.966;
        float d=abs(u)+.018*smoothstep(.528,.729,y);
        float shaft=edge(y-.714,px);
        col=mix(col,onyx,edge(d-.022,px)*shaft);
        col+=(gilt*.84*filament(d-.012,.0023,px)+milk*.78*filament(u,.0031,px))*shaft;
        float dTip=length(float2(u,(y-.712)/vertical));
        col+=milk*(silk(dTip,.011)+.326*silk(dTip,.029));
    }
    if(x<.096 && y>.863) {
        float2 tip = float2(x,(y-1.021)/vertical);
        float d=length(tip);
        float bar=filament(x,.004,px)*edge(y-1.088,px);
        col=mix(col,bronze,bar);
        col+=gilt*filament(d-.031,.004,px)+milk*(.76*silk(d,.011)+.18*silk(d,.035));
    }
    // Warm sweep over the edge of the bandstand once per phrase.
    float brass = silk(p.x-(phase-.5)*2.,.172)*volume;
    col += gilt*brass*silk(y-.086,.047);
    return col;
}


// The openwork on each enamel globe is visible with its wick extinguished.
// The four emblems read as a compass rose, converging rails, waves and petals.
static inline float emblem(float2 q,int i,float px) {
    float x=abs(q.x), y=q.y;
    float r=length(q);
    float d=1.;
    if(i==0) {
        float a=max(x,abs(y)), b=min(x,abs(y));
        d=min((.345*a+.94*b-.179),abs(r-.361)-.019);
        d=min(d,max(abs(x-abs(y))*.707-.022,r-.378));
        d=max(d,.103-r);
    } else if(i==1) {
        float spread=.176+.304*y;
        float tie=(fract(y*5.84+.284)-.5)/5.84;
        d=max(abs(x-spread)-.028,abs(y)-.423);
        d=min(d,max(max(abs(tie)-.022,x-spread-.078),abs(y)-.407));
    } else if(i==2) {
        float swell = .094*sin(q.x*8.9+.6)+.033*cos(q.x*11.);
        d=max(abs(abs(y-swell-.108)-.113)-.029,x-.397);
        d=min(d,length(q-float2(.096,-.225))-.124);
    } else {
        float a=atan2(q.x,q.y);
        float petal=.31+.125*cos(a*5.);
        d=abs(r-petal)-.029;
        d=min(d,r-.095);
    }
    return edge(d,px);
}

static inline float3 brassWire(float x,float y) {
    float3 wire=mix(float3(.211,.119,.047),gilt,.467+.391*sin(5.12*x+1.36*y));
    return wire+milk*(.511*silk(x+.195,.121)+.321*silk(x-.33,.073));
}

static inline float3 lantern(float3 col,float2 p,int i,float4 part,float t,float px,bool touched) {
    float volume=saturate(part.z), pulse=saturate(part.w);
    float lit=smoothstep(.0,.22,volume);
    float gleam=.16*lit+.59*volume+.25*pulse;
    float3 color=lampTint(i);
    float3 light = mix(color,milk,.08+.35*gleam);
    // Beyond six radii the moving glint contributes less than 2^-36.
    if (p.y<-.041 && abs(p.x)<=max(.036,.00057+.68*px)) {
        // The silk is taut above the crown. A pin of light runs up
        // the thread after an attack, with no drift of the hit centre.
        float u=abs(p.x);
        float strand=filament(u,.00057,px);
        float3 cord=mix(float3(.78,.649,.428),milk,gleam);
        col=mix(col,cord,strand*(touched?.93:.52));
        if(pulse>0.001) {
            float3 trail=light*pulse;
            float spark=silk(p.y+.127+.526*(1.-pulse),.021);
            col+=trail*spark*(.45*silk(u,.006)+.67*strand);
        }
    }
    if(abs(p.y)>.245 || abs(p.x)>.228) return col;
    float2 q=p/(.083+.003*pulse+.004*float(touched));
    float x=abs(q.x);
    float y=q.y;
    px/=.085;
    float r=length(q);
    col*=1.-.47*silk(r,1.22);
    col+=light*(.051+.428*gleam)*silk(r,1.44)*(1.-smoothstep(1.61,2.47,r));
    if (touched) {
        float z=length(q*float2(1.,.746));
        col+=milk*(.52*filament(z-1.196,.009,px)+.14*silk(z-1.196,.071));
    }
    // Pierced bronze crown ring, knotted silk and pleated tassel.
    if(y<-.86 && x<.333) {
        float ring=length(float2(x,y+1.212));
        float3 gold=brassWire(q.x,y);
        col=mix(col,onyx,filament(ring-.122,.045,px));
        col=mix(col,gold,filament(ring-.122,.023,px));
        col+=milk*.55*silk(length(q+float2(.07,1.311)),.029);
    }
    if(y>.91 && y<2.18+px) {
        float swing=.187*sin(t*1.53+1.671*float(i))+.092*sin(t*.71)+.071*pulse;
        float u=q.x-max(y-1.,0.)*swing;
        float strand=filament(u,.017,px)*edge(y-1.834,px);
        float bead=length(float2(u,y-1.349));
        col=mix(col,gilt,strand*.87);
        col=mix(col,onyx,edge(bead-.117,px));
        col=mix(col,mix(color,milk,.51),edge(bead-.088,px));
        col+=milk*silk(length(float2(u+.029,y-1.313)),.03);
        float stroke=abs(u)-.076-.117*(y-1.62);
        float tassel=max(stroke,max(1.60-y,y-2.136+.033*cos(68.*u)));
        float3 silkCord=mix(color*.4,milk,.32+.27*cos(78.*u));
        silkCord+=gilt*.45*silk(y-1.664,.041);
        col=mix(col,silkCord,edge(tassel,px));
        col=mix(col,gilt,edge(length(float2(u,y-1.554))-.074,px));
    }
    if(x>1.108 || abs(y)>1.148) return col;
    float v=abs(y);
    float width;
    if(i==0) width=sqrt(max(.129,1.-.892*v*v));
    else if(i==1) width=.882-.195*v-.74*max(v-.68,0.);
    else if(i==2) width=.938-.484*v*v+.073*y;
    else width=.796+.182*cos(y*3.788)-.146*v;
    float contour=max(x-width,v-1.);
    if(contour<.061) {
        float u=q.x/width;
        float z=sqrt(max(0.,1.-u*u));
        float cells=u*2.215;
        float rib=min(abs(abs(cells)-1.33),abs(abs(cells)-2.018));
        float band=filament(rib,.037,px*2.);
        float bead=abs(fract((y+.073*z)*6.)-.5);
        float wire=filament(bead,.029,px*6.);
        // Silk over ribs, lit from within. A translucent seam is
        // picked up by the high window on the left, not a glossy spot.
        float fold=abs(fract(3.85*u+.5)-.5);
        float transmission=.377+.504*z+.038*cos(12.*u)+.085*cos(3.*y+u);
        transmission*=1.-.073*silk(fold,.086)-.14*silk(v-.76,.106);
        float3 jewel=mix(dusk,color,.287+.507*gleam);
        float3 flame=mix(color,milk,.588+.252*gleam);
        float3 body=mix(jewel,flame,silk(u,.938)*(.413+.676*gleam));
        body*=transmission*(.976+.228*gleam);
        body*=1.-.112*wire-.092*silk(y-.16,.24);
        body+=light*.118*silk(.38*y+u+.416,.149)*silk(v-.577,.266)*gleam;
        body+=color*.192*silk(u+.696,.13);
        body+=milk*.209*silk(u+.76,.051)*silk(y+.29,.56);
        float petal=abs(fract(2.74*u+.5)-.5);
        float damask=filament(v-.854+.183*petal,.009,px)+filament(v-.887+.112*petal,.01,px);
        body+=gilt*.336*damask;
        float glint=silk(v-.816,.024)*silk(petal,.066);
        body+=milk*.392*glint;
        float3 metal=brassWire(q.x,y);
        body=mix(body,metal*.707,band*.82);
        float inset=length(q);
        float3 gem=mix(color,milk,.289+.386*gleam);
        gem=mix(gem,milk,.26*silk(inset,.323));
        gem=mix(gem*.174+dusk*.484,gem,.96*lit+.04);
        body=mix(body,gem*(.98-.14*inset+.046*q.x-.079*q.y),edge(inset-.558,px)*.93);
        float3 bronze=mix(dusk*.46,gilt,.064+.182*silk(q.x-.54*q.y+.216,.237));
        float3 symbol=mix(color*.503+milk*.513,bronze,lit);
        body=mix(body,symbol,emblem(q,i,px*1.17));
        body+=milk*(.124+.13*pulse)*silk(inset-.51,.033)*silk(y+.4,.19);
        body+=.57*light*pulse*silk(inset-.567,.063);
        body=mix(body,metal,filament(inset-.569,.022,px));
        body+=milk*.27*filament(inset-.61,.009,px);
        // Bright edge on the left, cooler reflected edge on the right.
        body=mix(body,onyx,edge(-contour-.033,px));
        body+=mix(gilt,milk,.52)*filament(contour+.044,.014,px)*(.6-.31*u);
        body+=light*.54*filament(contour+.018,.013,px);
        col=mix(col,body*(.687+.313*lit),edge(contour,px));
    }
    if(v>.833) {
        float z=v+.031*q.x*q.x;
        float cap=max(x-.504+.752*(z-.88),abs(z-.991)-.122);
        float3 metal=brassWire(q.x,y);
        float3 lip=metal*(.41+.52*silk(z-.942,.031));
        lip+=gilt*(.49*filament(z-.888,.015,px)+.59*filament(z-1.049,.018,px));
        lip+=milk*.393*silk(z-1.067,.013);
        col=mix(col,onyx,edge(cap-.018,px));
        col=mix(col,lip,edge(cap,px));
        col+=milk*.64*silk(length(float2(q.x+.175,z-.9)),.044);
    }
    return col;
}

// A few luminous seeds carried by the offshore wind. The nearest ones
// are large enough to show a four-point specular glint.
static inline float3 motes(float2 p,float px,float t,float gain) {
    p.x+=.014*sin(t*.709+p.y*6.)+.025*t;
    p.y+=.021*cos(t*.356+p.x*12.)+.014*t;
    float2 id=floor(p*9.);
    float2 seed=hash22(id);
    if(seed.y<.839) return float3(0.);
    float2 d=(fract(p*9.)-.244-.453*seed)/9.;
    float blink=.558+.421*sin(t*(.658+seed.x)+seed.x*87.);
    float r=length(d);
    float mote=.582*silk(r,.00153+px*.362)+.18*silk(r,.008);
    if(seed.y>.973) mote+=.317*crossLight(d,.009,px);
    return mix(gilt,milk,seed.x)*mote*blink*(.71+gain*.314);
}

// Framing reeds move in the opposite direction to their reflected tips.
// Only the two small corners inside the silhouette evaluate the strokes.
static inline float3 reeds(float3 col,float2 uv,float2 metric,float t,float px) {
    float x=min(uv.x,1.-uv.x)*metric.x;
    if(x>.208 || uv.y<.691) return col;
    float side=step(.5,uv.x);
    float y=(.881-uv.y)*metric.y;
    float reach=min(.278,metric.y*.18);
    if(y>reach) return col;
    float wind=.092*sin(t*.973+side*2.47);
    for(int i=0;i<2;++i) {
        float j=float(i);
        float u=x-y*(.38-.52*j)-(.52-j)*y*y*1.21+y*wind;
        float freq=79.-34.*j;
        float id=floor(u*freq);
        float seed=hash12(float2(id*1.891+79.7,j+side*2.+50.249));
        float h=reach*(.42+.562*seed)*saturate(1.-max(0.,id/freq)*6.12);
        if(h<.006) continue;
        float v=saturate(y/h);
        float shift=(seed-.5)*v*v*.48;
        float stroke=(fract(u*freq)-.5+shift)/freq;
        float thickness=(.0021+.0029*j)*(1.-v*v);
        float3 leaf=mix(float3(.035,.131,.151),onyx,.29+.52*j);
        leaf+=float3(.147,.205,.199)*silk(stroke+thickness*.69,.0014);
        leaf+=gilt*.34*silk(stroke+thickness,.00082)*v;
        float mask=edge(abs(stroke)-thickness,px)*edge(y-h,px);
        col=mix(col,leaf,mask);
        if(seed>.78 && y>h*.74) {
            float d=length(float2(stroke,(h*.949-y)*.272));
            col=mix(col,float3(.367,.21,.173),edge(d-.0031,px));
            col+=gilt*silk(length(float2(stroke+.0012,h-y)),.0029)*.91;
        }
    }
    return col;
}

static inline float3 surface(float3 col,float2 point,float waves,float px,float t,float height,
                             float2 metric,constant float4* board) {
    float x=point.x, z=point.y;
    float depth=smoothstep(0.,.393,z);
    float3 velvet=mix(float3(.051,.169,.184),float3(.027,.076,.093),depth);
    float haze=.083+.038*waves;
    col=mix(velvet,col*float3(.926,.842,.92),.643-.42*depth)+haze*float3(.31,.527,.51);
    float crest=waves+.11*sin(57.*z-3.1*x+.56*t);
    float shimmer=.143+.631*smoothstep(.14,.49,abs(crest));
    // Low-angle light breaks into narrow streaks toward the observer.
    float facets=smoothstep(.32,.54,crest)*silk(x+.062*waves,.11+.29*z);
    col+=milk*facets*(.236+.218*depth);
    col+=milk*.063*silk(crest+.207,.041)*silk(z-.15,.104);
    col+=milk*silk(x+.103*waves*z,.059+.102*z)*shimmer*.33;
    // The four moving windows share the same wavefront and depth fade.
    // Bend the silk once per water sample, then apply the four distinct
    // lamp projections along it. Both the footprint and colour stay local.
    float longWave=.051*sin(77.*z+4.*waves+t*.641);
    float bowed=x+waves*(.019+.094*z)+longWave*z;
    float fold=crest+.2*sin(8.*bowed+4.9*z+.276*t);
    float satin=(.24+.76*silk(fold-.327,.134))*silk(z-.28,.103);
    float narrow=1./(.063+.072*z);
    float broad=1./(.146+.196*z);
    #pragma clang loop unroll(full)
    for(int i=0;i<4;i++) {
        float4 lamp=board[i+1];
        float u=(lamp.x-.5)*metric.x;
        float dx=bowed-u;
        float heightFactor=.066+(.657-lamp.y)*height*.214;
        float2 ray=float2((z-heightFactor)/.119,dx*narrow);
        float reflection=exp2(-dot(ray,ray))*(.107+.416*shimmer)*(.15+.86*lamp.z+.47*lamp.w);
        float fringe=satin*exp2(-(dx*broad)*(dx*broad))*(.084*lamp.z+.119*lamp.w);
        col+=lampTint(i)*(fringe+reflection);
    }
    col+=milk*silk(z,.002+px)*.25;
    col+=milk*silk(waves-.389,.067)*silk(z-.137,.091)*.127;
    return col;
}
}

fragment float4 lakePavilionFragment(MeadowVertexOut in [[stage_in]], constant LoomFrame &f [[buffer(0)]],
                                      constant float4 *board [[buffer(1)]]) {
    using namespace pavilion;
    float2 uv=in.uv;
    if(uv.y<.081 || uv.y>.926) return float4(0.,0.,0.,1.);
    float side=min(f.resolution.x,f.resolution.y);
    float2 metric=f.resolution/side;
    float px=1./side;
    float x=(uv.x-.5)*metric.x;
    float h=metric.y;
    float t=f.time;
    float y=uv.y;
    const float horizon=.666;
    float z=(y-horizon)*h;
    scorelight::Air air=scorelight::read(f.climate);
    float waves=0.;
    float3 col=onyx;
    if(z>0.) {
        float inv=1./(.16+z);
        float2 water=float2(x*inv*1.53,-inv*9.12+.515*t);
        // Perspective compresses the second octave to less than one pixel
        // close to the quay. Integrate it out before it bends the light.
        float footprint=9.12*inv*inv*px;
        float fine=1.-smoothstep(.093,.398,footprint);
        float coarse=(gradNoise2D(water)-.5)*1.55;
        waves=coarse*(1.-.44*smoothstep(.21,.654,footprint));
        if(fine>0.) waves+=fine*.53*(gradNoise2D(water*2.43-float2(.23*t,.77*t))-.5);
        waves+=.134*(.36+.64*fine)*sin(673.*z+4.2*x+t+coarse*2.15);
        // Little crests scatter light. Only broad slopes displace the
        // reflection, keeping individual window tracery from strobing.
        float ripple=smoothstep(0.,.043,z)*(.015+.149*z+.019*air.sea);
        float shift=coarse*ripple*(.434+.332*fine);
        x+=shift;
        y=horizon-(z*.823+shift*.636)/h;
    }
    float scale=mix(.426,.547,smoothstep(1.,1.98,metric.x));
    float2 p=float2(x,(horizon-y)*h)/scale;
    float vertical=max(.89,scale/(h*.309));
    p.y*=vertical;
    // Cull the background only under opaque geometry. Keep the
    // anti-aliased lip of the roof open, even in its wider reflection.
    float hallPixel=px*(1.+1.33*smoothstep(.0,.098,z))/scale;
    float span=abs(p.x);
    float eave=0., roof=0.;
    bool roofSolid=false, roseSolid=false, solid=false;
    if(p.y<=1.13 && span<=1.074) {
        // The outer eaves curve up at the tips like the lid of a piano.
        eave=.38+.131*span*span-.208*sin(3.53*span);
        roof=.86-.563*sin(2.64*span)+.149*span+.113*silk(span,.155);
        float2 gate=float2(span+.115,max(0.,p.y-.453));
        float lip=.453-.76*hallPixel;
        roseSolid=p.y>.093 && lip>0. && dot(gate,gate)<lip*lip;
        roofSolid=span<.979 && p.y>=eave-.012 && p.y<roof-1.06*hallPixel;
        solid=(span<1.024 && p.y<.093) || (span<=.973 && p.y<eave) || roseSolid || roofSolid;
    }
    if(!solid) col=fjord(x,y,h,px,t,air,metric.x,board);
    col=hall(col,p,hallPixel,vertical,eave,roof,roofSolid,roseSolid,board);
    if(z>0.) {
        col=surface(col,float2(x,z),waves,px,t,h,metric,board);
        if(air.brook>0.) {
            float threadY=z-.136+.032*sin(4.3*x-t*.64)+.009*waves;
            float crest=filament(threadY,.0017,px)+.39*silk(threadY,.018);
            col+=float3(.154,.632,.599)*crest*air.brook*silk(x,.419);
        }
        col=reeds(col,uv,metric,t,px);
        if(air.rain>0.) col+=float3(.53,.736,.928)*air.rain*.39*scorelight::impact(float2(x,z),t,px);
    }
    if(air.rain>0.) col+=float3(.48,.618,.745)*air.rain*.446*scorelight::rain(uv*metric,t,px);
    float fade=smoothstep(.291,.422,uv.y)*(1.-smoothstep(.694,.841,uv.y));
    if(fade>0.) col+=motes(uv*metric,px,t,board[0].w)*fade*(1.-.836*air.rain);
    float shade=smoothstep(.081,.226,uv.y)*(1.-smoothstep(.724,.933,uv.y));
    col*=shade*(1.-.143*dot(uv-.5,uv-.5));
    // The same eight inlays float just above the moon. They pass behind
    // the four suspension threads and remain clear of the touch targets.
    float2 stave=uv-float2(0.,.013);
    float3 ice=float3(.81,.812,.677);
    col=scorelight::cantabile(col,stave,metric.x/h,px,t,ice,milk,f.light,.91,f.edition.x);
    // SuiteMix spaces four lamps evenly. Intersect the row with their
    // maximum width first, keeping the anti-aliased cord and swinging tassel.
    float first=board[1].x;
    float stepX=max(.001,board[2].x-first);
    float reachX=.230/metric.x;
    int start=max(0,int(ceil((uv.x-first-reachX)/stepX)));
    int end=min(3,int(floor((uv.x-first+reachX)/stepX)));
    for(int i=start;i<=end;i++) {
        float4 part=board[i+1];
        float2 delta=(uv-part.xy)*metric;
        float reach=delta.y<-.245 ? max(.036,.00057+.68*px) : .229;
        if(abs(delta.x)<=reach && delta.y<.246) {
            col=lantern(col,delta,i,part,t,px,int(board[0].z)==i);
        }
    }
    col*=smoothstep(.081,.191,uv.y)*(1.-smoothstep(.776,.926,uv.y));
    col=col/(1.+max(0.,col-.86)*.88);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
