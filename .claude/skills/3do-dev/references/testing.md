# Testing, debugging and measuring

Sources: [N] devkit notes, [S] SDK manuals, [M] measured. See SKILL.md.

## Four levels

1. **PC tests** (`make test`). All of `src/core/`, built with gcc at `-m32` and with unsigned `char`, to match the ARM. Byte order still differs, so test file code with bytes, not structs.
2. **Scenarios in headless Opera** (`make smoke`). Each boots the real disc, presses buttons, and compares the debug output and the screen with what was approved.
3. **RetroArch with the Opera core** (`make run`, on the host). For feel and sound.
4. **A real console.** Before each release, and after any change to the toolchain, drawing or loading. An agent can't do this: give the owner the ISO and a short list of what to check, and write their answer in the pull request.

## Scenarios

Add one for each thing the player can see or do, and one for each drawing or input bug you fix. Each is a text file, `tests/scenarios/<name>.txt`, with its approved pictures beside it. The format is in README.md, under "Emulator tests", and `move-right.txt` is a good one to copy.

1. Make the game log what matters with `kprintf`, in lines that start with `game: `. The `expect` lines must be all of those lines, in order, so log events, not frames.
2. Write the scenario, and run `make smoke SCENARIO=<name>`. It fails, because no picture is approved yet, but it saves the pictures in `build/smoke/`.
3. **Open each picture and check it** against what the scenario should show.
4. Run `make approve SCENARIO=<name>`, and commit the pictures with the scenario.

When a picture stops matching, open the new one and its `.diff.png` before anything else. If you didn't mean to change the screen, it's a bug: fix the game. Approve only a change you wanted, name the scenario so that no other picture is approved with it, and say in the pull request what changed and why. **Never approve just to make the test pass.**

What a scenario needs in order to catch faults:

- **Two shots, one frame apart,** of at least one still screen. There are two screen buffers, and a fault in one shows only on every other frame.
- **A last press that the game must log.** Without it, a game that hung on the last screen passes.
- **Shots of a still screen.** If loading times change, a shot of something moving differs.

It can't see flicker or tearing from drawing on the visible screen, because each shot is taken after the frame is drawn. Check the order of `DisplayScreen` and `WaitVBL` by reading the code, and look at a real screen.

## The emulator runner

To try something without a scenario, use `build/tools/oprun`, which runs a disc with no window. Its options are at the top of `tools/emu/oprun.c`. For example, press P at frame 900 and take a picture:

```sh
make smoke   # builds the ISO and oprun
container/run.sh sh -c 'mkdir -p build/try/sys && build/tools/oprun \
  --core $OPERA_CORE --system build/try/sys --iso build/release/3do-starter.iso \
  --frames 1000 --press 900:5:p --shot 960:build/try/s.rgb555 --log build/try/log.txt &&
  python3 tools/emu/shot2png.py build/try/s.rgb555 build/try/s.png'
```

- Frames count from power-on, 60 a second, and booting takes about 600.
- Runs repeat exactly: the random seed is fixed.
- No BIOS is needed. Never commit one.
- `--until TEXT` stops when a line appears in the log, and `--wall-timeout` catches hangs.

## Where Opera and the console differ

| | Opera | Console |
| --- | --- | --- |
| CPU-bound code | within about 4% [M] | the truth |
| Blending with the screen | no extra cost | expensive [M] |
| Reloading palettes | no extra cost | measurable [M] |
| `-za0` builds | work | did not load [M] |
| Disc seeks and load times | not authoritative | slow |
| Memory | up to 16 MB if set | 2 MB + 1 MB |

So Opera can prove something is broken or too slow, but it can't prove it's fine.

## Measuring

- Time with `GetUSecTime` around the work, and report the **worst** frame of the last second as well as the average. Leave the readout in debug builds.
- Measure the worst case: most sprites, busiest level, screen edges, every overlay.
- Check movement too. Hold a direction for N frames in Opera, and compare the distance moved with the distance expected: dropped frames show up exactly.
- Change one thing at a time, and write down the numbers and where they came from. If it isn't clearly faster, take it out.
- `sysload` shows CPU and DSP use on screen (see `disc/README.md`). [N]

## When it goes wrong

| Symptom | Look for |
| --- | --- |
| Black screen, nothing in the log | A negative `Item` or `Err` that nobody checked. Add `kprintf` after each start-up step |
| Freezes for a second, then a cel error | A cel list that loops, or an uninitialised `ccb_NextPtr` |
| Colours or rows scrambled | Row not word-aligned or under 2 words, wrong bits per pixel, byte order in a converter, or left/right form |
| Black parts see-through | Value 0 without `CCB_BGND`; near-black without `CCB_NOBLK` |
| Random crashes | Stack overflow (try `DEBUG=1`), `FreeMem` with the wrong size, a CCB on the stack |
| Works in Opera, not on the console | More memory in Opera, a changed compiler flag, uninitialised memory, an unsigned disc |
| Link error for `_dadd` or `_ll_mul` | `float`, `double` or `long long` |
| Flicker or tearing | Drawing on the visible screen: no `WaitVBL` after `DisplayScreen` |
| Sound clicks | The audio thread is starved: priority, a busy loop, or disc seeks |
