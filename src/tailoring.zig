const std = @import("std");
const rl = @import("raylib");
const gfx = @import("gfx.zig");
const m = @import("mathx.zig");
const v3 = m.v3;
const hex = gfx.hex;

pub const brass = hex(0xd9a65d);
pub const binding = hex(0x4e293f);
pub const plum = hex(0x794058);
pub const mustard = hex(0xd99039);
pub const sole = hex(0x382635);
pub const leather = hex(0x784437);

// From hem to collar. Dimensions are in figure space. The last value is
// the dye above the ring. This keeps the woven borders in a single skin.
const Ring = struct { f32, f32, f32, f32, rl.Color };
const pocket_foot = -0.09;
const pocket_top = 0.098;
const coat = [_]Ring{
    .{ -0.320, 0.400, 0.375, 0.009, sole },
    .{ -0.303, 0.400, 0.375, 0.009, binding },
    .{ -0.274, 0.392, 0.367, 0.007, hex(0x8e4753) },
    .{ -0.252, 0.383, 0.359, 0.006, hex(0xc47b47) },
    .{ -0.238, 0.378, 0.354, 0.006, plum },
    .{ -0.186, 0.356, 0.332, 0.005, plum },
    .{ pocket_foot, 0.311, 0.287, 0.005, plum },
    .{ 0.010, 0.254, 0.224, 0.003, plum },
    .{ pocket_top, 0.210, 0.176, 0, plum },
    .{ 0.132, 0.207, 0.170, 0, sole },
    .{ 0.145, 0.207, 0.170, 0, hex(0x5c3536) },
    .{ 0.190, 0.205, 0.168, 0, plum },
    .{ 0.290, 0.218, 0.178, 0, plum },
    .{ 0.368, 0.240, 0.181, 0, plum },
    .{ 0.401, 0.248, 0.174, 0, hex(0x8b402f) },
    .{ 0.414, 0.256, 0.218, -0.008, hex(0xa04a2e) },
    .{ 0.433, 0.271, 0.234, -0.008, hex(0xbd6030) },
    .{ 0.465, 0.258, 0.225, -0.008, hex(0x803a32) },
    .{ 0.472, 0.240, 0.214, -0.008, hex(0x903f2e) },
    .{ 0.479, 0.276, 0.244, -0.008, hex(0xc27233) },
    .{ 0.496, 0.280, 0.245, -0.008, mustard },
    .{ 0.533, 0.264, 0.232, -0.006, mustard },
    .{ 0.554, 0.230, 0.210, -0.006, hex(0xe1a147) },
    .{ 0.563, 0.167, 0.181, -0.006, hex(0x9a4930) },
    .{ 0.586, 0.114, 0.122, 0, hex(0x9a4930) },
};
pub const face_depth = 0.257;
pub const night = 0x2a1b33;
const shade = gfx.selfLit(night, 0.90);
const hood = [_]Ring{
    .{ -face_depth, 0.164, 0.124, -0.032, shade },
    .{ -0.241, 0.189, 0.153, -0.032, hex(0x42203b) },
    .{ -0.292, 0.195, 0.165, -0.032, hex(0x69344c) },
    .{ -0.305, 0.200, 0.174, -0.032, hex(0xc88248) },
    .{ -0.306, 0.208, 0.184, -0.031, hex(0x903d50) },
    .{ -0.279, 0.236, 0.214, -0.029, binding },
    .{ -0.262, 0.226, 0.211, -0.028, plum },
    .{ -0.218, 0.252, 0.245, -0.016, plum },
    .{ -0.121, 0.282, 0.274, 0.003, plum },
    .{ -0.043, 0.293, 0.297, 0.018, plum },
    .{ 0.029, 0.291, 0.304, 0.033, plum },
    .{ 0.105, 0.273, 0.279, 0.066, plum },
    .{ 0.194, 0.224, 0.218, 0.117, plum },
    .{ 0.258, 0.166, 0.142, 0.181, plum },
    .{ 0.330, 0.117, 0.105, 0.201, plum },
    .{ 0.409, 0.081, 0.077, 0.184, plum },
    .{ 0.478, 0.049, 0.059, 0.150, plum },
    .{ 0.530, 0.026, 0.041, 0.108, plum },
    .{ 0.575, 0.007, 0.010, 0.052, plum },
};
pub const sole_height = -boot[0][0];
pub const toe_reach = boot[0][2] - boot[0][3];
pub const heel_reach = boot[0][2] + boot[0][3];
const boot = [_]Ring{
    .{ -0.090, 0.101, 0.163, -0.070, sole },
    .{ -0.063, 0.105, 0.167, -0.070, hex(0xb4764d) },
    .{ -0.053, 0.104, 0.166, -0.070, leather },
    .{ -0.020, 0.100, 0.164, -0.070, leather },
    .{ 0.010, 0.095, 0.146, -0.055, leather },
    .{ 0.020, 0.093, 0.128, -0.041, leather },
    .{ 0.024, 0.092, 0.119, -0.035, leather },
    .{ 0.036, 0.090, 0.103, -0.017, leather },
    .{ 0.080, 0.079, 0.080, 0.002, leather },
    .{ 0.109, 0.081, 0.080, 0.003, sole },
    .{ 0.117, 0.093, 0.092, 0.003, hex(0x98553b) },
    .{ 0.162, 0.097, 0.096, 0.003, sole },
};
pub const mantle_origin = 1.07;
const mantle = [_]Ring{
    .{ 0.929, 0.330, 0.378, 0.025, hex(0x4c2842) },
    .{ 0.958, 0.328, 0.370, 0.025, hex(0xc28854) },
    .{ 0.970, 0.326, 0.368, 0.025, hex(0x86374c) },
    .{ 1.050, 0.318, 0.337, 0.025, hex(0x9c3f51) },
    .{ 1.160, 0.302, 0.294, 0.019, hex(0x9c3f51) },
    .{ 1.235, 0.255, 0.246, 0.013, hex(0x59253f) },
    .{ 1.249, 0.242, 0.232, 0.011, hex(0xbf7950) },
    .{ 1.258, 0.234, 0.224, 0.010, hex(0x722e46) },
    .{ 1.315, 0.167, 0.161, 0.000, hex(0x56263f) },
    .{ 1.351, 0.142, 0.138, -0.010, hex(0xb8784c) },
    .{ 1.361, 0.142, 0.138, -0.010, hex(0x56263f) },
    .{ 1.378, 0.144, 0.140, -0.010, hex(0x56263f) },
};

fn cut(unit: gfx.Unit, ring: Ring, angle: f32) m.Vec3 {
    const y = ring[0];
    const cape = unit == .mantle;
    const bias = if (cape) m.smoothstep(1.21, 0.93, y) else 0;
    const sweep = if (unit == .coat) -0.42 * m.smoothstep(0.14, -0.34, y) else 0.34 * bias;
    const a = angle + sweep * m.smoothstep(0, -0.98, @sin(angle));
    const x = @cos(a);
    const z = @sin(a);
    if (unit == .boot) {
        const lift = 0.011 * x * m.smoothstep(0.070, 0.110, y);
        const toe = m.smoothstep(-0.25, -0.95, z) * m.smoothstep(0.075, 0.010, y);
        const arch = 0.014 * m.smoothstep(0.64, 0, @abs(z - 0.32)) * m.smoothstep(-0.02, -0.09, y);
        return v3(x * ring[1] * (1 - 0.090 * z + 0.18 * toe), y + lift + arch, z * ring[2] + ring[3]);
    }
    if (unit == .sleeve or unit == .upper_sleeve) {
        const forearm = unit == .sleeve;
        const loose = if (forearm) m.smoothstep(-0.12, 0.27, y) * m.smoothstep(0.88, 0.62, y) else m.smoothstep(0.24, 0.92, y);
        const tuck = loose * (0.035 * @cos(5 * a + 2 * y) - 0.047 * @sin(3 * a - y * 5));
        const bias_cut = loose * (0.058 * x + 0.036 * z + 0.022 * @sin(2 * a + 4 * y));
        return v3(x * ring[1] * (1 + tuck), y + bias_cut, ring[3] + z * ring[2] * (1 + tuck));
    }
    if (unit == .gaiter) return v3(x * ring[1], y + 0.035 * x * m.smoothstep(0.2, 0.6, y), z * ring[2] + ring[3]);
    if (unit == .glove) return v3(x * ring[1] * (1 + 0.35 * z * z), y, z * ring[2] * (1 + 0.35 * x * x) + ring[3]);
    if (unit == .coat and y > 0.39) {
        const wrap = m.smoothstep(0.39, 0.472, y);
        const fold = 0.031 * x + 0.022 * z + 0.012 * @sin(3 * a + y * 13);
        const knot = m.smoothstep(0.63, 0, @abs(x + 0.31)) * @max(0, -z);
        const pull = m.smoothstep(0.53, 0.471, y) * 0.028 * @sin(2 * a + 0.24);
        const gathers = wrap * (0.008 * @sin(a * 4 + y * 9) - 0.012 * knot);
        return v3(x * (ring[1] + gathers), y + wrap * (fold + pull + knot * (0.47 - y) * 0.38), ring[3] + z * (ring[2] + gathers));
    }
    if (unit == .hood) {
        const brow = m.smoothstep(0.08, -0.25, y);
        const peak = @max(z, 0) * (1 - @abs(x));
        const pleat = 0.055 * @sin(5 * a + 4 * y) * m.smoothstep(-0.26, 0.06, y);
        const drape = m.smoothstep(-0.28, -0.04, y) * m.smoothstep(0.34, 0.14, y);
        const fold = drape * m.smoothstep(0.23, 0, @abs(z + 0.43 - 0.6 * y));
        const turn = m.smoothstep(0.15, 0.59, y);
        const seam = m.smoothstep(0.21, 0, @abs(x)) * m.smoothstep(-0.28, -0.12, y) * @max(0, z);
        const width = ring[1] * (1 + pleat - 0.121 * fold - z * (0.14 + 0.18 * brow));
        const arch = z + brow * (0.32 * peak - 0.11 * x - 0.13 * x * x);
        const lip = m.smoothstep(-face_depth, -0.298, y) * (0.077 * peak - 0.034 * x * x);
        return v3(x * width + 0.072 * turn, y - lip, ring[3] + ring[2] * (arch + pleat + 0.052 * seam));
    }
    if (unit == .hare or unit == .badger) {
        const cheek = m.smoothstep(-0.14, 0.25, y);
        const taper = m.smoothstep(0.17, 0.38, y) + m.smoothstep(0.05, -0.18, y);
        const arc = a + x * (if (unit == .hare) m.lerp(-0.87, 0.15, cheek) else (0.10 - 0.85 * z) * taper);
        const fur = m.smoothstep(0.10, -0.70, z) * m.smoothstep(0.33, 0.08, y);
        const tuft = 0.16 * fur * m.smoothstep(0.06, -0.04, y) * m.smoothstep(-0.21, -0.04, y);
        return v3(@cos(arc) * ring[1] * (1 + tuft), y - 0.040 * tuft, ring[3] + @sin(arc) * ring[2]);
    }
    if (unit == .long_ear) {
        const bowl = m.smoothstep(-0.38, -1, z) * m.smoothstep(0, 0.24, y);
        const curl = m.smoothstep(0.35, 0.70, y);
        return v3(x * ring[1] + 0.038 * curl, y, ring[3] + ring[2] * (z + 0.74 * bowl + 0.68 * x * curl));
    }
    if (unit == .flat_cap) {
        const roll = m.smoothstep(0, 0.06, y);
        const pleat = roll * (0.032 * @cos(4 * a + y * 3) + 0.017 * @cos(6 * a - y * 5));
        return v3(x * ring[1] * (1 + pleat), y + ring[2] * (0.143 * z - 0.045 * x * x + pleat), ring[3] + z * ring[2] * (1 + pleat));
    }
    if (unit == .greatcoat or unit == .pea_coat) {
        const loose = m.smoothstep(0.41, 0, y);
        const fold = loose * @sin(6 * a + y * 4);
        const drape = m.smoothstep(0.76, 0.92, y) * (0.051 * x + 0.024 * z + 0.015 * @sin(3 * a + y * 12));
        return v3(x * ring[1] * (1 + 0.031 * fold), y + drape + loose * (0.022 * x - 0.058 * z) + 0.013 * fold, ring[3] + z * ring[2]);
    }
    if (unit != .coat and !cape) return v3(x * ring[1], y, z * ring[2] + ring[3]);
    const free = if (cape) m.smoothstep(1.31, 0.90, y) else m.smoothstep(0.14, -0.34, y);
    const fold = if (cape)
        @cos(6 * a + x + 2 * y) + 0.34 * @sin(3 * a)
    else
        @cos(8 * a + x + 2 * y) + 0.36 * @cos(5 * a);
    const seam = if (unit == .coat) m.smoothstep(0.35, 0, @abs(angle - 1.5 * std.math.pi)) else 0;
    const knees = if (cape) 0 else m.smoothstep(-0.32, -0.19, y) * m.smoothstep(0.12, -0.15, y) * m.smoothstep(0, -0.72, z);
    const fullness = 1 + free * (0.052 * fold + 0.058 * seam) + 0.065 * knees + 0.13 * bias * m.smoothstep(0.05, 0.75, z);
    // Lift the front edges and leave a longer, fluted back.
    const split = m.smoothstep(-0.86, -1.0, z);
    const yoke = if (cape) m.smoothstep(1.05, 1.235, y) * m.smoothstep(1.315, 1.258, y) else 0;
    const rise = free * (-0.055 * z + 0.012 * fold + split * (0.066 - 0.014 * x)) - 0.039 * bias * x - yoke * (0.06 * z * z + 0.019 * z - 0.012 * x);
    const overlap = if (cape) 0 else free * (0.018 + 0.032 * seam - 0.019 * x);
    return v3(x * ring[1] * fullness, y + rise - overlap, z * ring[2] * fullness + ring[3]);
}

const patch = .{ .row = 8, .column = 18, .width = 3 };
const hood_panels = 36;

fn giveAt(unit: gfx.Unit, ring: Ring) f32 {
    return switch (unit) {
        .hood => 0.035 * m.smoothstep(0.23, 0.59, ring[0]),
        .mantle => 0.029 * m.smoothstep(1.12, 0.92, ring[0]),
        else => 0,
    };
}

fn seamNormal(unit: gfx.Unit, rings: []const Ring, i: usize, angle: f32, side: m.Vec3) m.Vec3 {
    const ring = rings[i];
    const across = m.sub(cut(unit, ring, angle + 0.01), cut(unit, ring, angle - 0.01));
    if (i > 0 and i + 1 < rings.len) {
        const p = cut(unit, ring, angle);
        const below = m.norm(m.sub(p, cut(unit, rings[i - 1], angle)));
        const above = m.norm(m.sub(cut(unit, rings[i + 1], angle), p));
        if (m.dot(below, above) > 0.68) return m.norm(m.cross(m.add(below, above), across));
    }
    return m.norm(m.cross(side, across));
}

fn pocketWelt(b: *gfx.Builder, p: [4]m.Vec3, n: [4]m.Vec3, first: bool, last: bool) void {
    const piping = hex(0xb46849);
    const right = p[0].x > 0;
    const profile = [_]struct { f32, f32, rl.Color }{
        .{ 0, 0, if (right) piping else sole },        .{ 0.21, 0.009, binding },
        .{ 0.79, 0.009, if (right) sole else piping }, .{ 1, 0, sole },
    };
    var prev: [2]m.Vec3 = undefined;
    for (profile, 0..) |edge, j| {
        const u, const lift, _ = edge;
        const row = [2]m.Vec3{
            m.mad(m.mix(p[0], p[3], u), m.mix(n[0], n[3], u), lift),
            m.mad(m.mix(p[1], p[2], u), m.mix(n[1], n[2], u), lift),
        };
        if (j > 0) {
            b.quad(.{ prev[0], prev[1], row[1], row[0] }, profile[j - 1][2]);
            if (j > 1 and first) b.tri(.{ p[0], prev[0], row[0] }, sole);
            if (j > 1 and last) b.tri(.{ p[1], row[1], prev[1] }, binding);
        }
        prev = row;
    }
}

const boot_panels = 20;

fn outsole(b: *gfx.Builder) void {
    const count: usize = boot_panels;
    const step = std.math.tau / @as(f32, @floatFromInt(count));
    const toe = 3 * count / 4;
    var prev: [2]m.Vec3 = undefined;
    for (0..count / 2 + 1) |j| {
        const row = [2]m.Vec3{
            cut(.boot, boot[0], step * @as(f32, @floatFromInt(toe - j))),
            cut(.boot, boot[0], step * @as(f32, @floatFromInt((toe + j) % count))),
        };
        if (j > 1) b.tri(.{ prev[0], prev[1], row[1] }, sole);
        if (j > 0 and j < count / 2) b.tri(.{ prev[0], row[1], row[0] }, sole);
        prev = row;
    }
}

fn garment(b: *gfx.Builder, unit: gfx.Unit, rings: []const Ring, count: usize) void {
    const step = std.math.tau / @as(f32, @floatFromInt(count));
    const give_before = b.give;
    defer b.give = give_before;
    for (rings, 0..) |ring, i| {
        const first = i == 0;
        const last = i + 1 == rings.len;
        const center = if (unit == .hood or unit == .long_ear) m.mix(cut(unit, ring, 0), cut(unit, ring, std.math.pi), 0.5) else v3(0, ring[0], ring[3]);
        b.give = giveAt(unit, ring);
        for (0..count) |j| {
            const angle = step * @as(f32, @floatFromInt(j));
            const a = cut(unit, ring, angle);
            const d = cut(unit, ring, angle + step);
            if (first and unit != .boot) b.tri(.{ center, a, d }, switch (unit) {
                .coat, .glove, .mantle => sole,
                else => ring[4],
            });
            if (last) {
                b.tri(.{ center, d, a }, ring[4]);
                continue;
            }
            const next = rings[i + 1];
            const p = [4]m.Vec3{ a, cut(unit, next, angle), cut(unit, next, angle + step), d };
            var n: [4]m.Vec3 = undefined;
            for (&n, 0..) |*normal, k| {
                const u = if (k == 1 or k == 2) i + 1 else i;
                const v = if (k < 2) angle else angle + step;
                const along = m.sub(p[if (k < 2) 1 else 2], p[if (k < 2) 0 else 3]);
                normal.* = seamNormal(unit, rings, u, v, along);
            }
            var c = ring[4];
            if (unit == .badger and i >= 1 and i < 9 and (j >= 30 or j < 4 or (j >= 12 and j < 18))) c = mask;
            if (unit == .hare and j >= 16) c = fawn;
            if (unit == .long_ear and i >= 1 and i < 5 and j >= 12 and j < 18) c = if (j == 12 or j == 17) hex(0x572f40) else hex(0x883f49);
            if (unit == .long_ear and i >= 1 and i < 5 and (j == 11 or j == 18)) c = hex(0xda8b52);
            if (unit == .flat_cap and i >= 3 and j % 8 == 4) c = hex(0x592f36);
            if ((unit == .greatcoat or unit == .pea_coat) and i >= 2 and i < 8 and j == 27) c = rings[0][4];
            if (unit == .glove and j >= 8 and i > 0 and i < 9) {
                if (j == 8 or j == 15) c = hex(0xc7824e) else c = hex(0x854431);
            }
            if (unit == .boot and std.meta.eql(c, leather)) {
                if (j >= 12 and j < 18 and i < 6) c = if (i == 5) hex(0x9b5039) else hex(0x583037);
                if (j >= 13 and j < 17 and i >= 6) c = hex(0x492636);
                if (j >= 2 and j < 8 and (i < 5 or j == 4 or j == 5)) c = hex(0x562f38);
                if (j >= 2 and j < 8 and i == 5) c = hex(0x995237);
            }
            if (unit == .coat and std.meta.eql(c, plum)) {
                if ((j == 30 or j == 42) and ring[0] >= pocket_foot and next[0] <= pocket_top) {
                    pocketWelt(b, p, n, ring[0] == pocket_foot, next[0] == pocket_top);
                    continue;
                }
                if (j == 3 * count / 4) c = hex(0x50283f) else if (j == count / 4 or j + 1 == count / 4) c = hex(0x6d354e);
                if (ring[0] < 0.132 and (j < 5 or j >= count - 4 or j >= 20 and j < 27)) c = hex(0x67324c);
            }
            if (unit == .coat and ring[0] < 0.132 and j == 3 * count / 4) c = binding;
            if (unit == .mantle and i >= 2 and i < 5) {
                if (j == 3 * count / 4) c = hex(0x6e2842);
                if (j == count / 4 or j + 1 == count / 4) c = hex(0x7a2f46);
            }
            if (unit == .hood) {
                if (i >= patch.row and i < patch.row + patch.width and j >= patch.column and j < patch.column + patch.width) c = hex(0x4c293f);
                if (i >= 6 and (j == count / 4 or j == 3 * count / 4)) c = hex(0x572c44);
                if (i >= 6 and j + 1 == count / 4) c = hex(0x904453);
                if (i >= 6 and (j >= 21 and j < 26 or j > 27 and j <= 31)) c = hex(0x612e48);
            }
            for ([_]usize{ 0, 1, 2, 0, 2, 3 }, 0..) |k, vertex| {
                const give = if (k == 1 or k == 2) giveAt(unit, next) else b.give;
                const chevron = unit == .mantle and i == 2 and j % 5 == 1 and vertex >= 3;
                const whisker = (i == 2 or i == 3) and ((j == 0 and vertex < 3) or (j == 15 and vertex >= 3));
                const tooth = unit == .badger and i == 2 and ((j == 30 and vertex >= 3) or (j == 17 and vertex < 3));
                const color = if (chevron) hex(0x63243e) else if (tooth or (unit == .hare and whisker)) fawn else c;
                b.vert(p[k], n[k], color, give);
            }
        }
    }
}

fn paint(b: *gfx.Builder, start: usize, n: usize, dye: rl.Color) void {
    for (start..start + n) |i| @memcpy(b.col.items[i * 4 ..][0..4], &[_]u8{ dye.r, dye.g, dye.b, dye.a });
}

fn mendHood(b: *gfx.Builder) void {
    const step = std.math.tau / @as(f32, hood_panels);
    garment(b, .hood, &hood, hood_panels);
    for (0..patch.width) |i| for (0..4) |edge| {
        const u = patch.row + (if (edge < 2) patch.width * edge else i);
        const v = patch.column + (if (edge < 2) i else patch.width * (edge - 2));
        const angle = step * @as(f32, @floatFromInt(v));
        const a = cut(.hood, hood[u], angle);
        const d = if (edge < 2) cut(.hood, hood[u], angle + step) else cut(.hood, hood[u + 1], angle);
        const p = m.mix(a, d, if ((i + edge) % 2 == 0) 0.41 else 0.57);
        const tangent = m.sub(a, d);
        const stitch = m.scale(m.norm(m.add(m.cross(p, tangent), m.scale(tangent, 0.074))), 0.016);
        b.cone(m.sub(p, stitch), m.add(p, stitch), 0.005, 0.004, 5, hex(0xd29a68), hex(0xd29a68));
    };
}

fn hornPoint(t: f32, v: f32, scale: f32) m.Vec3 {
    const bend = 1.75;
    const turn = t * bend;
    const angle = std.math.tau * v;
    const base = 0.202 * std.math.pow(f32, @max(0, 1 - t), 0.73);
    const ferrule = 0.027 * m.smoothstep(0.205, 0.165, t);
    const ridge = m.smoothstep(0.060, 0, @abs(t - 0.29)) + 0.73 * m.smoothstep(0.050, 0, @abs(t - 0.43));
    const flute = m.smoothstep(0.19, 0.36, t) * (0.023 * @sin(4 * angle + 2.7 * t) - 0.026 * @cos(3 * angle - 2 * t));
    const r = scale * (base * (1 + 0.084 * ridge + flute) + ferrule);
    const x = r * @cos(angle);
    return v3((1 - @cos(turn)) / bend + x * @cos(turn), @sin(turn) / bend - x * @sin(turn), r * @sin(angle));
}

fn growth(t: f32, v: f32) f32 {
    const a = v * std.math.tau;
    return t + m.smoothstep(0.19, 0.31, t) * m.smoothstep(0.56, 0.42, t) * (0.022 * @sin(2 * a + 5 * t) - 0.034 * @cos(a));
}

fn horn(u: f32, v: f32) m.Vec3 {
    return hornPoint(growth(u, v), v, 1);
}

fn fracture(v: f32) f32 {
    const a = v * std.math.tau;
    return 0.565 + 0.078 * @cos(a - 0.5) + 0.016 * @sin(3 * a) - 0.051 * @cos(5 * a);
}

fn stub(u: f32, v: f32) m.Vec3 {
    const t = u * m.lerp(0.575, fracture(v), m.smoothstep(0.56, 1, u));
    return hornPoint(m.lerp(growth(t, v), t, m.smoothstep(0.5, 1, u)), v, 1);
}

fn antler(b: *gfx.Builder, broken: bool) void {
    const sides = 18;
    const sage = hex(0xafae6a);
    const core = hex(0xd6bb78);
    const start = b.count();
    if (broken) b.sheet(14, sides, stub, sage) else b.sheet(24, sides, horn, sage);
    const row = sides * 6;
    paint(b, start, 3 * row, binding);
    paint(b, start + 3 * row, row, brass);
    paint(b, start + 4 * row, row, hex(0x773e33));
    paint(b, start + 5 * row, 2 * row, hex(0x78834d));
    paint(b, start + 7 * row, row, hex(0xa2a460));
    paint(b, start + 8 * row, row, hex(0x8e9656));
    if (!broken) {
        paint(b, start + 17 * row, 7 * row, hex(0xc8ba73));
        paint(b, start + 21 * row, 3 * row, core);
    }
    for (0..sides) |i| {
        const v = @as(f32, @floatFromInt(i)) / sides;
        const w = @as(f32, @floatFromInt(i + 1)) / sides;
        b.tri(.{ m.zero3, horn(0, v), horn(0, w) }, binding);
        if (broken) {
            const a = hornPoint(fracture(v) + 0.017, v, 0.72);
            const d = hornPoint(fracture(w) + 0.017, w, 0.72);
            b.quad(.{ stub(1, v), a, d, stub(1, w) }, hex(0xc5c374));
            b.tri(.{ hornPoint(0.555, 0, 0), d, a }, core);
        }
    }
}

const slate = hex(0x90a3aa);
const linen = hex(0xdbc7a0);
pub const quill = hex(0x343652);

fn breast(u: f32, v: f32) m.Vec3 {
    const azimuth = v * std.math.tau;
    const a = azimuth + m.lerp(-0.49, 0.18, m.smoothstep(0, 0.62, u)) * @cos(azimuth);
    const r = @sin(u * std.math.pi);
    const rear = 0.165 - 0.22 * m.smoothstep(0, 1, u);
    return v3(0.245 * r * @cos(a), 0.85 - 0.365 * @cos(u * std.math.pi), rear + 0.307 * r * @sin(a));
}

fn neck(u: f32, v: f32) m.Vec3 {
    const angle = v * std.math.tau;
    const taper = 0.36 * m.smoothstep(0.32, 0.03, u) - 0.21 * m.smoothstep(0.65, 1, u) + 0.13 * @sin(u * 7);
    const fleck = m.smoothstep(0.42, 0.52, u) * m.smoothstep(0.56, 0.52, u) + 0.68 * m.smoothstep(0.29, 0.39, u) * m.smoothstep(0.43, 0.39, u);
    const a = angle + (taper + 0.29 * fleck * @max(0, -@sin(angle))) * @cos(angle);
    const r = 0.119 - 0.056 * m.smoothstep(0.08, 0.71, u) + 0.020 * m.smoothstep(0.75, 1, u);
    const bend = 0.101 * @sin((u - 0.12) * std.math.tau) * m.smoothstep(0, 0.12, u) - 0.065 * m.smoothstep(0.6, 1, u);
    const ruff = m.smoothstep(0.10, 0.34, u) * m.smoothstep(0.74, 0.36, u) * m.smoothstep(-0.34, 0.9, @sin(a));
    return v3(r * @cos(a) * (1 + 0.13 * ruff), 0.69 * u, bend + r * @sin(a) + 0.021 * ruff);
}

fn crown(u: f32, v: f32) m.Vec3 {
    const a = v * std.math.tau;
    const sweep = m.smoothstep(-0.48, 1, @sin(a));
    const temple = m.smoothstep(-1, -0.05, @sin(a)) * m.smoothstep(0.72, 0.25, @sin(a));
    const arc = u * std.math.pi + (sweep * 0.32 * @sin(2 * std.math.pi * (u - 0.31)) - 0.11 * temple) * @sin(u * std.math.pi);
    const r = @sin(arc);
    const y = -@cos(arc);
    const back = r * @sin(a);
    return v3(0.138 * r * @cos(a), 0.133 * y + 0.050 * back, 0.216 * back + 0.022 * y + 0.025 * sweep * back);
}

fn bill(u: f32, v: f32) m.Vec3 {
    const a = v * std.math.tau;
    const r = (1 - u) * (1 + 0.26 * u + 0.19 * m.smoothstep(0.25, 0, u));
    const ridge = @max(-0.025, @sin(a));
    const root = (0.082 + 0.04 * ridge) * m.smoothstep(0.27, 0, u);
    return v3(r * @cos(a), u - root, r * ridge * (1 - 0.24 * @abs(@cos(a))));
}
fn feather(u: f32, v: f32) m.Vec3 {
    const angle = v * std.math.tau;
    const a = angle + 0.26 * @sin(2 * angle);
    const side = @cos(a);
    const r = @max(0, @sin((0.14 + 0.86 * u) * std.math.pi));
    const cleft = 0.20 * m.smoothstep(0.10, 0, @abs(u - 0.68)) * m.smoothstep(0.45, 1, side);
    const barb = side * r * (1 - 0.11 * side - cleft);
    const shaft = 0.14 * u * u;
    return v3(barb + shaft, u, @sin(a) * r + 1.65 * u * u - 0.68 * @abs(barb));
}

fn plume(b: *gfx.Builder) void {
    const start = b.count();
    const rows = 16;
    const columns = 12;
    b.sheet(rows, columns, feather, rl.Color.white);
    for (0..rows) |i| {
        const row = start + i * columns * 6;
        paint(b, row + 3 * 6, 6 * 6, hex(0xcbccdf));
        if (i < rows - 3) paint(b, row + 3 * 6, 6, hex(0xa9a4c4));
        if (i >= 5 and i < rows - 1) paint(b, row + 11 * 6, 6, hex(0xb4b4cf));
    }
    for (start..b.count()) |i| {
        const t = b.pos.items[3 * i + 1];
        b.uv.items[2 * i] = 0.014 * t * t;
    }
}
fn leaf(u: f32, v: f32) m.Vec3 {
    const a = v * std.math.tau;
    const r = 4 * u * (1 - u);
    return v3(r * @cos(a), u, r * @sin(a));
}
fn shawl(u: f32, v: f32) m.Vec3 {
    const a = v * std.math.tau;
    const t = u - 0.11 * u * u * (1 - @abs(@sin(a)) + 0.31 * @sin(a));
    const width = (0.116 - 0.014 * t) * @sin(a);
    const thickness = 0.012 * @cos(a) * (1 - 0.36 * m.smoothstep(0.8, 1, u));
    return v3(thickness - 0.012 * @sin(a) * @sin(a), t, width);
}

fn scarf(b: *gfx.Builder) void {
    const start = b.count();
    const sides = 16;
    const border = hex(0xa97cb9);
    b.sheet(24, sides, shawl, rl.Color.white);
    for ([_]usize{ 18, 20, 21 }) |band| paint(b, start + band * sides * 6, sides * 6, border);
    for (0..sides) |i| {
        const u = @as(f32, @floatFromInt(i)) / sides;
        const v = @as(f32, @floatFromInt(i + 1)) / sides;
        b.tri(.{ m.zero3, shawl(0, u), shawl(0, v) }, border);
        if (i >= sides / 2) continue;
        const a = shawl(1, u - 0.25);
        const c = shawl(1, 0.75 - v);
        if (i > 0) b.tri(.{ a, shawl(1, 0.75 - u), c }, border);
        if (i + 1 < sides / 2) b.tri(.{ a, c, shawl(1, v - 0.25) }, border);
    }
}

const strap_path = [_]m.Vec3{
    v3(0.178, 0.455, -0.072),  v3(0.175, 0.379, -0.149),
    v3(0.120, 0.314, -0.186),  v3(0.045, 0.295, -0.221),
    v3(0.017, 0.284, -0.217),  v3(-0.036, 0.252, -0.208),
    v3(-0.084, 0.216, -0.189), v3(-0.142, 0.166, -0.160),
    v3(-0.183, 0.134, -0.118), v3(-0.220, 0.109, -0.039),
    v3(-0.201, 0.107, 0.075),
};
pub const strap_grip = v3(strap_path[2].x + 0.018, strap_path[2].y + 0.005, -strap_path[2].z + 0.055);
pub const strap_axis = blk: {
    const d = m.norm(m.sub(strap_path[3], strap_path[1]));
    break :blk v3(d.x, d.y, -d.z);
};

fn strap(b: *gfx.Builder) void {
    const edge = hex(0xb87448);
    const waxed = hex(0x8f4c36);
    const profile = [_]struct { f32, f32, rl.Color }{
        .{ -0.035, 0.005, edge },    .{ -0.029, 0.011, waxed },
        .{ 0.029, 0.011, edge },     .{ 0.035, 0.005, binding },
        .{ 0.035, -0.010, leather }, .{ -0.035, -0.010, binding },
    };
    var prev: [profile.len]m.Vec3 = undefined;
    for (strap_path, 0..) |at, i| {
        const along = m.sub(strap_path[@min(i + 1, strap_path.len - 1)], strap_path[i -| 1]);
        const side = m.norm(m.cross(m.flat(at), along));
        const out = m.norm(m.cross(along, side));
        var row: [profile.len]m.Vec3 = undefined;
        for (profile, 0..) |p, j| row[j] = m.mad(m.mad(at, side, p[0]), out, p[1]);
        if (i >= 6 and i <= 8) b.cone(m.mad(at, out, 0.006), m.mad(at, out, 0.013), 0.007, 0.005, 7, edge, sole);
        if (i > 0) for (profile, 0..) |p, j| {
            const k = (j + 1) % row.len;
            b.quad(.{ prev[j], row[j], row[k], prev[k] }, p[2]);
        };
        prev = row;
    }
    const a = strap_path[4];
    const d = strap_path[5];
    const u = m.norm(m.cross(m.flat(m.mix(a, d, 0.5)), m.sub(d, a)));
    const v = m.norm(m.cross(m.sub(d, a), u));
    for ([_]f32{ -1, 1 }) |s| {
        const offset = m.mad(m.scale(u, 0.038 * s), v, 0.007);
        b.cone(m.add(a, offset), m.add(d, offset), 0.006, 0.006, 7, brass, brass);
    }
    for ([_]m.Vec3{ a, d }) |p| {
        const bar = m.mad(p, v, 0.013);
        b.cone(m.mad(bar, u, -0.042), m.mad(bar, u, 0.042), 0.009, 0.009, 8, brass, brass);
    }
    b.cone(m.mad(a, v, 0.019), m.mad(m.mix(a, d, 0.73), v, 0.015), 0.005, 0.004, 6, brass, brass);
}

fn handle(b: *gfx.Builder, trim: rl.Color, edge: rl.Color) void {
    const profile = [_][2]f32{
        .{ 0.217, 0.148 }, .{ 0.245, 0.177 }, .{ 0.362, 0.221 }, .{ 0.420, 0.229 },
        .{ 0.629, 0.226 }, .{ 0.684, 0.213 }, .{ 0.761, 0.176 }, .{ 0.799, 0.149 },
    };
    var prev: [4]m.Vec3 = undefined;
    for (profile, 0..) |p, i| {
        const y, const x = p;
        const half: f32 = if (i <= 1 or i >= profile.len - 2) 0.042 else 0.030;
        const row = [4]m.Vec3{
            v3(x + 0.010, y, -half), v3(x + 0.010, y, half),
            v3(x - 0.010, y, half),  v3(x - 0.010, y, -half),
        };
        if (i > 0) for ([_]rl.Color{ leather, edge, trim, edge }, 0..) |dye, j| {
            const k = (j + 1) % row.len;
            b.quad(.{ prev[j], row[j], row[k], prev[k] }, dye);
        };
        prev = row;
    }
    for ([_]f32{ 0.240, 0.770 }) |y| b.cone(v3(0.173, y, 0), v3(0.189, y, 0), 0.014, 0.010, 8, trim, brass);
}

fn pencil(b: *gfx.Builder, heel: m.Vec3, top: m.Vec3) void {
    const lacquer = hex(0xe6a743);
    const point = m.mix(heel, top, -0.103);
    const rubber = hex(0xb94639);
    b.cone(heel, top, 0.014, 0.014, 6, lacquer, lacquer);
    b.cone(heel, point, 0.014, 0.004, 6, linen, linen);
    b.cone(point, m.mix(heel, top, -0.14), 0.004, 0.0017, 6, sole, sole);
    b.cone(top, m.mix(top, heel, 0.070), 0.016, 0.016, 6, linen, linen);
    b.cone(top, m.mix(top, heel, -0.073), 0.013, 0.012, 6, rubber, rubber);
}

fn pencilLoops(b: *gfx.Builder, trim: rl.Color, edge: rl.Color) void {
    const heel = v3(-0.117, 0.391, -0.118);
    const top = v3(-0.142, 0.653, -0.096);
    pencil(b, heel, top);
    for ([_]f32{ 0.23, 0.73 }) |t| {
        const p = m.mix(heel, top, t + 0.046);
        b.cone(m.mix(heel, top, t - 0.046), p, 0.028, 0.028, 8, trim, trim);
        b.cone(p, m.mix(heel, top, t + 0.068), 0.028, 0.026, 8, edge, edge);
    }
}

pub const divider = .{ .at = v3(0, 0.824, 0), .half = v3(0.007, 0.014, 0.131), .angle = 0.78 };

fn satchel(b: *gfx.Builder) void {
    const trim = hex(0x502b39);
    const edge = hex(0xc48655);
    const hide = hex(0x975338);
    const dark = hex(0x372136);
    handle(b, trim, edge);
    pencilLoops(b, trim, edge);
    const Seam = struct { f32, f32, rl.Color };
    const shell = [_]Seam{
        .{ 0, 0.149, trim },        .{ 0.014, 0.164, trim }, .{ 0.051, 0.164, edge },
        .{ 0.060, 0.164, trim },    .{ 0.067, 0.154, hide }, .{ 0.193, 0.152, trim },
        .{ 0.199, 0.160, edge },    .{ 0.206, 0.160, trim }, .{ 0.249, 0.160, trim },
        .{ 0.256, 0.151, hide },    .{ 0.480, 0.145, hide }, .{ 0.699, 0.153, edge },
        .{ 0.711, 0.154, leather }, .{ 0.751, 0.154, trim }, .{ 0.760, 0.165, trim },
        .{ 0.815, 0.165, edge },    .{ 0.825, 0.165, trim }, .{ 0.843, 0.167, leather },
        .{ 0.853, 0.157, leather }, .{ 0.853, 0.137, trim }, .{ 0.843, 0.130, dark },
        .{ 0.659, 0.127, dark },
    };
    const sides = 32;
    const step = std.math.tau / @as(f32, sides);
    const radial = struct {
        fn at(a: f32, y: f32, r: f32) m.Vec3 {
            return v3(@sin(a) * r, y, -@cos(a) * r);
        }
    }.at;
    for (0..sides) |j| {
        const a = @as(f32, @floatFromInt(j)) * step;
        const d = a + step;
        for (shell[0 .. shell.len - 1], shell[1..]) |lo, hi| {
            const panel = j % 16;
            const dye = if (std.meta.eql(lo[2], hide)) switch (panel) {
                5, 10 => trim,
                6...9 => leather,
                else => hide,
            } else lo[2];
            b.quad(.{ radial(a, lo[0], lo[1]), radial(a, hi[0], hi[1]), radial(d, hi[0], hi[1]), radial(d, lo[0], lo[1]) }, dye);
        }
        b.tri(.{ m.zero3, radial(a, 0, shell[0][1]), radial(d, 0, shell[0][1]) }, dark);
        const inner = shell[shell.len - 1];
        b.tri(.{ v3(0, inner[0], 0), radial(d, inner[0], inner[1]), radial(a, inner[0], inner[1]) }, dark);
    }
    b.box(divider.at, divider.half, divider.angle, leather);
    for ([_]f32{ -1, 1 }) |side| {
        const a = side * step * 5.5;
        for ([_]f32{ 0.227, 0.790 }) |y| {
            b.cone(radial(a, y, 0.155), radial(a, y, 0.170), 0.016, 0.011, 8, leather, brass);
        }
    }
    const pocket = [_]Seam{
        .{ 0.290, 0.135, trim }, .{ 0.299, 0.192, leather }, .{ 0.322, 0.199, hex(0x834433) },
        .{ 0.459, 0.197, dark }, .{ 0.460, 0.212, edge },    .{ 0.469, 0.212, trim },
        .{ 0.579, 0.209, trim }, .{ 0.602, 0.181, leather }, .{ 0.602, 0.132, trim },
    };
    var prev: [pocket.len]m.Vec3 = undefined;
    for (0..15) |j| {
        const t = @as(f32, @floatFromInt(j)) / 7 - 1;
        var row: [pocket.len]m.Vec3 = undefined;
        for (pocket, 0..) |seam, i| {
            const lift = t * t * @as(f32, if (i <= 2) 0.025 else if (i <= 5) 0.055 else 0);
            const radius = m.lerp(seam[1], 0.134, 0.92 * m.smoothstep(0.83, 1, @abs(t)));
            row[i] = radial(0.69 * t, seam[0] + lift, radius);
            if (i > 0 and j > 0) b.quad(.{ prev[i - 1], prev[i], row[i], row[i - 1] }, pocket[i - 1][2]);
        }
        prev = row;
    }
    for ([_]f32{ -1, 1 }) |side| {
        for (0..6) |i| {
            const a = side * (0.15 + 0.078 * @as(f32, @floatFromInt(i)));
            const y = 0.486 + 0.055 * a * a / (0.69 * 0.69);
            b.cone(radial(a, y, 0.212), radial(a + side * 0.04, y + 0.004, 0.212), 0.0028, 0.0028, 4, edge, edge);
        }
    }
}

fn duffle(b: *gfx.Builder) void {
    garment(b, .coat, &coat, 48);
    b.role = .hide;
    for ([_]f32{ 0.241, 0.332 }, [_]f32{ -0.175, -0.181 }) |y, z| {
        const end = v3(0.048, y, z - 0.010);
        for ([_]f32{ -1, 1 }) |s| {
            const start = v3(-0.074, y + 0.012 * s, z + 0.008);
            const mid = v3(-0.015, y + 0.009 * s, z - 0.005);
            b.cone(start, mid, 0.006, 0.005, 6, binding, binding);
            b.cone(mid, end, 0.005, 0.006, 6, binding, binding);
        }
        b.box(v3(-0.080, y, z + 0.012), v3(0.017, 0.020, 0.006), 0.28, binding);
        b.cone(v3(-0.079, y, z + 0.009), v3(-0.079, y, z + 0.002), 0.007, 0.005, 7, leather, brass);
        b.cone(v3(0.039, y - 0.031, z - 0.010), end, 0.011, 0.013, 8, brass, brass);
        b.cone(end, v3(0.065, y + 0.027, z - 0.005), 0.013, 0.007, 8, brass, brass);
    }
    b.role = .plain;
    for ([_]f32{ -1, 1 }) |s| {
        b.box(v3(0.016, 0.161 + 0.026 * s, -0.174), v3(0.042, 0.006, 0.007), 0, brass);
        b.box(v3(0.016 + 0.041 * s, 0.161, -0.170), v3(0.006, 0.027, 0.010), 0, brass);
    }
    b.cone(v3(0.018, 0.161, -0.175), v3(0.063, 0.161, -0.180), 0.006, 0.004, 6, brass, brass);
}

pub fn mesh(unit: gfx.Unit) rl.Mesh {
    var b = gfx.Builder{};
    b.role = switch (unit) {
        .greatcoat, .pea_coat, .cuff, .flat_cap => .wool,
        .shawl => .scarf,
        .coat, .hood, .upper_sleeve, .sleeve, .gaiter, .mantle => .wool,
        .boot, .glove, .left_glove, .right_glove, .satchel, .strap => .hide,
        else => .plain,
    };
    const white = rl.Color.white;
    switch (unit) {
        .hood => mendHood(&b),
        .greatcoat, .pea_coat, .cuff, .flat_cap, .long_ear, .hare, .badger => clubMember(&b, unit),
        .strap => strap(&b),
        .satchel => satchel(&b),
        .horn, .stub => antler(&b, unit == .stub),
        .coat => duffle(&b),
        .boot => laceBoot(&b),
        .mantle => {
            garment(&b, unit, &mantle, 40);
            for (0..b.count()) |i| b.pos.items[3 * i + 1] -= mantle_origin;
        },
        .breast => {
            b.sheet(16, 24, breast, slate);
            for (0..16) |i| paint(&b, (24 * i + 14) * 6, 8 * 6, linen);
        },
        .neck => {
            b.sheet(28, 24, neck, slate);
            for (0..28) |i| {
                paint(&b, (24 * i + 15) * 6, 6 * 6, linen);
                paint(&b, (24 * i + 4) * 6, 4 * 6, hex(0x53647b));
                paint(&b, (24 * i + 5) * 6, 2 * 6, quill);
            }
        },
        .crown => {
            b.sheet(20, 24, crown, slate);
            paint(&b, 0, 10 * 24 * 6, linen);
            paint(&b, 10 * 24 * 6, 4 * 24 * 6, quill);
            paint(&b, 14 * 24 * 6, 2 * 24 * 6, linen);
            pencil(&b, v3(-0.136, -0.067, 0.260), v3(-0.128, 0.072, -0.006));
        },
        .bill => {
            b.sheet(12, 16, bill, white);
            for (0..12) |i| {
                const row = 16 * i;
                paint(&b, (row + 8) * 6, 8 * 6, hex(0x542f48));
                paint(&b, row * 6, 6, hex(0xc69c96));
                paint(&b, (row + 7) * 6, 6, hex(0xc69c96));
            }
            paint(&b, 11 * 16 * 6, 16 * 6, hex(0x714461));
        },
        .feather => plume(&b),
        .leaf => b.sheet(8, 10, leaf, white),
        .upper_sleeve => garment(&b, unit, &upper_sleeve, 20),
        .sleeve => garment(&b, unit, &sleeve, 20),
        .gaiter => garment(&b, unit, &gaiter, 16),
        .glove => glove(&b),
        .left_glove, .right_glove => relaxedGlove(&b, unit),
        .shawl => scarf(&b),
        else => unreachable,
    }
    return b.mesh();
}

const gaiter = [_]Ring{
    .{ -0.063, 0.052, 0.051, 0, sole },
    .{ 0.172, 0.061, 0.056, 0, hex(0x442638) },
    .{ 0.217, 0.070, 0.070, -0.002, hex(0x623242) },
    .{ 0.354, 0.071, 0.072, -0.002, hex(0x442638) },
    .{ 0.391, 0.065, 0.068, -0.004, sole },
    .{ 0.506, 0.066, 0.070, -0.006, sole },
    .{ 0.708, 0.070, 0.070, -0.008, sole },
    .{ 0.840, 0.065, 0.068, -0.003, hex(night) },
    .{ 1.000, 0.064, 0.067, 0, hex(night) },
    .{ 1.160, 0.055, 0.059, 0.001, hex(night) },
    .{ 1.242, 0.032, 0.037, 0, hex(night) },
    .{ 1.284, 0.005, 0.005, 0, hex(night) },
};

const upper_sleeve = [_]Ring{
    .{ -0.310, 0.017, 0.016, 0, plum },
    .{ -0.246, 0.063, 0.064, 0, plum },
    .{ -0.123, 0.093, 0.094, 0, plum },
    .{ 0.018, 0.103, 0.103, 0, plum },
    .{ 0.208, 0.102, 0.102, 0.001, plum },
    .{ 0.501, 0.088, 0.092, 0.004, plum },
    .{ 0.629, 0.095, 0.094, 0.004, plum },
    .{ 0.696, 0.090, 0.089, 0.006, hex(0x68354e) },
    .{ 0.734, 0.085, 0.085, 0.008, plum },
    .{ 0.801, 0.091, 0.086, 0.007, plum },
    .{ 0.950, 0.087, 0.082, 0.003, plum },
    .{ 1.091, 0.066, 0.064, 0, plum },
    .{ 1.187, 0.020, 0.020, 0, plum },
};

const sleeve = [_]Ring{
    .{ -0.330, 0.009, 0.009, 0, plum },
    .{ -0.312, 0.034, 0.034, 0, plum },
    .{ -0.242, 0.069, 0.069, 0, plum },
    .{ -0.143, 0.090, 0.090, 0, plum },
    .{ -0.020, 0.099, 0.099, 0, plum },
    .{ 0.146, 0.097, 0.096, 0.003, plum },
    .{ 0.240, 0.090, 0.094, 0.006, plum },
    .{ 0.401, 0.094, 0.103, 0.006, plum },
    .{ 0.492, 0.105, 0.108, 0.004, plum },
    .{ 0.540, 0.097, 0.098, 0.004, sole },
    .{ 0.566, 0.098, 0.096, 0.002, binding },
    .{ 0.585, 0.108, 0.108, 0, binding },
    .{ 0.661, 0.104, 0.104, 0, hex(0xc47b47) },
    .{ 0.706, 0.103, 0.103, 0, binding },
    .{ 0.774, 0.101, 0.101, 0, sole },
    .{ 0.788, 0.064, 0.064, 0, leather },
    .{ 0.916, 0.055, 0.055, 0, leather },
};

pub const tweed = hex(0xa45931);
pub const pine = hex(0x365e59);
pub const coney = hex(0xb05c38);
pub const mask = hex(0x403044);
pub const fawn = hex(0xe1c495);

fn capPeak(b: *gfx.Builder) void {
    var previous: [4]m.Vec3 = undefined;
    for (0..19) |i| {
        const a = (@as(f32, @floatFromInt(i)) - 9) * (std.math.pi / 18.0);
        const x = @sin(a);
        const y = -0.028 - 0.020 * x * x;
        const root = v3(0.235 * x, y + 0.022, -0.077 - 0.050 * @cos(a));
        const edge = v3(0.245 * x, y - 0.016, -0.084 - 0.276 * @cos(a));
        const section = [_]m.Vec3{ root, edge, m.add(edge, v3(0, -0.014, 0.003)), m.add(root, v3(0, -0.024, 0)) };
        if (i > 0) {
            for ([_]rl.Color{ hex(0x5f3235), hex(0xa06140), sole }, 0..) |ink, j| {
                b.quad(.{ previous[j], section[j], section[j + 1], previous[j + 1] }, ink);
            }
        }
        previous = section;
    }
}

fn clubMember(b: *gfx.Builder, unit: gfx.Unit) void {
    switch (unit) {
        .badger, .hare => {
            const hare = unit == .hare;
            const color = if (hare) coney else fawn;
            garment(b, unit, &.{
                .{ -0.244, 0.037, 0.047, 0.016, color },
                .{ -0.210, 0.154, 0.163, 0.016, color },
                .{ -0.137, 0.247, 0.238, 0.010, color },
                .{ -0.042, 0.283, 0.270, 0.008, color },
                .{ 0.042, 0.281, 0.257, 0.006, color },
                .{ 0.131, 0.244, 0.219, 0.009, color },
                .{ 0.199, 0.195, 0.170, 0.003, color },
                .{ 0.252, 0.153, 0.118, -0.015, color },
                .{ 0.311, 0.123, 0.086, -0.037, color },
                .{ 0.381, 0.081, 0.057, -0.051, fawn },
                .{ 0.405, 0.052, 0.045, -0.050, fawn },
            }, 32);
        },
        .long_ear => {
            garment(b, unit, &.{
                .{ -0.06, 0.055, 0.043, 0.0, coney },
                .{ 0.10, 0.080, 0.067, 0.020, coney },
                .{ 0.27, 0.107, 0.071, 0.067, coney },
                .{ 0.43, 0.104, 0.062, 0.119, coney },
                .{ 0.52, 0.091, 0.055, 0.151, coney },
                .{ 0.57, 0.076, 0.045, 0.163, mask },
                .{ 0.654, 0.046, 0.037, 0.168, mask },
                .{ 0.70, 0.009, 0.013, 0.156, mask },
            }, 20);
        },
        .flat_cap => {
            const felt = hex(0x69373a);
            garment(b, unit, &.{
                .{ -0.045, 0.280, 0.236, 0.01, sole },
                .{ -0.008, 0.292, 0.243, 0.01, leather },
                .{ 0.000, 0.295, 0.246, 0.01, binding },
                .{ 0.005, 0.332, 0.306, -0.025, felt },
                .{ 0.057, 0.328, 0.308, -0.007, felt },
                .{ 0.106, 0.271, 0.255, 0.039, felt },
                .{ 0.138, 0.158, 0.148, 0.065, felt },
                .{ 0.149, 0.027, 0.024, 0.073, felt },
            }, 32);
            capPeak(b);
        },
        .greatcoat, .pea_coat => {
            const green = unit == .pea_coat;
            const dye = if (green) pine else tweed;
            const edging = if (green) hex(0x253843) else hex(0x693632);
            const wrap = if (green) hex(0xc14c29) else hex(0x36524b);
            const ridge = if (green) hex(0xe18a43) else hex(0x849168);
            const tuck = if (green) hex(0x9e3926) else hex(0x283b42);
            garment(b, unit, &.{
                .{ -0.022, 1.04, 0.77, 0.036, edging },
                .{ 0.000, 1.04, 0.77, 0.036, leather },
                .{ 0.010, 1.04, 0.77, 0.036, dye },
                .{ 0.230, 0.94, 0.711, 0.006, dye },
                .{ 0.417, 0.88, 0.685, 0.00, dye },
                .{ 0.653, 0.90, 0.695, -0.014, dye },
                .{ 0.802, 0.98, 0.680, -0.020, dye },
                .{ 0.89, 0.88, 0.635, -0.048, dye },
                .{ 0.950, 0.73, 0.572, -0.028, tuck },
                .{ 0.910, 0.854, 0.683, -0.04, wrap },
                .{ 0.939, 0.91, 0.759, -0.06, ridge },
                .{ 0.951, 0.917, 0.769, -0.06, wrap },
                .{ 1.010, 0.939, 0.780, -0.055, tuck },
                .{ 1.027, 0.84, 0.72, -0.046, wrap },
                .{ 1.043, 0.904, 0.767, -0.05, wrap },
                .{ 1.100, 0.86, 0.747, -0.033, wrap },
                .{ 1.144, 0.700, 0.601, -0.02, tuck },
            }, 36);
        },
        .cuff => {
            const plain = rl.Color.white;
            const rib = hex(0x986e87);
            garment(b, unit, &.{
                .{ -0.24, 0.35, 0.35, 0, plain },
                .{ -0.155, 0.81, 0.81, 0, plain },
                .{ -0.025, 1, 1, 0, plain },
                .{ 0.270, 0.96, 0.96, 0, plain },
                .{ 0.620, 0.82, 0.82, 0, rib },
                .{ 0.669, 0.857, 0.857, 0, plain },
                .{ 0.758, 0.839, 0.839, 0, rib },
                .{ 0.793, 0.80, 0.80, 0, rib },
                .{ 0.834, 0.678, 0.678, 0, rib },
            }, 16);
        },
        else => unreachable,
    }
}

fn laceBoot(b: *gfx.Builder) void {
    outsole(b);
    garment(b, .boot, &boot, boot_panels);
    const lace = hex(0xc48655);
    for ([_]f32{ -1, 1 }) |s| {
        const toe = v3(s * 0.049, 0.027, -0.133);
        const vamp = v3(-s * 0.042, 0.057, -0.090);
        const ankle = v3(s * 0.040, 0.088, -0.068);
        for ([_]m.Vec3{ toe, vamp, ankle }) |p| {
            b.cone(m.mad(p, v3(p.x, 0.02, -0.08), -0.13), p, 0.011, 0.009, 7, leather, brass);
        }
        const lower = v3(0, 0.042, -0.122 + 0.003 * s);
        const upper = v3(0, 0.072, -0.094 + 0.003 * s);
        b.cone(toe, lower, 0.005, 0.005, 5, lace, lace);
        b.cone(lower, vamp, 0.005, 0.005, 5, lace, lace);
        b.cone(vamp, upper, 0.005, 0.005, 5, lace, lace);
        b.cone(upper, ankle, 0.005, 0.005, 5, lace, lace);
    }
}

fn finger(b: *gfx.Builder, start: m.Vec3, bend: m.Vec3, tip: m.Vec3, radius: f32, dye: rl.Color) void {
    const center = [_]m.Vec3{ start, bend, m.mix(bend, tip, 0.69), m.mix(bend, tip, 0.94), tip };
    const radii = [_]f32{ 1.14, 1, 0.88, 0.69, 0.39 };
    const sides = 8;
    var prev: [sides]m.Vec3 = undefined;
    for (center, radii, 0..) |at, scale, i| {
        const axis = m.norm(m.sub(center[@min(i + 1, center.len - 1)], center[i -| 1]));
        const x = m.norm(m.cross(axis, v3(0, 0, 1)));
        const z = m.cross(x, axis);
        var row: [sides]m.Vec3 = undefined;
        for (&row, 0..) |*p, j| {
            const a = std.math.tau * @as(f32, @floatFromInt(j)) / sides;
            p.* = m.mad(m.mad(at, x, scale * radius * @cos(a)), z, scale * radius * @sin(a));
        }
        for (0..sides) |j| {
            const k = (j + 1) % sides;
            if (i == 0) b.tri(.{ at, row[j], row[k] }, leather) else b.quad(.{ prev[j], row[j], row[k], prev[k] }, dye);
            if (i + 1 == center.len) b.tri(.{ at, row[k], row[j] }, leather);
        }
        prev = row;
    }
}

fn relaxedGlove(b: *gfx.Builder, unit: gfx.Unit) void {
    const inside: f32 = if (unit == .left_glove) 1 else -1;
    const hide = hex(0xb46a3e);
    garment(b, unit, &.{
        .{ -0.064, 0.041, 0.040, 0, leather },
        .{ -0.051, 0.050, 0.052, 0, leather },
        .{ -0.041, 0.050, 0.057, 0, hide },
        .{ -0.014, 0.046, 0.068, 0, hide },
        .{ 0.015, 0.038, 0.070, -0.002, hide },
        .{ 0.035, 0.027, 0.060, -0.002, leather },
    }, 16);
    for ([_]f32{ 0.076, 0.098, 0.106, 0.096 }, 0..) |length, i| {
        const z = -0.047 + 0.031 * @as(f32, @floatFromInt(i));
        const curl = inside * (0.042 - 0.25 * z);
        finger(b, v3(-0.006 * inside, 0.009, z), v3(0, length * 0.68, 1.08 * z), v3(curl, length, z), 0.018, hide);
    }
    finger(b, v3(0.013 * inside, -0.036, 0.036), v3(0.037 * inside, 0.001, 0.067), v3(0.064 * inside, 0.042, 0.060), 0.024, hex(0xc47b47));
}

fn glove(b: *gfx.Builder) void {
    const hide = hex(0xb46a3e);
    const knuckle = hex(0xca844d);
    garment(b, .glove, &.{
        .{ -0.068, 0.038, 0.034, 0, leather },
        .{ -0.064, 0.059, 0.058, 0, hide },
        .{ -0.048, 0.071, 0.075, 0, hide },
        .{ -0.035, 0.074, 0.079, 0, hide },
        .{ -0.017, 0.072, 0.077, 0, hide },
        .{ 0.000, 0.077, 0.082, 0, hide },
        .{ 0.016, 0.072, 0.077, 0, hide },
        .{ 0.032, 0.073, 0.079, 0.003, hide },
        .{ 0.045, 0.067, 0.071, 0.005, hide },
        .{ 0.061, 0.053, 0.056, 0.006, leather },
        .{ 0.066, 0.033, 0.039, 0.006, leather },
    }, 16);
    b.blob(v3(0, -0.035, 0.074), v3(0.046, 0.029, 0.036), 5, 0, 0, knuckle, knuckle);
    for ([_]f32{ -0.017, 0.016 }) |y| for ([_]f32{ -1, 1 }) |s| {
        const crease = v3(0.072 * s, y - 0.003, 0.018);
        const bend = v3(0.063 * s, y, 0.057);
        b.cone(crease, bend, 0.003, 0.005, 5, leather, leather);
        b.cone(bend, v3(0.014 * s, y + 0.003, 0.080), 0.005, 0.003, 5, leather, leather);
    };
}

test "the outsole bridges the arch without changing the contact points used by the stance" {
    var b = gfx.Builder{};
    defer b.deinit();
    outsole(&b);
    var heel = false;
    var toe = false;
    var arch = false;
    for (0..b.count()) |i| {
        const p = b.pos.items[3 * i ..][0..3];
        try std.testing.expect(b.nrm.items[3 * i + 1] < 0);
        try std.testing.expect(p[1] >= -sole_height);
        if (p[1] == -sole_height) {
            if (@abs(p[2] - heel_reach) < 1e-5) heel = true;
            if (@abs(p[2] + toe_reach) < 1e-5) toe = true;
        } else arch = true;
    }
    try std.testing.expect(heel and toe and arch);
}

test "wind bends the loose ends and leaves the collar, hood opening and quill roots anchored" {
    try std.testing.expectEqual(@as(f32, 0), giveAt(.hood, hood[0]));
    try std.testing.expect(giveAt(.hood, hood[hood.len - 1]) > 0);
    try std.testing.expectEqual(@as(f32, 0), giveAt(.mantle, mantle[mantle.len - 1]));
    try std.testing.expect(giveAt(.mantle, mantle[0]) > 0);
    var b = gfx.Builder{};
    defer b.deinit();
    plume(&b);
    for (0..b.count()) |i| {
        const y = b.pos.items[i * 3 + 1];
        const give = b.uv.items[i * 2];
        if (y == 0) try std.testing.expect(give == 0);
        if (y == 1) try std.testing.expect(give > 0);
    }
}

test "the broken horn, tailored clothes, satchel and plumes keep outward-facing normals" {
    var b = gfx.Builder{};
    defer b.deinit();
    duffle(&b);
    garment(&b, .hood, &hood, hood_panels);
    antler(&b, true);
    laceBoot(&b);
    scarf(&b);
    garment(&b, .gaiter, &gaiter, 16);
    garment(&b, .upper_sleeve, &upper_sleeve, 20);
    garment(&b, .sleeve, &sleeve, 20);
    glove(&b);
    relaxedGlove(&b, .left_glove);
    relaxedGlove(&b, .right_glove);
    strap(&b);
    satchel(&b);
    garment(&b, .mantle, &mantle, 40);
    for ([_]gfx.Unit{ .hare, .badger, .flat_cap, .long_ear, .greatcoat, .pea_coat, .cuff }) |unit| clubMember(&b, unit);
    const plume_start = b.pos.items.len;
    plume(&b);
    var i: usize = 0;
    while (i < b.pos.items.len) : (i += 9) {
        const p = b.pos.items[i..][0..9];
        if (i >= plume_start and p[4] == 1 and p[7] == 1) continue;
        const a = v3(p[0], p[1], p[2]);
        const ab = m.sub(v3(p[3], p[4], p[5]), a);
        const ac = m.sub(v3(p[6], p[7], p[8]), a);
        const face = m.cross(ab, ac);
        for ([_]usize{ 0, 3, 6 }) |offset| {
            const n = b.nrm.items[i + offset ..][0..3];
            try std.testing.expect(m.dot(face, v3(n[0], n[1], n[2])) > 0);
        }
    }
}
