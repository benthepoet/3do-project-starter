# Testing, debugging and measuring

Sources: [N] devkit notes, [S] SDK manuals, [M] measured. See SKILL.md.

## Four levels

1. **PC tests** (`make test`). All of `src/core/`, built with gcc at `-m32` and with unsigned `char`, to match the ARM. Byte order still differs, so test file code with bytes, not structs.
2. **Headless Opera** (`make smoke`). Boots the real disc, presses buttons, reads the debug output and saves pictures.
3. **RetroArch with the Opera core** (`make run`, on the host). For feel and sound.
4. **A real console.** Before each release, and after any change to the toolchain, drawing or loading. An agent can't do this: give the owner the ISO and a short list of what to check, and write their answer in the pull request.

## The emulator runner

`build/tools/oprun` runs a disc with no window. Its options are at the top of `tools/emu/oprun.c`. For example, press P at frame 900 and take a picture:

```sh
make smoke   # builds the ISO and oprun
container/run.sh sh -c 'mkdir -p build/try/sys && build/tools/oprun \
  --core $OPERA_CORE --system build/try/sys --iso build/release/3do-starter.iso \
  --frames 1000 --press 900:5:p --shot 960:build/try/s.rgb555 --log build/try/log.txt &&
  python3 tools/emu/shot2png.py build/try/s.rgb555 build/try/s.png'
```

- Frames count from power-on, and booting takes several hundred.
- Runs repeat exactly: the random seed is fixed.
- No BIOS is needed. Never commit one.
- Use `kprintf` lines with a fixed prefix as the test's results, `--until TEXT` to stop when a line appears, and `--wall-timeout` to catch hangs.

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
