const std = @import("std");
const g = @import("ground.zig");
const plate = @import("plate.zig");
const Layout = g.Layout;

pub const course_name = "Fernhollow Club";

pub const hole = Layout{
    .name = "Milkmaid's Lane",
    .par = 4,
    .tee = .{ 0, 0 },
    .pin = .{ 34, -338 },
    .bounds = &.{ .{ .x = 0, .z = 12, .r = 34 }, .{ .x = -4, .z = -140, .r = 48 }, .{ .x = 12, .z = -240, .r = 54 }, .{ .x = 32, .z = -338, .r = 46 } },
    .fairway = &.{&.{ .{ .x = -2, .z = -62, .r = 9 }, .{ .x = -9, .z = -130, .r = 16 }, .{ .x = -4, .z = -205, .r = 20 }, .{ .x = 16, .z = -268, .r = 15 }, .{ .x = 30, .z = -312, .r = 10 } }},
    .green = &.{&.{ .{ .x = 29, .z = -334, .r = 9.5 }, .{ .x = 40, .z = -343, .r = 9 } }},
    .bunkers = &.{
        &.{ .{ .x = 21, .z = -196, .r = 5 }, .{ .x = 25, .z = -206, .r = 6 } },
        &.{ .{ .x = -30, .z = -184, .r = 5 }, .{ .x = -31, .z = -192, .r = 4 } },
        &.{ .{ .x = 47, .z = -327, .r = 4.5 }, .{ .x = 53, .z = -333, .r = 4 } },
        &.{.{ .x = 22, .z = -352, .r = 4 }},
    },
    .water = &.{&.{ .{ .x = -22, .z = -262, .r = 8 }, .{ .x = -12, .z = -280, .r = 11 }, .{ .x = 0, .z = -302, .r = 9 }, .{ .x = 8, .z = -322, .r = 6 } }},
    .paths = &.{&.{
        .{ .x = 5.4, .z = -4, .r = 1.0 },  .{ .x = 9, .z = -34, .r = 1.3 },   .{ .x = 19, .z = -80, .r = 1.4 },  .{ .x = 21, .z = -128, .r = 1.4 }, .{ .x = 35, .z = -176, .r = 1.4 },
        .{ .x = 38, .z = -236, .r = 1.4 }, .{ .x = 55, .z = -290, .r = 1.4 }, .{ .x = 60, .z = -340, .r = 1.5 }, .{ .x = 80, .z = -398, .r = 2.4 },
    }},
    .water_y = -1.7,
    .bumps = &.{ .{ .x = -36, .z = -110, .r = 40, .h = 5 }, .{ .x = 44, .z = -238, .r = 36, .h = 6 }, .{ .x = 36, .z = -374, .r = 30, .h = 6 } },
    .groves = &.{
        .{ .kind = .oak, .blob = &.{ .{ .x = 36, .z = -150, .r = 13 }, .{ .x = 46, .z = -226, .r = 17 } } },
        .{ .kind = .birch, .blob = &.{ .{ .x = -44, .z = -250, .r = 15 }, .{ .x = -32, .z = -312, .r = 13 } }, .spacing = 9 },
    },
    .lone_tree = .{ 25, -372 },
    .roll = 1.5,
    .tilt = .{ -0.014, -0.018 },
    .wind = 6,
    .seed = 11,
    .plate = &plate.mustard,
    .monuments = &.{
        .{ .kind = .milkmaid, .x = 84, .z = -424, .yaw = 0.18, .size = 3.05 },
        .{ .kind = .pail, .x = 9.4, .z = -23, .yaw = 0.4 },
        .{ .kind = .pail, .x = 32.4, .z = -172, .yaw = 1.9 },
        .{ .kind = .pail, .x = 50.6, .z = -314, .yaw = 2.7 },
    },
};

fn n(x: f32, down: f32, radius: f32) g.Node {
    return .{ .x = x, .z = -down, .r = radius };
}

const h2 = Layout{
    .name = "Curd Brook",
    .par = 3,
    .tee = .{ 0, 0 },
    .pin = .{ -16, -155 },
    .bounds = &.{ n(0, -12, 34), n(-14, 82, 43), n(-16, 155, 41) },
    .fairway = &.{&.{ n(1, 47, 10), n(9, 91, 13), n(8, 126, 14), n(-12, 146, 9) }},
    .green = &.{&.{ n(-21, 152, 8), n(-11, 158, 10) }},
    .bunkers = &.{ &.{n(-37, 147, 4)}, &.{ n(7, 160, 5), n(7, 151, 4) } },
    .water = &.{&.{ n(-43, 125, 10), n(-17, 109, 15), n(2, 76, 6) }},
    .paths = &.{&.{ n(-6, 5, 1), n(-48, 82, 1.1), n(-48, 155, 1.1), n(-55, 221, 1.8) }},
    .bumps = &.{ .{ .x = 17, .z = -47, .r = 28, .h = 4 }, .{ .x = -24, .z = -164, .r = 32, .h = 2 } },
    .groves = &.{.{ .kind = .birch, .blob = &.{ n(30, 66, 8), n(38, 128, 12) }, .spacing = 9 }},
    .lone_tree = .{ -9, -191 },
    .monuments = &.{ .{ .kind = .milkmaid, .x = -55, .z = -221, .size = 1.9, .yaw = -0.2 }, .{ .kind = .pail, .x = 9, .z = -24 } },
    .tilt = .{ 0.013, -0.014 },
    .wind = 5,
    .seed = 24,
    .plate = &plate.mustard,
};

const h3 = Layout{
    .name = "Hayrick Bend",
    .par = 5,
    .tee = .{ 0, 0 },
    .pin = .{ 48, -475 },
    .bounds = &.{ n(0, -10, 34), n(-25, 172, 56), n(33, 325, 57), n(48, 475, 46) },
    .fairway = &.{&.{ n(-4, 46, 10), n(-27, 170, 23), n(-25, 212, 18), n(27, 302, 15), n(48, 374, 20), n(43, 457, 11) }},
    .green = &.{&.{ n(44, 468, 9), n(52, 480, 10) }},
    .bunkers = &.{ &.{ n(-4, 179, 6), n(-6, 195, 5) }, &.{n(26, 334, 7)}, &.{n(26, 467, 4)}, &.{n(69, 482, 5)} },
    .water = &.{&.{ n(50, 231, 13), n(26, 219, 18), n(9, 247, 8) }},
    .paths = &.{&.{ n(6, 5, 1), n(22, 172, 1.1), n(81, 325, 1.1), n(85, 475, 1.1), n(112, 556, 1.8) }},
    .bumps = &.{ .{ .x = -42, .z = -96, .r = 34, .h = 6 }, .{ .x = 45, .z = -342, .r = 58, .h = 6 }, .{ .x = 9, .z = -418, .r = 36, .h = 5 } },
    .groves = &.{.{ .kind = .oak, .blob = &.{ n(-56, 190, 11), n(-24, 315, 16) }, .spacing = 9 }},
    .lone_tree = .{ 35, -512 },
    .monuments = &.{ .{ .kind = .milkmaid, .x = 112, .z = -556, .size = 3.9, .yaw = 0.2 }, .{ .kind = .pail, .x = 9, .z = -24 } },
    .tilt = .{ -0.012, 0.013 },
    .wind = 7,
    .seed = 41,
    .plate = &plate.mustard,
};

const h4 = Layout{
    .name = "Ferry Steps",
    .par = 3,
    .tee = .{ 0, 0 },
    .pin = .{ 20, -137 },
    .bounds = &.{ n(0, -10, 31), n(10, 70, 55), n(20, 137, 43) },
    .fairway = &.{&.{ n(-6, 36, 8), n(-22, 86, 14), n(-11, 124, 13), n(12, 138, 9) }},
    .green = &.{&.{ n(15, 134, 10), n(26, 141, 9) }},
    .bunkers = &.{ &.{n(-6, 147, 5)}, &.{n(39, 127, 4)} },
    .water = &.{&.{ n(49, 123, 11), n(26, 95, 19), n(10, 69, 21), n(-20, 36, 7) }},
    .paths = &.{&.{ n(6, 5, 1), n(56, 70, 1.1), n(54, 137, 1.1), n(-12, 196, 1.8) }},
    .bumps = &.{ .{ .x = 0, .z = 0, .r = 28, .h = 5 }, .{ .x = -37, .z = -83, .r = 39, .h = 4 } },
    .groves = &.{.{ .kind = .pine, .blob = &.{ n(-41, 131, 12), n(-48, 80, 12) }, .spacing = 9 }},
    .lone_tree = .{ 31, -166 },
    .monuments = &.{.{ .kind = .bell, .x = -12, .z = -196, .size = 2.1, .yaw = -0.2 }},
    .tilt = .{ -0.014, 0.007 },
    .wind = 8,
    .seed = 58,
    .plate = &plate.fog,
};

const h5 = Layout{
    .name = "Reedbed",
    .par = 4,
    .tee = .{ 0, 0 },
    .pin = .{ -41, -306 },
    .bounds = &.{ n(0, -12, 37), n(18, 122, 60), n(-20, 222, 64), n(-41, 306, 47) },
    .fairway = &.{ &.{ n(2, 46, 10), n(29, 156, 21), n(27, 194, 17), n(-31, 261, 17), n(-42, 287, 11) }, &.{ n(-13, 126, 11), n(-32, 190, 14), n(-33, 220, 12) } },
    .green = &.{&.{ n(-46, 301, 9), n(-35, 312, 9) }},
    .bunkers = &.{ &.{n(-49, 201, 5)}, &.{n(8, 220, 6)}, &.{n(-28, 291, 6)}, &.{n(-66, 310, 4)} },
    .water = &.{ &.{ n(-34, 87, 10), n(-6, 99, 12), n(4, 147, 8), n(-4, 202, 11), n(-21, 234, 8) }, &.{ n(43, 235, 12), n(3, 272, 14) } },
    .paths = &.{&.{ n(-6, 5, 1), n(-33, 122, 1.1), n(-75, 222, 1.1), n(-79, 306, 1.1), n(-11, 377, 1.8) }},
    .bumps = &.{ .{ .x = 42, .z = -158, .r = 55, .h = 5 }, .{ .x = -29, .z = -215, .r = 37, .h = 2 } },
    .groves = &.{.{ .kind = .birch, .blob = &.{ n(48, 69, 10), n(57, 171, 10) }, .spacing = 9 }},
    .lone_tree = .{ -55, -341 },
    .monuments = &.{.{ .kind = .bell, .x = -11, .z = -377, .size = 3.5, .yaw = -0.2 }},
    .tilt = .{ 0.015, 0.012 },
    .wind = 9,
    .seed = 75,
    .plate = &plate.fog,
};

const h6 = Layout{
    .name = "Low Tide",
    .par = 5,
    .tee = .{ 0, 0 },
    .pin = .{ -9, -446 },
    .bounds = &.{ n(0, -12, 33), n(-39, 150, 55), n(15, 306, 61), n(-9, 446, 50) },
    .fairway = &.{ &.{ n(-9, 61, 12), n(-42, 169, 19), n(-32, 204, 16) }, &.{ n(2, 257, 16), n(26, 331, 23), n(14, 375, 17), n(-3, 427, 10) } },
    .green = &.{&.{ n(-16, 444, 10), n(-3, 450, 10) }},
    .bunkers = &.{ &.{n(-57, 185, 7)}, &.{n(11, 295, 7)}, &.{n(40, 362, 6)}, &.{n(15, 440, 5)} },
    .water = &.{ &.{ n(27, 105, 13), n(-3, 157, 15), n(-8, 199, 11), n(-55, 252, 11) }, &.{ n(-45, 338, 13), n(-20, 362, 23), n(-28, 414, 7) } },
    .paths = &.{&.{ n(6, 5, 1), n(7, 150, 1.1), n(67, 306, 1.1), n(32, 446, 1.1), n(-66, 528, 1.8) }},
    .bumps = &.{ .{ .x = -20, .z = -93, .r = 38, .h = 4 }, .{ .x = 48, .z = -286, .r = 42, .h = 6 }, .{ .x = 25, .z = -432, .r = 32, .h = 3 } },
    .groves = &.{.{ .kind = .pine, .blob = &.{ n(-71, 107, 10), n(-73, 201, 11) }, .spacing = 9 }},
    .lone_tree = .{ 4, -479 },
    .monuments = &.{.{ .kind = .bell, .x = -66, .z = -528, .size = 4.2, .yaw = -0.2 }},
    .tilt = .{ 0.008, -0.017 },
    .wind = 10,
    .seed = 92,
    .plate = &plate.fog,
};

const h7 = Layout{
    .name = "The Winder",
    .par = 4,
    .tee = .{ 0, 0 },
    .pin = .{ -54, -373 },
    .bounds = &.{ n(0, -14, 34), n(38, 158, 64), n(-32, 284, 67), n(-54, 373, 44) },
    .fairway = &.{&.{ n(4, 52, 13), n(38, 158, 23), n(26, 208, 21), n(-41, 276, 15), n(-58, 344, 18) }},
    .green = &.{&.{ n(-58, 368, 9), n(-50, 379, 9) }},
    .bunkers = &.{ &.{ n(11, 170, 8), n(7, 196, 6) }, &.{n(48, 203, 6)}, &.{n(-24, 288, 7)}, &.{n(-32, 364, 5)}, &.{n(-74, 382, 4)} },

    .paths = &.{&.{ n(6, 5, 1), n(93, 158, 1.1), n(26, 284, 1.1), n(-19, 373, 1.1), n(-20, 458, 1.8) }},
    .bumps = &.{ .{ .x = 32, .z = -173, .r = 70, .h = 8 }, .{ .x = -50, .z = -333, .r = 59, .h = 5 }, .{ .x = 79, .z = -154, .r = 38, .h = 8 } },
    .groves = &.{.{ .kind = .pine, .blob = &.{ n(-18, 184, 14), n(-31, 211, 9) }, .spacing = 9 }},
    .lone_tree = .{ -67, -404 },
    .monuments = &.{.{ .kind = .clock, .x = -20, .z = -458, .size = 3.6, .yaw = -0.2 }},
    .tilt = .{ -0.016, -0.012 },
    .wind = 7,
    .seed = 109,
    .plate = &plate.ember,
};

const h8 = Layout{
    .name = "Long Hand",
    .par = 5,
    .tee = .{ 0, 0 },
    .pin = .{ 23, -508 },
    .bounds = &.{ n(0, -10, 30), n(-21, 173, 53), n(39, 324, 65), n(23, 508, 48) },
    .fairway = &.{&.{ n(-7, 52, 9), n(-26, 168, 20), n(-23, 223, 17), n(23, 293, 14), n(53, 355, 18), n(37, 409, 19), n(22, 483, 10) }},
    .green = &.{&.{ n(18, 501, 8), n(27, 512, 11) }},
    .bunkers = &.{ &.{ n(-7, 161, 7), n(-6, 180, 5) }, &.{n(-45, 224, 6)}, &.{ n(29, 323, 9), n(36, 345, 5) }, &.{n(53, 424, 6)}, &.{n(0, 497, 4)}, &.{n(48, 515, 5)} },
    .water = &.{&.{ n(-52, 328, 14), n(-9, 355, 16), n(8, 403, 9) }},
    .paths = &.{&.{ n(-6, 5, 1), n(-65, 173, 1.1), n(-17, 324, 1.1), n(-16, 508, 1.1), n(-32, 592, 1.8) }},
    .bumps = &.{ .{ .x = -16, .z = -143, .r = 40, .h = 5 }, .{ .x = 73, .z = -294, .r = 48, .h = 7 }, .{ .x = 25, .z = -504, .r = 74, .h = 7 } },
    .groves = &.{.{ .kind = .oak, .blob = &.{ n(11, 203, 8), n(46, 243, 12) }, .spacing = 9 }},
    .lone_tree = .{ 39, -543 },
    .monuments = &.{.{ .kind = .clock, .x = -32, .z = -592, .size = 4.9, .yaw = -0.2 }},
    .tilt = .{ 0.011, -0.014 },
    .wind = 6,
    .seed = 126,
    .plate = &plate.ember,
};

const h9 = Layout{
    .name = "Quarter To",
    .par = 3,
    .tee = .{ 0, 0 },
    .pin = .{ -9, -193 },
    .bounds = &.{ n(0, -9, 32), n(9, 106, 49), n(-9, 193, 47) },
    .fairway = &.{&.{ n(5, 41, 9), n(26, 109, 15), n(17, 151, 14), n(-8, 173, 12) }},
    .green = &.{&.{ n(-16, 195, 8), n(-4, 189, 10) }},
    .bunkers = &.{ &.{ n(-12, 156, 7), n(-23, 173, 6) }, &.{ n(15, 184, 4), n(13, 200, 5) }, &.{n(-30, 206, 5)} },

    .paths = &.{&.{ n(6, 5, 1), n(49, 106, 1.1), n(29, 193, 1.1), n(21, 254, 1.8) }},
    .bumps = &.{ .{ .x = 0, .z = 0, .r = 47, .h = 11 }, .{ .x = 35, .z = -117, .r = 39, .h = 7 }, .{ .x = -17, .z = -195, .r = 51, .h = 3 } },
    .groves = &.{.{ .kind = .pine, .blob = &.{ n(-37, 97, 10), n(-36, 152, 10) }, .spacing = 9 }},
    .lone_tree = .{ -20, -227 },
    .monuments = &.{.{ .kind = .clock, .x = 21, .z = -254, .size = 2.4, .yaw = 0.2 }},
    .tilt = .{ 0.014, 0.014 },
    .wind = 9,
    .seed = 143,
    .plate = &plate.ember,
};

pub const holes = [_]*const Layout{ &hole, &h2, &h3, &h4, &h5, &h6, &h7, &h8, &h9 };
pub const Course = enum { milkwood, bellwater, vesper_hill };
const course_count = std.enums.values(Course).len;
pub const per_course: comptime_int = @divExact(holes.len, course_count);
pub const names = [course_count][:0]const u8{ "Milkwood", "Bellwater", "Vesper Hill" };
pub const descriptions = [course_count][:0]const u8{ "A brook, a hayfield and the long bend home.", "Cross the marsh or take the bank.", "Climb through the pines to a downhill finish." };

pub const lounge = Layout{
    .name = "Clubhouse",
    .indoor = true,
    .bounds = &.{n(0, 0, 14)},
    .tee = .{ 0, 3 },
    .pin = .{ 0, -3 },
    .seed = 1,
};

pub const club = Layout{
    .name = course_name,
    .tee = .{ 33, -13 },
    .pin = .{ -21, 3 },
    .bounds = &.{ .{ .x = -20, .z = -6, .r = 33 }, .{ .x = 20, .z = -4, .r = 34 } },
    .fairway = &.{&.{ .{ .x = 38, .z = -30, .r = 5 }, .{ .x = 44, .z = -44, .r = 6 } }},
    .green = &.{&.{ .{ .x = -24, .z = 2, .r = 5.5 }, .{ .x = -17, .z = 5, .r = 5 } }},
    .bunkers = &.{&.{ .{ .x = -29, .z = 10, .r = 2.6 }, .{ .x = -25, .z = 12, .r = 2.4 } }},
    .water = &.{&.{ .{ .x = -35, .z = -20, .r = 6.5 }, .{ .x = -26, .z = -24, .r = 6 } }},
    .paths = &.{
        &.{ .{ .x = 0, .z = -13, .r = 1.7 }, .{ .x = 0, .z = -4, .r = 1.9 }, .{ .x = 1, .z = 12, .r = 1.6 } },
        &.{ .{ .x = 0, .z = -4, .r = 1.6 }, .{ .x = 14, .z = -3, .r = 1.5 }, .{ .x = 27, .z = -8, .r = 1.5 } },
        &.{ .{ .x = 0, .z = -3, .r = 1.5 }, .{ .x = -12, .z = -1, .r = 1.3 } },
    },
    .buildings = &.{
        .{ .kind = .clubhouse, .x = 0, .z = -20 },
        .{ .kind = .booth, .x = 26, .z = -13 },
        .{ .kind = .bench, .x = -13, .z = -8 },
        .{ .kind = .bench, .x = 10, .z = -8 },
        .{ .kind = .barrel, .x = -3.4, .z = -13.6 },
        .{ .kind = .barrel, .x = -4.3, .z = -13.2 },
        .{ .kind = .lamp, .x = 3.4, .z = -11.6 },
        .{ .kind = .lamp, .x = -14.6, .z = 1.4 },
        .{ .kind = .lamp, .x = 24.50, .z = -11.46 },
        .{ .kind = .lamp, .x = 3, .z = 9 },
        .{ .kind = .mushroom, .x = -12, .z = -14.5 },
        .{ .kind = .mushroom, .x = 14, .z = 4 },
        .{ .kind = .mushroom, .x = 15.4, .z = 5.6 },
        .{ .kind = .sign, .x = 3.4, .z = 1.2 },
    },
    .roll = 0.35,
    .tilt = .{ 0.004, 0.004 },
    .water_y = -1.1,
    .tree_size = 0.46,
    .seed = 71,
};

test "every hole is playable: tee and pin in bounds, on their own surface, at a length its par allows" {
    for (holes) |h| {
        var land = try g.Ground.init(std.testing.allocator, h);
        defer land.deinit();
        try std.testing.expectEqual(g.Surface.tee, land.surface(h.tee[0], h.tee[1]));
        try std.testing.expectEqual(g.Surface.green, land.surface(h.pin[0], h.pin[1]));
        try std.testing.expect(land.edge(.green, h.pin[0], h.pin[1]) < -3);
        try std.testing.expect(!land.out(h.tee[0], h.tee[1]) and !land.out(h.pin[0], h.pin[1]));
        const yards = h.yards();
        const range: [2]f32 = switch (h.par) {
            3 => .{ 90, 230 },
            4 => .{ 240, 440 },
            5 => .{ 430, 600 },
            else => unreachable,
        };
        try std.testing.expect(yards > range[0] and yards < range[1]);
        for (land.trees) |t| try std.testing.expect(land.edge(.fairway, t.base.x, t.base.z) > 0);
    }
}

test "a ball at rest anywhere on a green stays at rest" {
    const drag = g.Surface.green.feel().drag;
    for (holes) |h| {
        var land = try g.Ground.init(std.testing.allocator, h);
        defer land.deinit();
        var z: f32 = h.pin[1] - 16;
        while (z < h.pin[1] + 16) : (z += 1) {
            var x: f32 = h.pin[0] - 16;
            while (x < h.pin[0] + 16) : (x += 1) if (land.surface(x, z) == .green) {
                const s = land.slope(x, z);
                const pull = std.math.hypot(s[0], s[1]) * @import("ball.zig").gravity;
                errdefer std.debug.print("{s} at {d:.0},{d:.0}: pull {d:.2} against drag {d:.2}, green edge {d:.1}, bunker edge {d:.1}\n", .{ h.name, x, z, pull, drag, land.edge(.green, x, z), land.edge(.bunker, x, z) });
                try std.testing.expect(pull < drag);
            };
        }
    }
}
