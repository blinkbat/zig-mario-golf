const std = @import("std");
const m = @import("mathx.zig");
const ground = @import("ground.zig");
const Ground = ground.Ground;

pub const step = 1.0 / 120.0;
pub const gravity = 10.72;
const air = 0.0043;
/// Share of lift that a full unit of side spin turns into curve.
const curl = 0.30;
/// Altitude in yards at which the wind blows at its stated speed.
const wind_full = 18;
/// Yards per second in one mile per hour.
pub const mph = 1760.0 / 3600.0;
const cup = 0.17;
pub const flag_height = 3.12;

pub const Launch = struct {
    vel: m.Vec3,
    lift: f32,
    /// Positive bites, negative runs on.
    back: f32 = 0,
    /// Positive curves right.
    side: f32 = 0,
};

pub const Fate = enum { moving, rest, holed, water, out };

pub const Event = enum { none, bounce, sand, leaves, trunk, flag, splash, cup };

pub const Ball = struct {
    pos: m.Vec3,
    vel: m.Vec3 = m.zero3,
    lift: f32 = 0,
    back: f32 = 0,
    side: f32 = 0,
    airborne: bool = false,
    fate: Fate = .rest,
    first_landing: ?m.Vec3 = null,
    /// Last spot outside the water, where a drop is taken from.
    dry: m.Vec3 = m.zero3,
    in_leaves: bool = false,
    hit_flag: bool = false,

    pub fn strike(b: *Ball, l: Launch) void {
        b.* = .{ .pos = b.pos, .vel = l.vel, .lift = l.lift, .back = l.back, .side = l.side, .airborne = l.vel.y > 0.01, .fate = .moving, .dry = b.pos };
    }

    pub fn advance(b: *Ball, g: *const Ground, wind: m.Vec3) Event {
        if (b.fate != .moving) return .none;
        var event: Event = .none;
        if (b.airborne) {
            const start = b.pos;
            b.vel = m.mad(b.vel, airAccel(b.vel, b.pos.y - g.heightAt(b.pos.x, b.pos.z), wind, b.lift, b.side), step);
            b.pos = m.mad(b.pos, b.vel, step);
            event = b.hitThings(g, start);
            if (b.hitFlag(g, start)) event = .flag;
            const y = g.heightAt(b.pos.x, b.pos.z);
            const wet = g.submerged(y);
            if (!wet) b.dry = m.v3(b.pos.x, y, b.pos.z);
            const surface_y = if (wet) g.layout.water_y else y;
            if (b.pos.y <= surface_y) event = b.land(g, surface_y);
        } else event = b.run(g);
        if (g.edge(.bounds, b.pos.x, b.pos.z) > 30) b.fate = .out;
        if (b.fate == .rest and g.out(b.pos.x, b.pos.z)) b.fate = .out;
        return event;
    }

    fn sink(b: *Ball, g: *const Ground) Event {
        b.pos.y = g.layout.water_y;
        b.fate = .water;
        return .splash;
    }

    fn land(b: *Ball, g: *const Ground, y: f32) Event {
        const s = g.surface(b.pos.x, b.pos.z);
        if (b.first_landing == null) b.first_landing = m.v3(b.pos.x, y, b.pos.z);
        if (s == .water) return b.sink(g);
        b.pos.y = y;
        const f = s.feel();
        const n = g.normal(b.pos.x, b.pos.z);
        const into = @min(0, m.dot(b.vel, n));
        const along = m.sub(b.vel, m.scale(n, into));
        const bite = b.back * 0.34 * -into * (1 - f.drag / 40);
        b.vel = m.mad(m.scale(along, 1 - f.grip), m.norm(along), -bite);
        b.back *= 0.4;
        b.side = 0;
        const rebound = -into * f.bounce;
        if (rebound > 1.1) {
            b.vel = m.mad(b.vel, n, rebound);
        } else {
            b.airborne = false;
            b.vel.y = 0;
        }
        return if (s == .bunker) .sand else .bounce;
    }

    fn run(b: *Ball, g: *const Ground) Event {
        const s = g.surface(b.pos.x, b.pos.z);
        if (s == .water) return b.sink(g);
        b.dry = b.pos;
        const d = m.distXZ(b.pos, g.pin());
        const speed = m.len(b.vel);
        if (d < cup and speed < 1 + 4 * (1 - d / cup)) {
            b.fate = .holed;
            b.vel = m.zero3;
            return .cup;
        }
        const slope = g.slope(b.pos.x, b.pos.z);
        const pull = m.v3(-slope[0] * gravity, 0, -slope[1] * gravity);
        const drag = s.feel().drag;
        if (speed < drag * step * 1.5 and m.len(pull) <= drag) {
            b.vel = m.zero3;
            b.fate = .rest;
            return .none;
        }
        b.vel = m.mad(b.vel, pull, step);
        const now = m.len(b.vel);
        b.vel = m.scale(b.vel, @max(0, now - drag * step) / @max(now, 1e-5));
        const start = b.pos;
        b.pos = m.mad(b.pos, b.vel, step);
        b.pos.y = g.heightAt(b.pos.x, b.pos.z);
        const event = b.hitThings(g, start);
        if (event == .trunk) b.pos.y = g.heightAt(b.pos.x, b.pos.z);
        return event;
    }

    fn entry(from: m.Vec3, end: m.Vec3, x: f32, z: f32, radius: f32, top: f32) ?m.Vec3 {
        if (@min(from.y, end.y) > top) return null;
        const start = if (from.y > top) m.mix(from, end, (from.y - top) / (from.y - end.y)) else from;
        const offset = m.v3(start.x - x, 0, start.z - z);
        const travel = m.flat(m.sub(end, start));
        const near = m.dot(offset, offset) - radius * radius;
        if (near <= 0) return start;
        const along = -m.dot(offset, travel);
        if (along <= 0) return null;
        const d = along * along - m.dot(travel, travel) * near;
        if (d < 0) return null;
        const t = near / (along + @sqrt(d));
        if (t > 1) return null;
        const hit = m.mix(start, end, t);
        return if (hit.y <= top) hit else null;
    }

    fn hitFlag(b: *Ball, g: *const Ground, start: m.Vec3) bool {
        if (b.hit_flag or m.len(m.flat(b.vel)) < 2) return false;
        const p = g.pin();
        const hit = entry(start, b.pos, p.x, p.z, cup, p.y + flag_height) orelse return false;
        if (hit.y < p.y) return false;
        b.hit_flag = true;
        b.pos = hit;
        b.vel = m.v3(b.vel.x * 0.06, @min(b.vel.y, 0), b.vel.z * 0.06);
        b.back = 0;
        return true;
    }

    fn glance(b: *Ball, hit: m.Vec3, x: f32, z: f32) bool {
        const n = m.norm(m.v3(hit.x - x, 0, hit.z - z));
        const into = m.dot(b.vel, n);
        if (into >= 0) return false;
        b.pos = hit;
        b.vel = m.scale(m.mad(b.vel, n, -1.6 * into), 0.55);
        return true;
    }

    fn hitThings(b: *Ball, g: *const Ground, start: m.Vec3) Event {
        for (g.layout.monuments) |o| for (ground.Monument.solids(o.kind)) |s| {
            const solid = s.placed(o);
            const hit = entry(start, b.pos, solid.x, solid.z, solid.radius, g.heightAt(o.x, o.z) + solid.height) orelse continue;
            if (b.glance(hit, solid.x, solid.z)) return .trunk;
        };
        var leafy = false;
        defer b.in_leaves = leafy;
        const stride = m.distXZ(start, b.pos);
        for (g.trees) |t| {
            const dx = b.pos.x - t.base.x;
            const dz = b.pos.z - t.base.z;
            const f = ground.Tree.form(t.kind);
            const r = f.crown_r * t.size;
            const d2 = dx * dx + dz * dz;
            const trunk = f.trunk * t.size;
            if (d2 <= (trunk + stride) * (trunk + stride)) {
                if (entry(start, b.pos, t.base.x, t.base.z, trunk, t.base.y + f.crown_y * t.size)) |hit| {
                    if (b.glance(hit, t.base.x, t.base.z)) return .trunk;
                }
            }
            if (d2 > r * r) continue;
            const up = b.pos.y - t.base.y;
            const v = (up - f.crown_y * t.size) / (f.crown_h * t.size);
            if (d2 / (r * r) + v * v > 1) continue;
            leafy = true;
            if (!b.in_leaves) {
                const swerve = m.noise(b.pos.x * 1.7, b.pos.z * 1.7, 77) * 0.5;
                b.vel = m.add(m.scale(b.vel, 0.42), m.scale(m.rightOf(b.vel), swerve * m.len(b.vel) * 0.42));
                b.side = 0;
                return .leaves;
            }
        }
        return .none;
    }
};

fn airAccel(vel: m.Vec3, altitude: f32, wind: m.Vec3, lift: f32, side: f32) m.Vec3 {
    const rel = m.sub(vel, m.scale(wind, mph * m.clamp(altitude / wind_full, 0.15, 1.25)));
    const s = m.len(rel);
    const dir = m.norm(rel);
    const up = m.norm(m.sub(m.up3, m.scale(dir, dir.y)));
    var a = m.scale(rel, -air * s);
    a = m.mad(a, up, air * lift * s * s);
    a = m.mad(a, m.rightOf(dir), air * curl * side * s * s);
    a.y -= gravity;
    return a;
}

/// Carry over flat ground in still air.
pub fn carry(speed: f32, angle: f32, lift: f32) f32 {
    var v = m.v3(0, @sin(angle) * speed, -@cos(angle) * speed);
    var p = m.zero3;
    while (true) {
        v = m.mad(v, airAccel(v, 0, m.zero3, lift, 0), step);
        const next = m.mad(p, v, step);
        if (next.y <= 0) return -m.lerp(p.z, next.z, p.y / @max(p.y - next.y, 1e-6));
        p = next;
    }
}

pub const low_angle = m.radians(12);
pub const max_speed: f32 = 256;

/// A very high shot can stall before reaching the requested carry.
pub fn speedFor(yards: f32, angle: f32, lift: f32) ?f32 {
    var lo: f32 = 0;
    var hi: f32 = if (yards > 400 and angle <= low_angle) max_speed else 160;
    var reached = false;
    for (0..22) |_| {
        const mid = (lo + hi) / 2;
        if (carry(mid, angle, lift) < yards) {
            lo = mid;
        } else {
            hi = mid;
            reached = true;
        }
    }
    return if (reached) (lo + hi) / 2 else null;
}

pub fn puttSpeed(yards: f32) f32 {
    return @sqrt(2 * ground.Surface.green.feel().drag * yards);
}
