const std = @import("std");
const courses = @import("courses.zig");
const input = @import("input.zig");
const save = @import("save.zig");
const ui = @import("ui.zig");
const social = @import("social.zig");
const audio = @import("audio.zig");
const Line = @import("talk.zig").Line;
const count = courses.per_course;
/// Strokes over par at which a full course turns into practice.
const course_pickup = 6;

pub const Round = struct {
    index: usize = 0,
    full: bool = false,
    total: i32 = 0,
    practice: bool = false,

    pub fn course(r: Round) usize {
        return r.index / count;
    }

    pub fn more(r: Round) bool {
        return r.full and !r.practice and r.index % count + 1 < count;
    }

    pub fn practiceAt(r: Round) ?i32 {
        return if (r.more()) course_pickup - r.total else null;
    }

    pub fn card(r: *Round, p: *save.Progress, score: i32, holed: bool) void {
        r.practice = !holed or (if (r.practiceAt()) |limit| score >= limit else false);
        r.total += score;
        p.rounds +|= 1;
        p.rapport.finish(score);
        for (std.enums.values(social.Member)) |who| p.records.visits.getPtr(who).played(who, r.course());
        if (r.practice) {
            p.rapport.news = false;
            p.rapport.last = null;
            return;
        }
        p.best = @min(p.best orelse score, score);
        p.records.finish(r.index, score, if (r.full and !r.more()) r.total else null);
    }
};

pub const Sheet = enum { book, courses_list };
pub const Menu = struct {
    page: ?Sheet = null,
    course: usize = 0,
    row: usize = 0,

    pub fn update(menu: *Menu, in: input.Input) ?Round {
        if (in.hit(.b) or in.hit(.pause) or (menu.page == .book and in.hit(.survey))) {
            menu.page = null;
            return null;
        }
        if (menu.page == .book) {
            if (in.hit(.a)) menu.page = null;
            return null;
        }
        if (in.step[0] != 0 or in.step[1] != 0) {
            menu.course = @intCast(@mod(@as(i32, @intCast(menu.course)) + in.step[0], @as(i32, courses.names.len)));
            menu.row = @intCast(@mod(@as(i32, @intCast(menu.row)) - in.step[1], count + 1));
            audio.play(.tick);
        }
        if (!in.hit(.a)) return null;
        menu.page = null;
        audio.play(.confirm);
        return .{ .index = menu.course * count + (menu.row -| 1), .full = menu.row == 0 };
    }

    pub fn draw(menu: Menu, p: *const save.Progress) void {
        const page = menu.page orelse return;
        ui.veil(ui.fade(ui.ink, 0.52));
        const x = ui.wide / 2 - 379;
        ui.panel(x, 82, 758, 556);
        ui.fern(x + 46, 139, 1, ui.coral);
        ui.fern(x + 712, 139, -1, ui.coral);
        ui.text(.title, if (page == .book) "Club book" else courses.names[menu.course], x + 379, 110, 49, ui.ink, .center);
        ui.line(x + 38, 200, x + 720, 200, 1.5, ui.ink);
        if (page == .book) {
            ui.text(.body, courses.course_name, x + 379, 166, 24, ui.faded, .center);
            book(x, p);
        } else {
            ui.text(.body, courses.descriptions[menu.course], x + 379, 166, 24, ui.ink, .center);
            menu.board(x, p);
        }
        ui.strip(x + 27, 563, 704, 50, ui.ink);
        const key = ui.key(input.glyph(.b), x + 613, 575);
        ui.text(.title, "Back", x + 621 + key, 576, 22, ui.cream, .left);
        if (page == .book) {
            ui.text(.body, "Clubhouse up the steps. First tee to the right.", x + 48, 576, 23, ui.cream, .left);
        } else {
            _ = ui.key(input.glyph(.a), x + 47, 575);
            ui.text(.title, "Play", x + 88, 576, 23, ui.cream, .left);
            ui.text(.body, "Left / right   Course        Up / down   Holes", x + 180, 576, 22, ui.gold, .left);
        }
    }

    fn board(menu: Menu, x: f32, p: *const save.Progress) void {
        var buf: [64]u8 = undefined;
        for (courses.names, 0..) |name, i| {
            const cx = x + 145 + 234 * @as(f32, @floatFromInt(i));
            const on = i == menu.course;
            if (on) ui.strip(cx - 110, 211, 220, 41, ui.ink);
            ui.text(.title, name, cx, 220, 24, if (on) ui.gold else ui.ink, .center);
        }
        for ([_]Line{ "Play", "Yards", "Par", "Best" }, [_]f32{ 48, 447, 563, 672 }, 0..) |label, offset, i|
            ui.text(.body, label, x + offset, 270, 22, ui.faded, if (i == 0) .left else .center);
        const start = menu.course * count;
        for (0..count + 1) |row| {
            const on = row == menu.row;
            const y = 301 + 61 * @as(f32, @floatFromInt(row));
            if (on) ui.strip(x + 29, y, 700, 54, ui.coral);
            const c = if (on) ui.cream else ui.ink;
            const i = start + (row -| 1);
            const hole = courses.holes[i];
            var yards: f32 = 0;
            var par: u32 = 0;
            for (courses.holes[i..][0..if (row == 0) @as(usize, count) else 1]) |h| {
                yards += @round(h.yards());
                par += h.par;
            }
            ui.text(.title, if (row == 0) "All three holes" else ui.print(&buf, "{d}.   {s}", .{ row, hole.name }), x + 48, y + 13, 27, c, .left);
            ui.text(.title, ui.print(&buf, "{d:.0}", .{yards}), x + 447, y + 13, 26, c, .center);
            ui.text(.title, ui.print(&buf, "{d}", .{par}), x + 563, y + 13, 26, c, .center);
            const best = if (row == 0) p.records.courses_best[menu.course] else p.records.holes[i];
            ui.text(.title, if (best) |b| relative(&buf, b) else "-", x + 672, y + 13, 26, c, .center);
        }
    }

    fn book(x: f32, p: *const save.Progress) void {
        const r = p.rapport;
        const note: Line = if (r.chapter == 0) "Keeps score at the starter's booth." else r.note();
        entry(x, 214, "Odette", note, if (r.atClub() != null) "Stop by the booth" else "Walk a hole together", if (r.book) "Playing partners" else if (r.chapter == 0) "Starter" else "Walking together");
        for (std.enums.values(social.Member), 0..) |who, i| {
            const v = p.records.visits.get(who);
            const status: Line = switch (v.talks) {
                0 => if (who == .bram) "Groundskeeper" else "Photographer",
                1 => "Just met",
                2 => "Getting to know each other",
                else => "Friends",
            };
            entry(x, 328 + 114 * @as(f32, @floatFromInt(i)), who.name(), v.note(who), v.next(who), status);
        }
    }

    fn entry(x: f32, y: f32, name: Line, note: Line, next: Line, status: Line) void {
        ui.text(.title, name, x + 46, y, 31, ui.ink, .left);
        ui.text(.body, status, x + 709, y + 3, 23, ui.faded, .right);
        ui.text(.body, note, x + 46, y + 34, 24, ui.ink, .left);
        ui.text(.title, next, x + 46, y + 66, 21, ui.coral, .left);
        ui.line(x + 41, y + 99, x + 717, y + 99, 1, ui.fade(ui.ink, 0.3));
    }
};

pub fn relative(buf: []u8, score: i32) Line {
    return if (score == 0) "E" else ui.print(buf, "{s}{d}", .{ if (score > 0) "+" else "", score });
}

test "full cards, single holes and early finishes stay separate" {
    var p = save.Progress{};
    var r = Round{ .full = true };
    for (0..count) |i| {
        r.index = i;
        r.card(&p, 1, true);
        try std.testing.expectEqual(i + 1 < count, r.more());
    }
    try std.testing.expectEqual(@as(?i32, count), p.records.courses_best[0]);
    r = .{ .index = count - 1 };
    r.card(&p, -1, true);
    try std.testing.expect(!r.more());
    try std.testing.expectEqual(@as(?i32, count), p.records.courses_best[0]);
    r = .{ .full = true, .index = count };
    p.rapport.answer(.jab, true);
    r.card(&p, 4, false);
    try std.testing.expect(r.practice and !r.more() and p.rapport.chapter == 1);
    try std.testing.expect(p.records.holes[count] == null and p.records.courses_best[1] == null and !p.rapport.news);
}

test "an early return keeps completed holes and never posts a partial course" {
    var p = save.Progress{};
    var r = Round{ .full = true };
    const first = @divTrunc(r.practiceAt().?, 2);
    r.card(&p, first, true);
    try std.testing.expect(r.more());
    r.index += 1;
    const remaining = r.practiceAt().?;
    var below = r;
    var other = p;
    below.card(&other, remaining - 1, true);
    try std.testing.expect(below.more());
    r.card(&p, remaining, true);
    try std.testing.expect(r.practice and !r.more());
    try std.testing.expectEqual(@as(?i32, first), p.records.holes[0]);
    try std.testing.expect(p.records.holes[1] == null and p.records.courses_best[0] == null);
    try std.testing.expect(!p.rapport.news and p.rapport.last == null);
}

test "every course and single hole can be selected from the starter's menu" {
    var menu = Menu{};
    var confirm = input.Input{};
    confirm.pressed.insert(.a);
    for (0..courses.names.len) |course| {
        for (0..count + 1) |row| {
            menu.page = .courses_list;
            const r = menu.update(confirm).?;
            try std.testing.expectEqual(course, r.course());
            try std.testing.expectEqual(row == 0, r.full);
            try std.testing.expectEqual(row -| 1, r.index % count);
            try std.testing.expect(menu.page == null);
            menu.page = .courses_list;
            _ = menu.update(.{ .step = .{ 0, -1 } });
        }
        _ = menu.update(.{ .step = .{ 1, 0 } });
    }
    try std.testing.expect(menu.row == 0 and menu.course == 0);
}
