// Who is in the race, on what, and against what traffic. All names are made up.
#include "race.h"
const std::vector<BikeSpec>& bikeList(){
    static const std::vector<BikeSpec> L={      // model, engine | pull, power, drag, brakes, lean | quick, tough, soft ground | lamps | grips, hips, feet, back, toes
        {"naked","BACKTALK 900","Street triple","Does everything well and nothing politely.",0,0, 9.5f,452,.00160f,10.5f,.93f, 1,1,1, {0,.920f,.635f},{0,.897f,-.862f}, {}},
        {"sport","ICEPICK 1000","Superbike","Fastest thing here. Hates corners taken late, and grass.",1,1, 10.4f,640,.00132f,11.3f,.97f, .88f,.84f,1.35f, {.105f,.742f,.800f},{0,.917f,-.802f}, {{31,94.5f,38.5f},{0,92,-34},{25,43,-33},.62f,-.42f}},
        {"cruiser","HEARSE 1800","V-twin cruiser","Slow to turn and very hard to knock over.",2,2, 8.2f,330,.00200f,9.0f,.84f, .80f,1.60f,1.10f, {0,.856f,.560f},{0,.625f,-1.075f}, {{31,95.5f,29},{0,77.5f,-44},{25,28.5f,15},.27f,.30f}},
        {"scrambler","SCAPEGOAT 700","Scrambler","The grass is a shortcut.",3,3, 9.0f,385,.00196f,9.8f,.90f, 1.12f,1.05f,.30f, {0,.871f,.567f},{0,.846f,-.682f}, {{32.5f,106,26},{0,96,-30},{24,37.5f,-29},.22f,-.42f}},
        {"nineteen","NINETEEN 500","Single cylinder","Weighs nothing. Turns like a thought.",4,4, 8.8f,365,.00182f,9.8f,1.00f, 1.28f,.90f,.95f, {0,.879f,.588f},{0,.665f,-.763f}, {{31,103,22},{0,88.5f,-33},{23,36,-21},.27f,-.42f}},
        {"patrol","PATROL","",  "",2,2, 9.5f,452,.00160f,10.5f,.93f, 1,1,1, {0,.856f,.560f},{0,.625f,-1.075f}, {{31,95.5f,29},{0,77.5f,-44},{25,28.5f,15},.27f,.30f}},
    };
    return L;
}
void seatJoints(const Seat&s,float3*o){
    const float a=s.fwd+.16f, ca=cosf(a), sa=sinf(a); auto P=[](float x,float y,float z){ return simd_make_float3(x,y,z); }; float3 hip=P(0,s.hip.y*.01f,s.hip.z*.01f), neck=hip+P(0,ca,sa)*.485f; o[0]=hip; o[1]=neck; o[2]=neck+P(0,.150f,.071f);
    auto bend=[](float3 S,float3 T,float a,float c,float3 pole){ float3 d=T-S; float L=std::max(1e-4f,simd_length(d)), m=(a+c)*.999f; if(L>m){ d*=m/L; L=m; } float3 u=d/L; float k=(a*a+L*L-c*c)/(2*L), h=sqrtf(std::max(0.f,a*a-k*k)); float3 p=pole-u*simd_dot(pole,u); return S+u*k+simd_normalize(p)*h; };
    for(int i=0;i<2;i++){ float x=i?1:-1; o[3+i]=neck+P(x*.187f,-.040f,-.019f); o[7+i]=P(x*(s.grip.x*.01f+.01f),s.grip.y*.01f+.034f,s.grip.z*.01f-.06f); o[5+i]=bend(o[3+i],o[7+i],.255f,.235f,P(x*.62f,-.80f,-.30f)); o[9+i]=hip+P(x*.081f,-.035f,.010f); o[13+i]=P(x*s.peg.x*.01f,s.peg.y*.01f,s.peg.z*.01f); o[11+i]=bend(o[9+i],o[13+i],.427f,.421f,P(x*.30f,.35f,1)); } }
const std::vector<Who>& riderList(){       // skill 0..1, temper 0..1, what he brings along, his bike, colours of the bike, the leathers and the stripes, what is written on his back
    static const std::vector<Who> L={
        {"YOU",      1,   0,   FIST, 0, v3(.50f,.016f,.012f), v3(.42f,.012f,.010f), v3(.62f,.60f,.57f), "RITUL","11"},
        {"SPARROW",  .98f,.25f,FIST, 1, v3(.022f,.075f,.33f), v3(.016f,.060f,.27f), v3(.66f,.66f,.68f), "SPARROW","7"},
        {"DIESEL",   .72f,.85f,BAT,  2, v3(.045f,.045f,.05f), v3(.075f,.075f,.08f), v3(.62f,.30f,.02f), "DIESEL","88"},
        {"MAUD",     .90f,.60f,FIST, 0, v3(.62f,.33f,.010f),  v3(.55f,.30f,.012f),  v3(.03f,.03f,.03f), "MAUD","13"},
        {"NAILS",    .58f,1.0f,CHAIN,3, v3(.022f,.135f,.045f), v3(.020f,.105f,.035f), v3(.52f,.50f,.10f), "NAILS","66"},
        {"KORD",     .82f,.45f,FIST, 1, v3(.105f,.016f,.17f),  v3(.085f,.012f,.14f),  v3(.62f,.60f,.62f), "KORD","21"},
        {"OLD PETE", .45f,.70f,FIST, 2, v3(.60f,.58f,.54f),   v3(.50f,.48f,.44f),   v3(.38f,.03f,.02f), "OLD PETE","3"},
        {"JINX",     .66f,.55f,FIST, 4, v3(.60f,.10f,.010f),  v3(.52f,.090f,.012f), v3(.05f,.05f,.06f), "JINX","99"},
        {"POLICE",   1,   1,   BATON,5, v3(.66f,.67f,.70f),   v3(.018f,.030f,.075f),v3(.70f,.68f,.10f), "POLICE",""},
    };
    return L;
}
int carsOn(const TrackDef&d){ static const int n[4]={34,28,26,32}; return n[d.biome&3]; }
const std::vector<CarSpec>& carList(){
    static const std::vector<CarSpec> L={ {"sedan",4.75f,1.80f,1.42f,5,15}, {"wagon",5.25f,1.90f,1.45f,4,7}, {"compact",3.95f,1.68f,1.42f,4,13}, {"pickup",4.70f,1.80f,1.62f,4,7}, {"boxtruck",6.60f,2.20f,2.70f,2,15},
        {"taxi",5.05f,1.80f,1.55f,7,8}, {"citybus",9.95f,2.54f,2.55f,2,8}, {"schoolbus",9.30f,2.50f,2.80f,1,3}, {"postvan",6.10f,2.00f,2.10f,2,13}, {"towtruck",7.30f,2.40f,2.50f,2,6} };
    return L;
}
// the colours the player can choose from: bike, leathers, stripes
const std::vector<Paint>& paintList(){
    static const std::vector<Paint> L={ {"RED",v3(.50f,.016f,.012f),v3(.42f,.012f,.010f),v3(.62f,.60f,.57f)}, {"ORANGE",v3(.82f,.115f,.006f),v3(.70f,.095f,.006f),v3(.03f,.03f,.03f)}, {"YELLOW",v3(.70f,.42f,.012f),v3(.60f,.36f,.012f),v3(.03f,.03f,.03f)}, {"GREEN",v3(.035f,.17f,.050f),v3(.030f,.13f,.040f),v3(.62f,.60f,.50f)},
        {"BLUE",v3(.015f,.095f,.42f),v3(.012f,.075f,.34f),v3(.66f,.66f,.68f)}, {"PURPLE",v3(.13f,.018f,.22f),v3(.105f,.014f,.18f),v3(.62f,.60f,.62f)}, {"WHITE",v3(.64f,.63f,.60f),v3(.54f,.53f,.50f),v3(.50f,.020f,.014f)}, {"BLACK",v3(.013f,.013f,.015f),v3(.026f,.026f,.029f),v3(.78f,.10f,.006f)} };
    return L; }
int paintOf(int bike){ static const int d[5]={0,6,7,3,1}; return bike>=0&&bike<5?d[bike]:0; }
