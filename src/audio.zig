const std = @import("std");
const rl = @import("raylib");
const m = @import("mathx.zig");
const alloc = std.heap.c_allocator;

const rate = 22050;
pub const Id = enum { whoosh, wood, iron, putt, thud, sand, splash, leaves, knock, cup, tick, blip, confirm, good, fanfare, sour, level };
pub const Tune = enum { club, course };

var sounds: std.EnumArray(Id, rl.Sound) = undefined;
var tunes: std.EnumArray(Tune, rl.Sound) = undefined;
var ready = false;
var tune: ?Tune = null;
pub var music_on = true;

pub fn init() void {
    rl.initAudioDevice();
    if (!rl.isAudioDeviceReady()) return;
    for (std.enums.values(Id)) |id| {
        const pcm = effect(id) catch @panic("OOM");
        defer alloc.free(pcm);
        sounds.set(id, upload(pcm));
    }
    for (std.enums.values(Tune)) |t| {
        const pcm = compose(t) catch @panic("OOM");
        defer alloc.free(pcm);
        tunes.set(t, upload(pcm));
        rl.setSoundVolume(tunes.get(t), 0.34);
    }
    ready = true;
}
pub fn deinit() void {
    if (ready) {
        for (sounds.values) |s| rl.unloadSound(s);
        for (tunes.values) |s| rl.unloadSound(s);
    }
    rl.closeAudioDevice();
    ready = false;
}
pub fn play(id: Id) void {
    playAt(id, 1, 1);
}
pub fn playAt(id: Id, volume: f32, pitch: f32) void {
    if (!ready) return;
    const s = sounds.get(id);
    rl.setSoundVolume(s, m.clamp(volume, 0, 1));
    rl.setSoundPitch(s, pitch);
    rl.playSound(s);
}
pub fn setTune(t: ?Tune) void {
    if (!ready or t == tune) return;
    if (tune) |old| rl.stopSound(tunes.get(old));
    tune = t;
}
pub fn tick() void {
    if (!ready) return;
    const t = tune orelse return;
    if (!music_on) {
        rl.stopSound(tunes.get(t));
    } else if (!rl.isSoundPlaying(tunes.get(t))) rl.playSound(tunes.get(t));
}

fn upload(pcm: []i16) rl.Sound {
    return rl.loadSoundFromWave(.{ .frameCount = @intCast(pcm.len), .sampleRate = rate, .sampleSize = 16, .channels = 1, .data = @ptrCast(pcm.ptr) });
}

fn finish(mix: []f32, peak: f32) ![]i16 {
    var top: f32 = 1e-6;
    for (mix) |s| top = @max(top, @abs(s));
    const out = try alloc.alloc(i16, mix.len);
    for (out, mix) |*o, s| o.* = @intFromFloat(s / top * peak * 32767);
    return out;
}

const Wave = enum { sine, triangle, soft_square };
fn osc(w: Wave, phase: f32) f32 {
    const p = phase - @floor(phase);
    return switch (w) {
        .sine => @sin(p * std.math.tau),
        .triangle => 4 * @abs(p - 0.5) - 1,
        .soft_square => std.math.tanh(3 * @sin(p * std.math.tau)) * 0.7,
    };
}
fn tone(mix: []f32, at: f32, dur: f32, f0: f32, f1: f32, w: Wave, gain: f32, fall: f32) void {
    const from: usize = @intFromFloat(at * rate);
    const n: usize = @intFromFloat(dur * rate);
    var phase: f32 = 0;
    for (0..n) |i| {
        if (from + i >= mix.len) return;
        const u = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n));
        phase += m.lerp(f0, f1, u) / rate;
        phase -= @floor(phase);
        mix[from + i] += osc(w, phase) * gain * @exp(-fall * u) * m.smoothstep(0, 0.012, u) * m.smoothstep(1, 0.9, u);
    }
}
fn hiss(mix: []f32, at: f32, dur: f32, low: f32, high: f32, gain: f32, fall: f32, seed: u64) void {
    var rng = m.Rng.init(seed);
    const from: usize = @intFromFloat(at * rate);
    const n: usize = @intFromFloat(dur * rate);
    var a: f32 = 0;
    var b: f32 = 0;
    for (0..n) |i| {
        if (from + i >= mix.len) return;
        const u = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n));
        const x = rng.signed();
        a += (x - a) * (1 - @exp(-std.math.tau * high / rate));
        b += (a - b) * (1 - @exp(-std.math.tau * low / rate));
        mix[from + i] += (a - b) * gain * @exp(-fall * u) * m.smoothstep(0, 0.03, u) * m.smoothstep(1, 0.8, u);
    }
}

fn effect(id: Id) ![]i16 {
    const dur: f32 = switch (id) {
        .fanfare, .level => 1.9,
        .good, .sour => 1.2,
        .splash, .leaves => 0.8,
        else => 0.4,
    };
    const mix = try alloc.alloc(f32, @intFromFloat(dur * rate));
    defer alloc.free(mix);
    @memset(mix, 0);
    switch (id) {
        .whoosh => hiss(mix, 0, 0.32, 500, 2600, 1, 2, 1),
        .wood => {
            tone(mix, 0, 0.16, 1250, 900, .triangle, 0.9, 9);
            tone(mix, 0, 0.30, 210, 120, .sine, 0.8, 7);
            hiss(mix, 0, 0.05, 1500, 9000, 1.6, 6, 2);
        },
        .iron => {
            tone(mix, 0, 0.22, 2350, 2200, .sine, 0.6, 9);
            tone(mix, 0, 0.20, 260, 130, .sine, 0.7, 8);
            hiss(mix, 0, 0.07, 900, 8000, 1.5, 6, 3);
        },
        .putt => {
            tone(mix, 0, 0.09, 900, 720, .triangle, 1, 7);
            tone(mix, 0, 0.12, 300, 220, .sine, 0.5, 8);
        },
        .thud => {
            tone(mix, 0, 0.13, 150, 70, .sine, 1, 6);
            hiss(mix, 0, 0.08, 200, 1800, 0.8, 5, 4);
        },
        .sand => hiss(mix, 0, 0.28, 900, 5200, 1, 5, 5),
        .splash => {
            hiss(mix, 0, 0.7, 350, 3600, 1, 5, 6);
            for (0..5) |i| tone(mix, 0.09 + 0.08 * @as(f32, @floatFromInt(i)), 0.09, 420 + 130 * @as(f32, @floatFromInt((i * 3) % 5)), 980, .sine, 0.35, 4);
        },
        .leaves => for (0..5) |i| hiss(mix, 0.07 * @as(f32, @floatFromInt(i)), 0.22, 1800, 7200, 0.9, 5, 7 + i),
        .knock => {
            tone(mix, 0, 0.12, 520, 380, .triangle, 1, 8);
            tone(mix, 0, 0.10, 1180, 900, .sine, 0.4, 8);
        },
        .cup => for ([_]f32{ 0, 0.09, 0.16, 0.21 }, 0..) |t, i| tone(mix, t, 0.12, 640 - 60 * @as(f32, @floatFromInt(i)), 420, .triangle, 1 - 0.2 * @as(f32, @floatFromInt(i)), 7),
        .tick => tone(mix, 0, 0.05, 1400, 1300, .triangle, 1, 5),
        .blip => tone(mix, 0, 0.055, 620, 700, .soft_square, 1, 4),
        .confirm => for ([_]f32{ 72, 79 }, 0..) |n, i| tone(mix, 0.07 * @as(f32, @floatFromInt(i)), 0.2, hz(n), hz(n), .triangle, 1, 5),
        .good => for ([_]f32{ 67, 72, 76, 79 }, 0..) |n, i| tone(mix, 0.10 * @as(f32, @floatFromInt(i)), 0.55, hz(n), hz(n), .triangle, 1, 4),
        .fanfare => {
            for ([_]f32{ 67, 67, 67, 72, 76, 79, 84 }, [_]f32{ 0, 0.12, 0.24, 0.36, 0.52, 0.68, 0.84 }) |n, t| tone(mix, t, 0.7, hz(n), hz(n), .soft_square, 0.8, 4);
            for ([_]f32{ 60, 64, 67 }) |n| tone(mix, 0.84, 1.0, hz(n), hz(n), .triangle, 0.6, 3);
        },
        .sour => for ([_]f32{ 67, 65, 63, 58 }, 0..) |n, i| tone(mix, 0.2 * @as(f32, @floatFromInt(i)), 0.42, hz(n), hz(n) * 0.985, .triangle, 1, 3),
        .level => for ([_]f32{ 60, 64, 67, 72, 71, 74, 79 }, 0..) |n, i| {
            tone(mix, 0.13 * @as(f32, @floatFromInt(i)), 0.8, hz(n), hz(n), .triangle, 1, 4);
            tone(mix, 0.13 * @as(f32, @floatFromInt(i)), 0.5, hz(n + 12), hz(n + 12), .sine, 0.4, 5);
        },
    }
    return finish(mix, 0.6);
}

fn hz(note: f32) f32 {
    return 440 * std.math.pow(f32, 2, (note - 69) / 12);
}

/// One character per eighth note: a scale degree 1-7, `'` raises it an octave, `,` drops it, `-` holds, `.` rests.
const Song = struct { key: f32, bpm: f32, melody: []const u8, chords: []const u8 };
const songs = std.EnumArray(Tune, Song).init(.{
    .club = .{
        .key = 67,
        .bpm = 108,
        .melody = "3-5-6-5-3-2-1---2-3-5-3-2-----.." ++ "3-5-1'-6-5-3-2---1-2-3-2-1-----.." ++
            "6-6-5-3-4-5-6---5-5-3-1-2-3-2---" ++ "3-5-6-1'-7-6-5---3-2-1-2-1-----..",
        .chords = "14515155" ++ "14151511" ++ "41541155" ++ "14515411",
    },
    .course = .{
        .key = 62,
        .bpm = 124,
        .melody = "5-1'-7-1'-5---3-4-5-6-5-----..3-4-" ++ "5-1'-2'-1'-7-6-5-..6-5-4-3-2-----.." ++
            "4-6-5-4-3-5-1'---2'-1'-7-5-6-----.." ++ "5-1'-7-1'-6-5-3---2-3-2-7,-1-----..",
        .chords = "15141155" ++ "14554155" ++ "45112566" ++ "15415511",
    },
});
const major = [_]f32{ 0, 2, 4, 5, 7, 9, 11 };

const Note = struct { pitch: f32, at: f32, beats: f32 };
fn nextNote(song: Song, i: *usize, at: *f32) ?Note {
    while (i.* < song.melody.len) {
        const c = song.melody[i.*];
        i.* += 1;
        const start = at.*;
        at.* += 0.5;
        if (c == '.') continue;
        std.debug.assert(c >= '1' and c <= '7');
        var pitch = song.key + major[c - '1'];
        while (i.* < song.melody.len) : (i.* += 1) switch (song.melody[i.*]) {
            '\'' => pitch += 12,
            ',' => pitch -= 12,
            '-' => at.* += 0.5,
            else => break,
        };
        return .{ .pitch = pitch, .at = start, .beats = at.* - start };
    }
    return null;
}
fn songBeats(song: Song) f32 {
    var i: usize = 0;
    var at: f32 = 0;
    while (nextNote(song, &i, &at)) |_| {}
    return at;
}

const chord_beats = 2;

fn compose(t: Tune) ![]i16 {
    const song = songs.get(t);
    const beat = 60 / song.bpm;
    const beats = songBeats(song);
    const mix = try alloc.alloc(f32, @intFromFloat(beats * beat * rate));
    defer alloc.free(mix);
    @memset(mix, 0);
    var i: usize = 0;
    var at: f32 = 0;
    while (nextNote(song, &i, &at)) |n| {
        const dur = n.beats * beat;
        tone(mix, n.at * beat, dur * 1.15, hz(n.pitch), hz(n.pitch), .triangle, 0.50, 1.9);
        tone(mix, n.at * beat, dur * 0.8, hz(n.pitch + 12), hz(n.pitch + 12), .sine, 0.12, 4);
    }
    const per = chord_beats;
    var b: usize = 0;
    while (@as(f32, @floatFromInt(b * per)) < beats) : (b += 1) {
        const degree = song.chords[b % song.chords.len] - '1';
        const when = @as(f32, @floatFromInt(b * per)) * beat;
        const root = song.key - 24 + major[degree];
        tone(mix, when, beat * 0.95, hz(root), hz(root), .triangle, 0.55, 2.2);
        tone(mix, when + beat, beat * 0.8, hz(root + 7), hz(root + 7), .triangle, 0.40, 2.6);
        for ([_]usize{ 0, 2, 4 }) |k| {
            const d = degree + k;
            const pitch = song.key - 12 + major[d % major.len] + @as(f32, if (d >= major.len) 12 else 0);
            for ([_]f32{ 0.5, 1.5 }) |off| tone(mix, when + off * beat, beat * 0.42, hz(pitch), hz(pitch), .soft_square, 0.085, 3);
        }
        for (0..4) |k| hiss(mix, when + 0.5 * beat * @as(f32, @floatFromInt(k)), 0.05, 3500, 9000, if (k % 2 == 1) 0.16 else 0.07, 5, b * 4 + k);
    }
    return finish(mix, 0.7);
}

test "every tune parses, and its chords cover it" {
    for (songs.values) |s| {
        for (s.chords) |c| try std.testing.expect(c >= '1' and c <= '7');
        try std.testing.expectEqual(@as(f32, @floatFromInt(s.chords.len * chord_beats)), songBeats(s));
    }
}

test "every sound is audible and none clips" {
    for (std.enums.values(Id)) |id| {
        const pcm = try effect(id);
        defer alloc.free(pcm);
        var top: u16 = 0;
        for (pcm) |s| top = @max(top, @abs(s));
        try std.testing.expect(top > 16000 and top < 32767);
    }
}
