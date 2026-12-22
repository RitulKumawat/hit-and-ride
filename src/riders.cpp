// Who is in the race, on what, and against what traffic. All names are made up.
#include "race.h"
const std::vector<BikeSpec>& bikeList(){
    static const std::vector<BikeSpec> L={ {"naked","VANDAL 900","Street triple",9.5f,452,.00160f,10.5f,.93f} };
    return L;
}
const std::vector<Who>& riderList(){       // skill 0..1, temper 0..1, what he brings along, colours of the bike, the leathers and the stripes
    static const std::vector<Who> L={
        {"YOU",      1,   0,   FIST, v3(.50f,.016f,.012f), v3(.42f,.012f,.010f), v3(.62f,.60f,.57f)},
        {"SPARROW",  .98f,.25f,FIST, v3(.022f,.075f,.33f), v3(.016f,.060f,.27f), v3(.66f,.66f,.68f)},
        {"DIESEL",   .72f,.85f,BAT,  v3(.045f,.045f,.05f), v3(.075f,.075f,.08f), v3(.62f,.30f,.02f)},
        {"MAUD",     .90f,.60f,FIST, v3(.62f,.33f,.010f),  v3(.55f,.30f,.012f),  v3(.03f,.03f,.03f)},
        {"NAILS",    .58f,1.0f,CHAIN,v3(.022f,.135f,.045f), v3(.020f,.105f,.035f), v3(.52f,.50f,.10f)},
        {"KORD",     .82f,.45f,FIST, v3(.105f,.016f,.17f),  v3(.085f,.012f,.14f),  v3(.62f,.60f,.62f)},
        {"OLD PETE", .45f,.70f,FIST, v3(.60f,.58f,.54f),   v3(.50f,.48f,.44f),   v3(.38f,.03f,.02f)},
        {"JINX",     .66f,.55f,FIST, v3(.60f,.10f,.010f),  v3(.52f,.090f,.012f), v3(.05f,.05f,.06f)},
        {"POLICE",   1,   1,   BATON,v3(.66f,.67f,.70f),   v3(.018f,.030f,.075f),v3(.70f,.68f,.10f)},
    };
    return L;
}
int carsOn(const TrackDef&d){ static const int n[4]={34,28,26,32}; return n[d.biome&3]; }
const std::vector<CarSpec>& carList(){
    static const std::vector<CarSpec> L={ {"sedan",4.75f,1.80f,1.42f,5,15}, {"wagon",5.25f,1.90f,1.45f,4,7}, {"compact",3.95f,1.68f,1.42f,4,13}, {"pickup",4.70f,1.80f,1.62f,4,7}, {"boxtruck",6.60f,2.20f,2.70f,2,15},
        {"taxi",5.05f,1.80f,1.55f,7,8}, {"citybus",9.95f,2.54f,2.55f,2,8}, {"schoolbus",9.30f,2.50f,2.80f,1,3}, {"postvan",6.10f,2.00f,2.10f,2,13}, {"towtruck",7.30f,2.40f,2.50f,2,6} };
    return L;
}
