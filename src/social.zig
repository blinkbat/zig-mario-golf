const talk = @import("talk.zig");
const courses = @import("courses.zig");
const Tone = talk.Tone;
const Line = talk.Line;
const Script = talk.Script;

pub const Member = enum(u8) {
    bram,
    nell,

    pub fn name(who: Member) Line {
        return if (who == .bram) "Bram" else "Nell";
    }
    pub fn course(who: Member) usize {
        return @intFromEnum(@as(courses.Course, if (who == .bram) .bellwater else .vesper_hill));
    }
};

pub const Visit = struct {
    talks: u16 = 0,
    first: Tone = .shrug,
    last: Tone = .shrug,
    ready: bool = false,

    pub fn played(v: *Visit, who: Member, course: usize) void {
        if (v.talks > 0 and (v.talks != 1 or course == who.course())) v.ready = true;
    }
    pub fn answer(v: *Visit, tone: Tone) void {
        if (v.talks > 0 and !v.ready) return;
        if (v.talks == 0) v.first = tone;
        v.last = tone;
        v.talks +|= 1;
        v.ready = false;
    }

    pub fn note(v: Visit, who: Member) Line {
        const bram = who == .bram;
        return switch (v.talks) {
            0 => if (bram) "At the clubhouse fireplace." else "By the clubhouse windows.",
            1 => if (bram) switch (v.first) {
                .brag => "Bram used to hit straight across the marsh.",
                .jab => "Bram wants room for two to walk side by side.",
                .shrug => "Bram knows a dry path past the marsh.",
            } else switch (v.first) {
                .brag => "Nell wants to catch my scarf mid-swing.",
                .jab => "Nell promised to keep the camera out of sight.",
                .shrug => "Nell and I get to pick a photo after my round.",
            },
            2 => if (bram) "Bram's thinking of getting his clubs out again." else switch (v.first) {
                .brag => "Odette leans with my swing. Nell caught it on film!",
                .jab => "Nell got us both in a photo without me noticing.",
                .shrug => if (v.last == .brag) "Odette and I walk in step. I never noticed." else "Nell's printing the photo of Odette laughing.",
            },
            else => if (bram) switch (v.last) {
                .brag => "Bram and I have a game planned when his knee's better.",
                .jab => "We're taking the flat path together, nice and slow.",
                .shrug => "Bram's bringing his old putter. We're practicing together.",
            } else switch (v.last) {
                .brag => "Nell's hanging our photo in the clubhouse.",
                .jab => "Next time Nell's getting in the picture too!",
                .shrug => "Nell put my photo in an envelope to take home.",
            },
        };
    }

    pub fn next(v: Visit, who: Member) Line {
        if (v.ready) return "Come by the clubhouse";
        return switch (v.talks) {
            0 => "Introduce yourself",
            1 => if (who == .bram) "Play Bellwater" else "Play Vesper Hill",
            else => "Play any hole",
        };
    }

    pub fn script(v: Visit, who: Member, under: bool) Script {
        const bram = who == .bram;
        if (v.talks == 0) return if (bram) bank else camera;
        if (!v.ready) return .{ .lines = if (v.talks == 1)
            (if (bram) &.{"Any hole at Bellwater will do. I'd be grateful if you'd try that path before I put the mower away."} else &.{"I'll meet you at Vesper Hill! I've just got to find the roll of film I put down a second ago."})
        else if (v.talks == 2) (if (bram) &.{"I'll dig my clubs out while you play. Come find me after your next hole, will you?"} else &.{"Your print's still wet. Give it another hole to dry, or we'll both leave fingerprints on it!"}) else if (bram) &.{"Think I'll sit by the fire a bit. This is the first time all day my knee's been warm."} else &.{"Just a minute... I'm loading the last roll of film I've got, and my fingers are freezing!"} };
        if (v.talks == 1) return (if (bram) marsh else proofs)[@intFromEnum(v.first)];
        if (v.talks == 2) return if (bram) bag else print;
        return if (bram) returns[@intFromBool(under)] else copies[@intFromBool(under)];
    }
};

const bank = Script{ .lines = &.{ "Hullo! I'm Bram, the groundskeeper. Mind where you step. I've tracked half of Bellwater in on my boots.", "I widened the path around the marsh at Bellwater. Could you play a hole there and see if it's wide enough?" }, .replies = &.{
    .{ .tone = .brag, .say = "Sure. Think I can hit across the marsh?", .back = "Worth a try! I used to stand on the bank for ages, talking myself into that shot.", .follow = &marsh_shot },
    .{ .tone = .jab, .say = "How wide do you want the path to be?", .back = "Wide enough for two golfers with bags. Hard to have a proper chat walking single file.", .follow = &walking },
    .{ .tone = .shrug, .say = "I'll try the path. I like my socks dry.", .back = "Then you'll be glad of that extra strip I mowed by the reeds. My socks are still drying by the fire." },
} };

const marsh_shot = Script{ .lines = &.{ "I finally hit a ball clean across the marsh one morning. Only one witness, mind.", "Ever seen the heron at Bellwater? My ball landed right beside him!" }, .replies = &.{
    .{ .tone = .jab, .say = "Did you scare him off?", .back = "Never budged. He stood there on one leg and watched me walk the whole way round to get my ball." },
    .{ .tone = .shrug, .say = "I'll look for him when I walk the path.", .back = "Try the reeds on the far bank. He's usually there before I am, and I start work at six." },
} };

const walking = Script{ .lines = &.{"I miss those walks. Do you usually play golf with someone?"}, .replies = &.{
    .{ .tone = .brag, .say = "Odette walks with me and keeps score.", .back = "She's good company. Used to walk with me when my knee was bad. Never once asked me to hurry." },
    .{ .tone = .shrug, .say = "Mostly on my own. I like a slow round.", .back = "A slow round, eh? That's about my speed these days. We ought to go out together sometime." },
} };

const camera = Script{ .lines = &.{ "Oh, look at that scarf! Hold still a second... Sorry, I'm Nell. I take the photos here.", "Can I take some photos of you while you play Vesper Hill? I'd love to hang one in the clubhouse." }, .replies = &.{
    .{ .tone = .brag, .say = "Sure! I'd love a photo of my swing.", .back = "Yes! Just as you finish your swing and the end of your scarf lifts up. That's the picture I want.", .follow = &pose },
    .{ .tone = .jab, .say = "I get nervous when I can see the camera.", .back = "Oh, me too. I'll stand well behind you. You won't see the camera at all." },
    .{ .tone = .shrug, .say = "Can I pick which photo goes on the wall?", .back = "Absolutely! Come find me after your round. We'll spread the photos out on the big table by the window.", .follow = &album },
} };

const pose = Script{ .lines = &.{"Do you want to pose for the photo, or should I take it while you're playing?"}, .replies = &.{
    .{ .tone = .brag, .say = "I'll hold my finish for you. How long?", .back = "Just a second. Keep watching the ball, even after you hear the click. I always take two!" },
    .{ .tone = .shrug, .say = "Catch me playing. I never know how to pose.", .back = "Perfect. Forget I'm there. I'll be down by the pines with my longest lens." },
} };

const album = Script{ .lines = &.{ "I've got a whole album of pictures that never made it onto the clubhouse wall.", "Want to see my favorite photo of Odette? She made me promise to keep it in the album." }, .replies = &.{
    .{ .tone = .brag, .say = "Yes! Which one's Odette?", .back = "The little one in the enormous raincoat. That's her sister holding the umbrella over them both." },
    .{ .tone = .shrug, .say = "Let's ask Odette first.", .back = "Good idea. She tells the story much better than I do, anyway." },
} };

const marsh = [_]Script{
    .{ .lines = &.{"Well? Is there room for two on the path at Bellwater? I've been itching to play across that marsh again."}, .replies = &.{
        .{ .tone = .brag, .say = "Plenty. Come play a hole with me!", .back = "I'd like that. I stood by the door with my golf bag this morning, trying to decide if my knee was up to it." },
        .{ .tone = .shrug, .say = "Plenty of room. How's the knee?", .back = "Better! I walked all the way out to the marsh yesterday and forgot to take my stick." },
    } },
    .{ .lines = &.{"I've had the mower out twice since we spoke. Can two people walk side by side on the path at Bellwater?"}, .replies = &.{
        .{ .tone = .jab, .say = "It's tight by the reeds. Can you widen it?", .back = "Aye. One more pass with the mower ought to do it. Then I might just take my clubs out there." },
        .{ .tone = .shrug, .say = "Put the mower away, Bram. It's wide enough!", .back = "Glad to hear it. I've been finding jobs to do out there for a year. I think I'd like to play again." },
    } },
    .{ .lines = &.{"How was the walk around the marsh at Bellwater? I'd love to play again, but this knee still gives me trouble."}, .replies = &.{
        .{ .tone = .jab, .say = "Easy going. Want some company next time?", .back = "I would, actually. I hate holding people up, and you don't seem in any great hurry." },
        .{ .tone = .shrug, .say = "A bit slippery. I'd bring your walking stick.", .back = "Good thinking. There's just enough room in my bag for the stick if I take the ball retriever out." },
    } },
};

const proofs = [_]Script{
    .{ .lines = &.{"Here's your swing! Look just behind your shoulder. See how Odette's leaning the same way you are?"}, .replies = &.{
        .{ .tone = .brag, .say = "Oh, I love it! Can I get a print?", .back = "Of course! I'll print it nice and big so you can see the very tips of her feet coming off the ground." },
        .{ .tone = .shrug, .say = "Does she do that every time I swing?", .back = "Every time! I laid the photos out to dry and could tell which way each shot went just by looking at her." },
    } },
    .{ .lines = &.{"I stayed behind you at Vesper Hill, like I promised. Did you hear the camera click?"}, .replies = &.{
        .{ .tone = .jab, .say = "No, but Odette kept looking over her shoulder.", .back = "She heard me on the very first shot! I've got a lovely picture of her waving behind your back." },
        .{ .tone = .shrug, .say = "Honestly, I forgot you were there.", .back = "Good! My favorite photo is the one where you and Odette are laughing. Neither of you saw me take it." },
    } },
    .{ .lines = &.{"Here, pull up a chair. Which photo should I print? My favorite's the one of you walking back with Odette."}, .replies = &.{
        .{ .tone = .brag, .say = "That one. We're walking in step!", .back = "You spotted it! Both left feet off the ground at exactly the same time. I'll make you a big print." },
        .{ .tone = .shrug, .say = "The one where Odette's laughing.", .back = "I love that one too. I'm going to make her a copy. She hardly ever lets me take her picture." },
    } },
};

const bag = Script{ .lines = &.{ "Found my clubs! There was a scorecard in the pocket from a year ago, still folded round a pencil.", "I'd like to play golf again, but my knee still hurts. What do you reckon I should start with?" }, .replies = &.{
    .{ .tone = .brag, .say = "I'll play a hole with you when you're ready.", .back = "Give me a few weeks. I'd like to be able to walk back up those steps with you afterwards." },
    .{ .tone = .jab, .say = "Let's walk the flat path together first.", .back = "Aye, I'd like that. We can stop at the marsh and see if the heron's back." },
    .{ .tone = .shrug, .say = "How about a few putts together out front?", .back = "Now that I could manage! I've been putting into a mug on the carpet at home.", .follow = &putting },
} };
const putting = Script{ .lines = &.{"How about a little putting contest? First one to sink three putts wins."}, .replies = &.{
    .{ .tone = .brag, .say = "You're on! What are we playing for?", .back = "Tea and toast by the fire. Loser's got to get up and make it." },
    .{ .tone = .shrug, .say = "Let's just practice. No score today.", .back = "Aye, that'd suit me fine. Be nice to have someone to talk to while I putt." },
} };
const print = Script{ .lines = &.{ "Your photo's dry! I kept coming back to look at it. You two look so happy together.", "Should we hang your photo here or would you like to take it home?" }, .replies = &.{
    .{ .tone = .brag, .say = "Let's hang it where everyone can see it.", .back = "Above the fireplace, then! Bram's got a hammer and I've got a frame that ought to fit." },
    .{ .tone = .jab, .say = "Hang it here. Next time I want you in it too.", .back = "Me? Oh, I'd love that! I'll bring my tripod. We'll have ten seconds to get everybody in the picture.", .follow = &group_photo },
    .{ .tone = .shrug, .say = "I'd like to take it home, if that's okay.", .back = "Of course. I've slipped it into an envelope with a bit of stiff card so it won't bend on the way home." },
} };

const group_photo = Script{ .lines = &.{"Where should we take our group photo? Somewhere I can get to in ten seconds, preferably!"}, .replies = &.{
    .{ .tone = .brag, .say = "The clubhouse steps. Let's get Bram too.", .back = "Yes! Bram can sit on the top step and we'll squeeze in around him. I'll bring the wide lens." },
    .{ .tone = .shrug, .say = "Right here, by the window.", .back = "That's my favorite spot in the whole club. The light comes through the leaves and turns everyone gold." },
} };

const returns = [_]Script{
    .{ .lines = &.{"I've been taking a few swings in the garden. Fancy a game of golf with me one of these days?"}, .replies = &.{
        .{ .tone = .brag, .say = "Name the day. I'll bring the sandwiches.", .back = "I'll let you know when my knee's ready. And I'll bring a flask of tea." },
        .{ .tone = .jab, .say = "I'd love to. Let's stick to the flat path.", .back = "Much obliged. I can walk a fair way these days if I keep off the hills." },
        .{ .tone = .shrug, .say = "Can we start with a few putts together?", .back = "Aye! I'll bring my old putter. Had it longer than I've had this cap." },
    } },
    .{ .lines = &.{"Under par! Odette came all the way over here to tell me. Still fancy a round of golf with me sometime?"}, .replies = &.{
        .{ .tone = .brag, .say = "Of course. How's that knee coming along?", .back = "A bit better every day. Soon as I can carry my bag up the hill, you've got yourself a match." },
        .{ .tone = .jab, .say = "I'd love to. Let's take the flatter path.", .back = "Aye. I know a good spot along there to sit and watch the birds if my knee starts playing up." },
        .{ .tone = .shrug, .say = "How about a putting match to start with?", .back = "You're on! I'll meet you out front. Loser makes the tea." },
    } },
};
const copies = [_]Script{
    .{ .lines = &.{"I'm making some prints tonight. Would you like another copy of that photo of you and Odette?"}, .replies = &.{
        .{ .tone = .brag, .say = "Yes, one for the clubhouse wall.", .back = "I'll ask Bram to hang it. He's the only one of us who can get a picture straight on the first try." },
        .{ .tone = .jab, .say = "I'd love a new photo with you in it instead.", .back = "I'd like that! I'll bring my tripod. You'll have to tell me what to do with my hands." },
        .{ .tone = .shrug, .say = "Yes, please. I'd like one for home.", .back = "Here, you can have this print. I've already written the date on the back and put it in an envelope." },
    } },
    .{ .lines = &.{"I caught the moment you finished under par! Look at Odette cheering behind you. Would you like a copy?"}, .replies = &.{
        .{ .tone = .brag, .say = "Yes! Let's hang it in the clubhouse.", .back = "I'll make a big print. Odette's going to want one for the booth, too!" },
        .{ .tone = .jab, .say = "Let's take another one with you in it!", .back = "All right! I'll set the timer. Save me a spot in the middle this time." },
        .{ .tone = .shrug, .say = "Yes, please. I'm taking that one home.", .back = "Here you go. I wrote your score on the back before I sealed the envelope." },
    } },
};

test "clubhouse dialogue fits the text limits at every stage of a visit" {
    const std = @import("std");
    for (std.enums.values(Member)) |who| for (std.enums.values(Tone)) |tone| {
        var v = Visit{};
        for (0..4) |_| {
            try v.script(who, false).checkText();
            v.answer(tone);
            try v.script(who, false).checkText();
            v.played(who, who.course());
            try v.script(who, true).checkText();
        }
    };
}

test "a visit needs a reply and its own outing before the next conversation" {
    const std = @import("std");
    for (std.enums.values(Member)) |who| for (std.enums.values(Tone)) |tone| {
        var v = Visit{};
        v.played(who, who.course());
        try std.testing.expect(!v.ready);
        v.answer(tone);
        v.played(who, 0);
        v.answer(.jab);
        try std.testing.expectEqual(@as(u16, 1), v.talks);
        try std.testing.expectEqual(tone, v.first);
        try std.testing.expect(v.script(who, false).replies.len == 0);
        v.played(who, who.course());
        try std.testing.expect(v.ready and v.script(who, true).replies.len > 1);
        v.answer(.shrug);
        v.played(who, 0);
        try std.testing.expect(v.ready and v.script(who, false).replies.len > 1);
        v.answer(.brag);
        try std.testing.expectEqual(tone, v.first);
        try std.testing.expect(!v.ready);
    };
}
