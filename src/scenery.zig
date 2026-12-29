const std = @import("std");
const plates = @import("plate.zig");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const ground = @import("ground.zig");
const v3 = m.v3;
const hex = gfx.hex;
const Builder = gfx.Builder;
const alloc = std.heap.raw_c_allocator;

const variants: usize = 4;
const kinds = std.enums.values(ground.TreeKind).len;
/// Every tree up close, then every tree again with fewer sides for the distance.
pub const TreeMeshes = [2 * variants * kinds]rl.Mesh;

const timber = hex(0x5a3f3c);
const plank = hex(0x8a6248);
const plaster = hex(0xb79a78);
const iron = hex(0x3a3246);
const brass = hex(0xc49354);
const cloth = [2]rl.Color{ hex(0xa26b42), hex(0x633547) };
const lit_glass = gfx.selfLit(plates.rose.lamp, 0.78);
const lantern_at = v3(-0.42, 2.42, 0);

/// Value alone, for vertices whose ink comes from the plate.
fn tone(v: f32) rl.Color {
    const c: u8 = @intFromFloat(m.clamp(v, 0, 1) * 255);
    return .{ .r = c, .g = c, .b = c, .a = 255 };
}
fn spun(a: f32, r: f32, y: f32) m.Vec3 {
    return v3(@cos(a) * r, y, @sin(a) * r);
}

pub fn treeMeshes() TreeMeshes {
    var out: TreeMeshes = undefined;
    for (std.enums.values(ground.TreeKind)) |kind| for (0..variants) |v| {
        for ([_]usize{ 1, 2 }, 0..) |coarse, level| {
            var b = Builder{};
            tree(&b, kind, @intCast(v + 1), coarse);
            out[level * variants * kinds + @intFromEnum(kind) * variants + v] = b.mesh();
        }
    };
    return out;
}

fn tree(b: *Builder, kind: ground.TreeKind, seed: u32, coarse: usize) void {
    var rng = m.Rng.init(@as(u64, seed) * 97 + @intFromEnum(kind));
    const f = ground.Tree.form(kind);
    const golden = 2.39996;
    const sides: usize = if (coarse == 1) 8 else 5;
    const foot = v3(0, -0.8, 0);
    const bole = v3(0, 0.84, 0);
    if (kind != .birch) trunk(b, foot, bole, f.trunk * 1.58, f.trunk * 1.08, sides, .bark);
    if (coarse == 1 and kind != .birch) for (0..4) |i| {
        const a = @as(f32, @floatFromInt(i)) * golden + @as(f32, @floatFromInt(seed));
        limb(b, bole, spun(a, f.trunk * (2.48 + 0.52 * @sin(a)), -0.22), f.trunk * 0.69, 0.08, 5);
    };
    switch (kind) {
        .oak => {
            var last = bole;
            var thick = f.trunk * 1.08;
            const bend = rng.range(0, std.math.tau);
            const steps = 6;
            for (0..steps) |i| {
                const t = @as(f32, @floatFromInt(i + 1)) / steps;
                const sway = (0.76 * @sin(t * 7.8) * (0.45 + t) + rng.signed() * 0.26) * @min(1, t * 2.2);
                const next = spun(bend + 0.9 * t, sway, (f.crown_y + f.crown_h * 0.45) * t);
                const thin = f.trunk * m.lerp(1.1, 0.26, t);
                trunk(b, last, next, thick, thin, sides, .bark);
                if (i >= 1) {
                    const a = bend + golden * @as(f32, @floatFromInt(i));
                    const out = f.crown_r * rng.range(0.50, 0.72) * (1.12 - 0.5 * t);
                    const tip = m.add(next, spun(a, out, rng.range(0.5, 1.5)));
                    const knee = m.add(m.mix(next, tip, 0.55), v3(0, -0.45, 0));
                    limb(b, next, knee, thin * 0.74, thin * 0.46, sides);
                    limb(b, knee, tip, thin * 0.46, 0.085, sides);
                    const stripped = (seed == 3 and i % 2 == 1) or (seed == 2 and i == 2);
                    if (stripped) {
                        twig(b, tip, a, 1.25, 1.6, coarse);
                    } else {
                        const spread = f.crown_r * rng.range(0.42, 0.62);
                        pad(b, tip, spread, rng.range(0.86, 1.35), &rng, 0.07, tone(0.81 + 0.17 * t), coarse);
                    }
                    if (stripped or (rng.unit() < 0.62 and coarse == 1))
                        twig(b, knee, a + 1.3, out * 0.80, 0.88, coarse);
                }
                last = next;
                thick = thin;
            }
            pad(b, last, f.crown_r * 0.56, 1.5, &rng, 0.11, tone(1), coarse);
        },
        .pine => {
            const lean = spun(rng.range(0, std.math.tau), rng.range(0.5, 1.4), 0);
            const tiers: usize = if (seed % 2 == 0) 5 else 6;
            const gap = rng.range(0.0, 0.20);
            var last = m.add(m.scale(lean, 0.12), v3(0, 2.48 + gap, 0));
            var thick = f.trunk * 0.95;
            trunk(b, bole, last, f.trunk * 1.08, thick, sides, .bark);
            if (coarse == 1) {
                const a = golden * @as(f32, @floatFromInt(seed));
                twig(b, last, a, 1.44, 0.47, coarse);
                limb(b, last, m.add(last, spun(a + golden, 0.85, -0.18)), 0.118, 0.038, 5);
            }
            for (0..tiers) |i| {
                const t = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(tiers - 1));
                const rise = m.lerp(-0.69 + gap, 0.65, t);
                const at = m.add(m.scale(lean, 0.18 + 0.82 * t), v3(rng.signed() * 0.14, f.crown_y + f.crown_h * rise, rng.signed() * 0.14));
                const thin = f.trunk * m.lerp(0.82, 0.13, t);
                trunk(b, last, at, thick, thin, sides, .bark);
                skirt(b, at, f.crown_r * m.lerp(1.0, 0.30, t) * rng.range(0.85, 1.09), m.lerp(2.53, 2.22, t), &rng, 0.04 + 0.06 * t, coarse);
                last = at;
                thick = thin;
            }
        },
        .birch => {
            const lean = spun(rng.range(0, std.math.tau), rng.range(0.3, 1.0), 0);
            const top = m.add(lean, v3(0, f.crown_y + 1.8, 0));
            var last = foot;
            var thick = f.trunk;
            const side = rng.range(0, std.math.tau);
            for (0..5) |i| {
                const t = @as(f32, @floatFromInt(i)) / 4;
                const a = side + golden * t * 4;
                const reach = f.crown_r * m.lerp(0.65, 0.16, t) * rng.range(0.70, 1.10);
                const at = m.add(m.scale(lean, 0.62 + 0.38 * t), spun(a, reach, f.crown_y + f.crown_h * (1.28 * t - 0.56) + rng.signed() * 0.38));
                const root = m.add(m.mix(foot, top, 0.43 + t * 0.57), spun(a, 0.11, 0));
                const fork = m.add(m.mix(root, at, 0.54), spun(a - 0.36, 0.29, -0.18));
                b.give = 0;
                b.role = .birch;
                const thin = f.trunk * m.lerp(0.80, 0.26, t);
                trunk(b, last, root, thick, thin, sides, .birch);
                last = root;
                thick = thin;
                const bark = hex(0xad967f);
                b.cone(root, fork, @min(thin * 0.88, 0.124), 0.065, if (coarse == 1) 5 else 3, bark, bark);
                b.cone(fork, at, 0.065, 0.042, if (coarse == 1) 4 else 3, bark, bark);
                if (i < 4 and (i + seed) % 3 == 0) {
                    twig(b, at, a, 1.28, 1.74, coarse);
                } else {
                    const spread = f.crown_r * m.lerp(0.64, 0.38, t) * rng.range(0.81, 1.06);
                    pad(b, at, spread, rng.range(0.56, 1.04), &rng, 0.05 + 0.08 * t, tone(0.84 + 0.16 * t), coarse);
                }
                if (coarse == 1 and i % 2 == 0) twig(b, fork, a - 1.16, 1.47, 1.26, coarse);
            }
        },
    }
    b.role = .plain;
    b.give = 0;
}

fn trunk(b: *Builder, from: m.Vec3, to: m.Vec3, r0: f32, r1: f32, sides: usize, role: gfx.Role) void {
    b.role = role;
    b.give = 0;
    const axis = m.sub(to, from);
    for (0..sides) |i| {
        const angle = std.math.tau / @as(f32, @floatFromInt(sides));
        const d = spun(angle * @as(f32, @floatFromInt(i)), 1, 0);
        const e = spun(angle * @as(f32, @floatFromInt((i + 1) % sides)), 1, 0);
        const a = m.mad(from, d, r0);
        const z = m.mad(from, e, r0);
        const u = m.mad(to, d, r1);
        const w = m.mad(to, e, r1);
        const n = m.mad(d, m.up3, (r0 - r1 - m.dot(d, axis)) / axis.y);
        const k = m.mad(e, m.up3, (r0 - r1 - m.dot(e, axis)) / axis.y);
        const dye = if (role == .birch) hex(0xbfa88f) else tone(if (i % 3 == 1) 0.35 else 0.49);
        facing(b, .{ a, u, z }, .{ n, n, k }, dye);
        facing(b, .{ z, u, w }, .{ k, n, k }, dye);
        b.tri(.{ to, w, u }, dye);
    }
}

fn limb(b: *Builder, from: m.Vec3, to: m.Vec3, r0: f32, r1: f32, sides: usize) void {
    b.role = .bark;
    b.give = 0;
    b.cone(from, to, r0, r1, sides, tone(0.46), tone(0.46));
}

fn twig(b: *Builder, from: m.Vec3, a: f32, reach: f32, rise: f32, coarse: usize) void {
    const elbow = m.add(from, spun(a - 0.28, reach * 0.65, rise * 0.32));
    const end = m.add(from, spun(a, reach * 0.92, rise));
    limb(b, from, elbow, 0.086, 0.052, 3);
    limb(b, elbow, end, 0.054, 0.012, 3);
    if (coarse == 1) {
        const tine = m.add(elbow, spun(a - 0.97, reach * 0.49, rise * 0.28));
        limb(b, elbow, tine, 0.043, 0.011, 3);
        limb(b, end, m.add(end, spun(a + 2.1, reach * 0.24, 0.19)), 0.021, 0.009, 3);
    }
}

fn facing(b: *Builder, p: [3]m.Vec3, n: [3]m.Vec3, c: rl.Color) void {
    for (p, n) |q, k| b.vert(q, m.norm(k), c, b.give);
}

/// The bottom of the crown trails off into narrow, torn sprays of leaves.
fn spray(b: *Builder, left: m.Vec3, right: m.Vec3, base: m.Vec3, a: f32, size: f32, c: rl.Color, coarse: usize) void {
    const root = m.mix(left, right, 0.5);
    const tilt = 0.41 * @sin(a * 3 + root.y);
    const axis = spun(a, size, (tilt - 0.38) * size);
    const across = spun(a + std.math.pi / 2.0, size * 0.62, size * 0.21);
    const lit = spun(a, 0.76, 0.84 - tilt);
    const dark = spun(a, 0.83, -0.23);
    if (coarse > 1) {
        const tip = m.mad(m.mad(root, across, 0.19), axis, 1);
        facing(b, .{ left, right, tip }, .{ lit, lit, lit }, c);
        facing(b, .{ base, left, tip }, .{ dark, dark, dark }, c);
        facing(b, .{ base, tip, right }, .{ dark, dark, dark }, c);
        return;
    }
    const torn = [_][2]f32{ .{ -0.91, 0.71 }, .{ -0.51, 0.53 }, .{ -0.22, 0.87 }, .{ 0.19, 1.0 }, .{ 0.29, 0.65 }, .{ 0.82, 0.74 }, .{ 1, 0 } };
    const ridge = m.mad(m.mad(root, axis, 0.34), m.up3, size * 0.19);
    facing(b, .{ left, right, ridge }, .{ lit, lit, lit }, c);
    var last = left;
    for (torn) |uv| {
        const tip = if (uv[1] == 0) right else m.mad(m.mad(root, across, uv[0]), axis, uv[1]);
        facing(b, .{ ridge, tip, last }, .{ lit, lit, lit }, c);
        facing(b, .{ base, last, tip }, .{ dark, dark, dark }, c);
        last = tip;
    }
}

/// Broad masses carry the silhouette at distance. Keep the top off centre and
/// pitch each clump independently so the undersides break into angular shadows.
fn pad(b: *Builder, stem: m.Vec3, r: f32, tall: f32, rng: *m.Rng, give: f32, c: rl.Color, coarse: usize) void {
    b.role = .leaf;
    b.give = give;
    const sides = 20;
    const lobes = 4 + @floor(rng.range(0, 2.9));
    const long = rng.range(0, std.math.tau);
    const h = tall * 1.20;
    const at = m.mad(stem, m.up3, 0.19 * h);
    // Out from the middle, up, and how far the normal leans outward.
    const rings = [_][3]f32{ .{ 0.81, -0.19, 1.7 }, .{ 1.0, 0.13, 1.1 }, .{ 0.86, 0.58, 0.75 }, .{ 0.52, 0.84, 0.4 } };
    var p: [rings.len][sides]m.Vec3 = undefined;
    var n: [rings.len][sides]m.Vec3 = undefined;
    for (0..sides) |i| {
        const a = std.math.tau * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(sides));
        const puff = @abs(@sin(a * lobes / 2 + long));
        const reach = r * (1 + 0.25 * @cos(2 * (a - long))) * (0.72 + 0.39 * puff);
        const lift = 0.33 * @cos(a + long) + 0.16 * @sin(3 * a - long) - 0.15 * puff;
        for (rings, 0..) |ring, k| {
            const angle = a + ring[1] * 0.14;
            p[k][i] = m.add(at, spun(angle, reach * ring[0], h * (ring[1] + lift * ring[0])));
            n[k][i] = m.norm(spun(angle, ring[2], if (k == 0) -0.74 else 0.40 + 0.48 * puff));
        }
    }
    const top = m.add(at, spun(long, 0.14 * r, h));
    const inner = gfx.mixColor(c, tone(0), 0.19);
    for (0..sides) |i| {
        const j = (i + 1) % sides;
        const last = rings.len - coarse;
        for (0..last) |k| {
            const fill = if (k == 0) inner else c;
            facing(b, .{ p[k][j], p[k][i], p[k + 1][i] }, .{ n[k][j], n[k][i], n[k + 1][i] }, fill);
            facing(b, .{ p[k][j], p[k + 1][i], p[k + 1][j] }, .{ n[k][j], n[k + 1][i], n[k + 1][j] }, fill);
        }
        facing(b, .{ p[last][j], p[last][i], top }, .{ n[last][j], n[last][i], m.up3 }, c);
        underside(b, stem, p[0][i], p[0][j], inner);
        if (i % 3 != 0) {
            const a = std.math.tau * @as(f32, @floatFromInt(i)) / sides;
            const row: usize = if (i % 4 == 0) 2 else 1;
            spray(b, p[row][i], p[row][j], p[row - 1][i], a + 0.18, r * (0.22 + 0.08 * @cos(3 * a + long)), if (i % 2 == 0) inner else c, coarse);
        }
    }
}

fn underside(b: *Builder, stem: m.Vec3, a: m.Vec3, end: m.Vec3, ink: rl.Color) void {
    const down = v3(0, -1, 0);
    b.vert(a, down, ink, b.give);
    b.vert(end, down, ink, b.give);
    b.vert(stem, down, ink, 0);
}

fn skirt(b: *Builder, at: m.Vec3, r: f32, h: f32, rng: *m.Rng, give: f32, coarse: usize) void {
    b.role = .leaf;
    b.give = give;
    const most = 32;
    const sides = most / coarse;
    const tilt = rng.range(0, std.math.tau);
    var rim: [most]m.Vec3 = undefined;
    var fold: [most]m.Vec3 = undefined;
    var n: [most]m.Vec3 = undefined;
    for (rim[0..sides], n[0..sides], 0..) |*p, *k, i| {
        const a = std.math.tau * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(sides));
        const a1 = a + tilt;
        const flick = 0.5 + 0.5 * @cos(a * 8 + 0.72 * @sin(a * 3 + tilt));
        const reach = 0.54 + 0.49 * flick + 0.11 * @sin(3 * a - tilt) + 0.16 * @cos(a + tilt);
        const sag = 0.13 * r * @cos(a - tilt) + 0.28 * @sin(3 * a + tilt);
        p.* = m.add(at, spun(a1, r * reach, -0.28 - 0.74 * flick + sag));
        fold[i] = m.add(at, spun(a1 + 0.083, r * (0.22 + 0.39 * reach), h * 0.36 + 0.42 * sag - 0.22 * flick));
        k.* = m.norm(spun(a1, 1, 0.30 + 0.50 * flick));
    }
    const top = m.add(at, spun(tilt, 0.10 * r, h));
    for (0..sides) |i| {
        const j = (i + 1) % sides;
        const point = i * coarse % 4;
        const half = m.add(m.add(n[i], n[j]), v3(0, 0.22, 0));
        const dye = tone(if (point < 2) 0.91 else 1);
        facing(b, .{ rim[j], rim[i], fold[i] }, .{ n[j], n[i], n[i] }, dye);
        facing(b, .{ rim[j], fold[i], fold[j] }, .{ n[j], n[i], n[j] }, dye);
        facing(b, .{ fold[j], fold[i], top }, .{ n[j], n[i], half }, dye);
        underside(b, at, rim[i], rim[j], tone(0.71));
        if (point == 0) {
            const a = std.math.tau * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(sides)) + tilt;
            spray(b, fold[i], fold[j], rim[j], a + 0.32, r * 0.36, tone(0.89), coarse);
        }
    }
}

fn treeReach(kind: ground.TreeKind) f32 {
    const f = ground.Tree.form(kind);
    return f.crown_y + f.crown_h + f.crown_r;
}

pub fn stage(g: *const ground.Ground, meshes: []const rl.Mesh) gfx.Stage {
    const plate = g.layout.plate;
    const trees = alloc.alloc(gfx.Instance, g.trees.len) catch @panic("OOM");
    for (trees, g.trees) |*out, t| {
        const s = t.size;
        const pair = plate.leaves[@intFromEnum(t.kind)];
        const drift = m.smoothstep(-0.25, 0.25, m.noise(t.base.x / 38, t.base.z / 38, g.layout.seed + 60) + 0.5 * @sin(t.turn * 5));
        out.* = .{
            .mesh = @intFromEnum(t.kind) * variants + @as(usize, @intFromFloat(t.turn * 7)) % variants,
            .at = gfx.basis(t.base, v3(@cos(t.turn) * s, 0, @sin(t.turn) * s), v3(0, s, 0), v3(-@sin(t.turn) * s, 0, @cos(t.turn) * s)),
            .pos = t.base,
            .reach = treeReach(t.kind) * s,
            .tint = if (t.lone) gfx.selfLit(plates.beckon, 0.45) else gfx.mixColor(hex(pair[0]), hex(pair[1]), @round(drift * 2) / 2),
        };
    }
    var props = Builder{};
    var lamps = gfx.Lamps{};
    if (g.layout.indoor) {
        @import("lounge.zig").build(&props, &lamps);
        return gfx.Stage.init(g, null, props.mesh(), trees, meshes, lamps);
    }
    for (g.layout.buildings) |b| {
        const at = g.seat(b.x, b.z);
        building(&props, b.kind, at);
        if (b.kind == .lamp) lamps.append(lampAt(m.add(at, lantern_at), plate.lamps)) catch unreachable;
    }
    for (g.layout.monuments) |o| {
        monument(&props, o, g.seat(o.x, o.z), hex(plate.leaves[1][1]));
    }
    if (g.layout.buildings.len == 0) for ([_]f32{ -1, 1 }) |side|
        toadstool(&props, g.marker(side), 0.34, hex(plate.leaves[0][0]), side * 0.2);
    return gfx.Stage.init(g, tufts(g), props.mesh(), trees, meshes, lamps);
}

fn lampAt(p: m.Vec3, power: f32) [4]f32 {
    return .{ p.x, p.y, p.z, power };
}

/// A folded, two-ink leaf. The ridge sits just above the local slope.
fn fallen(b: *Builder, g: *const ground.Ground, center: m.Vec3, angle: f32, size: f32, c: rl.Color) void {
    const n = g.normal(center.x, center.z);
    const side = m.scale(m.norm(m.cross(spun(angle, 1, 0), n)), size);
    const along = m.cross(n, side);
    const mid = m.mad(g.seat(center.x, center.z), n, 0.012);
    b.oakLeaf(mid, side, along, m.scale(n, size * 0.60), c);
}

fn frond(b: *Builder, at: m.Vec3, angle: f32, height: f32, c: rl.Color) void {
    const side = spun(angle + std.math.pi / 2.0, height, 0);
    const forward = spun(angle, height, 0);
    const root = m.mad(at, m.up3, -0.048);
    const n = m.norm(spun(angle, -0.65, 1));
    const back = gfx.mixColor(c, timber, 0.42);
    var last = root;
    var weight: f32 = 0;
    for (0..4) |i| {
        const t = @as(f32, @floatFromInt(i + 1)) * 0.25;
        const next = m.mad(m.mad(root, forward, 0.94 * t * t), m.up3, height * t * (1.95 - 1.22 * t));
        const give = height * 0.16 * t;
        for ([_]f32{ -1, 1 }) |s| {
            const width: f32 = if (i == 0) 0.036 else 0.38 * (1.17 - t);
            const tip = m.mad(m.mad(next, side, s * width), forward, 0.073);
            const dye = if (s < 0) c else back;
            b.vert(last, n, dye, weight);
            b.vert(tip, n, dye, give);
            b.vert(next, n, dye, give);
        }
        last = next;
        weight = give;
    }
}

fn bracken(b: *Builder, g: *const ground.Ground) void {
    const palette = g.layout.plate;
    var rng = m.Rng.init(g.layout.seed + 503);
    for (g.trees) |t| {
        if (t.lone or m.noise(t.base.x / 13, t.base.z / 13, g.layout.seed + 35) < -0.12) continue;
        const dry = gfx.mixColor(hex(palette.leaves[0][0]), hex(palette.leaves[2][0]), rng.unit());
        const c = gfx.mixColor(hex(palette.deep), dry, rng.range(0.37, 0.79));
        const turn = rng.range(0, std.math.tau);
        const radius = ground.Tree.form(t.kind).trunk * t.size;
        for (0..3) |i| {
            const a = turn + 0.78 * @as(f32, @floatFromInt(i));
            const p = m.add(t.base, spun(a, radius + rng.range(0.32, 0.97), 0));
            if (g.surface(p.x, p.z) != .deep or g.edge(.path, p.x, p.z) < 1.1) continue;
            const root = g.seat(p.x, p.z);
            const h = rng.range(0.46, 0.82);
            for (0..5) |j| {
                const angle = a + 1.29 * @as(f32, @floatFromInt(j));
                frond(b, root, angle, h * rng.range(0.66, 1.28), if (j == 1) gfx.mixColor(c, dry, 0.46) else c);
            }
        }
    }
}

fn afloat(b: *Builder, g: *const ground.Ground, at: m.Vec3, angle: f32, size: f32) void {
    const inks = g.layout.plate;
    const water = v3(at.x, g.layout.water_y + 0.008, at.z);
    const dye = hex(if (@sin(angle) < 0) inks.leaves[2][0] else inks.leaves[0][0]);
    const side = spun(angle, size, 0);
    const light = gfx.mixColor(hex(inks.water), hex(inks.paper), 0.47);
    const previous = b.role;
    const give = b.give;
    b.role = .plain;
    b.give = size * 0.28;
    b.oakLeaf(water, side, m.cross(m.up3, side), v3(0, size * 0.49, 0), dye);
    for ([_]f32{ 0, std.math.pi }) |offset| {
        const radius = size * (1.47 + offset * 0.13);
        var last = m.add(water, spun(angle + offset, radius, 0));
        var inner = last;
        for (1..7) |i| {
            const t = @as(f32, @floatFromInt(i)) / 6;
            const a = angle + offset + t * (2.05 - 0.29 * offset);
            const tip = m.add(water, spun(a, radius, 0));
            const edge = m.add(water, spun(a, radius - size * 0.105 * @sin(std.math.pi * t), 0));
            if (i > 1) b.tri(.{ last, inner, tip }, light);
            if (i < 6) b.tri(.{ inner, edge, tip }, light);
            inner = edge;
            last = tip;
        }
    }
    b.role = previous;
    b.give = give;
}

fn rushes(b: *Builder, g: *const ground.Ground, center: m.Vec3, rng: *m.Rng) void {
    const inks = g.layout.plate;
    const straw = gfx.mixColor(hex(inks.leaves[2][0]), hex(inks.path), 0.55);
    const reed = gfx.mixColor(hex(inks.rough), straw, 0.4);
    b.role = .plain;
    defer {
        b.give = 0;
        b.role = .grass;
    }
    const height = rng.range(0.42, 0.84);
    for (0..12) |i| {
        const a = rng.range(0, std.math.tau);
        const p = m.add(center, spun(a, rng.range(0.03, 0.71), 0));
        if (@abs(g.edge(.water, p.x, p.z)) > 0.87) continue;
        const base = m.add(g.seat(p.x, p.z), v3(0, -0.07, 0));
        const h = height * rng.range(0.58, 1.24);
        const blade = spun(a, h * 0.32, h);
        const edge = spun(a + 1.57, 0.039, 0);
        const tip = m.add(base, blade);
        const c = if (i % 3 == 0) straw else reed;
        const n = m.norm(spun(a, 1, 0.43));
        for ([_]f32{ -1, 1 }) |s| {
            const fold = m.add(base, spun(a, h * (0.32 + 0.19 * s), h * 0.77));
            const end = if (s > 0) m.add(fold, spun(a, h * 0.35, h * 0.14)) else tip;
            const bend = m.scale(edge, 0.53);
            const dye = if (s > 0) reed else c;
            const stalk = [_]m.Vec3{ m.sub(base, edge), m.add(base, edge), m.add(fold, bend), m.sub(fold, bend) };
            for ([_]usize{ 0, 1, 2, 0, 2, 3, 3, 2 }) |k|
                b.vert(stalk[k], n, dye, if (k >= 2) h * 0.11 else 0);
            b.vert(end, n, dye, h * 0.15);
        }
        if (i % 4 == 0) {
            const head = m.add(base, spun(a, h * 0.15, h * 1.26));
            const low = m.mix(base, head, 0.76);
            b.give = h * 0.10;
            for ([_]m.Vec3{ m.scale(edge, 0.41), spun(a, 0.016, 0) }) |axis| {
                const narrow = m.scale(axis, 0.71);
                const stalk = [_]m.Vec3{ m.sub(base, axis), m.add(base, axis), m.add(low, narrow), m.sub(low, narrow) };
                for ([_]usize{ 0, 1, 2, 0, 2, 3 }) |k|
                    b.vert(stalk[k], n, straw, if (k >= 2) b.give else 0);
            }
            b.cone(low, head, 0.040, 0.029, 5, timber, timber);
        }
    }
}

fn tufts(g: *const ground.Ground) rl.Mesh {
    var b = Builder{};
    bracken(&b, g);
    b.role = .grass;
    var rng = m.Rng.init(g.layout.seed + 500);
    var litter = m.Rng.init(g.layout.seed + 501);
    var reeds = m.Rng.init(g.layout.seed + 502);
    const lawn = g.layout.buildings.len > 0;
    const inks = g.layout.plate;
    const step: f32 = if (lawn) 0.9 else 1.5;
    const w: f32 = @floatFromInt(g.w);
    const d: f32 = @floatFromInt(g.d);
    var z = g.z0 + 2;
    while (z < g.z0 + d - 2) : (z += step) {
        var x = g.x0 + 2;
        while (x < g.x0 + w - 2) : (x += step) {
            const px = x + rng.signed() * step * 0.5;
            const pz = z + rng.signed() * step * 0.5;
            const roll = rng.unit();
            const tall = rng.range(0.6, 1.5);
            const turn = rng.range(0, std.math.tau);
            if (g.edge(.bounds, px, pz) > 14) continue;
            if (@abs(g.edge(.water, px, pz)) < 0.73 and m.noise(px / 5, pz / 5, g.layout.seed + 51) > 0.02)
                rushes(&b, g, v3(px, 0, pz), &reeds);
            const s = g.surface(px, pz);
            if (s == .water and roll < 0.19 and g.edge(.water, px, pz) > -3.7 and
                g.heightAt(px, pz) < g.layout.water_y - 0.42)
                afloat(&b, g, g.seat(px, pz), turn, tall * 0.126);
            if ((s == .rough or s == .deep or s == .path) and
                g.edge(.green, px, pz) > 3 and g.edge(.tee, px, pz) > 0.85 and g.edge(.water, px, pz) > 1.5)
            {
                const verge = @abs(g.edge(.path, px, pz)) < 1.12;
                const chance: f32 = if (verge) 0.35 else if (s == .path) 0.015 else if (lawn) 0.085 else 0.04;
                if (roll < chance and m.noise(px / 4, pz / 4, g.layout.seed + 50) > -0.08) {
                    b.role = .plain;
                    const count = if (verge) 6 else @as(usize, 3);
                    for (0..count) |_| {
                        const spot = m.add(v3(px, 0, pz), spun(litter.range(0, std.math.tau), litter.range(0.07, 0.61), 0));
                        const c = hex(if (litter.unit() < 0.32) inks.leaves[2][0] else inks.leaves[0][0]);
                        fallen(&b, g, spot, turn + litter.signed() * 1.9, litter.range(0.075, 0.16), c);
                    }
                    b.role = .grass;
                }
            }
            const thick: f32 = switch (s) {
                .deep => 0.95,
                .rough => 0.42,
                else => continue,
            };
            // Grass gathers in drifts and leaves the ground between them bare.
            const drift = m.smoothstep(-0.35, 0.5, m.noise(px / 6, pz / 6, g.layout.seed + 31) + 0.5 * m.noise(px / 17, pz / 17, g.layout.seed + 32));
            const share = thick * drift;
            if (roll > share or g.edge(.water, px, pz) < 1.4 or g.edge(.path, px, pz) < 0.3 or g.edge(.tee, px, pz) < 0.6 or g.edge(.green, px, pz) < 2.2) continue;
            const h = tall * @as(f32, if (lawn) 0.19 else if (s == .deep) 0.43 else 0.19);
            const at = g.seat(px, pz);
            const n = g.normal(px, pz);
            for (0..4) |i| {
                const dir = spun(turn + @as(f32, @floatFromInt(i)) * 1.7, 1, 0);
                const side = m.scale(v3(-dir.z, 0, dir.x), @min(0.06, h * 0.13));
                const root = m.add(m.mad(at, dir, 0.065), v3(0, -0.025, 0));
                const tip = m.add(m.mad(root, dir, h * (0.25 + 0.2 * @as(f32, @floatFromInt(i % 3)))), v3(0.34 * h, h * (1 - 0.14 * @as(f32, @floatFromInt(i % 3))), 0));
                b.vert(m.sub(root, side), n, tone(0.30), 0);
                b.vert(m.add(root, side), n, tone(0.30), 0);
                b.vert(tip, n, tone(if (i == 0) 1 else 0.62), 0.12 * h);
            }
            if (m.noise(px / 11, pz / 11, g.layout.seed + 30) > 0.42 and roll < share * 0.26) {
                const c = gfx.mixColor(hex(inks.leaves[2][0]), hex(inks.path), 0.35);
                b.role = .plain;
                const side = spun(turn, h * 0.10, 0);
                const stalk = m.add(at, v3(h * 0.22, h * 1.05, 0));
                const head = m.add(at, v3(h * 0.56, h * 1.51, 0));
                const mid = m.mix(stalk, head, 0.40);
                b.vert(m.mad(at, side, -0.44), n, c, 0);
                b.vert(m.mad(at, side, 0.44), n, c, 0);
                b.vert(mid, n, c, 0.14 * h);
                for ([_]m.Vec3{ m.add(mid, side), m.sub(mid, side) }) |edge| {
                    b.vert(stalk, n, c, 0.10 * h);
                    b.vert(edge, n, c, 0.14 * h);
                    b.vert(head, n, c, 0.20 * h);
                }
                b.role = .grass;
            }
        }
    }
    if (b.count() == 0) b.tri(.{ m.zero3, m.zero3, m.zero3 }, rl.Color.white);
    return b.mesh();
}

fn toadstool(b: *Builder, at: m.Vec3, h: f32, cap: rl.Color, lean: f32) void {
    const role = b.role;
    b.role = .plain;
    defer b.role = role;
    const bone = hex(0xcdb994);
    const neck = m.add(at, v3(lean * h, h * 0.72, 0));
    const crook = m.add(at, v3(lean * h * 0.23, h * 0.28, 0));
    b.cone(m.add(at, v3(0, -0.08, 0)), crook, h * 0.18, h * 0.13, 7, plaster, plaster);
    b.cone(crook, neck, h * 0.13, h * 0.088, 7, bone, bone);
    const peak = m.add(neck, v3(lean * h * 0.64, h * 0.42, -0.08 * h));
    const rim = gfx.mixColor(cap, bone, 0.29);
    const gills = gfx.mixColor(plank, bone, 0.54);
    const sides = 14;
    var edge: [sides]m.Vec3 = undefined;
    var shoulder: [sides]m.Vec3 = undefined;
    var normal: [sides]m.Vec3 = undefined;
    const up = m.norm(v3(1.25 * lean, 1, 0.13));
    for (0..sides) |i| {
        const a = std.math.tau * @as(f32, @floatFromInt(i)) / sides;
        const waviness = 0.055 * @sin(3 * a + 5 * lean) + 0.033 * @cos(5 * a);
        const drop = lean * @cos(a) + 0.1 * @sin(a);
        edge[i] = m.add(neck, spun(a, h * (0.65 + waviness), h * (0.02 + waviness - 0.82 * drop)));
        shoulder[i] = m.add(m.mix(neck, peak, 0.69), spun(a, h * (0.35 + 0.38 * waviness), -h * 0.38 * drop));
        normal[i] = m.norm(m.add(up, spun(a, 0.87, 0)));
    }
    for (0..sides) |i| {
        const j = (i + 1) % sides;
        const curl = v3(0, -0.056 * h, 0);
        const l = m.add(edge[i], curl);
        const r = m.add(edge[j], curl);
        b.tri(.{ l, r, m.add(neck, v3(0, -0.12 * h, 0)) }, if (i % 2 == 0) gills else plaster);
        b.quad(.{ l, edge[i], edge[j], r }, rim);
        const s = m.mix(normal[i], up, 0.36);
        const t = m.mix(normal[j], up, 0.36);
        facing(b, .{ edge[i], shoulder[i], shoulder[j] }, .{ normal[i], s, t }, cap);
        facing(b, .{ edge[i], shoulder[j], edge[j] }, .{ normal[i], t, normal[j] }, cap);
        facing(b, .{ shoulder[i], peak, shoulder[j] }, .{ s, up, t }, gfx.mixColor(cap, bone, 0.12));
    }
}

fn creeper(b: *Builder, root: m.Vec3, path: []const m.Vec3, scale: f32, colors: [2]rl.Color) void {
    const role = b.role;
    defer {
        b.role = role;
        b.give = 0;
    }
    b.role = .leaf;
    const steps: f32 = @floatFromInt(path.len - 1);
    for (path[0 .. path.len - 1], path[1..], 0..) |a, d, i| {
        const t: f32 = @floatFromInt(i);
        const base = m.add(root, a);
        const end = m.add(root, d);
        const width = scale * (0.051 - 0.032 * t / steps);
        b.give = 0;
        b.cone(base, end, width, width * 0.82, 4, timber, timber);
        for (0..3) |j| {
            const v: f32 = @floatFromInt(j);
            const k = t * 3 + v;
            const sign: f32 = if ((i + j) % 2 == 0) -1 else 1;
            const size = scale * (0.26 + 0.085 * @sin(k * 4.1));
            const angle = sign * (1.19 + 0.78 * @cos(k * 2.4));
            const along = m.scale(m.norm(v3(@sin(angle), -@cos(angle), 0.25)), size);
            const side = m.scale(v3(-@cos(angle), -@sin(angle), 0), size);
            const out = m.norm(m.cross(side, along));
            const node = m.mix(base, end, (v + 0.48) / 3);
            b.give = size * 0.058;
            b.oakLeaf(m.add(node, along), side, along, m.scale(out, size), colors[@intFromBool((i * 3 + j) % 5 < 2)]);
        }
    }
}

pub fn lantern(b: *Builder, at: m.Vec3) void {
    b.box(at, v3(0.10, 0.14, 0.10), 0.3, lit_glass);
    for (0..4) |i| {
        const a = 0.485 + @as(f32, @floatFromInt(i)) * std.math.pi / 2.0;
        b.box(m.add(at, spun(a, 0.14, 0)), v3(0.018, 0.15, 0.018), 0.3, iron);
    }
    b.box(m.add(at, v3(0, -0.17, 0)), v3(0.14, 0.03, 0.14), 0.3, iron);
    b.box(m.add(at, v3(0, 0.14, 0)), v3(0.14, 0.018, 0.14), 0.3, brass);
    b.cone(m.add(at, v3(0, -0.18, 0)), m.add(at, v3(0, -0.29, 0)), 0.073, 0.018, 6, brass, brass);
    b.cone(m.add(at, v3(0, 0.14, 0)), m.add(at, v3(0, 0.32, 0)), 0.19, 0.03, 4, iron, iron);
}
fn lampPost(b: *Builder, at: m.Vec3) void {
    b.cone(m.add(at, v3(0, -0.4, 0)), m.add(at, v3(0.14, 1.5, 0.03)), 0.09, 0.07, 5, timber, timber);
    b.cone(m.add(at, v3(0.14, 1.5, 0.03)), m.add(at, v3(0, 3.0, 0)), 0.07, 0.05, 5, timber, timber);
    b.cone(m.add(at, v3(0.06, 2.85, 0)), m.add(at, v3(-0.44, 2.96, 0)), 0.04, 0.03, 4, iron, iron);
    b.cone(m.add(at, v3(-0.42, 2.96, 0)), m.add(at, v3(-0.42, 2.7, 0)), 0.012, 0.012, 4, iron, iron);
    lantern(b, m.add(at, lantern_at));
}

/// The club's clock stopped at a quarter to six.
pub fn clockFace(b: *Builder, at: m.Vec3) void {
    b.cone(at, m.add(at, v3(0, 0, 0.14)), 0.84, 0.77, 16, timber, timber);
    b.cone(m.add(at, v3(0, 0, 0.13)), m.add(at, v3(0, 0, 0.18)), 0.69, 0.66, 16, brass, brass);
    const face = m.add(at, v3(0, 0, 0.22));
    b.cone(m.add(at, v3(0, 0, 0.17)), face, 0.59, 0.59, 16, iron, iron);
    for (0..12) |i| {
        const a = std.math.tau * @as(f32, @floatFromInt(i)) / 12;
        const mark = v3(@cos(a), @sin(a), 0);
        b.cone(m.mad(face, mark, if (i % 3 == 0) 0.39 else 0.47), m.mad(face, mark, 0.55), 0.023, 0.029, 4, brass, brass);
    }
    b.cone(face, m.add(face, v3(-0.47, 0, 0.02)), 0.044, 0.022, 5, plaster, plaster);
    b.cone(face, m.add(face, v3(0.06, -0.32, 0.04)), 0.048, 0.036, 5, plaster, plaster);
    b.cone(face, m.add(face, v3(0, 0, 0.07)), 0.09, 0.075, 8, brass, brass);
}

fn casement(b: *Builder, center: m.Vec3, s: f32, lit: bool) void {
    b.box(center, v3(s + 0.14, s + 0.10, 0.10), 0, timber);
    const glass = if (lit) lit_glass else hex(0x3d4a5c);
    const under = if (lit) gfx.selfLit(0xe0823e, 0.63) else hex(0x343747);
    b.box(m.add(center, v3(0, 0, 0.08)), v3(s, s - 0.06, 0.07), 0, glass);
    for ([_]f32{ -1, 1 }) |side| {
        const a = m.add(center, v3(side * s, s - 0.06, 0.155));
        const d = m.add(center, v3(side * s, -s + 0.06, 0.155));
        const pinch = m.add(center, v3(side * s * 0.82, -s * 0.32, 0.16));
        b.quad(.{ a, d, pinch, m.add(a, v3(-side * s * 0.52, 0, 0)) }, under);
        b.tri(.{ d, pinch, m.add(d, v3(-side * s * 0.25, 0, 0)) }, under);
    }
    b.box(m.add(center, v3(0, 0, 0.17)), v3(0.045, s, 0.052), 0, timber);
    b.box(m.add(center, v3(0, 0.14 * s, 0.17)), v3(s + 0.04, 0.04, 0.041), 0, timber);
    b.box(m.add(center, v3(0, -s - 0.12, 0.16)), v3(s + 0.21, 0.074, 0.21), 0, plank);
    b.box(m.add(center, v3(0, s + 0.10, 0.09)), v3(s + 0.18, 0.05, 0.12), 0, plank);
}

fn dormer(b: *Builder, at: m.Vec3, slate: rl.Color, lit: bool) void {
    b.box(m.add(at, v3(0, -0.94, -1.22)), v3(0.96, 0.99, 1.21), 0, timber);
    gable(b, m.add(at, v3(0, 0, -1.63)), 1.35, 1.32, 2, slate, plank);
    casement(b, m.add(at, v3(0, -0.73, 0.04)), 0.52, lit);
    const peak = m.add(at, v3(0.3, 1.32, 0.37));
    for ([_]f32{ -1, 1 }) |s| {
        b.cone(m.add(at, v3(s * 1.35, 0, 0.37)), peak, 0.105, 0.074, 5, timber, timber);
        b.box(m.add(at, v3(s * 0.85, -0.71, 0.019)), v3(0.08, 0.77, 0.046), 0, plank);
    }
    b.cone(m.add(at, v3(0.14, 0.38, 0.01)), m.add(at, v3(0.14, 0.38, 0.09)), 0.20, 0.19, 7, iron, iron);
    b.cone(peak, m.add(peak, v3(0, 0, -3.85)), 0.085, 0.085, 6, iron, iron);
}

fn awning(b: *Builder, at: m.Vec3) void {
    const point = struct {
        fn atPoint(base: m.Vec3, x: f32, t: f32) m.Vec3 {
            const ridge = 3.34 - 0.056 * x * x;
            const lip = 2.59 + 0.033 * x * x;
            const u = @abs(t);
            const fold = 0.021 * @sin(9.66644 * x) * u;
            return m.add(base, v3(x, m.lerp(ridge, lip, u) - 0.37 * u * (1 - u) + fold, 1.5 * t));
        }
    }.atPoint;
    b.role = .wool;
    defer {
        b.role = .timber;
        b.give = 0;
    }
    for (0..6) |i| {
        const x = -1.95 + @as(f32, @floatFromInt(i)) * 0.65;
        const c = if (i == 4) hex(plates.beckon) else cloth[i % 2];
        const braid = gfx.mixColor(c, brass, 0.63);
        for (0..6) |j| {
            const t = @as(f32, @floatFromInt(j)) / 3 - 1;
            const u = @as(f32, @floatFromInt(j + 1)) / 3 - 1;
            const a = point(at, x, t);
            const d = point(at, x + 0.65, t);
            const e = point(at, x + 0.65, u);
            const f = point(at, x, u);
            b.quad(.{ a, f, e, d }, c);
            const seam = v3(0, 0.008, 0);
            b.quad(.{ m.add(a, seam), m.add(f, seam), m.add(m.mix(f, e, 0.035), seam), m.add(m.mix(a, d, 0.035), seam) }, braid);
        }
        for ([_]f32{ -1, 1 }) |side| {
            for (0..4) |j| {
                const a = @as(f32, @floatFromInt(j)) / 4;
                const d = a + 0.25;
                const start = point(at, x + a * 0.65, side);
                const end = point(at, x + d * 0.65, side);
                const l = m.add(start, v3(0, -0.265 - 0.12 * @sin(a * std.math.pi), 0.052 * side));
                const r = m.add(end, v3(0, -0.265 - 0.12 * @sin(d * std.math.pi), 0.052 * side));
                const p = m.mix(start, l, 0.89);
                const q = m.mix(end, r, 0.89);
                for ([_]m.Vec3{ start, p, q, start, q, end }, [_]f32{ 0, 1, 1, 0, 1, 0 }) |v, w|
                    b.vert(v, v3(0, 0, side), c, w * 0.066);
                for ([_]m.Vec3{ p, l, r, p, r, q }, [_]f32{ 0.066, 0.078, 0.078, 0.066, 0.078, 0.066 }) |v, w|
                    b.vert(v, v3(0, 0, side), braid, w);
            }
        }
    }
}

fn cellar(b: *Builder, at: m.Vec3) void {
    const sill = hex(0x64525a);
    const key = hex(0xaf9381);
    var prev = m.add(at, v3(0.72, 0, 0));
    var outer = m.add(at, v3(0.94, 0, 0));
    for (1..10) |i| {
        const a = std.math.pi * @as(f32, @floatFromInt(i)) / 9;
        const dir = v3(@cos(a), @sin(a) * 0.87, 0);
        const inner = m.mad(at, dir, 0.72);
        const rim = m.mad(at, dir, if (i == 5) 1.04 else 0.94);
        b.quad(.{ prev, outer, rim, inner }, if (i == 5) key else if (i % 3 == 1) timber else sill);
        b.tri(.{ at, prev, inner }, iron);
        outer = rim;
        prev = inner;
    }
    b.box(at, v3(0.99, 0.066, 0.096), 0, sill);
    for ([_]f32{ -0.46, -0.23, 0, 0.23, 0.46 }) |x| {
        const h = 0.31 - 0.33 * x * x;
        b.box(m.add(at, v3(x, h, 0.026)), v3(0.027, h, 0.035), 0, plank);
    }
}

pub fn building(b: *Builder, kind: ground.Building.Kind, at: m.Vec3) void {
    b.role = .timber;
    defer b.role = .plain;
    const h = ground.Building.half(kind);
    const p = struct {
        fn of(o: m.Vec3, x: f32, y: f32, z: f32) m.Vec3 {
            return m.add(o, v3(x, y, z));
        }
    }.of;
    const first = b.count();
    switch (kind) {
        .clubhouse => {
            const slate = [4]rl.Color{ hex(0x4b4e5c), hex(0x524457), hex(0x405258), hex(0x424356) };
            const front = h[1] + 0.02;
            b.box(p(at, 0, 1.0, 0), v3(h[0], 1.5, h[1]), 0, hex(0x857672));
            var stone = m.Rng.init(112);
            for ([_]f32{ -1, 1 }) |s| {
                for (0..5) |i| {
                    const y = 0.15 + @as(f32, @floatFromInt(i)) * 0.46;
                    var x: f32 = 2.08;
                    while (x < 8.84) {
                        const end = @min(x + stone.range(0.48, 1.36), 9);
                        const dye = gfx.mixColor(hex(0x665763), hex(0x998579), stone.range(0.18, 0.95));
                        b.box(p(at, s * (x + end) * 0.5, y, front), v3((end - x) * 0.5 - 0.014, 0.218, stone.range(0.039, 0.073)), 0, dye);
                        x = end;
                    }
                }
                cellar(b, p(at, s * 5.9, 0.91, front + 0.094));
                for ([_]f32{ -4.1, -1.82, 0.56, 2.8, 4.9 }) |z|
                    b.box(p(at, s * 9.5, 3.72, z), v3(0.09, 1.3, 0.117), 0, timber);
                b.box(p(at, s * 9.45, 2.45, 0.2), v3(0.21, 0.16, h[1] + 0.36), 0, timber);
                for ([_]f32{ -3.9, 0.76 }) |z|
                    b.cone(p(at, s * 9.53, 2.48, z), p(at, s * 9.53, 4.85, z + 1.98), 0.14, 0.11, 5, timber, timber);
            }
            b.box(p(at, 0, 3.7, 0.2), v3(h[0] + 0.5, 1.3, h[1] + 0.35), 0, plaster);
            for (0..11) |i| {
                const x = -9.2 + 1.84 * @as(f32, @floatFromInt(i));
                b.box(p(at, x, 3.7, h[1] + 0.58), v3(0.13, 1.3, 0.08), 0, timber);
                if (i < 10 and i % 3 == 1) b.quad(.{ p(at, x, 2.5, h[1] + 0.64), p(at, x + 0.3, 2.5, h[1] + 0.64), p(at, x + 1.84, 4.9, h[1] + 0.64), p(at, x + 1.54, 4.9, h[1] + 0.64) }, timber);
            }
            b.box(p(at, 0, 2.45, h[1] + 0.55), v3(h[0] + 0.7, 0.16, 0.2), 0, timber);
            const leaves = plates.rose.leaves[0];
            const copper = [2]rl.Color{ hex(leaves[0]), hex(leaves[1]) };
            const corner = p(at, 8.48, 0, front + 0.27);
            creeper(b, corner, &.{
                v3(0, -0.1, 0),   v3(-0.3, 0.58, 0.10),  v3(0.05, 1.12, 0.12),
                v3(0, 1.9, 0.3),  v3(0.32, 2.5, 0.54),   v3(-0.21, 3.04, 0.69),
                v3(0, 3.8, 0.62), v3(-0.27, 4.35, 0.61), v3(-1.04, 4.5, 0.67),
            }, 1, copper);
            creeper(b, corner, &.{
                v3(0, 1.9, 0.3), v3(-0.49, 2.02, 0.28), v3(-0.98, 1.68, 0.18), v3(-1.49, 1.75, 0.14),
            }, 0.88, copper);
            roof(b, p(at, 0, 4.9, 0.1), h[0] + 1.5, h[1] + 1.5, 5.0, &slate);
            dormer(b, p(at, -5.16, 7.76, 4.24), slate[3], true);
            dormer(b, p(at, 5.46, 7.52, 4.24), slate[2], false);
            b.box(p(at, 0.4, 2.0, h[1] + 1.0), v3(2.0, 2.4, 1.1), 0, plaster);
            gable(b, p(at, 0.4, 4.3, h[1] + 0.8), 2.9, 3.2, 1.8, slate[1], plaster);
            clockFace(b, p(at, 0.52, 5.33, h[1] + 2.22));
            b.box(p(at, 0.4, 4.23, h[1] + 2.12), v3(2.25, 0.12, 0.17), 0, timber);
            for ([_]f32{ -1, 1 }) |side| {
                const x = 0.4 + side * 1.84;
                b.box(p(at, x, 2.0, h[1] + 2.09), v3(0.13, 2.16, 0.12), 0, timber);
                b.box(p(at, x, 0.28, h[1] + 2.08), v3(0.21, 0.45, 0.20), 0, hex(0x76646a));
                b.cone(p(at, x, 3.12, h[1] + 2.14), p(at, x - side * 0.95, 4.21, h[1] + 2.14), 0.12, 0.087, 5, timber, timber);
                b.cone(p(at, 0.4 + side * 2.87, 4.29, h[1] + 2.60), p(at, 0.7, 7.5, h[1] + 2.60), 0.14, 0.10, 5, timber, timber);
            }
            b.box(p(at, 0.4, 0.04, h[1] + 2.24), v3(1.32, 0.19, 0.39), 0.04, hex(0x837474));
            b.cone(p(at, 0.4, 1.35, h[1] + 2.05), p(at, 0.4, 1.35, h[1] + 2.22), 1.18, 1.18, 11, timber, timber);
            b.cone(p(at, 0.4, 1.35, h[1] + 2.2), p(at, 0.4, 1.35, h[1] + 2.28), 0.98, 0.98, 11, hex(0x8f4a30), hex(0x8f4a30));
            for ([_]f32{ -0.68, -0.39, -0.13, 0.18, 0.48, 0.75 }) |dx| {
                const half = @sqrt(0.91 - dx * dx);
                b.box(p(at, 0.4 + dx, 1.35, h[1] + 2.28), v3(0.012, half, 0.012), 0, timber);
            }
            for ([_]f32{ 0.96, 1.7 }) |y| {
                b.box(p(at, -0.38, y, h[1] + 2.295), v3(0.31, 0.045, 0.024), 0, iron);
                b.box(p(at, -0.58, y, h[1] + 2.32), v3(0.043, 0.105, 0.043), 0, iron);
                for ([_]f32{ -0.45, -0.25 }) |x|
                    b.cone(p(at, x, y, h[1] + 2.31), p(at, x, y, h[1] + 2.34), 0.03, 0.023, 6, brass, brass);
            }
            b.cone(p(at, 1.08, 1.34, h[1] + 2.28), p(at, 1.08, 1.34, h[1] + 2.316), 0.17, 0.15, 8, iron, iron);
            b.blob(p(at, 1.08, 1.34, h[1] + 2.34), v3(0.115, 0.115, 0.085), 4, 0, 0, brass, brass);
            b.cone(p(at, 0.4, 2.0, h[1] + 2.26), p(at, 0.4, 2.0, h[1] + 2.31), 0.31, 0.29, 9, timber, timber);
            b.cone(p(at, 0.4, 2.0, h[1] + 2.26), p(at, 0.4, 2.0, h[1] + 2.33), 0.24, 0.24, 7, lit_glass, lit_glass);
            b.box(p(at, 0.4, 2.0, h[1] + 2.34), v3(0.253, 0.024, 0.017), 0, timber);
            b.box(p(at, 0.4, 2.0, h[1] + 2.34), v3(0.024, 0.253, 0.017), 0, timber);
            for ([_]f32{ -7.0, -4.2, 4.6, 7.2 }, 0..) |x, i| {
                const y: f32 = if (i % 2 == 0) 3.75 else 3.55;
                const s: f32 = if (i == 2) 0.55 else 0.72;
                casement(b, p(at, x, y, h[1] + 0.62), s, i != 3);
            }
            b.box(p(at, -5.9, 8.6, -0.7), v3(0.75, 2.6, 0.75), 0.2, hex(0x857672));
            b.box(p(at, -5.6, 11.4, -0.7), v3(0.62, 0.9, 0.62), 0.5, hex(0x9a5a42));
            b.box(p(at, -5.6, 12.27, -0.7), v3(0.76, 0.145, 0.76), 0.5, timber);
            b.cone(p(at, 7.0, 9.4, 0), p(at, 7.2, 12.2, 0), 0.07, 0.04, 4, iron, iron);
            b.box(p(at, 7.4, 12.1, 0), v3(0.9, 0.05, 0.04), 0, iron);
            b.box(p(at, 8.4, 11.9, 0), v3(0.12, 0.28, 0.05), 0, iron);
            b.tri(.{ p(at, 6, 12.1, 0), p(at, 6.82, 11.76, 0), p(at, 6.82, 12.42, 0) }, iron);
            b.cone(p(at, 2.1, 3.33, h[1] + 2.08), p(at, 2.1, 3.32, h[1] + 2.51), 0.046, 0.032, 4, iron, iron);
            lantern(b, p(at, 2.1, 3.0, h[1] + 2.5));
            b.slump(first, at, 0.75);
        },
        .booth => {
            b.box(p(at, 0, 0.5, 0), v3(h[0], 0.6, h[1]), 0.02, plank);
            for (0..6) |i| b.box(p(at, -1.3 + 0.52 * @as(f32, @floatFromInt(i)), 0.5, h[1] + 0.02), v3(0.03, 0.55, 0.03), 0, timber);
            for ([_]f32{ 0.11, 0.91 }) |y| b.box(p(at, 0, y, 1.05), v3(1.53, 0.065, 0.052), 0, timber);
            for ([_]f32{ -1, 1 }) |s| {
                for ([_]f32{ -0.93, -0.47, 0.03, 0.54, 0.96 }) |z| b.box(p(at, s * 1.51, 0.54, z), v3(0.036, 0.51, 0.028), 0, timber);
                for ([_]f32{ 0.13, 0.96 }) |y| b.box(p(at, s * 1.55, y, 0), v3(0.042, 0.059, 1.04), 0, timber);
                for ([_]f32{ -0.31, 0.13 }, 0..) |z, i| {
                    const y = 0.68 - @as(f32, @floatFromInt(i)) * 0.08;
                    b.box(p(at, s * 1.56, y, z), v3(0.024, 0.22, 0.16), 0, if (i == 0) plaster else hex(0xb3966d));
                    b.box(p(at, s * 1.59, y + 0.17, z), v3(0.024, 0.024, 0.024), 0, iron);
                    for ([_]f32{ -0.078, 0, 0.08 }) |line| b.box(p(at, s * 1.588, y + line, z), v3(0.006, 0.012, 0.105 + line * 0.25), 0, plank);
                }
            }
            b.cone(p(at, 0, 0.51, 1.03), p(at, 0, 0.51, 1.12), 0.39, 0.39, 12, brass, brass);
            b.cone(p(at, 0, 0.51, 1.11), p(at, 0, 0.51, 1.14), 0.34, 0.34, 12, iron, iron);
            for ([_]f32{ -1, 1 }) |s| {
                b.cone(p(at, s * 0.16, 0.30, 1.15), p(at, -s * 0.15, 0.7, 1.15), 0.019, 0.015, 5, brass, brass);
                b.box(p(at, -s * 0.19, 0.67, 1.15), v3(0.066, 0.038, 0.02), 0, brass);
            }
            b.box(p(at, 0, 1.14, 0), v3(h[0] + 0.2, 0.06, h[1] + 0.2), -0.03, hex(0xa87c54));
            for ([_]f32{ -1, 1 }) |sx| {
                const peak = p(at, sx * 1.3, 3.17, 0);
                for ([_]f32{ -1, 1 }) |sz| {
                    const joint = p(at, sx * 1.3, 2.73, sz * 1.0);
                    b.cone(p(at, sx * 1.45, 0, sz * 0.95), joint, 0.07, 0.05, 5, timber, timber);
                    b.cone(joint, peak, 0.062, 0.047, 5, timber, timber);
                    b.cone(p(at, sx * 1.32, 2.3, sz), p(at, sx * 1.3, 2.9, sz * 0.59), 0.041, 0.032, 5, plank, plank);
                    for ([_]f32{ 1.23, 2.32, 2.42 }) |y| {
                        const base = p(at, sx * (1.45 - y * 0.055), y, sz * (0.95 + y * 0.018));
                        b.cone(base, m.add(base, v3(0, 0.052, 0)), 0.072, 0.072, 8, brass, brass);
                    }
                }
            }
            awning(b, at);
            b.cone(p(at, 0.82, 1.2, 0.64), p(at, 0.82, 1.49, 0.64), 0.12, 0.15, 8, iron, iron);
            b.cone(p(at, 0.82, 1.46, 0.64), p(at, 0.82, 1.49, 0.64), 0.16, 0.16, 8, brass, brass);
            for (0..4) |i| {
                const a = @as(f32, @floatFromInt(i));
                const tip = m.add(at, m.add(v3(0.82, 1.72, 0.64), spun(2.4 * a, 0.18, 0.085 * @sin(a * 2))));
                const axis = m.sub(tip, p(at, 0.82, 1.27, 0.64));
                const dye = if (i == 1) cloth[1] else brass;
                b.cone(m.sub(tip, axis), tip, 0.025, 0.022, 6, dye, dye);
                b.cone(tip, m.mad(tip, axis, 0.112), 0.022, 0.008, 6, plaster, plaster);
                b.cone(m.mad(tip, axis, 0.112), m.mad(tip, axis, 0.15), 0.008, 0, 6, iron, iron);
            }
            b.box(p(at, -0.71, 1.25, 0.66), v3(0.38, 0.05, 0.28), 0.24, timber);
            b.box(p(at, -0.71, 1.31, 0.66), v3(0.34, 0.025, 0.26), 0.24, hex(0xcbb48c));
            b.box(p(at, -0.71, 1.34, 0.66), v3(0.018, 0.014, 0.26), 0.24, plank);
        },
        .bench => {
            for ([_]f32{ -0.7, 0.75 }) |x| {
                b.cone(p(at, x, -0.2, 0.27), p(at, x * 0.92, 0.51, 0.17), 0.11, 0.095, 5, timber, timber);
                b.cone(p(at, x, -0.2, -0.19), p(at, x, 1.12, -0.42), 0.10, 0.06, 5, timber, timber);
                b.box(p(at, x, 0.38, 0), v3(0.08, 0.063, 0.35), 0, iron);
            }
            for ([_]f32{ -0.15, 0.17 }) |z| b.box(p(at, 0, 0.50, z), v3(h[0], 0.067, 0.148), 0, plank);
            b.box(p(at, 0, 0.96, -0.33), v3(h[0], 0.127, 0.062), 0, plank);
            for ([_]f32{ -0.7, 0.75 }) |x| b.cone(p(at, x, 0.96, -0.28), p(at, x, 0.96, -0.25), 0.042, 0.036, 5, iron, iron);
            toadstool(b, p(at, 0.95, 0.54, 0.05), 0.24, hex(0xa34a2a), 0.3);
            b.slump(first, at, 0.41);
        },
        .barrel => {
            b.cone(p(at, 0, -0.1, 0), p(at, 0, 0.55, 0), 0.36, 0.45, 8, plank, plank);
            b.cone(p(at, 0, 0.55, 0), p(at, 0.02, 1.1, 0), 0.45, 0.36, 8, plank, plank);
            for ([_]f32{ 0.18, 0.86 }) |y| b.cone(p(at, 0, y, 0), p(at, 0, y + 0.08, 0), 0.44, 0.45, 8, iron, iron);
            b.cone(p(at, 0.02, 1.1, 0), p(at, 0.02, 1.12, 0), 0.31, 0.31, 8, iron, iron);
            for (0..3) |i| {
                const a = @as(f32, @floatFromInt(i)) * 2.2;
                const head = m.add(at, spun(a, 0.34, 1.91 + 0.12 * @sin(a)));
                b.cone(p(at, 0.05, 0.9, 0), head, 0.026, 0.022, 4, brass, brass);
                b.cone(head, m.add(head, spun(a + 1.0, 0.18, -0.035)), 0.045, 0.078, 6, iron, iron);
            }
        },
        .sign => {
            b.cone(p(at, 0, -0.3, 0), p(at, 0.12, 1.7, 0), 0.09, 0.07, 5, timber, timber);
            for ([_]f32{ -1, 1 }) |s| {
                const y = 1.18 + s * 0.2;
                const board = if (s < 0) plank else timber;
                b.box(p(at, s * 0.28, y, 0.09), v3(0.66, 0.15, 0.04), 0, board);
                for ([_]f32{ 0.05, 0.13 }) |z| b.tri(.{ p(at, s * 0.94, y - 0.15, z), p(at, s * 1.14, y, z), p(at, s * 0.94, y + 0.15, z) }, board);
                for ([_]f32{ -0.15, 0.15 }) |edge| b.quad(.{ p(at, s * 0.94, y + edge, 0.05), p(at, s * 1.14, y, 0.05), p(at, s * 1.14, y, 0.13), p(at, s * 0.94, y + edge, 0.13) }, board);
                b.cone(p(at, 0.08, y, 0.13), p(at, 0.08, y, 0.16), 0.031, 0.031, 5, iron, iron);
                b.box(p(at, s * 0.54, y, 0.14), v3(0.25, 0.021, 0.01), 0, brass);
                b.tri(.{ p(at, s * 0.74, y - 0.074, 0.15), p(at, s * 0.92, y, 0.15), p(at, s * 0.74, y + 0.074, 0.15) }, brass);
            }
            b.slump(first, at, 0.8);
        },
        .lamp => lampPost(b, at),
        .mushroom => {
            toadstool(b, at, 2.3, hex(0xa34a2a), 0.10);
            toadstool(b, p(at, 0.97, 0, 0.52), 0.94, hex(0xb8813a), 0.16);
            toadstool(b, p(at, -0.62, 0, 0.7), 0.58, hex(0xa34a2a), -0.2);
        },
    }
}

fn bonnet(b: *Builder) void {
    const steps = 16;
    var outer: [steps + 1]m.Vec3 = undefined;
    var inner: [steps + 1]m.Vec3 = undefined;
    var crown: [steps + 1]m.Vec3 = undefined;
    for (0..steps + 1) |i| {
        const a = m.lerp(-2.27, 2.39, @as(f32, @floatFromInt(i)) / steps);
        const x = @sin(a);
        const y = @cos(a);
        const fold = 0.13 * @sin(a * 6.3) + 0.055 * @cos(a * 10.5);
        const chip: f32 = if (i == 11) 0.32 else 0;
        outer[i] = v3(0.1 + x * (2.92 + fold - chip) - 0.23 * y, 19 + y * (2.86 + fold - chip), 1.85 + 0.96 * y - chip);
        inner[i] = m.add(outer[i], v3(-0.34 * x, -0.34 * y, -0.15));
        crown[i] = v3(0.1 + 2.06 * x, 19 + 2.27 * y, -1.75);
    }
    for (0..steps) |i| {
        const j = i + 1;
        b.quad(.{ outer[i], outer[j], crown[j], crown[i] }, tone(0.51));
        b.quad(.{ outer[i], inner[i], inner[j], outer[j] }, tone(0.74));
        b.quad(.{ inner[i], crown[i], crown[j], inner[j] }, tone(0.26));
        b.tri(.{ crown[i], crown[j], v3(0.1, 18.7, -1.75) }, tone(0.35));
    }
    b.tri(.{ outer[0], crown[0], inner[0] }, tone(0.46));
    b.tri(.{ outer[steps], inner[steps], crown[steps] }, tone(0.46));
}

fn carvedArm(b: *Builder, s: f32) void {
    const shoulder = v3(0.2 + 2.02 * s, 14.8, 0);
    const elbow = v3(0.2 + 4.2 * s, 12.52 + 0.15 * s, 0.8);
    const fist = v3(0.2 + 4.86 * s, 16 + 0.29 * s, 0.8);
    b.cone(shoulder, elbow, 1.01, 0.69, 7, tone(0.49), tone(0.49));
    b.blob(elbow, v3(0.75, 0.71, 0.72), 4, 0.05, 7, tone(0.49), tone(0.49));
    const cuff = m.mix(elbow, fist, 0.44);
    b.cone(elbow, cuff, 0.68, 0.87, 7, tone(0.49), tone(0.49));
    b.cone(m.mix(elbow, fist, 0.35), cuff, 0.92, 0.93, 7, tone(0.71), tone(0.71));
    b.cone(cuff, fist, 0.56, 0.42, 7, tone(0.63), tone(0.63));
    b.blob(fist, v3(0.7, 0.72, 0.75), 4, 0.04, 7, tone(0.61), tone(0.61));
    for ([_]f32{ -0.43, -0.14, 0.14, 0.41 }) |x| {
        const knuckle = m.add(fist, v3(x, 0.62 - 0.68 * x * x, 0.36));
        b.cone(knuckle, m.add(knuckle, v3(-0.07 * s, -0.57, 0.29)), 0.16, 0.14, 5, tone(0.66), tone(0.66));
    }
    b.cone(m.add(fist, v3(-0.5 * s, -0.35, 0.23)), m.add(fist, v3(-0.23 * s, 0, 0.71)), 0.24, 0.18, 5, tone(0.67), tone(0.67));
}

const Bell = struct {
    const bronze = hex(0x52716a);
    const patina = hex(0x40605f);
    const lip = hex(0xa88751);
    const bevel = hex(0x806445);
    const Band = struct { f32, f32, rl.Color };
    const rings = [_]Band{
        .{ -2, 7.3, patina },     .{ 1, 7.3, bevel },       .{ 1.6, 7.7, lip },
        .{ 2.2, 7.6, bronze },    .{ 3, 6.1, bevel },       .{ 3.19, 6.02, lip },
        .{ 3.3, 5.94, bronze },   .{ 4, 5.55, lip },        .{ 4.17, 5.46, patina },
        .{ 5, 5.0, bronze },      .{ 6.4, 4.818, bronze },  .{ 6.9, 4.753, bronze },
        .{ 8.2, 4.584, bronze },  .{ 8.41, 4.557, bronze }, .{ 9.2, 4.454, bronze },
        .{ 10, 4.35, bevel },     .{ 10.22, 4.4, patina },  .{ 11.7, 4.23, lip },
        .{ 11.94, 4.24, bronze }, .{ 12, 4.2, bronze },     .{ 13.5, 3.6, lip },
        .{ 14.1, 2.1, bevel },    .{ 14.4, 0.8, bronze },
    };
    const count = 24;
    const step = std.math.tau / @as(f32, count);

    fn surface(y: f32, angle: f32, lift: f32) m.Vec3 {
        const facet = @mod(angle, step) - step * 0.5;
        for (rings[0 .. rings.len - 1], rings[1..]) |a, d| {
            if (y > d[0]) continue;
            const r = m.lerp(a[1], d[1], (y - a[0]) / (d[0] - a[0]));
            return spun(angle, r * @cos(step * 0.5) / @cos(facet) + lift, y);
        }
        unreachable;
    }

    fn cast(b: *Builder) void {
        for (rings[0 .. rings.len - 1], rings[1..]) |a, d|
            b.cone(v3(0, a[0], 0), v3(0, d[0], 0), a[1], d[1], count, a[2], a[2]);
        for (0..count) |i| {
            const a = step * (@as(f32, @floatFromInt(i)) + 0.5);
            const top = surface(11.63, a, 0.016);
            const base = surface(10.24, a, 0.016);
            const peak = surface(10.86, a, 0.131);
            for ([_]f32{ -1, 1 }) |side| {
                const wing = surface(10.79, a + 0.072 * side, 0.017);
                b.tri(.{ base, wing, peak }, if (side > 0) bevel else lip);
                b.tri(.{ peak, wing, top }, if (side > 0) lip else bevel);
            }
        }
        const fissure = [_][2]f32{
            .{ 0.4, 1.88 },    .{ 1, 1.86 },     .{ 1.6, 1.854 }, .{ 2.2, 1.86 },
            .{ 3, 1.81 },      .{ 3.19, 1.806 }, .{ 3.3, 1.81 },  .{ 4, 1.79 },
            .{ 4.17, 1.794 },  .{ 5, 1.78 },     .{ 6.4, 1.692 }, .{ 6.9, 1.76 },
            .{ 8.2, 1.63 },    .{ 8.41, 1.71 },  .{ 9.2, 1.735 }, .{ 10, 1.78 },
            .{ 10.22, 1.772 }, .{ 10.48, 1.76 }, .{ 11.65, 1.9 },
        };
        for (fissure[0 .. fissure.len - 1], fissure[1..]) |a, d| {
            const w0 = (12 - a[0]) * 0.0021;
            const w1 = (12 - d[0]) * 0.0021;
            b.quad(.{ surface(a[0], a[1] - w0, 0.028), surface(a[0], a[1] + w0, 0.028), surface(d[0], d[1] + w1, 0.028), surface(d[0], d[1] - w1, 0.028) }, iron);
        }
    }
};

fn monument(b: *Builder, o: ground.Monument, at: m.Vec3, moss: rl.Color) void {
    const first = b.count();
    b.role = .stone;
    switch (o.kind) {
        .milkmaid => {
            b.box(v3(0, 0.4, 0), v3(6.4, 1.0, 6.0), 0.05, tone(0.40));
            b.box(v3(0, 1.30, 0), v3(6.55, 0.21, 6.15), 0.05, tone(0.62));
            b.cone(v3(0, 1, 0), v3(0.2, 7, 0), 5.0, 3.3, 9, tone(0.52), tone(0.52));
            b.cone(v3(0.2, 7, 0), v3(0.3, 11.4, 0), 3.3, 1.9, 9, tone(0.56), tone(0.56));
            b.cone(v3(0, 1.4, 1.5), v3(0.2, 11, 1.2), 3.2, 1.2, 5, tone(0.66), tone(0.66));
            b.cone(v3(0.3, 11.2, 0), v3(0.2, 15.6, 0), 1.9, 2.5, 8, tone(0.52), tone(0.52));
            for ([_]f32{ -1, 1 }) |s| {
                b.cone(v3(3.4 * s, 1.48, 3.5), v3(0.3 + s * 1.5, 11.12, 1.17), 0.52, 0.17, 5, tone(0.56), tone(0.56));
                b.cone(v3(2.0 * s, 1.48, 4.23), v3(0.3 + s * 0.72, 11.12, 1.82), 0.39, 0.12, 5, tone(0.69), tone(0.69));
            }
            const bib = [_][2]m.Vec3{
                .{ v3(-1.26, 11.38, 0.94), v3(-1.68, 15.56, 1.29) },
                .{ v3(-0.99, 11.38, 1.58), v3(-1.29, 15.26, 2.04) },
                .{ v3(0.3, 11.38, 2.08), v3(0.2, 14.8, 2.59) },
                .{ v3(1.59, 11.38, 1.58), v3(1.69, 15.26, 2.04) },
                .{ v3(1.86, 11.38, 0.94), v3(2.08, 15.56, 1.29) },
            };
            for (bib[0..4], bib[1..], [_]f32{ 0.74, 0.66, 0.66, 0.74 }) |a, z, shade| {
                b.quad(.{ a[0], z[0], z[1], a[1] }, tone(shade));
                b.tri(.{ a[1], z[1], v3(0.2, 15.3, 0) }, tone(0.72));
            }
            b.cone(v3(0.3, 10.92, 0.08), v3(0.3, 11.72, 0.08), 2.35, 2.23, 11, tone(0.31), tone(0.31));
            b.cone(v3(0.2, 15.4, 0), v3(0.2, 17.2, 0.2), 1.0, 0.9, 7, tone(0.5), tone(0.5));
            b.blob(v3(0.1, 18.9, 0.4), v3(1.9, 2.3, 1.9), 5, 0.05, 3, tone(0.62), tone(0.62));
            bonnet(b);
            b.blob(v3(0.1, 19.3, -1.9), v3(2.1, 2.1, 1.7), 4, 0.05, 4, tone(0.44), tone(0.44));
            b.blob(v3(0.1, 18.9, 1.0), v3(1.55, 2.0, 1.5), 5, 0, 3, tone(0.66), tone(0.66));
            b.cone(v3(0.1, 19.28, 2.31), v3(0.1, 18.47, 2.83), 0.18, 0.26, 4, tone(0.6), tone(0.6));
            for ([_]f32{ -1, 1 }) |s| {
                b.cone(v3(0.1 + s * 0.27, 19.13, 2.39), v3(0.1 + s, 19.28, 2.01), 0.091, 0.049, 4, tone(0.09), tone(0.09));
                b.cone(v3(0.1 + s * 0.26, 19.34, 2.39), v3(0.1 + s * 1.08, 19.51, 1.94), 0.17, 0.24, 5, tone(0.73), tone(0.73));
                b.cone(v3(0.1, 17.95, 2.21), v3(0.1 + s * 0.44, 17.91, 2.17), 0.06, 0.016, 4, tone(0.12), tone(0.12));
            }
            b.cone(v3(-8.8, 15.4, 0.7), v3(8.6, 16.5, 0.7), 0.42, 0.42, 6, tone(0.38), tone(0.38));
            for ([_]f32{ -1, 1 }) |s| {
                const knot = v3(-0.1 + 8.1 * s, 15.95 + s * 0.51, 0.7);
                b.cone(m.add(knot, v3(-0.24, 0, 0)), m.add(knot, v3(0.24, 0, 0)), 0.56, 0.55, 7, tone(0.24), tone(0.24));
                b.cone(v3(0.2, 15.12, 2.12), v3(0.2 + s * 1.78, 16.13, 0.76), 0.29, 0.44, 6, tone(0.72), tone(0.72));
                carvedArm(b, s);
                b.cone(v3(8, 11.35, 0.7), v3(8.0 + s * 1.58, 10.13, 0.7), 0.10, 0.14, 5, tone(0.22), tone(0.22));
            }
            b.cone(v3(8.0, 16.4, 0.7), v3(8.0, 11.35, 0.7), 0.13, 0.11, 5, tone(0.2), tone(0.2));
            b.cone(v3(8.0, 7.2, 0.7), v3(8.0, 10.2, 0.7), 1.3, 1.8, 9, tone(0.5), tone(0.5));
            for ([_]f32{ 7.65, 9.64 }) |y| {
                const radius = 1.46 + (y - 7.2) * 0.16;
                b.cone(v3(8, y, 0.7), v3(8, y + 0.22, 0.7), radius, radius + 0.03, 9, tone(0.21), tone(0.21));
            }
            const fray = v3(-8.0, 12.2, 0.9);
            b.cone(v3(-8.2, 15.4, 0.7), fray, 0.13, 0.1, 5, tone(0.2), tone(0.2));
            b.cone(fray, v3(-8.42, 11.52, 0.81), 0.10, 0.035, 4, tone(0.24), tone(0.24));
            b.cone(fray, v3(-7.77, 11.23, 0.99), 0.073, 0.03, 4, tone(0.26), tone(0.26));
            b.cone(v3(-9.4, 1.0, 5.0), v3(-6.8, 1.9, 6.2), 1.4, 1.9, 9, tone(0.5), tone(0.5));
            b.role = .leaf;
            var rng = m.Rng.init(5);
            pad(b, v3(-2.6, 15.8, 0.67), 1.55, 0.54, &rng, 0.02, moss, 1);
            pad(b, v3(2.63, 7.6, 1.53), 1.09, 0.38, &rng, 0.02, moss, 1);
            const lichen = [2]rl.Color{ moss, gfx.mixColor(moss, brass, 0.28) };
            creeper(b, m.zero3, &.{
                v3(-3.26, 15.88, 1.12), v3(-3.42, 15.23, 1.37), v3(-3.29, 14.62, 1.27), v3(-3.39, 13.7, 1.47),
            }, 1.52, lichen);
            creeper(b, m.zero3, &.{
                v3(2.77, 7.62, 1.98), v3(3.13, 6.93, 1.85), v3(2.98, 6.15, 2.03), v3(3.19, 5.02, 2.28), v3(2.99, 4.27, 2.87),
            }, 1.58, lichen);
            b.role = .plain;
            b.slump(first, m.zero3, 0.55);
        },
        .bell, .clock => {
            b.role = .plain;
            if (o.kind == .bell) {
                Bell.cast(b);
                const bronze = Bell.bronze;
                for (0..16) |i| {
                    const a = @as(f32, @floatFromInt(i)) * std.math.pi / 8;
                    const t = a / 2;
                    b.cone(v3(2.4 * @cos(t), 15 + 2.9 * @sin(t), 0), v3(2.4 * @cos(t + 0.2), 15 + 2.9 * @sin(t + 0.2), 0), 0.62, 0.62, 9, bronze, bronze);
                }
                for ([_]f32{ -1, 1 }) |s| b.cone(v3(s * 2, 13.4, 0), v3(s * 2.4, 15.1, 0), 0.96, 0.63, 9, bronze, bronze);
                creeper(b, m.zero3, &.{
                    v3(0, 17.7, 0.49),               v3(2, 16.3, 0.6),
                    Bell.surface(13.65, 0.65, 0.08), Bell.surface(13.3, 0.86, 0.18),
                    Bell.surface(12, 1.1, 0.22),     Bell.surface(10.2, 1.04, 0.24),
                    Bell.surface(9, 0.99, 0.16),     Bell.surface(8.17, 1.15, 0.12),
                    Bell.surface(7, 1.28, 0.12),
                }, 1.75, .{ moss, plank });
            } else {
                b.role = .timber;
                b.box(v3(0, 0, 0), v3(5, 2, 3.6), 0, timber);
                b.box(v3(0, 2, 0), v3(5.4, 0.36, 3.9), 0, brass);
                b.box(v3(0, 7.2, 0), v3(3.35, 5.1, 2.45), 0, timber);
                b.box(v3(0, 7.2, 2.5), v3(2.3, 4.8, 0.1), 0, iron);
                b.cone(v3(0, 12, 2.7), v3(-0.6, 5, 2.7), 0.17, 0.12, 7, brass, brass);
                b.cone(v3(-0.6, 5, 2.6), v3(-0.6, 5, 3.1), 1.36, 1.18, 14, brass, brass);
                b.cone(v3(-0.6, 5, 3.08), v3(-0.6, 5, 3.22), 1.00, 0.96, 16, timber, timber);
                b.blob(v3(-0.6, 5, 3.19), v3(0.81, 0.81, 0.21), 7, 0, 1, brass, brass);
                for ([_]f32{ 2.56, 9.49 }) |y| b.box(v3(0, y, 2.74), v3(3.58, 0.13, 0.17), 0, plank);
                for ([_]f32{ -1, 1 }) |s| {
                    b.cone(v3(s * 3.2, 2, 2.4), v3(s * 3.2, 13, 2.4), 0.48, 0.33, 7, plank, plank);
                    b.box(v3(s * 2.29, 6, 2.61), v3(0.075, 3.55, 0.11), 0, brass);
                    for ([_]f32{ 2.5, 8.88, 9.19 }) |y|
                        b.cone(v3(s * 3.2, y, 2.4), v3(s * 3.2, y + 0.16, 2.4), 0.55, 0.51, 10, brass, brass);
                    b.blob(v3(s * 4.1, 17, 0), v3(1.1, 1.3, 1), 4, 0.06, 1, plank, brass);
                }
                b.box(v3(0, 14, 0), v3(4.48, 4.3, 2.8), 0, timber);
                b.box(v3(0, 18.29, 0), v3(4.78, 0.18, 3.23), 0, plank);
                gable(b, v3(0, 18.41, 0), 5.02, 2.29, 3.46, iron, timber);
                const peak = v3(0.3, 20.7, 3.46);
                for ([_]f32{ -1, 1 }) |side|
                    b.cone(v3(side * 5, 18.41, 3.46), peak, 0.15, 0.105, 5, brass, brass);
                b.cone(peak, m.add(peak, v3(0, 0, -6.92)), 0.18, 0.18, 6, plank, plank);
                b.blob(peak, v3(0.39, 0.56, 0.39), 4, 0, 1, brass, brass);
                const start = b.count();
                clockFace(b, m.zero3);
                for (0..60) |j| {
                    if (j % 5 == 0) continue;
                    const a = std.math.tau * @as(f32, @floatFromInt(j)) / 60;
                    const dir = v3(@cos(a), @sin(a), 0);
                    const mid = v3(0, 0, 0.225);
                    b.cone(m.mad(mid, dir, 0.524), m.mad(mid, dir, 0.55), 0.007, 0.008, 4, plank, plank);
                }
                b.cone(v3(0, 0, 0.285), v3(0, 0, 0.311), 0.049, 0.044, 8, iron, iron);
                for (start..b.count()) |i| {
                    const p = b.pos.items[3 * i ..][0..3];
                    p.* = .{ p[0] * 5.9, 14 + p[1] * 5.9, 2.7 + p[2] * 5.9 };
                }
                creeper(b, m.zero3, &.{ v3(-4, 18, 3), v3(-4.2, 15, 3.4), v3(-3.7, 13, 3.9), v3(-4, 10, 3.4), v3(-3, 8, 3) }, 2.7, .{ moss, plank });
            }
            b.slump(first, m.zero3, 0.67);
        },
        .pail => {
            b.role = .plain;
            b.cone(v3(0, -0.1, 0), v3(0.03, 0.78, 0), 0.32, 0.43, 14, plank, plank);
            for ([_]f32{ 0.12, 0.56 }) |y| b.cone(v3(0, y, 0), v3(0, y + 0.08, 0), 0.36 + 0.09 * y, 0.37 + 0.09 * y, 14, iron, iron);
            b.cone(v3(0.03, 0.72, 0), v3(0.03, 0.80, 0), 0.38, 0.37, 14, hex(0xe2d6b8), hex(0xe2d6b8));
            for (0..6) |i| {
                const a = std.math.pi * @as(f32, @floatFromInt(i)) / 6.0;
                const c = a + std.math.pi / 6.0;
                b.cone(v3(0.42 * @cos(a) + 0.03, 0.76 + 0.16 * @sin(a), 0.36 * @sin(a)), v3(0.42 * @cos(c) + 0.03, 0.76 + 0.16 * @sin(c), 0.36 * @sin(c)), 0.022, 0.022, 5, iron, iron);
            }
        },
    }
    b.role = .plain;
    b.give = 0;
    for (first..b.count()) |i| {
        const p = b.pos.items[i * 3 ..][0..3];
        const q = m.add(at, o.place(v3(p[0], p[1], p[2])));
        p.* = .{ q.x, q.y, q.z };
        const n = b.nrm.items[i * 3 ..][0..3];
        const rotated = m.norm(o.place(v3(n[0], n[1], n[2])));
        n.* = .{ rotated.x, rotated.y, rotated.z };
    }
}

/// Keep chimney smoke low and drifting away from the roofline.
pub fn drawLife(r: *gfx.Renderer, g: *const ground.Ground, time: f32) void {
    if (r.casting) return;
    if (g.layout.indoor) return @import("lounge.zig").sparks(r, time);
    const sky = g.layout.plate;
    const steam = gfx.mixColor(gfx.selfLit(sky.sky_low, 0.82), gfx.selfLit(sky.paper, 0.82), 0.38);
    for (g.layout.buildings) |b| if (b.kind == .clubhouse) {
        const from = m.add(g.seat(b.x, b.z), v3(-4.95, 12.5, -0.69));
        const puffs = 9;
        for (0..puffs) |i| {
            const t = @mod(time * 0.078 + @as(f32, @floatFromInt(i)) / puffs, 1);
            const size = (0.25 + 0.48 * t) * m.smoothstep(1, 0.67, t);
            if (size < 0.01) continue;
            const curl = v3(-5.4 * t * t, 3.5 * t + 0.12 * @sin(t * 10), 0.19 * @sin(t * 7));
            const axis = m.norm(v3(-3.2 * t, 1, 0));
            const tint = gfx.mixColor(steam, gfx.selfLit(sky.sky_high, 0.82), t * 0.34);
            r.part(.ball, m.add(from, curl), m.scale(v3(axis.y, -axis.x, 0), size * 0.64), m.scale(axis, 1.34 * size), v3(0, 0, 0.72 * size), tint);
        }
    };
}

/// A leaf caught by a gust. The wind line is short and only shows in the
/// middle distance, where it can tell a golfer something about the shot.
pub fn drawWind(r: *gfx.Renderer, g: *const ground.Ground, lens: m.Vec3, around: m.Vec3, wind: m.Vec3, time: f32) void {
    const blow = m.len(wind);
    if (r.casting or blow < 1.5) return;
    const dir = m.norm(wind);
    const across = m.rightOf(dir);
    const inks = g.layout.plate;
    const parts = 12;
    const trail = gfx.mixColor(gfx.selfLit(inks.sky_low, 0.78), gfx.selfLit(inks.paper, 0.78), 0.50);
    const spacing = 12;
    rl.gl.rlDisableBackfaceCulling();
    defer rl.gl.rlEnableBackfaceCulling();
    for (0..3) |ix| for (0..3) |iz| {
        const x = @floor(around.x / spacing) + @as(f32, @floatFromInt(ix)) - 1;
        const z = @floor(around.z / spacing) + @as(f32, @floatFromInt(iz)) - 1;
        const center = v3((x + 0.5) * spacing, 0, (z + 0.5) * spacing);
        const nearby = m.smoothstep(1.5 * spacing, 0.92 * spacing, m.distXZ(center, around));
        if (nearby == 0) continue;
        const k = m.noise(x, z, 60) * std.math.pi;
        const clock = time * (0.10 + 0.017 * blow) + k;
        const lot = @floor(clock);
        const run = clock - lot;
        const wide = 4 * m.noise(x + lot, z, 61);
        const tall = 3.45 + 1.2 * m.noise(x, z + lot, 62);
        const long = 12 + blow * 0.65;
        const gust = m.noise(x - lot, z + lot, 63);
        const loop = gust > 0.78;
        var last: ?m.Vec3 = null;
        for (0..parts + 1) |j| {
            const u = @as(f32, @floatFromInt(j)) / parts;
            const s = run - 0.23 * (1 - u);
            if (s <= 0) continue;
            const turn = if (loop) std.math.tau * m.clamp((s - 0.36) / 0.24, 0, 1) else 0;
            const rad = 0.24 * long / std.math.tau;
            const along = long * (s - 0.5) + rad * (@sin(turn) - turn);
            const flat = m.add(center, m.add(m.scale(dir, along), m.scale(across, wide + 0.59 * @sin(s * 9 + k))));
            const height = 0.23 + tall * (1 - s) + 0.46 * @sin(s * 8 + k * 2) * @sin(s * std.math.pi) + rad * (1 - @cos(turn));
            const at = v3(flat.x, g.heightAt(flat.x, flat.z) + height, flat.z);
            const clear = m.smoothstep(1.6, 7.0, g.edge(.green, flat.x, flat.z));
            const visible = nearby * clear * m.smoothstep(5, 10, m.len(m.sub(at, lens))) * m.smoothstep(0, 0.14, run) * m.smoothstep(1, 0.84, run);
            if (last) |from| {
                const radius = 0.014 * visible * @sin(std.math.pi * u) * m.smoothstep(0, 0.11, s);
                if (radius > 0.002 and gust > -0.12) r.limb(from, at, radius, trail);
            }
            if (j == parts and visible > 0.04) {
                const yaw = 0.74 * @sin(9 * s + k);
                const pitch = -0.29 + 0.65 * @sin(15 * s + k) + turn;
                const roll = 11 * s + k * 2;
                const lateral = m.add(m.scale(across, @cos(yaw)), m.scale(dir, -@sin(yaw)));
                const spine = m.add(m.scale(m.cross(m.up3, lateral), @cos(pitch)), m.scale(m.up3, @sin(pitch)));
                const side = m.add(m.scale(lateral, @cos(roll)), m.scale(m.cross(lateral, spine), @sin(roll)));
                const size = (0.14 + 0.024 * @cos(k)) * visible;
                const c = hex(if (gust > 0.24) inks.leaves[2][0] else inks.leaves[0][0]);
                r.part(.oak_leaf, at, m.scale(side, size), m.scale(spine, size), m.scale(m.cross(side, spine), size), c);
            }
            last = at;
        }
    };
}

fn roof(b: *Builder, at: m.Vec3, hx: f32, hz: f32, h: f32, inks: []const rl.Color) void {
    const rows = 7;
    const ridge = hx - hz * 0.62;
    var rng = m.Rng.init(31);
    for (0..rows) |i| {
        const t0 = @as(f32, @floatFromInt(i)) / rows;
        const t1 = @as(f32, @floatFromInt(i + 1)) / rows;
        const curve = struct {
            fn y(t: f32) f32 {
                return t * (0.72 + 0.28 * t);
            }
        }.y;
        for ([_]f32{ -1, 1 }) |side| {
            const n: usize = if (i % 2 == 0) 18 else 17;
            const w0 = m.lerp(hx, ridge, t0);
            const w1 = m.lerp(hx, ridge, t1);
            const y0 = h * curve(t0);
            const y1 = h * curve(t1);
            const z0 = hz * (1 - t0);
            const z1 = hz * (1 - t1);
            b.quad(.{
                m.add(at, v3(-side * w0, y0 - 0.18, side * z0)),
                m.add(at, v3(side * w0, y0 - 0.18, side * z0)),
                m.add(at, v3(side * w1, y1 - 0.18, side * z1)),
                m.add(at, v3(-side * w1, y1 - 0.18, side * z1)),
            }, iron);
            for (0..n) |k| {
                const left = @as(f32, @floatFromInt(k)) / @as(f32, @floatFromInt(n)) * 2 - 1;
                const right = @as(f32, @floatFromInt(k + 1)) / @as(f32, @floatFromInt(n)) * 2 - 1;
                const drop = rng.range(0.02, 0.13);
                const c = inks[@intFromFloat(rng.range(0, @as(f32, @floatFromInt(inks.len)) - 0.01))];
                const l = m.add(at, v3(side * left * w0, y0 - drop, side * (z0 + 0.18)));
                const r = m.add(at, v3(side * right * w0, y0 - drop, side * (z0 + 0.18)));
                b.quad(.{
                    l,                                                      r,
                    m.add(at, v3(side * right * w1, y1 + 0.04, side * z1)), m.add(at, v3(side * left * w1, y1 + 0.04, side * z1)),
                }, c);
                const lip = v3(0, -0.071, 0);
                b.quad(.{ m.add(l, lip), m.add(r, lip), r, l }, iron);
            }
            const a = m.add(at, v3(side * (w0 + 0.12), y0 - 0.1, side * z0));
            const d = m.add(at, v3(side * (w0 + 0.12), y0 - 0.1, -side * z0));
            const e = m.add(at, v3(side * w1, y1, -side * z1));
            b.tri(.{ a, d, e }, inks[i % inks.len]);
            if (i + 1 < rows) b.tri(.{ a, e, m.add(at, v3(side * w1, y1, side * z1)) }, inks[i % inks.len]);
        }
    }
    b.cone(m.add(at, v3(-ridge - 0.21, h, 0)), m.add(at, v3(ridge + 0.21, h, 0)), 0.23, 0.21, 6, iron, iron);
    b.box(m.add(at, v3(0, -0.12, 0)), v3(hx - 0.3, 0.14, hz - 0.3), 0, timber);
}

fn gable(b: *Builder, at: m.Vec3, hx: f32, h: f32, depth: f32, c: rl.Color, face: rl.Color) void {
    const z = depth - 0.35;
    const l = m.add(at, v3(-hx, 0, depth));
    const r = m.add(at, v3(hx, 0, depth));
    const t = m.add(at, v3(0.3, h, depth));
    const back = v3(0, 0, -2 * depth);
    b.quad(.{ l, t, m.add(t, back), m.add(l, back) }, c);
    b.quad(.{ t, r, m.add(r, back), m.add(t, back) }, gfx.mixColor(c, timber, 0.25));
    b.tri(.{ m.add(at, v3(-hx + 0.3, 0, z)), m.add(at, v3(hx - 0.3, 0, z)), m.add(at, v3(0.3, h - 0.2, z)) }, face);
}

test "broadleaf sprays keep the same anchor, reach and wind at both distances" {
    for ([_]ground.TreeKind{ .oak, .birch }) |kind| for (1..variants + 1) |seed| {
        var near = std.AutoHashMap([4]u32, void).init(std.testing.allocator);
        defer near.deinit();
        for (1..3) |detail| {
            var b = Builder{};
            defer b.deinit();
            tree(&b, kind, @intCast(seed), detail);
            for (0..b.count()) |i| {
                if (b.uv.items[2 * i + 1] != @as(f32, @floatFromInt(@intFromEnum(gfx.Role.leaf)))) continue;
                const p = b.pos.items[3 * i ..][0..3];
                const key = [4]f32{ p[0], p[1], p[2], b.uv.items[2 * i] };
                if (detail == 1) try near.put(@bitCast(key), {}) else try std.testing.expect(near.contains(@bitCast(key)));
            }
        }
        try std.testing.expect(near.count() > 0);
    };
}

test "distant trees keep the crown of the near tree with fewer vertices" {
    var b = Builder{};
    defer b.deinit();
    for (std.enums.values(ground.TreeKind)) |kind| for (1..variants + 1) |seed| {
        var high: [2]f32 = .{ 0, 0 };
        var count: [2]usize = undefined;
        for (0..2) |level| {
            const first = b.count();
            tree(&b, kind, @intCast(seed), level + 1);
            count[level] = b.count() - first;
            try std.testing.expectEqual(gfx.Role.plain, b.role);
            try std.testing.expectEqual(@as(f32, 0), b.give);
            for (first..b.count()) |i| {
                const n = b.nrm.items[3 * i ..][0..3];
                try std.testing.expectApproxEqAbs(@as(f32, 1), m.len(v3(n[0], n[1], n[2])), 0.001);
                const uv = b.uv.items[2 * i ..][0..2];
                const leaf = uv[1] == @as(f32, @floatFromInt(@intFromEnum(gfx.Role.leaf)));
                if (!leaf) try std.testing.expectEqual(@as(f32, 0), uv[0]);
                if (leaf) try std.testing.expect(uv[0] > 0 or i % 3 == 2);
                const p = b.pos.items[3 * i ..][0..3];
                try std.testing.expect(m.len(v3(p[0], p[1], p[2])) + 2 * uv[0] < treeReach(kind));
                high[level] = @max(high[level], p[1]);
            }
        }
        try std.testing.expect(count[1] < count[0]);
        try std.testing.expect(high[0] > ground.Tree.form(kind).crown_y);
        try std.testing.expectApproxEqAbs(high[0], high[1], 0.25);
    };
}

test "every bough and spray shares a path of wind-matched vertices to the trunk" {
    const Graph = struct {
        fn find(parent: []usize, start: usize) usize {
            var i = start;
            while (parent[i] != i) {
                parent[i] = parent[parent[i]];
                i = parent[i];
            }
            return i;
        }
    };
    const allocator = std.testing.allocator;
    for (std.enums.values(ground.TreeKind)) |kind| for (1..variants + 1) |seed| for (1..3) |detail| {
        var b = Builder{};
        defer b.deinit();
        tree(&b, kind, @intCast(seed), detail);
        const triangles = try allocator.alloc(usize, b.count() / 3);
        defer allocator.free(triangles);
        for (triangles, 0..) |*parent, id| parent.* = id;
        var seen = std.AutoHashMap([4]u32, usize).init(allocator);
        defer seen.deinit();
        for (0..b.count()) |i| {
            const p = b.pos.items[3 * i ..][0..3];
            const key = [4]f32{ p[0], p[1], p[2], b.uv.items[2 * i] };
            const entry = try seen.getOrPut(@bitCast(key));
            if (entry.found_existing) {
                triangles[Graph.find(triangles, i / 3)] = Graph.find(triangles, entry.value_ptr.*);
            } else entry.value_ptr.* = i / 3;
        }
        errdefer std.debug.print("{s} variant {d}, detail {d}\n", .{ @tagName(kind), seed, detail });
        const root = Graph.find(triangles, 0);
        for (0..triangles.len) |i| try std.testing.expectEqual(root, Graph.find(triangles, i));
    };
}

test "the wind catches the creeper leaves and leaves the next stone still" {
    var b = Builder{ .role = .stone };
    defer b.deinit();
    creeper(&b, m.zero3, &.{ m.zero3, v3(-1, 0.5, 0), v3(-1, 1.5, 0.16) }, 1, cloth);
    var moving: usize = 0;
    for (0..b.count()) |i| {
        if (b.uv.items[2 * i] > 0) moving += 1;
    }
    try std.testing.expect(moving > 0 and moving < b.count());
    try std.testing.expectEqual(gfx.Role.stone, b.role);
    try std.testing.expectEqual(@as(f32, 0), b.give);
}

test "a monument turns its normals with the stone and leaves the next prop still" {
    var b = Builder{};
    defer b.deinit();
    const at = v3(1, 2, 3);
    const statue = ground.Monument{ .kind = .milkmaid, .x = 1, .z = 3 };
    monument(&b, statue, at, timber);
    const count = b.count();
    var turned = statue;
    turned.yaw = 1.14;
    turned.size = 2;
    monument(&b, turned, at, timber);
    try std.testing.expectEqual(count * 2, b.count());
    try std.testing.expectEqual(@as(f32, 0), b.give);
    for (0..count) |i| {
        const before = b.nrm.items[3 * i ..][0..3];
        const after = b.nrm.items[3 * (i + count) ..][0..3];
        const normal = m.norm(turned.place(v3(before[0], before[1], before[2])));
        try std.testing.expectApproxEqAbs(@as(f32, 1), m.dot(normal, v3(after[0], after[1], after[2])), 0.001);
    }
}
