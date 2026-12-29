const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const glsl = @import("shaders.zig");
const ground = @import("ground.zig");
const Plate = @import("plate.zig").Plate;
const v3 = m.v3;
const alloc = std.heap.raw_c_allocator;

pub const Role = enum(u8) { plain = 0, leaf = 1, bark = 2, grass = 3, stone = 4, birch = 5, wool = 6, timber = 7, pennant = 8, hide = 9, flame = 10, scarf = 11 };
pub const Mode = enum(i32) { props = 0, ground = 1, water = 2 };
/// The scene is drawn larger than the window so flat edges stay clean.
const oversize = 1.6;
const far_res = 4096;
const near_res = 2048;
const near_box = 26.0;
const slot = struct {
    const field_a = 10;
    const field_b = 11;
    const far = 12;
    const near = 13;
    const colors = 14;
    const depths = 15;
};

pub const Builder = struct {
    pos: std.ArrayList(f32) = std.ArrayList(f32).init(alloc),
    nrm: std.ArrayList(f32) = std.ArrayList(f32).init(alloc),
    uv: std.ArrayList(f32) = std.ArrayList(f32).init(alloc),
    col: std.ArrayList(u8) = std.ArrayList(u8).init(alloc),
    /// How far the wind moves every vertex added from here on.
    give: f32 = 0,
    role: Role = .plain,

    pub fn vert(b: *Builder, p: m.Vec3, n: m.Vec3, c: rl.Color, give: f32) void {
        b.pos.appendSlice(&.{ p.x, p.y, p.z }) catch @panic("OOM");
        b.nrm.appendSlice(&.{ n.x, n.y, n.z }) catch @panic("OOM");
        b.uv.appendSlice(&.{ give, @floatFromInt(@intFromEnum(b.role)) }) catch @panic("OOM");
        b.col.appendSlice(&.{ c.r, c.g, c.b, c.a }) catch @panic("OOM");
    }
    pub fn tri(b: *Builder, p: [3]m.Vec3, c: rl.Color) void {
        const n = m.norm(m.cross(m.sub(p[1], p[0]), m.sub(p[2], p[0])));
        for (p) |q| b.vert(q, n, c, b.give);
    }
    pub fn quad(b: *Builder, p: [4]m.Vec3, c: rl.Color) void {
        b.tri(.{ p[0], p[1], p[2] }, c);
        b.tri(.{ p[0], p[2], p[3] }, c);
    }
    pub fn oakLeaf(b: *Builder, at: m.Vec3, x: m.Vec3, y: m.Vec3, z: m.Vec3, c: rl.Color) void {
        const edge = [_][2]f32{
            .{ 0.044, -0.57 }, .{ 0.37, -0.54 }, .{ 0.28, -0.31 }, .{ 0.68, -0.08 },
            .{ 0.39, 0.04 },   .{ 0.55, 0.46 },  .{ 0.19, 0.34 },  .{ 0, 1 },
        };
        const vein = m.mad(m.mad(at, y, -0.13), z, 0.21);
        for ([_]f32{ -1, 1 }) |side| {
            const dye = if (side > 0) c else mixColor(c, hex(0x5a3f3c), 0.31);
            var prev = m.mad(at, y, -1);
            for (edge) |point| {
                const u = side * point[0];
                const v = point[1] + 0.12 * u;
                const next = m.mad(m.mad(m.mad(at, x, u), y, v), z, 0.17 - 0.25 * @abs(u) + 0.10 * v * v);
                if (side > 0) b.tri(.{ vein, prev, next }, dye) else b.tri(.{ vein, next, prev }, dye);
                prev = next;
            }
        }
    }
    pub fn box(b: *Builder, at: m.Vec3, half: m.Vec3, yaw: f32, c: rl.Color) void {
        const f = m.heading(yaw);
        const r = m.rightOf(f);
        var p: [8]m.Vec3 = undefined;
        for (&p, 0..) |*q, i| {
            const sx: f32 = if (i & 1 == 0) -half.x else half.x;
            const sy: f32 = if (i & 2 == 0) -half.y else half.y;
            const sz: f32 = if (i & 4 == 0) -half.z else half.z;
            q.* = m.add(at, m.add(m.scale(r, sx), m.add(v3(0, sy, 0), m.scale(f, -sz))));
        }
        for ([_][4]usize{ .{ 4, 5, 7, 6 }, .{ 1, 0, 2, 3 }, .{ 5, 1, 3, 7 }, .{ 0, 4, 6, 2 }, .{ 6, 7, 3, 2 }, .{ 0, 1, 5, 4 } }) |i|
            b.quad(.{ p[i[0]], p[i[1]], p[i[2]], p[i[3]] }, c);
    }
    pub fn cone(b: *Builder, from: m.Vec3, to: m.Vec3, r0: f32, r1: f32, sides: usize, c0: rl.Color, c1: rl.Color) void {
        const axis = m.norm(m.sub(to, from));
        const u = m.norm(m.cross(axis, if (@abs(axis.y) < 0.9) m.up3 else v3(1, 0, 0)));
        const w = m.cross(axis, u);
        for (0..sides) |i| {
            var ring: [2]m.Vec3 = undefined;
            for (&ring, 0..) |*d, k| {
                const a = std.math.tau * @as(f32, @floatFromInt(i + k)) / @as(f32, @floatFromInt(sides));
                d.* = m.add(m.scale(u, @cos(a)), m.scale(w, @sin(a)));
            }
            const p = [4]m.Vec3{ m.mad(from, ring[0], r0), m.mad(from, ring[1], r0), m.mad(to, ring[1], r1), m.mad(to, ring[0], r1) };
            const flare = m.scale(axis, (r0 - r1) / @max(m.len(m.sub(to, from)), 1e-4));
            const n = [2]m.Vec3{ m.norm(m.add(ring[0], flare)), m.norm(m.add(ring[1], flare)) };
            for ([_]usize{ 0, 1, 2, 0, 2, 3 }) |k| b.vert(p[k], n[if (k == 1 or k == 2) 1 else 0], if (k < 2) c0 else c1, b.give);
            b.tri(.{ from, p[1], p[0] }, c0);
            if (r1 > 0) b.tri(.{ to, p[3], p[2] }, c1);
        }
    }
    /// A smooth lump; `rough` 0 leaves it true.
    pub fn blob(b: *Builder, at: m.Vec3, r: m.Vec3, detail: usize, rough: f32, seed: u32, low: rl.Color, high: rl.Color) void {
        const cols = detail * 2;
        const point = struct {
            fn at_(i: usize, j: usize, nr: usize, nc: usize) m.Vec3 {
                const lat = std.math.pi * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(nr));
                const lon = std.math.tau * @as(f32, @floatFromInt(j % nc)) / @as(f32, @floatFromInt(nc));
                return v3(@sin(lat) * @cos(lon), @cos(lat), @sin(lat) * @sin(lon));
            }
        }.at_;
        for (0..detail) |i| for (0..cols) |j| {
            const d = [4]m.Vec3{ point(i, j, detail, cols), point(i, j + 1, detail, cols), point(i + 1, j + 1, detail, cols), point(i + 1, j, detail, cols) };
            var p: [4]m.Vec3 = undefined;
            for (&p, d) |*out, q| {
                const s = 1 + rough * m.noise(q.x * 2.6 + q.y * 1.7 + 9, q.z * 2.6 - q.y * 1.3 + 9, seed);
                out.* = m.add(at, v3(q.x * r.x * s, q.y * r.y * s, q.z * r.z * s));
            }
            const round = struct {
                fn n(q: m.Vec3, size: m.Vec3) m.Vec3 {
                    return m.norm(v3(q.x / size.x, q.y / size.y, q.z / size.z));
                }
            }.n;
            const c = mixColor(low, high, (d[0].y + d[2].y) * 0.25 + 0.5);
            for ([_][3]usize{ .{ 0, 1, 2 }, .{ 0, 2, 3 } }, [_]bool{ i > 0, i + 1 < detail }) |face, real| if (real) for (face) |k| b.vert(p[k], round(d[k], r), c, b.give);
        };
    }
    /// A smooth skin over `at(u, v)`, where u runs along the shape and v once around it.
    pub fn sheet(b: *Builder, rows: usize, cols: usize, comptime at: fn (f32, f32) m.Vec3, c: rl.Color) void {
        const e = 0.004;
        for (0..rows) |i| for (0..cols) |j| {
            for ([_][2]usize{ .{ 0, 0 }, .{ 1, 0 }, .{ 1, 1 }, .{ 0, 0 }, .{ 1, 1 }, .{ 0, 1 } }) |o| {
                const u = @as(f32, @floatFromInt(i + o[0])) / @as(f32, @floatFromInt(rows));
                const v = @as(f32, @floatFromInt(j + o[1])) / @as(f32, @floatFromInt(cols));
                const k = m.clamp(u, 0.015, 0.985);
                const n = m.cross(m.sub(at(k + e, v), at(k - e, v)), m.sub(at(k, v + e), at(k, v - e)));
                b.vert(at(u, v), m.norm(n), c, b.give);
            }
        };
    }
    /// Knocks everything added since vertex `first` out of true, as if it had stood there for a century.
    pub fn slump(b: *Builder, first: usize, foot: m.Vec3, amount: f32) void {
        for (first..b.count()) |i| {
            const p = b.pos.items[i * 3 ..][0..3];
            const up = p[1] - foot.y;
            const x = p[0] - foot.x;
            const z = p[2] - foot.z;
            const lean = up * 0.45 + z * 0.2;
            const sag = x * 0.42 + 0.8;
            const bow = up * 0.6 + x * 0.3;
            const weight = @min(1, up * 0.25);
            p[0] += amount * (0.10 * up + 0.35 * @sin(lean));
            p[1] += amount * (0.30 * @sin(sag) * weight - 0.03 * x);
            p[2] += amount * 0.22 * @sin(bow);

            const dx = v3(1, amount * (0.30 * 0.42 * @cos(sag) * weight - 0.03), amount * 0.22 * 0.3 * @cos(bow));
            const dy = v3(amount * (0.10 + 0.35 * 0.45 * @cos(lean)), if (up < 4) 1 + amount * 0.30 * 0.25 * @sin(sag) else 1, amount * 0.22 * 0.6 * @cos(bow));
            const dz = v3(amount * 0.35 * 0.2 * @cos(lean), 0, 1);
            const n = b.nrm.items[i * 3 ..][0..3];
            const normal = m.norm(m.add(m.add(m.scale(m.cross(dy, dz), n[0]), m.scale(m.cross(dz, dx), n[1])), m.scale(m.cross(dx, dy), n[2])));
            n.* = .{ normal.x, normal.y, normal.z };
        }
    }
    pub fn deinit(b: *Builder) void {
        b.pos.deinit();
        b.nrm.deinit();
        b.uv.deinit();
        b.col.deinit();
    }
    pub fn count(b: *const Builder) usize {
        return b.pos.items.len / 3;
    }
    pub fn mesh(b: *Builder) rl.Mesh {
        var out = std.mem.zeroes(rl.Mesh);
        out.vertexCount = @intCast(b.count());
        out.triangleCount = @divExact(out.vertexCount, 3);
        out.vertices = b.pos.items.ptr;
        out.normals = b.nrm.items.ptr;
        out.texcoords = b.uv.items.ptr;
        out.colors = b.col.items.ptr;
        rl.uploadMesh(&out, false);
        out.vertices = null;
        out.normals = null;
        out.texcoords = null;
        out.colors = null;
        b.deinit();
        b.* = .{};
        return out;
    }
};

test "both lobed halves face up when a leaf is laid on the ground" {
    var b = Builder{};
    defer b.deinit();
    b.oakLeaf(m.zero3, v3(1, 0, 0), v3(0, 0, -1), m.up3, rl.Color.white);
    try std.testing.expect(b.count() > 0);
    for (0..b.count()) |i| try std.testing.expect(b.nrm.items[3 * i + 1] > 0);
}

test "normals stay perpendicular to the bent surface at the footing and the roof" {
    var b = Builder{};
    defer b.deinit();
    const foot = v3(2, -1, 3);
    for ([_]f32{ 0.9, 8.7 }) |height| {
        const p = m.add(foot, v3(-2.2, height, 1.3));
        const first = b.count();
        b.tri(.{ p, m.add(p, v3(0.01, 0.004, 0.005)), m.add(p, v3(-0.003, 0.01, 0.008)) }, rl.Color.white);
        b.slump(first, foot, 0.8);
        const q = b.pos.items[first * 3 ..][0..9];
        const n = b.nrm.items[first * 3 ..][0..3];
        const normal = v3(n[0], n[1], n[2]);
        try std.testing.expectApproxEqAbs(@as(f32, 1), m.len(normal), 0.0001);
        for ([_]usize{ 3, 6 }) |i| {
            const tangent = m.norm(m.sub(v3(q[i], q[i + 1], q[i + 2]), v3(q[0], q[1], q[2])));
            try std.testing.expect(@abs(m.dot(normal, tangent)) < 0.001);
        }
    }
}

pub fn mixColor(a: rl.Color, b: rl.Color, t: f32) rl.Color {
    const f = struct {
        fn ch(x: u8, y: u8, k: f32) u8 {
            return @intFromFloat(m.clamp(m.lerp(@floatFromInt(x), @floatFromInt(y), k), 0, 255));
        }
    }.ch;
    return .{ .r = f(a.r, b.r, t), .g = f(a.g, b.g, t), .b = f(a.b, b.b, t), .a = f(a.a, b.a, t) };
}
/// `glow` is how much of the color light and shadow leave alone.
pub fn selfLit(c: u24, glow: f32) rl.Color {
    return lit(hex(c), glow);
}
pub fn lit(c: rl.Color, glow: f32) rl.Color {
    var out = c;
    out.a = @intFromFloat(255 * (1 - glow));
    return out;
}
pub fn hex(c: u24) rl.Color {
    return .{ .r = @intCast(c >> 16), .g = @intCast((c >> 8) & 255), .b = @intCast(c & 255), .a = 255 };
}

fn shadowCenter(focus: m.Vec3, light: m.Vec3, texel: f32) m.Vec3 {
    const x = m.norm(m.cross(v3(0, 0, -1), light));
    const y = m.cross(light, x);
    var center = focus;
    for ([_]m.Vec3{ x, y }) |axis| {
        const at = m.dot(focus, axis);
        center = m.mad(center, axis, @round(at / texel) * texel - at);
    }
    return center;
}

test "moving over a slope advances the light projection by whole texels" {
    const texel = near_box / @as(f32, near_res);
    for (@import("plate.zig").all) |plate| {
        const light = plate.light();
        const across = m.norm(m.cross(v3(0, 0, -1), light));
        for ([_]m.Vec3{ v3(3.28, 1.42, -8.13), v3(28.55, -0.35, -329.1) }) |point| {
            const center = shadowCenter(point, light, texel);
            try std.testing.expect(m.len(m.sub(center, point)) < texel);
            for ([_]m.Vec3{ across, m.cross(light, across) }) |axis| {
                const pixel = m.dot(center, axis) / texel;
                try std.testing.expectApproxEqAbs(@round(pixel), pixel, 0.005);
            }
        }
    }
}

const DepthMap = struct {
    target: rl.RenderTexture2D,
    vp: rl.Matrix,

    fn init(res: i32) DepthMap {
        const fbo = rl.gl.rlLoadFramebuffer();
        const depth = rl.gl.rlLoadTextureDepth(res, res, false);
        rl.gl.rlFramebufferAttach(fbo, depth, 100, 100, 0);
        if (!rl.gl.rlFramebufferComplete(fbo)) @panic("incomplete shadow map");
        const fmt = rl.PixelFormat.uncompressed_grayscale;
        return .{
            .target = .{
                .id = @intCast(fbo),
                .texture = .{ .id = 0, .width = res, .height = res, .mipmaps = 1, .format = fmt },
                .depth = .{ .id = @intCast(depth), .width = res, .height = res, .mipmaps = 1, .format = fmt },
            },
            .vp = rl.math.matrixIdentity(),
        };
    }
    fn begin(s: *DepthMap, light: m.Vec3, focus: m.Vec3, span: f32) void {
        const texel = span / @as(f32, @floatFromInt(s.target.depth.width));
        const at = shadowCenter(focus, light, texel);
        const back = span + 20;
        rl.gl.rlSetClipPlanes(1, 2 * back);
        rl.beginTextureMode(s.target);
        rl.clearBackground(rl.Color.white);
        rl.beginMode3D(.{ .position = m.mad(at, light, back), .target = at, .up = v3(0, 0, -1), .fovy = span, .projection = .orthographic });
        s.vp = rl.math.matrixMultiply(rl.gl.rlGetMatrixModelview(), rl.gl.rlGetMatrixProjection());
    }
    fn end(_: *DepthMap) void {
        rl.endMode3D();
        rl.endTextureMode();
        rl.gl.rlSetClipPlanes(clip_near, clip_far);
    }
};
/// Yards within which a tree shows its full outline.
const near_trees = 75.0;
const clip_near = 0.15;
const clip_far = 1400;

const Uniform = enum { inked, hem, edges, putt, lightDir, mist, level, lamps, lampCount, indoor, eye, time, breeze, mode, extent, farVP, nearVP, fieldA, fieldB, farShadow, nearShadow };

const DepthUniform = enum { hem, edges, time, breeze };
const SkyUniform = enum { time, fwd, rightS, upS, resolution };
const FinishUniform = enum { time, onPaper, resolution, haloCount, halos };

fn locations(comptime U: type, shader: rl.Shader) std.EnumArray(U, i32) {
    var result: std.EnumArray(U, i32) = undefined;
    for (std.enums.values(U)) |u| result.set(u, rl.getShaderLocation(shader, @tagName(u)));
    return result;
}

pub const Unit = enum { ball, tube, taper, cone, block, ring, horn, stub, oak_leaf, hood, neck, coat, bill, feather, shawl, boot, leaf, mantle, upper_sleeve, sleeve, gaiter, glove, left_glove, right_glove, breast, crown, pennant, wood, iron, putter, strap, satchel, badger, hare, flat_cap, long_ear, greatcoat, pea_coat, cuff };

const shape = struct {
    fn club(b: *Builder, unit: Unit) void {
        const steel = hex(0xb6aca2);
        const nickel = hex(0x807780);
        const brass = hex(0xc58d51);
        const sole = hex(0x524255);
        const heart = hex(0x933d30);
        const P = struct { f32, f32, rl.Color };
        const profile: []const P = switch (unit) {
            .wood => &.{
                .{ -28, -30, brass },       .{ -14, -46, sole }, .{ 72, -48, brass },        .{ 118, -31, hex(0x612c32) },
                .{ 138, 1, hex(0xac5235) }, .{ 116, 36, heart }, .{ 63, 58, hex(0x753432) }, .{ 0, 52, brass },
                .{ -16, 37, steel },
            },
            .iron => &.{
                .{ -26, -39, nickel }, .{ -14, -49, sole }, .{ 26, -47, nickel }, .{ 37, -32, brass },
                .{ 32, -12, sole },    .{ 22, -8, nickel }, .{ 34, 43, steel },   .{ 16, 49, steel },
            },
            .putter => &.{
                .{ -25, -41, brass }, .{ -16, -48, sole }, .{ 52, -48, brass }, .{ 59, -35, nickel },
                .{ 54, -16, sole },   .{ 21, -9, brass },  .{ 18, 17, steel },  .{ -25, 17, brass },
            },
            else => unreachable,
        };
        const Section = struct { f32, f32, f32 };
        const stations: []const Section = switch (unit) {
            .wood => &.{ .{ -58, 0.35, 0.48 }, .{ -45, 0.59, 0.68 }, .{ -30, 0.76, 0.86 }, .{ 15, 1, 1 }, .{ 85, 0.94, 0.98 }, .{ 124, 0.73, 0.82 }, .{ 143, 0.33, 0.45 } },
            .iron => &.{ .{ -24, 0.75, 0.52 }, .{ 0, 0.90, 0.69 }, .{ 38, 0.95, 0.81 }, .{ 94, 1, 1 }, .{ 118, 1, 1.04 }, .{ 135, 0.94, 1 }, .{ 148, 0.76, 0.84 } },
            .putter => &.{ .{ -51, 0.70, 0.80 }, .{ -38, 1, 1 }, .{ -8, 1, 1 }, .{ 97, 1, 1 }, .{ 123, 1, 1 }, .{ 137, 0.70, 0.80 } },
            else => unreachable,
        };
        var last: [9]m.Vec3 = undefined;
        for (stations, 0..) |station, i| {
            const reach, const width, const height = station;
            const lift = if (unit == .iron) -43 * (1 - height) else 0;
            var next: [9]m.Vec3 = undefined;
            for (profile, 0..) |p, j| next[j] = m.scale(v3(p[0] * width, p[1] * height + lift, -reach), 0.001);
            const center = m.scale(v3(0, lift - 10, -reach), 0.001);
            for (profile, 0..) |p, j| {
                const k = (j + 1) % profile.len;
                const dye = switch (unit) {
                    .putter => if (j == profile.len - 1 and i == 3) nickel else if (j == 1 and i != 3) brass else p[2],
                    .wood => if (i == 4 and (j == 1 or j == 5)) brass else if (j == profile.len - 1 and i != 4) heart else p[2],
                    .iron => if (j == 5 and i > 2 and i < 6) sole else if (j == 1 and i == 4) brass else p[2],
                    else => unreachable,
                };
                if (i == 0) b.tri(.{ center, next[j], next[k] }, nickel) else b.quad(.{ last[j], next[j], next[k], last[k] }, dye);
                if (i + 1 == stations.len) b.tri(.{ center, next[k], next[j] }, if (unit == .wood) heart else nickel);
            }
            last = next;
        }
        if (unit == .putter) b.box(v3(0, 0.017, -0.045), v3(0.018, 0.0015, 0.005), 0, sole);
    }

    const pennant_length = glsl.pennant_length;
    fn pennant(b: *Builder) void {
        b.role = .pennant;
        const steps = 32;
        const rows = 8;
        var last: [rows + 1]m.Vec3 = undefined;
        for (0..steps + 1) |i| {
            const u = @as(f32, @floatFromInt(i)) / steps;
            const seam = @max(0, 2 * u - 1);
            const top = v3(pennant_length * u, -0.036 - 0.12 * u, 0);
            const notch = v3(pennant_length * u - 0.65 * seam, -0.34, 0);
            const bottom = v3(pennant_length * u - 0.25 * seam, -0.68 + 0.14 * u, 0);
            var next: @TypeOf(last) = undefined;
            for (&next, 0..) |*p, j| {
                const v = @as(f32, @floatFromInt(j)) / (rows / 2);
                p.* = if (v < 1) m.mix(top, notch, v) else m.mix(notch, bottom, v - 1);
            }
            if (i > 0) for (0..rows) |j| {
                const c = if (i < 3) hex(0xb5a0bc) else rl.Color.white;
                b.quad(.{ last[j], last[j + 1], next[j + 1], next[j] }, c);
                b.quad(.{ last[j], next[j], next[j + 1], last[j + 1] }, c);
            };
            last = next;
        }
    }
    fn round(a: f32) [2]f32 {
        return .{ @cos(a * std.math.tau), @sin(a * std.math.tau) };
    }
    fn ring(u: f32, v: f32) m.Vec3 {
        const a = round(u);
        const c = round(v);
        const r = 1 + 0.14 * c[0];
        return v3(a[0] * r, a[1] * r, 0.14 * c[1]);
    }
};

test "each club head has a closed surface with consistent winding" {
    for ([_]Unit{ .wood, .iron, .putter }) |unit| {
        var b = Builder{};
        defer b.deinit();
        shape.club(&b, unit);
        const vertices = std.mem.bytesAsSlice([3]f32, std.mem.sliceAsBytes(b.pos.items));
        try std.testing.expect(vertices.len > 0);
        for (vertices, 0..) |a, i| {
            const end = vertices[i - i % 3 + (i + 1) % 3];
            try std.testing.expect(!std.meta.eql(a, end));
            var pairs: usize = 0;
            for (vertices, 0..) |other, j| {
                if (!std.meta.eql(other, end)) continue;
                if (std.meta.eql(vertices[j - j % 3 + (j + 1) % 3], a)) pairs += 1;
            }
            try std.testing.expectEqual(@as(usize, 1), pairs);
        }
    }
}

test "both sides of the pennant share a fly edge and face opposite directions" {
    var b = Builder{};
    defer b.deinit();
    shape.pennant(&b);
    try std.testing.expect(b.count() > 0);
    var i: usize = 0;
    while (i < b.count()) : (i += 12) {
        for (0..6) |j| {
            const a = (i + j) * 3;
            const d = (i + 6 + (6 - j) % 6) * 3;
            try std.testing.expectEqualSlices(f32, b.pos.items[a..][0..3], b.pos.items[d..][0..3]);
            try std.testing.expect(b.nrm.items[a + 2] > 0 and b.nrm.items[d + 2] < 0);
        }
    }
}

/// Where the scene is drawn before it is finished. The color's alpha marks what gets an outline.
const Canvas = struct {
    target: rl.RenderTexture2D,

    fn init(w: i32, h: i32) Canvas {
        const fbo = rl.gl.rlLoadFramebuffer();
        const fmt = rl.PixelFormat.uncompressed_r8g8b8a8;
        const color = rl.gl.rlLoadTexture(null, w, h, @intFromEnum(fmt), 1);
        const depth = rl.gl.rlLoadTextureDepth(w, h, false);
        rl.gl.rlFramebufferAttach(fbo, color, 0, 100, 0);
        rl.gl.rlFramebufferAttach(fbo, depth, 100, 100, 0);
        if (!rl.gl.rlFramebufferComplete(fbo)) @panic("incomplete canvas");
        const texture = rl.Texture2D{ .id = @intCast(color), .width = w, .height = h, .mipmaps = 1, .format = fmt };
        rl.setTextureFilter(texture, .bilinear);
        rl.setTextureWrap(texture, .clamp);
        var under = texture;
        under.id = @intCast(depth);
        return .{ .target = .{ .id = @intCast(fbo), .texture = texture, .depth = under } };
    }
    fn deinit(c: Canvas) void {
        rl.unloadRenderTexture(c.target);
    }
};

const Frustum = struct {
    const Plane = struct { normal: m.Vec3, offset: f32 };
    sides: [4]Plane,

    fn from(vp: rl.Matrix) Frustum {
        var view: Frustum = undefined;
        const w = v3(vp.m3, vp.m7, vp.m11);
        for ([_]m.Vec3{ v3(vp.m0, vp.m4, vp.m8), v3(vp.m1, vp.m5, vp.m9) }, 0..) |axis, i| {
            const shift = if (i == 0) vp.m12 else vp.m13;
            for ([_]f32{ -1, 1 }, 0..) |sign, j| {
                const n = m.mad(w, axis, sign);
                const length = m.len(n);
                view.sides[2 * i + j] = .{ .normal = m.scale(n, 1 / length), .offset = (vp.m15 + sign * shift) / length };
            }
        }
        return view;
    }

    fn intersects(view: Frustum, center: m.Vec3, radius: f32) bool {
        for (view.sides) |p| if (m.dot(p.normal, center) + p.offset < -radius) return false;
        return true;
    }
};

test "culling keeps objects crossing the camera or shadow edges" {
    const light = Frustum.from(rl.math.matrixOrtho(1, 5, -2, 2, 1, 100));
    try std.testing.expect(light.intersects(v3(0.5, 0, -10), 0.6));
    try std.testing.expect(!light.intersects(v3(0, 0, -10), 0.6));
    const projection = rl.math.matrixFrustum(-2, 2, -1, 1, 1, 100);
    const camera = rl.math.matrixLookAt(v3(10, 2, 5), v3(20, 2, 5), m.up3);
    const turned = Frustum.from(rl.math.matrixMultiply(camera, projection));
    try std.testing.expect(turned.intersects(v3(20, 2, 5), 1));
    try std.testing.expect(!turned.intersects(v3(0, 2, 5), 1));
    const lens = Frustum.from(projection);
    try std.testing.expect(lens.intersects(v3(22, 0, -10), 1));
    try std.testing.expect(!lens.intersects(v3(0, 12, -10), 1));
    try std.testing.expect(!lens.intersects(v3(0, 0, 10), 1));
}

pub const Renderer = struct {
    view: Frustum = undefined,
    scene: rl.Shader,
    depth: rl.Shader,
    sky: rl.Shader,
    finish: rl.Shader,
    canvas: ?Canvas = null,
    light: m.Vec3 = m.up3,
    halos: [glsl.max_lamps][4]f32 = undefined,
    halo_count: i32 = 0,
    loc: std.EnumArray(Uniform, i32),
    mat: rl.Material,
    depth_mat: rl.Material,
    depth_loc: std.EnumArray(DepthUniform, i32),
    sky_loc: std.EnumArray(SkyUniform, i32),
    finish_loc: std.EnumArray(FinishUniform, i32),
    far: DepthMap,
    near: DepthMap,
    units: std.EnumArray(Unit, rl.Mesh),
    casting: bool = false,
    time: f32 = 0,

    fn unitMesh(unit: Unit) rl.Mesh {
        const white = rl.Color.white;
        var b = Builder{};
        switch (unit) {
            .ball => b.blob(m.zero3, v3(1, 1, 1), 9, 0, 0, white, white),
            .tube => b.cone(m.zero3, m.up3, 1, 1, 16, white, white),
            .taper => b.cone(m.zero3, m.up3, 1, 0.62, 16, white, white),
            .cone => b.cone(m.zero3, m.up3, 1, 0, 14, white, white),
            .block => b.box(m.zero3, v3(1, 1, 1), 0, white),
            .oak_leaf => b.oakLeaf(m.zero3, v3(1, 0, 0), m.up3, v3(0, 0, 1), white),
            .wood, .iron, .putter => shape.club(&b, unit),
            .pennant => shape.pennant(&b),
            .badger, .hare, .flat_cap, .long_ear, .greatcoat, .pea_coat, .cuff => return @import("tailoring.zig").mesh(unit),
            .ring => b.sheet(32, 10, shape.ring, white),
            .horn, .stub, .hood, .neck, .coat, .bill, .feather, .shawl, .boot, .leaf, .mantle, .upper_sleeve, .sleeve, .gaiter, .glove, .left_glove, .right_glove, .breast, .crown, .strap, .satchel => return @import("tailoring.zig").mesh(unit),
        }
        return b.mesh();
    }

    fn requireShader(vs: [:0]const u8, fs: [:0]const u8, comptime name: []const u8) rl.Shader {
        const program = rl.loadShaderFromMemory(vs, fs) catch @panic(name);
        if (program.id == rl.gl.rlGetShaderIdDefault()) @panic(name);
        return program;
    }

    pub fn init() Renderer {
        const scene = requireShader(glsl.scene_vs, glsl.scene_fs, "scene shader");
        const depth = requireShader(glsl.depth_vs, glsl.depth_fs, "depth shader");
        const sky = requireShader(glsl.sky_vs, glsl.sky_fs, "sky shader");
        const finish = requireShader(glsl.sky_vs, glsl.finish_fs, "finish shader");
        var r = Renderer{
            .scene = scene,
            .depth = depth,
            .depth_loc = locations(DepthUniform, depth),
            .sky_loc = locations(SkyUniform, sky),
            .finish_loc = locations(FinishUniform, finish),
            .sky = sky,
            .finish = finish,
            .loc = locations(Uniform, scene),
            .mat = rl.loadMaterialDefault() catch @panic("material"),
            .depth_mat = rl.loadMaterialDefault() catch @panic("material"),
            .far = DepthMap.init(far_res),
            .near = DepthMap.init(near_res),
            .units = undefined,
        };
        r.mat.shader = scene;
        r.depth_mat.shader = depth;
        inline for (.{ .{ Uniform.fieldA, slot.field_a }, .{ Uniform.fieldB, slot.field_b }, .{ Uniform.farShadow, slot.far }, .{ Uniform.nearShadow, slot.near } }) |pair| {
            const s: i32 = pair[1];
            rl.setShaderValue(scene, r.loc.get(pair[0]), &s, .int);
        }
        inline for (.{ .{ "colors", slot.colors }, .{ "depths", slot.depths } }) |pair| {
            const s: i32 = pair[1];
            rl.setShaderValue(finish, rl.getShaderLocation(finish, pair[0]), &s, .int);
        }
        rl.setShaderValue(finish, rl.getShaderLocation(finish, "clip"), &[2]f32{ clip_near, clip_far }, .vec2);
        for (std.enums.values(Unit)) |unit| r.units.set(unit, unitMesh(unit));
        rl.gl.rlSetClipPlanes(clip_near, clip_far);
        return r;
    }

    pub fn deinit(r: *Renderer) void {
        if (r.canvas) |c| c.deinit();
        rl.unloadRenderTexture(r.near.target);
        rl.unloadRenderTexture(r.far.target);
        for (r.units.values) |mesh| rl.unloadMesh(mesh);
        rl.unloadMaterial(r.mat);
        rl.unloadMaterial(r.depth_mat);
        rl.unloadShader(r.sky);
        rl.unloadShader(r.finish);
    }

    /// Renders everything that never moves into the hole-wide shadow map.
    pub fn castStatic(r: *Renderer, stage: *const Stage) void {
        rl.setShaderValue(r.depth, r.depth_loc.get(.time), &@as(f32, 0), .float);
        const wide = @max(stage.extent[2], stage.extent[3]) * 1.15;
        r.light = stage.plate.light();
        rl.setShaderValue(r.depth, r.depth_loc.get(.breeze), &m.zero3, .vec3);
        r.far.begin(r.light, v3(stage.extent[0] + stage.extent[2] / 2, 0, stage.extent[1] + stage.extent[3] / 2), wide);
        r.casting = true;
        stage.drawScenery(r, null);
        r.casting = false;
        r.far.end();

        const inks = stage.plate.inks();
        const orb = stage.plate.orbDir();
        const sky = [4]f32{ stage.plate.ridge_height, stage.plate.cloud_cover, stage.plate.cloud_shear, stage.horizon };
        rl.setShaderValue(r.sky, rl.getShaderLocation(r.sky, "weather"), &sky, .vec4);
        for ([_]rl.Shader{ r.scene, r.sky }) |sh| {
            rl.setShaderValue(sh, rl.getShaderLocation(sh, "orbDir"), &orb, .vec3);
            rl.setShaderValue(sh, rl.getShaderLocation(sh, "orbSize"), &stage.plate.orb_size, .float);
        }
        for ([_]rl.Shader{ r.scene, r.sky, r.finish }) |sh| {
            rl.setShaderValueV(sh, rl.getShaderLocation(sh, "inks"), &inks, .vec3, inks.len);
        }
        rl.setShaderValue(r.scene, r.loc.get(.lightDir), &r.light, .vec3);
        rl.setShaderValue(r.scene, r.loc.get(.mist), &stage.plate.mist, .float);
        rl.setShaderValue(r.scene, r.loc.get(.level), &stage.level, .float);
        const count: i32 = @intCast(stage.lamps.len);
        rl.setShaderValue(r.scene, r.loc.get(.indoor), &@as(i32, @intFromBool(stage.indoor)), .int);
        rl.setShaderValue(r.scene, r.loc.get(.lampCount), &count, .int);
        if (count > 0) rl.setShaderValueV(r.scene, r.loc.get(.lamps), &stage.lamps.buffer, .vec4, count);
        rl.setShaderValue(r.scene, r.loc.get(.extent), &stage.extent, .vec4);
        rl.setShaderValueMatrix(r.scene, r.loc.get(.farVP), r.far.vp);
    }
    pub fn beginCast(r: *Renderer, focus: m.Vec3, time: f32, breeze: m.Vec3) void {
        r.time = time;
        rl.setShaderValue(r.depth, r.depth_loc.get(.breeze), &breeze, .vec3);
        rl.setShaderValue(r.depth, r.depth_loc.get(.time), &time, .float);
        r.near.begin(r.light, focus, near_box);
        r.view = Frustum.from(r.near.vp);
        r.casting = true;
    }
    pub fn endCast(r: *Renderer) void {
        r.casting = false;
        r.near.end();
    }

    /// Opens the canvas. Everything until `end` is drawn on it, and `develop` puts it on screen.
    pub fn begin(r: *Renderer, cam: rl.Camera3D, stage: *const Stage, time: f32, breeze: m.Vec3) void {
        r.time = time;
        const w: i32 = @intFromFloat(@as(f32, @floatFromInt(rl.getRenderWidth())) * oversize);
        const h: i32 = @intFromFloat(@as(f32, @floatFromInt(rl.getRenderHeight())) * oversize);
        if (r.canvas) |c| if (c.target.texture.width != w or c.target.texture.height != h) {
            c.deinit();
            r.canvas = null;
        };
        if (r.canvas == null) r.canvas = Canvas.init(w, h);
        rl.setShaderValue(r.scene, r.loc.get(.time), &time, .float);
        rl.setShaderValue(r.sky, r.sky_loc.get(.time), &time, .float);
        rl.setShaderValue(r.finish, r.finish_loc.get(.time), &time, .float);
        r.placeHalos(cam, stage);
        rl.beginTextureMode(r.canvas.?.target);
        rl.clearBackground(rl.Color.blank);
        rl.gl.rlDisableColorBlend();
        rl.beginMode3D(cam);
        r.view = Frustum.from(rl.math.matrixMultiply(rl.gl.rlGetMatrixModelview(), rl.gl.rlGetMatrixProjection()));
        for ([_]struct { i32, c_uint }{
            .{ slot.field_a, stage.field_a.id },
            .{ slot.field_b, stage.field_b.id },
            .{ slot.far, r.far.target.depth.id },
            .{ slot.near, r.near.target.depth.id },
        }) |bind| {
            rl.gl.rlActiveTextureSlot(bind[0]);
            rl.gl.rlEnableTexture(bind[1]);
        }
        rl.gl.rlActiveTextureSlot(0);
        rl.setShaderValue(r.scene, r.loc.get(.eye), &cam.position, .vec3);
        rl.setShaderValue(r.scene, r.loc.get(.breeze), &breeze, .vec3);
        rl.setShaderValueMatrix(r.scene, r.loc.get(.nearVP), r.near.vp);
    }
    /// Coincident endpoints leave the green clear.
    pub fn readGreen(r: *Renderer, start: ?m.Vec3, pin: m.Vec3) void {
        const p = start orelse pin;
        const limits = [4]f32{ p.x, p.z, pin.x, pin.z };
        rl.setShaderValue(r.scene, r.loc.get(.putt), &limits, .vec4);
    }
    pub fn end(r: *Renderer, cam: rl.Camera3D) void {
        rl.endMode3D();
        const target = r.canvas.?.target.texture;
        rl.gl.rlEnableDepthTest();
        r.drawSky(cam, .{ @floatFromInt(target.width), @floatFromInt(target.height) });
        rl.gl.rlDisableDepthTest();
        rl.gl.rlEnableColorBlend();
        rl.endTextureMode();
    }

    pub fn develop(r: *Renderer, title: bool) void {
        const c = r.canvas.?.target;
        const res = [2]f32{ @floatFromInt(rl.getRenderWidth()), @floatFromInt(rl.getRenderHeight()) };
        const sh = r.finish;
        const paper: i32 = @intFromBool(title);
        rl.setShaderValue(sh, r.finish_loc.get(.onPaper), &paper, .int);
        rl.setShaderValue(sh, r.finish_loc.get(.resolution), &res, .vec2);
        rl.setShaderValue(sh, r.finish_loc.get(.haloCount), &r.halo_count, .int);
        if (r.halo_count > 0) rl.setShaderValueV(sh, r.finish_loc.get(.halos), &r.halos, .vec4, r.halo_count);
        for ([_]struct { i32, c_uint }{ .{ slot.colors, c.texture.id }, .{ slot.depths, c.depth.id } }) |bind| {
            rl.gl.rlActiveTextureSlot(bind[0]);
            rl.gl.rlEnableTexture(bind[1]);
        }
        rl.gl.rlActiveTextureSlot(0);
        rl.beginShaderMode(sh);
        rl.drawRectangle(0, 0, rl.getScreenWidth(), rl.getScreenHeight(), rl.Color.white);
        rl.endShaderMode();
    }

    fn placeHalos(r: *Renderer, cam: rl.Camera3D, stage: *const Stage) void {
        const f = m.norm(m.sub(cam.target, cam.position));
        const tall: f32 = @floatFromInt(rl.getRenderHeight());
        const scale = tall / @as(f32, @floatFromInt(rl.getScreenHeight()));
        r.halo_count = 0;
        if (stage.indoor) return;
        for (stage.lamps.constSlice()) |l| {
            const at = v3(l[0], l[1], l[2]);
            const far = m.dot(m.sub(at, cam.position), f);
            if (far < 1) continue;
            const s = rl.getWorldToScreen(at, cam);
            r.halos[@intCast(r.halo_count)] = .{ s.x * scale, tall - s.y * scale, far, l[3] };
            r.halo_count += 1;
        }
    }

    fn setMode(r: *Renderer, mode: Mode) void {
        const v: i32 = @intFromEnum(mode);
        rl.setShaderValue(r.scene, r.loc.get(.mode), &v, .int);
    }

    /// Local XZ offset, then XZ flare. The stride's deeper flare lifts the hem.
    pub fn setHem(r: *Renderer, value: [4]f32) void {
        const shader = if (r.casting) r.depth else r.scene;
        rl.setShaderValue(shader, if (r.casting) r.depth_loc.get(.hem) else r.loc.get(.hem), &value, .vec4);
    }

    pub fn scarf(r: *Renderer, edges: *const @import("drape.zig").Edges, tint: rl.Color) void {
        const shader = if (r.casting) r.depth else r.scene;
        const loc = if (r.casting) r.depth_loc.get(.edges) else r.loc.get(.edges);
        rl.setShaderValueV(shader, loc, edges, .vec3, edges.len * 2);
        r.draw(r.units.get(.shawl), rl.math.matrixIdentity(), tint);
    }

    /// Whether what follows gets a line drawn round it.
    pub fn ink(r: *Renderer, on: bool) void {
        const v: f32 = if (on) 1 else 0;
        rl.setShaderValue(r.scene, r.loc.get(.inked), &v, .float);
    }

    pub fn visible(r: *const Renderer, center: m.Vec3, radius: f32) bool {
        return r.view.intersects(center, radius);
    }

    pub fn draw(r: *Renderer, mesh: rl.Mesh, at: rl.Matrix, tint: rl.Color) void {
        var mat = if (r.casting) r.depth_mat else r.mat;
        mat.maps[0].color = tint;
        rl.drawMesh(mesh, mat, at);
    }
    /// A unit mesh stretched along three axes.
    pub fn part(r: *Renderer, unit: Unit, at: m.Vec3, x: m.Vec3, y: m.Vec3, z: m.Vec3, tint: rl.Color) void {
        r.draw(r.units.get(unit), basis(at, x, y, z), tint);
    }
    /// A `tube`, `taper` or `cone` run from `a` to `b`.
    pub fn span(r: *Renderer, unit: Unit, a: m.Vec3, b: m.Vec3, radius: f32, tint: rl.Color) void {
        const along = m.sub(b, a);
        const axis = m.norm(along);
        const u = m.norm(m.cross(axis, if (@abs(axis.y) < 0.9) m.up3 else v3(1, 0, 0)));
        r.part(unit, a, m.scale(u, radius), along, m.scale(m.cross(u, axis), radius), tint);
    }
    pub fn ball(r: *Renderer, at: m.Vec3, radius: f32, tint: rl.Color) void {
        r.part(.ball, at, v3(radius, 0, 0), v3(0, radius, 0), v3(0, 0, radius), tint);
    }
    pub fn limb(r: *Renderer, a: m.Vec3, b: m.Vec3, radius: f32, tint: rl.Color) void {
        r.span(.tube, a, b, radius, tint);
    }

    fn drawSky(r: *Renderer, cam: rl.Camera3D, res: [2]f32) void {
        const f = m.norm(m.sub(cam.target, cam.position));
        const right = m.rightOf(f);
        const tan = @tan(m.radians(cam.fovy) / 2);
        const rs = m.scale(right, tan * res[0] / res[1]);
        const us = m.scale(m.cross(right, f), tan);
        const sh = r.sky;
        rl.setShaderValue(sh, r.sky_loc.get(.fwd), &f, .vec3);
        rl.setShaderValue(sh, r.sky_loc.get(.rightS), &rs, .vec3);
        rl.setShaderValue(sh, r.sky_loc.get(.upS), &us, .vec3);
        rl.setShaderValue(sh, r.sky_loc.get(.resolution), &res, .vec2);
        rl.beginShaderMode(sh);
        rl.drawRectangle(0, 0, @intFromFloat(res[0]), @intFromFloat(res[1]), rl.Color.white);
        rl.endShaderMode();
    }
};

pub fn basis(at: m.Vec3, x: m.Vec3, y: m.Vec3, z: m.Vec3) rl.Matrix {
    return .{
        .m0 = x.x,
        .m4 = y.x,
        .m8 = z.x,
        .m12 = at.x,
        .m1 = x.y,
        .m5 = y.y,
        .m9 = z.y,
        .m13 = at.y,
        .m2 = x.z,
        .m6 = y.z,
        .m10 = z.z,
        .m14 = at.z,
        .m3 = 0,
        .m7 = 0,
        .m11 = 0,
        .m15 = 1,
    };
}

pub const Instance = struct { mesh: usize, at: rl.Matrix, pos: m.Vec3, reach: f32, tint: rl.Color };
pub const Lamps = std.BoundedArray([4]f32, glsl.max_lamps);

/// GPU side of one `Ground`.
pub const Stage = struct {
    land: []Tile,
    water: ?rl.Mesh,
    tufts: ?rl.Mesh,
    props: rl.Mesh,
    trees: []Instance,
    tree_meshes: []const rl.Mesh,
    field_a: rl.Texture2D,
    field_b: rl.Texture2D,
    map: ?rl.Texture2D,
    extent: [4]f32,
    plate: *const Plate,
    horizon: f32,
    level: f32,
    lamps: Lamps,
    indoor: bool,

    pub fn init(g: *const ground.Ground, tufts: ?rl.Mesh, props: rl.Mesh, trees: []Instance, tree_meshes: []const rl.Mesh, lamps: Lamps) Stage {
        return .{
            .plate = g.layout.plate,
            .horizon = @as(f32, @floatFromInt(g.layout.seed % 997)) * 0.721,
            .level = g.layout.water_y,
            .lamps = lamps,
            .indoor = g.layout.indoor,
            .land = if (g.layout.indoor) &.{} else landMesh(g),
            .water = if (g.layout.water.len > 0) waterMesh(g) else null,
            .tufts = tufts,
            .props = props,
            .trees = trees,
            .tree_meshes = tree_meshes,
            .field_a = fields(g, .{ .fairway, .green, .bunker, .water }),
            .field_b = fields(g, .{ .path, .bounds, .tee, null }),
            .map = if (g.layout.par > 0) mapTexture(g) else null,
            .extent = .{ g.x0, g.z0, @floatFromInt(g.w), @floatFromInt(g.d) },
        };
    }
    pub fn deinit(s: *Stage) void {
        for (s.land) |tile| rl.unloadMesh(tile.mesh);
        alloc.free(s.land);
        if (s.water) |w| rl.unloadMesh(w);
        if (s.tufts) |mesh| rl.unloadMesh(mesh);
        rl.unloadMesh(s.props);
        alloc.free(s.trees);
        rl.unloadTexture(s.field_a);
        rl.unloadTexture(s.field_b);
        if (s.map) |map| rl.unloadTexture(map);
    }
    pub fn draw(s: *const Stage, r: *Renderer, cam: rl.Camera3D) void {
        const id = rl.math.matrixIdentity();
        r.setMode(.ground);
        for (s.land) |tile| if (r.visible(tile.center, tile.radius)) r.draw(tile.mesh, id, rl.Color.white);
        r.setMode(.props);
        rl.gl.rlDisableBackfaceCulling();
        if (s.tufts) |mesh| r.draw(mesh, id, rl.Color.white);
        rl.gl.rlEnableBackfaceCulling();
        s.drawScenery(r, cam);
    }
    pub fn drawWater(s: *const Stage, r: *Renderer) void {
        const w = s.water orelse return;
        r.setMode(.water);
        r.draw(w, rl.math.matrixIdentity(), rl.Color.white);
        r.setMode(.props);
    }
    fn drawScenery(s: *const Stage, r: *Renderer, cam: ?rl.Camera3D) void {
        rl.gl.rlDisableBackfaceCulling();
        defer rl.gl.rlEnableBackfaceCulling();
        r.draw(s.props, rl.math.matrixIdentity(), rl.Color.white);
        for (s.trees) |t| {
            var level: usize = 1;
            if (cam) |c| {
                if (!r.visible(t.pos, t.reach)) continue;
                const to = m.sub(t.pos, c.position);
                if (m.dot(to, to) < near_trees * near_trees) level = 0;
            }
            r.draw(s.tree_meshes[level * s.tree_meshes.len / 2 + t.mesh], t.at, t.tint);
        }
    }
};

const land_tolerance = 0.005;
fn landPatch(b: *Builder, p: [4]m.Vec3, n: [4]m.Vec3) void {
    const error_at_center = @abs((p[0].y - p[1].y) + (p[2].y - p[3].y)) * 0.25;
    if (error_at_center <= land_tolerance) {
        for ([_]usize{ 0, 1, 2, 0, 2, 3 }) |k| b.vert(p[k], n[k], rl.Color.white, 0);
        return;
    }
    var edges: [4]m.Vec3 = undefined;
    var normals: [4]m.Vec3 = undefined;
    for (0..4) |i| {
        edges[i] = m.mix(p[i], p[(i + 1) % 4], 0.5);
        normals[i] = m.mix(n[i], n[(i + 1) % 4], 0.5);
    }
    const mid = m.mix(edges[0], edges[2], 0.5);
    const up = m.mix(normals[0], normals[2], 0.5);
    for (0..4) |i| {
        const prev = (i + 3) % 4;
        landPatch(b, .{ p[i], edges[i], mid, edges[prev] }, .{ n[i], normals[i], up, normals[prev] });
    }
}

const Tile = struct { mesh: rl.Mesh, center: m.Vec3, radius: f32 };

fn landMesh(g: *const ground.Ground) []Tile {
    const side = 32;
    const nx = std.math.divCeil(usize, g.w - 1, side) catch unreachable;
    const nz = std.math.divCeil(usize, g.d - 1, side) catch unreachable;
    const tiles = alloc.alloc(Tile, nx * nz) catch @panic("OOM");
    const normals = alloc.alloc(m.Vec3, g.w * g.d) catch @panic("OOM");
    defer alloc.free(normals);
    for (0..g.d) |j| for (0..g.w) |i| {
        normals[j * g.w + i] = g.normal(g.x0 + @as(f32, @floatFromInt(i)), g.z0 + @as(f32, @floatFromInt(j)));
    };
    for (tiles, 0..) |*tile, index| {
        const x0 = index % nx * side;
        const z0 = index / nx * side;
        const x1 = @min(x0 + side, g.w - 1);
        const z1 = @min(z0 + side, g.d - 1);
        var b = Builder{};
        const vertices = 6 * (x1 - x0) * (z1 - z0);
        b.pos.ensureTotalCapacityPrecise(3 * vertices) catch @panic("OOM");
        b.nrm.ensureTotalCapacityPrecise(3 * vertices) catch @panic("OOM");
        b.uv.ensureTotalCapacityPrecise(2 * vertices) catch @panic("OOM");
        b.col.ensureTotalCapacityPrecise(4 * vertices) catch @panic("OOM");
        var low = std.math.inf(f32);
        var high = -std.math.inf(f32);
        for (z0..z1) |j| for (x0..x1) |i| {
            var p: [4]m.Vec3 = undefined;
            var n: [4]m.Vec3 = undefined;
            for ([_][2]usize{ .{ 0, 1 }, .{ 1, 1 }, .{ 1, 0 }, .{ 0, 0 } }, 0..) |o, k| {
                const x = g.x0 + @as(f32, @floatFromInt(i + o[0]));
                const z = g.z0 + @as(f32, @floatFromInt(j + o[1]));
                const at = (j + o[1]) * g.w + i + o[0];
                p[k] = v3(x, g.height[at], z);
                n[k] = normals[at];
                low = @min(low, p[k].y);
                high = @max(high, p[k].y);
            }
            landPatch(&b, p, n);
        };
        const start = v3(g.x0 + @as(f32, @floatFromInt(x0)), low, g.z0 + @as(f32, @floatFromInt(z0)));
        const half = m.scale(v3(@floatFromInt(x1 - x0), high - low, @floatFromInt(z1 - z0)), 0.5);
        tile.* = .{ .mesh = b.mesh(), .center = m.add(start, half), .radius = m.len(half) };
    }
    return tiles;
}

test "a drawn lip stays within the height tolerance of the bilinear ground" {
    var b = Builder{};
    defer b.deinit();
    for ([_]f32{ -0.67, 0.0, 0.10, 0.51 }) |rise| {
        const start = b.count();
        landPatch(&b, .{ v3(0, 0, 1), v3(1, rise, 1), v3(1, 0, 0), m.zero3 }, @splat(m.up3));
        var area: f32 = 0;
        var i = start;
        while (i < b.count()) : (i += 3) {
            const tri = b.pos.items[i * 3 ..][0..9];
            const a = v3(tri[0], tri[1], tri[2]);
            const c = v3(tri[6], tri[7], tri[8]);
            const d = v3(tri[3], tri[4], tri[5]);
            const top = m.cross(m.sub(d, a), m.sub(c, a)).y;
            try std.testing.expect(top > 0);
            area += top * 0.5;
            const center = m.mix(a, c, 0.5);
            try std.testing.expectApproxEqAbs(rise * center.x * center.z, center.y, land_tolerance);
        }
        try std.testing.expectApproxEqAbs(@as(f32, 1), area, 1e-6);
    }
}

fn waterMesh(g: *const ground.Ground) rl.Mesh {
    var b = Builder{};
    const x1 = g.x0 + @as(f32, @floatFromInt(g.w - 1));
    const z1 = g.z0 + @as(f32, @floatFromInt(g.d - 1));
    const y = g.layout.water_y;
    b.quad(.{ v3(g.x0, y, z1), v3(x1, y, z1), v3(x1, y, g.z0), v3(g.x0, y, g.z0) }, rl.Color.white);
    return b.mesh();
}

fn fields(g: *const ground.Ground, comptime c: [4]?ground.Channel) rl.Texture2D {
    const px = alloc.alloc([4]f32, g.w * g.d) catch @panic("OOM");
    defer alloc.free(px);
    for (px, 0..) |*p, i| inline for (c, 0..) |ch, k| {
        p[k] = if (ch) |channel| g.dist[@intFromEnum(channel)][i] else g.height[i];
    };
    const tex = rl.loadTextureFromImage(.{ .data = @ptrCast(px.ptr), .width = @intCast(g.w), .height = @intCast(g.d), .mipmaps = 1, .format = .uncompressed_r32g32b32a32 }) catch @panic("field texture");
    rl.setTextureFilter(tex, .bilinear);
    rl.setTextureWrap(tex, .clamp);
    return tex;
}

pub const MapCrop = struct {
    x: f32,
    z: f32,
    width: f32,
    height: f32,

    pub fn of(layout: *const ground.Layout) MapCrop {
        const lo, const hi = ground.boundsOf(layout.bounds);
        const pad = 7;
        return .{ .x = lo[0] - pad, .z = lo[1] - pad, .width = hi[0] - lo[0] + 2 * pad, .height = hi[1] - lo[1] + 2 * pad };
    }

    pub fn scale(c: MapCrop) f32 {
        return @min(172 / c.width, 350 / c.height);
    }

    pub fn project(c: MapCrop, q: m.Vec3, x: f32, y: f32, k: f32) [2]f32 {
        return .{ x + (q.x - c.x) * k, y + (q.z - c.z) * k };
    }
};

test "the course map keeps the tee, flag and every bend inside its border at one scale" {
    for (@import("courses.zig").holes) |layout| {
        const crop = MapCrop.of(layout);
        const k = crop.scale() * 0.76;
        const size = crop.project(v3(crop.x + crop.width, 0, crop.z + crop.height), 0, 0, k);
        const tee = crop.project(v3(layout.tee[0], 0, layout.tee[1]), 0, 0, k);
        const pin = crop.project(v3(layout.pin[0], 0, layout.pin[1]), 0, 0, k);
        try std.testing.expect(pin[1] > 18 and pin[0] + 12 < size[0]);
        try std.testing.expect(tee[1] + 5 < size[1] and tee[1] > pin[1]);
        try std.testing.expectApproxEqAbs((tee[1] - pin[1]) * crop.width / size[0], layout.tee[1] - layout.pin[1], 0.001);
        for (layout.bounds) |node| {
            const center = crop.project(v3(node.x, 0, node.z), 0, 0, k);
            for (center, size) |u, span| try std.testing.expect(@min(u, span - u) > node.r * k);
        }
    }
}

fn mapTexture(g: *const ground.Ground) rl.Texture2D {
    const crop = MapCrop.of(g.layout);
    const density = crop.scale() * oversize;
    const w: usize = @intFromFloat(@ceil(crop.width * density));
    const h: usize = @intFromFloat(@ceil(crop.height * density));
    const dx = crop.width / @as(f32, @floatFromInt(w));
    const dz = crop.height / @as(f32, @floatFromInt(h));
    const px = alloc.alloc(rl.Color, w * h) catch @panic("OOM");
    defer alloc.free(px);
    const p = g.layout.plate;
    const rim = mixColor(hex(p.deep), hex(p.paper), 0.44);
    const foam = mixColor(hex(p.water), hex(p.paper), 0.69);
    const bank = mixColor(hex(p.water), hex(p.paper), 0.25);
    const ripple = mixColor(hex(p.water), hex(p.paper), 0.39);
    const lip = mixColor(hex(p.sand), hex(p.bark), 0.43);
    const fringe = mixColor(hex(p.fairway), hex(p.rough), 0.21);
    for (0..h) |j| for (0..w) |i| {
        const x = crop.x + (@as(f32, @floatFromInt(i)) + 0.5) * dx;
        const z = crop.z + (@as(f32, @floatFromInt(j)) + 0.5) * dz;
        const border = g.edge(.bounds, x, z);
        if (border > 0) {
            px[j * w + i] = if (border < 1.2 * dx) rim else rl.Color.blank;
            continue;
        }
        px[j * w + i] = switch (g.surface(x, z)) {
            .water => blk: {
                const depth = g.layout.water_y - g.heightAt(x, z);
                if (depth < 0.72 * dx) break :blk foam;
                if (depth < 1.6) break :blk bank;
                const streak = @mod(z + 0.06 * x + 0.8 * @sin(0.4 * x), 6.4 * dx) < 1.45 * dx;
                break :blk if (streak and m.noise(x / (14 * dx), z / (5 * dx), g.layout.seed) > 0.11) ripple else hex(p.water);
            },
            .bunker => if (g.edge(.bunker, x, z) > -1.3 * dx) lip else hex(p.sand),
            .green => hex(p.green),
            .fringe => fringe,
            .fairway, .tee => hex(p.fairway),
            .path => hex(p.path),
            .rough => hex(p.rough),
            .deep => hex(p.deep),
        };
    };
    for (g.trees) |t| {
        if (g.out(t.base.x, t.base.z)) continue;
        const leaves = p.leaves[@intFromEnum(t.kind)];
        const crown = mixColor(hex(leaves[0]), hex(p.paper), if (t.kind == .pine) 0.53 else 0.11 + 0.07 * @sin(t.turn));
        const shadow = if (t.kind == .pine) hex(p.ink) else hex(leaves[1]);
        const u = (t.base.x - crop.x) / dx;
        const v = (t.base.z - crop.z) / dz;
        const r = @max(3.7, ground.Tree.form(t.kind).crown_r * t.size / dx);
        const lean = 0.19 * @sin(t.turn);
        const x0: usize = @intFromFloat(@max(0, u - 1.5 * r));
        const y0: usize = @intFromFloat(@max(0, v - 1.5 * r));
        const x1: usize = @min(w, @as(usize, @intFromFloat(@ceil(u + 1.5 * r))));
        const y1: usize = @min(h, @as(usize, @intFromFloat(@ceil(v + 1.5 * r))));
        for (y0..y1) |j| for (x0..x1) |i| {
            const y = (@as(f32, @floatFromInt(j)) + 0.5 - v) / r;
            const x = (@as(f32, @floatFromInt(i)) + 0.5 - u) / r + y * lean;
            const inside = switch (t.kind) {
                .pine => y < 0.89 and @abs(x) < 0.46 * (y + 1.4) - 0.13 * @abs(y),
                .birch => x * x + 0.66 * y * y < 0.87,
                .oak => x * x + y * y + 0.52 * @abs(x * y) < 1.15 + 0.20 * y * (1 - 4 * x * x),
            };
            if (inside and px[j * w + i].a != 0) px[j * w + i] = if (x + y * (0.72 + lean) < 0.23 + lean) crown else shadow;
        };
    }
    var tex = rl.loadTextureFromImage(.{ .data = @ptrCast(px.ptr), .width = @intCast(w), .height = @intCast(h), .mipmaps = 1, .format = .uncompressed_r8g8b8a8 }) catch @panic("map texture");
    rl.genTextureMipmaps(&tex);
    rl.setTextureFilter(tex, .trilinear);
    rl.setTextureWrap(tex, .clamp);
    return tex;
}
