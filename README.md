# Greenhorn

A cel-shaded golf RPG built with Zig 0.14.1 and raylib. Get to know the people at Fernhollow Club and play nine holes across three courses.

It carries on the spirit of the Game Boy golf RPGs with its own world, characters and art. The font is [IM Fell](assets/IMFell-OFL.txt), under the SIL Open Font License.

## Play

On Windows, use Zig 0.14.1 at `..\.zigtoolchain\zig-x86_64-windows-0.14.1\zig.exe`. Run `.\run.cmd` to build and play. For a standalone copy, run `.\build.cmd -Doptimize=ReleaseFast` and open `zig-out/bin/greenhorn.exe`.

Your golfer is kept in `save.dat`, in the folder you start the game from. Delete it to begin again.

### Your first visit

Walk right to the starter's booth and talk to Odette. Pick **Milkwood**, **Bellwater** or **Vesper Hill**, then choose one hole or all three. The course menu shows your best scores against par. An **E** means even par.

To meet Bram and Nell, follow the path up the steps to the clubhouse and press **Z** at the door. Open the **club book** inside or outside to see what you agreed to and who has something new to say.

You earn XP after each hole and can train when you level up. If a round gets away from you, Odette walks you back to the club. You earn practice XP and keep any completed hole scores. The unfinished round stays out of your course records.

### Controls

| Action | Keyboard | Controller |
| --- | --- | --- |
| Walk, aim | Arrows or WASD | Left stick or D-pad |
| Enter or leave the clubhouse, confirm | Z, Space or Enter | A |
| Open the club book | Tab or C | RB |
| Choose course, then hole | Left / Right, then Up / Down | Left stick or D-pad |
| Back out of a menu | X | B |
| Change club | Up / Down | Up / Down |
| Talk, swing | Z, Space or Enter | A |
| Pick a reply | Up / Down | Up / Down |
| Say nothing | X | B |
| Shot type, putt length | X | B |
| Look ahead | Hold Tab or C | Hold RB |
| Pause | Esc | Start |
| Music | M | |
| Fullscreen | F11 | |

### The swing

1. Press **swing** to start the meter.
2. Press again to set the power.
3. Press a third time as the marker comes back to the turquoise strip.

- **Pure strike.** Hit the strip and the ball flies true. Set full power and hit the strip to earn “Nice Shot!” and keep your power shot.
- **Contact.** Hold a direction during the swing to choose where the club meets the ball. Low sends it high, and off-center curves it.
- **Spin.** Double the last press. Two swings give topspin, two shot-type presses give backspin, and one of each gives the super versions.

## Docs

- [Design](docs/DESIGN.md): what this is, and what comes next
- [Art rules](docs/ART.md): the look, and how to keep it
- [Visual review and remaining play checks](docs/POLISH.md)
- [What makes Mario Golf special](docs/MARIO_GOLF.md): research, pictures, video and where to get both games
