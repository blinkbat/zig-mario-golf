const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const game = @import("game.zig");
const input = @import("input.zig");
const swing = @import("swing.zig");
const Tone = @import("talk.zig").Tone;
const Game = game.Game;
const host = @import("hub.zig").host;

const dt = 1.0 / 60.0;
const Shot = struct {
    name: []const u8,
    setup: *const fn (*Game) void,
    study: bool = false,
    timed: bool = false,

    fn prepare(s: Shot, g: *Game) void {
        g.time = 0;
        g.saving = .capture;
        g.progress = .{};
        g.round = .{};
        g.menu = .{};
        g.next = null;
        s.setup(g);
        g.curtain = 0;
    }

    fn draw(s: Shot, g: *Game) void {
        if (s.study) g.drawWorld(false) else g.draw();
    }
};

const shots = [_]Shot{
    .{ .name = "new-door", .setup = door },
    .{ .name = "new-room", .setup = room },
    .{ .name = "hearth", .setup = hearth, .study = true },
    .{ .name = "hearth-later", .setup = hearthLater, .study = true },
    .{ .name = "new-bram", .setup = bram },
    .{ .name = "new-nell", .setup = nell },
    .{ .name = "new-bram-near", .setup = bramNear },
    .{ .name = "new-nell-near", .setup = nellNear },
    .{ .name = "new-book", .setup = clubBook },
    .{ .name = "new-courses", .setup = chooseCourse },
    .{ .name = "new-total", .setup = totalCard },
    .{ .name = "new-practice", .setup = practice },
    .{ .name = "new-hole-2", .setup = courseTee(1) },
    .{ .name = "new-hole-3", .setup = courseTee(2) },
    .{ .name = "new-hole-4", .setup = courseTee(3) },
    .{ .name = "new-hole-5", .setup = courseTee(4) },
    .{ .name = "new-hole-6", .setup = courseTee(5) },
    .{ .name = "new-hole-7", .setup = courseTee(6) },
    .{ .name = "new-hole-8", .setup = courseTee(7) },
    .{ .name = "new-hole-9", .setup = courseTee(8) },
    .{ .name = "title", .setup = title, .timed = true },
    .{ .name = "title-drift", .setup = titleDrift },
    .{ .name = "club", .setup = club, .timed = true },
    .{ .name = "facade", .setup = facade, .study = true },
    .{ .name = "threshold", .setup = threshold, .study = true },
    .{ .name = "booth", .setup = booth, .study = true },
    .{ .name = "talk", .setup = talk },
    .{ .name = "talk-near", .setup = talkNear },
    .{ .name = "talk-far", .setup = talkFar },
    .{ .name = "portrait-greenhorn", .setup = portraitGreenhorn, .study = true },
    .{ .name = "portrait-odette", .setup = portraitOdette, .study = true },
    .{ .name = "portrait-bram", .setup = portraitBram, .study = true },
    .{ .name = "portrait-nell", .setup = portraitNell, .study = true },
    .{ .name = "nell-framing", .setup = nellFraming, .study = true },
    .{ .name = "nell-second", .setup = secondExposure, .study = true },
    .{ .name = "hero-front", .setup = heroFront, .study = true },
    .{ .name = "hero-side", .setup = heroSide, .study = true },
    .{ .name = "hero-back", .setup = heroBack, .study = true },
    .{ .name = "stride", .setup = stride, .study = true },
    .{ .name = "stride-recovery", .setup = recovery, .study = true },
    .{ .name = "stride-left", .setup = strideLeft, .study = true },
    .{ .name = "stride-turn", .setup = strideTurn, .study = true },
    .{ .name = "crosswind", .setup = crosswind, .study = true },
    .{ .name = "stride-stop", .setup = strideStop, .study = true },
    .{ .name = "odette", .setup = odetteFront, .study = true },
    .{ .name = "odette-side", .setup = odetteSide, .study = true },
    .{ .name = "odette-back", .setup = odetteBack, .study = true },
    .{ .name = "odette-turn", .setup = odetteTurn, .study = true },
    .{ .name = "odette-flight", .setup = odetteFlight, .study = true },
    .{ .name = "odette-speaking", .setup = speaking },
    .{ .name = "behind", .setup = behind },
    .{ .name = "stroll", .setup = stroll },
    .{ .name = "eaves", .setup = eaves },
    .{ .name = "flyover", .setup = flyover },
    .{ .name = "tee1", .setup = tee1, .timed = true },
    .{ .name = "meter", .setup = meter },
    .{ .name = "contact", .setup = contact },
    .{ .name = "finish", .setup = finish },
    .{ .name = "kit", .setup = kit, .study = true },
    .{ .name = "swing-top", .setup = top, .study = true },
    .{ .name = "swing-contact", .setup = impact, .study = true },
    .{ .name = "swing-bank", .setup = bank, .study = true },
    .{ .name = "swing-lip", .setup = lip, .study = true },
    .{ .name = "swing-divot", .setup = divot, .study = true },
    .{ .name = "swing-through", .setup = through, .study = true },
    .{ .name = "swing-finish", .setup = follow, .study = true },
    .{ .name = "flight", .setup = flight, .timed = true },
    .{ .name = "rest", .setup = rest },
    .{ .name = "survey", .setup = survey },
    .{ .name = "approach", .setup = approach },
    .{ .name = "pennant", .setup = pennant, .study = true },
    .{ .name = "shore", .setup = shore, .study = true },
    .{ .name = "shallows", .setup = shallows, .study = true },
    .{ .name = "boughs-oak", .setup = boughs(.oak, false), .study = true },
    .{ .name = "boughs-pine", .setup = boughs(.pine, false), .study = true },
    .{ .name = "boughs-birch", .setup = boughs(.birch, false), .study = true },
    .{ .name = "boughs-oak-gust", .setup = boughs(.oak, true), .study = true },
    .{ .name = "boughs-pine-gust", .setup = boughs(.pine, true), .study = true },
    .{ .name = "boughs-birch-gust", .setup = boughs(.birch, true), .study = true },
    .{ .name = "milkmaid", .setup = milkmaid, .study = true },
    .{ .name = "bell", .setup = landmark(3), .study = true },
    .{ .name = "clock", .setup = landmark(8), .study = true },
    .{ .name = "bunker", .setup = bunker },
    .{ .name = "putt", .setup = putt, .timed = true },
    .{ .name = "putt-short", .setup = puttShort },
    .{ .name = "putt-roll", .setup = puttRoll },
    .{ .name = "holed", .setup = holed },
    .{ .name = "slump", .setup = slump },
    .{ .name = "leap", .setup = leap },
    .{ .name = "landing", .setup = landing },
    .{ .name = "caught", .setup = caught },
    .{ .name = "birdie", .setup = birdie },
    .{ .name = "even", .setup = even },
    .{ .name = "topple", .setup = topple },
    .{ .name = "regret", .setup = regret, .study = true },
    .{ .name = "words-tee", .setup = wordsTee },
    .{ .name = "words-brag", .setup = wordsBrag },
    .{ .name = "words-jab", .setup = wordsJab },
    .{ .name = "words-shrug", .setup = wordsShrug },
    .{ .name = "words-friend", .setup = wordsFriend },
    .{ .name = "words-water", .setup = wordsWater },
    .{ .name = "words-out", .setup = wordsOut },
    .{ .name = "words-sand", .setup = wordsSand },
    .{ .name = "words-mishit", .setup = wordsMishit },
    .{ .name = "words-inspect", .setup = inspect, .study = true },
    .{ .name = "words-yip", .setup = wordsYip },
    .{ .name = "words-pure", .setup = wordsPure },
    .{ .name = "words-aside", .setup = wordsAside },
    .{ .name = "words-page", .setup = wordsPage },
    .{ .name = "words-score", .setup = wordsScore },
    .{ .name = "words-quiet", .setup = wordsQuiet },
    .{ .name = "words-nell-intro", .setup = nellIntro },
    .{ .name = "words-bram-intro", .setup = bramIntro },
    .{ .name = "words-notes", .setup = photoNotes },
    .{ .name = "words-brother", .setup = followUp(wordsTee, 0) },
    .{ .name = "words-tea", .setup = followUp(wordsTee, 2) },
    .{ .name = "words-table", .setup = followUp(wordsMove, 1) },
    .{ .name = "words-heron", .setup = followUp(bram, 0) },
    .{ .name = "words-walk", .setup = followUp(bram, 1) },
    .{ .name = "words-pose", .setup = followUp(nell, 0) },
    .{ .name = "words-album", .setup = followUp(nell, 2) },
    .{ .name = "words-contest", .setup = followUp(memberReturn(.bram, 2), 2) },
    .{ .name = "words-group", .setup = followUp(memberReturn(.nell, 2), 1) },
    .{ .name = "words-bram-return", .setup = memberReturn(.bram, 1) },
    .{ .name = "words-nell-return", .setup = memberReturn(.nell, 1) },
    .{ .name = "words-bram-golf", .setup = memberReturn(.bram, 2) },
    .{ .name = "words-nell-photo", .setup = memberReturn(.nell, 2) },
    .{ .name = "glance", .setup = glance },
    .{ .name = "card", .setup = card },
    .{ .name = "train", .setup = train },
    .{ .name = "round", .setup = round },
    .{ .name = "pickup", .setup = pickup },
    .{ .name = "survey-water", .setup = surveyWater },
    .{ .name = "turn-around", .setup = turnAround },
    .{ .name = "from-perch", .setup = fromPerch, .study = true },
    .{ .name = "save-warning", .setup = saveWarning },
    .{ .name = "narrow", .setup = narrow },
    .{ .name = "tall", .setup = tall },
};

test "a capture never overwrites a different study" {
    for (shots, 0..) |shot, i| {
        for (shots[0..i]) |earlier| try std.testing.expect(!std.ascii.eqlIgnoreCase(shot.name, earlier.name));
    }
}

fn readPixels(w: i32, h: i32) !rl.Image {
    return .{
        .data = rl.gl.cdef.rlReadScreenPixels(w, h) orelse return error.ScreenshotFailed,
        .width = w,
        .height = h,
        .mipmaps = 1,
        .format = .uncompressed_r8g8b8a8,
    };
}

pub fn run(only: ?[]const u8) !void {
    try std.fs.cwd().makePath("shots");
    const g = try std.heap.c_allocator.create(Game);
    defer std.heap.c_allocator.destroy(g);
    g.init(false);
    defer g.deinit();
    if (only) |o| if (std.mem.eql(u8, o, "motion")) return motion(g);
    var matched = false;
    for (shots) |s| {
        if (only) |o| if (std.mem.indexOf(u8, s.name, o) == null) continue;
        const width = rl.getScreenWidth();
        const height = rl.getScreenHeight();
        defer if (rl.getScreenWidth() != width or rl.getScreenHeight() != height) rl.setWindowSize(width, height);
        s.prepare(g);
        if (!matched or rl.getScreenWidth() != width or rl.getScreenHeight() != height) {
            s.draw(g);
            rl.endDrawing();
        }
        matched = true;
        s.draw(g);
        var buf: [64]u8 = undefined;
        try saveFrame(try std.fmt.bufPrint(&buf, "shots/{s}.png", .{s.name}));
    }
    if (!matched) return error.NoMatchingShot;
}

fn saveFrame(path: []const u8) !void {
    defer rl.endDrawing();
    rl.gl.rlDrawRenderBatchActive();
    const screenshot = try readPixels(rl.getRenderWidth(), rl.getRenderHeight());
    defer rl.unloadImage(screenshot);
    const png = try rl.exportImageToMemory(screenshot, ".png");
    defer rl.memFree(png.ptr);
    try std.fs.cwd().writeFile(.{ .sub_path = path, .data = png });
}

fn motion(g: *Game) !void {
    try std.fs.cwd().makePath("shots/motion");
    const Cut = enum { collar, run, heron, hearth, lens, drive, regret, jump };
    var number: usize = 0;
    for (std.enums.values(Cut), [_]usize{ 66, 96, 60, 48, 99, 126, 81, 81 }) |cut, frames| {
        g.progress = .{};
        g.round = .{};
        g.time = 0;
        switch (cut) {
            .collar => portraitGreenhorn(g),
            .run => sit(g, 8, 2, 1.35, 1.04),
            .heron => converse(g, 21.55, -8.35, 0.12),
            .hearth => {
                bram(g);
                tap(g, .a);
            },
            .lens => {
                room(g);
                wait(g, 5.87 - g.hub.speech[1].time);
            },
            .drive => tee(g),
            .regret => atCup(g, 3, 0),
            .jump => atCup(g, -2, 0),
        }
        for (0..frames) |i| {
            const seconds = @as(f32, @floatFromInt(i)) / 30;
            const slow = cut == .drive and (g.play.phase == .strike or g.play.phase == .flight or g.play.meter.stage == .closing);
            for (0..@as(usize, if (slow) 1 else 2)) |_| {
                var in = input.Input{};
                if (cut == .run and i < 61) in.move = if (i < 42) .{ 0, -1 } else .{ -1, 0 };
                if (cut == .drive) {
                    const p = &g.play;
                    if ((p.phase == .aim and i >= 7) or (p.phase == .meter and
                        ((p.meter.stage == .rising and p.meter.at >= 0.98) or
                            (p.meter.stage == .falling and see.impact(g))))) in.pressed.insert(.a);
                }
                g.update(dt, in);
            }
            switch (cut) {
                .collar => collarCamera(g),
                .heron => heronCamera(g),
                .hearth => bramCamera(g),
                .lens => framingCamera(g),
                .run => {
                    const a = 1.24 + 0.51 * m.smoothstep(0.4, 2.3, seconds);
                    g.hub.cam.target = m.add(g.hub.pos, m.v3(0, 1.06, 0));
                    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(4.16 * @sin(a), 0.22, 4.16 * @cos(a)));
                },
                .drive => {
                    if (g.play.phase == .flight and g.play.clock >= 0.06) reverseSwing(g) else faceSwing(g);
                },
                .regret, .jump => {},
            }
            g.drawWorld(false);
            var buf: [64]u8 = undefined;
            try saveFrame(try std.fmt.bufPrint(&buf, "shots/motion/{d:0>4}.png", .{number}));
            number += 1;
        }
    }
}

/// Milliseconds a frame takes at the busiest views, drawn flat out.
pub fn pace() void {
    const g = std.heap.c_allocator.create(Game) catch @panic("OOM");
    defer std.heap.c_allocator.destroy(g);
    g.init(false);
    defer g.deinit();
    for (shots) |s| if (s.timed) {
        s.prepare(g);
        var clock = std.time.Timer.start() catch unreachable;
        const frames = 120;
        for (0..frames) |_| {
            g.draw();
            rl.endDrawing();
        }
        rl.unloadImage(readPixels(1, 1) catch @panic("frame readback"));
        std.debug.print("{s}: {d:.2} ms\n", .{ s.name, @as(f64, @floatFromInt(clock.read())) / 1e6 / frames });
    };
}

fn wait(g: *Game, seconds: f32) void {
    var t: f32 = 0;
    while (t < seconds) : (t += dt) g.update(dt, .{});
}
fn tap(g: *Game, a: input.Action) void {
    var in = input.Input{};
    in.pressed.insert(a);
    g.update(dt, in);
}
fn tee(g: *Game) void {
    g.open(.hole);
    tap(g, .a);
    hush(g);
    wait(g, 1.5);
}
fn chatting(g: *const Game) bool {
    return g.scene == .hole and g.play.phase == .chat;
}
fn hush(g: *Game) void {
    until(g, "end of conversation", see.quiet);
}
fn putBall(g: *Game, x: f32, z: f32) void {
    g.play.ball = .{ .pos = g.g.seat(x, z), .dry = g.g.seat(x, z) };
    g.play.placeForShot();
    wait(g, 1.5);
}
fn strike(g: *Game, comptime power: f32) void {
    tap(g, .a);
    until(g, "power", struct {
        fn ready(state: *const Game) bool {
            const meter_state = state.play.meter;
            return meter_state.stage == .falling_unset or meter_state.at >= power;
        }
    }.ready);
    tap(g, .a);
    until(g, "impact", see.impact);
    tap(g, .a);
}

/// Dismisses dialogue while waiting for the requested state.
fn until(g: *Game, what: []const u8, done: *const fn (*const Game) bool) void {
    var t: f32 = 0;
    while (!done(g)) : (t += dt) {
        if (chatting(g)) tap(g, .b) else g.update(dt, .{});
        if (t > 40) std.debug.panic("waited for {s} in {s}, phase {s}", .{ what, @tagName(g.scene), if (g.scene == .hole) @tagName(g.play.phase) else "none" });
    }
}
const see = struct {
    fn quiet(g: *const Game) bool {
        return !chatting(g);
    }
    fn airborne(g: *const Game) bool {
        return g.play.phase == .flight;
    }
    fn almostFull(g: *const Game) bool {
        return g.play.meter.at >= 0.96;
    }
    fn club(g: *const Game) bool {
        return g.scene == .club and g.next == null and g.curtain == 0;
    }
    fn hole(g: *const Game) bool {
        return g.scene == .hole and g.next == null and g.curtain == 0;
    }
    fn aiming(g: *const Game) bool {
        return g.play.phase == .aim;
    }
    fn glanceUp(g: *const Game) bool {
        const Play = @import("play.zig").Play;
        const t = @mod(g.play.time, Play.fidget_period);
        return t >= Play.look_held[0] and t <= Play.look_held[1];
    }
    fn impact(g: *const Game) bool {
        return g.play.meter.at <= 0.008;
    }
    fn stopped(g: *const Game) bool {
        return g.play.phase == .settle;
    }
    fn dropped(g: *const Game) bool {
        return g.play.ball.fate == .holed;
    }
    fn card(g: *const Game) bool {
        return g.scene == .card;
    }
};
/// The whole loop on button presses alone, with the approach moved up beside the cup.
fn round(g: *Game) void {
    g.open(.title);
    wait(g, 1);
    tap(g, .a);
    until(g, "the club", see.club);
    g.hub.pos = g.g.seat(22, -8.6);
    for (0..40) |_| if (g.next == null) {
        tap(g, .a);
        wait(g, 0.2);
    };
    until(g, "the hole", see.hole);
    tap(g, .a);
    hush(g);
    wait(g, 1);
    strike(g, 0.99);
    until(g, "the drive to stop", see.aiming);
    const pin = g.g.pin();
    putBall(g, pin.x, pin.z + 0.8);
    strike(g, 0.10);
    until(g, "the card", see.card);
    wait(g, 2.5);
}

fn door(g: *Game) void {
    g.open(.club);
    g.hub.outsideDoor();
    wait(g, 1);
}
fn room(g: *Game) void {
    door(g);
    tap(g, .a);
    wait(g, 1.8);
}
fn hearth(g: *Game) void {
    room(g);
    const x = @import("lounge.zig").hearth_x;
    g.hub.cam.position = m.v3(x - 1.34, 1.26, -0.27);
    g.hub.cam.target = m.v3(x, 0.97, -3.36);
}
fn hearthLater(g: *Game) void {
    hearth(g);
    g.time += 0.58;
}
fn introduce(g: *Game, x: f32, z: f32) void {
    room(g);
    g.hub.pos = g.g.seat(x, z);
    tap(g, .a);
    wait(g, 3);
}
fn bramIntro(g: *Game) void {
    introduce(g, -2.3, -0.3);
}
fn nellIntro(g: *Game) void {
    introduce(g, 2.5, -0.3);
}
fn meet(g: *Game, x: f32, z: f32) void {
    introduce(g, x, z);
    tap(g, .a);
    wait(g, 3);
}
fn bram(g: *Game) void {
    meet(g, -2.3, -0.3);
}
fn nell(g: *Game) void {
    meet(g, 2.5, -0.3);
}
fn bramNear(g: *Game) void {
    meet(g, -3.72, -0.63);
}
fn nellNear(g: *Game) void {
    meet(g, 3.92, -0.60);
}
fn memberReturn(comptime who: @import("social.zig").Member, comptime visits: usize) *const fn (*Game) void {
    return struct {
        fn setup(g: *Game) void {
            room(g);
            const v = g.progress.records.visits.getPtr(who);
            for (0..visits) |_| {
                v.answer(.shrug);
                v.played(who, who.course());
            }
            g.hub.pos = g.g.seat(if (who == .bram) -2.3 else 2.5, -0.3);
            tap(g, .a);
            wait(g, 3);
            if (visits == 2) {
                tap(g, .a);
                wait(g, 3);
            }
        }
    }.setup;
}
fn photoNotes(g: *Game) void {
    room(g);
    g.progress.rapport.answer(.brag, true);
    g.progress.rapport.finish(0);
    const v = g.progress.records.visits.getPtr(.nell);
    v.answer(.brag);
    v.played(.nell, 2);
    v.answer(.shrug);
    tap(g, .survey);
}
fn clubBook(g: *Game) void {
    room(g);
    befriend(g);
    g.progress.records.visits.getPtr(.bram).answer(.jab);
    g.progress.records.visits.getPtr(.nell).answer(.shrug);
    g.progress.records.visits.getPtr(.bram).played(.bram, 1);
    tap(g, .survey);
}
fn chooseCourse(g: *Game) void {
    g.open(.club);
    g.progress.records.finish(3, 1, null);
    g.progress.records.finish(4, -1, null);
    g.progress.records.finish(5, 2, 2);
    g.menu = .{ .page = .courses_list, .course = 1 };
}
fn courseTee(comptime index: usize) *const fn (*Game) void {
    return struct {
        fn make(g: *Game) void {
            g.round.index = index;
            tee(g);
        }
    }.make;
}
fn totalCard(g: *Game) void {
    g.round = .{ .index = 5, .full = true, .total = 1 };
    tee(g);
    g.play.strokes = 4;
    g.play.ball.fate = .holed;
    g.open(.card);
    wait(g, 2);
}

fn title(g: *Game) void {
    g.open(.title);
}
fn titleDrift(g: *Game) void {
    title(g);
    wait(g, 14.28);
}
fn club(g: *Game) void {
    g.open(.club);
    wait(g, 0.5);
}
fn facade(g: *Game) void {
    club(g);
    g.hub.pos = g.g.seat(-4, -2.4);
    wait(g, 1.2);
    g.hub.cam.position = m.add(g.g.seat(10, 6), m.v3(0, 4.8, 0));
    g.hub.cam.target = m.add(g.g.seat(0, -18), m.v3(0, 5.35, 0));
    g.hub.cam.fovy = 36;
}
fn threshold(g: *Game) void {
    door(g);
    g.hub.cam.position = m.add(g.g.seat(-2.6, -7.4), m.v3(0, 1.4, 0));
    g.hub.cam.target = m.add(g.g.seat(0.32, -13), m.v3(0, 1.36, 0));
    g.hub.cam.fovy = 39;
}
fn booth(g: *Game) void {
    club(g);
    g.hub.cam.position = m.add(g.g.seat(30.3, -6.7), m.v3(0, 1.64, 0));
    g.hub.cam.target = m.add(g.g.seat(25.32, -12), m.v3(0, 1.56, 0));
    g.hub.cam.fovy = 36;
}
/// Close on one of the cast from `turn` radians round.
fn sit(g: *Game, x: f32, z: f32, turn: f32, high: f32) void {
    g.open(.club);
    g.hub.pos = g.g.seat(8, 2);
    g.hub.yaw = std.math.pi;
    wait(g, 1);
    const at = m.add(g.g.seat(x, z), m.v3(0, high, 0));
    g.hub.cam.target = at;
    g.hub.cam.position = m.add(at, m.v3(@sin(turn) * 5.4, 0.7, @cos(turn) * 5.4));
}
fn portraitGreenhorn(g: *Game) void {
    g.open(.club);
    g.hub.pos = g.g.seat(-18, -13);
    g.hub.yaw = std.math.pi + 0.36;
    wait(g, 1);
    collarCamera(g);
}
fn collarCamera(g: *Game) void {
    g.hub.cam.target = m.add(g.hub.pos, m.v3(-0.41, 1.38, 0));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(0.68, -0.43, 2.65));
}
fn portraitOdette(g: *Game) void {
    sit(g, host.x, host.z, 0, 1.86);
    heronCamera(g);
}
fn heronCamera(g: *Game) void {
    g.hub.cam.target = m.add(g.g.seat(host.x, host.z), m.v3(-0.46, 1.86, 0));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(1.0, -0.50, 2.9));
}
fn portraitBram(g: *Game) void {
    bram(g);
    bramCamera(g);
}
fn bramCamera(g: *Game) void {
    g.hub.cam.target = m.v3(-3.78, 1.32, -1.87);
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(-0.16, 0.13, 2.77));
}
fn portraitNell(g: *Game) void {
    nell(g);
    g.hub.cam.target = m.v3(4.24, 1.65, -1.84);
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(0.03, 0.10, 3.56));
}
fn nellFraming(g: *Game) void {
    room(g);
    wait(g, 7.4 - g.hub.speech[1].time);
    framingCamera(g);
}
fn secondExposure(g: *Game) void {
    room(g);
    wait(g, 7.96 - g.hub.speech[1].time);
    g.hub.cam.target = m.v3(3.67, 1.58, -1.63);
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(-1.82, 0.34, 1.94));
}
fn framingCamera(g: *Game) void {
    g.hub.cam.target = m.v3(3.68, 1.61, -1.84);
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(0.87, 0.13, 3.32));
}
fn heroFront(g: *Game) void {
    sit(g, 8, 2, 0.15, 0.95);
}
fn heroSide(g: *Game) void {
    sit(g, 8, 2, 1.38, 0.95);
}
fn heroBack(g: *Game) void {
    sit(g, 8, 2, 2.8, 0.95);
}
fn stride(g: *Game) void {
    midStride(g, 0.23);
}
fn midStride(g: *Game, phase: f32) void {
    sit(g, 8, 2, 1.35, 0.95);
    const cam = g.hub.cam;
    const distance = @import("figure.zig").Gait.strideLength(1) * (1 + phase);
    const duration = distance / @import("hub.zig").speed;
    g.hub.pos = g.g.seat(8, 2 - distance);
    var t: f32 = 0;
    while (t < duration) : (t += dt) g.update(@min(dt, duration - t), .{ .move = .{ 0, -1 } });
    g.hub.cam = cam;
}
fn odetteFront(g: *Game) void {
    sit(g, host.x, host.z, -0.16, 1.25);
}
fn recovery(g: *Game) void {
    midStride(g, 0.42);
}
fn strideLeft(g: *Game) void {
    midStride(g, 0.74);
}
fn strideTurn(g: *Game) void {
    g.open(.club);
    for (0..42) |_| g.update(dt, .{ .move = .{ 1, 0 } });
    for (0..4) |_| g.update(dt, .{ .move = .{ 0, -1 } });
    g.hub.cam.target = m.add(g.hub.pos, m.v3(0, 1, 0));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(-0.25, 0.14, 4.3));
}
fn strideStop(g: *Game) void {
    strideTurn(g);
    const cam = g.hub.cam;
    wait(g, 0.10);
    g.hub.cam = cam;
}
fn crosswind(g: *Game) void {
    strideTurn(g);
    for (0..6) |_| g.update(dt, .{ .move = .{ 0, -1 } });
    g.hub.cam.target = m.add(g.hub.pos, m.v3(0, 1.06, 0));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(1.74, 0.32, -3.50));
}
fn odetteSide(g: *Game) void {
    sit(g, host.x, host.z, 0.95, 1.25);
}
fn odetteBack(g: *Game) void {
    sit(g, host.x, host.z, -2.9, 1.25);
}
fn converse(g: *Game, x: f32, z: f32, duration: f32) void {
    g.open(.club);
    g.hub.pos = g.g.seat(x, z);
    tap(g, .a);
    wait(g, duration);
}
fn speaking(g: *Game) void {
    converse(g, 22, -8.6, 0.98);
}
fn odetteTurn(g: *Game) void {
    converse(g, 23.1, -12.45, 0.08);
    g.hub.cam.target = m.add(g.g.seat(host.x, host.z), m.v3(-0.32, 1.25, -0.53));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(-4.60, 0.7, 2.85));
}
fn talkNear(g: *Game) void {
    converse(g, 22.55, -9.75, 2);
}
fn talkFar(g: *Game) void {
    converse(g, 21.55, -8.35, 2);
}
fn talk(g: *Game) void {
    converse(g, 22, -8.6, 3);
    tap(g, .a);
    wait(g, 3);
    tap(g, .a);
    wait(g, 3);
}
fn behind(g: *Game) void {
    g.open(.club);
    g.hub.pos = g.g.seat(-3, -28.5);
    wait(g, 2);
}
fn stroll(g: *Game) void {
    g.open(.club);
    for (0..90) |_| g.update(dt, .{ .move = .{ 1, 0 } });
}
fn eaves(g: *Game) void {
    g.open(.club);
    g.hub.pos = g.g.seat(5, -29);
    for (0..90) |_| g.update(dt, .{ .move = .{ 0, -1 } });
}
fn flyover(g: *Game) void {
    g.open(.hole);
    wait(g, 1.2);
}
fn tee1(g: *Game) void {
    tee(g);
}
fn meter(g: *Game) void {
    tee(g);
    tap(g, .a);
    until(g, "power", see.almostFull);
}
fn contact(g: *Game) void {
    tee(g);
    strike(g, 0.99);
    until(g, "launch", see.airborne);
}
fn finish(g: *Game) void {
    contact(g);
    wait(g, 0.62);
}
fn kit(g: *Game) void {
    tee(g);
    const p = &g.play;
    const dir = m.heading(p.yaw);
    const right = m.rightOf(dir);
    const pack = @import("play.zig").Play.bagSpot(m.mad(p.from, right, -@import("figure.zig").stance), dir);
    p.cam.target = m.add(pack, m.v3(0, 0.81, 0));
    p.cam.position = m.add(m.mad(m.mad(p.cam.target, dir, -1.74), right, 0.72), m.v3(0, 0.51, 0));
}

fn faceSwing(g: *Game) void {
    const p = &g.play;
    const at = m.mad(p.from, m.rightOf(m.heading(p.yaw)), -@import("figure.zig").stance);
    p.cam.target = m.add(at, m.v3(0, 1.03, 0));
    p.cam.position = m.add(p.cam.target, m.v3(3.55, 0.54, 1.78));
}
fn top(g: *Game) void {
    tee(g);
    strike(g, 0.99);
    faceSwing(g);
    const cam = &g.play.cam;
    cam.position = m.add(cam.target, m.v3(2.86, -0.40, 2.84));
}
fn impact(g: *Game) void {
    contact(g);
    faceSwing(g);
}
fn bank(g: *Game) void {
    tee(g);
    putBall(g, 22, -236);
    strike(g, 0.99);
    until(g, "launch", see.airborne);
    faceSwing(g);
}
fn reverseSwing(g: *Game) void {
    faceSwing(g);
    const cam = &g.play.cam;
    cam.position = m.add(cam.target, m.v3(-3.25, 0.48, -2.4));
}
fn lip(g: *Game) void {
    tee(g);
    putBall(g, 48, -331);
    const p = &g.play;
    const dir = m.heading(p.yaw);
    const right = m.rightOf(dir);
    p.cam.target = m.add(m.mad(p.from, right, -0.65), m.v3(0, 0.30, 0));
    p.cam.position = m.add(m.mad(m.mad(p.cam.target, dir, -0.85), right, 1.65), m.v3(0, 0.14, 0));
}
fn divot(g: *Game) void {
    bunker(g);
    strike(g, 0.99);
    until(g, "launch", see.airborne);
    wait(g, 0.12);
    const cam = &g.play.cam;
    const dir = m.heading(g.play.yaw);
    cam.target = m.add(g.play.from, m.v3(0, 0.73, 0));
    cam.position = m.add(m.mad(m.mad(cam.target, dir, -1.55), m.rightOf(dir), 2.5), m.v3(0, 0.14, 0));
}
fn through(g: *Game) void {
    contact(g);
    wait(g, 0.16);
    reverseSwing(g);
}
fn follow(g: *Game) void {
    finish(g);
    reverseSwing(g);
}
fn flight(g: *Game) void {
    contact(g);
    wait(g, 2.4);
}
fn odetteFlight(g: *Game) void {
    finish(g);
    const p = &g.play;
    const dir = m.heading(p.yaw);
    p.cam.target = m.add(m.mad(p.beside, dir, 0.36), m.v3(0, 1.38, 0));
    p.cam.position = m.add(m.mad(m.mad(p.cam.target, dir, 1.45), m.rightOf(dir), -3.68), m.v3(0, -0.84, 0));
}
fn rest(g: *Game) void {
    contact(g);
    until(g, "the drive to stop", see.stopped);
    wait(g, 1.4);
}
fn survey(g: *Game) void {
    tee(g);
    lookAhead(g);
}
fn lookAhead(g: *Game) void {
    var in = input.Input{};
    in.held.insert(.survey);
    for (0..90) |_| g.update(dt, in);
}
fn approach(g: *Game) void {
    tee(g);
    putBall(g, 8, -244);
}
fn pennant(g: *Game) void {
    tee(g);
    const at = g.g.pin();
    g.play.cam.position = m.add(at, m.v3(5.7, 1.45, 2.8));
    g.play.cam.target = m.add(at, m.v3(0, 1.88, 0));
}
fn shore(g: *Game) void {
    tee(g);
    g.play.cam.position = m.add(g.g.seat(1.5, -275), m.v3(0, 2.3, 0));
    g.play.cam.target = g.g.seat(-13, -295);
}
fn shallows(g: *Game) void {
    tee(g);
    const level = g.g.layout.water_y;
    g.play.cam.position = m.v3(-1.27, level + 0.56, -279.79);
    g.play.cam.target = m.v3(-1.99, level + 0.21, -281.84);
    g.play.cam.fovy = 37;
}
fn boughs(comptime kind: @import("ground.zig").TreeKind, comptime close: bool) *const fn (*Game) void {
    return struct {
        fn setup(g: *Game) void {
            tee(g);
            const view = g.g.seat(0, if (kind == .birch) -274 else -122);
            var best: f32 = 1000;
            for (g.g.trees) |tree| {
                if (tree.kind != kind or tree.lone) continue;
                const d = m.distXZ(tree.base, view);
                if (d >= best) continue;
                best = d;
                const forward = m.norm(m.flat(m.sub(view, tree.base)));
                const at = m.mad(tree.base, m.up3, tree.size * @as(f32, if (close) 7.7 else 6.6));
                g.play.cam.target = at;
                g.play.cam.position = m.mad(m.mad(tree.base, forward, tree.size * @as(f32, if (close) 6.3 else 17.4)), m.up3, tree.size * 1.45);
                g.play.cam.fovy = if (close) 47 else 50;
                g.play.wind = if (close) m.scale(m.rightOf(forward), 12) else m.zero3;
            }
            std.debug.assert(best < 1000);
        }
    }.setup;
}
fn milkmaid(g: *Game) void {
    tee(g);
    for (g.g.layout.monuments) |o| if (o.kind == .milkmaid) {
        const foot = g.g.seat(o.x, o.z);
        g.play.cam.position = m.add(foot, o.place(m.v3(-6.7, 3.5, 19.4)));
        g.play.cam.target = m.add(foot, o.place(m.v3(0, 14, 0)));
        g.play.cam.fovy = 43;
        return;
    };
    unreachable;
}
fn landmark(comptime index: usize) *const fn (*Game) void {
    return struct {
        fn setup(g: *Game) void {
            g.round.index = index;
            tee(g);
            const o = g.g.layout.monuments[0];
            const foot = g.g.seat(o.x, o.z);
            g.play.cam.position = m.add(foot, o.place(if (o.kind == .bell) m.v3(8, 7.2, 23) else m.v3(-8, 4.3, 26)));
            g.play.cam.target = m.add(foot, o.place(m.v3(0, if (o.kind == .bell) 9 else 10.9, 0)));
            g.play.cam.fovy = 50;
        }
    }.setup;
}
fn bunker(g: *Game) void {
    tee(g);
    putBall(g, 49, -329);
}
fn putt(g: *Game) void {
    tee(g);
    putBall(g, 28, -329);
}
fn puttShort(g: *Game) void {
    tee(g);
    const cup = g.g.pin();
    putBall(g, cup.x + 1.2, cup.z + 2.8);
}
fn puttRoll(g: *Game) void {
    putt(g);
    strike(g, 0.33);
    wait(g, 0.92);
    if (g.play.phase != .flight) @panic("expected a rolling putt");
}
fn atCup(g: *Game, over_par: i32, seconds: f32) void {
    putt(g);
    g.play.strokes = @intCast(g.g.layout.par + over_par);
    g.play.ball.pos = g.g.pin();
    g.play.ball.strike(.{ .vel = m.v3(0.1, 0, 0), .lift = 0 });
    g.play.phase = .flight;
    until(g, "the ball to drop", see.dropped);
    wait(g, seconds);
}
fn holed(g: *Game) void {
    atCup(g, -2, 1.05);
}
fn slump(g: *Game) void {
    atCup(g, 1, 1.05);
}
fn leap(g: *Game) void {
    atCup(g, -2, 0.42);
}
fn landing(g: *Game) void {
    atCup(g, -2, 0.78);
}
fn caught(g: *Game) void {
    atCup(g, -2, 2.0);
}
fn birdie(g: *Game) void {
    atCup(g, -1, 1.05);
}
fn even(g: *Game) void {
    atCup(g, 0, 1.2);
}
fn topple(g: *Game) void {
    atCup(g, 3, 2.4);
}
fn regret(g: *Game) void {
    atCup(g, 3, 1.45);
    const cam = &g.play.cam;
    cam.position = m.mix(cam.target, cam.position, 0.68);
    cam.target.y += 0.23;
}
fn wordsTee(g: *Game) void {
    g.open(.hole);
    tap(g, .a);
    wait(g, 2.4);
}
fn answer(g: *Game, tone: Tone) void {
    wordsTee(g);
    for (g.play.talk.?.script.replies, 0..) |r, i| if (r.tone == tone) {
        g.play.talk.?.pick = i;
    };
    tap(g, .a);
    wait(g, 3);
}
fn followUp(comptime setup: *const fn (*Game) void, comptime pick: usize) *const fn (*Game) void {
    return struct {
        fn capture(g: *Game) void {
            setup(g);
            const t = if (g.scene == .hole) &g.play.talk.? else &g.hub.talk.?.t;
            t.pick = pick;
            tap(g, .a);
            wait(g, 3);
            const next = t.script.replies[pick].follow.?;
            for (next.lines) |_| {
                tap(g, .a);
                wait(g, 3);
            }
            if (!t.asking() or t.current() != next) @panic("missing follow-up");
        }
    }.capture;
}
fn wordsMove(g: *Game) void {
    g.progress.rapport.answer(.shrug, true);
    g.progress.rapport.finish(0);
    wordsTee(g);
}
fn wordsBrag(g: *Game) void {
    answer(g, .brag);
}
fn wordsJab(g: *Game) void {
    answer(g, .jab);
}
fn wordsShrug(g: *Game) void {
    answer(g, .shrug);
}
fn befriend(g: *Game) void {
    const banter = @import("banter.zig");
    g.progress.rounds = banter.arc;
    for (0..banter.arc) |_| {
        g.progress.rapport.answer(.jab, true);
        g.progress.rapport.finish(1);
    }
}
fn wordsFriend(g: *Game) void {
    befriend(g);
    wordsTee(g);
}
fn wordsQuiet(g: *Game) void {
    g.progress.rapport.answer(.jab, true);
    g.progress.rapport.finish(0);
    wordsTee(g);
}
/// Leaves the ball at `x`, `z` after a shot off `from` and lets Odette notice.
fn incident(g: *Game, from: [2]f32, at: [2]f32, fate: @import("ball.zig").Fate, miss: f32) void {
    startIncident(g, from, at, fate, miss);
    wait(g, 2.4);
}
fn startIncident(g: *Game, from: [2]f32, at: [2]f32, fate: @import("ball.zig").Fate, miss: f32) void {
    tee(g);
    putBall(g, from[0], from[1]);
    const p = &g.play;
    p.shot = .{ .club = p.club, .mode = p.mode, .yaw = p.yaw, .power = 1, .miss = miss, .half = 0.05 };
    p.ball.pos = g.g.seat(at[0], at[1]);
    p.ball.fate = fate;
    p.strokes = 1;
    p.phase = .settle;
    until(g, "a word", chatting);
}
fn wordsWater(g: *Game) void {
    incident(g, .{ 2, -236 }, .{ -8, -290 }, .water, 0.01);
}
fn wordsOut(g: *Game) void {
    incident(g, .{ 0, 0 }, .{ -70, -150 }, .out, 0.01);
}
fn wordsSand(g: *Game) void {
    incident(g, .{ 8, -244 }, .{ 49, -329 }, .rest, 0.01);
}
fn wordsMishit(g: *Game) void {
    incident(g, .{ 0, 0 }, .{ 20, -90 }, .rest, 0.2);
}
fn inspect(g: *Game) void {
    startIncident(g, .{ 0, 0 }, .{ 20, -90 }, .rest, 0.2);
    wait(g, 1.3);
}
fn wordsYip(g: *Game) void {
    incident(g, .{ 35.0, -336.6 }, .{ 33.4, -339.2 }, .rest, 0.01);
}
fn wordsPure(g: *Game) void {
    incident(g, .{ 0, 0 }, .{ -5, -195 }, .rest, 0);
}
fn wordsAside(g: *Game) void {
    wordsOut(g);
    hush(g);
    const p = &g.play;
    p.shot = .{ .club = p.club, .mode = p.mode, .yaw = p.yaw, .power = 1, .half = 0.05 };
    p.ball.fate = .out;
    p.phase = .settle;
    until(g, "an aside", chatting);
    wait(g, 0.8);
}
fn wordsPage(g: *Game) void {
    befriend(g);
    converse(g, 22, -8.6, 3);
    tap(g, .a);
    wait(g, 3);
    tap(g, .a);
    wait(g, 3);
}
fn wordsScore(g: *Game) void {
    g.progress.rapport.answer(.brag, true);
    g.progress.rapport.finish(-1);
    converse(g, 22, -8.6, 3);
}
fn glance(g: *Game) void {
    tee(g);
    until(g, "glance", see.glanceUp);
}
fn card(g: *Game) void {
    tee(g);
    g.play.strokes = 3;
    g.play.ball.fate = .holed;
    g.progress.golfer.xp = 20;
    g.open(.card);
    wait(g, 3);
}
fn pickup(g: *Game) void {
    tee(g);
    g.play.strokes = g.play.limit() - 1;
    g.play.ball.fate = .out;
    g.play.phase = .settle;
    g.play.clock = 0;
    until(g, "the practice card", see.card);
    wait(g, 3);
}
fn practice(g: *Game) void {
    g.round = .{ .full = true, .index = 1, .total = 3 };
    g.progress.golfer.xp = g.progress.golfer.goal() - 1;
    tee(g);
    const pin = g.g.pin();
    putBall(g, pin.x, pin.z + 1.2);
    g.play.strokes = g.play.limit();
    g.play.ball.pos = pin;
    g.play.ball.strike(.{ .vel = m.v3(0.1, 0, 0), .lift = 0 });
    g.play.phase = .flight;
    until(g, "the ball to drop", see.dropped);
    until(g, "the practice card", see.card);
    std.debug.assert(g.round.practice and g.progress.golfer.points > 0);
    wait(g, 3);
}
fn surveyWater(g: *Game) void {
    tee(g);
    putBall(g, -12, -220);
    g.play.yaw = 0;
    g.play.club = .sw;
    g.play.mode = .short;
    lookAhead(g);
}
fn turnAround(g: *Game) void {
    befriend(g);
    tee(g);
    for (0..310) |_| g.update(dt, .{ .move = .{ -1, 0 } });
    wait(g, 1);
}
fn fromPerch(g: *Game) void {
    g.open(.club);
    g.hub.pos = g.g.seat(24.79, -10.54);
    wait(g, 2);
    tap(g, .a);
    wait(g, 0.08);
    g.hub.cam.target = m.add(g.g.seat(host.x, host.z), m.v3(0.35, 1.25, 0));
    g.hub.cam.position = m.add(g.hub.cam.target, m.v3(0.3, 0.35, 4.5));
}
fn saveWarning(g: *Game) void {
    title(g);
    g.saving = .disabled;
}
fn tall(g: *Game) void {
    rl.setWindowSize(720, 960);
    tee(g);
}
fn narrow(g: *Game) void {
    rl.setWindowSize(960, 720);
    tee(g);
}
fn train(g: *Game) void {
    card(g);
    g.open(.train);
    wait(g, 0.5);
}
