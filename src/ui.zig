const std = @import("std");
const plates = @import("plate.zig");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const hex = gfx.hex;

pub const ink = hex(0x2a1c2e);
pub const cream = hex(0xe2d4b0);
pub const paper = hex(0xd8c8a2);
pub const gold = hex(0xd9a748);
pub const coral = hex(0xb84f2e);
pub const leaf = hex(0x6f8350);
pub const sky = hex(0x5f8f8c);
pub const beckon = hex(plates.beckon);
pub const bliss = hex(plates.bliss);
pub const faded = hex(0x84705f);

pub const Face = enum { title, body };
pub const Align = enum { left, center, right };
const px = std.EnumArray(Face, i32).init(.{ .title = 192, .body = 72 });
var fonts: std.EnumArray(Face, rl.Font) = undefined;

/// The interface fits inside a centered strip 720 units tall.
pub const tall: f32 = 720;
pub var wide: f32 = 1280;
var unit: f32 = 1;
var offset: f32 = 0;

pub fn init() void {
    const data = std.EnumArray(Face, []const u8).init(.{ .title = @embedFile("IMFell-Regular.ttf"), .body = @embedFile("IMFell-Italic.ttf") });
    for (std.enums.values(Face)) |f| {
        var font = rl.loadFontFromMemory(".ttf", data.get(f), px.get(f), null) catch @panic("font");
        rl.genTextureMipmaps(&font.texture);
        rl.setTextureFilter(font.texture, .trilinear);
        fonts.set(f, font);
    }
}
pub fn deinit() void {
    for (fonts.values) |font| rl.unloadFont(font);
}
pub fn begin() void {
    const w: f32 = @floatFromInt(@max(1, rl.getScreenWidth()));
    const h: f32 = @floatFromInt(@max(1, rl.getScreenHeight()));
    unit = @min(h / tall, w / 960);
    offset = @max(0, (h - tall * unit) / 2);
    wide = w / unit;
}

pub fn bottom() f32 {
    return tall + offset / unit;
}

pub fn fade(c: rl.Color, a: f32) rl.Color {
    var out = c;
    out.a = @intFromFloat(m.clamp(@as(f32, @floatFromInt(c.a)) * a, 0, 255));
    return out;
}
fn at(x: f32, y: f32) rl.Vector2 {
    return .{ .x = x * unit, .y = y * unit + offset };
}
fn area(x: f32, y: f32, w: f32, h: f32) rl.Rectangle {
    return .{ .x = x * unit, .y = y * unit + offset, .width = w * unit, .height = h * unit };
}

/// Fell sits small on its body, so everything is set a little larger than asked and nudged up to match.
const set = 1.16;

pub fn width(face: Face, s: [:0]const u8, size: f32) f32 {
    return rl.measureTextEx(fonts.get(face), s, size * set, 0).x;
}
pub fn text(face: Face, s: [:0]const u8, x: f32, y: f32, size: f32, c: rl.Color, how: Align) void {
    const shift: f32 = switch (how) {
        .left => 0,
        .center => width(face, s, size) / 2,
        .right => width(face, s, size),
    };
    rl.drawTextEx(fonts.get(face), s, at(x - shift, y - size * (set - 1) * 0.5), size * set * unit, 0, c);
}
/// Lettering on its own strip of ink, for reading over the open course.
pub fn label(face: Face, s: [:0]const u8, x: f32, y: f32, size: f32, c: rl.Color, how: Align) void {
    const w = width(face, s, size) + size * 0.9;
    const left = switch (how) {
        .left => x - size * 0.45,
        .center => x - w / 2,
        .right => x - w + size * 0.45,
    };
    cut(left, y - size * 0.10, w, size * 1.22, fade(ink, 0.92 * @as(f32, @floatFromInt(c.a)) / 255), 2.2);
    text(face, s, x, y, size, c, how);
}
/// Lettering printed straight onto the picture, with its second plate slipped.
pub fn printed(face: Face, s: [:0]const u8, x: f32, y: f32, size: f32, c: rl.Color, how: Align) void {
    text(face, s, x + size * 0.035, y + size * 0.03, size, ink, how);
    text(face, s, x, y, size, c, how);
}
pub fn print(buf: []u8, comptime fmt: []const u8, args: anytype) [:0]const u8 {
    return std.fmt.bufPrintZ(buf, fmt, args) catch unreachable;
}

pub fn rect(x: f32, y: f32, w: f32, h: f32, c: rl.Color) void {
    rl.drawRectangleRec(area(x, y, w, h), c);
}
const max_steps = 16;
const Edge = std.BoundedArray(rl.Vector2, 4 * max_steps);
/// The outline of a scrap cut by hand. The same scrap always comes out the same shape.
fn scrap(x: f32, y: f32, w: f32, h: f32, slip: f32) Edge {
    var out = Edge{};
    const corners = [4][2]f32{ .{ x, y }, .{ x, y + h }, .{ x + w, y + h }, .{ x + w, y } };
    for (corners, 0..) |a, i| {
        const b = corners[(i + 1) % corners.len];
        const steps = std.math.clamp(@as(usize, @intFromFloat(std.math.hypot(b[0] - a[0], b[1] - a[1]) / 54)), 1, max_steps);
        for (0..steps) |k| {
            const t = @as(f32, @floatFromInt(k)) / @as(f32, @floatFromInt(steps));
            const j = slip * @as(f32, if (k == 0) 1 else 0.6);
            const px_ = m.lerp(a[0], b[0], t);
            const py = m.lerp(a[1], b[1], t);
            const s: u32 = @intCast(i * (max_steps + 1) + k);
            out.appendAssumeCapacity(at(px_ + j * m.noise(x * 0.37 + 5, w * 0.11, 200 + s), py + j * m.noise(y * 0.41 + 5, h * 0.13, 300 + s)));
        }
    }
    return out;
}
pub fn cut(x: f32, y: f32, w: f32, h: f32, c: rl.Color, slip: f32) void {
    const e = scrap(x, y, w, h, slip);
    const mid = at(x + w / 2, y + h / 2);
    for (0..e.len) |i| rl.drawTriangle(mid, e.buffer[i], e.buffer[(i + 1) % e.len], c);
}
fn stroke(a: rl.Vector2, b: rl.Vector2, thickness: f32, c: rl.Color) void {
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    const length = @sqrt(dx * dx + dy * dy);
    if (length < 0.01 or thickness <= 0) return;
    const nx = -dy / length;
    const ny = dx / length;
    const outer = (thickness + 1) * 0.5;
    const inner = @max(0, outer - 1);
    const radii = [_]f32{ -outer, -inner, inner, outer };
    const solid = fade(c, @min(1, thickness)).a;
    const alpha = [_]u8{ 0, solid, solid, 0 };
    rl.gl.rlSetTexture(rl.gl.rlGetTextureIdDefault());
    rl.gl.rlBegin(rl.gl.rl_quads);
    for (0..3) |i| {
        if (radii[i] == radii[i + 1]) continue;
        for ([_]usize{ i, i + 1, i + 1, i }, 0..) |j, k| {
            const p = if (k < 2) a else b;
            rl.gl.rlColor4ub(c.r, c.g, c.b, alpha[j]);
            rl.gl.rlVertex2f(p.x + nx * radii[j], p.y + ny * radii[j]);
        }
    }
    rl.gl.rlEnd();
    rl.gl.rlSetTexture(0);
}
fn rule(x: f32, y: f32, w: f32, h: f32, thick: f32, c: rl.Color, slip: f32) void {
    const e = scrap(x, y, w, h, slip);
    for (0..e.len) |i| stroke(e.buffer[i], e.buffer[(i + 1) % e.len], thick * unit * (0.84 + 0.16 * @as(f32, @floatFromInt(i % 3))), c);
}
pub fn strip(x: f32, y: f32, w: f32, h: f32, c: rl.Color) void {
    cut(x, y, w, h, c, @min(1.8, h * 0.06));
}
pub fn panel(x: f32, y: f32, w: f32, h: f32) void {
    cut(x + 7, y + 8, w, h, ink, 3.5);
    cut(x, y, w, h, paper, 3.5);
    rule(x + 11, y + 11, w - 22, h - 22, 1.6, ink, 2.4);
    rule(x + 16, y + 16, w - 32, h - 32, 0.8, fade(ink, 0.6), 2.4);
}
pub fn dark(x: f32, y: f32, w: f32, h: f32, a: f32) void {
    cut(x, y, w, h, fade(ink, @min(1, a + 0.12)), 3);
    if (h > 50) rule(x + 5, y + 5, w - 10, h - 10, 1, fade(cream, 0.32), 2);
}
pub fn disc(x: f32, y: f32, r: f32, c: rl.Color) void {
    rl.drawCircleV(at(x, y), r * unit, c);
}
pub fn line(x0: f32, y0: f32, x1: f32, y1: f32, thick: f32, c: rl.Color) void {
    stroke(at(x0, y0), at(x1, y1), thick * unit, c);
}
pub fn tri(a: [2]f32, b: [2]f32, c: [2]f32, col: rl.Color) void {
    const turn = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
    const q = if (turn > 0) c else b;
    const s = if (turn > 0) b else c;
    rl.drawTriangle(at(a[0], a[1]), at(q[0], q[1]), at(s[0], s[1]), col);
}
/// An arrow centred on x, y; angle 0 points up the screen, positive turns right.
pub fn arrow(x: f32, y: f32, size: f32, angle: f32, c: rl.Color) void {
    const p = struct {
        x: f32,
        y: f32,
        s: f32,
        a: f32,
        fn of(o: @This(), u: f32, v: f32) [2]f32 {
            return .{ o.x + (u * @cos(o.a) + v * @sin(o.a)) * o.s, o.y + (u * @sin(o.a) - v * @cos(o.a)) * o.s };
        }
    }{ .x = x, .y = y, .s = size, .a = angle };
    for (0..16) |i| {
        const a = @as(f32, @floatFromInt(i)) * (std.math.tau / 16.0);
        const u = @cos(a);
        const v = @sin(a);
        const inset: f32 = if (i % 4 == 0) 0.96 else 1.065;
        line(x + u * size * inset, y + v * size * inset, x + u * size * 1.16, y + v * size * 1.16, 1.5, fade(gold, 0.8));
    }
    tri(p.of(0, 0.94), p.of(-0.33, -0.24), p.of(0, -0.08), c);
    tri(p.of(0, 0.94), p.of(0.33, -0.24), p.of(0, -0.08), gfx.mixColor(c, gold, 0.64));
    tri(p.of(0, -0.88), p.of(-0.17, -0.29), p.of(0.17, -0.29), fade(c, 0.55));
}
pub fn fern(x: f32, y: f32, dir: f32, c: rl.Color) void {
    line(x, y, x + dir * 49, y, 1.4, c);
    for (0..4) |i| {
        const k: f32 = @floatFromInt(i);
        const base = x + dir * (16 + 9 * k);
        for ([_]f32{ -1, 1 }) |side| {
            const h = (4 + 2 * k) * side;
            const tip = base - dir * (13 - k);
            tri(.{ base, y }, .{ base - dir * 8, y + 0.2 * h }, .{ tip, y + h }, c);
            tri(.{ base, y }, .{ tip, y + h }, .{ base - dir * 4, y + h * 0.77 }, c);
        }
    }
}

pub fn keyWidth(s: [:0]const u8) f32 {
    return @max(26, width(.title, s, 18) + 14);
}
pub fn key(s: [:0]const u8, x: f32, y: f32) f32 {
    const w = keyWidth(s);
    cut(x, y, w, 26, cream, 1.6);
    text(.title, s, x + w / 2, y + 4, 18, ink, .center);
    return w;
}
pub fn bar(x: f32, y: f32, w: f32, h: f32, share: f32, c: rl.Color) void {
    cut(x, y, w, h, fade(ink, 0.9), 1.4);
    const inner = (w - 6) * m.clamp(share, 0, 1);
    if (inner > 2) cut(x + 3, y + 3, inner, h - 6, c, 1);
    var u: f32 = 12;
    while (u < w - 6) : (u += 12) line(x + u, y + h * 0.28, x + u - 4, y + h * 0.72, 1, fade(ink, 0.35));
}
pub fn image(t: rl.Texture2D, src: [4]f32, x: f32, y: f32, w: f32, h: f32) void {
    rl.drawTexturePro(t, .{ .x = src[0], .y = src[1], .width = src[2], .height = src[3] }, area(x, y, w, h), .{ .x = 0, .y = 0 }, 0, rl.Color.white);
}
pub fn veil(c: rl.Color) void {
    rl.drawRectangle(0, 0, rl.getScreenWidth(), rl.getScreenHeight(), c);
}
/// Where a world point lands in layout units, or null behind the lens.
pub fn project(p: m.Vec3, cam: rl.Camera3D) ?[2]f32 {
    if (m.dot(m.sub(p, cam.position), m.sub(cam.target, cam.position)) <= 0) return null;
    const s = rl.getWorldToScreen(p, cam);
    return .{ s.x / unit, (s.y - offset) / unit };
}
