// Lake Pavilion. Fold the sight line at the distant quay so a second
// render pass is never needed for the reflection.
namespace pavilion {
constant float3 gilt = float3(.921,.721,.429);
constant float3 milk = float3(1.,.944,.779);
constant float3 dusk = float3(.047,.108,.131);
constant float3 onyx = float3(.014,.048,.067);

static inline float edge(float d,float px) {
    return 1.-smoothstep(-.59*px,.66*px,d);
}

static inline float crossLight(float2 p,float arm,float px) {
    float2 v = abs(p);
    return silk(min(v.x,v.y),px*.53+.00046)*silk(max(v.x,v.y),arm);
}

static inline float3 vault(float x,float y,float h,float px,float t,scorelight::Air air) {
    float3 horizon = float3(.965,.652,.421);
    float3 blue = float3(.276,.451,.493);
    float storm = .54*air.storm+.28*air.rain;
    float3 col = mix(float3(.018,.053,.082),float3(.063,.182,.233),smoothstep(.094,.33,y));
    col = mix(col,blue,smoothstep(.25,.51,y));
    col = mix(col,horizon,smoothstep(.406,.612,y+.016*sin(x*4.)));
    col += float3(.171,.121,.083)*silk(y-.485,.05);
    col = mix(col,col*float3(.72,.63,.79),storm);

    if (y<.547) {
        float2 grid = float2(x,y*h)*15.;
        float2 seed = hash22(floor(grid));
        float2 d = (fract(grid)-.187-.626*seed)/15.;
        float lit = silk(length(d),.00083+.39*px);
        if (seed.x>.89) lit+=.69*crossLight(d,.0058,px)+.16*silk(length(d),.009);
        float flicker=.62+.28*sin(seed.x*47.+t*(.52+seed.y));
        col += mix(milk,float3(.51,.81,1.),seed.y)*(lit*flicker*seed.x*(1.-smoothstep(.27,.466,y)));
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
            col = mix(col,mix(float3(.176,.298,.339),milk,crescent),phase);
            col += halo*(.22*silk(r-radius,.009)*crescent+.064*silk(r-radius*1.42,.00052+.31*px));
        }
    }

    if(y>.255 && y<.60) {
        // Ribbon clouds. Wind pulls the top of each sheet ahead of its base.
        float2 q = float2(x*3.-(.034+air.wind*.025)*t,y*18.+.45*sin(x*4.8));
        float veil = fbm3(q*float2(1.,1.71));
        float lace = smoothstep(.52,.77,veil);
        float fold = silk(veil-.589,.048);
        float sunlit = silk(y-.445,.128)*smoothstep(.256,.323,y)*(1.-smoothstep(.511,.598,y));
        float3 cloud = mix(float3(.361,.476,.52),float3(.963,.738,.542),sunlit);
        col = mix(col,cloud,(.368*lace+.147*fold)*sunlit);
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
                float k = (.24+.59*cos(t*2.16-j*4.6))*u-.68*u*u;
                col = mix(col,onyx,filament(p.y-w*k,.00115,px)*(1.-smoothstep(.62,1.,u))*.82);
            }
        }
    }
    return col;
}

static inline float3 fjord(float3 col,float x,float y,float h,float px,float t) {
    if(y<.184) return col;
    float x0 = abs(x);
    float facets=fbm2(float2(x*16.-1.24*y,4.76*y-2.2*x0));
    float3 mist = float3(.779,.592,.442);
    for(int i=0;i<3;++i) {
        float j=float(i);
        float u=x*3.17+j*7.54;
        float n=fbm3(float2(u,1.7+j));
        float peak = .212*x0/(.38+x0);
        float v=y-.465-.074*j+peak*.49+.184*(n-.5)+.036*sin(9.*x+3.*j);
        if(v<-.042) continue;
        float3 base = mix(float3(.326,.451,.486),dusk,j*.431);
        float shade = .524+.22*sin(u*14.+7.*n+17.*y)+.31*facets;
        float3 rock = mix(base*.51,base*1.03,shade);
        float light=silk(x+.14*j-.28,.13+.087*j);
        rock+=mist*.095*light*silk(v,.082);
        float wisp=gradNoise2D(float2(u*.78+.021*t,y*46.+j));
        float bank=silk(v-.056,.063)*(.48+.52*wisp)*(.51-.157*j);
        rock=mix(rock,mist,bank*.74);
        v+=.028*(gradNoise2D(float2(u*8.5,j))-.5);
        rock = mix(rock,mist,smoothstep(.007,.144,v)*(.63-.237*j));
        // Needles taper toward the ridgeline, with a scattering of dark
        // trees on the nearer bank. Keep the individual clumps in scale.
        if(i>0 && v<.057) {
            float cell=x*(i==1?251.:167.);
            float seed=hash12(float2(floor(cell),j));
            float slope=1.-abs(fract(cell)-.5)*1.92;
            float needles=slope*(.14+.86*seed)*(i==1?.0117:.023);
            float forest=edge(-v*h-needles,px);
            col=mix(col,rock*.874,forest);
        }
        col = mix(col,rock,edge(-v+facets*.027-.012,px/h));
        if(i==2 && v>.004) {
            // A string of warm windows in the lakeside village.
            float2 id = float2(x*118.,(y+.019*sin(12.*x))*h*97.);
            float2 seed = hash22(floor(id));
            float2 local=fract(id)-.5;
            float glow = silk(local.x,.166)*silk(local.y,.112);
            float lights = smoothstep(.767,.96,seed.x)*(.87+.13*sin(97.*seed.y+t));
            col += mix(gilt,milk,seed.x)*lights*(glow+silk(length(local),.365)*.262);
        }
    }
    return col;
}

// Keep the glass, its reflected patch of light and its bank of
// windows in tune as the four instruments fade in or out.
static inline float3 lampTint(int i) {
    if(i==0) return float3(.366,.787,.681);
    if(i==1) return float3(.952,.611,.236);
    if(i==2) return float3(.492,.655,.873);
    return float3(.873,.446,.352);
}

// The shell springs from a series of lit lancets. Distances here are
// measured in units of the hall's half span, positive up from the water.
static inline float3 hall(float3 col,float2 p,float px,float vertical,constant float4* board) {
    float phase=board[0].x, volume=board[0].w;
    float x = abs(p.x), y = p.y;
    if(y>1.13) return col;
    float3 bronze = float3(.612,.317,.174);
    float3 lapis = float3(.036,.151,.175);
    float3 flint = float3(.174,.348,.335);
    float signLight = .66+.39*smoothstep(-.79,.27,p.x);
    if(y<.184) {
        float u=fract(x*6.7)-.5;
        float arch = length(float2(u*1.08,y*6.28))-.354;
        float3 viaduct=mix(onyx,lapis,.01+.47*y/.13);
        viaduct+=gilt*(.31*filament(arch-.047,.015,px*6.7)+.59*filament(y-.093,.002,px));
        float post = edge(abs(u)-.014,px*6.7);
        float bulb=length(float2(u/6.7,y-.122));
        viaduct += .438*gilt*post;
        col = mix(col,viaduct,max(edge(-arch,px*6.7)*edge(y-.096,px),post*edge(y-.12,px)));
        col += gilt*(.85*silk(bulb,.006)+.19*silk(bulb,.028));
    }
    if(x>1.074) return col;
    if(y<.093 && x<1.024) {
        col = mix(onyx,lapis,fract(y*43.));
        col += gilt*.6*filament(fract(y*43.)-.16,.063,px*43.);
    }

    // The outer eaves curve up at the tips like the lid of a piano.
    float eave = .38+.131*x*x-.208*sin(3.53*x);
    float roof = .86-.563*sin(2.64*x)+.149*x;
    float crown = .113*silk(x,.155);
    roof += crown;
    if(x<=.973 && y>.081 && y<eave) {
        float w=13.;
        float c=fract(x*w+.5)-.5;
        float center = (x-c/w);
        float head = .38+.131*center*center-.208*sin(3.53*center)-.027;
        float d=max(abs(c)-.395,length(float2(c,max(0.,y-head+.041)*w))-.395);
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
    if(x<.979 && y>=eave-.012 && y<roof+.021) {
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
        float3 wall = lapis;
        float angle = atan2(lens.x,lens.y);
        float rose=abs(cos(angle*8.));
        float wheel = radius-.205;
        float crownRim=.107+.079*rose;
        float heart=.062+.021*abs(sin(angle*8.));
        float key = fract(x*33.+.5)-.5;
        float shaft = smoothstep(.33,.46,abs(key));
        float3 pipes = mix(float3(.708,.369,.169),milk,smoothstep(.28,.496,y)*.79);
        float3 gold = mix(pipes,bronze,shaft*.62+.24)*(.767+.21*signLight);
        gold += .33*milk*silk(key-.198,.074);
        float fan=.707-.213*x-.116*cos(19.*x);
        wall=mix(wall,gold,edge(y-fan,px));
        wall*=.81+.11*cos(42.*y);
        wall*=.894+.106*cos(68.*x);
        wall=mix(wall,bronze*.49,filament(abs(key)-.24,.045,px*33.)*silk(y-.157,.045));
        wall+=gilt*.86*filament(y-.109,.006,px);
        wall+=gilt*.84*filament(y-.142,.0032,px);
        float beam=smoothstep(-.004,.061,y-.093)*silk(y-.23,.271);
        wall+=float3(.146,.106,.081)*beam*silk(x-.125,.136);
        wall = mix(wall,onyx,edge(wheel-.032,px));
        if(radius<.23) {
            float3 glass=mix(float3(.075,.402,.462),milk,.32+.465*rose);
            float3 petals=mix(float3(.632,.347,.189),milk,.48+.528*sin(radius*28.-.725));
            glass=mix(glass,petals,edge(radius-crownRim,px));
            float cut=min(abs(radius-crownRim),min(abs(wheel),rose*radius*.123));
            glass=mix(glass,dusk,edge(cut-.0043,px));
            glass=mix(glass,dusk*.6,edge(radius-heart,px));
            glass+=gilt*.98*filament(radius-heart,.0037,px);
            glass+=milk*.74*filament(radius-.218,.005,px);
            float2 axis=float2(sin(phase*6.2831853),cos(phase*6.2831853));
            float2 hand=lens*float2(sign(p.x),1.);
            float lead=dot(hand,axis);
            float elbow=dot(hand,float2(-axis.y,axis.x));
            float ray=filament(elbow,.0038,px)*smoothstep(-.017,.013,lead);
            glass+=milk*(.678*ray+.414*silk(elbow,.009)*smoothstep(.015,.067,lead));
            glass+=milk*(.71*silk(radius,.019)+.27*silk(radius,.042));
            float jewel=length(hand-axis*.173);
            glass+=gilt*(silk(jewel,.018)+.47*silk(jewel,.067));
            int voice=int(v.y<0.)*2+int(p.x>0.);
            glass+=lampTint(voice)*board[voice+1].w*.35*silk(radius-.115,.067);
            wall=glass;
        }
        wall = mix(wall,onyx,edge(-dist-.023,px));
        wall += gilt*(.86*filament(dist+.024,.005,px)+.97*filament(dist,.0054,px));
        wall += gilt*.5*filament(dist+.054,.0022,px);
        col = mix(col,wall,edge(dist-.011,px));
        col+=gilt*(.16+volume*.24)*silk(radius,.23);
    }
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
    float3 wire=mix(float3(.195,.112,.061),gilt,.42+.42*sin(8.1*x+1.46*y));
    return wire+milk*(.57*silk(x+.195,.082)+.327*silk(x-.33,.039));
}

static inline float3 lantern(float3 col,float2 p,int i,float4 part,float t,float px,bool touched) {
    float volume=saturate(part.z), pulse=saturate(part.w);
    float lit=smoothstep(.0,.22,volume);
    float gleam=.16*lit+.59*volume+.25*pulse;
    float3 color=lampTint(i);
    float3 light = mix(color,milk,.08+.35*gleam);
    if (p.y<-.041) {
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
    if(y>.91) {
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
        float wire=filament(bead,.024,px*6.);
        // Silk over ribs, lit from within. A translucent seam is
        // picked up by the high window on the left, not a glossy spot.
        float fold=abs(fract(3.85*u+.5)-.5);
        float transmission=.41+.47*z+.041*cos(12.*u)+.076*cos(3.*y+u);
        transmission*=1.-.073*silk(fold,.086)-.14*silk(v-.76,.106);
        float3 jewel=mix(dusk,color,.287+.507*gleam);
        float3 flame=mix(color,milk,.588+.252*gleam);
        float3 body=mix(jewel,flame,silk(u,.938)*(.413+.676*gleam));
        body*=transmission*(.976+.228*gleam);
        body*=1.-.16*wire-.086*silk(y-.16,.24);
        body+=color*.192*silk(u+.696,.13);
        body+=milk*.209*silk(u+.76,.051)*silk(y+.29,.56);
        float petal=abs(fract(2.74*u+.5)-.5);
        float damask=filament(v-.854+.183*petal,.009,px)+filament(v-.887+.112*petal,.01,px);
        body+=gilt*.492*damask;
        float glint=silk(v-.816,.024)*silk(petal,.066);
        body+=milk*.82*glint;
        float3 metal=brassWire(q.x,y);
        body=mix(body,metal*.707,band*.82);
        float inset=length(q);
        float3 gem=mix(color,milk,.289+.386*gleam);
        gem=mix(gem,milk,.26*silk(inset,.323));
        gem=mix(gem*.174+dusk*.484,gem,.96*lit+.04);
        body=mix(body,gem*(.98-.14*inset+.046*q.x-.079*q.y),edge(inset-.558,px)*.93);
        float3 symbol=mix(color*.503+milk*.537,mix(onyx,color*.141,.367),lit);
        body=mix(body,symbol,emblem(q,i,px));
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
    if(seed.y<.659) return float3(0.);
    float2 d=(fract(p*9.)-.244-.453*seed)/9.;
    float blink=.558+.421*sin(t*(.658+seed.x)+seed.x*87.);
    float r=length(d);
    float mote=silk(r,.00122+px*.347)+.24*silk(r,.008);
    if(seed.y>.958) mote+=.42*crossLight(d,.009,px);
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
    // The four moving windows of light have broader reflections toward shore.
    float longWave=.051*sin(77.*z+4.*waves+t*.641);
    for(int i=0;i<4;i++) {
        float4 lamp=board[i+1];
        float u=(lamp.x-.5)*metric.x;
        float dx=x-u+waves*(.019+.094*z)+longWave*z;
        float heightFactor=.066+(.657-lamp.y)*height*.214;
        float reflection=silk(z-heightFactor,.119)*silk(dx,.063+.072*z);
        col+=lampTint(i)*reflection*(.107+.416*shimmer)*(.15+.86*lamp.z+.47*lamp.w);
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
    // The solid footing and lancets completely replace the far shore.
    if(abs(p.x)>.969 || p.y>.158) {
        col=vault(x,y,h,px,t,air);
        col=fjord(col,x,y,h,px,t);
    }
    float hallPixel=px*(1.+.93*smoothstep(.0,.08,z));
    col=hall(col,p,hallPixel/scale,vertical,board);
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
    for(int i=0;i<4;i++) {
        float4 part=board[i+1];
        float2 delta=(uv-part.xy)*metric;
        if(abs(delta.x)<.229 && delta.y<.246) {
            col=lantern(col,delta,i,part,t,px,int(board[0].z)==i);
        }
    }
    col*=smoothstep(.081,.191,uv.y)*(1.-smoothstep(.776,.926,uv.y));
    col=col/(1.+max(0.,col-.86)*.88);
    return float4(saturate(col+triangularIGN(in.position.xy)),1.);
}
