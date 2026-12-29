# Art rules

Greenhorn is **early-2000s cel shading at the end of autumn**: hard light, flat color, big quiet shapes. Mature, never cute. Freeze any frame and it should look like a still from a cartoon someone made for adults and never explained.

## The test

Capture a frame and open it. Ask:

1. Would someone hang this on a wall?
2. Squint. Can you still find the ball, the flag and the way to the hole?
3. Cover the interface. Could this be any other golf game? If so, start again.

## The rules

1. **Light has two tones.** A surface is lit or it's in shade, with a clean edge between them. At most one flat gleam on top. No gradients, soft shadows or hatching. Any texture stays a faint brush mark inside its tone.
2. **Shade is a color.** It shifts toward violet, never toward gray. [`plate.zig`](../src/plate.zig) holds it.
3. **Every place is a plate.** One short list of inks per hole. Pick the feeling first, then the inks. Grass doesn't have to be green, and the sky is never blue with white clouds.
4. **Never use black, never use white.** The darkest mark is the plate's ink and the lightest is its paper.
5. **The course reads in values.** Green lightest, then fairway, rough, deep rough. A player must be able to choose a shot from a gray copy of the frame.
6. **The line belongs to the living.** Only people and what they carry get an outline, and it stays thin.
7. **You can see the wind.** Pale streaks loop through the air, and foam draws the water's edge.
8. **One impossible thing per hole.** Far too big, long abandoned, never explained. It stands where a golfer would look anyway, so it is also something to aim at.
9. **Nothing is straight.** Walls lean, trunks wander, and no two sides match.
10. **Quiet.** Leave empty sky and empty ground. Few things move, and they move slowly, so the ball is the liveliest thing on screen.

## Outliers

A plate this consistent goes to sleep without something to wake it. Two inks belong to no plate, and **each means one thing**:

| Ink | Means | Where it goes |
| --- | --- | --- |
| `beckon`, hot pink | Go here | The flag, the pin on the map and meter, one lone tree behind the green, one stripe of the starter's awning |
| `bliss`, electric turquoise | You struck it pure | The perfect strip on the meter, the burst and trail of a pure shot, "Level up!" |

- Never use them to decorate. If the player can't act on it or didn't earn it, use the plate.
- Keep them small: one patch of `beckon` in the distance, one up close. `bliss` never lasts longer than the shot.
- They glow a little through shade and haze, so they carry across a whole hole.
- A new outlier needs a new meaning. The tests keep both clear of every plate ink, including in new plates.

## Characters

**Two good ones beat six.** Nobody new arrives until everyone here is finished from the front, the side, the back and mid-swing.

- Start from one shape you could cut out of paper and know at the far end of a fairway. Greenhorn is a hooded bell with uneven horns. Odette is a long S on two sticks.
- Inside the clubhouse, keep Bram's hands on his walking stick and Nell's camera clear of the reply panel. Check the nearest approach as well as the view from the doorway.
- Say as little as possible with the face. Greenhorn has two pale lights in the shadow of a hood and nothing else. No muzzles, no goggle eyes, no grins.
- Add one thing slightly wrong, such as the stub horn. One is enough.
- Mood comes from posture: the bow of the head, the hang of the arms, the drift of the scarf.

## Lettering and interface

- Labels are dark or paper slips, cut by hand. No pills, gradients, gloss or glowing buttons.
- One typeface family: IM Fell, cut from seventeenth-century type. Keep it 18 units or larger.
- Say it once, in few words. The picture comes first.

## Plates

| Place | Plate | Feeling | Inks that carry it |
| --- | --- | --- | --- |
| The club | `rose` | The last hour before supper | Dusty rose sky, bottle-green lawn, rust and plum trees |
| Milkwood | `mustard` | A hot, still afternoon that has gone on too long | Mustard sky, sage fairway, teal rough, rust woods |
| Bellwater | `fog` | Mist settling over the marsh | Mauve sky, pale sage fairway, violet water |
| Vesper Hill | `ember` | The last sun on the ridge | Orange horizon, ochre fairway, plum shadows |

## Normcore watchlist

Take these out on sight: lime grass, blue sky, puffy clouds, lollipop trees, polo shirts and visors, round dot eyes, plastic shine, candy-colored panels, bubble lettering, rainbow confetti.
