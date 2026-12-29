# AGENTS.md — Greenhorn

Read [Art rules](docs/ART.md) before changing anything the player sees and [Design](docs/DESIGN.md) before changing anything the player does. [Project and controls](README.md)

This is a vertical slice: three courses of three holes, and four characters. Make them better before adding more. Ask before adding a hole, a character or a system.

No Nintendo names, characters, music, maps or images anywhere in the game. [Research](docs/MARIO_GOLF.md) links to them and stops there.

Prefer code without comments. Commit, push or branch only when asked. Don't write secrets into docs or dialogue.

## Dialogue

Keep every conversation clear and full of character, including repeat visits, shot reactions and alternate branches. Give people room for a story, a follow-up question, an excited aside or a quiet moment. Let each person notice different things. Skip forced jokes and cryptic shorthand. Read the question and each reply aloud with the previous screen hidden. The player should understand what someone wants and what each answer means on the first read. See [voices and conversation examples](docs/DESIGN.md#dialogue).

## Build and verify

- `check.cmd` compiles, `test.cmd` runs the tests and `build.cmd -Doptimize=ReleaseFast` builds what `run.cmd` plays. End every change with that build.
- `shot.cmd [name]` renders scenes from `shots.zig` to `shots/` in a hidden window. Capture and open every visual change. Add a scene if none frames it. `--pace` prints milliseconds per frame.
- For windowless CPU captures on this desktop, copy the release executable beside Mesa's `opengl32.dll` and `libgallium_wgl.dll` in a scratch directory. Run it there with `--shot`, `windowsHide: true`, `GALLIUM_DRIVER=llvmpipe` and `LIBGL_ALWAYS_SOFTWARE=1`. Keep Mesa out of `zig-out/bin`.
- List each new source file in `main.zig`'s `test {}` block. The build refuses to run otherwise.
- Test invariants, not today's numbers. Never build an autoplay bot to judge difficulty.

## Course and ball

- One unit is one yard. A hole runs from the tee toward -Z, with right at +X.
- A `Layout` in `courses.zig` is baked into a `Ground`. Play and shaders read the same surface distances, so what you see is what you hit.
- Place things with `Ground.seat`. Anything solid needs its collision in `ground.zig` beside its shape.
- Yardages, lies and spin live in `swing.zig` and `ground.zig`. Growth lives in `golfer.zig`.

## Rendering

- Color comes from the plate in `plate.zig`. `beckon` and `bliss` each have one meaning and never decorate. [Outliers](docs/ART.md#outliers)
- The scene draws to an oversized canvas, then one pass outlines whatever was drawn with `ink(true)`: people and what they carry.
- Low alpha means self-lit. Use `gfx.selfLit` rather than setting it by hand.
- Meshes are built in code through `gfx.Builder`. Give anything the wind moves a `give`.
