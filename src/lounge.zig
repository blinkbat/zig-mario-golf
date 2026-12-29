const std = @import("std");
const plates = @import("plate.zig");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const scenery = @import("scenery.zig");
const v3 = m.v3;
const hex = gfx.hex;
const mix = gfx.mixColor;
const Builder = gfx.Builder;
const rose = plates.rose;
const dark = hex(0x362436);
const oak = hex(0x714133);
const teal = hex(0x335351);
const rust = hex(0x963c29);
const gold = hex(0xd49950);
const brass = hex(0xc49354);
const timber = hex(0x5a3f3c);
const plank = hex(0x8a6248);
const plaster = hex(0xb79a78);
const iron = hex(0x3a3246);
pub const hearth_x = -4.99;

pub fn build(b: *Builder, lamps: *gfx.Lamps) void {
    b.role = .timber;
    b.box(v3(0, -0.29, 0), v3(14, 0.21, 9), 0, dark);
    for (0..32) |i| {
        const z = @as(f32, @floatFromInt(i)) * 0.46 - 5;
        const seam = m.noise(z, 3, 8) * 5;
        for ([_]f32{ -1, 1 }) |s| {
            const w = (12 - s * seam) / 2;
            const c = gfx.mixColor(oak, plank, 0.36 + 0.27 * m.noise(z * 12, s, 9));
            b.box(v3(seam + s * w, -0.075, z), v3(w - 0.01, 0.061, 0.226), 0, c);
        }
    }
    b.box(v3(0, 3, -4.68), v3(11, 4, 0.23), 0, teal);
    for (0..36) |i| {
        const x = @as(f32, @floatFromInt(i)) * 0.54 - 9.5;
        b.box(v3(x, 0.76, -4.41), v3(0.263, 0.76, 0.085), 0, if (i % 4 == 0) timber else oak);
    }
    for ([_]f32{ 0.13, 1.49, 4.92 }) |y| b.box(v3(0, y, -4.28), v3(9, 0.09, 0.13), 0, timber);
    for ([_]f32{ -1, 1 }) |s| {
        b.box(v3(8.24 * s, 3, 0), v3(0.2, 4, 6), 0, teal);
        for ([_]f32{ 0.14, 1.47, 4.2 }) |y| b.box(v3(7.953 * s, y, 0), v3(0.072, 0.094, 5), 0, timber);
        b.box(v3(7.94 * s, 1.53, 0), v3(0.076, 0.017, 5), 0, plank);
        for (0..6) |i| {
            const z = @as(f32, @floatFromInt(i)) * 1.6 - 4;
            b.box(v3(8 * s, 2.8, z), v3(0.1, 3.2, 0.095), 0, dark);
            if (i < 5) {
                b.box(v3(8 * s, 0.75, z + 0.8), v3(0.052, 0.74, 0.78), 0, timber);
                b.box(v3(7.95 * s, 0.8, z + 0.8), v3(0.02, 0.51, 0.598), 0, oak);
                b.box(v3(7.932 * s, 0.8, z + 0.8), v3(0.01, 0.421, 0.508), 0, mix(oak, timber, 0.5));
                if (i % 2 == 0) banner(b, s, z + 0.8, if (i == 2) rust else hex(rose.leaves[0][1]));
            }
            if (i == 1 or i == 3) scenery.lantern(b, v3(7.75 * s, 2.55, z));
        }
        for ([_]f32{ 1.45, 6.94 }) |d| {
            b.box(v3(d * s, 2.9, -4.23), v3(0.13, 3.2, 0.16), 0, timber);
            scenery.lantern(b, v3(d * s, 2.57, -3.94));
        }
    }
    b.role = .wool;
    for ([_]rl.Color{ dark, rust, gold, rust, teal }, 0..) |c, i| {
        const t = @as(f32, @floatFromInt(i));
        b.box(v3(0, -0.01 + 0.002 * t, 0.34), v3(5.95 - 0.1 * t, 0.006, 2.43 - 0.11 * t), 0, c);
    }
    for ([_]f32{ -1, 1 }) |s| {
        const thread = mix(teal, brass, 0.48);
        for ([_]f32{ -1, 1 }) |d| {
            const root = v3(s * 5.19, 0.008, 0.34 + d * 1.44);
            const tip = v3(s * 3.52, 0.008, 0.34 + d * 0.67);
            const across = v3(0.036 * s, 0, -0.048 * d);
            b.tri(.{ m.add(root, across), m.sub(root, across), tip }, thread);
            for (0..5) |i| {
                const at = m.mix(root, tip, 0.105 + 0.173 * f(i));
                const w = 1.0 - f(i) * 0.135;
                for ([_]m.Vec3{ v3(-0.37 * s, 0, 0.081 * d), v3(-0.12 * s, 0, -0.37 * d) }) |leaf| {
                    const mid = m.mad(at, leaf, w * 0.53);
                    const side = v3(leaf.z * 0.22 * w, 0, -leaf.x * 0.22 * w);
                    b.quad(.{ at, m.add(mid, side), m.mad(at, leaf, w), m.sub(mid, side) }, thread);
                }
            }
        }
        for (0..21) |i| {
            const x = @as(f32, @floatFromInt(i)) * 0.51 - 5.1;
            const z = 0.34 + s * 1.79;
            b.box(v3(x, 0.004, z), v3(0.092, 0.003, 0.092), 0.785, if (i % 2 == 0) brass else rust);
        }
        for (0..34) |i| b.box(v3(6 * s, -0.006, -2 + @as(f32, @floatFromInt(i)) * 0.14), v3(0.124, 0.006, 0.03), 0.03, plaster);
    }
    b.box(v3(0, -0.004, 3.86), v3(1.66, 0.009, 0.54), 0, dark);
    for (0..10) |i| b.box(v3(0, 0.006, 3.46 + @as(f32, @floatFromInt(i)) * 0.09), v3(1.49, 0.002, 0.021), 0, plank);
    b.role = .plain;
    fireplace(b);
    woodpile(b);
    window(b);
    sideboard(b);
    lamps.append(.{ hearth_x, 0.88, -2.87, 1.12 }) catch unreachable;
    lamps.append(.{ 4.2, 3.0, -4.18, 0.58 }) catch unreachable;
}

fn f(i: usize) f32 {
    return @floatFromInt(i);
}

fn shaft(b: *Builder, a: m.Vec3, end: m.Vec3, radius: f32, c: rl.Color) void {
    b.cone(a, end, radius, radius, 8, c, c);
}

fn archPoint(angle: f32, outer: bool, z: f32) m.Vec3 {
    const x = @cos(angle);
    const rise = @sin(angle);
    if (!outer) return v3(hearth_x + 1.13 * x, 1.14 + 0.52 * rise, z);
    const k = 1 / @max(@abs(x), rise);
    return v3(hearth_x + 1.76 * x * k, 1.14 + 0.82 * rise * k, z);
}

fn fireplace(b: *Builder) void {
    const stone = mix(hex(rose.stone), timber, 0.39);
    const soot = gfx.selfLit(rose.ink, 0.92);
    b.box(v3(hearth_x, 2.85, -4.18), v3(1.59, 3.25, 0.32), 0, timber);
    var rng = m.Rng.init(615);
    for (0..14) |j| {
        const y = 0.16 + 0.335 * f(j);
        var x: f32 = -1.59;
        while (x < 1.58) {
            var w = rng.range(0.54, 1.03);
            if (x + w > 1.32) w = 1.59 - x;
            const shade = mix(timber, oak, rng.unit());
            const brick = if (j < 6) gfx.lit(mix(dark, rust, rng.range(0.08, 0.32)), if (j < 3) 0.38 else 0.84) else shade;
            b.box(v3(hearth_x + x + w * 0.5, y, -3.836), v3(w * 0.5 - 0.012, 0.157, 0.055), 0, brick);
            x += w;
        }
    }
    b.box(v3(hearth_x, 0.08, -3.45), v3(2.02, 0.09, 0.74), 0, dark);
    for (0..5) |i| b.box(v3(hearth_x + (f(i) - 2) * 0.8, 0.183, -3.45), v3(0.395, 0.047, 0.75), 0, mix(stone, timber, rng.unit()));
    for ([_]f32{ -1, 1 }) |s| {
        const x = hearth_x + s * 1.445;
        b.box(v3(x, 1.05, -3.79), v3(0.30, 0.85, 0.42), 0, soot);
        for (0..3) |i| b.box(v3(x, 0.38 + f(i) * 0.305, -3.67), v3(0.315, 0.146, rng.range(0.37, 0.41)), 0, mix(stone, plank, rng.unit()));
        b.box(v3(x, 0.33, -3.65), v3(0.37, 0.104, 0.45), 0, stone);
        b.box(v3(x, 1.13, -3.65), v3(0.36, 0.055, 0.44), 0, plaster);
    }
    b.box(v3(hearth_x, 1.82, -3.64), v3(1.74, 0.16, 0.33), 0, dark);
    for (0..12) |i| {
        const a = std.math.pi * f(i) / 12;
        const z = rng.range(-3.26, -3.215);
        const dye = mix(stone, plaster, rng.range(0.02, 0.44));
        var p: [8]m.Vec3 = undefined;
        for (&p, 0..) |*q, k| {
            const angle = a + @as(f32, if (k & 1 == 0) 0.006 else std.math.pi / 12.0 - 0.006);
            q.* = archPoint(angle, k & 2 != 0, if (k < 4) z else -3.8);
        }
        for ([_][4]usize{ .{ 0, 2, 3, 1 }, .{ 0, 1, 5, 4 }, .{ 2, 0, 4, 6 }, .{ 1, 3, 7, 5 }, .{ 3, 2, 6, 7 } }) |idx|
            b.quad(.{ p[idx[0]], p[idx[1]], p[idx[2]], p[idx[3]] }, dye);
    }
    b.role = .timber;
    b.box(v3(hearth_x, 1.987, -3.67), v3(1.88, 0.075, 0.5), 0, timber);
    b.box(v3(hearth_x, 2.056, -3.67), v3(1.92, 0.024, 0.55), 0, brass);
    b.box(v3(hearth_x, 2.14, -3.67), v3(2, 0.071, 0.61), 0, oak);
    for ([_]f32{ -1, 1 }) |s| {
        const x = hearth_x + s * 1.45;
        b.box(v3(x, 1.79, -3.2), v3(0.133, 0.15, 0.125), 0, oak);
        b.box(v3(x, 1.626, -3.2), v3(0.081, 0.081, 0.086), 0, timber);
        shaft(b, v3(x, 1.79, -3.08), v3(x, 1.79, -3.055), 0.059, brass);
        b.box(v3(hearth_x + s * 1.56, 3.58, -3.78), v3(0.085, 1.4, 0.109), 0, oak);
    }
    b.role = .plain;
    scenery.clockFace(b, v3(hearth_x, 3.42, -3.75));
    trophy(b, v3(hearth_x - 1.26, 2.21, -3.45), 0.86);
    trophy(b, v3(hearth_x + 1.21, 2.21, -3.45), 0.66);
    grate(b, &rng);
}

fn trophy(b: *Builder, at: m.Vec3, size: f32) void {
    const foot = m.mad(at, m.up3, size * 0.15);
    const bowl = m.mad(at, m.up3, size * 0.41);
    const lip = m.mad(at, m.up3, size * 0.83);
    b.box(m.mad(at, m.up3, 0.075 * size), v3(0.25 * size, 0.075 * size, 0.2 * size), 0, timber);
    b.box(m.add(at, v3(0, 0.075 * size, 0.2 * size)), v3(0.135 * size, 0.04 * size, 0.01), 0, brass);
    b.cone(foot, bowl, 0.15 * size, 0.038 * size, 10, brass, gold);
    b.cone(bowl, lip, 0.085 * size, 0.265 * size, 12, brass, gold);
    shaft(b, lip, m.mad(lip, m.up3, 0.035 * size), 0.285 * size, gold);
    shaft(b, m.mad(lip, m.up3, 0.036 * size), m.mad(lip, m.up3, 0.04 * size), 0.23 * size, oak);
    for ([_]f32{ -1, 1 }) |s| {
        var last = m.add(lip, v3(s * size * 0.21, -0.07 * size, 0));
        for (1..8) |i| {
            const a = f(i) * 0.51;
            const p = m.add(lip, v3(s * size * (0.23 + 0.18 * @sin(a)), size * (0.15 * @cos(a) - 0.2), 0));
            shaft(b, last, p, 0.028 * size, gold);
            last = p;
        }
    }
}

fn log(b: *Builder, a: m.Vec3, end: m.Vec3, radius: f32) void {
    const axis = m.norm(m.sub(end, a));
    const coal = gfx.lit(mix(hex(rose.ink), hex(rose.bark), if (axis.x > 0) 0.16 else 0.74), 0.9);
    const edge = gfx.selfLit(rose.leaves[0][0], 0.91);
    b.cone(a, end, radius, radius * 0.9, 9, coal, coal);
    const face = m.mad(end, axis, 0.008);
    shaft(b, end, face, radius * 0.75, edge);
    shaft(b, face, m.mad(face, axis, 0.006), radius * 0.58, gfx.selfLit(rose.bark, 1));
    const front = m.scale(m.norm(m.cross(axis, m.up3)), std.math.sign(axis.x));
    const up = m.norm(m.cross(front, axis));
    for (0..7) |i| {
        const t = f(i) * 0.137 + 0.026;
        const angle = 0.94 * @sin(f(i) * 4.3);
        var prev: m.Vec3 = undefined;
        for (0..5) |j| {
            const u = t + 0.027 * f(j);
            const a0 = angle + 0.17 * @sin(f(i) + f(j) * 2.1);
            const dir = m.add(m.scale(front, @cos(a0)), m.scale(up, @sin(a0)));
            const p = m.mad(m.mix(a, end, u), dir, radius * (1 - 0.1 * u));
            if (j > 0) shaft(b, prev, p, if (j == 2) 0.009 else 0.005, edge);
            prev = p;
        }
    }
}

fn grate(b: *Builder, rng: *m.Rng) void {
    const coals = [_]rl.Color{ gfx.selfLit(rose.ink, 0.95), gfx.selfLit(rose.leaves[0][0], 1), gfx.selfLit(rose.lamp, 1) };
    b.box(v3(hearth_x, 0.27, -3.29), v3(1, 0.04, 0.424), 0, coals[0]);
    for (0..54) |i| {
        const at = v3(hearth_x + rng.signed() * 0.98, rng.range(0.27, 0.34), rng.range(-3.52, -2.92));
        const c = coals[i % 3];
        b.blob(at, v3(rng.range(0.06, 0.16), 0.058, 0.073), 3, 0.22, @intCast(i), c, c);
    }
    log(b, v3(hearth_x - 0.95, 0.36, -3.11), v3(hearth_x + 0.75, 0.63, -3.01), 0.113);
    log(b, v3(hearth_x + 0.84, 0.39, -3.24), v3(hearth_x - 0.78, 0.58, -3.04), 0.104);
    for ([_]f32{ -1, 1 }) |s| {
        const x = hearth_x + s * 0.85;
        shaft(b, v3(x, 0.23, -2.812), v3(x, 0.74, -2.812), 0.044, dark);
        b.cone(v3(x, 0.23, -2.812), v3(x, 0.36, -2.812), 0.098, 0.046, 7, dark, dark);
        b.blob(v3(x, 0.755, -2.812), v3(0.075, 0.085, 0.075), 4, 0, 1, brass, brass);
    }
    b.box(v3(hearth_x, 0.35, -2.804), v3(0.91, 0.025, 0.033), 0, dark);
    for (0..7) |i| {
        const x = hearth_x + 0.23 * (f(i) - 3);
        b.box(v3(x, 0.305, -2.803), v3(0.021, 0.073, 0.027), 0, iron);
    }
    b.role = .flame;
    for ([_][4]f32{
        .{ -0.78, 0.49, 0.18, 0.14 }, .{ -0.51, 0.81, 0.265, -0.09 }, .{ -0.3, 0.63, 0.23, 0.23 },  .{ -0.06, 1.12, 0.31, -0.08 },
        .{ 0.23, 0.67, 0.25, -0.19 }, .{ 0.47, 0.92, 0.245, 0.12 },   .{ 0.76, 0.56, 0.19, -0.17 },
    }) |p| {
        flame(b, v3(hearth_x + p[0], 0.375, -3.49), p[1], p[2], p[3], gfx.selfLit(0xe65c29, 1));
        flame(b, v3(hearth_x + p[0] + 0.04, 0.38, -3.32), p[1] * 0.79, p[2] * 0.85, -p[3] * 0.45, gfx.selfLit(rose.lamp, 1));
        flame(b, v3(hearth_x + p[0] - 0.04, 0.36, -3.19), p[1] * 0.64, p[2] * 0.68, p[3] * 0.39, gfx.selfLit(rose.orb, 1));
    }
    flame(b, v3(hearth_x + 0.31, 0.291, -2.975), 0.414, 0.114, -0.132, gfx.selfLit(rose.lamp, 1));
    flame(b, v3(hearth_x + 0.28, 0.293, -2.944), 0.238, 0.066, -0.053, gfx.selfLit(rose.orb, 1));
    flame(b, v3(hearth_x - 0.54, 0.29, -2.974), 0.264, 0.067, 0.083, gfx.selfLit(rose.lamp, 1));
    b.role = .plain;
}

fn flame(b: *Builder, at: m.Vec3, h: f32, w: f32, lean: f32, c: rl.Color) void {
    const widths = [_]f32{ 0.6, 0.85, 0.97, 1, 0.99, 0.93, 0.83, 0.706, 0.59, 0.51, 0.43, 0.36, 0.28, 0.22, 0.15, 0.085, 0 };
    var prev: [8]m.Vec3 = undefined;
    for (widths, 0..) |width, j| {
        const t = f(j) / f(widths.len - 1);
        const center = m.add(at, v3(lean * (t - 0.47 * @sin(t * 5)), h * t, 0.024 * @sin(t * 4)));
        var ring: [8]m.Vec3 = undefined;
        for (&ring, 0..) |*p, i| {
            const angle = f(i) * std.math.tau / 8;
            p.* = m.add(center, v3(w * width * @cos(angle), 0, 0.116 * width * @sin(angle)));
        }
        if (j > 0) for (0..8) |i| {
            const k = (i + 1) % 8;
            for ([_]usize{ 0, 1, 2, 0, 2, 3 }) |idx| {
                const q = [_]m.Vec3{ prev[i], ring[i], ring[k], prev[k] };
                b.vert(q[idx], m.up3, c, q[idx].y - at.y);
            }
        };
        prev = ring;
    }
}

pub fn sparks(r: *gfx.Renderer, time: f32) void {
    for (0..13) |i| {
        const phase = f(i) * 2.4;
        const age = @mod(time * (0.64 + 0.15 * @sin(phase)) + phase, 1);
        const x = 0.79 * @cos(phase) * (1 - 0.3 * age) + 0.06 * @sin(age * 9 + phase);
        const at = v3(hearth_x + x, 0.52 + age * (1.03 - 0.34 * x * x), -3.18 - 0.24 * age);
        const w = (0.011 + 0.005 * @cos(phase)) * @sin(age * std.math.pi);
        if (w > 0.003) r.part(.block, at, v3(w, 0, 0), v3(w * @cos(phase + age * 14), w * 1.9, 0), v3(0, 0, w), gfx.selfLit(if (age > 0.67) rose.leaves[0][0] else rose.orb, 1));
    }
}

fn copse(b: *Builder, at: m.Vec3, w: f32, h: f32) void {
    var rng = m.Rng.init(4951);
    const bottom = at.y - h;
    const dusk = mix(hex(rose.sky_high), hex(rose.deep), 0.46);
    for (0..2) |layer| {
        const z = at.z + 0.045 + f(layer) * 0.012;
        const c = gfx.lit(mix(dusk, hex(rose.deep), 0.22 + 0.58 * f(layer)), 1);
        for (0..32) |i| {
            const t = (f(i) + rng.signed() * 0.34) / 16 - 0.96;
            if (layer == 1 and (t < -0.63 or (t > -0.36 and t < 0.08) or i % 4 == 0)) continue;
            const x = at.x + t * w;
            const height = h * (rng.range(0.41, 0.63) + 0.32 * t * t + 0.22 * f(layer));
            const span = height * rng.range(0.081, 0.142);
            const lean = span * rng.signed() * 0.73;
            for (0..8) |tier| {
                const u = f(tier) * 0.103;
                const y = bottom + height * (u + 0.09);
                const mid = x + lean * u;
                const r = span * (1.27 - 1.26 * u);
                const peak = v3(mid + 0.21 * lean, y + height * 0.205, z);
                for ([_]f32{ -1, 1 }) |s| {
                    const foot = v3(mid, y - 0.03 * height, z);
                    const tip = v3(mid + r * s * rng.range(0.71, 1.21), y - rng.range(0.0, 0.085) * height, z);
                    b.tri(.{ foot, tip, peak }, c);
                }
            }
        }
    }
    const front = at.z + 0.065;
    b.quad(.{ v3(at.x - w, bottom, front), v3(at.x + w, bottom, front), v3(at.x + w, bottom + h * 0.36, front), v3(at.x - w, bottom + h * 0.23, front) }, gfx.selfLit(rose.deep, 1));
    for (0..12) |i| {
        const t = f(i) / 6 - 0.91;
        const z = front + 0.003 + f(i) * 0.004;
        const root = v3(at.x + t * w, bottom, z);
        const top = m.add(root, v3(rng.signed() * 0.11, h * (0.24 + 0.28 * t * t + rng.range(0, 0.24)), 0));
        const bark = gfx.selfLit(rose.bark, 1);
        b.tri(.{ m.add(root, v3(-0.023, 0, 0)), m.add(root, v3(0.024, 0, 0)), top }, bark);
        const base = mix(hex(rose.sky_high), rust, rng.range(0.16, 0.90));
        for ([_]f32{ -1, 1, 0 }) |side| {
            const p = m.add(top, v3(side * rng.range(0.093, 0.176), -@abs(side) * rng.range(0.065, 0.17), 0.001 - side * 0.0008));
            const joint = m.mix(root, top, 0.47);
            b.tri(.{ joint, m.add(joint, v3(side * 0.013, 0, 0)), p }, bark);
            const r = rng.range(0.093, 0.178);
            const low = gfx.lit(mix(base, hex(rose.bark), 0.35), 1);
            const high = gfx.lit(mix(base, hex(rose.sky_low), rng.range(0.15, 0.44)), 1);
            var last = m.add(p, v3(-r, 0, 0));
            for (1..13) |j| {
                const a = f(j) * std.math.tau / 12;
                const tip = m.add(p, v3(-r * @cos(a), r * (0.45 * @sin(a) + 0.19 * @cos(a) + rng.signed() * 0.105), 0));
                b.tri(.{ p, last, tip }, if (j >= 3 and j <= 6) high else low);
                last = tip;
            }
        }
    }
}

fn landscape(b: *Builder, at: m.Vec3, w: f32, h: f32, scene: enum { window, marsh, hill }) void {
    const sky = if (scene == .marsh) rose.stone else rose.sky_low;
    const far = if (scene == .marsh) rose.water else rose.sky_high;
    const near = if (scene == .hill) rose.bark else rose.deep;
    const shade: f32 = if (scene == .window) 1 else 0.54;
    const x = at.x;
    const y = at.y;
    const z = at.z;
    b.box(at, v3(w, h, 0.002), 0, gfx.selfLit(sky, shade));
    if (scene == .window) {
        for ([_]f32{ 0.36, 0.26, 0.185 }, [_]f32{ 0.19, 0.39, 1 }, 0..) |r, k, i| {
            const sun = v3(x + w * 0.255, y + 0.127 * h, z + 0.004 + 0.002 * f(i));
            const c = gfx.lit(mix(hex(sky), hex(rose.orb), k), 1);
            b.cone(sun, m.add(sun, v3(0, 0, 0.001)), h * r, h * r, 40, c, c);
        }
    } else {
        const sun = v3(x + w * @as(f32, if (scene == .hill) -0.39 else 0.25), y + 0.45 * h, z + 0.005);
        shaft(b, sun, m.add(sun, v3(0, 0, 0.005)), @min(w, h) * 0.29, gfx.selfLit(rose.orb, shade));
    }
    for ([_][3]f32{ .{ -0.46, 0.48, 0.46 }, .{ -0.61, 0.34, 0.21 }, .{ 0.66, 0.16, 0.34 }, .{ 0.51, 0.58, 0.25 } }) |band| {
        const p = v3(x + w * band[0], y + h * band[1], z + 0.012);
        b.quad(.{ m.add(p, v3(-w * band[2], 0, 0)), m.add(p, v3(w * band[2], 0, 0)), m.add(p, v3(w * band[2] * 0.69, h * 0.037, 0)), m.add(p, v3(-w * band[2] * 0.16, h * 0.055, 0)) }, gfx.selfLit(rose.orb, shade));
    }
    for (0..3) |layer| {
        const depth = z + 0.018 + 0.009 * f(layer);
        const dye = gfx.lit(mix(hex(sky), hex(far), 0.42 + 0.28 * f(layer)), shade);
        var last: m.Vec3 = undefined;
        for (0..25) |j| {
            const t = f(j) / 12 - 1;
            const rise = 0.16 * @sin(4 * t + 2 * f(layer)) + 0.055 * m.noise(t * 8, f(layer), 29);
            const p = v3(x + t * w, y + h * (rise - 0.225 * f(layer)), depth);
            if (j > 0) b.quad(.{ v3(last.x, y - h, depth), v3(p.x, y - h, depth), p, last }, dye);
            last = p;
        }
    }
    if (scene == .window) return copse(b, at, w, h);
    const ink = gfx.selfLit(near, shade);
    var rng = m.Rng.init(if (scene == .marsh) 423 else 205);
    const n = 7;
    for (0..n) |i| {
        const t = 2 * f(i) / f(n - 1) - 1;
        const tx = x + t * w * 0.9;
        const height = h * (rng.range(0.44, 0.81) + 0.63 * t * t);
        const span = @min(w * 0.094, height * 0.15);
        const depth = z + 0.045 + 0.0005 * f(i);
        const lean = 0.42 * span * @sin(7 * t);
        for (0..7) |j| {
            const ty = y - h + height * (0.15 + 0.102 * f(j));
            const r = span * (1.17 - 0.123 * f(j));
            const mid = tx + lean * f(j) / 7;
            b.tri(.{ v3(mid - r, ty, depth), v3(mid + r, ty + 0.027 * h, depth), v3(mid + lean * 0.26, ty + height * 0.262, depth) }, ink);
        }
    }
    const front = z + 0.064;
    b.quad(.{ v3(x - w, y - h, front), v3(x + w, y - h, front), v3(x + w, y - h * 0.55, front), v3(x - w, y - h * 0.68, front) }, ink);
    const pin = v3(x + 0.12 * w, y + 0.19 * h, front + 0.006);
    shaft(b, pin, m.add(pin, v3(0, -h, 0)), 0.009, gfx.selfLit(rose.paper, 0.55));
    b.tri(.{ pin, m.add(pin, v3(-0.45 * w, -0.10 * h, 0)), m.add(pin, v3(0, -0.22 * h, 0)) }, gfx.selfLit(rose.paper, 0.8));
}

fn pleat(s: f32, t: f32, u: f32) m.Vec3 {
    const tied = @abs(t - 0.27);
    const width = 0.172 + 0.71 * tied;
    return v3(4.2 + s * (2.05 - 0.49 * tied + width * u), 1.29 + 3.36 * t + 0.06 * u, -3.79 + 0.064 * @cos(u * 13) + 0.054 * (1 - u * u));
}

fn window(b: *Builder) void {
    landscape(b, v3(4.2, 3, -4.41), 2.04, 1.43, .window);
    b.role = .timber;
    for (0..5) |i| {
        const x = 2.2 + f(i);
        b.box(v3(x, 3, -4.25), v3(if (i % 2 == 0) 0.067 else 0.034, 1.45, 0.087), 0, timber);
        b.box(v3(x + 0.025, 3, -4.16), v3(0.012, 1.45, 0.009), 0, plank);
    }
    b.box(v3(4.2, 3.28, -4.24), v3(2.05, 0.04, 0.091), 0, timber);
    for ([_]f32{ 1.54, 4.48 }) |y| {
        b.box(v3(4.2, y, -4.125), v3(2.29, 0.094, 0.253), 0, oak);
        b.box(v3(4.2, y + 0.082, -4.07), v3(2.33, 0.029, 0.32), 0, plank);
    }
    shaft(b, v3(1.77, 4.64, -3.77), v3(6.64, 4.64, -3.77), 0.046, brass);
    for ([_]f32{ -1, 1 }) |s| {
        b.role = .wool;
        for (0..24) |i| {
            const a = f(i) / 12 - 1;
            const d = f(i + 1) / 12 - 1;
            const folds = [_]f32{ 0, 0.03, 0.25, 0.29, 0.61, 0.96, 1 };
            for (folds[0 .. folds.len - 1], folds[1..], 0..) |t, end, j| {
                const color = if (j == 0 or j == 2 or j == 5) gold else if (@cos(a * 13) < -0.15) mix(rust, dark, 0.42) else rust;
                b.quad(.{ pleat(s, t, a), pleat(s, t, d), pleat(s, end, d), pleat(s, end, a) }, color);
            }
        }
        const knot = v3(4.2 + 1.91 * s, 2.19, -3.59);
        b.role = .plain;
        shaft(b, knot, m.add(knot, v3(-0.089 * s, -0.28, 0)), 0.018, brass);
        b.cone(m.add(knot, v3(-0.089 * s, -0.28, 0)), m.add(knot, v3(-0.12 * s, -0.51, 0)), 0.039, 0.083, 8, brass, gold);
        b.blob(knot, v3(0.071, 0.079, 0.066), 4, 0, 1, gold, gold);
        b.blob(v3(4.2 + 2.43 * s, 4.64, -3.77), v3(0.1, 0.085, 0.085), 4, 0, 1, brass, brass);
    }
    fern(b, v3(5.52, 1.653, -3.97), 0.65);
}

fn fern(b: *Builder, at: m.Vec3, size: f32) void {
    const rim = m.mad(at, m.up3, 0.48 * size);
    b.cone(at, rim, 0.215 * size, 0.31 * size, 10, teal, teal);
    shaft(b, rim, m.mad(rim, m.up3, 0.074 * size), 0.34 * size, brass);
    var rng = m.Rng.init(84);
    for (0..11) |i| {
        const angle = f(i) * 2.4;
        const reach = rng.range(0.32, 0.92) * size;
        const tip = m.add(rim, v3(@cos(angle) * reach, size - reach * 0.83, @sin(angle) * reach * 0.38));
        const axis = m.scale(m.sub(tip, rim), 0.5);
        const side = m.scale(m.norm(m.cross(axis, v3(0, 0, 1))), size * 0.136);
        b.oakLeaf(m.mix(rim, tip, 0.5), side, axis, v3(0, 0.12 * size, 0.08 * size), mix(hex(rose.rough), hex(rose.green), rng.unit()));
    }
}

fn sideboard(b: *Builder) void {
    for ([_]f32{ -0.55, 0.55 }) |x| {
        const y = 2.94 + 0.15 * x;
        const hook = v3(x + 0.079, y + 0.94, -4.32);
        for ([_]f32{ -1, 1 }) |s| shaft(b, hook, v3(x + s * 0.38, y + 0.59, -4.27), 0.013, brass);
        b.box(v3(x, y, -4.29), v3(0.496, 0.686, 0.075), 0, dark);
        b.box(v3(x, y, -4.21), v3(0.46, 0.65, 0.028), 0, brass);
        b.box(v3(x, y, -4.17), v3(0.422, 0.61, 0.021), 0, plaster);
        landscape(b, v3(x, y + 0.05, -4.14), 0.35, 0.45, if (x < 0) .marsh else .hill);
        b.box(v3(x, y - 0.498, -4.14), v3(0.16, 0.028, 0.012), 0, timber);
    }
    b.role = .timber;
    b.box(v3(0, 0.53, -3.6), v3(1.38, 0.35, 0.438), 0, timber);
    for ([_]f32{ -1, 1 }) |s| {
        b.box(v3(1.24 * s, 0.16, -3.29), v3(0.086, 0.16, 0.088), 0, oak);
        b.box(v3(1.24 * s, 0.07, -3.29), v3(0.096, 0.024, 0.096), 0, brass);
        for (0..2) |j| {
            const y = 0.364 + f(j) * 0.324;
            b.box(v3(s * 0.67, y, -3.148), v3(0.635, 0.14, 0.04), 0, oak);
            b.box(v3(s * 0.67, y, -3.102), v3(0.57, 0.102, 0.021), 0, plank);
            b.box(v3(s * 0.67, y, -3.078), v3(0.113, 0.065, 0.012), 0, brass);
            shaft(b, v3(s * 0.67, y, -3.072), v3(s * 0.67, y, -3.008), 0.046, dark);
        }
    }
    b.box(v3(0, 0.89, -3.58), v3(1.42, 0.038, 0.5), 0, dark);
    b.box(v3(0, 0.96, -3.58), v3(1.49, 0.056, 0.56), 0, plank);
    b.role = .plain;
    for (0..3) |i| {
        const y = 1.086 + f(i) * 0.14;
        const a = -0.14 + 0.176 * f(i);
        b.box(v3(-1, y, -3.56), v3(0.35, 0.069, 0.274), a, if (i == 1) rust else teal);
        b.box(v3(-1, y, -3.56), v3(0.321, 0.042, 0.279), a, plaster);
    }
    for (0..5) |i| {
        const x = f(i) * 0.219 - 0.343;
        const y = 1.029 + f(i) * 0.016;
        const angle = 0.36 * @sin(x * 11);
        b.box(v3(x, y, -3.54), v3(0.219, 0.007, 0.174), angle, hex(rose.paper));
        b.box(v3(x, y + 0.008, -3.54), v3(0.19, 0.004, 0.13), angle, if (i % 2 == 0) iron else timber);
    }
    tea(b, v3(1.05, 1.016, -3.48));
}

fn tea(b: *Builder, at: m.Vec3) void {
    const cup = m.add(at, v3(-0.28, 0.013, 0.19));
    shaft(b, cup, m.mad(cup, m.up3, 0.028), 0.155, plaster);
    b.cone(cup, m.mad(cup, m.up3, 0.18), 0.065, 0.115, 10, plaster, plaster);
    shaft(b, m.mad(cup, m.up3, 0.18), m.mad(cup, m.up3, 0.185), 0.089, timber);
    const pot = m.add(at, v3(0, 0.22, -0.12));
    b.blob(pot, v3(0.217, 0.235, 0.217), 6, 0, 0, teal, teal);
    b.cone(m.add(pot, v3(-0.144, -0.05, 0)), m.add(pot, v3(-0.36, 0.135, 0)), 0.092, 0.045, 9, teal, teal);
    b.cone(m.mad(pot, m.up3, 0.167), m.mad(pot, m.up3, 0.235), 0.174, 0.071, 10, brass, plaster);
    shaft(b, m.mad(pot, m.up3, 0.235), m.mad(pot, m.up3, 0.287), 0.041, brass);
    var prev = m.add(pot, v3(0.15, 0.141, 0));
    for (1..10) |i| {
        const angle = std.math.pi * f(i) / 9;
        const p = m.add(pot, v3(0.15 + 0.168 * @sin(angle), 0.141 * @cos(angle), 0));
        shaft(b, prev, p, 0.023, brass);
        prev = p;
    }
}

fn banner(b: *Builder, s: f32, z: f32, dye: rl.Color) void {
    const x = 7.968 * s;
    shaft(b, v3(x, 3.77, z - 0.56), v3(x, 3.77, z + 0.56), 0.031, brass);
    for ([_]rl.Color{ brass, dye }, 0..) |c, i| {
        const u = x - s * 0.01 * f(i);
        const w = 0.452 - 0.037 * f(i);
        const hem = 2.04 + 0.06 * f(i);
        b.quad(.{ v3(u, hem, z - w), v3(u, hem, z + w), v3(u, 3.75, z + w), v3(u, 3.75, z - w) }, c);
        b.tri(.{ v3(u, hem, z - w), v3(u, hem, z + w), v3(u, hem - 0.305, z - 0.02) }, c);
    }
    for ([_]f32{ -1, 1 }) |d| {
        const u = x - 0.04 * s;
        shaft(b, v3(u, 2.36, z + d * 0.26), v3(u, 3.17, z - d * 0.26), 0.018, plaster);
        shaft(b, v3(u, 2.36, z + d * 0.26), v3(u, 2.58, z + d * 0.124), 0.028, brass);
        b.blob(v3(u, 3.18, z - d * 0.16), v3(0.022, 0.06, 0.115), 4, 0, 1, brass, brass);
    }
    shaft(b, v3(x - s * 0.032, 3.42, z), v3(x - s * 0.05, 3.42, z), 0.086, plaster);
}

fn woodpile(b: *Builder) void {
    const x = -2.22;
    b.box(v3(x, 0.094, -3.49), v3(0.51, 0.089, 0.46), 0, timber);
    for ([_]f32{ -1, 1 }) |s| {
        b.box(v3(x + 0.49 * s, 0.37, -3.49), v3(0.033, 0.36, 0.46), 0, iron);
        b.box(v3(x + 0.49 * s, 0.746, -3.49), v3(0.052, 0.031, 0.473), 0, brass);
    }
    var rng = m.Rng.init(766);
    for (0..3) |j| for (0..(3 - j)) |i| {
        const end = v3(x + 0.294 * (f(i) - 1 + f(j) * 0.5), 0.317 + 0.248 * f(j), rng.range(-3.16, -2.97));
        const back = m.add(end, v3(rng.signed() * 0.074, 0.021, -0.87));
        const radius = rng.range(0.137, 0.155);
        shaft(b, back, end, radius, mix(oak, dark, rng.unit()));
        shaft(b, end, m.add(end, v3(0, 0, 0.01)), radius * 0.8, mix(plaster, plank, rng.unit()));
        shaft(b, m.add(end, v3(0, 0, 0.011)), m.add(end, v3(0, 0, 0.017)), radius * 0.39, plank);
    };
}

test "lounge furniture stays outside the walking area" {
    var g = try @import("ground.zig").Ground.init(std.testing.allocator, &@import("courses.zig").lounge);
    defer g.deinit();
    var b = Builder{};
    defer b.deinit();
    var lights = gfx.Lamps{};
    build(&b, &lights);
    for (0..b.count()) |i| {
        const p = b.pos.items[3 * i ..][0..3];
        if (p[1] > 0.05 and p[1] < 2.1) try std.testing.expect(g.obstructed(p[0], p[2], 0.001));
    }
}
