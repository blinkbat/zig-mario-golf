/// Vertex texcoord.x is how far the wind moves a point. texcoord.y is a `gfx.Role`.
const swell = @import("drape.zig").swell;
const sway = std.fmt.comptimePrint("#define SWELL_RATE {d}\n#define SWELL_QUICKEN {d}\n#define SWELL_DRIFT {d}\n", .{ swell.rate, swell.quicken, swell.drift }) ++
    \\uniform float time;
    \\uniform vec3 breeze;
    \\vec3 gust(vec3 world){
    \\  float speed = length(breeze);
    \\  vec3 along = breeze/max(speed, 0.1);
    \\  vec3 across = vec3(-along.z, 0.0, along.x);
    \\  float a = time*(SWELL_RATE + SWELL_QUICKEN*speed) - dot(world,along)*SWELL_DRIFT;
    \\  float flutter = 2.3*a + dot(world, across)*0.28;
    \\  return min(speed/6.0,1.25)*(along*(0.46 + 0.72*sin(a) + 0.26*sin(flutter)) + across*0.23*cos(flutter));
    \\}
;

const skin = "#version 330\n" ++ tags("ROLE_", Role) ++ std.fmt.comptimePrint("#define PENNANT {d}\n#define SPANS {d}\n", .{ pennant_length, @import("drape.zig").spans }) ++ sway ++
    \\
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform vec4 hem;
    \\uniform vec3 edges[2*(SPANS+1)];
    \\vec3 ribbon(vec3 p, inout vec3 normal){
    \\  float row = clamp(p.y,0.0,1.0)*float(SPANS);
    \\  int i = min(SPANS-1,int(row));
    \\  float t = row - float(i);
    \\  int a = max(0,2*i-2), b = 2*i, c = b+2, d = min(2*SPANS,c+2);
    \\  vec3 start = 0.5*(edges[b]+edges[b+1]), end = 0.5*(edges[c]+edges[c+1]);
    \\  vec3 m0 = 0.25*(edges[c]+edges[c+1]-edges[a]-edges[a+1]);
    \\  vec3 m1 = 0.25*(edges[d]+edges[d+1]-edges[b]-edges[b+1]);
    \\  vec3 mid = mix(start,end,t*t*(3.0-2.0*t)) + t*(1.0-t)*mix(m0,-m1,t);
    \\  vec3 y = normalize(6.0*t*(1.0-t)*(end-start)+(1.0-t)*(1.0-3.0*t)*m0+t*(3.0*t-2.0)*m1);
    \\  vec3 width = mix(edges[b+1]-edges[b],edges[c+1]-edges[c],t);
    \\  vec3 x = normalize(cross(y,width)), z = cross(x,y);
    \\  normal = mat3(x,y,z)*normal;
    \\  return mid + (p.x*x + p.z*z)*(length(width)/0.22);
    \\}
    \\vec3 dressed(inout vec3 normal){
    \\  vec3 p = vertexPosition;
    \\  if (int(vertexTexCoord.y + 0.5) == ROLE_SCARF) return ribbon(p,normal);
    \\  if (int(vertexTexCoord.y + 0.5) == ROLE_FLAME){
    \\    float h = vertexTexCoord.x;
    \\    float rise = 5.7*time - 8.0*h + 4.0*p.x;
    \\    float gust = sin(3.6*time + 6.0*p.x) + 0.46*sin(7.8*time - 8.0*p.x);
    \\    p.x += h*(0.126*sin(rise) + 0.047*sin(1.6*rise + p.z*11.0));
    \\    p.y += h*(0.134*gust + 0.024*sin(rise));
    \\    return p;
    \\  }
    \\  if (int(vertexTexCoord.y + 0.5) == ROLE_PENNANT){
    \\    float speed = length(breeze);
    \\    float u = p.x/PENNANT;
    \\    float pull = 1.0-exp(-speed/4.5);
    \\    float a = time*(1.65+speed*0.28) - 7.6*u;
    \\    float b = 1.56*a + 3.2*p.y;
    \\    float drop = 1.32 * (1.0-pull);
    \\    float angle = drop * (0.44+0.74*u);
    \\    float sag = 0.06*pull*sin(a+1.3);
    \\    float wave = 0.06+0.19*pull;
    \\    float billow = wave*sin(a) + 0.066*sin(b);
    \\    float dy = (sag - 7.6*u*0.06*pull*cos(a+1.3))/PENNANT;
    \\    float dz = (billow - 7.6*u*(wave*cos(a) + 1.56*0.066*cos(b)))/PENNANT;
    \\    float fold = u*3.2*0.066*cos(b);
    \\    float halfArc = 0.37*drop*u;
    \\    float chord = p.x*(halfArc > 0.001 ? sin(halfArc)/halfArc : 1.0);
    \\    p.x = chord*cos(angle-halfArc);
    \\    p.y += u*sag - chord*sin(angle-halfArc);
    \\    p.z += u*billow;
    \\    normal = normal.z*vec3((dy-sin(angle))*fold-dz,-fold*cos(angle),cos(angle));
    \\    return p;
    \\  }
    \\  if (any(notEqual(hem,vec4(0.0)))) {
    \\    float t = clamp((0.105-p.y)/0.345,0.0,1.0);
    \\    float weight = t*t*(3.0-2.0*t);
    \\    float slope = 6.0*t*(1.0-t)/0.345;
    \\    float lift = 0.58*max(0.0,hem.w-0.06);
    \\    vec2 push = hem.xy + hem.zw*p.xz;
    \\    p.xz += weight*push;
    \\    p.y += weight*lift;
    \\    normal.xz /= 1.0 + weight*hem.zw;
    \\    normal.y = (normal.y + dot(normal.xz,push)*slope)/(1.0-lift*slope);
    \\  }
    \\  if (vertexTexCoord.x > 0.0) {
    \\    mat3 basis = mat3(matModel);
    \\    vec3 w = (matModel*vec4(p, 1.0)).xyz;
    \\    vec3 push = gust(w)*vertexTexCoord.x*length(basis[1]);
    \\    vec3 scale2 = vec3(dot(basis[0],basis[0]), dot(basis[1],basis[1]), dot(basis[2],basis[2]));
    \\    p += (transpose(basis)*push)/max(scale2, vec3(1e-10));
    \\  }
    \\  return p;
    \\}
;
pub const depth_vs: [:0]const u8 = skin ++
    \\
    \\void main(){ vec3 n = vec3(0.0); gl_Position = mvp*vec4(dressed(n), 1.0); }
;
pub const depth_fs: [:0]const u8 =
    \\#version 330
    \\out vec4 c;
    \\void main(){ c = vec4(1.0); }
;

pub const scene_vs: [:0]const u8 = skin ++
    \\
    \\in vec3 vertexNormal;
    \\in vec4 vertexColor;
    \\out vec3 pos;
    \\out vec3 weave;
    \\out vec3 nrm;
    \\out vec4 col;
    \\flat out int role;
    \\void main(){
    \\  vec3 normal = vertexNormal;
    \\  vec3 p = dressed(normal);
    \\  // Inverse transpose for orthogonal axes of unequal length (sleeves, boots, bills).
    \\  mat3 basis = mat3(matModel);
    \\  vec3 scale2 = vec3(dot(basis[0],basis[0]), dot(basis[1],basis[1]), dot(basis[2],basis[2]));
    \\  pos = (matModel*vec4(p, 1.0)).xyz;
    \\  role = int(vertexTexCoord.y + 0.5);
    \\  weave = role == ROLE_PENNANT ? vertexPosition : vertexPosition*sqrt(scale2);
    \\  nrm = normalize(basis*(normal/max(scale2, vec3(1e-10))));
    \\  col = vertexColor;
    \\  gl_Position = mvp*vec4(p, 1.0);
    \\}
;

const noise =
    \\#version 330
    \\uniform float time;
    \\out vec4 outColor;
    \\float hash(vec2 p){ p = fract(p*vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x*p.y); }
    \\float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0 - 2.0*f);
    \\  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
    \\float fbm(vec2 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++){ s += a*vnoise(p); p = p*2.07 + vec2(19.7, 7.3); a *= 0.5; } return s; }
    \\
;

const std = @import("std");
const ground = @import("ground.zig");
const Role = @import("gfx.zig").Role;
const Mode = @import("gfx.zig").Mode;
pub const pennant_length = 1.68;

fn tags(comptime prefix: []const u8, comptime E: type) []const u8 {
    @setEvalBranchQuota(10000);
    var source: []const u8 = "";
    for (std.meta.fields(E)) |field| {
        var upper: [field.name.len]u8 = undefined;
        source = source ++ std.fmt.comptimePrint("#define {s}{s} {d}\n", .{ prefix, std.ascii.upperString(&upper, field.name), field.value });
    }
    return source;
}
const pigments = @import("plate.zig").Plate.pigments;
const palette = blk: {
    @setEvalBranchQuota(10000);
    var source: []const u8 = std.fmt.comptimePrint("uniform vec3 inks[{d}];\n#define MAX_LAMPS {d}\n", .{ pigments.len, max_lamps });
    for (pigments, 0..) |name, i| {
        var upper: [name.len]u8 = undefined;
        source = source ++ std.fmt.comptimePrint("#define {s} inks[{d}]\n", .{ std.ascii.upperString(&upper, name), i });
    }
    break :blk source;
};

const common = noise ++ "\n" ++ palette ++
    \\uniform vec3 orbDir;
    \\uniform float orbSize;
    \\uniform float mist;
    \\float crisp(float edge, float v){ float w = max(fwidth(v), 1e-5)*0.8; return smoothstep(edge - w, edge + w, v); }
    \\vec3 heaven(vec3 ray){
    \\  float cut = vnoise(ray.xz*3.7+9.6)-0.5;
    \\  cut += 0.23*(vnoise(ray.xz*10.7)-0.5) + 0.058*(vnoise(ray.xz*31.0)-0.5);
    \\  float e = ray.y + 0.025*ray.x - 0.018*ray.z;
    \\  float t = 0.02 + 0.16*crisp(0.084,e+0.046*cut) + 0.21*crisp(0.153,e-0.068*cut);
    \\  t += 0.24*crisp(0.239,e+0.11*cut) + 0.21*crisp(0.366,e-0.096*cut) + 0.16*crisp(0.54,e);
    \\  return mix(SKY_LOW, SKY_HIGH, t);
    \\}
    \\// The sun or moon: a flat disc inside two flat rings of its own light. Returns how much of the pixel is orb.
    \\float orb(vec3 ray, inout vec3 c){
    \\  float off = degrees(acos(clamp(dot(ray, orbDir), -1.0, 1.0)));
    \\  float radius = off/orbSize;
    \\  c = mix(c, ORB, 0.15*(1.0-crisp(2.10,radius)));
    \\  c = mix(c, ORB, 0.26*(1.0-crisp(1.45,radius)));
    \\  float rim = 1.0 - crisp(0.008,abs(radius-1.125));
    \\  float disc = 1.0 - crisp(1.0, radius);
    \\  c = mix(c, ORB, max(disc, rim*0.55));
    \\  return disc;
    \\}
    \\
;

pub const max_lamps = 12;
/// Color goes in rgb. Alpha is 1 where the ink line may run: people, and what they carry.
pub const scene_fs: [:0]const u8 = common ++ "\n" ++ tags("ROLE_", Role) ++ tags("MODE_", Mode) ++ std.fmt.comptimePrint(
    \\const float SLOPE_STEP = float({d});
    \\const float FRINGE = float({d});
    \\const float ROUGH_WIDTH = float({d});
    \\const float GREEN_OFFSET = float({d});
    \\
, .{ ground.slope_step, ground.fringe_width, ground.fairway_rough, ground.fairway_rough - ground.green_rough }) ++
    \\in vec3 pos;
    \\in vec3 weave;
    \\in vec3 nrm;
    \\in vec4 col;
    \\flat in int role;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec3 eye;
    \\uniform int mode;
    \\uniform float level;       // the water's surface
    \\uniform float inked;
    \\uniform vec4 lamps[MAX_LAMPS];    // where, and how strong
    \\uniform int lampCount;
    \\uniform bool indoor;
    \\uniform sampler2D fieldA;  // yards to fairway, green, bunker, water
    \\uniform sampler2D fieldB;  // yards to path, bounds, tee, elevation
    \\uniform vec4 putt;         // ball xz, pin xz
    \\uniform vec4 extent;       // origin xz, size xz
    \\uniform mat4 farVP;
    \\uniform mat4 nearVP;
    \\uniform sampler2D farShadow;
    \\uniform sampler2D nearShadow;
    \\float tap(sampler2D map, mat4 vp, vec3 p, float bias){
    \\  vec4 q = vp*vec4(p, 1.0); q.xyz = q.xyz/q.w*0.5 + 0.5;
    \\  vec3 plane = cross(dFdx(q.xyz),dFdy(q.xyz));
    \\  if (any(lessThan(q.xyz, vec3(0.0))) || any(greaterThan(q.xyz, vec3(1.0)))) return 0.0;
    \\  vec2 size = vec2(textureSize(map, 0)), at = q.xy*size - 0.5, f = fract(at);
    \\  vec2 slope = abs(plane.z) > 1e-14 ? -plane.xy/(plane.z*size) : vec2(0.0);
    \\  float s = 0.0;
    \\  for (int j = -1; j <= 2; j++) for (int i = -1; i <= 2; i++){
    \\    vec2 k = abs(vec2(i, j) - f);
    \\    float w = max(0.0, 1.0 - k.x/2.0)*max(0.0, 1.0 - k.y/2.0);
    \\    float surface = q.z + clamp(dot(vec2(i,j)-f,slope),-bias,bias);
    \\    float delta = surface - texture(map, (floor(at) + vec2(i, j) + 0.5)/size).r;
    \\    s += w*smoothstep(0.25*bias,1.75*bias,delta);
    \\  }
    \\  return smoothstep(0.40, 0.60, s/4.0);
    \\}
    \\// A contour every two inches. A few tapered strokes drift down the fall line.
    \\float elevation(vec2 p){ return textureLod(fieldB, (p - extent.xy + 0.5)/extent.zw, 0.0).w; }
    \\vec3 readGreen(vec3 c, vec2 p, float h, float edge){
    \\  vec2 path = putt.zw - putt.xy;
    \\  float t = clamp(dot(p - putt.xy, path)/dot(path, path), 0.0, 1.0);
    \\  float across = length(p - putt.xy - path*t);
    \\  float weight = (1.0 - smoothstep(2.7, 5.8, across))*(1.0 - smoothstep(-1.0, 0.0, edge));
    \\  weight *= smoothstep(0.34, 1.0, min(distance(putt.xy,p), distance(putt.zw,p)));
    \\  float alongPath = dot(p-putt.xy, normalize(path));
    \\  weight *= 1.0 - smoothstep(0.15,1.7,max(-alongPath,alongPath-length(path)));
    \\  float level = h*18.0;
    \\  float aa = max(fwidth(level), 0.002);
    \\  float isoline = (1.0 - smoothstep(0.0, aa*1.25, abs(fract(level+0.5)-0.5)))*(1.0 - smoothstep(0.14,0.4,aa));
    \\  c = mix(c, DEEP, weight*0.30*isoline);
    \\  float pixel = max(length(fwidth(p)),0.001)*0.46;
    \\  if (weight <= 0.0) return c;
    \\  vec2 cell = floor(p/2.1);
    \\  vec2 center = (cell + 0.5 + 0.18*(vec2(hash(cell),hash(cell+7.31))-0.5))*2.1;
    \\  vec2 dx = vec2(SLOPE_STEP,0.0);
    \\  vec2 downhill = vec2(elevation(center-dx)-elevation(center+dx),elevation(center-dx.yx)-elevation(center+dx.yx))/(2.0*SLOPE_STEP);
    \\  float grade = length(downhill);
    \\  vec2 axis = downhill/max(grade, 1e-5);
    \\  vec2 offset = p-center;
    \\  float cycle = fract(time*(0.30 + 9.0*grade)+hash(cell+0.23));
    \\  float along = dot(offset,axis) - (cycle-0.38)*1.22;
    \\  float side = dot(offset,vec2(axis.y,-axis.x));
    \\  float heat = smoothstep(0.006,0.042,grade);
    \\  float tail = 0.24 + 0.16*heat;
    \\  float width = 0.042*clamp(1.0 + along/tail,0.0,1.0);
    \\  float dist = length(vec2(max(along,0.0),side)) - width;
    \\  float stroke = (1.0-smoothstep(-pixel,pixel,dist))*smoothstep(-tail, -tail*0.45, along);
    \\  weight *= smoothstep(0.004,0.011,grade)*smoothstep(0.0,0.16,cycle)*(1.0-smoothstep(0.80,1.0,cycle));
    \\  return mix(c, mix(DEEP,mix(BARK,PATH,0.36),heat), 0.66*weight*stroke);
    \\}
    \\float blade(vec2 p, vec2 tip, float width){
    \\  float t = dot(p,tip)/dot(tip,tip);
    \\  return length(p-tip*t) - width*(1.0-abs(2.0*t-1.0));
    \\}
    \\vec3 pennant(vec3 dye, vec2 cloth){
    \\  vec2 p = cloth-vec2(0.48,-0.40);
    \\  float leaf = min(blade(p,vec2(0.105,0.226),0.042),blade(p,vec2(-0.104,0.144),0.038));
    \\  leaf = min(leaf,blade(p,vec2(0.193,0.046),0.037));
    \\  vec2 stalk = vec2(-0.039,-0.081);
    \\  float stem = length(p-stalk*clamp(dot(p,stalk)/dot(stalk,stalk),0.0,1.0))-0.012;
    \\  float edge = abs(cloth.x-0.132)-0.008;
    \\  float mark = 1.0-crisp(0.0,min(edge,min(leaf,stem)));
    \\  float close = 1.0-smoothstep(0.018,0.084,length(fwidth(cloth)));
    \\  return mix(dye,PAPER,mark*close);
    \\}
    \\vec3 groundColor(vec2 p, out float sand){
    \\  vec2 uv = (p - extent.xy + 0.5)/extent.zw;
    \\  vec4 a = texture(fieldA, uv);
    \\  vec4 b = texture(fieldB, uv);
    \\  sand = 1.0-crisp(0.0,a.z);
    \\  float broad = vnoise(p*0.055 + 3.0), mid = vnoise(p*0.21), small = vnoise(p*0.62);
    \\  vec2 rake = vec2(p.x+0.35*p.y, p.y-0.18*p.x);
    \\  float drag = vnoise(rake*vec2(0.41,2.12)+mid*1.3);
    \\  float nap = 0.54*mid + 0.28*small + 0.18*drag;
    \\  vec3 c = mix(ROUGH, mix(ROUGH, FAIRWAY, 0.21), crisp(0.56, 0.42*broad + 0.58*nap));
    \\  vec3 deep = mix(DEEP, mix(DEEP, ROUGH, 0.38), crisp(0.55, 0.50*vnoise(p*0.09 + 13.0) + 0.24*nap + 0.26*small));
    \\  c = mix(c, deep, crisp(ROUGH_WIDTH, min(a.x, a.y + GREEN_OFFSET)));
    \\  float bed = 0.53*nap + 0.47*vnoise(p*vec2(0.13,0.23)+4.6);
    \\  float wood = crisp(ROUGH_WIDTH+3.0,min(a.x,a.y+GREEN_OFFSET))*crisp(1.1,b.z)*crisp(1.3,b.x);
    \\  c = mix(c,mix(BARK,PATH,0.38),wood*crisp(0.62,bed)*0.47);
    \\  c = mix(c,PATH,wood*crisp(0.69,bed)*0.42);
    \\  c = mix(c, mix(PATH, ROUGH, 0.42), 0.43*crisp(0.74,nap));
    \\  vec3 fair = mix(FAIRWAY, mix(FAIRWAY, GREEN, 0.26), crisp(0.0, sin(p.y*0.349)));
    \\  c = mix(c, fair, 1.0 - crisp(0.0, a.x));
    \\  float trim = 1.0-crisp(0.33,b.z);
    \\  c = mix(c, mix(ROUGH,FAIRWAY,0.43), trim*crisp(0.0,b.z));
    \\  vec3 tee = mix(FAIRWAY,GREEN,0.43+0.09*crisp(0.0,sin(1.38*p.x+0.63*p.y)));
    \\  tee = mix(tee, FAIRWAY, 0.42*crisp(0.64,0.54*drag+0.46*small));
    \\  c = mix(c, tee, 1.0 - crisp(0.0, b.z));
    \\  float way = b.x;
    \\  float wear = 0.58*nap + 0.42*vnoise(p*vec2(1.12,0.86)+drag*0.38);
    \\  c = mix(c, mix(PATH, DEEP, 0.44), 1.0-crisp(0.07+0.37*wear,way));
    \\  vec3 track = mix(PATH, mix(PATH,SAND,0.28), crisp(0.55,wear));
    \\  float verge = way+0.17+0.42*(wear-0.38);
    \\  track = mix(track, BARK, 0.23*crisp(0.0,verge));
    \\  float rut = abs(way+0.62+0.44*(small-0.5));
    \\  track = mix(track,SAND,0.19*(1.0-crisp(0.086,rut))*crisp(0.46,wear));
    \\  c = mix(c, track, 1.0-crisp(0.0,way));
    \\  c = mix(c, mix(FAIRWAY, GREEN, 0.30), 1.0 - crisp(FRINGE, a.y));
    \\  c = mix(c, mix(GREEN, mix(GREEN, PAPER, 0.11), crisp(0.0, sin(p.x*0.7)*sin(p.y*0.7))), 1.0 - crisp(0.0, a.y));
    \\  c = mix(c, mix(SAND, BARK, 0.45), 1.0 - crisp(0.28, a.z));
    \\  c = mix(c, mix(SAND, BARK, 0.23), sand);
    \\  c = mix(c, mix(SAND, BARK, 0.11), 1.0-crisp(-0.43-0.47*nap,a.z));
    \\  c = mix(c, SAND, 1.0-crisp(-1.17-0.53*small,a.z));
    \\  float comb = 3.2*a.z + 0.25*mid;
    \\  float rakeLine = 1.0-crisp(0.10,abs(fract(comb)-0.5));
    \\  rakeLine *= (1.0-smoothstep(0.08,0.45,fwidth(comb)))*crisp(0.38,0.45*small+0.55*drag);
    \\  c = mix(c, PAPER, 0.32*rakeLine*(1.0-crisp(-0.74,a.z))*crisp(-3.6,a.z));
    \\  float bank = a.w + 0.71*(nap-0.5) + 0.21*(drag-0.5);
    \\  c = mix(c, mix(PATH, ROUGH, 0.48), 1.0 - crisp(1.32 + 1.1*mid, bank));
    \\  c = mix(c, mix(PATH, SAND, 0.21), 1.0 - crisp(0.88 + 0.9*mid, bank));
    \\  c = mix(c, mix(PATH, WATER, 0.35), 1.0 - crisp(0.45 + 0.5*mid, bank));
    \\  // Dry horizontal strokes in the turf and short flecks of aggregate along the path.
    \\  vec2 brush = vec2(p.x + 0.18*p.y, p.y - 0.12*p.x);
    \\  float chop = vnoise(brush*vec2(2.3,12.0) + 1.3*small);
    \\  float fleck = vnoise(brush*vec2(9.0,28.0));
    \\  float close = 1.0-smoothstep(0.011,0.085,length(fwidth(p)));
    \\  float grit = 0.64*chop + 0.36*fleck;
    \\  float amount = mix(0.062,0.15,1.0-crisp(0.0,way))*close;
    \\  float pebble = crisp(0.76,0.68*vnoise(rake*vec2(5.2,8.4))+0.32*drag);
    \\  c = mix(c,mix(PATH,SAND,0.87),0.63*close*pebble*crisp(-0.32,verge)*(1.0-crisp(0.18,way)));
    \\  c = mix(c, SAND, amount*crisp(0.74,grit));
    \\  c = mix(c, INK, amount*crisp(0.79,1.0-grit));
    \\  if (any(notEqual(putt.xy, putt.zw))) c = readGreen(c,p,b.w,a.y);
    \\  return c;
    \\}
    \\void main(){
    \\  vec3 view = normalize(eye - pos);
    \\  vec3 n = normalize(nrm);
    \\  if (mode == MODE_PROPS && dot(n, view) < 0.0 && !gl_FrontFacing) n = -n;
    \\  float far = length(eye - pos);
    \\  float glow = 1.0 - col.a*colDiffuse.a;
    \\  bool leafy = role == ROLE_LEAF;
    \\  vec3 c;
    \\  float sand = 0.0;
    \\  if (mode == MODE_GROUND) c = groundColor(pos.xz, sand);
    \\  else if (mode == MODE_WATER) c = WATER;
    \\  else {
    \\    c = role == ROLE_BARK ? BARK*(0.7 + 0.6*col.r) : role == ROLE_STONE ? STONE*(0.7 + 0.6*col.r) : col.rgb*colDiffuse.rgb;
    \\    if (role == ROLE_GRASS) c = mix(mix(ROUGH, DEEP, 0.75), mix(ROUGH, FAIRWAY, 0.55), crisp(0.5, col.r));
    \\    if (role == ROLE_BIRCH) {
    \\      vec2 bark = vec2(weave.x - 0.68*weave.z, weave.y + 0.13*weave.x);
    \\      float scar = vnoise(bark*vec2(3.6,17.0));
    \\      float close = 1.0 - smoothstep(0.022,0.103,length(fwidth(bark)));
    \\      c = mix(col.rgb, BARK, 0.72*close*crisp(0.78,scar));
    \\    }
    \\    if (role == ROLE_BARK) {
    \\      vec2 wood = vec2(weave.x+0.67*weave.z,weave.y);
    \\      float close = 1.0-smoothstep(0.03,0.13,length(fwidth(wood)));
    \\      float grain = vnoise(wood*vec2(5.7,0.92)+1.38*vnoise(wood*1.13));
    \\      c = mix(c,INK,close*0.38*crisp(0.75,grain));
    \\      c = mix(c,PATH,close*0.31*crisp(0.81,1.0-grain));
    \\    }
    \\    if (role == ROLE_PENNANT) c = pennant(c,weave.xy);
    \\  }
    \\  float incidence = dot(n, lightDir);
    \\  if (leafy) {
    \\    vec2 branch = vec2(weave.x + 0.63*weave.z, weave.y + 0.21*weave.x - 0.17*weave.z);
    \\    float scale = 1.0-smoothstep(0.04,0.17,length(fwidth(branch)));
    \\    float tips = 0.62*vnoise(branch*vec2(2.8,6.4)) + 0.38*vnoise(branch*vec2(5.6,15.0));
    \\    incidence += scale*0.34*(tips-0.5);
    \\    c = mix(c,ORB,0.135*scale*crisp(0.70,tips));
    \\    c = mix(c,INK,0.085*scale*crisp(0.77,1.0-tips));
    \\  }
    \\  float lean = 1.0 + 2.5*(1.0 - max(incidence, 0.0));
    \\  float canopy = tap(farShadow, farVP, pos + n*0.11, 0.00023*lean);
    \\  float contact = tap(nearShadow, nearVP, mode == MODE_GROUND ? pos : pos + n*0.009, mode == MODE_GROUND ? 0.000015 : 0.000105*lean);
    \\  float shadow = max(canopy, contact);
    \\  float lit = crisp(mode == MODE_GROUND ? 0.10-0.12*sand : 0.06, incidence)*(1.0 - shadow);
    \\  if (role == ROLE_GRASS) lit = 1.0 - shadow;
    \\  if (role == ROLE_PENNANT) lit = crisp(0.83, abs(incidence))*(1.0-canopy);
    \\  bool leather = role == ROLE_HIDE;
    \\  bool wool = role == ROLE_WOOL || role == ROLE_SCARF;
    \\  if (mode == MODE_PROPS && (wool || role == ROLE_TIMBER || role == ROLE_STONE || leather)){
    \\    vec2 brush = vec2(weave.x + 0.68*weave.z, weave.y - 0.21*weave.z + 0.16*weave.x);
    \\    if (wool) {
    \\      float fold = abs(fract(brush.x*7.5)-0.5);
    \\      brush = vec2(brush.x*31.0, brush.y*96.0+fold*7.0);
    \\    }
    \\    if (leather) brush *= vec2(61.0, 42.0);
    \\    if (role == ROLE_TIMBER) {
    \\      brush = vec2(weave.x+0.42*weave.y, weave.y+0.37*weave.z);
    \\      brush *= vec2(1.65,19.0);
    \\    }
    \\    if (role == ROLE_STONE) brush *= vec2(1.72, 3.4);
    \\    float strength = (1.0-smoothstep(0.32, 1.1, length(fwidth(brush))))*(1.0-glow);
    \\    if (role == ROLE_TIMBER || role == ROLE_STONE) strength *= 0.59;
    \\    if (wool) strength *= 0.80;
    \\    float drag = vnoise(brush + 1.7*vnoise(brush*vec2(0.68,0.09)));
    \\    float mark = 0.74*drag + 0.26*vnoise(brush*2.2);
    \\    c = mix(c, PAPER, (leather ? 0.112 : 0.078)*strength*crisp(0.713,mark));
    \\    c = mix(c, INK, 0.125*strength*crisp(0.73,1.0-mark));
    \\  }
    \\  // Cooler reflected light on the shadow side, warm cuts on the sunward edge.
    \\  vec3 shade = mix(c*SHADE, INK, 0.13);
    \\  if (mode == MODE_GROUND || role == ROLE_GRASS) {
    \\    shade = mix(shade, mix(INK,SHADE,0.43),0.31);
    \\  } else if (inked > 0.5) {
    \\    shade += mix(SHADE*0.065, SHADE*vec3(0.20,0.165,0.26),crisp(0.31,n.y));
    \\  } else {
    \\    shade += vec3(0.027,0.021,0.05)*crisp(0.1,n.y);
    \\  }
    \\  vec3 o = mix(shade, c, lit);
    \\  float grazing = 1.0-clamp(dot(n,view),0.0,1.0);
    \\  if (mode == MODE_PROPS && inked > 0.5){
    \\    float rim = crisp(0.63, grazing + 0.23*incidence)*crisp(-0.38, incidence)*(1.0-shadow);
    \\    float bounce = crisp(0.76,grazing)*crisp(0.10,n.y)*(1.0-lit);
    \\    if (leather) {
    \\      float polish = dot(n, normalize(lightDir+view));
    \\      rim = max(rim,crisp(0.958,polish)*crisp(0.33,grazing)*lit);
    \\    }
    \\    o = mix(o, mix(c, ORB, leather ? 0.53 : 0.68), max(bounce*0.45,rim*0.86));
    \\  }
    \\  // One flat gleam where the light meets the outline.
    \\  if (mode == MODE_PROPS && role != ROLE_GRASS && inked < 0.5) o = mix(o, mix(c, ORB, 0.42), 0.75*crisp(leafy ? 0.80 : 0.68, incidence*(1.05 - max(dot(n, view), 0.0)*0.45))*lit);
    \\  float warm = 0.0;
    \\  if (indoor){
    \\    vec3 fire = lamps[0].xyz - pos;
    \\    float flicker = 0.055*sin(time*5.7) + 0.032*sin(time*9.1+0.4);
    \\    float d = length(fire*vec3(0.84,1.24,1.0));
    \\    float facing = step(-0.04,dot(n,fire));
    \\    float hearth = step(d,1.86)*step(pos.z,-2.67)*step(pos.y,2.21);
    \\    warm = lamps[0].w*facing*(0.21*step(d,3.2) + (0.42+flicker)*hearth);
    \\    if (inked > 0.5) warm += facing*step(d,3.9)*(0.37+flicker);
    \\    vec3 pane = pos - lamps[1].xyz;
    \\    vec2 uv = pane.xy + pane.z*vec2(0.49,0.5);
    \\    float glass = step(abs(uv.x),1.76)*step(abs(uv.y),1.34)*step(0.1,pane.z);
    \\    glass *= step(0.045,abs(fract(uv.x+0.5)-0.5))*step(0.04,abs(uv.y-0.28));
    \\    warm = max(warm, lamps[1].w*glass*step(0.02,dot(n,vec3(0.49,0.5,-1.0))));
    \\    o = mix(o,c,inked > 0.5 ? 0.18 : 0.35);
    \\    if (inked > 0.5) {
    \\      float key = dot(n,normalize(d < 3.9 ? fire : -pane));
    \\      float edge = crisp(0.55,grazing+0.32*key)*crisp(0.07,key);
    \\      o = mix(o,mix(c,ORB,0.69),edge*0.84);
    \\    }
    \\  } else for (int i = 0; i < lampCount; i++){
    \\    vec3 to = lamps[i].xyz - pos;
    \\    float d = length(to) + 0.25*sin(time*3.0 + float(i)*2.0);
    \\    float face = mode == MODE_PROPS ? smoothstep(-0.05, 0.02, dot(n, to)) : 1.0;
    \\    warm = max(warm, lamps[i].w*face*(step(d, 3.6)*0.30 + step(d, 6.2)*0.26 + step(d, 9.6)*0.18));
    \\  }
    \\  if (mode == MODE_GROUND) warm *= 1.0-0.68*contact;
    \\  o = mix(o, c*0.40 + mix(c, vec3(1.0), 0.30)*LAMP*0.90, warm*(1.0 - 0.45*lit));
    \\  if (mode == MODE_WATER){
    \\    vec2 uv = (pos.xz - extent.xy + 0.5)/extent.zw;
    \\    float d = -texture(fieldA, uv).w;
    \\    vec2 q = pos.xz + 0.14*vec2(sin(pos.z*1.6+time*0.61),sin(pos.x*1.4-time*0.5));
    \\    float ripple = vnoise(q*vec2(0.61,4.7)+vec2(0.0,time*0.31));
    \\    float drift = vnoise(q*vec2(0.74,0.34)+vec2(time*0.13,0.0));
    \\    float chop = 0.66*ripple + 0.34*drift;
    \\    vec3 back = normalize(reflect(-view, vec3(0.0, 1.0, 0.0)) + vec3(0.16*(drift-0.5),0.21*(chop-0.5),0.0));
    \\    vec3 sky = heaven(back);
    \\    float disc = orb(back, sky);
    \\    float skim = 1.0 - max(view.y, 0.0);
    \\    float depth = d+1.55*(chop-0.5)+0.67*(drift-0.5);
    \\    vec3 shoal = mix(WATER, GREEN, 0.20);
    \\    o = mix(shoal,WATER,crisp(1.6,depth));
    \\    o = mix(o,mix(WATER,INK,0.28),crisp(5.4,depth));
    \\    float reflection = crisp(0.62,chop);
    \\    o = mix(o, sky, (0.13+0.28*reflection)*smoothstep(0.62, 0.96, skim));
    \\    o = mix(o, ORB, (0.35+0.46*reflection)*disc);
    \\    o = mix(o, o*SHADE, shadow*(1.0-0.31*reflection));
    \\    vec3 foam = mix(PAPER, sky, 0.18);
    \\    float bed = level-texture(fieldB,uv).w;
    \\    float wash = bed + 0.09*sin(time*0.9 + drift*7.0) + 0.10*(ripple-0.5);
    \\    float breakUp = vnoise(q*vec2(1.24,0.83)-time*0.06);
    \\    float edge = 1.0 - crisp(0.11, wash);
    \\    float band = abs(wash-0.48+0.26*breakUp);
    \\    edge = max(edge,(1.0-crisp(0.042,band))*crisp(0.47,breakUp));
    \\    float skimLight = crisp(0.82,chop)*(1.0-smoothstep(0.07,0.34,length(fwidth(q))));
    \\    o = mix(o,foam,max(edge*0.92,skimLight*0.68)*(1.0-0.37*shadow));
    \\  }
    \\  o = mix(o, c, glow);
    \\  float t = 1.0 - exp(-max(far - 45.0, 0.0)*0.0017);
    \\  if (leafy || role == ROLE_BARK || role == ROLE_BIRCH) {
    \\    float distanceInk = smoothstep(17.0,88.0,far)*0.28 + smoothstep(91.0,285.0,far)*0.10;
    \\    o = mix(o, mix(SKY_LOW,SHADE,0.48),distanceInk*(1.0-2.0*min(0.5,glow)));
    \\  }
    \\  float veil = mist*smoothstep(9.0,47.0,far)*(1.0 - smoothstep(55.0,160.0,far));
    \\  o = mix(o, mix(SHADE,SKY_LOW,0.42),veil*0.51*(1.0-glow));
    \\  t += mist*0.30*exp(-max(pos.y - level, 0.0)*0.20)*smoothstep(60.0, 190.0, far);
    \\  t += mist*0.37*smoothstep(16.0,68.0,far)*(1.0-smoothstep(125.0,230.0,far));
    \\  o = mix(o, mix(SKY_LOW, SKY_HIGH, 0.15), clamp(t*0.80, 0.0, 0.76)*(1.0 - 0.75*glow));
    \\  outColor = vec4(o, mode == MODE_PROPS ? inked : 0.0);
    \\}
;

pub const sky_vs: [:0]const u8 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\uniform mat4 mvp;
    \\void main(){ gl_Position = mvp*vec4(vertexPosition, 1.0); gl_Position.z = gl_Position.w; }
;
pub const sky_fs: [:0]const u8 = common ++
    \\uniform vec2 resolution;
    \\uniform vec3 fwd;
    \\uniform vec3 rightS;
    \\uniform vec3 upS;
    \\uniform vec4 weather;
    \\float ridge(vec2 p){
    \\  return 0.55*vnoise(p)+0.28*vnoise(p*2.31)+0.12*vnoise(p*5.17)+0.05*vnoise(p*12.6);
    \\}
    \\float firs(vec2 bearing, float offset){
    \\  float u = (dot(bearing,bearing)>0.0 ? atan(bearing.y,bearing.x) : 0.0)*(1120.0/6.2831853) + offset;
    \\  float h = hash(vec2(mod(floor(u),1120.0),offset));
    \\  float x = abs(fract(u)-0.38-0.23*h);
    \\  return (0.14+h)*max(0.0,1.0-2.0*x);
    \\}
    \\void main(){
    \\  vec2 s = gl_FragCoord.xy/resolution*2.0 - 1.0;
    \\  vec3 ray = normalize(fwd + s.x*rightS + s.y*upS);
    \\  float e = ray.y;
    \\  vec2 bearing = ray.xz/max(0.0001,length(ray.xz));
    \\  vec3 c = heaven(ray);
    \\  orb(ray, c);
    \\  float cover = weather.y;
    \\  float slope = weather.z*bearing.x;
    \\  float seed = weather.w;
    \\  float wet = smoothstep(0.5,0.85,cover);
    \\  for (int i=0; i<3; i++){
    \\    float k = float(i);
    \\    vec2 p = bearing*(3.0+1.42*k) + seed + 13.2*k + time*vec2(0.013,0.003);
    \\    float drag = vnoise(p*0.58+0.25);
    \\    float y = 0.105+0.092*k + (drag-0.5)*(0.065+0.015*k) + slope*(0.47+0.39*k);
    \\    float base = e-y + (vnoise(p*1.8)-0.5)*0.007;
    \\    float height = (ridge(p) - 0.64 + 0.34*cover)*(0.157+0.046*k);
    \\    float edge = min(base,height-base);
    \\    float lip = 1.0-crisp(0.002+0.006*drag,base);
    \\    vec3 cloud = mix(SKY_LOW,SKY_HIGH,0.16+0.24*k+0.16*wet);
    \\    cloud = mix(cloud,ORB,lip*(0.61-0.29*wet));
    \\    c = mix(c,cloud,crisp(0.0,edge)*0.83);
    \\    float wisp = (vnoise(p+0.18)-0.48)*0.007-abs(base+0.006+0.004*vnoise(p*1.1));
    \\    c = mix(c, ORB, crisp(0.0,wisp)*0.52);
    \\  }
    \\  vec3 dusk = mix(SKY_LOW,SHADE,0.22+0.24*wet);
    \\  for (int i=0; i<4; i++){
    \\    float k = float(i);
    \\    vec2 p = bearing*(3.6+0.95*k) + 7.2*k + seed;
    \\    float top = (0.085+0.154*(ridge(p)-0.42))*weather.x - 0.044*k;
    \\    float fringe = vnoise(p*14.0);
    \\    float tips = i >= 2 ? (fringe*0.003 + firs(bearing,seed+k)*(0.002+fringe*0.004))*k : 0.0;
    \\    vec3 rock = mix(dusk,mix(DEEP,INK,0.78), (0.19+0.162*k)*(1.0-0.33*wet));
    \\    float cut = 0.042*(vnoise(2.5*p+0.23)-0.47) + 0.009*(fringe-0.5);
    \\    if (i < 2) rock = mix(rock,ORB,crisp(0.0,e-top+cut)*(0.29-0.10*k));
    \\    float valley = crisp(0.031+0.018*wet,top-e+0.016*(vnoise(p*1.32)-0.5));
    \\    rock = mix(rock,dusk,valley*(0.18+0.25*wet));
    \\    c = mix(c, rock, crisp(0.0,top+tips-e));
    \\  }
    \\  outColor = vec4(c, 0.0);
    \\}
;

/// Finishes the cel: a thin line round the cast, lamplight in flat rings.
pub const finish_fs: [:0]const u8 = noise ++ "\n" ++ palette ++
    \\uniform sampler2D colors;
    \\uniform sampler2D depths;
    \\uniform vec2 resolution;
    \\uniform vec2 clip;
    \\uniform vec4 halos[MAX_LAMPS];   // screen xy, yards from the lens, strength
    \\uniform int haloCount;
    \\uniform bool onPaper;
    \\float raw(vec2 p){ return texture(depths, p/resolution).r; }
    \\float yards(float d){ return clip.x*clip.y/(clip.y - d*(clip.y - clip.x)); }
    \\void main(){
    \\  float unit = resolution.y/720.0;
    \\  vec2 p = gl_FragCoord.xy;
    \\  vec2 uv = p/resolution;
    \\  vec2 stepUV = 0.245/resolution;
    \\  vec4 here = 0.25*(texture(colors,uv+stepUV) + texture(colors,uv-stepUV)
    \\                   + texture(colors,uv+vec2(stepUV.x,-stepUV.y)) + texture(colors,uv+vec2(-stepUV.x,stepUV.y)));
    \\  vec3 c = here.rgb;
    \\  float centerDepth = raw(p);
    \\  vec2 size = vec2(textureSize(depths,0));
    \\  float w = 1.0 - centerDepth, border = 0.0, fold = 0.0;
    \\  float r = unit*1.30;
    \\  for (int i = 0; i < 8; i++){
    \\    vec2 o = vec2(cos(float(i)*0.7854), sin(float(i)*0.7854))*r;
    \\    float near = texture(colors, (p + o)/resolution).a;
    \\    float d = 1.0 - raw(p + o);
    \\    float rise = (d-w)/max(w,1e-6);
    \\    float weight = 1.0-0.40*smoothstep(7.0,33.0,yards(1.0-d));
    \\    border = max(border, weight*near*(1.0-smoothstep(0.93,1.0,near)*step(rise,-0.01)));
    \\    if (here.a > 0.0 && near > 0.0) {
    \\      vec2 cell = clamp((p+o)/resolution*size-0.5, vec2(0.0), size-1.0);
    \\      ivec2 corner = ivec2(min(floor(cell),size-2.0));
    \\      vec4 depth = vec4(texelFetch(depths,corner,0).r,texelFetchOffset(depths,corner,0,ivec2(1,0)).r,
    \\                        texelFetchOffset(depths,corner,0,ivec2(0,1)).r,texelFetchOffset(depths,corner,0,ivec2(1,1)).r);
    \\      vec4 edge = smoothstep(vec4(0.014),vec4(0.036),(centerDepth-depth)/max(w,1e-6));
    \\      vec2 f = cell-vec2(corner);
    \\      vec2 rows = mix(edge.xz,edge.yw,f.x);
    \\      fold = max(fold,near*mix(rows.x,rows.y,f.y));
    \\    }
    \\  }
    \\  float line = mix(border,0.72*fold,here.a);
    \\  c = mix(c, INK, line*0.93);
    \\  for (int i = 0; i < haloCount; i++){
    \\    float size = clamp(560.0/halos[i].z, 5.0, 70.0)*(1.0 + 0.04*sin(time*3.0 + float(i)*2.0));
    \\    float d = length(p - halos[i].xy)/unit/size;
    \\    float px = 1.0/size;
    \\    if (d >= 1.0 + px) continue;
    \\    float behind = smoothstep(-1.5, 0.5, yards(centerDepth) - halos[i].z);
    \\    float k = 0.42*(1.0 - smoothstep(0.34 - px, 0.34 + px, d)) + 0.20*(1.0 - smoothstep(0.66 - px, 0.66 + px, d)) + 0.12*(1.0 - smoothstep(1.0 - px, 1.0 + px, d));
    \\    c = mix(c, LAMP, k*halos[i].w*behind);
    \\  }
    \\  if (onPaper){
    \\    vec2 q = p/unit;
    \\    float tooth = hash(floor(p)) - 0.5;
    \\    float fiber = vnoise(q*vec2(0.15,0.72)) - 0.5;
    \\    float pulp = fbm(q*vec2(0.033,0.064)) - 0.47;
    \\    float print = 0.062*tooth + 0.043*fiber + 0.067*pulp;
    \\    c += print*vec3(1.0,0.91,0.81);
    \\  }
    \\  outColor = vec4(c, 1.0);
    \\}
;
