# Making a Mega Drive program work on AtGames handhelds

AtGames' Genesis handhelds (and some other clones) don't time their video the way a Mega Drive
does. A program that works out "which line is the screen on" from the VDP's V counter, or that
assumes 262 lines a frame, can go wrong on them: in FamiDrive, Excitebike's scroll split jumped
about on a handheld until the fixes below. This note is what was measured, why it breaks code,
and the fixes, written so they can be reused in any Mega Drive project. FamiDrive's versions are
named where they're useful to read.

## What differs

Measured on an AtGames Genesis handheld with the hardware test ROM in `tools/hwtest/` (its
README has every value, beside a Mega Drive's):

| | Mega Drive (NTSC) | AtGames handheld |
|---|---|---|
| Lines a frame | 262 | 246 |
| Frames a second | about 59.9 | about 61.7 |
| V counter in VBlank | $E0-$EA, then back to $E5-$FF | $E0, then $F3-$FF, then **$7E or $7F for VBlank's last 9 lines** |
| VBlank flag (status bit 3) goes off | at V $FE-$FF | at V $01 or $02, a line or two into the screen |
| A read as the V counter changes | the old or the new value | sometimes a mix: 7F, 81, 80 instead of 7F, 80 |
| VBlank interrupt, VBlank flag on | V $E0 | V $E0 |

It also differs in ways that matter less for timing: its 68000 does about 20% more work a frame,
its VDP writes VRAM and runs DMA far faster, and its YM2612 never shows busy.

## Why it breaks code

- **A hard-coded 262.** Anything that counts lines around a frame, or works out how long ago
  something happened by subtracting V counter values modulo 262, is 16 lines off a frame.
- **V counter values that mean the wrong line.** Reading $7E or $7F in VBlank looks like the
  middle of the screen. A program that decides "VBlank work is done, we're at line 126 now" from
  that will do the wrong thing: in FamiDrive, scroll writes made during VBlank were taken for
  splits halfway down the screen.
- **Torn reads.** A single read can return a value that is one ahead for a moment (81 between 7F
  and 80), so a lookup or comparison on one read can be a line off, or jump backwards.
- **The VBlank flag ending late.** Code that polls the flag to find the end of VBlank starts its
  "first line" work a line or two into the screen.
- **Frame rate.** Anything paced by VBlanks (music tempo, game speed) runs about 3% faster.

## The fixes

### 1. Read the V counter until two reads agree

```asm
; d5.w = V counter, a6 = VDP data port ($C00000; the HV counter's high byte is at 8(a6))
ReadV:
		moveq	#0,d5
		move.b	8(a6),d5
.again:
		cmp.b	8(a6),d5	; the same twice in a row?
		beq.s	.stable
		move.b	8(a6),d5	; no: it was changing, read again
		bra.s	.again
.stable:
		rts
```

On a Mega Drive this costs one extra read. FamiDrive: `ppuClock` in `emu/ppu.asm`.

### 2. Measure the frame at startup, don't assume it

At startup, with VBlank interrupts off, line interrupts on and the display on, run a loop whose
every turn takes the same time from one VBlank start to the next. On each turn, note the V counter
value read and whether the VBlank flag was on. From that you get:

- **Lines a frame.** Turns a frame, divided by turns a line. Time a line with line interrupts
  every 100 lines (register $8A = 99): two of them in the frame are 100 lines apart. Don't use
  the gap across VBlank, as emulators reload the line counter there differently.
- **The line each V value means.** For each value, the turn it was last read on (the end of its
  line), turned into lines since VBlank began. Count from a change of the V counter (the end of
  VBlank's second line), not from the VBlank flag, because the flag needn't change where the
  counter does in a line.
- **Values read in VBlank that belong to the screen** ($10-$CF read with the VBlank flag on: the
  handheld's $7E/$7F). Keep these apart and give them one line of their own, halfway between
  the last real VBlank value read before them and the last of them.
- Values never read get the line after the one before.

Keep the result as a 256-entry table, V value to line. FamiDrive: `vlMeasure` in `emu/vlines.asm`
(the loop and the table), called by `ppuMeasureLines` in `emu/ppu.asm`.

### 3. Fall back to the Mega Drive's numbers when it is one

If the measurement found 262 lines give or take 2 and no screen values in VBlank, it's a Mega
Drive (or an accurate emulator): use 262 and the usual table. That way the program behaves
exactly as before on the console it was written for, and only clones take the measured values.
Use the same fallback if the measurement fails, or finds less than 200 or more than 320 lines.

```asm
; Mega Drive table: V $E0-$FF are VBlank's lines 0-31, $00-$DF the screen, after VBlank's 38
		lea	VLineTable,a0
		moveq	#0,d1
.line:		move.w	d1,d0
		subi.w	#$E0,d0
		bcc.s	.vblank
		addi.w	#262,d0
.vblank:	move.w	d0,(a0)+
		addq.w	#1,d1
		cmpi.w	#256,d1
		bne.s	.line
```

### 4. Look lines up, and use the measured frame everywhere

- Turn a V counter read into a line with the table, never by arithmetic on the value.
- When a value of the screen is read with the VBlank flag on, take the measured "odd value" line
  instead of the table's.
- Do every "how many lines since" sum modulo the measured lines a frame, never 262.

```asm
; d5.w = lines since VBlank began
LineNow:
		bsr.w	ReadV
		tst.w	OddLine			; (-1: no odd values on this console)
		bmi.s	.table
		cmpi.b	#$10,d5			; a value of the screen ($10-$CF)...
		bcs.s	.table
		cmpi.b	#$D0,d5
		bcc.s	.table
		btst	#3,5(a6)		; ...read with the VBlank flag on
		beq.s	.table
		move.w	OddLine,d5
		rts
.table:
		add.w	d5,d5
		lea	VLineTable,a5
		move.w	(a5,d5.w),d5
		rts
```

FamiDrive: `ppuClock` and `ppuLine` (`emu/ppu.asm`), and `mdLines` in `MD_Vint` (`md.asm`),
`rdPPU_Status` and the recompiled code's timing (`emu/recomp.asm`).

### 5. Don't time things by the VBlank flag's end, the CPU, DMA or the YM2612

- To find where the screen starts, use the V counter and the table, not the flag's falling edge.
- Delay loops and "this DMA takes N lines" budgets run faster on the handheld. Wait on the V
  counter or an interrupt instead.
- Don't count on the YM2612's busy flag for timing. It never shows busy on the handheld; write
  with the usual short waits anyway.
- If exact music tempo or game speed matters, pace by time rather than by frames. Otherwise
  accept that it runs about 3% faster.

## Testing without the handheld

- `tools/hwtest/` builds a small ROM (`tools/hwtest/build.sh`, `out/hwtest.bin`) that shows all of
  the above beside a Mega Drive's values. Run it on any console you want to support.
- `tools/test/gpgx_atgames.py` changes Genesis Plus GX (libretro) to act like the handheld in
  what matters here:
  - a 246-line frame;
  - $E0, $F4-$FF, then $7E/$7F through VBlank;
  - the VBlank flag held until the screen's second line.

  It doesn't imitate torn reads or the speed differences.
- `tools/test/run.sh` builds that core and runs FamiDrive on it and on the plain core, failing if
  any of the fixes above is undone. A project that copies the fixes can copy the check the same
  way: run the program on both cores and compare what it measured (lines a frame, the odd line)
  and what it does (where its splits land).
