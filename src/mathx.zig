const std = @import("std");
const rl = @import("raylib");

pub const Vec3 = rl.Vector3;
pub const v3 = rl.Vector3.init;
pub const zero3 = v3(0, 0, 0);
pub const up3 = v3(0, 1, 0);

pub fn clamp(v: f32, lo: f32, hi: f32) f32 {
    if (std.math.isNan(v)) return lo;
    return @min(hi, @max(lo, v));
}
pub fn lerp(a: f32, b: f32, t: f32) f32 {
    return a + (b - a) * t;
}
pub fn smoothstep(a: f32, b: f32, x: f32) f32 {
    const t = clamp((x - a) / (b - a), 0, 1);
    return t * t * (3 - 2 * t);
}
/// Frame-rate independent share of the way to a target.
pub fn ease(rate: f32, dt: f32) f32 {
    return 1 - @exp(-rate * dt);
}
pub fn radians(deg: f32) f32 {
    return deg * std.math.pi / 180.0;
}
pub fn wrapPi(a: f32) f32 {
    return a - std.math.tau * @round(a / std.math.tau);
}

pub fn add(a: Vec3, b: Vec3) Vec3 {
    return v3(a.x + b.x, a.y + b.y, a.z + b.z);
}
pub fn sub(a: Vec3, b: Vec3) Vec3 {
    return v3(a.x - b.x, a.y - b.y, a.z - b.z);
}
pub fn scale(a: Vec3, s: f32) Vec3 {
    return v3(a.x * s, a.y * s, a.z * s);
}
pub fn mad(a: Vec3, b: Vec3, s: f32) Vec3 {
    return add(a, scale(b, s));
}
pub fn dot(a: Vec3, b: Vec3) f32 {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}
pub fn cross(a: Vec3, b: Vec3) Vec3 {
    return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}
pub fn len(a: Vec3) f32 {
    return @sqrt(dot(a, a));
}
pub fn norm(a: Vec3) Vec3 {
    const l = len(a);
    return if (l < 1e-6) zero3 else scale(a, 1 / l);
}
pub fn mix(a: Vec3, b: Vec3, t: f32) Vec3 {
    return add(a, scale(sub(b, a), t));
}
pub fn flat(a: Vec3) Vec3 {
    return v3(a.x, 0, a.z);
}
pub fn distXZ(a: Vec3, b: Vec3) f32 {
    return len(flat(sub(a, b)));
}
/// Yaw 0 looks down a hole (-Z); positive yaw turns right (+X).
pub fn heading(yaw: f32) Vec3 {
    return v3(@sin(yaw), 0, -@cos(yaw));
}
pub fn yawOf(d: Vec3) f32 {
    return std.math.atan2(d.x, -d.z);
}
pub fn rightOf(forward: Vec3) Vec3 {
    return norm(cross(forward, up3));
}

/// Mid joint of a two-segment limb, bent toward `hint`.
pub fn elbow(root: Vec3, end: Vec3, upper: f32, lower: f32, hint: Vec3) Vec3 {
    const to = sub(end, root);
    const along = norm(to);
    const reach = clamp(len(to), @abs(upper - lower) + 1e-3, upper + lower - 1e-3);
    const side = norm(sub(hint, scale(along, dot(hint, along))));
    const c = clamp((upper * upper + reach * reach - lower * lower) / (2 * upper * reach), -1, 1);
    return add(root, add(scale(along, upper * c), scale(side, upper * @sqrt(1 - c * c))));
}

pub const Rng = struct {
    prng: std.Random.DefaultPrng,
    pub fn init(seed: u64) Rng {
        return .{ .prng = std.Random.DefaultPrng.init(seed) };
    }
    pub fn unit(self: *Rng) f32 {
        return self.prng.random().float(f32);
    }
    pub fn range(self: *Rng, lo: f32, hi: f32) f32 {
        return lerp(lo, hi, self.unit());
    }
    pub fn signed(self: *Rng) f32 {
        return self.range(-1, 1);
    }
};

fn hash2(x: i32, z: i32, seed: u32) f32 {
    var h: u32 = @as(u32, @bitCast(x)) *% 0x8da6b343 ^ @as(u32, @bitCast(z)) *% 0xd8163841 ^ seed *% 0xcb1ab31f;
    h = (h ^ (h >> 13)) *% 0x5bd1e995;
    h = (h ^ (h >> 15)) *% 0x27d4eb2d;
    return @as(f32, @floatFromInt((h ^ (h >> 16)) & 0xffffff)) / 0xffffff;
}
/// Value noise in [-1, 1].
pub fn noise(x: f32, z: f32, seed: u32) f32 {
    const xi: i32 = @intFromFloat(@floor(x));
    const zi: i32 = @intFromFloat(@floor(z));
    const fx = smoothstep(0, 1, x - @floor(x));
    const fz = smoothstep(0, 1, z - @floor(z));
    const a = lerp(hash2(xi, zi, seed), hash2(xi + 1, zi, seed), fx);
    const b = lerp(hash2(xi, zi + 1, seed), hash2(xi + 1, zi + 1, seed), fx);
    return lerp(a, b, fz) * 2 - 1;
}

test "yaw and heading invert, and right is right of the target line" {
    for ([_]f32{ -2.5, -0.4, 0, 1.1, 3.0 }) |yaw| try std.testing.expectApproxEqAbs(yaw, yawOf(heading(yaw)), 1e-4);
    try std.testing.expectApproxEqAbs(@as(f32, 1), rightOf(heading(0)).x, 1e-4);
}
