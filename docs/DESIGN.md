# Design

Greenhorn is a golf RPG: walk around a club, talk to its people, play, and decide what kind of golfer you're becoming. [What makes Mario Golf special](MARIO_GOLF.md) is the reference, and the [art rules](ART.md) cover the look.

## The slice

At Fernhollow Club you can walk into the clubhouse or ask Odette to start a round. Milkwood, Bellwater and Vesper Hill each have three holes. You can also play any hole on its own.

Each hole ends with a card and a chance to train if you leveled up. A full round shares one supply of power shots. The last card records the course total. The game saves completed holes, training and conversations between visits.

If the ball is still out at four over par, pick it up. If the running score reaches six over with holes left, head back early. Count penalties before deciding. Give practice XP and keep previous hole records and conversations. Leave the practice score and incomplete total out of the records.

## What we keep, and how

| What made it special | In Greenhorn |
| --- | --- |
| You start as nobody | You meet Odette at the booth, Bram by the fire and Nell by the windows |
| Three honest presses | Start, power, impact. Full power and pure impact save a power shot |
| Contact and spin are yours | Move the contact point during the swing. Double the last press for spin |
| Lies are gambles | The game shows the range a lie can cost you before you choose |
| Growth has a cost | One point a level. Training one skill rusts the others |
| The club is a place | You walk it, and some of it is for you to find |

## What we do differently

- **Slopes move.** Marks crawl downhill across the green, faster and hotter where it's steeper.
- **The landscape is the yardage book.** The impossible thing and the lone tree give you real lines to aim along.
- **People remember what you say.** Odette walks the hole with you and follows up on things you've told her.

## Dialogue

Use everyday language and give people time to talk. A character can get excited, interrupt a thought, tell a story or ask a second question because the answer matters to them. Let the player be warm, shy, enthusiastic or curious too. Read the conversation aloud. If two people could swap lines without anyone noticing, look for a detail that belongs to one of them.

### Character notes

- **Odette** keeps score and gets just as invested as the golfer. She leans with a shot, cheers a good finish and remembers what it felt like to compete with her sister. When someone needs quiet, she knows how to keep them company.
- **Bram** notices wet socks, the width of a path and the habits of a heron. He misses playing and worries about slowing people down. He finds it easier to talk about the work he's done for other golfers.
- **Nell** sees the scarf lifting in the wind and two friends walking in step. She'll stop halfway through an introduction when she sees a picture she wants. She's a little shy about being in one herself.

The club book is the golfer's notebook. Keep a telling detail from the conversation and put the next task on its own line.

### Conversations

Read the screen with the choices on its own. The previous line has disappeared. If someone wants to take photos, say so on this screen. Read each path aloud, including the response to the player's choice.

> **Nell** “Can I take some photos of you while you play Vesper Hill? I'd love to hang one in the clubhouse.”  
> **You** “Sure! I'd love a photo of my swing.”  
> **Nell** “Yes! Just as you finish your swing and the end of your scarf lifts up. That's the picture I want.”  
> **Nell** “Do you want to pose for the photo, or should I take it while you're playing?”  
> **You** “I'll hold my finish for you. How long?”  
> **Nell** “Just a second. Keep watching the ball, even after you hear the click. I always take two!”

The same question can lead to a different conversation.

> **You** “Can I pick which photo goes on the wall?”  
> **Nell** “Absolutely! Come find me after your round. We'll spread the photos out on the big table by the window.”

If a reply changes what happens during play, make that clear before the player picks it.

> **Odette** “You said you like the quiet here. Do you feel like talking while we play?”  
> **You** “I'd like to play this hole in silence.”  
> **Odette** “Sure. I'll just keep score.”

When someone remembers a previous conversation, give them something concrete to ask about.

> **Odette** “How's the move going? Are you settled in yet?”  
> **You** “I'm still eating off a box.”  
> **Odette** “I've got a little table in the garage if you want it. It's just the right size for two.”  
> **Odette** “Would you like that little kitchen table? It wobbles a bit, but I know how to fix it.”  
> **You** “Yes! Come over for supper once it's set up.”  
> **Odette** “I'd love to. I'll bring the table and a pie. You just tell me which night.”

Use `lines` to give a story more than one screen. Use a reply's `follow` for a question that grows out of that specific answer. The first answer drives the visit and the club book. A follow-up shapes the rest of the conversation. Skipping it keeps the answer already given.

## Odette

You get to know each other over three holes. The words are in [`banter.zig`](../src/banter.zig).

- **It moves on per hole played**, so it works with one hole or ten. A hole counts only if you answered her on the tee.
- **Your first answer gives her something to ask about later.** How you usually answer matters too.
- **Give the player distinct answers.** The internal tone names don't require a boast or a jab.
- **She stops play at most once a hole** to discuss a shot. After that she makes a few passing remarks. If you agree to play quietly, she leaves you to finish the hole in peace.
- **There is no friendship meter.** Notice what she remembers and how close she stands. The club book keeps a short note about your conversations.

Let conversations breathe at the booth, on the tee and after a round. During play, keep passing remarks short enough to read while watching the ball. Use exclamations when she's genuinely surprised or delighted.

## The clubhouse

Bram wants to hear about the path around the marsh at Bellwater. Nell wants to photograph you on Vesper Hill. Your first answer changes the follow-up after you play there. Later conversations can follow any hole, including a practice finish. Opening a conversation and backing out leaves the choice available. See [visits](../src/social.zig) and the [club book](../src/club_book.zig).

## Rules for whoever works on this

- Never hint at a secret in the interface, the docs or in dialogue.
- A lock is a question the player carries. Don't answer it nearby.
- Difficulty is judged by playing. Test mechanics directly, and never with an autoplay bot.

## Next

Match play against a rival, then a tournament that opens the next club.
