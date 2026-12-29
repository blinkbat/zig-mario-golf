const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const gfx = @import("gfx.zig");
const ground = @import("ground.zig");
const book = @import("club_book.zig");
const courses = @import("courses.zig");
const scenery = @import("scenery.zig");
const figure = @import("figure.zig");
const golfer = @import("golfer.zig");
const audio = @import("audio.zig");
const ui = @import("ui.zig");
const save = @import("save.zig");
const input = @import("input.zig");
const Play = @import("play.zig").Play;
const powers_per_round = @import("play.zig").powers_per_round;
const Hub = @import("hub.zig").Hub;
const alloc = std.heap.c_allocator;

pub const Scene = enum { title, club, lounge, hole, card, train };
const Paused = enum { back, leave };

pub const Game = struct {
    r: gfx.Renderer,
    trees: scenery.TreeMeshes,
    g: ground.Ground = undefined,
    stage: gfx.Stage = undefined,
    loaded: bool = false,
    saving: enum { enabled, disabled, capture },

    scene: Scene = .title,
    next: ?Scene = null,
    curtain: f32 = 1,
    time: f32 = 0,
    since: f32 = 0,
    paused: ?Paused = null,

    progress: save.Progress,
    hub: Hub = undefined,
    play: Play = undefined,
    fabric: @import("drape.zig").Fabric = .{},

    powers: u8 = powers_per_round,
    before: golfer.Golfer = .{},
    earned: u32 = 0,
    choice: usize = 0,
    menu: book.Menu = .{},
    round: book.Round = .{},

    /// Builds in place: the hub and the hole keep pointers into this struct.
    pub fn init(s: *Game, saving: bool) void {
        s.* = .{ .r = gfx.Renderer.init(), .trees = scenery.treeMeshes(), .saving = if (saving) .enabled else .capture, .progress = .{} };
        if (saving) s.progress = save.read(std.fs.cwd()) catch |err| blk: {
            std.log.err("Cannot read " ++ save.path ++ " ({s}). Saving disabled to preserve it.", .{@errorName(err)});
            s.saving = .disabled;
            break :blk .{};
        };
        s.open(.title);
    }

    pub fn deinit(s: *Game) void {
        s.stage.deinit();
        s.g.deinit();
        for (s.trees) |mesh| rl.unloadMesh(mesh);
        s.r.deinit();
    }

    fn load(s: *Game, layout: *const ground.Layout) void {
        if (s.loaded and s.g.layout == layout) return;
        if (s.loaded) {
            s.stage.deinit();
            s.g.deinit();
        }
        s.g = ground.Ground.init(alloc, layout) catch @panic("OOM");
        s.stage = scenery.stage(&s.g, &s.trees);
        s.loaded = true;
        s.r.castStatic(&s.stage);
    }

    fn keep(s: *Game) void {
        if (s.saving == .enabled) save.write(std.fs.cwd(), &s.progress) catch |err| std.log.err("Cannot save progress ({s})", .{@errorName(err)});
    }

    fn seed(s: *const Game) u64 {
        return if (s.saving == .capture) 7 else @truncate(@as(u128, @bitCast(std.time.nanoTimestamp())));
    }

    pub fn open(s: *Game, scene: Scene) void {
        if (scene != .card and scene != .train) s.fabric = .{};
        s.since = 0;
        const previous = s.scene;
        s.scene = scene;
        switch (scene) {
            .title, .club, .lounge => {
                s.load(if (scene == .lounge) &courses.lounge else &courses.club);
                s.hub = Hub.init(&s.g, &s.progress, .greenhorn);
                if (previous == .lounge and scene == .club) s.hub.outsideDoor();
                if (scene == .title) {
                    s.hub.pos = s.g.seat(-4.6, -2.7);
                    s.hub.yaw = 0.48;
                }
                audio.setTune(.club);
            },
            .hole => {
                s.load(courses.holes[s.round.index]);
                if (!s.round.full or s.round.index % courses.per_course == 0) s.powers = powers_per_round;
                s.play = Play.init(&s.g, &s.progress.golfer, &s.powers, s.seed());
                s.play.practice_at = s.round.practiceAt();
                s.play.map = &s.stage;
                s.play.join(&s.progress.rapport);
                audio.setTune(.course);
            },
            .card => {
                const score = s.play.overPar();
                s.round.card(&s.progress, score, s.play.ball.fate == .holed);
                const credit = if (s.round.practice) golfer.practice_xp else golfer.result(s.play.strokes, s.g.layout.par).xp;
                s.reward(credit + @as(u32, if (s.play.greens_hit) 5 else 0));
            },
            .train => s.choice = 0,
        }
    }

    fn reward(s: *Game, xp: u32) void {
        s.before = s.progress.golfer;
        s.earned = xp;
        s.progress.golfer.earn(xp);
        s.keep();
    }

    fn go(s: *Game, scene: Scene) void {
        if (s.next == null) s.next = scene;
    }
    /// Where the flow heads once the current card is put away.
    fn onward(s: *Game) void {
        if (s.progress.golfer.points > 0) return s.open(.train);
        s.go(if (s.round.more()) .hole else .club);
    }

    pub fn update(s: *Game, dt: f32, raw: input.Input) void {
        defer if (s.loaded) s.fabric.update(s.player().mount(), s.wind(), s.time, dt);
        s.time += dt;
        if (raw.mute) audio.music_on = !audio.music_on;
        audio.tick();
        if (s.next) |n| {
            s.curtain += dt * 3.2;
            if (s.curtain >= 1) {
                s.next = null;
                if (n == .hole and (s.scene == .card or s.scene == .train)) s.round.index += 1;
                s.open(n);
                s.curtain = 1;
            }
            return;
        }
        s.curtain = @max(0, s.curtain - dt * 2.4);
        const previous = s.since;
        s.since += dt;
        if (s.menu.page != null) {
            if (s.menu.update(raw)) |round| {
                s.round = round;
                s.go(.hole);
            }
            return;
        }
        if (s.paused) |*choice| {
            if (raw.step[1] != 0) choice.* = if (choice.* == .back) .leave else .back;
            if (raw.hit(.pause) or raw.hit(.b)) {
                s.paused = null;
            } else if (raw.hit(.a)) {
                const leave = choice.* == .leave;
                s.paused = null;
                if (leave) s.go(if (s.scene == .club) .title else .club);
            }
            return;
        }
        if (raw.hit(.pause) and (s.scene == .club or s.scene == .lounge or s.scene == .hole)) {
            s.paused = .back;
            return;
        }
        switch (s.scene) {
            .title => {
                s.hub.time += dt;
                if (raw.hit(.a) and s.since > 0.3) {
                    audio.play(.confirm);
                    s.go(.club);
                }
            },
            .club, .lounge => switch (s.hub.update(dt, raw)) {
                .none => if (s.hub.talk == null and s.progress.golfer.points > 0) s.open(.train),
                .tee_off => s.menu.page = .courses_list,
                .door => s.go(if (s.scene == .club) .lounge else .club),
                .journal => s.menu.page = .book,
                .chatted => s.keep(),
                .clover => {
                    s.progress.clover = true;
                    s.progress.golfer.gainLevel();
                    audio.play(.level);
                    s.keep();
                },
            },
            .hole => {
                s.play.update(dt, raw);
                if (s.play.phase == .over) s.open(.card);
            },
            .card => {
                s.play.time += dt;
                const advance = raw.hit(.a) and s.since > 0.6;
                const skip = advance and s.since < count_time;
                if (skip) s.since = count_time;
                if (s.levelled() and previous < count_time and s.since >= count_time) audio.play(.level);
                if (advance and !skip) {
                    audio.play(.confirm);
                    s.onward();
                }
            },
            .train => {
                const n: i32 = comptime std.enums.values(golfer.Stat).len;
                if (raw.step[1] != 0) {
                    s.choice = @intCast(@mod(@as(i32, @intCast(s.choice)) - raw.step[1], n));
                    audio.play(.tick);
                }
                if (raw.hit(.a) and s.since > 0.4) {
                    s.progress.golfer.train(@enumFromInt(s.choice));
                    audio.play(.good);
                    s.keep();
                    s.since = 0;
                    if (s.progress.golfer.points == 0) if (s.atClub()) {
                        s.scene = if (s.g.layout.indoor) .lounge else .club;
                    } else s.onward();
                }
            },
        }
    }

    const count_time = 1.6;
    fn levelled(s: *const Game) bool {
        return s.progress.golfer.level > s.before.level;
    }

    fn atClub(s: *const Game) bool {
        return s.g.layout.par == 0;
    }

    fn player(s: *const Game) figure.Rig {
        return if (s.atClub()) s.hub.player() else s.play.player();
    }

    fn wind(s: *const Game) m.Vec3 {
        return if (s.g.layout.indoor) m.zero3 else if (s.atClub()) Hub.breeze else s.play.wind;
    }

    pub fn drawWorld(s: *Game, guides: bool) void {
        ui.begin();
        const cam = if (s.scene == .title) s.titleCamera() else if (s.atClub()) s.hub.cam else s.play.cam;
        const breeze = s.wind();
        const rig = s.player();
        s.fabric.update(rig.mount(), breeze, s.time, 0);
        const focus = if (s.atClub()) m.add(s.hub.pos, m.v3(0, 1, 0)) else s.play.castFocus();
        s.r.beginCast(focus, s.time, breeze);
        if (!s.atClub() and m.distXZ(focus, s.g.tee()) < 18)
            s.r.draw(s.stage.props, rl.math.matrixIdentity(), rl.Color.white);
        s.actors(&rig);
        s.r.endCast();

        s.r.begin(cam, &s.stage, s.time, breeze);
        const reading = guides and s.scene == .hole and s.play.putting() and s.play.addressing();
        s.r.readGreen(if (reading) s.play.ball.pos else null, s.g.pin());
        s.stage.draw(&s.r, cam);
        s.actors(&rig);
        scenery.drawLife(&s.r, &s.g, s.time);
        const around = if (s.atClub()) s.hub.pos else if (s.play.phase == .flight) s.play.ball.pos else m.mad(s.play.ball.pos, m.heading(s.play.yaw), 9);
        if (!s.g.layout.indoor) scenery.drawWind(&s.r, &s.g, cam.position, around, breeze, s.time);
        s.stage.drawWater(&s.r);
        if (guides and s.scene == .hole) s.play.drawGuides(&s.r);
        s.r.end(cam);
        rl.beginDrawing();
        rl.clearBackground(ui.ink);
        s.r.develop(s.scene == .title);
    }

    pub fn draw(s: *Game) void {
        s.drawWorld(true);
        switch (s.scene) {
            .title => s.drawTitle(),
            .club, .lounge => if (s.menu.page != null) s.menu.draw(&s.progress) else s.hub.drawHud(),
            .hole => s.play.drawHud(),
            .card => s.drawCard(),
            .train => s.drawTrain(),
        }
        if (s.paused) |choice| s.drawPause(choice);
        if (s.saving == .disabled and s.scene == .title) ui.label(.body, "Cannot read " ++ save.path ++ ". Saving is off.", ui.wide / 2, 580, 24, ui.cream, .center);
        if (s.curtain > 0) ui.veil(ui.fade(ui.ink, m.smoothstep(0, 1, s.curtain)));
    }

    fn actors(s: *Game, rig: *const figure.Rig) void {
        if (!s.r.casting) s.r.ink(true);
        figure.drawGolfer(&s.r, rig, &s.fabric, &s.g);
        if (rig.packFrame()) |pack| figure.slung(&s.r, pack);
        if (s.atClub()) s.hub.drawActors(&s.r) else s.play.drawActors(&s.r);
    }

    fn titleCamera(s: *const Game) rl.Camera3D {
        const a = 0.052 * @sin(s.time * 0.11) + 0.103;
        const at = s.g.seat(0, -12);
        return .{ .position = m.add(at, m.v3(@sin(a) * 34, 8.8, @cos(a) * 34)), .target = m.add(at, m.v3(0, 6.8, 0)), .up = m.up3, .fovy = 42, .projection = .perspective };
    }

    fn drawTitle(s: *const Game) void {
        const cx = ui.wide / 2;
        ui.printed(.title, "Greenhorn", cx, 36, 158, ui.cream, .center);
        const title = courses.course_name;
        const width = ui.width(.body, title, 30) + 152;
        ui.cut(cx - width / 2, 186, width, 42, ui.fade(ui.ink, 0.96), 2);
        ui.text(.body, title, cx, 192, 30, ui.cream, .center);
        for ([_]f32{ -1, 1 }) |side| ui.fern(cx + side * (width / 2 - 14), 207, -side, ui.gold);

        const key = input.glyph(.a);
        const w = ui.keyWidth(key) + 14 + ui.width(.title, "Enter club", 32);
        const y = 649 + 1.8 * @sin(2 * s.time);
        ui.cut(cx - w / 2 - 14, y - 8, w + 28, 48, ui.ink, 1.7);
        const k = ui.key(key, cx - w / 2, y + 3);
        ui.text(.title, "Enter club", cx - w / 2 + k + 14, y, 32, ui.cream, .left);
    }

    fn drawPause(_: *const Game, choice: Paused) void {
        ui.veil(ui.fade(ui.ink, 0.5));
        const x = ui.wide / 2 - 150;
        ui.panel(x, 270, 300, 150);
        const labels = std.EnumArray(Paused, [:0]const u8).init(.{ .back = "Keep playing", .leave = "Walk away" });
        for (std.enums.values(Paused), 0..) |action, i| {
            const label = labels.get(action);
            const on = choice == action;
            const y = 292 + 54 * @as(f32, @floatFromInt(i));
            if (on) ui.strip(x + 22, y, 256, 46, ui.coral);
            ui.text(.title, label, ui.wide / 2, y + 9, 28, if (on) ui.cream else ui.ink, .center);
        }
    }

    fn drawExperience(s: *const Game, x: f32, y: f32, w: f32) void {
        var buf: [48]u8 = undefined;
        const t = m.smoothstep(0.5, count_time, s.since);
        var shown = s.before;
        shown.earn(@intFromFloat(@as(f32, @floatFromInt(s.earned)) * t));
        ui.text(.title, ui.print(&buf, "Level {d}", .{shown.level}), x, y, 28, ui.ink, .left);
        ui.text(.title, ui.print(&buf, "+{d} XP", .{s.earned}), x + w, y, 28, ui.leaf, .right);
        ui.bar(x, y + 36, w, 24, shown.climb(), ui.sky);
        if (shown.level > s.before.level) {
            const pop = 1 + 0.08 * @sin(s.time * 7);
            ui.label(.title, "Level up!", x + w / 2, y + 62, 34 * pop, ui.bliss, .center);
        }
    }

    fn drawCard(s: *const Game) void {
        var buf: [48]u8 = undefined;
        const w: f32 = 560;
        const x = ui.wide / 2 - w / 2;
        const y = 116 + 40 * @exp(-9 * s.since);
        const mid = x + w / 2;
        const par = s.g.layout.par;
        const k = s.play.strokes;
        ui.veil(ui.fade(ui.ink, 0.35 * m.smoothstep(0, 0.4, s.since)));
        ui.panel(x, y, w, 484);
        ui.text(.body, courses.course_name, mid, y + 34, 25, ui.faded, .center);
        ui.text(.title, s.g.layout.name, mid, y + 62, 46, ui.ink, .center);
        ui.line(x + 70, y + 122, x + w - 70, y + 122, 1.5, ui.ink);
        if (s.round.practice) {
            ui.text(.title, "Practice round", mid, y + 158, 53, ui.ink, .center);
            ui.text(.body, "I'll walk back to the clubhouse with you.", mid, y + 233, 27, ui.ink, .center);
            ui.text(.body, "No score posted", mid, y + 289, 23, ui.faded, .center);
        } else {
            ui.text(.title, golfer.result(k, par).name, mid, y + 133, 60, if (k <= par) ui.coral else ui.ink, .center);
            s.drawTally(mid, y + 209, k);
            ui.text(.body, ui.print(&buf, "{d} strokes, par {d}", .{ k, par }), mid, y + 258, 24, ui.ink, .center);
            if (s.round.full) {
                var rel: [12]u8 = undefined;
                ui.text(.title, ui.print(&buf, "{s}    {d} of {d}     Total  {s}", .{ courses.names[s.round.course()], s.round.index % courses.per_course + 1, courses.per_course, book.relative(&rel, s.round.total) }), mid, y + 298, 23, ui.ink, .center);
            }
        }
        s.drawExperience(x + 56, y + 344, w - 112);
    }

    /// Strokes struck off in bundles of five, the way a caddie keeps them.
    fn drawTally(_: *const Game, mid: f32, y: f32, k: u32) void {
        const gap = 15;
        const bundles = (k + 4) / 5;
        const wide = @as(f32, @floatFromInt(k)) * gap + @as(f32, @floatFromInt(bundles - 1)) * gap;
        var x = mid - wide / 2;
        for (0..k) |i| {
            const wob = 3 * m.noise(@as(f32, @floatFromInt(i)) * 1.9, 4.2, 9);
            if (i % 5 == 4) ui.line(x - 4.6 * gap, y + 30, x - 0.2 * gap, y + 10, 4, ui.coral) else ui.line(x + wob, y, x - wob, y + 40, 4, ui.ink);
            x += if (i % 5 == 4) @as(f32, 1.6 * gap) else gap;
        }
    }

    fn drawTrain(s: *const Game) void {
        var buf: [48]u8 = undefined;
        const g = &s.progress.golfer;
        const w: f32 = 720;
        const x = ui.wide / 2 - w / 2;
        const y: f32 = 92;
        ui.veil(ui.fade(ui.ink, 0.45));
        ui.panel(x, y, w, 536);
        ui.text(.title, ui.print(&buf, "Level {d}", .{g.level}), x + 40, y + 24, 42, ui.ink, .left);
        ui.text(.body, "Train one skill. The others rust.", x + w - 40, y + 36, 25, ui.faded, .right);
        const picked: golfer.Stat = @enumFromInt(s.choice);
        const after = g.trained(picked);
        for (std.enums.values(golfer.Stat), 0..) |stat, i| {
            const ry = y + 92 + 70 * @as(f32, @floatFromInt(i));
            const on = i == s.choice;
            if (on) ui.strip(x + 24, ry, w - 48, 62, ui.ink);
            const c = if (on) ui.cream else ui.ink;
            ui.text(.title, stat.label(), x + 44, ry + 15, 30, c, .left);
            const now = g.stats.get(stat);
            const then = after.get(stat);
            const bx = x + 210;
            const bw: f32 = 300;
            const share = struct {
                fn of(v: f32) f32 {
                    return m.clamp((v - golfer.floor) / stat_span, 0.02, 1);
                }
            }.of;
            ui.strip(bx, ry + 21, bw, 20, if (on) ui.fade(ui.cream, 0.2) else ui.fade(ui.ink, 0.15));
            const up = then > now;
            const hi = bw * share(@max(now, then));
            const lo = bw * share(@min(now, then));
            ui.strip(bx, ry + 21, hi, 20, if (up) ui.gold else ui.coral);
            ui.strip(bx, ry + 21, lo, 20, if (on) ui.sky else hex_quiet);
            const val = if (stat == .drive) ui.print(&buf, "{d:.0}y", .{golfer.driveYards(then)}) else ui.print(&buf, "{d:.1}", .{then - golfer.floor});
            ui.text(.title, val, x + w - 116, ry + 15, 29, c, .right);
            if (then != now) {
                const diff = if (stat == .drive) golfer.driveYards(then) - g.driver() else then - now;
                ui.text(.title, if (stat == .drive) ui.print(&buf, "+{d:.0}", .{diff}) else ui.print(&buf, "{s}{d:.1}", .{ if (up) "+" else "-", @abs(diff) }), x + w - 44, ry + 18, 24, if (up) ui.gold else ui.coral, .right);
            }
        }
        ui.text(.body, picked.about(), x + w / 2, y + 470, 28, ui.ink, .center);
    }
    const stat_span = 25;
    const hex_quiet = gfx.hex(0x7a9a90);
};

test "a practice card can level up, train and return to the club without posting a score" {
    var s = Game{ .r = undefined, .trees = undefined, .progress = .{}, .saving = .capture };
    const member = @import("social.zig").Member.bram;
    const i = member.course() * courses.per_course;
    s.g = try ground.Ground.init(std.testing.allocator, courses.holes[i]);
    defer s.g.deinit();
    s.round = .{ .full = true, .index = i };
    s.progress.records.visits.getPtr(member).answer(.shrug);
    s.progress.golfer.xp = s.progress.golfer.goal() - 1;
    s.play = Play.init(&s.g, &s.progress.golfer, &s.powers, 0);
    s.play.join(&s.progress.rapport);
    s.progress.rapport.answer(.brag, true);
    s.play.strokes = s.play.limit();
    s.open(.card);
    try std.testing.expect(s.round.practice and s.earned > 0 and s.levelled());
    try std.testing.expect(s.progress.records.visits.get(member).ready);
    try std.testing.expect(s.progress.rapport.chapter > 0 and !s.progress.rapport.news);
    try std.testing.expect(s.progress.best == null and s.progress.records.holes[i] == null);
    try std.testing.expect(s.progress.records.courses_best[member.course()] == null);
    s.onward();
    try std.testing.expectEqual(Scene.train, s.scene);
    var confirm = input.Input{};
    confirm.pressed.insert(.a);
    s.update(0.5, confirm);
    try std.testing.expectEqual(@as(u16, 0), s.progress.golfer.points);
    try std.testing.expectEqual(@as(?Scene, .club), s.next);
}

test "the card keeps its hole number until the curtain has closed on it" {
    var s = Game{ .r = undefined, .trees = undefined, .progress = .{}, .saving = .capture, .curtain = 0 };
    s.scene = .card;
    s.round = .{ .full = true };
    s.onward();
    try std.testing.expectEqual(@as(?Scene, .hole), s.next);
    while (s.curtain < 0.9) {
        s.update(1.0 / 60.0, .{});
        try std.testing.expectEqual(@as(usize, 0), s.round.index);
    }
}
