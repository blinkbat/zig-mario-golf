const std = @import("std");
const talk = @import("talk.zig");
const Script = talk.Script;
const Line = talk.Line;
const Tone = talk.Tone;

pub const host = "Odette";
pub const arc = 3;

pub const Rapport = struct {
    /// Holes that began with you answering her. Silence leaves things as they were.
    chapter: u16 = 0,
    /// Your answer on the first tee. It sticks once you finish that hole.
    opening: ?Tone = null,
    /// Everything you've said since, by how you said it.
    said: std.EnumArray(Tone, u16) = .initFill(0),
    /// She has shown you your page.
    book: bool = false,
    /// The last hole against par.
    last: ?i32 = null,
    /// She has yet to bring up the last hole.
    news: bool = false,
    spoke: bool = false,

    pub fn begin(r: *Rapport) void {
        r.spoke = false;
    }
    pub fn answer(r: *Rapport, tone: Tone, on_tee: bool) void {
        r.said.getPtr(tone).* +|= 1;
        if (!on_tee) return;
        r.spoke = true;
        if (r.chapter == 0 or r.opening == null) r.opening = tone;
    }
    pub fn finish(r: *Rapport, over_par: i32) void {
        if (r.spoke) r.chapter +|= 1;
        r.spoke = false;
        r.last = over_par;
        r.news = true;
    }

    fn running(r: *const Rapport) Tone {
        return r.opening orelse .shrug;
    }
    fn habit(r: *const Rapport) Tone {
        return @enumFromInt(std.mem.indexOfMax(u16, &r.said.values));
    }
    pub fn note(r: *const Rapport) Line {
        return notes.get(r.running());
    }
    /// 0 for a stranger, 1 once you're friends.
    pub fn warmth(r: *const Rapport) f32 {
        return @as(f32, @floatFromInt(@min(r.chapter, arc))) / arc;
    }

    pub fn onTee(r: *const Rapport) Script {
        return switch (r.chapter) {
            0 => first_tee,
            1 => second_tee.get(r.running())[@intFromBool((r.last orelse 0) < 0)],
            2 => third_tee.get(r.running()),
            arc...arc + friend_tee.len - 1 => friend_tee[r.chapter - arc],
            else => regular_tee[(r.chapter - arc - friend_tee.len) % regular_tee.len],
        };
    }
    pub fn onShot(r: *const Rapport, e: Event) Script {
        return exchanges.get(e)[r.chapter % arc];
    }
    /// What she has to say at the club about the hole just played, if anything.
    pub fn atClub(r: *const Rapport) ?Script {
        if (r.owedPage()) return pages.get(r.running()).get(r.habit());
        if (!r.news) return null;
        const last = r.last orelse return null;
        const result: usize = if (last < 0) 0 else if (last == 0) 1 else 2;
        return switch (r.chapter) {
            0 => null,
            1 => acquaintance[result],
            2 => company[result],
            else => friend[result],
        };
    }
    fn owedPage(r: *const Rapport) bool {
        return r.chapter >= arc and !r.book;
    }
    pub fn heard(r: *Rapport) void {
        if (r.owedPage()) r.book = true;
        r.news = false;
    }
};
const notes = std.EnumArray(Tone, Line).init(.{ .brag = "Odette used to sneak in practice before breakfast.", .jab = "Odette likes a quiet walk as much as I do.", .shrug = "Odette saved me the window seat beside her." });

pub const Event = enum { water, out, sand, mishit, yip, pure };
const Exchange = [arc]Script;

const first_tee = Script{ .lines = &.{"I meant to ask you at the booth. What made you join the club?"}, .replies = &.{
    .{ .tone = .brag, .say = "I want to beat my brother. Just once.", .back = "Oh, I know that feeling! I used to sneak out and practice before breakfast just to beat my sister.", .follow = &brother },
    .{ .tone = .jab, .say = "I like to play golf in peace and quiet.", .back = "Of course. I'll hang back and keep score. Give me a wave if you need me.", .quiet = true },
    .{ .tone = .shrug, .say = "I just moved here. I hardly know anyone.", .back = "Then come sit with me at the clubhouse after your round. I'll save you the good seat by the window.", .follow = &window_seat },
} };

const brother = Script{ .air = .amused, .lines = &.{"What'll you do when you finally beat your brother?"}, .replies = &.{
    .{ .tone = .brag, .say = "Frame the scorecard. Hang it in his kitchen.", .back = "Right where he'll see it every morning! You'll want a nice, neat scorecard, then. I'll sharpen my pencil." },
    .{ .tone = .shrug, .say = "Ask him to play again. I miss him.", .back = "I know what you mean. My sister and I used to spend the whole walk home planning our next game." },
} };

const window_seat = Script{ .air = .moved, .lines = &.{"Would you like me to introduce you to a few people over tea, or shall we start with just the two of us?"}, .replies = &.{
    .{ .tone = .brag, .say = "Introduce me! Who should I meet first?", .back = "Bram. He's the one by the fire in the flat cap. Ask him about the heron at Bellwater." },
    .{ .tone = .shrug, .say = "Just us, if that's all right.", .back = "Just us, then. You can tell me about the place you moved from, if you like." },
} };

const second_tee = std.EnumArray(Tone, [2]Script).init(.{
    .brag = .{
        .{ .lines = &.{"That brother you're hoping to beat... did he teach you to play golf?"}, .replies = &.{
            .{ .tone = .brag, .say = "Yeah. He cut down an old club for me.", .back = "Keep that club! I've still got my first one tucked behind the kitchen door." },
            .{ .tone = .jab, .say = "He tried. We argued the whole afternoon.", .back = "My sister used to reach over and move my hands on the club. Drove me absolutely mad." },
            .{ .tone = .shrug, .say = "No. He doesn't even know I'm practicing.", .back = "I'd give anything to see his face when you ask him to play!" },
        } },
        .{ .lines = &.{"Be honest. Would that last score have been enough to beat your brother?"}, .replies = &.{
            .{ .tone = .brag, .say = "Easily! He's happy if he makes par.", .back = "You've got to keep that scorecard. Here, let me put the date on it." },
            .{ .tone = .jab, .say = "Probably. He'd demand a rematch.", .back = "My sister once made me play the same hole five times. We finished in the dark." },
            .{ .tone = .shrug, .say = "Maybe. He's having a good year.", .back = "Well, you can still send him the scorecard. I'd be awfully proud of that one." },
        } },
    },
    .jab = .{
        .{ .lines = &.{"You said you like the quiet here. Do you feel like talking while we play?"}, .replies = &.{
            .{ .tone = .brag, .say = "Sure. Tell me what you think of my shots.", .back = "I'd love to. You'll know it's a good one if I forget to write down the score." },
            .{ .tone = .jab, .say = "I'd like to play this hole in silence.", .back = "Sure. I'll just keep score.", .quiet = true },
            .{ .tone = .shrug, .say = "A little. I'm glad you came along.", .back = "Me too. I was hoping you'd ask me to walk with you again." },
        } },
        .{ .lines = &.{"You played well on that last hole. Would you like some quiet again?"}, .replies = &.{
            .{ .tone = .brag, .say = "No, tell me if I make a good shot!", .back = "Oh, you'll hear me! I nearly shouted when that last ball went in." },
            .{ .tone = .jab, .say = "Yes, let's talk after this hole.", .back = "You got it. I'll keep score and let you enjoy the birds.", .quiet = true },
            .{ .tone = .shrug, .say = "We can talk. It settles my nerves.", .back = "Mine too. My hands used to shake so much I could barely get the ball on the tee." },
        } },
    },
    .shrug = .{
        .{ .lines = &.{"How's the move going? Are you settled in yet?"}, .replies = &.{
            .{ .tone = .brag, .say = "Nearly. I unpacked the last box yesterday.", .back = "Already? I found a box marked KITCHEN in my spare room three years after I moved in." },
            .{ .tone = .jab, .say = "I'm still eating off a box.", .back = "I've got a little table in the garage if you want it. It's just the right size for two.", .follow = &table },
            .{ .tone = .shrug, .say = "I've unpacked. I miss my friends, though.", .back = "I know. It's the coming home to an empty house that got to me. Come have supper with us tonight." },
        } },
        .{ .lines = &.{"That was a lovely finish! Where did you learn to play like that?"}, .replies = &.{
            .{ .tone = .brag, .say = "I grew up right beside a golf course.", .back = "So did I! I used to fall asleep to the sound of the sprinklers starting up." },
            .{ .tone = .jab, .say = "Lots of evenings at the driving range.", .back = "I remember those evenings. Blisters on both thumbs and still wanting one more bucket." },
            .{ .tone = .shrug, .say = "A friend taught me before I moved here.", .back = "You ought to send them that scorecard. Imagine how pleased they'd be!" },
        } },
    },
});
const third_tee = std.EnumArray(Tone, Script).init(.{
    .brag = .{ .lines = &.{"You know, talking about your brother's got me thinking about my sister. I miss playing golf with her."}, .replies = &.{
        .{ .tone = .brag, .say = "Why don't you ask her to play on Sunday?", .back = "Sunday... she'd like that. We used to get here early and split a pot of tea before the first tee." },
        .{ .tone = .jab, .say = "When did you two last play?", .back = "June. We had a silly argument on the drive home. I keep picking up the phone and putting it down." },
        .{ .tone = .shrug, .say = "I miss playing with my brother too.", .back = "Maybe we should both make a phone call tonight." },
    } },
    .jab = .{ .lines = &.{"I like the quiet too. I used to sit in my car after work for ten minutes, just listening to the rain."}, .replies = &.{
        .{ .tone = .brag, .say = "I'd like some quiet on this hole too.", .back = "Of course. I'll keep score from back here. Enjoy your walk.", .quiet = true },
        .{ .tone = .jab, .say = "Did sitting in the car help?", .back = "It did. By the time I went inside, I actually wanted to hear about everybody's day." },
        .{ .tone = .shrug, .say = "I've done that too. Sometimes I still do.", .back = "Oh, I'm glad you told me. I used to wonder if anyone else did that." },
    } },
    .shrug = .{ .lines = &.{"Nell's bringing a stack of old club photos to tea. Want to join us in the clubhouse after your round?"}, .replies = &.{
        .{ .tone = .brag, .say = "Oh, I'd love to see those!", .back = "There's one of Bram on his very first day here. Same cap, would you believe it?" },
        .{ .tone = .jab, .say = "I can't today. Save a few for next time?", .back = "I'll tuck my favorites in the back of the album for you." },
        .{ .tone = .shrug, .say = "Will you walk over with me?", .back = "Of course. I'll wait on the steps and we'll go in together." },
    } },
});
const table = Script{ .lines = &.{"Would you like that little kitchen table? It wobbles a bit, but I know how to fix it."}, .replies = &.{
    .{ .tone = .brag, .say = "Yes! Come over for supper once it's set up.", .back = "I'd love to. I'll bring the table and a pie. You just tell me which night." },
    .{ .tone = .shrug, .say = "Thanks, but mine arrives on Friday.", .back = "Friday! Come eat with us till then. We've always got room for one more." },
} };

const friend_tee = [_]Script{
    .{ .lines = &.{"First time in two years I've brought my clubs! I nearly went back out to the car for them just now."}, .replies = &.{
        .{ .tone = .brag, .say = "Go get them. I'll wait right here.", .back = "Oh, give me till the end of your round. I had to work up the nerve just to put them in the car!" },
        .{ .tone = .jab, .say = "What made you want to play again?", .back = "Watching you. Yesterday I caught myself writing my own name next to yours on the scorecard." },
        .{ .tone = .shrug, .say = "Are you nervous about playing again?", .back = "Terribly. I took a few practice swings in the kitchen last night when nobody was home." },
    } },
    .{ .lines = &.{"Could I try your five iron after the round? I've been eyeing it since you took it out of the bag."}, .replies = &.{
        .{ .tone = .brag, .say = "Take it for the afternoon if you like.", .back = "Really? Oh, thank you! I was going to ask for two swings and hope you'd let me take a third." },
        .{ .tone = .jab, .say = "Sure. Where's yours?", .back = "In Bram's shed, I think. He borrowed it to fish a hat out of the marsh." },
        .{ .tone = .shrug, .say = "Sure. Will you watch my swing first?", .back = "I'd be delighted. My sister used to watch mine from the porch while she shelled peas." },
    } },
    .{ .lines = &.{"I've been up since four. I heard the milk truck go by and that was the end of my night's sleep."}, .replies = &.{
        .{ .tone = .brag, .say = "I was up too. We could've had breakfast.", .back = "Next time! I made enough toast for two and ate the lot standing at the sink." },
        .{ .tone = .jab, .say = "Do you want to sit down for a bit?", .back = "I'm all right. I've been looking forward to this walk since breakfast." },
        .{ .tone = .shrug, .say = "Let's take the long way and walk slowly.", .back = "That sounds lovely. I haven't had a proper look at the trees all week." },
    } },
    .{ .lines = &.{"I went out to practice putting before I opened the booth this morning. Still had my coat on!"}, .replies = &.{
        .{ .tone = .brag, .say = "How many putts did you make?", .back = "Just the first one. I spent half an hour trying to make another." },
        .{ .tone = .jab, .say = "Why so early?", .back = "I wanted to miss my first few putts in private, if you must know." },
        .{ .tone = .shrug, .say = "How did it feel to putt again?", .back = "A bit strange. Then I heard the ball drop in the cup and wanted to stay there all morning." },
    } },
};
const regular_tee = [_]Script{
    .{ .lines = &.{"I've been talking to people at the booth since breakfast. Mind if we play this hole in peace and quiet?"}, .replies = &.{
        .{ .tone = .jab, .say = "Sounds lovely. Let's enjoy the quiet.", .back = "Thanks. I've been looking forward to a quiet walk with you.", .quiet = true },
        .{ .tone = .shrug, .say = "Sure. Everything all right?", .back = "Oh, yes. Just a long day at the booth. I'm glad it's you I'm walking with.", .quiet = true },
    } },
    .{ .lines = &.{"I've got your scorecard ready. What are you hoping to do out here today?"}, .replies = &.{
        .{ .tone = .brag, .say = "I want to beat my best score here.", .back = "Then I'm glad I brought a spare pencil! I press awfully hard when it gets close." },
        .{ .tone = .shrug, .say = "I'm trying to slow down my swing.", .back = "My sister used to hum a waltz while she practiced. I still hear it when I swing." },
    } },
    .{ .lines = &.{"Will you stop by the clubhouse after your round? We're having tea by the windows."}, .replies = &.{
        .{ .tone = .brag, .say = "I think I've got another round in me.", .back = "I thought you might! I'll be at the booth till dark." },
        .{ .tone = .shrug, .say = "Maybe. Who's there today?", .back = "Bram and Nell. He's trying to put dates on all her old course photos." },
    } },
};
const exchanges = std.EnumArray(Event, Exchange).init(.{
    .water = .{
        .{ .lines = &.{"Straight into the water! Need a ball? I've got two in my pocket."}, .replies = &.{
            .{ .tone = .brag, .say = "Plenty, thanks. I came prepared.", .back = "Good. I always pack an extra sleeve of balls when I know there's water on a course." },
            .{ .tone = .shrug, .say = "Could I borrow one? That was my last ball.", .back = "Here, have two. The little blue dots are mine. My sister and I used to get our balls mixed up." },
        } },
        .{ .lines = &.{"Did you see where your ball went into the water? I lost it in the glare."}, .replies = &.{
            .{ .tone = .jab, .say = "No, I was hoping you saw it.", .back = "I saw the splash. Then the sun came out and the whole pond turned silver." },
            .{ .tone = .shrug, .say = "Just short. I was sure I'd made it across!", .back = "So was I! I was halfway through saying what a lovely shot it was." },
        } },
        .{ .lines = &.{"Bram and I fish golf balls out of the water some mornings. How can I tell which one's yours?"}, .replies = &.{
            .{ .tone = .jab, .say = "I didn't mark mine. You can keep it.", .back = "I'll put it in the jar at the booth, then. People help themselves when they run out." },
            .{ .tone = .shrug, .say = "There's a red line through the number.", .back = "Red line through the number. Got it. I'll keep an eye out for you tomorrow morning." },
        } },
    },
    .out = .{
        .{ .lines = &.{"I lost your ball against the sky. Did you see where it came down?"}, .replies = &.{
            .{ .tone = .brag, .say = "Yes. Out of bounds, I'm afraid.", .back = "Ah, rotten luck. I'll keep a closer eye on the next one." },
            .{ .tone = .shrug, .say = "No. I lost it too.", .back = "I saw it cross the boundary, then I blinked and it was gone. Sorry." },
        } },
        .{ .lines = &.{"That's out of bounds. Want a minute to catch your breath before you hit another ball?"}, .replies = &.{
            .{ .tone = .jab, .say = "No, let me try that again while I'm warm.", .back = "All right. I'll move back a bit so you've got room to swing." },
            .{ .tone = .shrug, .say = "Please. I'm rushing every shot.", .back = "Take your time. I'm perfectly happy standing here in the sun." },
        } },
        .{ .lines = &.{"That went out of bounds. You all right?"}, .replies = &.{
            .{ .tone = .jab, .say = "Honestly? I'm getting pretty frustrated.", .back = "I know. You should hear some of the things I mutter into my scarf after a shot like that." },
            .{ .tone = .shrug, .say = "I'm fine. I thought it'd curve back.", .back = "So did I. I caught myself leaning sideways trying to help it along." },
        } },
    },
    .sand = .{
        .{ .lines = &.{"There it is! Can you see your ball down in the bunker?"}, .replies = &.{
            .{ .tone = .brag, .say = "I can! I love playing out of the sand.", .back = "You do? Then I'm watching closely. I could use a little help with my bunker shots." },
            .{ .tone = .shrug, .say = "No. Can you see how deep it's buried?", .back = "Hang on, I'll walk round the side. I can just see a little bit of it from here." },
        } },
        .{ .lines = &.{"Do you ever practice hitting out of sand? I used to get so nervous about bunker shots."}, .replies = &.{
            .{ .tone = .brag, .say = "Every week. I actually enjoy it.", .back = "Will you show me how you do it sometime? I always end up with sand down the back of my collar." },
            .{ .tone = .shrug, .say = "I wouldn't know where to start.", .back = "Bram taught me. He stood there raking the sand smooth for me till the sun went down." },
        } },
        .{ .lines = &.{"I used to spend an hour in the practice bunker after work. I'd come home with my shoes full of sand."}, .replies = &.{
            .{ .tone = .jab, .say = "What made you practice so much?", .back = "I once took six shots to get out of a bunker. My sister was very kind about it, which made it worse." },
            .{ .tone = .shrug, .say = "Did all that practice help?", .back = "It did! The first time I got out in one shot, I ran all the way back to the booth to tell Bram." },
        } },
    },
    .mishit = .{
        .{ .lines = &.{"Ouch. I felt that one from here! Did that shot sting your hands?"}, .replies = &.{
            .{ .tone = .brag, .say = "No, I'm all right. It sounded worse.", .back = "Good. I still remember how my fingers used to buzz after a bad hit on a cold morning." },
            .{ .tone = .shrug, .say = "A bit. Right through my fingers.", .back = "Oh, I hate that feeling. Let's give your hands a minute." },
        } },
        .{ .lines = &.{"I shifted my bag just as you swung. Did I put you off?"}, .replies = &.{
            .{ .tone = .jab, .say = "A little. I saw you move.", .back = "I'm sorry. I'll put the bag down before you take the next shot." },
            .{ .tone = .shrug, .say = "No, that was all me. I swung too soon.", .back = "All right. I was standing here wishing I could take that little shuffle back." },
        } },
        .{ .lines = &.{"I've been chatting away, haven't I? Would you like some quiet for the rest of this hole?"}, .replies = &.{
            .{ .tone = .jab, .say = "Yes, please. I need to concentrate.", .back = "Of course. I'll let you finish in peace.", .quiet = true },
            .{ .tone = .shrug, .say = "Keep talking. I'm just cross with my swing.", .back = "I get that way too. Sometimes I'll spend the whole walk home practicing the swing I meant to take." },
        } },
    },
    .yip = .{
        .{ .lines = &.{"Oh! I was so sure that putt was going in."}, .replies = &.{
            .{ .tone = .jab, .say = "Me too. I barely stopped to aim.", .back = "It's easy to rush a short putt. I used to be halfway to the cup before the ball stopped rolling." },
            .{ .tone = .shrug, .say = "I couldn't tell which way it'd roll.", .back = "I had my head tilted so far over trying to read that slope, my pencil fell out." },
        } },
        .{ .lines = &.{"Short putts make me nervous when someone's watching. Do you get that too?"}, .replies = &.{
            .{ .tone = .jab, .say = "Yes. Can we talk after I finish this hole?", .back = "Of course. I'll keep quiet and give you a bit of room.", .quiet = true },
            .{ .tone = .shrug, .say = "Yes. I squeeze the life out of the putter.", .back = "Me too! I'd get back to the booth with the grip pattern pressed into my palms." },
        } },
        .{ .lines = &.{"Sorry! I started walking while you were putting. Did I distract you?"}, .replies = &.{
            .{ .tone = .jab, .say = "A bit. Will you wait till the ball stops?", .back = "I will. I get so eager to see where the ball's going that my feet start moving." },
            .{ .tone = .shrug, .say = "No, I just missed. You're fine.", .back = "Oh, good. I was ready to apologize all the way back to the clubhouse." },
        } },
    },
    .pure = .{
        .{ .air = .startled, .lines = &.{"What a lovely, clean hit! How did that swing feel?"}, .replies = &.{
            .{ .tone = .brag, .say = "Perfect! I want to do that again.", .back = "I wish you could've heard it from where I'm standing. Such a lovely, crisp little click!" },
            .{ .tone = .shrug, .say = "I barely felt the club touch the ball.", .back = "That's the bit I miss. You swing, the ball takes off, and for a second you wonder if you even hit it." },
        } },
        .{ .air = .startled, .lines = &.{"Now that was a lovely swing! Have you been sneaking in some practice?"}, .replies = &.{
            .{ .tone = .brag, .say = "Every chance I get. Even before breakfast.", .back = "I knew it! I used to go out before breakfast too. I'd be starving by the third hole." },
            .{ .tone = .shrug, .say = "No, and I wish I knew how I did that.", .back = "You looked completely at ease. I could watch you hit shots like that all afternoon." },
        } },
        .{ .air = .moved, .lines = &.{"I miss hitting a golf ball like that. I'd almost forgotten what a good swing sounds like."}, .replies = &.{
            .{ .tone = .brag, .say = "Borrow my club after the round?", .back = "Really? I'd like that very much. Let me take a few practice swings first." },
            .{ .tone = .shrug, .say = "When did you last play a full round?", .back = "Two years ago, with my sister. We got absolutely soaked and played every last hole." },
        } },
    },
});

const asides = std.EnumArray(Event, []const Line).init(.{
    .water = &.{ "Oh, in the water! I've got a spare ball.", "Here, take one of mine. The blue dot's my mark." },
    .out = &.{ "Ah, out of bounds. Rotten luck.", "I'll watch the next one for you." },
    .sand = &.{ "There's your ball! In the sand.", "I'll get the rake this time." },
    .mishit = &.{ "Take a breath. We've got time.", "Easy now. I'm in no hurry." },
    .yip = &.{ "Oh! I thought that putt was in.", "I held my breath the whole way." },
    .pure = &.{ "Beautiful swing!", "Oh, I love that sound!" },
});
pub fn aside(e: Event, said: usize) ?Script {
    const all = asides.get(e);
    if (said >= all.len) return null;
    return .{ .lines = all[said..][0..1], .air = if (e == .pure) .startled else .plain };
}

const acquaintance = [3]Script{
    .{ .lines = &.{"Under par! Shall I sign your scorecard so you can take it home?"}, .replies = &.{
        .{ .tone = .brag, .say = "Please! I've got someone to show it to.", .back = "There. I've put the date on it too. I still have the first scorecard I was proud of." },
        .{ .tone = .shrug, .say = "Will you keep it safe for me here?", .back = "I'll tuck it in the top drawer at the booth. That's where I keep the good pencils." },
    } },
    .{ .lines = &.{"That's par! You went awfully quiet on the walk back. Are you happy with your score?"}, .replies = &.{
        .{ .tone = .brag, .say = "I think I can do better.", .back = "I was hoping you'd say that. I've got time to walk another hole with you." },
        .{ .tone = .shrug, .say = "I'm thrilled. Par was all I wanted!", .back = "Then I'm thrilled too! I couldn't tell if you were pleased or adding up your shots again." },
    } },
    .{ .lines = &.{"How did that last hole feel? I always find the walk back seems longer when I'm over par."}, .replies = &.{
        .{ .tone = .brag, .say = "I want another try. I rushed my shots.", .back = "I'll come with you. We've got time to take the long way round." },
        .{ .tone = .shrug, .say = "I was nervous the whole time.", .back = "My first day here I was so nervous I missed the ball twice. Bram very kindly looked away." },
    } },
};
const company = [3]Script{
    .{ .lines = &.{"You looked straight at me when the ball went in! Did you know you'd finished under par?"}, .replies = &.{
        .{ .tone = .brag, .say = "Yes! I wanted to see your face.", .back = "I was trying so hard to stay quiet till the ball dropped. Then I think I scared every bird in the trees!" },
        .{ .tone = .shrug, .say = "No, I thought I'd lost count.", .back = "You and me both. I counted twice on the walk back. You're under par!" },
    } },
    .{ .lines = &.{"I make that par on the last hole. Have I counted your shots right?"}, .replies = &.{
        .{ .tone = .jab, .say = "I lost count. Can we go through it together?", .back = "Of course. Here, pull the card round so we can both see. Let's start at the tee." },
        .{ .tone = .shrug, .say = "That's what I got too. Par!", .back = "Good! My pencil went straight through the paper when I circled your score." },
    } },
    .{ .lines = &.{"Still thinking about that last hole? I saw you practicing your swing on the walk back."}, .replies = &.{
        .{ .tone = .jab, .say = "I keep wishing I'd aimed a bit differently.", .back = "I was wondering where I'd have aimed too. I could see three different ways to play that hole." },
        .{ .tone = .shrug, .say = "I'm trying to work out where I lost strokes.", .back = "Here, let's look at your scorecard together. I've got a few minutes before the next group arrives." },
    } },
};
const friend = [3]Script{
    .{ .lines = &.{"Under par! I wish Bram had seen that last shot. He loves a close finish."}, .replies = &.{
        .{ .tone = .brag, .say = "I'll tell him about it by the fire.", .back = "Take your scorecard. He'll want to hear about every shot, right down to which club you used." },
        .{ .tone = .shrug, .say = "How's Bram's knee these days?", .back = "Better. He walked all the way out to the booth this morning to bring me a cup of tea." },
    } },
    .{ .lines = &.{"You made par! I'm going to put the kettle on in the clubhouse. Fancy a cup of tea?"}, .replies = &.{
        .{ .tone = .jab, .say = "Only if I get to make the next pot.", .back = "Deal. You can have the big blue mug. It's the only one that keeps the tea hot." },
        .{ .tone = .shrug, .say = "Yes, please. I'll be in shortly.", .back = "I'll save you the seat by the window. It's lovely there this time of day." },
    } },
    .{ .lines = &.{"Want to talk through that last hole? Or shall we give golf a rest for a bit?"}, .replies = &.{
        .{ .tone = .brag, .say = "I'd rather go back out and try again.", .back = "All right. I could use another walk myself. Let me find my scarf." },
        .{ .tone = .shrug, .say = "Let's talk about something else for a while.", .back = "Gladly. Nell brought a whole tin of ginger biscuits this morning. Come help me finish them?" },
    } },
};
const page_replies = [_]talk.Reply{
    .{ .tone = .brag, .say = "Yes! Can we get the first tee time?", .back = "Six fifteen. I'll bring the tea. Mind the steps by the clubhouse, they're slippery that early." },
    .{ .tone = .jab, .say = "Yes, if you bring your clubs this time.", .back = "I will. I'll put them in the car tonight, before I have a chance to talk myself out of it." },
    .{ .tone = .shrug, .say = "I'd love to. I was hoping you'd ask.", .back = "Were you? I've been trying to get up the nerve since the second hole! Meet me here at seven." },
};
const invitations = std.EnumArray(Tone, Line).init(.{
    .brag = "How about a round together tomorrow morning? A little practice before you take on your brother.",
    .jab = "It's lovely and quiet before the first group arrives. Want to play golf together tomorrow morning?",
    .shrug = "Want to play a round with me tomorrow morning? Afterwards we can have breakfast with the regulars.",
});
const habits = std.EnumArray(Tone, Line).init(.{
    .brag = "You tell me exactly where you want the ball to land. Then I stand there holding my breath till it does.",
    .jab = "We walked halfway up that fairway without saying a word. I can't do that with many people.",
    .shrug = "I told you things on that walk I haven't even told my sister. You're easy to talk to, you know.",
});
const pages = blk: {
    var out: std.EnumArray(Tone, std.EnumArray(Tone, Script)) = undefined;
    for (&out.values, invitations.values) |*row, invitation| for (&row.values, habits.values) |*s, habit| {
        const lines = [_]Line{ "I had a lovely time out there with you today. I was a little sorry to see the clubhouse again.", habit, invitation };
        s.* = .{ .air = .moved, .lines = &lines, .replies = &page_replies };
    };
    break :blk out;
};

fn everyScript(comptime check: fn (Script) anyerror!void) !void {
    try check(first_tee);
    for (second_tee.values) |pair| for (pair) |s| try check(s);
    for (exchanges.values) |set| for (set) |s| try check(s);
    for ([_][]const Script{ &third_tee.values, &friend_tee, &regular_tee, &acquaintance, &company, &friend }) |set| for (set) |s| try check(s);
    for (pages.values) |row| for (row.values) |s| try check(s);
}

test "every question can be answered more than one way, and Odette always has the last word" {
    try everyScript(struct {
        fn check(s: Script) !void {
            try std.testing.expect(s.replies.len >= 2);
            for (s.replies, 0..) |r, i| {
                try std.testing.expect(r.back.len > 0);
                for (s.replies[0..i]) |other| try std.testing.expect(r.tone != other.tone);
            }
        }
    }.check);
}

test "Odette's conversations and passing remarks fit the dialogue limits" {
    try everyScript(Script.checkText);
    for (asides.values) |lines| try (Script{ .lines = lines }).checkText();
}

test "she warms to an answer on the tee and not to silence" {
    var r = Rapport{};
    r.begin();
    r.answer(.jab, false);
    r.finish(2);
    try std.testing.expectEqual(@as(f32, 0), r.warmth());
    try std.testing.expect(r.atClub() == null);
    for (0..arc) |_| {
        const before = r.warmth();
        r.begin();
        r.answer(.jab, true);
        r.finish(1);
        try std.testing.expect(r.warmth() > before);
        try std.testing.expect(r.atClub() != null);
    }
    try std.testing.expectEqual(@as(f32, 1), r.warmth());
}

test "you see your page once, at the end of the arc, and it knows how you talk" {
    for (std.enums.values(Tone)) |opening| for (std.enums.values(Tone)) |later| {
        var r = Rapport{};
        r.begin();
        r.answer(opening, true);
        const name = r.note();
        r.finish(0);
        for (1..arc) |_| {
            r.heard();
            try std.testing.expect(!r.book);
            r.begin();
            r.answer(later, true);
            r.finish(0);
            try std.testing.expectEqualStrings(name, r.note());
        }
        const shown = r.atClub().?;
        try std.testing.expectEqualStrings(habits.get(later), shown.lines[1]);
        try std.testing.expectEqualStrings(invitations.get(opening), shown.lines[2]);
        r.heard();
        try std.testing.expect(r.book and r.atClub() == null);
    };
}

test "walking off the first hole lets you answer her first question afresh" {
    for (std.enums.values(Tone)) |abandoned| for (std.enums.values(Tone)) |kept| {
        var r = Rapport{};
        r.begin();
        r.answer(abandoned, true);
        r.begin();
        r.answer(kept, true);
        r.finish(0);
        try std.testing.expectEqual(@as(?Tone, kept), r.opening);
    };
}

test "she runs out of remarks before you run out of mistakes" {
    for (std.enums.values(Event)) |e| {
        var said: usize = 0;
        while (aside(e, said)) |_| said += 1;
        try std.testing.expect(said > 0 and said < 5);
    }
}
