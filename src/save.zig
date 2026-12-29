const std = @import("std");
const golfer = @import("golfer.zig");
const banter = @import("banter.zig");
const social = @import("social.zig");
const courses = @import("courses.zig");
const Tone = @import("talk.zig").Tone;

pub const path = "save.dat";
const header = "greenhorn 1";
pub const Records = struct {
    holes: [courses.holes.len]?i32 = @splat(null),
    courses_best: [courses.names.len]?i32 = @splat(null),
    visits: std.EnumArray(social.Member, social.Visit) = .initFill(.{}),

    pub fn finish(r: *Records, index: usize, score: i32, total: ?i32) void {
        const course = index / courses.per_course;
        r.holes[index] = @min(r.holes[index] orelse score, score);
        if (total) |t| r.courses_best[course] = @min(r.courses_best[course] orelse t, t);
    }
};

pub const Progress = struct {
    records: Records = .{},
    golfer: golfer.Golfer = .{},
    rounds: u32 = 0,
    /// Best score relative to par.
    best: ?i32 = null,
    clover: bool = false,
    rapport: banter.Rapport = .{},
};

const capacity = 2048;

pub fn write(dir: std.fs.Dir, p: *const Progress) !void {
    var buf: [capacity]u8 = undefined;
    var file = try dir.atomicFile(path, .{});
    defer file.deinit();
    try file.file.writeAll(encode(p, &buf));
    try file.file.sync();
    try file.finish();
}
pub fn read(dir: std.fs.Dir) !Progress {
    var buf: [capacity + 1]u8 = undefined;
    const text = dir.readFile(path, &buf) catch |err| switch (err) {
        error.FileNotFound => return .{},
        else => return err,
    };
    if (text.len > capacity) return error.FileTooBig;
    return decode(text);
}

fn encode(p: *const Progress, buf: []u8) []const u8 {
    var s = std.io.fixedBufferStream(buf);
    const w = s.writer();
    const g = &p.golfer;
    w.print(header ++ "\nlevel {d}\nxp {d}\npoints {d}\nrounds {d}\nclover {d}\n", .{ g.level, g.xp, g.points, p.rounds, @intFromBool(p.clover) }) catch unreachable;
    if (p.best) |b| w.print("best {d}\n", .{b}) catch unreachable;
    const r = &p.rapport;
    w.print("chapter {d}\nbook {d}\nnews {d}\n", .{ r.chapter, @intFromBool(r.book), @intFromBool(r.news) }) catch unreachable;
    if (r.opening) |j| w.print("joke {s}\n", .{@tagName(j)}) catch unreachable;
    if (r.last) |l| w.print("last {d}\n", .{l}) catch unreachable;
    for (std.enums.values(Tone)) |tone| w.print("{s} {d}\n", .{ @tagName(tone), r.said.get(tone) }) catch unreachable;
    for (std.enums.values(golfer.Stat)) |stat| w.print("{s} {d:.3}\n", .{ @tagName(stat), g.stats.get(stat) }) catch unreachable;
    w.writeAll("records ") catch unreachable;
    std.json.stringify(p.records, .{}, w) catch unreachable;
    w.writeByte('\n') catch unreachable;
    return s.getWritten();
}

fn flag(value: []const u8) !bool {
    if (std.mem.eql(u8, value, "1")) return true;
    if (std.mem.eql(u8, value, "0")) return false;
    return error.BadFlag;
}

fn decode(text: []const u8) !Progress {
    var p = Progress{};
    const Field = enum { level, xp, points, rounds, clover, best, chapter, book, news, joke, last, records };
    var fields = std.EnumSet(Field){};
    var stats = std.EnumSet(golfer.Stat){};
    var tones = std.EnumSet(Tone){};
    var lines = std.mem.tokenizeAny(u8, text, "\r\n");
    if (!std.mem.eql(u8, lines.next() orelse "", header)) return error.UnknownVersion;
    while (lines.next()) |line| {
        const cut = std.mem.indexOfScalar(u8, line, ' ') orelse return error.BadLine;
        const key = line[0..cut];
        const value = line[cut + 1 ..];
        if (std.meta.stringToEnum(golfer.Stat, key)) |stat| {
            if (stats.contains(stat)) return error.DuplicateKey;
            stats.insert(stat);
            const v = try std.fmt.parseFloat(f32, value);
            if (!std.math.isFinite(v) or v < golfer.floor or (stat == .drive and v < 0)) return error.BadStat;
            p.golfer.stats.set(stat, v);
            continue;
        } else if (std.meta.stringToEnum(Tone, key)) |tone| {
            if (tones.contains(tone)) return error.DuplicateKey;
            tones.insert(tone);
            p.rapport.said.set(tone, try std.fmt.parseInt(u16, value, 10));
            continue;
        }
        const field = std.meta.stringToEnum(Field, key) orelse return error.UnknownKey;
        if (fields.contains(field)) return error.DuplicateKey;
        fields.insert(field);
        switch (field) {
            .records => {
                var temp: [8192]u8 = undefined;
                var fixed = std.heap.FixedBufferAllocator.init(&temp);
                p.records = try std.json.parseFromSliceLeaky(Records, fixed.allocator(), value, .{});
            },
            .level => p.golfer.level = try std.fmt.parseInt(u16, value, 10),
            .xp => p.golfer.xp = try std.fmt.parseInt(u32, value, 10),
            .points => p.golfer.points = try std.fmt.parseInt(u16, value, 10),
            .rounds => p.rounds = try std.fmt.parseInt(u32, value, 10),
            .clover => p.clover = try flag(value),
            .best => p.best = try std.fmt.parseInt(i32, value, 10),
            .chapter => p.rapport.chapter = try std.fmt.parseInt(u16, value, 10),
            .book => p.rapport.book = try flag(value),
            .news => p.rapport.news = try flag(value),
            .joke => p.rapport.opening = std.meta.stringToEnum(Tone, value) orelse return error.UnknownTone,
            .last => p.rapport.last = try std.fmt.parseInt(i32, value, 10),
        }
    }
    for ([_]Field{ .level, .xp, .points, .rounds, .clover }) |field| if (!fields.contains(field)) return error.Incomplete;
    if (!stats.contains(.drive) or (p.rounds > 0 and p.best == null and !fields.contains(.records))) return error.Incomplete;
    if (fields.contains(.chapter) and (stats.count() != std.enums.values(golfer.Stat).len or
        tones.count() != std.enums.values(Tone).len or !fields.contains(.book) or !fields.contains(.news))) return error.Incomplete;
    if (!fields.contains(.records)) p.records.holes[0] = p.best;
    const g = p.golfer;
    if (g.level == 0 or g.points >= g.level or g.xp >= g.goal()) return error.BadProgress;
    const spent: f32 = @floatFromInt(g.level - 1 - g.points);
    const start = golfer.Golfer{};
    for (g.stats.values, start.stats.values) |v, initial| if (v > initial + spent) return error.BadStat;
    return p;
}

test "invalid or incomplete progress is rejected before play" {
    try std.testing.expectError(error.Incomplete, decode("greenhorn 1\nlevel 1\n"));
    try std.testing.expectError(error.BadFlag, decode("greenhorn 1\nclover \n"));
    try std.testing.expectError(error.DuplicateKey, decode("greenhorn 1\nlevel 1\nlevel 2\n"));
    try std.testing.expectError(error.BadStat, decode("greenhorn 1\nspin nan\n"));
    var buf: [capacity]u8 = undefined;
    var p = Progress{};
    p.golfer.xp = p.golfer.goal();
    try std.testing.expectError(error.BadProgress, decode(encode(&p, &buf)));
    p.golfer = .{ .level = 2, .points = 1 };
    p.golfer.stats.set(.impact, 2);
    try std.testing.expectError(error.BadStat, decode(encode(&p, &buf)));
}

test "saving replaces an earlier record and oversized records fail" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var p = try read(tmp.dir);
    try write(tmp.dir, &p);
    p.golfer.earn(p.golfer.goal());
    try write(tmp.dir, &p);
    try std.testing.expectEqualDeep(p, try read(tmp.dir));
    try tmp.dir.writeFile(.{ .sub_path = path, .data = "x" ** (capacity + 1) });
    try std.testing.expectError(error.FileTooBig, read(tmp.dir));
}

test "progress survives a round trip" {
    var p = Progress{ .rounds = 4, .best = -2, .clover = true };
    p.golfer.earn(300);
    p.golfer.train(.drive);
    p.rapport.answer(.jab, true);
    p.rapport.finish(-1);
    p.records.visits.getPtr(.nell).answer(.jab);
    p.records.visits.getPtr(.nell).played(.nell, social.Member.nell.course());
    p.records.finish(8, -1, 2);
    p.records.finish(8, 1, 4);
    try std.testing.expectEqual(@as(?i32, -1), p.records.holes[8]);
    try std.testing.expectEqual(@as(?i32, 2), p.records.courses_best[2]);
    var buf: [capacity]u8 = undefined;
    const back = try decode(encode(&p, &buf));
    try std.testing.expectEqualDeep(p.records, back.records);
    try std.testing.expectEqual(p.best, back.best);
    try std.testing.expectEqual(p.golfer.level, back.golfer.level);
    try std.testing.expectEqual(p.golfer.xp, back.golfer.xp);
    try std.testing.expect(back.clover);
    try std.testing.expectEqualDeep(p.rapport, back.rapport);
    for (std.enums.values(golfer.Stat)) |s| try std.testing.expectApproxEqAbs(p.golfer.stats.get(s), back.golfer.stats.get(s), 0.001);
}

test "a save from before Odette kept a page still opens" {
    const back = try decode("greenhorn 1\nlevel 4\nxp 57\npoints 0\nrounds 8\nclover 0\nbest -1\ndrive 2.000\n");
    try std.testing.expectEqual(@as(u16, 4), back.golfer.level);
    try std.testing.expectEqual(back.best, back.records.holes[0]);
    try std.testing.expectEqualDeep(banter.Rapport{}, back.rapport);
}

test "a first practice outing reloads without a personal best" {
    var p = Progress{ .rounds = 1 };
    p.golfer.earn(golfer.practice_xp);
    const who = social.Member.bram;
    const v = p.records.visits.getPtr(who);
    v.answer(.brag);
    v.played(who, who.course());
    var buf: [capacity]u8 = undefined;
    const back = try decode(encode(&p, &buf));
    try std.testing.expectEqualDeep(p, back);
}
