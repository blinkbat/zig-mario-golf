# Greenhorn in late autumn

Open the [comparison gallery](../shots/solstice/index.html) or [watch the 19-second reel](../shots/solstice/motion.mp4). The gallery has 33 before-and-after views and seven new studies. The tree comparisons start after the first lighting changes so the differences in the branches are easier to see. All the pictures come from the game.

## Last light at the club

| Where to look | What changed |
| --- | --- |
| [Under the oak](../shots/solstice/now/boughs-oak-gust.png), [pine](../shots/solstice/now/boughs-pine-gust.png) and [birch](../shots/solstice/now/boughs-birch-gust.png) | Follow the wood from the trunk to the lowest leaves. Each fork starts on its parent and each crown closes around a fixed point. The outer leaves flex, with the smaller sprays sewn into an edge. The bark markings stay on the birch as it recedes. |
| 0–5.4 s | Watch the scarf tails separate as the golfer turns, overshoot the stop and drop back toward the bag. The shoulders lead the turn. The hem and club bag follow. The chipped horn, hood seam, strap and brass pin stay legible against the sky. |
| 5.4–9 s | Odette tilts her bill toward the listener. The crest, neck and mantle follow at different rates. In the clubhouse Bram rests both hands on a planted stick. The flat cap, cheek stripes and heavy coat give him a different silhouette from Nell. |
| 9–12.3 s | Nell takes the camera from chest to eye and back. Check both wrists against the camera and watch the ears clear the top of the frame. |
| 12.3–16.5 s | The strike slows to half speed. Step across frame 458 for ball contact. The reverse view shows the club carrying through, the loose scarf and the different shapes of the clubs in the bag. |
| 16.5–19.2 s | The golfer gathers before the jump and bends at the knees on landing. Odette's feet remain planted. |
| [First tee](../shots/solstice/now/tee1.png) and [Bellwater](../shots/solstice/now/new-hole-4.png) | Broad cloud shapes hold the horizon together. Violet shade and a narrow rim separate figures from the wood. Brush marks on bark, wool and foliage fade with distance. |

The scarf uses two independent strips with fixed steps at 120 Hz. Each strip has a pinned collar, a pair of flexible edges, length and shear constraints, bending resistance, gravity and drag. Wind is converted from mph to yards per second. The visible and shadow passes follow the same curves. The coat hem and mantle use damped motion. The flag bends along an arc as the wind falls.

The tree test follows triangle connections at matching positions and wind weights across all 24 meshes. The six tree studies pair still air with a 12 mph crosswind. Another test checks the view past the clubhouse roof while the player runs toward it.

### What still merits a close look

1. **Scarf contact.** The body, arm and bag use simple collision shapes. The two ends can cross each other. Check tight turns against the bag rim and the club shafts before adding more collision shapes.
2. **Woodland at playing speed.** Track one tree while the camera moves between detail levels. The fixed shadow on the ground can separate from moving tips in strong wind. The ball still uses the course's existing trunk and crown collision shapes.
3. **Hardware playback.** These studies used CPU rendering with Mesa. Check moving silhouettes, frame pacing and the thinnest marks on the intended GPU at playing resolution.

The special capture filter `--shot motion` writes 576 numbered frames at 30 fps under `shots/motion`. The regular still pass includes the tree and character studies.

## Earlier course reel

The [15-second course reel](../shots/greenhorn.mp4) shows the previous character work. Pause at 8.3 seconds for the strike. The [close studies](#the-strike-frame-by-frame) show how the stance changes on a slope.

## Comparing the poses

Open the [animation reel and comparison gallery](../shots/autumn/index.html) to see the poses in sequence. The [silent reel](../shots/autumn/motion.mp4) uses the game renderer, study cameras and a cut just after impact. The stills include the views a player sees with the interface on.

| Time | Detail to watch |
| --- | --- |
| 0:00 | A glance into the light changes the shape of the hood opening. The hand stays on the bag strap. |
| 0:02 | The boots carry the weight across the lawn. The scarf keeps moving when the body stops. |
| 0:04.5 | Odette lowers her head to speak. Watch the hinge of the lower bill and the change in the curve of the neck. |
| 0:06.9 | Watch both hands travel together through impact around 0:09.7. The reverse view shows the heel turn and the club settling behind the shoulder. |
| 0:11 | The fist drops and the leaves turn edge-on as they fall. Compare the shoulders in `slump`. |

## The two portraits

Start with `portrait-greenhorn` and `portrait-odette` in the [capture list](../src/shots.zig). Both sit in the same last hour of daylight. Greenhorn has a closed, heavy shape with a small opening of light. Odette carries her weight low, leaving the space under the bill open. The little brass sprig on each collar belongs to the same club.

Shrink the portraits to the size of the figures in `talk`. The cut horn, the angle of the two lights and the line from Odette’s crown to the tip of her bill should survive. Let the brasswork and brush marks disappear first. If a face gets lost, clear the background behind it before thickening the ink.

## Character and material review

Open the [visual studies](../shots/atelier/index.html) and use **Show earlier** to compare matching frames. Select a picture to inspect the full capture.

Start with `title` and `title-drift`. The paper grain stays still while the camera moves. It belongs to the title screen. On the course the brush marks travel with the object, so a sleeve can turn without the texture sliding over it.

| Study | What to look for | What changed |
| --- | --- | --- |
| `hero-front`, `hero-side`, `hero-back` | The circular rim looked like a helmet. In profile the two horns could merge, and the iron touched the hood. | One folded opening surrounds two narrow lights. A cut crown distinguishes the stub. The patch, scarf and angled bag break up the back silhouette. |
| `stride-recovery`, `swing-top` | A straight leg at full reach and the scarf cutting through the lower face were easiest to see from the side. | The pelvis carries the step. The hem lifts with the leg. The neck compensates for shoulder rotation, and the shadow follows the cloth. |
| `kit`, `swing-bank`, `swing-finish` | Cylinders at the elbows and round gloves hid the grip. The shaft disappeared behind the head. | Shaped sleeves meet leather gloves. The club wraps around the shoulder and the gaze leaves the ball after contact. |
| `odette-side`, `odette-turn`, `odette-speaking` | A straight neck and fixed bill made the whole figure turn as one piece. | Head, throat and shoulders share the turn. Her feet take separate steps. The bill follows speech and comes to rest when a line is skipped. |
| `pennant`, `approach`, `shore` | The flag split into two strips and the pond looked like cracked ice. | A continuous swallowtail curls in the wind. The aiming mark sits lower when it lines up with the pin nearby. Foam breaks at the bank among the reeds. |

## Reading the hole

Start with `putt`, `putt-short` and `putt-roll` in the [capture list](../src/shots.zig). At a glance the eye should go from the ball to the cup. On a second look it should be possible to read the break. Once the ball moves it should have the green to itself.

| Area | What drew the eye away | What changed |
| --- | --- | --- |
| Putting | Large chevrons covered the turf and competed with the aim dots. The meter and pin used different units. | Fine lines follow each two inches of elevation. A few tapered strokes travel downhill, faster on steeper ground. Both fade near the ball and cup and disappear on the stroke. The putter reads in feet, with rise in inches. |
| Greenhorn | A plain coat and rigid bag merged into one shape from behind. | The flared hem, uneven horns, patched hood, bound seams and warm scarf separate at playing distance. The clubs have distinct heads. Leather straps and a small crest reward a closer look. |
| Walk and swing | Drifting boots, a stiff follow-through and a floating shadow weakened the sense of weight. | The walk plants the boot through the loaded part of the step. Hips, arms and wrists lead in sequence. Both hands follow one grip. The trail heel turns about the toe and the stance follows the lie. |
| Odette | The booth crowded her profile. A stationary face made dialogue feel disconnected. | The lamp sits clear of the beak. A long neck, overlapping feathers and a short mantle keep her silhouette distinct. Head and bill movement carry the line. |
| Light and texture | Similar trees and flat surfaces made the distance hard to judge. | Rose at the club gives way to mustard on the course. Violet shade, thin warm edges, layered tree crowns and distant ridges separate the planes. Small brush marks recede with distance. |
| Course | The landmark was hard to read from the tee. Water detail broke into a regular network. | A larger Milkmaid stands against the sun. Broken reflections, reeds and a narrow foam line describe the shore. |
| Shot feedback | Large marks and the end camera competed with the golfer. | The camera holds the finish. A brief turquoise accent marks pure contact. Falling leaves frame a good result and the shoulders drop on a bad one. |

## The strike, frame by frame

The [course reel](../shots/greenhorn.mp4) runs at 30 frames per second. The camera stays on the golfer from the takeaway at 5.8 seconds through the finish. Scrub around 8.3 seconds to watch the grip, the ball and the trail heel together. The flight, pennant and celebration are separate studies.

| Frame | What to check |
| --- | --- |
| [Contact](../shots/swing-contact.png) | The club face meets the back of the ball. A clump of turf used to appear inside it and cut a crescent out of the silhouette. The chips now grow into the space the ball leaves. |
| [Bunker lip](../shots/swing-lip.png) | Follow the slope from the bag to the soles. Each boot takes its own angle. The back toe stays put as the heel turns, and the top of the leg yields under the coat before the knee locks. |
| [Sand](../shots/swing-divot.png) | The smaller grains borrow the sand color. The eye should follow the ball above the disturbed patch. |
| [Close conversation](../shots/talk-near.png) | Keep a sliver of sky between the bill and the horn. Odette draws her neck back, leaving the listener room without breaking eye contact. |

A sweep around the greenside bunker sampled 952 positions, 12 directions, four swing poses and both legs. With the boots seated separately, 7,196 of 91,392 leg poses exceeded reach. The adjustment under the coat brought that count to zero. The lead heel stayed within 0.005 yards of the ground in every sample.

The original triangles could miss the height used for play by 0.072 yards in that sweep. The renderer now splits a patch until the diagonal matches the ground within 0.005 yards, about 0.18 inches. That added about 19% to the terrain triangle count on Milkmaid’s Lane and 16% at the club. Check the cost on the target GPU when reviewing frame times.

## Checks worth repeating

- Compare `hero-side`, `stride`, `stride-recovery` and `stride-left`. Watch the knee at the front hem, the loaded heel and the clearance between the club heads and the hood.
- Compare `swing-top`, `swing-contact`, `swing-bank`, `swing-through` and `swing-finish` with `contact` and `finish`. The studies omit guides and the impact burst so the grip stays visible. The playing views show the actual camera and feedback.
- Compare `talk-near` and `talk-far`. Both faces should remain legible against the sky, with the speech panel clear of the beak.

## Frame-by-frame inspection

The [15.5-second study](../shots/dusk/index.html) holds one camera through the entire drive. Select **Pause at impact** for frame 246. Step back to see the club approaching the ball, then forward to 247 to see the ball separate and the turf lift. Watch the grip through the turn at half speed. The trailing heel should release before the club settles behind the shoulder.

The gallery below the film has 43 paired views and five new studies. Drag the divider to uncover the earlier capture on the left. A few dialogue and profile views also changed camera position.

| View | What to inspect |
| --- | --- |
| The walk at 2.5 seconds | One hand braces the strap as the free arm swings. Watch for the hand drifting off the leather when the gait slows. |
| Odette at 5 seconds | The bill opens under a steady crown. Follow the line of the neck down to the mantle when she inclines her head. |
| The flag at 11.5 seconds | The sprig bends with the cloth. At putting distance the binding should disappear before the two tails merge. |
| `milkmaid` and `tee1` | Raised apron straps cast a row of sharp teeth across the chest. A carved bib now catches the light in one plane. At the tee the broken rope and single pail carry the silhouette. |
| `shore` | Shallow strokes break up the reflected trees. Follow the foam around the bend to check that it stays on the waterline where the bank steepens. |

## Highest-value checks in play

1. Watch a first-time player read a long sidehill putt at normal viewing distance. If the direction takes too long to pick up, increase the contrast at the moving tips before adding more marks.
2. Turn while walking, stop halfway through a step and resume in the opposite direction. Check the bag, coat and planted boot together. Still frames only cover selected phases.
3. Follow the ball past the tree line on the target display. Check for shimmer in the foliage, distant flag and narrow strokes, then measure frame times on the target GPU before increasing detail.

## Where another pass would pay off

| Priority | Opportunity | Check before changing the art |
| --- | --- | --- |
| 1 | Weight transfer across a change of slope | In `swing-lip` the boots now sit independently on the sand. Sweep the aim across the lip and watch the knees as each sole crosses a triangle edge. If a knee snaps straight, first check hip height against ankle reach. Preserve the planted toe and club contact. |
| 2 | The handoff between looking around and listening | Start a conversation during a sideways glance, then skip a line and leave. Check for a sudden change of gaze or a moving bill after the line ends. At the closest approach, watch the space between the near horn and the tip of the bill. |
| 3 | Material detail in motion | Watch the pocket welt, hood patch and feather tips as the camera pulls away. If an edge flashes, simplify that small shape at distance. Keep the broad violet shadow and the coat’s lower edge intact. |
| 4 | Wind at the shoreline | Compare the folded leaves in `holed` with the loose leaves by the trees. During a gust the flag, reeds and airborne leaves should agree on direction. Check where the moving foliage meets its baked shadow before spending more time on distant branches. |
