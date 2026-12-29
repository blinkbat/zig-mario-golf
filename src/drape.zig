const std = @import("std");
const m = @import("mathx.zig");
const ball = @import("ball.zig");
const V = m.Vec3;
const v = m.v3;

pub const spans = 12;
pub const Edges = [spans + 1][2]V;
const step: f32 = 1.0 / 120.0;
const lengths = [2]f32{ 0.84, 0.57 };
const widths = [2]f32{ 0.18, 0.13 };

pub const Pack = struct {
    axis: [2]V,
    heads: [4]V,

    fn between(a: Pack, b: Pack, t: f32) Pack {
        var out: Pack = undefined;
        for (&out.axis, a.axis, b.axis) |*p, x, y| p.* = m.mix(x, y, t);
        for (&out.heads, a.heads, b.heads) |*p, x, y| p.* = m.mix(x, y, t);
        return out;
    }

    fn deflect(bag: *const Pack, row: *[2]V) void {
        const top = m.mad(bag.axis[1], m.sub(bag.axis[1], bag.axis[0]), 0.49);
        if (correction(row.*, .{ bag.axis[0], top }, 0.175)) |shift| {
            for (row) |*p| p.* = m.add(p.*, shift);
        }
        const center = m.mix(row[0], row[1], 0.5);
        for (bag.heads) |head| {
            const delta = m.sub(head, center);
            if (m.dot(delta, delta) > 0.25 * 0.25) continue;
            const shift = correction(row.*, .{ head, head }, 0.112) orelse continue;
            for (row) |*p| p.* = m.add(p.*, shift);
        }
    }
};

/// The slow swell shared by the scarf and everything the shaders sway.
pub const swell = .{ .rate = 0.67, .quicken = 0.085, .drift = 0.22 };

pub const Mount = struct {
    collar: V,
    right: V,
    back: V,
    head: V,
    shoulders: V,
    elbow: V,
    waist: V,
    bottom: f32,
    bag: ?Pack,
    hem: [4]f32,
    wake: f32 = 0,

    fn between(a: Mount, b: Mount, t: f32) Mount {
        var out = b;
        out.wake = m.lerp(a.wake, b.wake, t);
        inline for (.{ "collar", "right", "back", "head", "waist", "shoulders", "elbow" }) |name|
            @field(out, name) = m.mix(@field(a, name), @field(b, name), t);
        for (&out.hem, a.hem, b.hem) |*h, x, y| h.* = m.lerp(x, y, t);
        if (a.bag != null and b.bag != null) out.bag = a.bag.?.between(b.bag.?, t);
        return out;
    }

    fn point(a: Mount, tail: usize, row: usize, side: usize) V {
        const short = tail != 0;
        const u = @as(f32, @floatFromInt(row)) / spans;
        const distance = lengths[tail] * u;
        const offset = widths[tail] * @as(f32, if (side == 0) -0.5 else 0.5);
        const x: f32 = if (short) -0.87 else -0.54;
        const z: f32 = if (short) 0.49 else 0.84;
        const origin = if (short) m.mad(a.collar, m.up3, -0.051) else a.collar;
        const lateral = m.mad(origin, a.right, x * distance + z * offset);
        const set = m.mad(lateral, a.back, z * distance - x * offset);
        return m.mad(set, m.up3, if (short) -0.19 * distance else 0.11 * distance);
    }

    fn collide(a: Mount, p: *V) void {
        outside(p, a.head, 0.341);
        capsule(p, a.shoulders, a.waist, 0.248);
        capsule(p, m.mad(a.shoulders, a.right, -0.17), a.elbow, 0.127);
        p.y = @max(a.bottom + 0.022, p.y);
    }
};

fn outside(p: *V, center: V, radius: f32) void {
    const delta = m.sub(p.*, center);
    if (m.dot(delta, delta) < radius * radius) p.* = m.mad(center, m.norm(delta), radius);
}

fn capsule(p: *V, a: V, b: V, radius: f32) void {
    const ab = m.sub(b, a);
    const t = m.clamp(m.dot(m.sub(p.*, a), ab) / @max(1e-6, m.dot(ab, ab)), 0, 1);
    outside(p, m.mad(a, ab, t), radius);
}

fn gap(a: [2]V, b: [2]V) V {
    const u = m.sub(a[1], a[0]);
    const v_ = m.sub(b[1], b[0]);
    const r = m.sub(a[0], b[0]);
    const uu = @max(m.dot(u, u), 1e-8);
    const vv = @max(m.dot(v_, v_), 1e-8);
    const uv = m.dot(u, v_);
    const ur = m.dot(u, r);
    const vr = m.dot(v_, r);
    const s = m.clamp((uv * vr - vv * ur) / @max(uu * vv - uv * uv, 1e-10), 0, 1);
    const t = m.clamp((uv * s + vr) / vv, 0, 1);
    return m.mad(m.mad(r, v_, -t), u, m.clamp((uv * t - ur) / uu, 0, 1));
}

fn correction(pair: [2]V, other: [2]V, radius: f32) ?V {
    const delta = gap(pair, other);
    const d2 = m.dot(delta, delta);
    if (d2 >= radius * radius) return null;
    return m.scale(delta, radius / @sqrt(@max(1e-12, d2)) - 1);
}

fn separate(a: *Edges, b: *Edges) void {
    for (a[2..]) |*row| for (b[2..]) |*other| {
        const midpoint = m.sub(m.add(row[0], row[1]), m.add(other[0], other[1]));
        if (m.dot(midpoint, midpoint) > 0.46 * 0.46) continue;
        const shift = m.scale(correction(row.*, other.*, 0.051) orelse continue, 0.5);
        for (row, other) |*p, *q| {
            p.* = m.add(p.*, shift);
            q.* = m.sub(q.*, shift);
        }
    };
}

fn constrain(a: *V, b: *V, length: f32, strength: f32, fixed: bool) void {
    const delta = m.sub(b.*, a.*);
    const err = strength * (1 - length / @max(1e-6, m.len(delta)));
    if (!fixed) a.* = m.mad(a.*, delta, 0.5 * err);
    b.* = m.mad(b.*, delta, if (fixed) -err else -0.5 * err);
}

const Strip = struct {
    pos: Edges,
    prev: Edges,

    fn advance(s: *Strip, mount: Mount, tail: usize, air: V, time: f32) void {
        const speed = m.len(air);
        for (&s.pos, 0..) |*pair, i| {
            const u = @as(f32, @floatFromInt(i)) / spans;
            const wave = time * 5.1 + 0.65 * @sin(1.8 * time) - u * 7.2 + @as(f32, @floatFromInt(tail)) * 2.3;
            for (pair, &s.prev[i], 0..) |*p, *prev, j| {
                const old = p.*;
                if (i < 2) {
                    p.* = mount.point(tail, i, j);
                } else {
                    const velocity = m.scale(m.sub(p.*, prev.*), 1 / step);
                    const relative = m.sub(air, velocity);
                    const flow = @min(11, m.len(relative));
                    const drag = m.scale(relative, (2.9 + 0.46 * flow) * @as(f32, if (tail == 0) 1 else 0.63));
                    const flutter = @sin(wave + @as(f32, @floatFromInt(j)) * 1.35);
                    const lift = flow * u * (3.5 * flutter + 2.2 * @sin(1.7 * wave));
                    const force = m.mad(drag, m.up3, -ball.gravity + lift + @min(6, speed) * @as(f32, if (tail == 0) 0.95 else 0.23));
                    p.* = m.mad(m.mad(p.*, velocity, step), force, step * step);
                }
                prev.* = old;
            }
        }
    }

    fn relax(s: *Strip, mount: Mount, tail: usize) void {
        const w = widths[tail];
        const dy = lengths[tail] / spans;
        const diagonal = @sqrt(w * w + dy * dy);
        for (2..spans + 1) |i| {
            const pair = &s.pos[i];
            for (pair, 0..) |*p, j| {
                constrain(&s.pos[i - 2][j], p, 2 * dy, if (i < 4) 0.19 else 0.045, i < 4);
                constrain(&s.pos[i - 1][1 - j], p, diagonal, 0.44, i == 2);
                constrain(&s.pos[i - 1][j], p, dy, 1, i == 2);
            }
            constrain(&pair[0], &pair[1], w, 1, false);
            if (i > 2) {
                for (pair) |*p| mount.collide(p);
                if (mount.bag) |*bag| bag.deflect(pair);
            }
        }
    }
};

pub const Fabric = struct {
    tails: [2]Strip = undefined,
    last: ?Mount = null,
    elapsed: f32 = 0,
    hem: [4]f32 = @splat(0),
    rate: [4]f32 = @splat(0),

    fn advance(f: *Fabric, mount: Mount, wind: V, time: f32) void {
        const speed = m.len(wind);
        const phase = time * (swell.rate + swell.quicken * speed) - m.dot(mount.collar, m.norm(wind)) * swell.drift;
        const air = m.scale(wind, ball.mph * (0.90 + 0.44 * @sin(phase) + 0.15 * @sin(2.3 * phase)));
        const wake = m.mad(m.scale(mount.back, 3.8), m.up3, 1.45);
        for (&f.tails, 0..) |*s, k| s.advance(mount, k, m.mad(air, wake, mount.wake), time);
        for (0..8) |iteration| {
            for (&f.tails, 0..) |*s, k| s.relax(mount, k);
            if (iteration % 2 == 1) separate(&f.tails[0].pos, &f.tails[1].pos);
        }
        const motion = m.scale(m.sub(mount.waist, f.last.?.waist), 1 / step);
        const drag = m.sub(m.scale(air, 0.35), motion);
        var goal = mount.hem;
        goal[0] += m.clamp(0.009 * m.dot(drag, mount.right), -0.05, 0.05);
        goal[1] += m.clamp(0.006 * m.dot(drag, mount.back), -0.04, 0.04);
        goal[2] += m.clamp(-0.022 * motion.y, -0.02, 0.07);
        for (&f.hem, &f.rate, goal) |*at, *rate, target| {
            rate.* += step * (620 * (target - at.*) - 32 * rate.*);
            at.* += step * rate.*;
        }
    }

    pub fn edges(f: *const Fabric, mount: Mount, tail: usize) Edges {
        var out = f.tails[tail].pos;
        for (0..2) |j| {
            out[0][j] = mount.point(tail, 0, j);
            const delta = m.sub(mount.point(tail, 1, j), out[1][j]);
            for (1..spans + 1) |i| {
                const weight = m.smoothstep(6, 1, @floatFromInt(i));
                out[i][j] = m.mad(out[i][j], delta, weight);
            }
        }
        return out;
    }

    pub fn update(f: *Fabric, mount: Mount, wind: V, time: f32, dt: f32) void {
        if (f.last == null or m.len(m.sub(f.last.?.collar, mount.collar)) > 0.8 or dt > 0.1) {
            f.* = .{ .last = mount, .hem = mount.hem };
            for (&f.tails, 0..) |*s, k| {
                for (&s.pos, 0..) |*pair, i| for (pair, 0..) |*p, j| {
                    p.* = mount.point(k, i, j);
                };
                s.prev = s.pos;
            }
            for (0..72) |i| f.advance(mount, wind, time - step * @as(f32, @floatFromInt(71 - i)));
            return;
        }
        const before = f.last.?;
        f.elapsed += dt;
        const total = f.elapsed;
        while (f.elapsed >= step) {
            f.elapsed -= step;
            const at = before.between(mount, 1 - f.elapsed / total);
            f.advance(at, wind, time - f.elapsed);
            f.last = at;
        }
    }
};

fn fixture(x: f32) Mount {
    return .{
        .collar = v(x - 0.14, 1.19, 0.12),
        .right = v(1, 0, 0),
        .back = v(0, 0, 1),
        .head = v(x, 1.52, 0),
        .waist = v(x, 0.64, 0),
        .shoulders = v(x, 1.10, 0),
        .elbow = v(x - 0.37, 0.85, 0),
        .bottom = 0,
        .bag = null,
        .hem = @splat(0),
    };
}

test "the two ends hang under their own weight and lift in a following wind" {
    var f = Fabric{};
    const mount = fixture(0);
    f.update(mount, m.zero3, 0, 0);
    for (0..120) |i| f.update(mount, m.zero3, @as(f32, @floatFromInt(i)) * step, step);
    const hung = f.tails;
    for (0..180) |i| f.update(mount, v(-4, 0, 8), @as(f32, @floatFromInt(i)) * step, step);
    for (f.tails, hung, lengths) |moving, still, length| {
        try std.testing.expect(still.pos[spans][0].y < mount.collar.y - 0.53 * length);
        try std.testing.expect(moving.pos[spans][0].z > still.pos[spans][0].z + 0.16 * length);
        try std.testing.expect(moving.pos[spans][0].y > still.pos[spans][0].y);
        try std.testing.expectEqual(still.pos[0], moving.pos[0]);
    }
}

test "the knot stays put while the tails swing after a stop and reset on scene cuts" {
    var f = Fabric{};
    for (0..60) |i| {
        const t = @as(f32, @floatFromInt(i)) * step;
        f.update(fixture(5 * t), m.zero3, t, step);
    }
    const at = fixture(2.5);
    const moving = f.tails;
    for (0..12) |i| f.update(at, m.zero3, 0.5 + @as(f32, @floatFromInt(i)) * step, step);
    for (moving, 0..) |s, k| {
        const cloth = f.edges(at, k);
        try std.testing.expectEqual(at.point(k, 0, 0), cloth[0][0]);
        try std.testing.expect(m.len(m.sub(s.pos[spans][0], cloth[spans][0])) > 0.06);
        for (cloth) |pair| try std.testing.expectApproxEqAbs(widths[k], m.len(m.sub(pair[0], pair[1])), 0.015);
    }
    const far = fixture(300);
    f.update(far, m.zero3, 0.6, step);
    var fresh = Fabric{};
    fresh.update(far, m.zero3, 0.6, step);
    try std.testing.expectEqualDeep(fresh, f);
}

test "splitting a frame preserves the simulated drape" {
    var a = Fabric{};
    a.update(fixture(0), m.zero3, 0, 0);
    var b = a;
    for (0..30) |i| {
        const t = @as(f32, @floatFromInt(i + 1)) * 4 * step;
        const wind = v(4, 0, 1);
        a.update(fixture(0), wind, t, 4 * step);
        for (0..4) |j| b.update(fixture(0), wind, t - @as(f32, @floatFromInt(3 - j)) * step, step);
    }
    for (a.tails, b.tails) |x, y| for (x.pos, y.pos) |p, q| {
        for (p, q) |u, w| try std.testing.expect(m.len(m.sub(u, w)) < 0.001);
    };
}

test "loose scarf sections clear one another and the bag through stops and changes of direction" {
    const figure = @import("figure.zig");
    const dt = 1.0 / 60.0;
    for ([_]V{ v(5, 0, 2), v(-5.4, 0, 0) }) |wind| for (0..8) |turn| {
        var f = Fabric{};
        var g = figure.Gait{};
        var at = m.zero3;
        var yaw: f32 = 0;
        for (0..240) |i| {
            const dir = if (i < 50) 0 else if (i < 138) @as(f32, @floatFromInt(turn)) * std.math.tau / 8 else std.math.pi;
            const distance: f32 = if (i < 80 or (i >= 116 and i < 170)) dt * 6.2 else 0;
            const last = yaw;
            if (distance != 0) {
                at = m.mad(at, m.heading(dir), distance);
                yaw += m.wrapPi(dir - yaw) * m.ease(14, dt);
            }
            g.turn = m.lerp(g.turn, m.clamp((yaw - last) * 0.072 / dt, -1, 1), m.ease(15, dt));
            g.travel(distance, 6.2, dt);
            g.time = dt * @as(f32, @floatFromInt(i));
            const mount = figure.rig(figure.Frame.standing(at, m.heading(yaw), 1), .{ .walk = g }).mount();
            f.update(mount, wind, g.time, dt);
            for (f.tails[0].pos[3..]) |a| for (f.tails[1].pos[3..]) |b| {
                try std.testing.expect(m.len(gap(a, b)) > 0.020);
            };
            for (f.tails) |tail| for (tail.pos[3..], tail.pos[2..spans]) |row, prev| {
                const bag = mount.bag.?;
                try std.testing.expect(m.len(gap(row, bag.axis)) > 0.15);
                for (bag.heads) |head| try std.testing.expect(m.len(gap(row, .{ head, head })) > 0.095);
                try std.testing.expect(m.len(gap(row, .{ mount.head, mount.head })) > 0.30);
                for (row, prev) |p, q| try std.testing.expect(m.len(m.sub(p, q)) < 0.125);
            };
        }
    };
}
