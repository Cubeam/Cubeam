/// The disk map: cubes on their orbits, the light between them and the numbers in their lids. Comes after `cubeShaderSource`, whose room and materials it uses.
///
/// All light lies in one plane, that of the seams. Beside a cube its depth is that of the seam, so the upper half of the cube covers it and it runs over the lower one.
let orbitShaderSource = """

struct Orbit {
    float4 x, y, z;           // the plane as the window sees it: to its right, towards the reader, up from it
    float4 lens;              // x how far the eye is, y and z the nearest and the farthest it sees, w how far it is from the plane
    float4 unit;              // xy one unit of the scene in the window, zw its middle
    float4 core;              // x half the cube in the middle, y how strong its light is, z close to it and w across the room
    float4 near, far, hot;    // the light where it is strong, where it is weak (w by day: how much it covers) and in a seam
    float4 star, up;          // what the middle throws on the others; which way is up from the plane, w how much of that is seen
    float4 look;              // x how steep a lid is seen, y how fast a seam runs back, z half of the thinnest trail
    float4 wave;              // xy a ring that runs out: how far and how strong, zw how large one point is in units of the scene
    float4 count;             // x cubes that take light, y trails, z names
    float4 body[16], warm[16]; // xy in the plane, z half its edge there, w how strong its ray is; x how warm, y its edge
    float4 ring[12], own[12], stop[12]; // x radius, y angle, z half its edge in the plane, w how strong; x open or not, y how warm, z its edge; where and how much the trail is stopped
    float4 tag[12];           // the names: middle and halves in pixels
};
static float a_(constant Orbit& o) { return o.lens.z / (o.lens.y - o.lens.z); }
static float b_(constant Orbit& o) { return o.lens.z * o.lens.y / (o.lens.y - o.lens.z); }
// A point of the plane [to the right, towards the reader, up] in the window, its depth in the measure of the cubes.
static float4 lay(constant Orbit& o, float3 h) {
    float3 q = o.x.xyz * h.x + o.y.xyz * h.y + o.z.xyz * h.z; float w = max(0.05, 1 - q.z / o.lens.w), z = q.z - o.lens.x;
    return float4(q.x * o.unit.x + o.unit.z * w, q.y * o.unit.y + o.unit.w * w, (a_(o) * z + b_(o)) / -z * w, w);
}
static float deep(constant Orbit& o, float4 p) { return -b_(o) / (p.z / p.w + a_(o)); }
static float4 put(constant Orbit& o, float4 p, float z) { return float4(p.xy, (a_(o) * z + b_(o)) / -z * p.w, p.w); }
// How far a point is outside the seam of a cube: 0 in it.
static float apart(float2 off, float e, float lid) { float up = off.y / lid; return max(0.0, max(abs(off.x + up), abs(off.x - up)) * 0.70711 - 0.5 * e); }
// Under a name the light is weaker.
static float clearOf(constant Orbit& o, float2 at, float high, float from, float to) {
    float c = 1; for (int i = 0; i < int(o.count.z); i++) { float2 f = max(abs(at - o.tag[i].xy) - o.tag[i].zw * float2(1, high), 0); c *= smoothstep(from * o.tag[i].w, o.tag[i].w * to, length(f)); } return c;
}

// ---------- the cubes ----------
struct Lump {
    float4 pos [[position]];
    float3 o;                 // for the number: not broken where two triangles meet
    float3 p [[centroid_perspective]], w [[centroid_perspective]], n [[centroid_perspective]];
    float4 s [[centroid_perspective]];
    uint face [[flat]];
    uint id [[flat]];
};
vertex Lump lumpVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Corner* c [[buffer(0)]], constant Box* b [[buffer(1)]], constant Scene& s [[buffer(2)]]) {
    Corner k = c[v]; constant Box& o = b[i]; Lump out; float r = o.half_.w; float3 n = float3(k.n), p = float3(k.side) * (o.half_.xyz - r) + n * r; float4 w = o.place * float4(p, 1);
    out.p = out.o = p; out.w = w.xyz; out.n = (o.place * float4(n, 0)).xyz; out.face = uint(k.face); out.id = i;
    out.s = s.sunView * float4(w.xyz + normalize(out.n) * 0.016, 1); out.pos = s.view * w; return out;
}
struct Lid { uint page; float em, day, lit, blue, px, lod; float3 base; float2 wx, wy; };
constexpr sampler pen(filter::linear, mip_filter::linear, address::clamp_to_edge);
// The sheet holds how far a point is from the edge of the line, positive inside.
static float inside_(texture2d_array<float> t, Lid l, float2 p) { return t.sample(pen, p, l.page, level(l.lod)).r; }
// Mixed as the eye sees it, or an edge would show steps.
static float3 shut(float3 c) { c = max(c, 0); return sqrt(c / (1 + c)); }
static float3 open(float3 c) { c = min(c, 0.985); c *= c; return c / (1 - c); }
// A line of light, as the seam of a cube is one: a groove of one width with dark walls and light on its ground. In a small number the line gets bolder and loses its walls, so that it can be read.
static float3 digit(texture2d_array<float> t, Lid l, float2 p) {
    float d = inside_(t, l, p), size = l.em / l.px, shine = l.day * (1 - l.blue), h0 = max(l.px, 0.004); float3 lid = l.base;
    float2 g = float2(inside_(t, l, p + float2(h0, 0)) - inside_(t, l, p - float2(h0, 0)), inside_(t, l, p + float2(0, h0)) - inside_(t, l, p - float2(0, h0))); g /= max(length(g), 1e-5);
    float fine = length(float2(dot(g, l.wx), dot(g, l.wy))), soft = 0.36 * (fine > 0 ? fine : l.px);
    float bold = 0.014 * l.em * smoothstep(64.0, 24.0, size), big = smoothstep(26.0, 52.0, size), h = 0.054 * l.em + bold, D = d + bold, in = smoothstep(-soft, soft, D), o = max(-D, 0.0) / l.em, P = min(0.045 * l.em, 3.6 * l.px) * big;
    float low = min(mix(D, t.sample(pen, p, l.page, level(l.lod + 1.3)).r + bold, big), t.sample(pen, p - float2(0, P), l.page, level(l.lod + 1.3 * big)).r + bold), x = clamp(low / (h - 0.5 * P), 0.0, 1.0);
    float rim = min(0.20, 1.1 * l.px / h) * big, bed = big > 0 ? smoothstep(-soft, soft, low - rim * h) : 1;
    float3 pale = mix(float3(0.60, 0.68, 0.84), float3(0.045, 0.068, 0.15), l.day), core = mix(float3(0.98, 1.04, 1.14), float3(0.010, 0.085, 0.74), shine);
    float3 glow = mix(float3(0.10, 0.42, 2.0), float3(0.012, 0.085, 0.62), shine), dark = mix(float3(0.008, 0.07, 0.62), float3(0.006, 0.045, 0.38), shine); if (l.blue > 0.5) { glow = float3(0.45, 0.75, 1.35); dark = float3(0.004, 0.025, 0.27); }
    float3 on = mix(dark, mix(glow, core, smoothstep(rim, mix(0.30, 0.62, big), x)), bed), off = mix(mix(lid * 0.16, float3(0.018, 0.028, 0.075), l.day), pale * mix(1.0, mix(0.72, 1.0, smoothstep(rim, 0.7, x)), big), bed);
    float3 spill = l.lit * float3(0.02, 0.15, 0.95) * (0.50 * exp(-o * 26) + 0.12 * exp(-o * 7)) * (1 - l.day) * (1 - 0.75 * l.blue) * mix(0.45, 1.0, big) * smoothstep(-0.058, -0.024, D);
    float lip = smoothstep(-max(0.016 * l.em, l.px), 0.0, D) * (1 - in) * big; lid += 0.30 * lip * max(0.0, -g.y) * mix(float3(0.45, 0.62, 1), float3(1), l.day);
    if (l.day > 0.5) lid = mix(lid, lid * float3(0.55, 0.70, 1), l.lit * (1 - l.blue) * 0.45 * exp(-o * 16) * smoothstep(-0.058, -0.024, D));
    return shut(mix(lid + spill, mix(off, on, l.lit), in));
}
// mark: x -1 or -2 less the page of its number, y how much of it is there, z 0 unlit, 1 lit, 2 in the blue one, w the size of its letters in parts of the page. cut: x 1 for a white one by day, z how much of its trail is seen on it.
fragment float4 lumpFragment(Lump in [[stage_in]], constant Box* b [[buffer(1)]], constant Scene& s [[buffer(2)]], constant Orbit& t [[buffer(4)]], depth2d<float> map [[texture(0)]], texture2d_array<float> pages [[texture(1)]]) {
    constant Box& o = b[in.id]; int kind = int(o.ink.w); float3 n = normalize(in.n), v = normalize(s.eye.xyz - in.w);
    float3 e = smoothstep(float3(o.half_.w * 1.12), float3(o.half_.w * 0.88), o.half_.xyz - abs(in.p)); float edge = kind == 6 ? 0 : saturate(e.x + e.y + e.z - 1);
    bool inner = (uint(o.more.x) >> in.face) & 1;
    Skin k { o.ink.rgb, 0.42, 0, 0.35, 0.2, float3(0) };
    if (kind == 0 && inner) { k.base = mix(float3(0.0232, 0.1144, 0.7454), s.rim.rgb, edge); k.rough = 0.2; k.metal = 0.55; k.coat = 0.6; k.coatRough = 0; k.own = float3(0.737, 0.823, 1) * o.more.w * (1 - edge); }
    else if (kind == 6) { k.rough = 0.46; k.coat = 0.22; k.coatRough = 0.3; k.own = float3(0.0284, 0.1746, 1) * o.more.w; }
    else k.own = float3(0.05, 0.075, 0.13) * o.cut.x + float3(0.02, 0.10, 0.50) * o.more.w;
    k.rough = mix(k.rough, 0.10, edge); k.metal = mix(k.metal, 0.55, edge);
    // What the light in the seam falls on.
    if (o.more.y > 0) {
        float d = max(0.0, o.half_.y + (o.more.z > 0 ? in.p.y : -in.p.y)) * abs(o.more.z), g = o.more.y * (0.75 * exp(-d * 20) + 0.4 * exp(-d * 6));
        // More of it on the side the trail leaves from, and a gleam along that edge of the lid.
        float side = t.up.w * o.cut.z;
        if (side > 0) {
            float f = dot(n, normalize(cross(in.w, t.up.xyz))); g *= 1 - 0.25 * side * saturate(-f); g += side * o.more.y * saturate(f) * (0.55 * exp(-d * 3.2) + 0.30 * exp(-d * 9));
            if (o.more.z > 0) k.own += float3(0.30, 0.62, 1.45) * (edge * smoothstep(0.25, 0.85, f) * side * pow(1 - saturate(dot(n, v)), 2.0) * smoothstep(0.15, 0.5, dot(n, v)) * smoothstep(1.5, 4.0, o.half_.w / length(fwidth(in.o))) * 1.6);
        }
        k.base *= mix(float3(1), float3(0.10, 0.30, 1), min(1.0, g * 1.1)); k.own += float3(0.02, 0.16, 0.95) * g;
    }
    float3 du = dfdx(n), dv = dfdy(n); float bend = min(0.25, 0.5 * (dot(du, du) + dot(dv, dv))); k.rough = pow(pow(k.rough, 4) + bend, 0.25); k.coatRough = pow(pow(k.coatRough, 4) + bend, 0.25);
    float3 c = shade(s, k, n, v, dot(n, s.sun.xyz) > 0 ? lit(map, in.s) : 0, 1) + k.own;
    // The side towards the middle is lit by it.
    if (t.star.w > 0) { float q = length(in.w), f = saturate(-dot(n, in.w) / q); c += k.base * t.star.rgb * t.star.w * (1 + 16 * o.more.w) * (f + 0.25 * f * f) / (1 + 0.10 * q * q); }
    if (o.mark.x <= -2 && in.face == 2) {
        // Brighter at its far corner, or a number cut into it would look flat.
        float2 q = float2(in.p.x - in.p.z, in.p.x + in.p.z) * 0.70711 / (o.half_.x * 2.82843); float f = smoothstep(-0.5, 0.5, q.y);
        c *= mix(mix(1.34, 0.74, f) * (1 + 0.10 * exp(-dot(q, q) * 18)), mix(0.96, 0.80, f), o.cut.x);
        float2 uv = float2(in.o.x - in.o.z, in.o.x + in.o.z) * 0.70711 / (o.half_.x * 2.82843) * (0.47 / (0.5 * (1 - 1.12 * o.half_.w / o.half_.x) * 0.82)) + 0.5, wx = dfdx(uv), wy = dfdy(uv);
        if (o.mark.y > 0.001 && all(abs(uv - 0.5) < 0.49)) {
            Lid l; l.page = uint(-o.mark.x - 1.5); l.em = o.mark.w; l.day = o.cut.x; l.blue = saturate(o.mark.z - 1); l.lit = min(o.mark.z, 1.0); l.px = max(length(wx), length(wy)); l.lod = max(0.0, log2(l.px * 384) - 2); l.base = c; l.wx = wx; l.wy = wy;
            float3 sum = 0; for (float2 a : { float2(-0.125, -0.375), float2(0.375, -0.125), float2(0.125, 0.375), float2(-0.375, 0.125) }) sum += digit(pages, l, uv + wx * a.x + wy * a.y); c = mix(c, open(sum * 0.25), o.mark.y);
        }
    }
    return float4(c, 1);
}

// ---------- the light in the plane ----------
// `off`: where a point is seen, from the middle, in units of the scene.
struct Air { float4 pos [[position]]; float2 off; };
vertex Air skyLightVertex(uint v [[vertex_id]], constant Orbit& o [[buffer(4)]]) { float2 p = float2(v == 1 ? 3 : -1, v == 2 ? 3 : -1); return { float4(p, 1, 1), (p - o.unit.zw) / o.unit.xy }; }
static float span(float2 d) { return abs(d.x + d.y) * 0.70711 + abs(d.x - d.y) * 0.70711; }
static float away(constant Orbit& o, float2 p, float2 off) {
    float r = length(p), h = o.core.x; float2 d = p / max(r, 1e-4); float from = h / (max(abs(d.x + d.y), abs(d.x - d.y)) * 0.70711);
    return mix(apart(off, 2 * h, o.look.x), max(0.0, r - from), smoothstep(1.6 * h, 4.2 * h, r));
}
// The light of the middle over the whole plane. A folder stands in it and throws a shadow.
fragment float4 skyLightFragment(Air in [[stage_in]], constant Orbit& o [[buffer(4)]]) {
    float2 s = in.off, a = o.x.xy + s * (o.x.z / o.lens.w), b = o.y.xy + s * (o.y.z / o.lens.w), p = float2(s.x * b.y - s.y * b.x, a.x * s.y - a.y * s.x) / (a.x * b.y - a.y * b.x); float r = length(p);
    if (r > 7 || 1 - (o.x.z * p.x + o.y.z * p.y) / o.lens.w < 0.05) return 0;
    float lit = 1;
    for (int i = 0; i < int(o.count.x); i++) {
        float2 q = o.body[i].xy; float R = length(q); float2 e = q / max(R, 1e-4); float L = dot(p, e), l = abs(p.x * e.y - p.y * e.x), w = o.body[i].z * span(e), past = max(0.0, L - R), at = w * L / max(R, 1e-4), soft = 0.03 + 0.16 * past;
        lit *= 1 - smoothstep(R - 0.1, R + 0.2, L) * smoothstep(at + soft, at - soft, l) * exp(-past * 0.34) * 0.92;
    }
    float d = away(o, p, s), dark = 1 - lit, day = o.far.w > 0; lit = mix(lit, mix(1.0, lit, 0.55), day);
    float edge = smoothstep(7.0, 3.2, r), all = (exp(-d * 3.4) * o.core.z + exp(-d * 0.95) * o.core.w) * edge * lit * o.core.y + o.wave.y * exp(-pow((r - o.wave.x) * 4.6, 2.0)) * edge;
    if (!day) return float4(mix(o.far.rgb, o.near.rgb, smoothstep(0.0, 0.9, all)) * all, 0);
    float c = 1 - exp(-all * o.far.w), f = dark * 0.24 * smoothstep(5.6, 2.6, r) * mix(0.55, 1.0, clearOf(o, in.pos.xy, 1, -0.3, 1.8)) * o.core.y;
    return float4(mix(mix(o.far.rgb, o.near.rgb, smoothstep(0.2, 1.2, all)) * c, float3(0.10, 0.17, 0.42), f), mix(c, 1.0, f));
}
// The same light over the lower half of the middle cube itself.
struct Veil { float4 pos [[position]]; float2 p, off; };
vertex Veil veilVertex(uint v [[vertex_id]], constant Orbit& o [[buffer(4)]]) {
    uint cell = v / 6, c = v % 6; float2 q = float2(cell % 48 + (c == 1 || c == 2 || c == 4 ? 1 : 0), cell / 48 + (c == 2 || c == 4 || c == 5 ? 1 : 0)); float r = 0.03 * pow(80.0, q.y / 16), a = q.x / 48 * 6.283185; Veil out; out.p = float2(sin(a), cos(a)) * r;
    float4 at = lay(o, float3(out.p, 0)), m = lay(o, float3(0)); out.off = (at.xy / at.w - m.xy / m.w) / o.unit.xy; float e = o.core.x * 2; out.pos = put(o, at, mix(deep(o, at), deep(o, m) - out.off.y * o.look.y, smoothstep(1.6 * e, 1.0 * e, length(out.off)))); return out;
}
fragment float4 veilFragment(Veil in [[stage_in]], constant Orbit& o [[buffer(4)]]) {
    float d = away(o, in.p, in.off);
    if (o.far.w > 0) { float a = 0.62 * exp(-d * 11) * o.core.y; return float4(float3(0.16, 0.46, 1.06) * a, a); }
    float s = (exp(-d * 6.5) * 0.46 + exp(-d * 1.7) * 0.16) * o.core.y; return float4(mix(o.far.rgb, o.near.rgb, smoothstep(0.0, 0.5, s)) * s * 1.05, 0);
}

// A ray from the seam of the middle into that of a folder: one soft light, bright in its middle, without an edge.
struct Beam { float4 pos [[position]]; float2 off, end; float across, wide, go; float power [[flat]]; float edge [[flat]]; };
vertex Beam beamVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Orbit& o [[buffer(4)]]) {
    Beam out; float2 q = o.body[i].xy; float R = max(length(q), 0.01), L = float(v >> 1) / 48 * R, k = float(v & 1) * 2 - 1, h = o.core.x, g = o.body[i].z; float2 e = q / R, n = float2(e.y, -e.x);
    out.go = clamp((L - h) / max(R - h - g, 0.1), 0.0, 1.0); out.wide = mix(0.60 * h, 0.62 * g, smoothstep(0.0, 1.0, out.go)); out.across = k * out.wide * 1.7; out.power = o.body[i].w + 0.9 * o.warm[i].x; out.edge = o.warm[i].y;
    float4 p = lay(o, float3(e * L + n * out.across, 0)), m = lay(o, float3(0)), c = lay(o, float3(q, 0)); out.off = (p.xy / p.w - m.xy / m.w) / o.unit.xy; out.end = (p.xy / p.w - c.xy / c.w) / o.unit.xy;
    float z = deep(o, p), E = h * 2; z = mix(z, deep(o, m) - out.off.y * o.look.y, smoothstep(1.6 * E, 1.0 * E, length(out.off))); z = mix(z, deep(o, c) - out.end.y * o.look.y, smoothstep(1.5 * out.edge, 0.8 * out.edge, length(out.end))); out.pos = put(o, p, z); return out;
}
// `isOver`: over the cube in the middle, by day in another blue, or it would turn grey.
static float4 beam(Beam in, constant Orbit& o, bool isOver) {
    float x = in.across / in.wide, edge = smoothstep(1.7, 1.2, abs(x)), body = exp(-x * x * 3.4) * edge, core = exp(-x * x * 16) * edge, from = apart(in.off, o.core.x * 2, o.look.x), to = apart(in.end, in.edge, o.look.x) / in.edge, run = 0.22 + 0.78 * exp(-in.go * 2);
    float k = in.power * o.core.y * mix(0.25, 1.0, clearOf(o, in.pos.xy, 0.8, -0.2, 1.2)), all = ((body * 0.46 + core * 0.40) * run + body * 0.30 * exp(-to * 3.2)) * k, seam = body * (0.75 * exp(-from * 4.6) + 0.50 * exp(-to * 7)) * k * 0.8;
    if (o.far.w <= 0) return float4(mix(o.far.rgb, o.near.rgb, smoothstep(0.0, 0.9, all)) * all + o.hot.rgb * seam, 0);
    float a = 1 - exp(-(all * 1.25 + seam * 1.3) * o.far.w); if (isOver) { a *= 0.62 * exp(-from * 2.6); return float4(float3(0.16, 0.46, 1.06) * a, a); }
    return float4(mix(o.far.rgb, o.near.rgb, smoothstep(0.2, 1.2, all + seam)) * a, a);
}
fragment float4 beamFragment(Beam in [[stage_in]], constant Orbit& o [[buffer(4)]]) { return beam(in, o, false); }
fragment float4 beamOverFragment(Beam in [[stage_in]], constant Orbit& o [[buffer(4)]]) { return beam(in, o, true); }

// The way a folder has come. The light leaves its seam as wide as that, draws together and thins out along the orbit.
struct Trail { float4 pos [[position]]; float2 off; float across, back, wide, way; float4 own [[flat]]; float4 stop [[flat]]; float rear [[flat]]; float power [[flat]]; };
vertex Trail trailVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Orbit& o [[buffer(4)]]) {
    Trail out; float4 g = o.ring[i]; out.own = o.own[i]; g.z = max(g.z, 0.002); out.own.z = max(out.own.z, 0.002); // a cube that is only coming has no size yet
    out.rear = smoothstep(-0.05, 0.55, -sin(g.y)); out.stop = o.stop[i]; out.power = g.w; float k = float(v & 1) * 2 - 1, s = float(v >> 1) / 240 * 6.283185, L = s * g.x, u = L / g.z;
    float w = out.own.x > 0 ? g.z * (mix(1.05 * exp(-u / 2.4), 1.45 * exp(-u * u / 3.6) + 0.30 * exp(-u / 2.6), out.rear) + 0.42 * exp(-s / 1.5)) : 0; w = max(w, max(0.030, o.look.z));
    float r = g.x + k * w, a = g.y - s; float4 c = lay(o, float3(sin(g.y), cos(g.y), 0) * g.x), p = lay(o, float3(sin(a) * r, cos(a) * r, 0));
    out.off = (p.xy / p.w - c.xy / c.w) / o.unit.xy; out.across = k * w; out.wide = w; out.back = s; out.way = u;
    float e = out.own.z; out.pos = put(o, p, mix(deep(o, p), deep(o, c) - out.off.y * o.look.y, smoothstep(1.5 * e, 0.8 * e, length(out.off)))); return out;
}
fragment float4 trailFragment(Trail in [[stage_in]], constant Orbit& o [[buffer(4)]]) {
    float clear = clearOf(o, in.pos.xy, 0.8, -0.2, 1.2), x = in.across / in.wide, px = fwidth(in.across), all = 0.10 * exp(-pow(in.across / max(0.010, px * 0.8), 2.0)) * smoothstep(0.62, 1.25, length(in.off) / in.own.z), seam = 0, tip = 0, lid = o.look.x;
    if (in.own.x > 0) {
        float high = (in.off.y - clamp(in.off.y, 0.0, 0.5 * in.own.z * sqrt(1 - lid * lid))) / lid, over = max(0.0, max(abs(in.off.x + high), abs(in.off.x - high)) * 0.70711 / in.own.z - 0.5), flat_ = apart(in.off, in.own.z, lid) / in.own.z, out_ = mix(over, flat_, in.rear);
        float soft = exp(-x * x * 3.6) * smoothstep(1.0, 0.72, abs(x)) * smoothstep(0.35 * in.rear, 1.2 + 0.2 * in.rear, in.way);
        // The lid stands higher than the light: behind it lies a short shadow.
        float under = 1 - 0.62 * in.rear * exp(-over * 7) * smoothstep(0.02, 0.30, flat_ - over);
        float left = (1 - in.stop.y * smoothstep(max(in.stop.x - 0.55, in.stop.x * 0.3), in.stop.x, in.back)) * (1 - in.stop.w * smoothstep(max(in.stop.z - 0.55, in.stop.z * 0.3), in.stop.z, in.back));
        float stream = soft * 0.78 * exp(-in.back / 1.15) * left * under, core = exp(-x * x * 22) * exp(-in.back / 1.8) * left * under * smoothstep(0.2, 1.4, in.way);
        seam = soft * exp(-out_ * 5.2) * 0.846 * step(in.back, 3.0) * under; tip = soft * exp(-flat_ * 24) * step(in.back, 3.0); all += (stream + core * 0.55) * (1 + 0.8 * in.own.y);
    }
    all *= in.power * mix(0.20, 1.0, clear); seam *= in.power * mix(0.30, 1.0, clear) * in.own.x;
    if (o.far.w <= 0) return float4(mix(o.far.rgb, o.near.rgb, smoothstep(0.0, 0.9, all)) * all + o.hot.rgb * seam, 0);
    float a = 1 - exp(-(all * 1.1 + seam * 1.6) * o.far.w); return float4(mix(mix(o.far.rgb, o.near.rgb, smoothstep(0.2, 1.2, all)), o.hot.rgb, 0.75 * tip) * a, a);
}

// The light of the middle is soft: drawn at half the size it looks the same.
fragment float4 spreadFragment(Page in [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(3)]]) { return t.sample(smooth_, in.pos.xy / s.window.xy); }
// The whole window at once: light without a cube behind it counts too.
fragment float4 orbitLastFragment(Page in [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(0)]], texture2d<float> glow [[texture(1)]]) {
    float4 c = t.read(uint2(in.pos.xy)); float2 uv = in.pos.xy / s.window.xy, e = smoothstep(0.0, 0.16, min(uv, 1 - uv));
    return float4(finish(c.rgb + room(s, in.pos.xy) * (1 - c.a) + glow.sample(smooth_, uv).rgb * (s.window.z * e.x * e.y)) + grain(in.pos.xy), 1);
}
"""
