/// The pictures of `Intro`: light on the glass of the screen, seven plates of glass that become the cube, and the home page that the light leaves behind.
/// Lengths on the screen are its heights, the middle is 0 and up is plus. In the room the cube is 4 wide.
let introShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct Edge { float4 box, act; };   // middle and half size of a window; corner, where the light begins, how far it has run, how strong it is
struct Plate {
    float4x4 place;
    float4 half_;         // xyz, w how round its edges are
    float4 how;           // x how hard, y light at its edges, z how far it is a piece, w how far it is home
    float4 more;          // x cut in two, y light inside
};
struct Scene {
    float4x4 view;        // world to clip
    float4x4 sunView;     // world to shadow map
    float4 eye;           // xyz
    float4 sun;           // xyz direction, w how much of the room the cube mirrors
    float4 screen;        // size in pixels, z time in bars, w how dark the glass is
    float4 act;           // x how far the light has run along the lanes, y how far the pieces part, z light in the joints, w light where the halves lie on each other
    float4 cube;          // x how round its edges are, y how far it stands as in the app, z how far it hops, w how much of the plates is there
    float4 glow;          // x behind the cube, y from which brightness on light spreads, z how much of it
    float4 drop;          // xy where it falls, z how far it has fallen, w the flash
    float4 ring;          // x whether any of it is there, y how wide, z how strong, w the sheen it leaves
    float4 hand;          // the pointer, z how much it stirs, w seconds
    float4 window;        // half size and corner of the window, w how far the light has climbed over it
    float4 way;           // xy the middle of the window on the way there, z how far the glass has become it, w 1 in the light look
    float4 aim;           // the middle of the room
    float4 burst;         // x how strong it is, y how far its wave has run, z how strong that is
    Edge edges[13];
    Plate plates[7];
};
struct Corner { packed_float3 side; packed_float3 n; float face; };
struct Piece {
    float4 at;            // xyz, w how round
    float4 half_;         // xyz, w 1 for a half
    float4 to;            // xyz when the cube is open, w how late it goes
};
struct Grain {
    float4 at;            // xy on the glass, z when it lights up, w a chance
    float4 chance;        // xyz, w on which plate it lies
};

constexpr sampler smooth_(filter::linear, address::clamp_to_edge);
constexpr sampler hard_(filter::nearest, address::clamp_to_edge);
constant float lead = 3.25, half_turn = 3.14159, k2 = 0.70710678;

// Pictures are counted from above, and everything here from below.
static float3 seen(texture2d<float> t, float2 uv) { return t.sample(smooth_, float2(uv.x, 1.0 - uv.y), level(0.0)).rgb; }
static float sat(float x) { return clamp(x, 0.0, 1.0); }
static float s5(float x) { x = sat(x); return x * x * x * (x * (x * 6.0 - 15.0) + 10.0); }
static float chance(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float line(float d, float w, float px) { return (1.0 - smoothstep(w, w + px * 1.2, d)) * min(1.0, w * 2.0 / (px + 0.0001) + 0.35); }
static float4 deep(float4 p) { p.z = (p.z + p.w) * 0.5; return p; }
/// How far a point is from the edge of a box with round corners.
static float off(float2 p, float2 h, float r) { float2 q = abs(p) - h + r; return length(max(q, float2(0.0))) + min(max(q.x, q.y), 0.0) - r; }

/// What polished things mirror: a dark room with one window and a streak of blue.
static float3 room(float3 r) {
    float3 c = mix(float3(0.010, 0.016, 0.045), float3(0.05, 0.08, 0.19), sat(r.y * 0.5 + 0.5));
    float2 a = float2(dot(r, float3(0.82, 0.0, 0.57)), dot(r, float3(0.33, 0.81, -0.48)));
    float ahead = step(0.0, dot(r, float3(-0.46, 0.58, 0.67)));
    c += float3(0.95, 1.0, 1.15) * 2.6 * ahead * smoothstep(0.40, 0.30, abs(a.x)) * smoothstep(0.30, 0.20, abs(a.y));
    c += float3(0.35, 0.55, 1.3) * 0.9 * smoothstep(0.90, 0.985, dot(r, normalize(float3(0.95, 0.15, 0.1))));
    return c;
}
/// How much of the sun gets there: soft far from what stands in its way, sharp near it.
static float lamp(constant Scene& s, texture2d<float> shade, float3 p, float3 n, float2 at) {
    float4 q = s.sunView * float4(p + n * 0.05, 1.0);
    float3 m = q.xyz / q.w * 0.5 + 0.5;
    if (m.x < 0.0 || m.y < 0.0 || m.x > 1.0 || m.y > 1.0) return 1.0;
    float turn = fract(52.9829189 * fract(dot(at, float2(0.06711056, 0.00583715)))) * 6.2832, sum = 0.0, count = 0.0;
    for (int i = 0; i < 12; i++) {
        float a = turn + float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 12.0) * 0.035;
        float2 u = m.xy + float2(cos(a), sin(a)) * r;
        float d = shade.sample(hard_, float2(u.x, 1.0 - u.y), level(0.0)).r;
        if (d < m.z - 0.002) { sum += d; count += 1.0; }
    }
    if (count < 0.5) return 1.0;
    float w = clamp((m.z - sum / count) * 0.55, 0.0012, 0.035), open = 0.0;
    for (int i = 0; i < 24; i++) {
        float a = turn + float(i) * 2.39996, r = sqrt((float(i) + 0.5) / 24.0) * w;
        float2 u = m.xy + float2(cos(a), sin(a)) * r;
        open += step(m.z - 0.0015 - r * 0.25, shade.sample(hard_, float2(u.x, 1.0 - u.y), level(0.0)).r);
    }
    return open / 24.0;
}
static float3 lit(constant Scene& s, float3 ink, float3 n, float3 v, float sun) {
    float d = max(0.0, dot(n, s.sun.xyz));
    float3 c = ink * (float3(0.17, 0.19, 0.26) * (0.85 + 0.3 * n.y) + float3(1.22, 1.17, 1.10) * d * sun);
    float f = 0.06 + 0.65 * pow(1.0 - sat(-dot(v, n)), 5.0);
    return c + room(reflect(v, n)) * f * s.sun.w;
}

// MARK: The glass of the screen

/// Where a point is along the edge of a box, counted from its upper left corner.
static float along(float2 q, float2 h) {
    float2 a = abs(q) - h;
    float in_ = max(a.x, a.y);
    if (in_ < 0.0) q *= h / max(h + in_, float2(0.001));
    q = clamp(q, -h, h);
    if (a.y > a.x) return q.y > 0.0 ? q.x + h.x : 2.0 * h.x + 2.0 * h.y + h.x - q.x;
    return q.x > 0.0 ? 2.0 * h.x + h.y - q.y : 4.0 * h.x + 2.0 * h.y + q.y + h.y;
}
/// The drop of light, its ring, the sheen behind it and the edges of the windows that it wakes.
static float4 opening(constant Scene& s, float2 p) {
    float3 c = float3(0.0);
    float a = 0.0;
    float2 q = p - s.drop.xy;
    float d = length(q) + 0.00001, size = mix(0.085, 0.0055, s.drop.z * s.drop.z);
    c += float3(0.35, 0.75, 2.6) * exp(-d * d / (size * size)) * smoothstep(0.0, 0.5, s.drop.z) * mix(0.25, 2.2, s.drop.z) * step(s.drop.z, 0.9999);
    c += float3(0.45, 0.85, 2.6) * (exp(-d * d * 1400.0) * 2.4 + exp(-d * 13.0) * 0.55) * s.drop.w;
    float x = s.ring.y - d;
    if (x > -0.02 && s.ring.z > 0.0) {
        float k = 0.55 + 0.45 * dot(q / d, float2(-0.5, 0.866));
        float3 X = float3(x - 0.0035, x, x + 0.0035);
        float3 w = sin(X * 92.0) * exp(-max(X, float3(0.0)) * 8.0) * smoothstep(float3(-0.004), float3(0.006), X) * s.ring.z;
        c += max(w, float3(0.0)) * k * float3(0.34, 0.46, 0.80) * 0.62;
        a += max(0.0, -w.y) * (0.35 + 0.65 * k) * 0.30;
        c += float3(0.30, 0.62, 2.3) * exp(-abs(x - 0.012) * 170.0) * s.ring.z * 0.85;
    }
    float past = smoothstep(0.02, 0.30, x) * s.ring.w;
    if (past > 0.0) {
        float b = dot(p - s.hand.xy * 0.75, float2(0.80, 0.60)), g = exp(-pow((b + 0.06) / 0.075, 2.0)) + 0.55 * exp(-pow((b - 0.10) / 0.022, 2.0));
        c += float3(0.30, 0.42, 0.72) * g * past * 0.24;
        c += float3(0.20, 0.40, 1.10) * exp(-dot(p - s.hand.xy, p - s.hand.xy) * 70.0) * past * (0.10 + 0.5 * s.hand.z);
    }
    // The burst: one wide wave that leaves the cube and wakes every edge it passes, those of all windows at once.
    float from = s.burst.y - length(p), wave = s.burst.z;
    if (wave > 0.0) {
        float k = dot(p / (length(p) + 0.00001), float2(-0.5, 0.866));
        c += (float3(0.30, 0.62, 2.3) * exp(-abs(from) * 26.0) * 0.55 + float3(0.55, 0.8, 1.5) * exp(-abs(from) * 120.0) * (0.5 + 0.3 * k) + float3(0.02, 0.09, 0.55) * exp(-max(from, 0.0) * 3.2) * smoothstep(-0.03, 0.05, from) * 0.5) * wave * (1.0 - 0.45 * sat(s.burst.y));
    }
    // From front to back: what lies under another window stays dark.
    float open = 1.0;
    for (int i = 0; i < 13; i++) {
        float4 r = s.edges[i].box, t = s.edges[i].act;
        if (r.z <= 0.0) break;
        float2 h = r.zw, o = p - r.xy;
        float e = off(o, h, t.x);
        if (wave > 0.0 && abs(e) < 0.14 && open > 0.0) {
            float px = 1.0 / s.screen.y, thin = 1.0 - smoothstep(px * 0.8, px * 2.6, abs(e));
            c += (float3(0.35, 0.75, 2.6) * thin * 1.7 + float3(0.05, 0.18, 1.1) * exp(-abs(e) * 42.0) * 0.55) * smoothstep(-0.01, 0.03, from) * (0.45 + 1.3 * exp(-max(from, 0.0) * 5.0)) * wave * open;
        }
        if (t.w > 0.0 && abs(e) < 0.14 && open > 0.0) {
            float whole = 2.0 * (h.x + h.y), z = abs(along(o, h) - t.y);
            z = min(z, 2.0 * whole - z) / whole;
            float on = smoothstep(0.0, 0.05, t.z - z), wide = smoothstep(0.0, 0.20, t.z - z + 0.04), runs = 1.0 - smoothstep(1.0, 1.15, t.z);
            float head = exp(-abs(t.z - 0.03 - z) * 20.0) * on * runs, halo = exp(-pow((t.z - 0.05 - z) * 9.0, 2.0)) * runs;
            float px = 1.0 / s.screen.y, thin = 1.0 - smoothstep(px * 0.8, px * 2.2, abs(e)), soft = exp(-abs(e) * 62.0);
            c += ((float3(0.12, 0.42, 2.4) * thin * 1.5 * on + float3(0.03, 0.13, 0.95) * soft * 0.34 * wide) * t.w + float3(0.7, 1.1, 2.4) * (thin * head + soft * 0.38 * halo)) * open;
        }
        open *= smoothstep(-0.001, 0.001, e);
    }
    return float4(c, min(a, 0.6));
}
/// The dark glass over the desktop. It draws together into the window of the app.
static float4 veil(constant Scene& s, float2 at) {
    float as = s.screen.x / s.screen.y, win = s.way.z, px = 1.0 / s.screen.y;
    float2 p = at - s.way.xy;
    float d = length(p);
    float3 c = mix(float3(0.0130, 0.0300, 0.1180), float3(0.0022, 0.0042, 0.0150), smoothstep(0.0, 0.85, d * (1.0 + 0.9 * win)));
    float e = off(p, mix(float2(as * 0.5 + 0.04, 0.54), s.window.xy, win), mix(0.014, s.window.z, win));
    float in_ = 1.0 - smoothstep(-px * 0.5, px * 0.5, e), a = s.screen.w * mix(1.0 - 0.10 * smoothstep(0.3, 0.9, d), 1.0, win);
    c += float3(0.02, 0.10, 0.62) * exp(-d * d * 9.0) * s.glow.x;
    c += float3(0.05, 0.08, 0.17) * smoothstep(px * 2.5, 0.0, abs(e + px)) * win;
    c = mix(c, mix(float3(0.20, 0.33, 0.68), float3(0.10, 0.18, 0.46), smoothstep(0.0, 0.55, d / max(s.window.y * 2.0, 0.1) * 0.7)), s.way.w * 0.85 * smoothstep(0.35, 1.0, win));
    float shade = 0.42 * exp(-max(e, 0.0) * 26.0) * win;
    return mix(float4(0.0, 0.0, 0.0, shade), float4(c, 1.0) * a, in_);
}

struct Page { float4 pos [[position]]; float2 uv; };
vertex Page pageVertex(uint v [[vertex_id]]) {
    float2 p = float2(float((v << 1) & 2), float(v & 2));
    return { deep(float4(p * 2.0 - 1.0, 0.0, 1.0)), p };
}
fragment float4 glassFragment(Page i [[stage_in]], constant Scene& s [[buffer(2)]]) {
    float2 p = (i.uv - 0.5) * float2(s.screen.x / s.screen.y, 1.0);
    float4 v = veil(s, p);
    if (s.ring.x <= 0.0) return v;
    float4 o = opening(s, p);
    return float4(v.rgb * (1.0 - o.a) + o.rgb, 1.0 - (1.0 - v.a) * (1.0 - o.a));
}

// MARK: The plates

struct Glass {
    float4 pos [[position]];
    float3 w [[centroid_perspective]], n [[centroid_perspective]], p [[centroid_perspective]];
    float3 half_ [[flat]];
    float4 how [[flat]];
    float3 more [[flat]];
};
/// Each twice: first its far walls and then the near ones.
vertex Glass plateVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Corner* c [[buffer(0)]], constant Scene& s [[buffer(2)]]) {
    Plate o = s.plates[i / 2];
    Corner k = c[v];
    Glass out;
    float3 n = float3(k.n);
    out.p = float3(k.side) * (o.half_.xyz - o.half_.w) + n * o.half_.w;
    out.w = (o.place * float4(out.p, 1.0)).xyz;
    out.n = (o.place * float4(n, 0.0)).xyz;
    out.half_ = o.half_.xyz; out.how = o.how; out.more = float3(o.more.xy, float(i & 1));
    out.pos = deep(s.view * float4(out.w, 1.0));
    return out;
}
fragment float4 plateFragment(Glass i [[stage_in]], constant Scene& s [[buffer(2)]], bool isFront [[front_facing]]) {
    bool isNear = i.more.z > 0.5;
    if (isFront != isNear) discard_fragment();
    float3 n = normalize(i.n), v = normalize(i.w - s.eye.xyz);
    float px = length(fwidth(i.p)) * 0.35 + 0.00001;
    float3 d3 = max(i.half_ - abs(i.p), float3(0.0));
    float low = min(d3.x, min(d3.y, d3.z)), high = max(d3.x, max(d3.y, d3.z)), d = (d3.x + d3.y + d3.z - low - high) * 0.5;
    if (i.more.x > 0.5 && d3.y > low) d = min(d, mix(9.0, abs(i.p.y) * 0.5, i.how.w));
    // The light runs along the clean lanes from the middle of the screen. Once they part, each keeps its own edge.
    float way = abs(i.w.x) * 0.62 + abs(i.w.y) * 0.5, on = mix(smoothstep(0.0, 0.9, s.act.x - way), 1.0, i.how.z);
    float head = exp(-abs(s.act.x - way - 0.25) * 2.6) * smoothstep(0.0, 0.5, s.act.x - way) * (1.0 - i.how.z);
    float l = line(d, 0.012, px * mix(0.5, 0.857, smoothstep(0.7, 1.0, i.how.w)));
    float3 g = ((float3(0.10, 0.38, 2.4) * l * 1.5 + float3(0.03, 0.13, 0.95) * exp(-d * 9.0) * 0.45) * on + float3(0.5, 0.9, 2.4) * (l + exp(-d * 14.0) * 0.3) * head * 0.9) * i.how.y * mix(0.65, 1.0, i.how.z);
    float nv = sat(abs(dot(v, n))), thick = sat(i.half_.z), hard = i.how.x;
    if (!isNear) {
        float k = (1.0 - hard) * thick;
        float3 c = float3(0.006, 0.022, 0.10) * k + min(room(reflect(v, -n)), float3(1.2)) * 0.05 * k;
        return float4(c + g * 0.30 * (1.0 - hard) * min(1.0, 0.25 + thick), 0.30 * k) * s.cube.w;
    }
    float a = mix(0.05, 0.34, thick) + 0.25 * pow(1.0 - nv, 3.0) * thick;
    float3 c = float3(0.012, 0.040, 0.170) * a * 1.5 + min(room(reflect(v, n)), float3(3.0)) * (0.05 + 0.80 * pow(1.0 - nv, 4.0)) * mix(0.30, 0.85, thick);
    // The gathered dust lights its plate from inside.
    float2 m = i.p.xy / max(i.half_.xy, float2(0.001));
    c += float3(0.02, 0.11, 0.80) * exp(-dot(m, m) * 2.6) * i.more.y * (0.22 + 0.25 * thick);
    c = mix(c, lit(s, float3(0.022, 0.058, 0.230), n, v, 1.0) + float3(0.02, 0.10, 0.70) * 0.12, hard);
    return float4(c + g, mix(a, 1.0, hard)) * s.cube.w;
}

// MARK: The dust

struct Speck { float4 pos [[position]]; float2 q; float3 ink; };
/// Every grain belongs to the part of the screen it lies on. Each swarm turns about its own middle and leaves the lanes clean. Then it fills its piece, and at home it lies down along the edges.
vertex Speck dustVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Grain* all [[buffer(0)]], constant Scene& s [[buffer(2)]]) {
    Grain o = all[i];
    float3 by = o.chance.xyz;
    float2 corner = float2((v == 1 || v == 2 || v == 4) ? 1.0 : -1.0, (v == 2 || v == 4 || v == 5) ? 1.0 : -1.0);
    float time = s.hand.w, bar = s.screen.z, b = bar - lead;
    float2 r = o.at.xy + float2(sin(time * 0.9 + by.x * 6.28), cos(time * 0.7 + by.y * 6.28)) * 0.045;
    // It makes way for the hand.
    float2 m = r - s.hand.xy * 10.0;
    float md = dot(m, m);
    r += m / sqrt(md + 0.01) * s.hand.z * 0.9 * exp(-md * 0.55);
    // Two at the left, three in the middle, two at the right.
    int id = int(o.chance.w + 0.5);
    Plate t = s.plates[id];
    float wide = 10.0 * s.screen.x / s.screen.y, column = id == 0 || id == 3 ? 0.0 : id == 1 || id == 4 ? 2.0 : 1.0, row = id == 3 || id == 4 || id == 6 ? 0.0 : id == 5 ? 2.0 : 1.0;
    float2 h = float2(wide / 6.0, column == 1.0 ? 5.0 / 3.0 : 2.5), middle = float2((column - 1.0) * wide / 3.0, column == 1.0 ? (1.0 - row) * 10.0 / 3.0 : 2.5 - 5.0 * row);
    float2 z0 = (r - middle) / h;
    float f = sat((b + 0.60 - 0.35 * by.z - 0.25 * (1.0 - max(abs(z0.x), abs(z0.y)))) / 1.35), e5 = s5(f), far = length(z0);
    float turn = (column == 2.0 ? -1.0 : 1.0) * (2.4 * e5 + 0.35 * max(0.0, b - 0.2)) / max(1.0, far * 0.8), ca = cos(turn), sa = sin(turn);
    float2 z1 = z0 / max(far, 0.001) * 0.80 * pow(by.x, 0.72) * mix(min(h.x, h.y) / h, float2(1.0), t.how.z), z = mix(z0, z1, e5);
    z = float2(z.x * ca - z.y * sa, z.x * sa + z.y * ca);
    z = mix(z, clamp(z, -1.0, 1.0), t.how.z);
    float after = max(0.0, b - 3.25), out = 1.0 - exp(-max(0.0, after - 0.05 * by.z) * (1.5 + 2.6 * by.z)), lies = s5(t.how.x * 1.5 - 0.5 * by.z), side = o.at.w * 2.0 - 1.0;
    float3 p = float3(z, side * 0.7 * t.how.z) * mix(1.0, 1.25, t.how.z);
    float edge = floor(fract(by.y * 97.0) * 12.0), axis = floor(edge / 4.0), which = edge - 4.0 * floor(edge / 4.0);
    float3 on = float3(side, (which - 2.0 * floor(which / 2.0)) * 2.0 - 1.0, floor(which / 2.0) * 2.0 - 1.0);
    on = axis < 0.5 ? on : axis < 1.5 ? on.zxy : on.yzx;
    p = mix(p, on, lies) * t.half_.xyz + out * 5.4 * (float3(side * 0.5 + 0.5, by.z, fract(by.z * 57.0)) * 2.0 - 1.0);
    float3 w = (t.place * float4(p, 1.0)).xyz;
    float there = sat((bar - o.at.z) / 0.10), flash = exp(-max(0.0, bar - o.at.z) * 5.0);
    float a = there * (0.50 + 0.30 * sin(time * (2.0 + 3.0 * by.z) + by.x * 40.0) + 1.8 * flash + 1.1 * sin(half_turn * f));
    // What the hardening walls hide, and what the edges take over. With the burst it flies out of the joints.
    float faces = smoothstep(-0.05, 0.35, dot(normalize(w - s.aim.xyz + float3(0.0001)), normalize(s.eye.xyz - s.aim.xyz)));
    a *= (1.0 - sat((after - 0.30 * by.z) / 0.62)) * (1.0 + 5.0 * s.burst.x) * mix(1.0, 0.72, t.how.z) * mix(1.0, faces * max(1.0 - s5(t.how.w * 2.6 - 1.6), smoothstep(0.03, 0.13, after)), t.how.x);
    float big = by.z * by.z * by.z;
    Speck o_;
    o_.pos = s.view * float4(w, 1.0);
    o_.q = corner;
    o_.ink = mix(float3(0.025, 0.16, 2.0), float3(0.40, 0.80, 2.6), 0.45 * flash + 0.35 * big) * a * 1.5;
    float size = (0.0010 + 0.0021 * big + 0.0005 * f) * 2.6 * 23.5 / o_.pos.w * (1.0 - 0.22 * t.how.z);
    if (a < 0.004) o_.pos = float4(0.0, 0.0, -9.0, 1.0);
    o_.pos.xy += corner * size * 2.0 * float2(s.screen.y / s.screen.x, 1.0) * o_.pos.w;
    o_.pos = deep(o_.pos);
    return o_;
}
fragment float4 dustFragment(Speck i [[stage_in]]) {
    float d = dot(i.q, i.q);
    return float4(i.ink * (exp(-d * 7.0) - 0.0009) * step(d, 1.0), 0.0);
}

// MARK: The cube

static float3 turned(float3 p) { return float3((p.x - p.z) * k2, p.y, (p.x + p.z) * k2); }
static float3 stands(constant Scene& s, constant Piece& o, float3 v, float3 n) {
    float g = clamp(s.act.y * 1.35 - o.to.w * 0.35, 0.0, 1.3);
    float3 h = o.half_.xyz, rest = o.at.xyz + sign(o.at.xyz) * 0.0175;
    float r = o.at.w * s.cube.x;
    // At rest the plates of the apps lie in the cube, as they do in the app.
    if (h.x < 0.1) rest.x += 0.03;
    if (h.z < 0.1) rest.z += 0.03;
    float3 p = (v * (h - r) + n * r + mix(mix(o.at.xyz, o.to.xyz, g), rest, s.cube.y)) * 2.0;
    return turned(p) + float3(0.0, s.cube.z, -2.8284271);
}
struct Solid {
    float4 pos [[position]];
    float3 w [[centroid_perspective]], n [[centroid_perspective]], r [[centroid_perspective]], p [[centroid_perspective]];
    float3 half_ [[flat]];
    float isHalf [[flat]];
};
vertex Solid boxVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Corner* c [[buffer(0)]], constant Piece* all [[buffer(1)]], constant Scene& s [[buffer(2)]]) {
    constant Piece& o = all[i];
    float3 side = float3(c[v].side), n = float3(c[v].n);
    float r = o.at.w * s.cube.x;
    Solid out;
    out.w = stands(s, o, side, n);
    out.n = turned(n);
    out.p = side * (o.half_.xyz - r) + n * r;
    out.r = out.p + o.at.xyz;
    out.half_ = o.half_.xyz; out.isHalf = o.half_.w;
    out.pos = deep(s.view * float4(out.w, 1.0));
    return out;
}
vertex float4 shadeVertex(uint v [[vertex_id]], uint i [[instance_id]], constant Corner* c [[buffer(0)]], constant Piece* all [[buffer(1)]], constant Scene& s [[buffer(2)]]) {
    return deep(s.sunView * float4(stands(s, all[i], float3(c[v].side), float3(c[v].n)), 1.0));
}
/// The nearest joint on this face: on the axis the face looks along there is none.
static float joint(float3 d, float3 n) { return min(d.x + step(0.6, abs(n.x)) * 9.0, min(d.y + step(0.6, abs(n.y)) * 9.0, d.z + step(0.6, abs(n.z)) * 9.0)); }
fragment float4 boxFragment(Solid i [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> shade [[texture(0)]]) {
    float3 n = normalize(i.n), v = normalize(i.w - s.eye.xyz), p = i.r, a = abs(i.p) - i.half_;
    float px = length(fwidth(i.p)) * 0.6 + 0.00001;
    // As the piece itself has it, and whether this face looks inwards.
    float3 own = float3((n.x + n.z) * k2, n.y, (n.z - n.x) * k2);
    bool isTile = min(i.half_.x, i.half_.z) < 0.2;
    float in_ = own.y > 0.6 ? step(p.y, 0.93) : own.z > own.x ? step(p.z, 0.93) : step(p.x, 0.93);
    if (own.y < -0.5 || own.x + own.z < -0.3) in_ = 1.0;
    if (isTile) in_ = 0.0;
    // Flat as the glass was, until its edges grow round.
    float round_ = sat(s.cube.x * 1.6 - 0.15);
    float3 q = abs(own), flat_ = q.x > q.y && q.x > q.z ? float3(sign(own.x), 0.0, 0.0) : q.y > q.z ? float3(0.0, sign(own.y), 0.0) : float3(0.0, 0.0, sign(own.z));
    n = normalize(mix(turned(flat_), n, round_));
    float sun = dot(n, s.sun.xyz) > 0.0 ? lamp(s, shade, i.w + turned(flat_) * 0.10 * (1.0 - round_), n, i.pos.xy) : 1.0;
    float3 c = min(lit(s, float3(0.022, 0.058, 0.230), n, v, sun), float3(2.0));
    float parts = sat(s.act.y * 3.0), edge = joint(-a, own);
    c += float3(0.02, 0.10, 0.70) * (0.12 + 0.5 * exp(-edge * 7.0) * parts) * (1.0 - in_);
    // The two halves of a piece lie on light.
    float e = -max(max(min(a.x, max(a.y, a.z)), min(a.y, max(a.x, a.z))), min(a.z, max(a.x, a.y)));
    float slit = i.isHalf > 0.5 && abs(own.y) > 0.6 && abs(abs(p.y) - 0.5) < 0.1 ? 1.0 : 0.0;
    c = mix(c, mix(float3(0.007, 0.050, 0.47), float3(0.16, 0.46, 2.1) * (0.55 + 0.45 * exp(-max(0.0, e) * 3.0)), slit) * s.act.w * 0.9, in_ * parts);
    // The joints of the plates are still to be seen until the cube opens.
    if (in_ < 0.5) {
        float3 b = abs(p);
        float most = max(b.x, max(b.y, b.z)), least = min(b.x, min(b.y, b.z)), d = min(abs(1.0 - (b.x + b.y + b.z - most - least)), abs(isTile ? joint(b, own) : edge));
        c += (float3(0.10, 0.38, 2.4) * line(d, 0.012, px) * 1.5 + float3(0.03, 0.13, 0.95) * exp(-d * 9.0) * 0.45) * s.act.z;
        // In the burst they are white with light, and the faces are full of it.
        c += (float3(2.6, 2.3, 1.6) * line(d, 0.016, px) + float3(0.20, 0.34, 0.9) * exp(-d * 16.0) + float3(0.05, 0.13, 0.60)) * s.burst.x;
        c += float3(0.02, 0.10, 0.75) * exp(-edge * 11.0) * parts * 0.22 * s.act.w * (isTile ? 0.0 : 1.0);
        c += float3(0.03, 0.15, 0.95) * exp(-abs(abs(p.y) - 0.5) * 9.0) * parts * 0.8 * (i.isHalf > 0.5 && own.y < 0.6 ? 1.0 : 0.0);
    }
    return float4(c, 1.0);
}

// MARK: The light around, and all of it together

static float3 nine(texture2d<float> t, float2 uv, float from) {
    float2 p = 1.0 / float2(t.get_width(), t.get_height());
    float3 sum = float3(0.0);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) sum += max(float3(0.0), min(seen(t, uv + float2(float(x), float(y)) * p), float3(20.0)) - from) * (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0);
    return sum / 16.0;
}
fragment float4 brightFragment(Page i [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(0)]]) { return float4(nine(t, i.uv, s.glow.y), 1.0); }
fragment float4 smallFragment(Page i [[stage_in]], texture2d<float> t [[texture(0)]]) { return float4(nine(t, i.uv, 0.0), 1.0); }
fragment float4 largeFragment(Page i [[stage_in]], texture2d<float> t [[texture(0)]], texture2d<float> wide [[texture(1)]]) { return float4(mix(seen(t, i.uv), nine(wide, i.uv, 0.0), 0.62), 1.0); }

/// The light of the joints drawn out away from the middle of the cube, in two strides: each step of the second goes 0.0787 of what is left of the way, and the first fills the way between two of them, so that no step is ever seen.
static float2 inwards(constant Scene& s, float2 uv) { float4 k = s.view * float4(s.aim.xyz, 1.0); return k.xy / k.w * 0.5 + 0.5 - uv; }
fragment float4 nearRaysFragment(Page i [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(0)]]) {
    float2 by = inwards(s, i.uv) * 0.0787 / 24.0;
    float3 sum = float3(0.0);
    for (int j = 0; j < 24; j++) sum += min(seen(t, i.uv + by * float(j)), float3(5.0));
    return float4(sum / 24.0, 1.0);
}
fragment float4 raysFragment(Page i [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(0)]]) {
    float2 by = inwards(s, i.uv);
    float3 sum = float3(0.0);
    float w = 1.0, all = 0.0, left = 1.0;
    for (int j = 0; j < 24; j++) { sum += seen(t, i.uv + by * (1.0 - left)) * w; all += w; w *= 0.879; left *= 0.9213; }
    return float4(sum / all, 1.0);
}

static float3 soft(float3 x) { return mix(x, 0.72 + 0.28 * (1.0 - exp(-(x - 0.72) / 0.28)), step(float3(0.72), x)); }
fragment float4 lastFragment(Page i [[stage_in]], constant Scene& s [[buffer(2)]], texture2d<float> t [[texture(0)]], texture2d<float> wide [[texture(1)]], texture2d<float> home [[texture(2)]], texture2d<float> rays [[texture(3)]]) {
    float4 m = t.sample(smooth_, float2(i.uv.x, 1.0 - i.uv.y), level(0.0));
    float3 c = m.rgb + seen(wide, i.uv) * s.glow.z;
    if (s.burst.x > 0.004) c += seen(rays, i.uv) * float3(0.55, 0.8, 1.0) * s.burst.x * 2.3;
    // Light needs cover of its own, or it would vanish over a white window.
    float a = 1.0 - (1.0 - m.a) * exp(-max(c.r, max(c.g, c.b)) * 1.6);
    c = pow(max(soft(c / max(a, 0.0001)), float3(0.0)), float3(1.0 / 2.2)) + (chance(i.pos.xy * 0.37 + s.screen.z * 3.1) - 0.5) * 0.008;
    // The light climbs along the edges of the cube, and behind it stands the home page, drawn by the app itself.
    if (s.window.w > 0.0) {
        float2 h = s.window.xy, k = (i.uv - 0.5) * float2(s.screen.x / s.screen.y, 1.0) - s.way.xy;
        float px = 1.0 / s.screen.y, in_ = 1.0 - smoothstep(-px * 0.5, px * 0.5, off(k, h, s.window.z));
        float y = k.y - 0.4924 * abs(k.x) - mix(-h.y - 0.4924 * h.x - 0.05, h.y + 0.05, s.window.w);
        // By day its edge is so soft that the top is reached last of all.
        float on = max(smoothstep(0.004, mix(-0.004, -0.16, s.way.w), y), smoothstep(0.86, 1.0, s.window.w)) * in_;
        c = mix(c, seen(home, k / (2.0 * h) + 0.5), on);
        c += (float3(0.50, 0.72, 1.0) * exp(-abs(y) * 130.0) * 0.9 + float3(0.05, 0.22, 0.85) * exp(-abs(y) * 16.0) * 0.45) * in_ * smoothstep(0.0, 0.1, s.window.w) * smoothstep(1.0, 0.9, s.window.w);
        a = max(a, in_);
    }
    return float4(min(c, float3(1.0)) * a, a) * step(0.0015, a);
}
"""
