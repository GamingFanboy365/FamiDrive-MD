; ====================================================================
; ----------------------------------------------------------------
; PPU
;
; PPU register writes, nametable/palette drawing and CHR
; conversion to MD tiles. Register reads are in memory.asm.
; ----------------------------------------------------------------

; ----------------------------------------------------------------
; PPU register writes ($2000-$2007)
; ----------------------------------------------------------------

wrTo_PPU:
		andi.w	#7,d4
		add.w	d4,d4
		move.w	wrPPU_Table(pc,d4.w),d4
		jmp	wrPPU_Table(pc,d4.w)

; ----------------------------------------------------------------
wrPPU_Table:	dc.w wrPPU_Ctrl-wrPPU_Table ; $2000
		dc.w wrPPU_Mask-wrPPU_Table ; $2001
		dc.w wrPPU_Status-wrPPU_Table ; $2002
		dc.w wrPPU_OamAddr-wrPPU_Table ; $2003
		dc.w wrPPU_OamData-wrPPU_Table ; $2004
		dc.w wrPPU_Scroll-wrPPU_Table ; $2005
		dc.w wrPPU_Addr-wrPPU_Table ; $2006
		dc.w wrPPU_Data-wrPPU_Table ; $2007

; ----------------------------------------------------------------
; $2000 - PPU CTRL
; ----------------------------------------------------------------

wrPPU_Ctrl:
		if MMC5
		tst.w	mmc5Split(a4)
		beq.s	.no_mmc5
		bsr.w	mmc5SplitLine
		move.w	#1,mmc5Split(a4)	; (and its $2005 X too)
.no_mmc5:
		endif
		if CODE_6000
		tst.w	m40Split(a4)
		beq.s	.no_m40
		bsr.w	m40SplitLine
		move.w	#1,m40Split(a4)		; (and its $2005 X too)
.no_m40:
		endif
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in the IRQ handler: the VRAM
		beq.s	.main			; increment (Code Name: Viper writes a
		moveq	#1,d6			; column there), and for the rows below
		btst	#2,d7			; its line (splitDone) the nametable X
		beq.s	.irq_incr		; bit and the BG table
		moveq	#$20,d6
.irq_incr:
		move.w	d6,ppuAddrIncr(a4)
		move.w	d7,d6
		lsl.b	#3,d6			; (bit 4 -> bit 7)
		andi.w	#$80,d6
		move.w	d6,splitChrBank(a4)
		andi.w	#1,d7
		move.w	d7,splitCtrlX(a4)
		moveq	#0,d7
		emuNext
.main:
		endif

	; The value written last time (most games write it often): only bit
	; 0, bit 8 of the X scroll, which a $2006 write may have changed
		moveq	#0,d6
		move.b	d7,d6
		cmp.w	ppuCtrlLast(a4),d6
		beq.w	.nt_x
		move.w	d6,ppuCtrlLast(a4)

	; NMI on/off
		clr.w	d6
		lsl.b	#1,d7			; $80
		bcc.s	.noVintFlag
		move.b	#$80,d6			; NMI ON
.noVintFlag:
		move.w	d6,ppuNmiFlag(a4)
		
	; 8x8 or 8x16 sprites
		clr.w	d6
		lsl.b	#2,d7
		bcc.s	.spr_size
		move.w	#$100,d6
.spr_size:
		move.w	d6,ppuSprWide(a4)
		
	; Pattern tables: BG (bit 7 here), 8x8 sprites (bit 6). The sprite
	; tile sets hold both tables (Nemul_LoadChr), so only a new BG
	; table is converted again
		move.b	d7,d6
		andi.w	#$C0,d6
		move.w	ppuChrBank(a4),d5
		if MMC3_IRQ
		move.w	d5,d4			; a new BG table after sprite 0's hit:
		eor.b	d6,d4			; for the rows below its line (sp0Split),
		bpl.s	.bg_screen		; the screen keeps its own
		cmpi.w	#2,ppuSp0State(a4)
		bne.s	.bg_screen
		move.w	d6,d4			; (the new sprite table)
		andi.w	#$40,d4
		andi.w	#$80,d5
		or.w	d5,d4
		move.b	d4,ppuChrBank+1(a4)
		move.b	d5,ppuChrBank(a4)	; (and the screen's wants its own)
		move.w	d6,splitChrBank(a4)
		st	sp0Due(a4)		; (sp0Split: once this write's nametable is set)
		bra.s	.no_reload
.bg_screen:
		endif
		move.b	d6,ppuChrBank(a4)	; the BG table the game wants (bit 15)
		move.b	d6,d4			; and the sprites' (bit 6) now; the
		andi.b	#$40,d4			; BG's (bit 7, the BG set's) now, but
		andi.b	#$80,d5			; in the NMI handler at its RTI, or
		or.b	d5,d4			; with the background off once it's on
		move.b	d4,ppuChrBank+1(a4)	; (chrBgDue): as the NES draws with it.
		tst.w	cpuFamiVint(a4)		; Contra and Castlevania pick table 0
		bne.s	.no_reload		; in their VBlank work and 1 again, each
		btst	#3,ppuMaskOn+1(a4)	; time 256 tiles converted (chrLoadBg),
		beq.s	.no_reload		; and the screen showed either
		bsr.w	chrBgSet
.no_reload:

	; The sprite size and 8x8 table: this game frame's sprite list goes
	; by the ones set after its OAM DMA too (sprRemode)
		move.w	ppuSprWide(a4),d4
		bne.s	.spr_mode
		moveq	#$40,d4
		and.b	ppuChrBank+1(a4),d4
.spr_mode:
		cmp.w	sprMode(a4),d4
		beq.s	.spr_same
		jsr	(sprRemode).l
.spr_same:

	; PPU VRAM increment
		moveq	#1,d6
		lsl.b	#3,d7
		bcc.s	.nrml_incr
		moveq	#$20,d6
.nrml_incr:
		move.w	d6,ppuAddrIncr(a4)

	; PPU Name table base
		andi.w	#$C0,d7
		move.w	d7,ppuNTblBase(a4)

	; Bit 7 is the nametable Y. A NES's next frame takes the last one
	; written with the last $2005 Y, whichever came first; the planes'
	; vertical scroll is set at the $2005 write (wrPPU_Scroll: plane A's
	; the higher with nametable Y 1), so a new one after it reorders
	; them. Mega Man 5 writes $2005, then $2000 with nametable 2, and
	; its logo and stages showed nametable 0's rows.
		if MMC5
		tst.w	mmc5InIrq(a4)		; (MMC5's IRQ handler: not this frame's,
		bne.s	.nt_y_same		; mmc5Addr)
		endif
		move.l	vdpScrlY(a4),d4
		move.w	d4,d6			; plane B's
		swap	d4			; plane A's
		cmp.w	d6,d4
		shi	d6			; (A's the higher: nametable Y 1)
		eor.b	d7,d6
		bpl.s	.nt_y_same
		move.l	vdpScrlY(a4),d4
		swap	d4
		move.l	d4,vdpScrlY(a4)
.nt_y_same:
		if MMC3_IRQ
		tst.b	sp0Due(a4)
		beq.s	.nt_x
		sf	sp0Due(a4)
		bsr.w	sp0Split
		endif

	; Bit 0 is bit 8 of the X scroll (ppuXChanged)
.nt_x:
		move.w	#$2700,sr
		move.w	ppuTX(a4),d4
		andi.w	#$FF,d4
		btst	#6,ppuNTblBase+1(a4)
		beq.s	.nt_x0
		ori.w	#$100,d4
.nt_x0:
		move.w	d4,ppuTX(a4)
		moveq	#1,d6
		bsr.w	ppuXChanged
		move.w	#$2000,sr
		emuNext

; ----------------------------------------------------------------
; $2001 - PPU MASK
; ----------------------------------------------------------------

wrPPU_Mask:
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in the IRQ handler: below its line,
		beq.s	.main			; not the frame's: the background off
		btst	#3,d7			; from its line on (splitBlank: Code
		bne.s	.irq_on			; Name: Viper turns it off under its
		tst.w	splitBlank(a4)		; status bar, to write to VRAM), and
		bpl.s	.irq_done		; the split's rows, nametable X and BG
		move.w	irqLine(a4),splitBlank(a4)	; table as they are now, for if it's
		move.w	splitV(a4),splitOffV(a4)	; still off when the handler returns
		move.w	splitCtrlX(a4),splitOffCtrlX(a4)	; (splitNext); or on again, as
		move.w	splitChrBank(a4),splitOffChr(a4)	; it was
		emuNext
.irq_on:
		move.w	#$FFFF,splitBlank(a4)
.irq_done:
		emuNext
.main:
		endif
		move.w	d7,d6
		andi.w	#$18,d6			; background or sprites shown
		move.w	d6,ppuMaskOn(a4)
		btst	#3,d6			; the background on: the BG table the
		beq.s	.bg_off			; game picked meanwhile (wrPPU_Ctrl)
		bsr.w	chrBgSet
.bg_off:
	; The VDP side waits for VBlank: a game running slower than the NES
	; can write $2001 (rendering off for its VRAM updates) mid-screen,
	; which on the MD would blank the lines being drawn.
	; A write in the NMI handler once the game saw sprite 0's hit is for
	; the lines below it, not the screen: Life Force, which runs in its
	; handler, turns the sprites off there for its status bar, and on
	; again at its next NMI. Taken for the screen's at a VBlank that
	; came before that, its sprites were gone, for as long as VBlanks
	; came there. The screen keeps the one before the hit.
		tst.w	cpuFamiVint(a4)
		beq.s	.screen
		cmpi.w	#2,ppuSp0State(a4)
		beq.s	.below
.screen:
		move.b	d7,d6
		ori.w	#$8000,d6
		move.w	d6,ppuMaskNew(a4)
.below:
		emuNext

; ----------------------------------------------------------------
; ppuMaskApply: set the VDP for the last $2001 write (from VBlank)
; ----------------------------------------------------------------

ppuMaskApply:
		move.w	ppuMaskNew(a4),d7
		bpl.s	.none
		clr.w	ppuMaskNew(a4)

	; Hide sprites and BG
		move.w	#$8500+(($A000)>>9),d6
		swap	d6
		move.w	vdpReg01(a4),d6		; REGISTER 81
		and.b	#$BF,d6
		btst	#3,d7
		beq.s	.hidebg
		ori.b	#$40,d6
.hidebg:
		swap	d6
		btst	#4,d7
		beq.s	.hidesp
		move.w	#$8500+(($BC00)>>9),d6
.hidesp:
		move.l	d6,4(a6)
		swap	d6
		move.w	d6,vdpReg01(a4)

		move.w	vdpReg00(a4),d6
		bset	#5,d6
		btst	#1,d7
		beq.s	.hide_bg
		bclr	#5,d6
.hide_bg:
		move.w	d6,4(a6)
		move.w	d6,vdpReg00(a4)
.none:
		rts

; ----------------------------------------------------------------
; $2005 - PPU SCROLL
; -----------------------------------------------------------------

wrPPU_Scroll:
		if MMC5
		tst.w	mmc5Split(a4)
		beq.s	.no_mmc5
		bsr.w	mmc5SplitLine
.no_mmc5:
		tst.w	mmc5InIrq(a4)		; MMC5's IRQ handler: its Y (the second
		beq.s	.not_irq		; byte) is for the next frame on a NES
		tst.w	ppuAddrLatch(a4)	; (the frame's comes from its $2006,
		beq.s	.not_irq		; mmc5Addr)
		clr.w	ppuAddrLatch(a4)
		emuNext
.not_irq:
		endif
		if CODE_6000
		tst.w	m40Split(a4)
		beq.s	.no_m40
		bsr.w	m40SplitLine
.no_m40:
		endif
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in the IRQ handler: below its line,
		beq.s	.main			; where the window doesn't scroll (its
		eori.w	#1,ppuAddrLatch(a4)	; X is kept: if another IRQ follows,
		beq.s	.irq_y			; the lines between scroll, splitNext)
		move.w	d7,d4
		andi.w	#$FF,d4
		move.w	d4,splitScrX(a4)
.irq_y:
		emuNext
.main:
		endif
		move.w	d7,d4
		andi.w	#$FF,d4
		move.w	ppuNTblBase(a4),d6
		eori.w	#1,ppuAddrLatch(a4)
		beq.s	.vertical
		move.w	#$2700,sr
		andi.w	#$100,ppuTX(a4)		; keep the nametable bit
		or.w	d4,ppuTX(a4)
		moveq	#1,d6
		bsr	ppuXChanged
		move.w	#$2000,sr
		emuNext

.vertical:
		tst.w	ppuScrollSet(a4)	; the frame's first whole scroll,
		bne.s	.not_first		; before a sprite 0 poll: the top's,
		tst.w	ppuSp0State(a4)		; and when (a change just after it
		bne.s	.not_first		; is the top's too: ppuXChanged)
		bsr.w	ppuLine
		move.w	d5,(RAM_HsTopLine).w
.not_first:
		move.w	#1,ppuScrollSet(a4)
		addq.w	#8,d4
		lsl.b	#1,d6
		bcs.s	.vert_swap
		move.w	d4,vdpScrlY(a4)
		add.w	#$110,d4
		move.w	d4,vdpScrlY+2(a4)
		emuNext
.vert_swap:
		move.w	d4,vdpScrlY+2(a4)
		add.w	#$110,d4
		move.w	d4,vdpScrlY(a4)
		emuNext

		if MMC5
; ----------------------------------------------------------------
; MMC5's IRQ handler (mmc5IrqCheck set mmc5Split): its $2000 write and
; its first $2005 (the X) are on its line ($5203), however long the
; code before them takes here: the frame's line count (ppuLine, from
; vNmi) goes from there, as from sprite 0's hit (rdPPU_Status)
; ----------------------------------------------------------------

mmc5SplitLine:
		move.l	d5,-(sp)
		clr.w	mmc5Split(a4)
		bsr.w	ppuLine
		sub.w	mmc5IrqLine(a4),d5	; lines past its line
		add.w	vNmi(a4),d5
		bpl.s	.not_before
		add.w	mdLines(a4),d5
.not_before:
		cmp.w	mdLines(a4),d5
		bcs.s	.in_frame
		sub.w	mdLines(a4),d5
.in_frame:
		move.w	d5,vNmi(a4)
		move.l	(sp)+,d5
		rts
		endif

		if CODE_6000
; ----------------------------------------------------------------
; Mapper 40's IRQ handler (m40IrqCheck set m40Split): its $2000 write
; and its first $2005 (the X) are on NES line 32, where Super Mario
; Bros. 2's status bar ends on a NES (measured with Nestopia), one
; split however long the code between takes: the frame's line count
; (ppuLine, from vNmi) goes from here, as from sprite 0's hit
; (rdPPU_Status). The IRQ comes 4096 cycles after the NMI handler
; turns it on, and the handler waits some more, which take other times
; here, interpreted or not.
; ----------------------------------------------------------------

m40SplitLine:
		move.l	d5,-(sp)
		clr.w	m40Split(a4)
		bsr.w	ppuLine
		subi.w	#31,d5			; lines past line 31 (the split shows from
						; the next: 32)
		add.w	vNmi(a4),d5
		bpl.s	.not_before
		add.w	mdLines(a4),d5
.not_before:
		cmp.w	mdLines(a4),d5
		bcs.s	.in_frame
		sub.w	mdLines(a4),d5
.in_frame:
		move.w	d5,vNmi(a4)
		move.l	(sp)+,d5
		rts
		endif

; ----------------------------------------------------------------
; The horizontal scroll (ppuTX) changed
;
; Games keep a status bar still by changing the scroll partway down
; the screen, after waiting for sprite 0 hit, or after a delay loop
; once their VBlank work and its scroll are done (Balloon Fight's
; Balloon Trip). Until the game has polled $2002 (ppuSp0State) or set
; both bytes of $2005 this frame, a change sets the scroll from the
; top: whatever runs before is the NES's VBlank work, however long it
; takes here (VRAM addresses written to $2006 pass through the scroll
; on the NES too, and games set it again after). After that, a
; change starts a split at the line the NES would be on (ppuLine),
; unless it comes from $2006. Changes within 4 lines (the X, then
; $2000's nametable bit) make one split, and one within 4 lines of the
; top's, before any split or sprite 0 poll, is the top's too:
; Castlevania II sets $2005, then $2000's nametable bit, at the end of
; its VBlank work, which here takes until a few lines into the screen,
; and its top 7 lines showed the other nametable. hsBuild turns them
; into the MD's line scroll table.
;
; d6.w - 0: don't start a split
; Uses d4-d6, a5. Call with interrupts off.
; ----------------------------------------------------------------

ppuXChanged:
		move.w	ppuTX(a4),d4
		neg.w	d4
		cmp.w	vdpScrlX(a4),d4
		bne.s	.changed
.same:
		rts
.changed:
		tst.w	ppuSp0State(a4)		; the game polled $2002 this frame,
		bne.s	.split_ok
		tst.w	ppuScrollSet(a4)	; or set the whole scroll already
		beq.w	.top			; (both $2005 bytes): else from the top
.split_ok:
		tst.w	ppuMaskOn(a4)
		beq.w	.top
		tst.w	d6			; $2006 mid-screen: leave the scroll
		beq.s	.same			; (games set it right after)
		movem.l	d0/d5,-(sp)
		bsr.w	ppuLine
		tst.w	hsCurN(a4)		; no split yet, and the top's set
		bne.s	.not_top		; within 4 lines of now: the top's
		tst.w	ppuSp0State(a4)		; (no sprite 0 poll either: a change
		bne.s	.not_top		; after one is a split)
		move.w	d5,d0
		sub.w	(RAM_HsTopLine).w,d0
		cmpi.w	#4,d0
		bhi.s	.not_top
		movem.l	(sp)+,d0/d5
		bra.s	.top
.not_top:
		tst.w	d5			; past the bottom (a very slow frame)
		bmi.s	.set
		move.w	d4,vdpScrlX(a4)
		move.w	d4,vdpScrlX+2(a4)
		subq.w	#8,d5			; NES line L is MD line L-8
		bpl.s	.line_ok
		moveq	#0,d5
.line_ok:
		lea	hsCur(a4),a5
		move.w	hsCurN(a4),d0
		beq.s	.append
		lsl.w	#2,d0
		move.w	-4(a5,d0.w),d6		; the last split's line
		addq.w	#4,d6
		cmp.w	d6,d5
		bhi.s	.after
		move.w	d4,-2(a5,d0.w)		; same moment: same split
		move.w	hsTopCur(a4),d6		; back to the scroll before it: no split
		cmpi.w	#4,d0
		beq.s	.before
		move.w	-6(a5,d0.w),d6
.before:
		cmp.w	d4,d6
		bne.s	.done
		subq.w	#1,hsCurN(a4)
		bra.s	.done
.after:
		lsr.w	#2,d0
.append:
		cmpi.w	#8,d0
		bcc.s	.done
		lsl.w	#2,d0
		move.w	d5,(a5,d0.w)
		move.w	d4,2(a5,d0.w)
		addq.w	#1,hsCurN(a4)
		bra.s	.done
.set:
		move.w	d4,vdpScrlX(a4)
		move.w	d4,vdpScrlX+2(a4)
.done:
		movem.l	(sp)+,d0/d5
		rts
.top:
		move.w	d4,hsTopCur(a4)
		move.w	d4,hsTopCur+2(a4)
		move.w	d4,vdpScrlX(a4)
		move.w	d4,vdpScrlX+2(a4)
		bsr.w	ppuLine			; (when: for a change just after it)
		move.w	d5,(RAM_HsTopLine).w
		rts

; ----------------------------------------------------------------
; Time within the game's frame
;
; FamiDrive runs some games slower than the NES, so a game frame can
; outlast an MD frame. Raster effects (sprite 0 hit, scroll splits)
; are timed from when the game's frame began, at its NMI: the NES
; line the game would be on, if each MD line is one NES line.
;
; ppuClock: d5.w = MD line, counted from the start of VBlank (0 to
; mdLines-1; on a Mega Drive the V counter repeats a few values in
; VBlank, which count from their first time)
; ppuLine: d5.w = NES line now (negative: still in VBlank), from
; the lines since ppuFrameStart; 20 VBlank lines follow the NMI, and
; a frame that outlasts the MD's goes round again
; Call with interrupts off.
; ----------------------------------------------------------------

ppuClock:
		moveq	#0,d5
		move.b	8(a6),d5		; V counter
.read:
		cmp.b	8(a6),d5		; the same again? AtGames' VDP can return a
		beq.s	.stable			; mix of the old and new count when it reads
		move.b	8(a6),d5		; it as it changes (7F, 81, 80)
		bra.s	.read
.stable:
		tst.w	vOddLine(a4)		; a console whose V counter reads odd
		bpl.s	.odd			; values in VBlank (ppuMeasureLines)?
.table:
		add.w	d5,d5			; lines since the MD's VBlank began
		addi.w	#vLineTbl,d5		; (ppuMeasureLines)
		move.w	(a4,d5.w),d5
		rts
.odd:
		cmpi.b	#$10,d5			; a line of the screen with the VBlank
		bcs.s	.table			; flag on: one of VBlank's last lines
		cmpi.b	#$D0,d5			; (AtGames: $7E, $7F)
		bcc.s	.table
		btst	#3,5(a6)
		beq.s	.table
		move.w	vOddLine(a4),d5
		rts

ppuLine:
		bsr.w	ppuClock
		sub.w	vNmi(a4),d5		; lines since, less whole frames: the
		bpl.s	.ahead			; NES keeps drawing frames meanwhile
		add.w	mdLines(a4),d5
.ahead:
		subi.w	#21,d5			; pre-render line: NES line 0 starts after it
		rts

; ----------------------------------------------------------------
; At startup: the lines the console draws a frame (mdLines) and the
; line each V counter value means (vLineTbl), for ppuClock. A Mega
; Drive's are known; a clone's are measured (vlMeasure): an AtGames
; handheld draws 246.
;
; a6 - VDP ports. Leaves the display off with VBlank interrupts on,
; as Fami_InitVideo did.
; ----------------------------------------------------------------

ppuMeasureLines:
		movem.l	d0-d7/a0-a5,-(sp)
		lea	(RAM_Fami_Emu).l,a4
		if MMC3_IRQ
		clr.w	partOn(a4)		; (MD_Hint: only counts here)
		endif
		move.w	#$8144,4(a6)		; display on (all black), no VBlank interrupts
		move.w	#$8A63,4(a6)		; line interrupts every 100 lines
		move.w	#$8014,4(a6)		; on
		move.w	#$2300,sr
		lea	vLineTbl(a4),a0
		lea	(RAM_HintCount).w,a1
		jsr	vlMeasure
		move.w	d2,vOddLine(a4)		; odd V values in VBlank: their line
		move.w	#$2700,sr
		move.w	#$8004,4(a6)		; line interrupts off
		move.w	#$8ADF,4(a6)
		move.w	#$8124,4(a6)
		cmpi.w	#200,d0			; none came, or nothing like a frame:
		bcs.s	.mega_drive		; as on a Mega Drive
		cmpi.w	#320,d0
		bhi.s	.mega_drive
		tst.w	d2			; odd V values in VBlank: a clone
		bpl.s	.clone
		move.w	d0,d1
		subi.w	#262-2,d1
		cmpi.w	#4,d1			; 262 give or take 2: a Mega Drive
		bls.s	.mega_drive
.clone:
		move.w	d0,mdLines(a4)		; a clone: as measured
		bra.s	.done
.mega_drive:
		move.w	#262,mdLines(a4)
		move.w	#-1,vOddLine(a4)
		lea	vLineTbl(a4),a0		; $E0 on: lines since VBlank began,
		moveq	#0,d1			; the rest after the 38 lines of VBlank
.line:
		move.w	d1,d0
		subi.w	#$E0,d0
		bcc.s	.vblank
		addi.w	#262,d0
.vblank:
		move.w	d0,(a0)+
		addq.w	#1,d1
		cmpi.w	#256,d1
		bne.s	.line
.done:
		movem.l	(sp)+,d0-d7/a0-a5
		rts

; ----------------------------------------------------------------
; The game's frame begins (NMI taken, or MD VBlank with NMIs off)
;
; The splits of the frame that just ended become hsDone; the new one
; starts from the scroll in effect now.
; ----------------------------------------------------------------

ppuFrameStart:
		movem.l	d0/d5/a0-a1,-(sp)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		bsr.w	ppuClock
		move.w	d5,vNmi(a4)
		addq.w	#1,hsFrame(a4)
		move.w	sprLatest(a4),d0	; the frame before is done: its sprites
		move.w	d0,sprDone(a4)		; and vertical scroll (MD_Vint), and
		eori.w	#sprTable2,d0		; this frame's sprites go in the other
		move.w	d0,sprWrite(a4)		; table
		move.l	vdpScrlY(a4),vsDone(a4)
		lea	hsTopCur(a4),a0
		lea	hsTopDone(a4),a1
		move.l	(a0)+,(a1)+		; top
		move.w	(a0)+,d0		; splits
		move.w	d0,(a1)+
		moveq	#8-1,d0
.copy:
		move.l	(a0)+,(a1)+
		dbf	d0,.copy
		move.l	vdpScrlX(a4),hsTopCur(a4)
		if MMC3_IRQ
		tst.w	splitSeen(a4)		; the last game frame took no IRQ, and
		bne.s	.split_seen		; none waits (one may come late, see
		tst.w	irqOn(a4)		; irqDue: after a CLI, or the next
		beq.s	.no_split		; frame's if a late VBlank was taken
		tst.w	irqHeld(a4)		; first), or the I flag held it off as
		beq.s	.split_seen		; the NMI handler returned in this frame
		tst.w	splitMiss(a4)		; and the one before (Code Name: Viper
		bne.s	.no_split		; turns it on each frame, but keeps the
		move.w	#1,splitMiss(a4)	; I flag set off its stages): no split
		bra.s	.split
.no_split:
		clr.w	splitShow(a4)
		clr.w	splitWinNt(a4)
		move.w	#$E7,sprHideY(a4)
		clr.w	splitKeyOk(a4)		; (splitDone: it sets them again)
		bra.s	.split
.split_seen:
		clr.w	splitMiss(a4)
.split:
		clr.w	splitSeen(a4)
		clr.w	irqHeld(a4)
		endif
		clr.w	hsCurN(a4)
		move.w	#$7FFF,(RAM_HsTopLine).w	; (none yet: ppuXChanged)
		clr.w	ppuSp0State(a4)
		clr.l	ppuRdSite(a4)
		clr.l	ppuRdSite2(a4)
		clr.w	ppuSp0Wait(a4)
		clr.w	ppuScrollSet(a4)
		if MMC3_IRQ
		move.w	partLine(a4),partLinePrev(a4)	; (a strip above the split: until this
		clr.w	partLine(a4)			; frame's IRQs set it again, MD_Vint)
		clr.w	partLineNew(a4)
		endif
		move.w	(sp)+,sr
		movem.l	(sp)+,d0/d5/a0-a1
		rts

; ----------------------------------------------------------------
; Which game frame MD_Vint shows: the current one once its scroll from
; the top is set (its NMI handler returned, or the game saw sprite 0
; hit: the screen is being drawn, wrote the split that follows the hit,
; and is well past its last split) and it has as many splits as the
; previous frame; else the previous frame (a slow game frame spans MD
; frames). Frames shown go up one at a time when they can: if the game
; has begun two or more since the one shown last, the previous one
; rather than a skip (which a repeat would follow when the game's
; frames end around VBlank: judder). Its sprites and vertical scroll go
; with it: a game uploads its sprites before it sets the scroll, so
; showing them with the previous frame's would put them a frame ahead.
;
; hsShowDone: 0 - the current frame, 1 - the previous one
; ----------------------------------------------------------------

hsChoose:
		move.w	hsFrame(a4),d0		; frames since the one shown last:
		sub.w	hsShownF(a4),d0		; none, show it again; two or more,
		beq.s	.this_frame		; the one before this (a step of
		subq.w	#1,d0			; one, not a skip and a repeat)
		bne.s	.done_frame
		tst.w	cpuFamiVint(a4)		; NMI handler returned
		beq.s	.top_set
		cmpi.w	#2,ppuSp0State(a4)	; or past sprite 0 hit, with the
		bne.s	.done_frame		; split that follows it, and well
		move.w	hsCurN(a4),d0		; past its last split: one split
		cmp.w	hsHitN(a4),d0		; can take writes a few lines
		beq.s	.done_frame		; apart (Excitebike: $2000, then
		tst.w	d0			; $2005)
		beq.s	.top_set
		lsl.w	#2,d0
		lea	hsCur(a4),a0
		move.w	-4(a0,d0.w),d1		; (an MD line: NES line - 8)
		addi.w	#8+8,d1
		bsr.w	ppuLine
		cmp.w	d1,d5
		blt.s	.done_frame
.top_set:
		move.w	hsCurN(a4),d0
		cmp.w	hsDoneN(a4),d0
		bcc.s	.this_frame
.done_frame:
		move.w	#1,hsShowDone(a4)
		move.w	hsFrame(a4),d0
		subq.w	#1,d0
		move.w	d0,hsShownF(a4)
		rts
.this_frame:
		clr.w	hsShowDone(a4)
		move.w	hsFrame(a4),hsShownF(a4)
		rts

; ----------------------------------------------------------------
; Set the MD's horizontal scroll, once per frame from MD_Vint (in
; VBlank), for the game frame hsChoose picked.
; Without splits it is one scroll for the screen, else the line scroll
; table at $B800 is written line by line. Nothing is written while the
; scroll stays the same (hsShown).
;
; a6 - VDP ports, auto-increment 2
; ----------------------------------------------------------------

hsApply:
		lea	hsTopCur(a4),a1
		tst.w	hsShowDone(a4)
		beq.s	.use
		lea	hsTopDone(a4),a1
.use:
	; the same as last time?
		lea	hsShown(a4),a0
		move.l	(a1)+,d1		; scroll from the top
		move.w	(a1)+,d0		; splits
		cmp.l	(a0)+,d1
		bne.s	.changed
		cmp.w	(a0)+,d0
		bne.s	.changed
		move.w	d0,d2
		beq.s	.same
		subq.w	#1,d2
		movea.l	a1,a2
.compare:
		cmpm.l	(a2)+,(a0)+
		bne.s	.changed
		dbf	d2,.compare
.same:
		tst.w	hsShownOk(a4)
		bne.s	.done
.changed:
		lea	hsShown(a4),a0		; keep it for next time
		move.l	d1,(a0)+
		move.w	d0,(a0)+
		move.w	d0,d2
		beq.s	.copied
		subq.w	#1,d2
		movea.l	a1,a2
.copy:
		move.l	(a2)+,(a0)+
		dbf	d2,.copy
.copied:
		move.w	#1,hsShownOk(a4)
		tst.w	d0
		bne.s	.lines
		move.w	#$8B00,4(a6)		; one scroll for the screen
		move.l	#$78000002,4(a6)	; HScroll table at $B800
		move.l	d1,(a6)
.done:
		rts
.lines:
		move.w	#$8B03,4(a6)		; per line
		move.l	#$78000002,4(a6)
		moveq	#0,d2			; line
		bra.s	.next
.split:
		move.w	(a1)+,d3		; split line
		move.w	(a1)+,d4		; and its scroll
		bsr.w	.fill_to
		move.w	d4,d1
		swap	d1
		move.w	d4,d1
.next:
		dbf	d0,.split
		move.w	#224,d3
		bsr.w	.fill_to
		rts

.fill_to:				; lines d2 to d3 (to 224 at most)
		cmpi.w	#224,d3
		bls.s	.to_ok
		move.w	#224,d3
.to_ok:
		move.w	d3,d5
		sub.w	d2,d5
		bgt.s	.fill_go
		rts
.fill_go:
		move.w	d3,d2
		add.w	d5,d5			; 2 bytes per move
		neg.w	d5
		lea	.fill_end(pc),a2
		jmp	(a2,d5.w)
		rept 224
		move.l	d1,(a6)
		endm
.fill_end:
		rts

; ----------------------------------------------------------------

wrPPU_Status:
		emuNext
; ----------------------------------------------------------------

wrPPU_OamAddr:
		move.w	ppuOamUnk(a4),d4
		move.b	d7,ppuOamAddr(a4,d4.w)
		eori.w	#1,ppuOamUnk(a4)
		emuNext
; ----------------------------------------------------------------

wrPPU_OamData:
		emuNext
; ----------------------------------------------------------------

wrPPU_Addr:
		move.w	ppuAddrLatch(a4),d4
		move.b	d7,ppuAddrBase(a4,d4.w)
		eori.w	#1,ppuAddrLatch(a4)
		if MMC5
		tst.w	d4			; MMC5's IRQ handler's second byte: the
		beq.s	.no_mmc5		; rows from its line (mmc5Addr)
		tst.w	mmc5InIrq(a4)
		beq.s	.no_mmc5
		bsr.w	mmc5Addr
.no_mmc5:
		endif
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in the IRQ handler: where the rows
		beq.s	.main			; below its line begin (splitDone)
		tst.w	d4
		bne.s	.irq_low
		move.w	#$FFFF,splitCtrlX(a4)	; (its nametable X, not $2000's)
		emuNext
.irq_low:
		move.w	ppuAddrBase(a4),splitV(a4)
		emuNext
.main:
		endif

	; It shares the PPU's t register with the scroll: the high byte
	; sets the nametable bits, the low byte coarse X (ppuXChanged)
		move.w	#$2700,sr
		move.w	ppuTX(a4),d6
		tst.w	d4
		bne.s	.low
		andi.w	#$FF,d6
		btst	#2,d7
		beq.s	.set
		ori.w	#$100,d6
		bra.s	.set
.low:
		andi.w	#$107,d6		; nametable, fine X
		move.w	d7,d4
		andi.w	#$1F,d4
		lsl.w	#3,d4
		or.w	d4,d6
.set:
		move.w	d6,ppuTX(a4)
		moveq	#0,d6			; never a split by itself
		bsr	ppuXChanged
		clr.l	ppuRdSite(a4)		; a $2002 read before this one was for
		clr.l	ppuRdSite2(a4)
					; the latch, not a wait for sprite 0
		move.w	#$2000,sr
		emuNext
; ----------------------------------------------------------------
; Two $2006 writes at once, for translated code that makes them with
; nothing between that the PPU sees (recomp6502.py, Gen.pairs_2006):
; d7 - the first byte, d6 - the second. As wrPPU_Addr with each: with
; the latch on the second byte, it is called twice; else both bytes go
; in, the IRQ handler's split gets both, or the t register takes both
; and the scroll what ppuXChanged makes of the two changes: from the
; top if either changes it, to where the second leaves it.
; ----------------------------------------------------------------

		if RECOMP
wrPPU_AddrPair:
		tst.w	ppuAddrLatch(a4)
		beq.s	.pair
		move.b	d6,-(sp)
		bsr.w	wrPPU_Addr
		move.b	(sp)+,d7
		bra.w	wrPPU_Addr
.pair:
		move.b	d7,ppuAddrBase(a4)	; (the latch ends as it was)
		move.b	d6,ppuAddrBase+1(a4)
		if MMC5
		tst.w	mmc5InIrq(a4)
		beq.s	.no_mmc5
		bsr.w	mmc5Addr
.no_mmc5:
		endif
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)
		beq.s	.main
		move.w	#$FFFF,splitCtrlX(a4)
		move.w	ppuAddrBase(a4),splitV(a4)
		rts
.main:
		endif
		move.w	#$2700,sr
		move.w	ppuTX(a4),d4		; t after the first byte: the nametable
		andi.w	#$FF,d4			; X bit
		btst	#2,d7
		beq.s	.nt_x0
		ori.w	#$100,d4
.nt_x0:
		moveq	#$1F,d5			; and after the second: coarse X
		and.b	d6,d5
		lsl.w	#3,d5
		move.w	d4,d6
		andi.w	#$107,d6
		or.w	d5,d6
		move.w	d6,ppuTX(a4)
		neg.w	d4
		neg.w	d6
		move.w	vdpScrlX(a4),d5
		cmp.w	d5,d4
		bne.s	.changed
		cmp.w	d5,d6
		beq.s	.done
.changed:
		tst.w	ppuSp0State(a4)
		bne.s	.split_ok
		tst.w	ppuScrollSet(a4)
		beq.s	.top
.split_ok:
		tst.w	ppuMaskOn(a4)
		bne.s	.done
.top:
		move.w	d6,hsTopCur(a4)
		move.w	d6,hsTopCur+2(a4)
		move.w	d6,vdpScrlX(a4)
		move.w	d6,vdpScrlX+2(a4)
.done:
		clr.l	ppuRdSite(a4)
		clr.l	ppuRdSite2(a4)
		move.w	#$2000,sr
		rts
		endif
; ----------------------------------------------------------------

wrPPU_Data:
		move.w	ppuAddrBase(a4),d4
		move.w	ppuAddrIncr(a4),d6
		add.w	d6,ppuAddrBase(a4)
		andi.w	#$3FFF,d4
		cmpi.w	#$2000,d4
		bcs.w	ppuChrRamWrite
		cmpi.w	#$3F00,d4
		bcc.s	.palette
		if MMC5
		bra.w	mmc5NtWrite		; (MMC5: into its page, emu/mmc5.asm)
		endif
		cmp.b	(a3,d4.w),d7		; unchanged: its cells already show it
		bne.s	wrPPU_DataNt		; (VRAM is kept in step with the copy
		emuNext		; from the start, see Fami_InitVideo)
	; The palette: 32 entries, which $3F20-$3FFF repeat, and $3F10,
	; $3F14, $3F18 and $3F1C are $3F00, $3F04, $3F08 and $3F0C. The copy
	; holds each entry's 6 bits at both its addresses ($FF: none written
	; yet, Fami_LoadRom), so an entry written as it is changes nothing
	; (Super Mario Bros. 3 writes its whole palette every other frame)
.palette:
		andi.w	#$3F1F,d4
		andi.b	#$3F,d7
		cmp.b	(a3,d4.w),d7
		bne.s	wrPPU_DataPal
		emuNext

; Translated code does the above itself, and all of it for a nametable
; byte or palette entry written as it is (recomp6502.py, Gen.ppu_store):
; it comes in at wrPPU_DataPal (d4 the entry's address, $3F00-$3F1F, d7
; its 6 bits), wrPPU_DataNt or ppuChrRamWrite (d4 the address, d7 the
; byte). MMC5 takes every nametable byte, written as it is or not (the
; copy needn't have what its page holds now)
wrPPU_DataPal:
		move.b	d7,(a3,d4.w)
		moveq	#3,d6
		and.w	d4,d6
		bne.s	.color
		bchg	#4,d4			; and the entry's other address
		move.b	d7,(a3,d4.w)
.color:
		moveq	#0,d5
		move.b	d7,d5
		bra.w	ppuSetColor

wrPPU_DataNt:
		if MMC5
		bra.w	mmc5NtWrite
		endif
		move.b	d7,(a3,d4.w)
		move.w	ppuNtXor(a4),d5		; and the mirrored nametable's copy
		eor.w	d4,d5
		move.b	d7,(a3,d5.w)

; ----------------------------------------------------------------
; Nametable byte -> its MD plane cell, in both copies of a mirrored
; nametable (see ppuCellTbl in ppu_tables.asm). The palette comes
; from the attribute byte in the copy of the nametables (a3, kept
; mirrored by wrPPU_Data): VRAM is only written, never read back.
;
; d4 - PPU address ($2000-$3EFF), d7 - tile or attribute byte
; ----------------------------------------------------------------

ppuDrwCell:
		if MMC3_IRQ
		move.w	d4,ppuCellAddr(a4)	; (the window's copy: below)
		endif
		move.w	d4,d6
		andi.w	#$FFF,d6
		lsl.w	#3,d6
		lea	(ppuCellTbl).l,a5
		adda.w	d6,a5
		move.l	(a5)+,d6		; VDP command for the cell
		beq.w	ppuDrwCellPal		; none: an attribute byte
		move.w	(a5)+,d4		; its attribute byte's address
		move.w	(a5),d5			; and the table for its 2 bits
		move.b	(a3,d4.w),d5
		add.w	d5,d5
		lea	(ppuAttrPal).l,a5
		move.w	(a5,d5.w),d5		; palette, high priority
		move.b	d7,d5			; and the tile
		move.w	#$2700,sr
		move.l	d6,4(a6)
		move.w	d5,(a6)
		move.l	ppuCmdXor(a4),d7	; the mirrored copy
		eor.l	d7,d6
		move.l	d6,4(a6)
		move.w	d5,(a6)
		if MMC3_IRQ
		move.w	splitWinNt(a4),d6	; and in the window, if it shows it
		beq.s	.no_win			; (MMC3_IRQ, splitDone)
		move.w	ppuCellAddr(a4),d4
		andi.w	#$2FFF,d4
		sub.w	d6,d4
		cmp.w	splitWinLen(a4),d4
		bcs.s	.win
		move.w	ppuCellAddr(a4),d4	; (in the mirrored nametable)
		andi.w	#$2FFF,d4
		move.w	ppuNtXor(a4),d7
		eor.w	d7,d4
		sub.w	d6,d4
		cmp.w	splitWinLen(a4),d4
		bcc.s	.no_win
.win:
		add.w	d4,d4
		add.w	splitWinVram(a4),d4
		andi.w	#$3FFF,d4
		ori.w	#$4000,d4
		move.w	d4,4(a6)
		move.w	#splitWinBase>>14,4(a6)
		addi.w	#splitTiles,d5
		move.w	d5,(a6)
.no_win:
		endif
		move.w	#$2000,sr
		moveq	#0,d7
		emuNext
; ----------------------------------------------------------------

ppuVdpIndex:
		dc.w $0000,$0002,$0004,$0006
		dc.w $0020,$0022,$0024,$0026
		dc.w $0040,$0042,$0044,$0046
		dc.w $0060,$0062,$0064,$0066
		dc.w $0010,$0012,$0014,$0016
		dc.w $0030,$0032,$0034,$0036
		dc.w $0050,$0052,$0054,$0056
		dc.w $0070,$0072,$0074,$0076
		align 2

; d4 - palette address ($3F00-$3FFF), d5 - its NES color (6 bits)
ppuSetColor:
		andi.w	#$1F,d4
		add.w	d4,d4
		move.w	ppuVdpIndex(pc,d4.w),d4
		move.w	d4,d6
		add.w	d5,d5
		move.w	ppuVdpColors(pc,d5.w),vdpPalette(a4,d4.w)
		st	vdpPalDirty(a4)		; DMAed at the next VBlank
		and.w	#$F,d6
		bne.s	.no_bgpal
		bchg	#4,d4
		move.w	ppuVdpColors(pc,d5.w),vdpPalette(a4,d4.w)
		
.no_bgpal:
		emuNext
; ----------------------------------------------------------------

; NES palette $00-$3F as MD colors, generated by tools/mkpalette.py: this
; one, or from the palette file given to build.sh --palette (PALETTE)
ppuVdpColors:
		if PALETTE
		include	"out/palette.asm"
		else
		dc.w $666,$820,$A02,$A04,$806,$406,$006,$026	; $00-$07
		dc.w $022,$040,$040,$040,$442,$000,$000,$000	; $08-$0F
		dc.w $AAA,$C40,$E24,$E26,$C0A,$60A,$22A,$048	; $10-$17
		dc.w $066,$082,$080,$280,$A80,$000,$000,$000	; $18-$1F
		dc.w $EEE,$EA6,$E88,$E6C,$E6E,$C6E,$68E,$2AE	; $20-$27
		dc.w $2CC,$0C8,$4E6,$6C2,$CC4,$444,$000,$000	; $28-$2F
		dc.w $EEE,$ECA,$ECC,$ECE,$ECE,$ECE,$CCE,$ACE	; $30-$37
		dc.w $AEE,$AEC,$AEC,$CEA,$EEC,$AAA,$000,$000	; $38-$3F
		endif

; ----------------------------------------------------------------
; Attribute byte -> the palettes of its 4x4 cells, in both copies of
; a mirrored nametable. The cells are rebuilt from the tiles in the
; copy of the nametables (a3), a row of 4 at a time: VRAM is only
; written. The last attribute row covers NES rows 28-31, but rows
; 30-31 hold the attribute bytes themselves: only 28-29 are cells.
;
; d4 - PPU address of the attribute byte, d7 - the byte
; ----------------------------------------------------------------

ppuDrwCellPal:
		movem.l	d0-d3/a0,-(sp)
		move.w	d4,-(sp)
		moveq	#0,d5
		move.b	d7,d5			; the attribute byte
	; the first cell: NES address, its tiles, its MD plane offset
		move.w	d4,d6
		andi.w	#$38,d6
		lsl.w	#4,d6			; first row * 32
		move.w	d4,d7
		andi.w	#7,d7
		lsl.w	#2,d7			; first column
		andi.w	#$2C00,d4		; the nametable
		or.w	d7,d4
		or.w	d6,d4
		lea	(a3,d4.w),a0		; the first cell's tile
		lsl.w	#2,d6			; row * 128
		add.w	d7,d7
		add.w	d7,d6			; + column * 2
		btst	#11,d4
		beq.s	.plane_a
		addi.w	#$2000,d6
.plane_a:
		btst	#10,d4
		beq.s	.left
		addi.w	#$40,d6
.left:
		move.w	#$40,d4			; the mirror: the other half
		tst.w	ppuMirror(a4)
		beq.s	.other
		move.w	#$2000,d4		; or the other plane
.other:
		move.w	#$2700,sr
		move.w	d5,d0			; top left, top right
		bsr.s	.palettes
		bsr.s	.two_rows
		move.w	(sp),d7
		andi.w	#$38,d7
		cmpi.w	#$38,d7			; the last attribute row
		beq.s	.done
		move.w	d5,d0			; bottom left, bottom right
		lsr.w	#4,d0
		bsr.s	.palettes
		bsr.s	.two_rows
.done:
		if MMC3_IRQ
		move.w	(sp),d7			; an attribute byte of the window's
		bsr.w	ppuWinAttr		; rows: draw it again
		endif
		move.w	#$2000,sr
		addq.w	#2,sp
		movem.l	(sp)+,d0-d3/a0
		moveq	#0,d7
		emuNext

; d0 - attribute bits: 1-0 left, 3-2 right -> d0, d1: MD cell bits
.palettes:
		move.w	d0,d1
		lsr.w	#2,d1
		andi.w	#3,d0
		andi.w	#3,d1
		ror.w	#3,d0
		ror.w	#3,d1
		ori.w	#$8000,d0
		ori.w	#$8000,d1
		rts

; two rows of 4 cells, left two with palette d0, right two with d1
; a0 - tiles, d6 - MD plane offset, d4 - the mirror's offset (eor)
.two_rows:
		bsr.w	.one_row		; (the next instruction: .s can't reach it)
.one_row:
		moveq	#0,d2
		move.b	(a0),d2
		or.w	d0,d2
		swap	d2
		move.w	d0,d2
		or.b	1(a0),d2		; cells 0, 1
		moveq	#0,d3
		move.b	2(a0),d3
		or.w	d1,d3
		swap	d3
		move.w	d1,d3
		or.b	3(a0),d3		; cells 2, 3
		move.w	d6,d7
		ori.w	#$4000,d7
		move.w	d7,4(a6)
		move.w	#3,4(a6)
		move.l	d2,(a6)
		move.l	d3,(a6)
		move.w	d6,d7
		eor.w	d4,d7
		ori.w	#$4000,d7
		move.w	d7,4(a6)
		move.w	#3,4(a6)
		move.l	d2,(a6)
		move.l	d3,(a6)
		lea	32(a0),a0
		addi.w	#128,d6
		rts

; ----------------------------------------------------------------
; $2007 write to the pattern tables ($0000-$1FFF)
;
; Ignored for CHR-ROM. For CHR-RAM, store the byte and re-convert
; that row of the tile in each MD tile set showing this table: MD
; tiles $000-$0FF hold the BG table, and for sprites $100-$1FF
; table 0 and $200-$2FF table 1, with colors +8 (Nemul_LoadChr).
;
; d4 - NES pattern address
; ----------------------------------------------------------------

ppuChrRamWrite:
		tst.w	ppuChrRam(a4)
		beq.w	.done
		move.b	d7,(a3,d4.w)
		movem.l	d0-d3/a5,-(sp)

	; 2bpp row -> 4bpp, colors 0-3 (as chrConvert)
		move.w	d4,d3
		andi.w	#$1FF7,d3
		lea	(ppuChrSpread).l,a5
		moveq	#0,d1
		move.b	(a3,d3.w),d1		; plane 0: bit 0 of each pixel
		add.w	d1,d1
		add.w	d1,d1
		move.l	(a5,d1.w),d0
		moveq	#0,d1
		move.b	8(a3,d3.w),d1		; plane 1: bit 1
		add.w	d1,d1
		add.w	d1,d1
		move.l	(a5,d1.w),d2
		add.l	d2,d2
		or.l	d2,d0

	; VRAM address of the row in the first set: tile*32 + row*4
		move.w	d4,d3
		andi.w	#$0FF0,d3
		add.w	d3,d3
		move.w	d4,d5
		andi.w	#7,d5
		add.w	d5,d5
		add.w	d5,d5
		add.w	d5,d3

	; which table was written, as 0/-1 to compare with ppuChrBank bits
		moveq	#0,d1
		btst	#12,d4
		beq.s	.table0
		moveq	#-1,d1
.table0:
		move.w	ppuChrBank(a4),d2
		move.w	#$2700,sr

	; BG set: ppuChrBank bit 7 selects its table
		moveq	#0,d5
		btst	#7,d2
		beq.s	.bg0
		moveq	#-1,d5
.bg0:
		cmp.b	d1,d5
		bne.s	.no_bg
		moveq	#0,d5
		move.w	d3,d5
		swap	d5
		ori.l	#$40000000,d5
		move.l	d5,4(a6)
		move.l	d0,(a6)
.no_bg:

	; the sprite set for its table ($2000, $4000), nonzero pixels +8
		move.l	d0,d6
		lsr.l	#1,d6
		or.l	d0,d6
		andi.l	#$11111111,d6
		lsl.l	#3,d6
		or.l	d6,d0
		moveq	#0,d5
		move.w	d3,d5
		addi.w	#$2000,d5
		tst.b	d1
		beq.s	.spr0
		addi.w	#$2000,d5
.spr0:
		lsl.l	#2,d5			; VDP command: VRAM write
		lsr.w	#2,d5
		swap	d5
		ori.l	#$40000000,d5
		move.l	d5,4(a6)
		move.l	d0,(a6)
		move.w	#$2000,sr
		movem.l	(sp)+,d0-d3/a5
.done:
		emuNext


; ----------------------------------------------------------------
; The mapper changed the nametables' mirroring (MMC3 $A000): the NES's
; second nametable moves in the copy of the nametables (a3), and both
; MD planes are drawn again from it
;
; d7.w - 0: horizontal, 1: vertical (as ppuMirror)
; ----------------------------------------------------------------

ppuSetMirror:
		cmp.w	ppuMirror(a4),d7
		beq.s	.same
		move.w	d7,ppuMirror(a4)
		movem.l	d0/a0/a5,-(sp)
		lea	$2000(a3),a5		; the first nametable stays
		tst.w	d7
		bne.s	.vertical
	; horizontal: the second from $2400 to $2800 ($2C00 has it too),
	; then the first to $2400
		move.w	#$400,ppuNtXor(a4)
		move.l	#$00400000,ppuCmdXor(a4)
		lea	$400(a5),a0
		bsr.s	.copy_second
		bra.s	.redraw
	; vertical: the second from $2800 to $2400, the first to $2800
.vertical:
		move.w	#$800,ppuNtXor(a4)
		move.l	#$20000000,ppuCmdXor(a4)
		lea	$800(a5),a0
		bsr.s	.copy_second
.redraw:
		bsr.s	ppuRedrawPlanes
		movem.l	(sp)+,d0/a0/a5
.same:
		rts

; a0 - where the second nametable is now (it goes to a0 xor $C00, the
; first to a0)
.copy_second:
		move.l	a0,d0			; the second to its new place
		eori.w	#$C00,d0
		exg	d0,a0
		movea.l	d0,a5
		move.w	#$400/4-1,d0
.second:
		move.l	(a5)+,(a0)+
		dbf	d0,.second
		lea	-$400(a5),a0		; the first where the second was
		lea	$2000(a3),a5
		move.w	#$400/4-1,d0
.first:
		move.l	(a5)+,(a0)+
		dbf	d0,.first
		rts

; ----------------------------------------------------------------
; Both MD planes, drawn from the copy of the nametables (a3): plane
; A has nametables 0 and 1 side by side, B 2 and 3 (see ppuCellTbl)
; ----------------------------------------------------------------

ppuRedrawPlanes:
		movem.l	d0-d7/a0-a1/a5,-(sp)
		move.w	sr,-(sp)
		lea	(ppuAttrPal).l,a1
		moveq	#0,d0			; nametable * $400
.nametable:
		moveq	#0,d1			; row
.row:
		move.w	d1,d7			; VRAM: row * 128,
		lsl.w	#7,d7
		btst	#10,d0			; + $40 for 1 and 3,
		beq.s	.left
		addi.w	#$40,d7
.left:
		addi.w	#$C000,d7		; plane A or B
		btst	#11,d0
		beq.s	.plane_a
		addi.w	#$2000,d7
.plane_a:
		moveq	#0,d6			; -> VDP command
		move.w	d7,d6
		lsl.l	#2,d6
		lsr.w	#2,d6
		swap	d6
		ori.l	#$40000000,d6
		move.w	d0,d7			; the row's tiles
		addi.w	#$2000,d7
		move.w	d1,d5
		lsl.w	#5,d5
		add.w	d7,d5
		lea	(a3,d5.w),a5
		move.w	d1,d5			; and its attribute bytes
		lsr.w	#2,d5
		lsl.w	#3,d5
		addi.w	#$3C0,d5
		add.w	d7,d5
		lea	(a3,d5.w),a0
		move.w	d1,d4			; the bottom 2 rows of each 4:
		andi.w	#2,d4			; the attribute's fields 2, 3
		lsl.w	#8,d4			; (ppuAttrPal tables 2, 3: $400)
		add.w	d4,d4
		move.w	#$2700,sr
		move.w	#$8F02,4(a6)
		move.l	d6,4(a6)
		moveq	#8-1,d3			; 8 groups of 4 cells
.group:
		moveq	#0,d2
		move.b	(a0)+,d2		; attribute byte
		add.w	d2,d2
		add.w	d4,d2
		move.w	(a1,d2.w),d5		; left 2 cells: palette, priority
		addi.w	#$200,d2
		move.w	(a1,d2.w),d6		; right 2
		move.w	d5,d7
		move.b	(a5)+,d7
		move.w	d7,(a6)
		move.b	(a5)+,d5
		move.w	d5,(a6)
		move.w	d6,d7
		move.b	(a5)+,d7
		move.w	d7,(a6)
		move.b	(a5)+,d6
		move.w	d6,(a6)
		dbf	d3,.group
		move.w	(sp),sr
		addq.w	#1,d1
		cmpi.w	#30,d1
		bcs.w	.row
		addi.w	#$400,d0
		cmpi.w	#$1000,d0
		bcs.w	.nametable
		addq.w	#2,sp
		movem.l	(sp)+,d0-d7/a0-a1/a5
		if MMC3_IRQ
		bra.w	ppuWinRedraw		; and the window (MMC3_IRQ)
		else
		rts
		endif

; ----------------------------------------------------------------
; Pattern tables (the copy in a3, chrSync) -> MD tiles. MD tiles $000-$0FF
; hold the BG table (the one $2000 bit 4 picks), and for sprites,
; $100-$1FF table 0 and $200-$2FF table 1, with their opaque pixels'
; colors +8 (the sprite palettes, see ppuSetColor). Both tables are
; there for sprites since 8x16 ones take theirs from the tile number.
;
; a6 - $C00000
; a4 - RAM_Fami_Emu
; ----------------------------------------------------------------

Nemul_LoadChr:
		movem.l	d4/d6,-(sp)
		moveq	#0,d4			; the sprite sets: both tables
		move.w	#$2000,d6
		bsr.s	chrToSprites
		bsr.s	chrLoadBg
		movem.l	(sp)+,d4/d6
		rts

; The BG set for the table the game picked last ($2000 bit 4: ppuChrBank
; bit 15), if it isn't for that one already (bit 7). chrBgDue keeps d4
; and d5: where the NES starts drawing (the NMI handler's RTI, a poll
; of $2002 that sees VBlank over)
chrBgDue:
		movem.l	d4-d5,-(sp)
		bsr.s	chrBgSet
		movem.l	(sp)+,d4-d5
		rts
chrBgSet:
		move.b	ppuChrBank(a4),d5
		move.b	ppuChrBank+1(a4),d4
		eor.b	d4,d5
		bpl.s	.same
		eori.b	#$80,ppuChrBank+1(a4)
		if MMC5=0			; (MMC5: the BG set is its own banks',
		bra.s	chrLoadBg		; whichever table $2000 picks)
		endif
.same:
		rts

; The BG set, from the table $2000 bit 4 picks (ppuChrBank bit 7)
chrLoadBg:
		movem.l	d4/d6,-(sp)
		moveq	#0,d4
		tst.b	ppuChrBank+1(a4)
		bpl.s	.table
		move.w	#$1000,d4
.table:
		move.w	#$1000,d6
		bsr.s	chrToBg
		movem.l	(sp)+,d4/d6
		rts

; ----------------------------------------------------------------
; Pattern bytes that changed -> the MD tile sets that show them
;
; d4.w - pattern table address (whole tiles, $0000-$1FFF)
; d6.w - bytes (whole tiles, within one table)
; ----------------------------------------------------------------

chrRefresh:
		if CODE_6000			; (mapper 40's FPS build: AS's first
		bsr.w	chrToBg			; pass takes this as too far)
		else
		bsr.s	chrToBg
		endif
		bra.s	chrToSprites

; Into the BG set, if they're in its table
chrToBg:
		movem.l	d4/d6-d7/a5,-(sp)
		move.w	d4,d7
		lsr.w	#5,d7			; their table ($1000) -> bit 7
		move.b	ppuChrBank+1(a4),d5	; the BG's: bit 7
		eor.b	d7,d5
		bmi.s	.not_bg
		bsr.w	chrSync
		lea	(a3,d4.w),a5
		andi.w	#$FFF,d4		; VRAM: tile * 32
		add.w	d4,d4
		lsr.w	#4,d6
		move.w	d6,d7
		moveq	#0,d5			; BG colors
		bsr.s	chrConvert
.not_bg:
		movem.l	(sp)+,d4/d6-d7/a5
		rts

; Into the sprite set for their table
chrToSprites:
		movem.l	d4/d6-d7/a5,-(sp)
		bsr.w	chrSync
		lea	(a3,d4.w),a5
		add.w	d4,d4			; VRAM: $2000 + tile * 32
		addi.w	#$2000,d4
		lsr.w	#4,d6
		move.w	d6,d7
		moveq	#8,d5			; sprite colors
		bsr.s	chrConvert
		movem.l	(sp)+,d4/d6-d7/a5
		rts

; ----------------------------------------------------------------
; NES tiles -> MD tiles through ppuChrSpread, a tile at a time with
; interrupts off (MD_Vint uses the VDP too) so that converting many
; doesn't hold up the VBlank interrupt
;
; a5 - first tile, d7.w - tiles, d4.w - VRAM address of the first,
; d5.b - 8: sprites (opaque pixels +8), 0: BG
; ----------------------------------------------------------------

chrConvert:
		if CHR_BANKED
		bsr.w	chrFlush		; the queued tiles first (chrUpdate)
		endif
		movem.l	d0-d3/d6-d7/a0,-(sp)
		move.w	sr,-(sp)
		lea	(ppuChrSpread).l,a0
		subq.w	#1,d7
.tile:
		moveq	#0,d6			; VDP command: VRAM write at d4
		move.w	d4,d6
		lsl.l	#2,d6
		lsr.w	#2,d6
		swap	d6
		ori.l	#$40000000,d6
		move.w	#$2700,sr
		move.w	#$8F02,4(a6)
		move.l	d6,4(a6)
		moveq	#8-1,d3			; rows
.row:
		moveq	#0,d1
		move.b	(a5)+,d1		; plane 0: bit 0 of each pixel
		add.w	d1,d1
		add.w	d1,d1
		move.l	(a0,d1.w),d0
		moveq	#0,d1
		move.b	7(a5),d1		; plane 1 (8 bytes on): bit 1
		add.w	d1,d1
		add.w	d1,d1
		move.l	(a0,d1.w),d2
		tst.b	d5
		beq.s	.colors
		move.l	d0,d1			; sprites: opaque pixels +8
		or.l	d2,d1
		lsl.l	#3,d1
		or.l	d1,d0
.colors:
		add.l	d2,d2
		or.l	d2,d0
		move.l	d0,(a6)
		dbf	d3,.row
		move.w	(sp),sr
		addq.l	#8,a5
		addi.w	#32,d4
		dbf	d7,.tile
		addq.w	#2,sp
		movem.l	(sp)+,d0-d3/d6-d7/a0
		rts

; ----------------------------------------------------------------
; MMC3: the copy of the pattern tables (a3) up to date, before it's
; read whole: chrUpdate leaves it as it was, chrSlotPtr has the
; CHR-ROM data each 1 KB of the tables shows now, and chrStale those
; the copy is out of date for (bit 0: $0000-$03FF, and so on).
; ----------------------------------------------------------------

chrSync:
		tst.w	chrStale(a4)
		bne.s	.stale
		rts
.stale:
		movem.l	d0-d1/a0-a1/a5,-(sp)
		move.w	chrStale(a4),d1
		clr.w	chrStale(a4)
		lea	chrSlotPtr(a4),a5
		movea.l	a3,a1
.slot:
		lsr.w	#1,d1
		bcs.s	.stale_kb
		lea	$400(a1),a1		; up to date
		bra.s	.next
.stale_kb:
		movea.l	(a5),a0
		moveq	#$400/16-1,d0
.copy:
		move.l	(a0)+,(a1)+
		move.l	(a0)+,(a1)+
		move.l	(a0)+,(a1)+
		move.l	(a0)+,(a1)+
		dbf	d0,.copy
.next:
		addq.w	#4,a5
		tst.w	d1
		bne.s	.slot
		movem.l	(sp)+,d0-d1/a0-a1/a5
		rts

; ----------------------------------------------------------------
; New CHR-ROM data for 1 KB of the pattern tables, or 2 KB where 2 KB
; in a row are there now (MMC3): the MD tiles of those of its tiles
; that differ from the ones there now,
; made as the ROM was built (CHR_MD in md.asm), into a queue for
; VRAM. MD_Vint copies those by DMA in VBlank (chrVblank), when the
; VDP takes them ten times as fast as while it draws. A game that
; switches banks to animate tiles changes few of them (Super Mario
; Bros. 2: 20 to 40 of a 2 KB bank's 128), and makes the same
; switches again and again: what one put in the queue is kept, in a
; line of RAM_Fami_ChrCache for its new data (by its first 1 KB, of
; 32), and copied from there when it comes again. Tiles are told apart
; by their IDs (CHR_ID, made with the ROM). chrSlotPtr has the data
; each 1 KB of the tables shows; the copy in a3 stays as it was
; (chrSync).
;
; a0 - the new data, d4.w - where it goes ($0000-$1C00, whole KB),
; d6.w - bytes ($400, $800)
; ----------------------------------------------------------------

chrUpdate:
		movem.l	d0-d3/d5-d7/a1-a3/a5,-(sp)
		if MMC5
		tst.w	chrDest(a4)		; MMC5: the BG's banks are their own
		bpl.s	.both			; (chrBgSlotPtr; the set at tile $340,
		move.w	d4,d5			; chrDest -2: chrTopSlotPtr), 1 KB
		rol.w	#6,d5			; each
		lsl.w	#2,d5
		lea	chrBgSlotPtr(a4),a1
		cmpi.w	#-2,chrDest(a4)
		bne.s	.slot
		lea	chrTopSlotPtr(a4),a1
		bra.s	.slot
.both:
		endif
		move.w	d4,d5			; its 1 KB (d4 / $400), and for 2 KB
		rol.w	#6,d5			; the next: a2, the data there now,
		bset	d5,chrStale+1(a4)	; and the new from here on (and the
		lea	chrSlotPtr(a4),a1	; copy in a3 is out of date there)
		cmpi.w	#$400,d6
		beq.s	.one
		addq.w	#1,d5
		bset	d5,chrStale+1(a4)
		lsl.w	#2,d5
		lea	$400(a0),a2
		move.l	a2,(a1,d5.w)
		subq.w	#4,d5
		bra.s	.slot
.one:
		lsl.w	#2,d5
.slot:
		movea.l	(a1,d5.w),a2
		move.l	a0,(a1,d5.w)
		lsr.w	#4,d6			; d6: tiles
		moveq	#-1,d7			; d7: VRAM for the first in the BG
		if MMC5
		tst.w	chrDest(a4)		; (MMC5: the sprites' banks aren't the
		beq.s	.dest_both		; BG's, and the BG's are its own)
		bpl.s	.not_bg
		move.w	d4,d7
		andi.w	#$FFF,d7
		add.w	d7,d7
		cmpi.w	#-2,chrDest(a4)
		bne.s	.not_bg
		addi.w	#$340*32,d7		; (the set at tile $340)
		bra.s	.not_bg
.dest_both:
		endif
		move.w	d4,d2			; set, if it's the BG's table
		lsr.w	#5,d2			; (their table ($1000) -> bit 7,
		move.b	ppuChrBank+1(a4),d1	; the BG's: bit 7)
		eor.b	d2,d1
		bmi.s	.not_bg
		move.w	d4,d7
		andi.w	#$FFF,d7
		add.w	d7,d7
.not_bg:
		move.l	a0,d3			; d3: where the new data is in the
		sub.l	emuChrRom(a4),d3	; CHR-ROM
		move.l	d3,d1			; its line in the cache, for this
		lsr.l	#1,d1			; switch: the new data, the old,
		andi.w	#$3E00,d1		; and where (bit 0: the BG set too,
		lea	(RAM_Fami_ChrCache).l,a3 ; bit 1: 2 KB)
		adda.w	d1,a3
		move.w	d4,d1
		tst.w	d7
		bmi.s	.key
		addq.w	#1,d1
.key:
		cmpi.w	#64,d6
		beq.s	.key_kb
		addq.w	#2,d1
.key_kb:
		if MMC5
		tst.w	chrDest(a4)		; (the BG's alone: another switch;
		bpl.s	.key_dest		; the set at $340's, another)
		addq.w	#4,d1
		cmpi.w	#-2,chrDest(a4)
		bne.s	.key_dest
		addq.w	#4,d1
.key_dest:
		endif
		cmpa.l	(a3),a0
		bne.s	.miss
		cmpa.l	4(a3),a2
		bne.s	.miss
		cmp.w	8(a3),d1
		bne.s	.miss
		move.w	10(a3),d0		; seen before: its entries for the
		beq.s	.done			; queue, from the line
		subq.w	#1,d0
		lea	16(a3),a1
		lea	(RAM_Fami_ChrDma).l,a2
		move.w	chrDmaTail(a4),d5
.again:
		lea	(a2,d5.w),a5
		move.l	(a1)+,(a5)+
		move.l	(a1)+,(a5)+
		move.l	(a1)+,(a5)+
		move.l	(a1)+,(a5)
		addi.w	#16,d5
		andi.w	#$7FF,d5
		cmp.w	chrDmaHead(a4),d5
		bne.s	.room
		bsr.w	chrFlush		; full: copy the others now
.room:
		move.w	d5,chrDmaTail(a4)
		dbf	d0,.again
.done:
		movem.l	(sp)+,d0-d3/d5-d7/a1-a3/a5
		rts

.miss:
		clr.l	(a3)+			; a new line (for no switch until it's
		move.l	a2,(a3)+		; whole), and a3 its next entry (0:
		move.w	d1,(a3)+		; too many for it)
		addq.w	#6,a3
		move.l	a2,d2			; the IDs of the tiles there now
		if MMC5
		bne.s	.old_ids		; (MMC5: none yet, all of them new)
		lea	(chrNoIds).l,a2
		bra.s	.new_ids
.old_ids:
		endif
		sub.l	emuChrRom(a4),d2	; (a2), and of the new ones (a1)
		lsr.l	#3,d2
		lea	(CHR_ID).l,a2
		adda.l	d2,a2
.new_ids:
		move.l	d3,d2
		lsr.l	#3,d2
		lea	(CHR_ID).l,a1
		adda.l	d2,a1
		add.l	d3,d3			; d3: the new MD tiles, from CHR_MD
		lea	(RAM_Fami_ChrDma).l,a5
		move.w	d6,d0
		subq.w	#1,d0
.scan:
		cmpm.w	(a1)+,(a2)+		; the same tile?
		dbne	d0,.scan
		beq.s	.kept
		move.w	d6,d1			; no: a run of new ones from it,
		sub.w	d0,d1			; tiles d1 to d2-1, with up to two
		subq.w	#1,d1			; the same in a row in it (another
.new:						; DMA costs more than them)
		move.w	d6,d2
		sub.w	d0,d2
		moveq	#2,d5
.next:
		subq.w	#1,d0
		bmi.s	.last
		cmpm.w	(a1)+,(a2)+
		bne.s	.new
		dbf	d5,.next
		bsr.s	.flush			; three the same: it ends before them
		dbf	d0,.scan
		bra.s	.kept
.last:
		bsr.s	.flush
.kept:
		move.l	a3,d1			; the line whole, if they all fit
		beq.s	.done
		subq.l	#1,d1
		andi.w	#$FE00,d1
		movea.l	d1,a1
		move.l	a3,d2
		sub.l	a1,d2
		lsr.w	#4,d2
		subq.w	#1,d2
		move.w	d2,10(a1)		; entries,
		move.l	a0,(a1)			; and the new data last
		if MMC5
		bra.w	.done
		else
		bra.s	.done
		endif

	; tiles d1 to d2-1: their MD tiles queued
.flush:
		movem.l	d0/a0-a1,-(sp)
		sub.w	d1,d2			; d2: tiles
		lsl.w	#5,d1			; d1: the first's offset in MD tiles
		lsl.w	#4,d2			; words: 16 a tile
		tst.w	d7
		bmi.s	.sprites
		lea	(CHR_MD).l,a0		; into the BG set
		move.w	d7,d0
		bsr.s	.queue
.sprites:
		if MMC5
		tst.w	chrDest(a4)		; (MMC5: not the BG's banks)
		bmi.s	.flushed
		endif
		lea	(CHR_MD+NES_CHR8*$4000).l,a0	; into the sprite set for their
		move.w	d4,d0				; table: VRAM $2000 + tile * 32
		add.w	d0,d0
		addi.w	#$2000,d0
		bsr.s	.queue
.flushed:
		movem.l	(sp)+,d0/a0-a1
		rts

	; d2 words from a0+d3+d1 to VRAM d0+d1, into the queue
	; (RAM_Fami_ChrDma, 128 of 16 bytes: the DMA's VDP register words
	; $93 $94 (words), $97 $96 $95 (source / 2), the VRAM write with
	; DMA (two words), and the words), and into the cache's line
.queue:
		adda.l	d3,a0
		adda.w	d1,a0
		add.w	d1,d0
		move.l	d6,-(sp)
		move.w	chrDmaTail(a4),d5
		lea	(a5,d5.w),a1
		move.w	#$9300,d6
		move.b	d2,d6
		move.w	d6,(a1)+
		move.w	d2,d6
		lsr.w	#8,d6
		ori.w	#$9400,d6
		move.w	d6,(a1)+
		move.l	#$97009600,(a1)
		move.w	#$9500,4(a1)
		move.l	a0,d6
		lsr.l	#1,d6
		movep.w	d6,3(a1)		; bits 15-8 to $96, 7-0 to $95
		swap	d6
		move.b	d6,1(a1)		; 23-16 to $97
		addq.w	#6,a1
		move.w	d0,d6
		andi.w	#$3FFF,d6
		ori.w	#$4000,d6
		move.w	d6,(a1)+
		move.w	d0,d6
		rol.w	#2,d6
		andi.w	#3,d6
		ori.w	#$80,d6
		move.w	d6,(a1)+
		move.w	d2,(a1)
		move.l	a3,d6			; the line, while there's room in it
		beq.s	.not_kept
		andi.w	#$1FF,d6
		bne.s	.keep
		suba.l	a3,a3
		bra.s	.not_kept
.keep:
		lea	-14(a1),a1
		move.l	(a1)+,(a3)+
		move.l	(a1)+,(a3)+
		move.l	(a1)+,(a3)+
		move.l	(a1)+,(a3)+
.not_kept:
		move.l	(sp)+,d6
		addi.w	#16,d5
		andi.w	#$7FF,d5
		cmp.w	chrDmaHead(a4),d5
		bne.s	.queued
		bsr.s	chrFlush		; full: copy the others now
.queued:
		move.w	d5,chrDmaTail(a4)
		rts

; ----------------------------------------------------------------
; Queued MD tiles (chrUpdate) -> VRAM, all of them now, wherever the
; VDP is: before tiles are written another way (chrConvert), or when
; the queue is full
; ----------------------------------------------------------------

chrFlush:
		movem.l	d0/d5,-(sp)
		move.w	chrDmaHead(a4),d5
		cmp.w	chrDmaTail(a4),d5
		beq.s	.none
		move.w	sr,-(sp)
		move.w	#$2700,sr
		move.w	#$0100,(z80_bus).l
.wait:
		btst	#0,(z80_bus).l
		bne.s	.wait
		move.w	#$8F02,4(a6)
		moveq	#-1,d0
		bsr.s	chrDma
		move.w	#0,(z80_bus).l
		move.w	(sp)+,sr
.none:
		movem.l	(sp)+,d0/d5
		rts

; ----------------------------------------------------------------
; In VBlank (MD_Vint): as many queued MD tiles as there's time for
; before the screen starts (the rest go in the next VBlank)
; ----------------------------------------------------------------

chrVblank:
		move.w	chrDmaHead(a4),d0
		cmp.w	chrDmaTail(a4),d0
		beq.s	.none
		bsr.w	ppuClock		; lines left in VBlank, less a margin
		move.w	mdLines(a4),d0
		subi.w	#224+2,d0
		sub.w	d5,d0
		bgt.s	.time
.none:
		rts
.time:
		lsl.w	#7,d0			; bytes: 128 a line (the VDP takes 166)

; ----------------------------------------------------------------
; Queued MD tiles -> VRAM by DMA, with the Z80 off the bus and
; interrupts off
;
; d0.w - bytes there's time for (-1: all)
; ----------------------------------------------------------------

chrDma:
		movem.l	d1-d3/a0/a5,-(sp)
		lea	(RAM_Fami_ChrDma).l,a5
.entry:
		move.w	chrDmaHead(a4),d1
		cmp.w	chrDmaTail(a4),d1
		beq.s	.done			; none left
		lea	(a5,d1.w),a0
		move.w	14(a0),d2		; words
		tst.w	d0
		bmi.s	.all
		move.w	d0,d3			; words there's time for: whole tiles
		lsr.w	#1,d3
		andi.w	#$FFF0,d3
		beq.s	.done
		cmp.w	d2,d3
		bcs.s	.part
.all:
		move.l	(a0)+,4(a6)		; length,
		move.l	(a0)+,4(a6)		; source,
		move.l	(a0)+,4(a6)		; and the VRAM write with DMA: the
		move.w	(a0),4(a6)		; word that starts it, from RAM
		addi.w	#16,d1
		andi.w	#$7FF,d1
		move.w	d1,chrDmaHead(a4)
		tst.w	d0
		bmi.s	.entry
		add.w	d2,d2
		sub.w	d2,d0
		bgt.s	.entry
.done:
		movem.l	(sp)+,d1-d3/a0/a5
		rts

	; d3 words of the entry at a0 now, the rest next time
.part:
		andi.l	#$FFFF,d3
		move.w	#$9300,d1
		move.b	d3,d1
		move.w	d1,4(a6)
		move.w	d3,d1
		lsr.w	#8,d1
		ori.w	#$9400,d1
		move.w	d1,4(a6)
		move.l	4(a0),4(a6)
		move.l	8(a0),4(a6)
		move.w	12(a0),4(a6)
		sub.w	d3,d2			; the rest: fewer words,
		move.w	d2,14(a0)
		move.b	d2,1(a0)
		lsr.w	#8,d2
		move.b	d2,3(a0)
		movep.l	3(a0),d1		; the source on (bits 31-24: $94's)
		add.l	d3,d1
		movep.w	d1,7(a0)
		swap	d1
		move.b	d1,5(a0)
		move.w	12(a0),d2		; and VRAM on
		ror.w	#2,d2
		andi.w	#$C000,d2
		move.w	10(a0),d1
		andi.w	#$3FFF,d1
		or.w	d2,d1
		add.w	d3,d1
		add.w	d3,d1
		move.w	d1,d2
		andi.w	#$3FFF,d1
		ori.w	#$4000,d1
		move.w	d1,10(a0)
		rol.w	#2,d2
		andi.w	#3,d2
		ori.w	#$80,d2
		move.w	d2,12(a0)
		bra.w	.done

		if MMC3_IRQ
; ====================================================================
; ----------------------------------------------------------------
; The split below MMC3's IRQ (MMC3_IRQ), as Super Mario Bros. 3's
; status bar: the IRQ handler, taken after the NMI handler (irqDue,
; rcRti: splitBegin), switches the CHR banks for the screen below its
; line, and may point the PPU at other nametable rows with $2006. Its
; PPU and CHR writes (cpuInIrq) are kept apart from the frame's, and
; when it returns (splitDone) the screen below its line is drawn in
; the window plane (cells at splitWinBase), with a tile set of its own
; (splitTiles), from the first whole MD cell row there. Sprites there
; are hidden (sprHideY) if it switched their tiles too (Super Mario
; Bros. 3 does, to blank ones, in its levels). A handler that leaves
; the IRQ on is followed by another in the same frame (splitNext): the
; window is the last one's, or with no rows of its own, the rows of the
; last that pointed the PPU at some, and blank from where one turned the
; background off (Code Name: Viper's status bar).
; ----------------------------------------------------------------

; The IRQ is taken: the split begins with the CHR as it is, or for one
; after the frame's first (splitNext; cpuInIrq is still set), as the
; handler before it left it
splitBegin:
		tst.w	cpuInIrq(a4)
		bne.s	.next
		move.l	mmc3Regs(a4),mmc3RegsSplit(a4)
		move.l	mmc3Regs+4(a4),mmc3RegsSplit+4(a4)
		move.w	ppuChrBank(a4),splitChrBank(a4)	; (a $2000 write there may change it)
		move.w	#$E7,partHideY(a4)
		clr.w	irqCount(a4)
		clr.w	partLineNew(a4)
		move.w	#$FFFF,winV(a4)
		move.w	#$FFFF,splitBlank(a4)
		move.w	ppuAddrIncr(a4),irqIncrSave(a4)	; (splitNext)
.next:
		move.w	#$FFFF,splitV(a4)
		move.w	#$FFFF,splitCtrlX(a4)
		move.w	#$FFFF,splitScrX(a4)
		move.w	#$FFFF,splitOffV(a4)	; (with the background off since an
		move.w	#$FFFF,splitOffCtrlX(a4)	; earlier handler: none of its
		move.w	splitChrBank(a4),splitOffChr(a4)	; own, splitNext)
		move.w	#1,splitSeen(a4)
		clr.w	irqVbls(a4)
		clr.w	irqOn(a4)		; (the next frame's: the NMI handler sets it)
		move.w	#1,cpuInIrq(a4)
		move.w	#1,irqEn(a4)		; (on, as it came: the handler's $E000 ends it)
		clr.w	irqReload(a4)
		rts

; A $2000 write that switches the BG pattern table after the game saw
; sprite 0's hit (wrPPU_Ctrl, which put that table in splitChrBank and
; set its nametable): the rows below sprite 0's line show that table,
; as below an IRQ handler's line (splitDone: the window plane), and the
; screen keeps its own. Deja Vu does this each frame for the menu below
; its picture: converting the screen's BG tiles again for each switch
; (chrLoadBg), twice a frame, made it crawl.
sp0Split:
		move.l	mmc3Regs(a4),mmc3RegsSplit(a4)	; the CHR as it is
		move.l	mmc3Regs+4(a4),mmc3RegsSplit+4(a4)
		move.w	#$FFFF,splitV(a4)	; the screen's scroll
		move.w	#$FFFF,splitCtrlX(a4)
		move.w	#$FFFF,splitScrX(a4)
		move.w	#$FFFF,winV(a4)
		move.w	#$FFFF,splitBlank(a4)
		move.w	#$E7,partHideY(a4)
		move.w	#1,splitSeen(a4)	; (this game frame has one: ppuFrameStart)
		move.w	ppuSp0Ypos(a4),irqLine(a4)	; from the line after sprite 0's
		addq.w	#1,irqLine(a4)		; first with a pixel
		bra.w	splitDone

; The IRQ handler returned. If it left the IRQ on, the next comes this
; frame, the latch's lines further down: Super Mario Bros. 3 takes one
; where a level's water line or the strip along its bottom begins, or
; for each row of its spade game, and each sets the next up, the last
; for the status bar. Left to count on, the counter takes the latch's
; lines and one more (the spade game's rows, 53 lines each). Started
; again with $C001 (irqReload), it counts from where the handler is by
; then, a few lines on (the water line's and the strip's handlers wait
; in delay loops first), which aren't counted here: that IRQ's line is
; taken as the first of the next cell row, where the window can begin.
; What this handler set is for the lines down to there, as far as the MD can
; show it: sprites hidden from its line if it switched their tiles
; (partHideY: splitDone, the OAM DMA), its X scroll as a split (hsCur),
; and the nametable rows its $2006 points at, for the first handler
; that has one, with the planes' vertical scroll set at its line
; (partLineNew, partVsNew: partLine and partVs once the last returns,
; splitDone; MD_Vint, MD_Hint), not its tiles. Up to 4 a frame.
; If it left the background off (splitBlank), what it pointed the PPU
; at once it had turned it off is for $2007, not the split: Code Name:
; Viper writes a column of its level that way below its status bar.
; Out: Z clear - another IRQ is taken now (irqLine is its line), Z set -
; this was the frame's last (splitDone)
splitNext:
		tst.w	splitBlank(a4)
		bmi.s	.bg_on
		move.w	splitOffV(a4),splitV(a4)
		move.w	splitOffCtrlX(a4),splitCtrlX(a4)
		move.w	splitOffChr(a4),splitChrBank(a4)
.bg_on:
		tst.w	irqEn(a4)
		beq.w	.last
		cmpi.w	#3,irqCount(a4)
		bcc.w	.last
		move.w	irqLine(a4),d6
		add.w	irqLatch(a4),d6
		addq.w	#1,d6
		tst.w	irqReload(a4)
		beq.s	.line
		addq.w	#7,d6			; (up to a cell row's first line)
		andi.w	#$FFF8,d6
.line:
		cmpi.w	#232,d6			; (the MD shows NES lines 8-231)
		bcc.w	.last
		movem.l	d0-d5/a5,-(sp)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		move.w	irqLine(a4),d5		; this handler's line: what it set is
		move.w	d6,irqLine(a4)		; from there on
		addq.w	#1,irqCount(a4)
	; sprites: hidden from its line if it switched their tiles (as splitDone)
		move.b	ppuChrBank+1(a4),d0
		move.b	mmc3Select+1(a4),d1
		eor.b	d1,d0
		lea	mmc3Regs+2(a4),a5	; the sprites' half: R2-R5,
		moveq	#4-1,d2
		tst.b	d0
		bpl.s	.spr_banks
		lea	mmc3Regs(a4),a5		; or R0, R1
		moveq	#2-1,d2
.spr_banks:
		move.b	(a5)+,d3
		cmp.b	mmc3RegsSplit-mmc3Regs-1(a5),d3
		dbne	d2,.spr_banks
		beq.s	.spr_shown
		move.w	d5,d3
		subq.w	#4,d3			; 8x8: 4 lines up
		tst.w	ppuSprWide(a4)
		beq.s	.spr_y
		subq.w	#4,d3			; 8x16: 8
.spr_y:
		cmp.w	partHideY(a4),d3
		bcc.s	.spr_shown
		move.w	d3,partHideY(a4)
.spr_shown:
	; its $2006 rows: plane A's (nametables 0 and 1) or B's (2 and 3)
	; scroll that puts their first line at this one, and the other
	; plane's that puts its blank rows there (as wrPPU_Scroll), for
	; splitDone to set (partLineNew, partVsNew); and for the window if
	; the frame's last handler writes none (winV)
		move.w	splitV(a4),d0
		cmpi.w	#$FFFF,d0
		beq.s	.no_rows
		move.w	d5,winLine(a4)
		move.w	d0,winV(a4)
		move.w	splitCtrlX(a4),winCtrlX(a4)
		tst.w	partLineNew(a4)		; (one strip a frame)
		bne.s	.no_rows
		move.w	d0,d1
		lsr.w	#5,d1
		andi.w	#31,d1
		cmpi.w	#30,d1
		bcc.s	.no_rows
		lsl.w	#3,d1			; the row's first line in its plane,
		move.w	d0,d2
		rol.w	#4,d2
		andi.w	#7,d2			; and fine Y
		add.w	d2,d1
		move.w	d5,d2
		subq.w	#8,d2			; NES line L is MD line L-8
		subq.w	#1,d2			; (the line interrupt's: the one before)
		ble.s	.no_rows
		move.w	d2,partLineNew(a4)
		addq.w	#1,d2
		sub.w	d2,d1
		move.w	d1,d3
		addi.w	#$110,d3
		btst	#11,d0
		beq.s	.plane_a
		exg	d1,d3
.plane_a:
		move.w	d1,partVsNew(a4)
		move.w	d3,partVsNew+2(a4)
.no_rows:
	; its X scroll, with its $2000's nametable X or the frame's: a split
	; from its line, if that isn't the scroll there already
		move.w	splitScrX(a4),d4
		bmi.s	.no_scroll
		move.w	ppuTX(a4),d3
		andi.w	#$100,d3
		move.w	splitCtrlX(a4),d2
		bmi.s	.nt_x
		move.w	d2,d3
		lsl.w	#8,d3
.nt_x:
		or.w	d3,d4
		neg.w	d4
		subq.w	#8,d5			; NES line L is MD line L-8
		bpl.s	.line_ok
		moveq	#0,d5
.line_ok:
		lea	hsCur(a4),a5
		move.w	hsCurN(a4),d0
		move.w	hsTopCur(a4),d3		; the scroll before it
		tst.w	d0
		beq.s	.before
		move.w	d0,d3
		lsl.w	#2,d3
		move.w	-2(a5,d3.w),d3
.before:
		cmp.w	d3,d4
		beq.s	.no_scroll
		cmpi.w	#8,d0
		bcc.s	.no_scroll
		lsl.w	#2,d0
		move.w	d5,(a5,d0.w)
		move.w	d4,2(a5,d0.w)
		addq.w	#1,hsCurN(a4)
.no_scroll:
		move.w	(sp)+,sr
		movem.l	(sp)+,d0-d5/a5
		moveq	#1,d6
		rts
.last:
		move.w	irqIncrSave(a4),ppuAddrIncr(a4)	; (the handlers' $2000 increment
		moveq	#0,d6			; was for their own $2007 writes: they
		rts				; come earlier here than on a NES)

; The IRQ handler returned: the window and tile set for what it set
; (splitWindow), and the strip above it (splitNext) from the next MD
; frame on (MD_Vint, MD_Hint). A last handler that points the PPU at no
; rows of its own ($2006) shows those of the frame's last one that did,
; from that one's line, with the CHR as the last leaves it: Code Name:
; Viper's first points the PPU at its status bar's rows and switches
; all the CHR banks, the second, 5 lines on, switches R0 and R1 again
; for the rest of it, and the third, 24 lines on, turns the background
; off (splitBlank) to write a column to VRAM. Under a window of an
; earlier handler's rows, or with blank rows, the planes are blank
; (their rows 32-59) from the window's first line, in place of that
; handler's strip if it had one, or with none: they would show through
; the window's transparent pixels. Under a window of the last handler's
; own rows too, if no strip is shown (one change of the planes' vertical
; scroll a frame: MD_Hint).
splitDone:
	; Handlers that changed nothing below their line: no rows ($2006),
	; no background off, no strip or hidden sprites from an earlier one,
	; the frame's own X scroll, nametable X and BG table, the frame's
	; CHR banks. Then there's no split: the window can't scroll
	; sideways, and Mega Man 5's stages, whose handler only turns the
	; IRQ off, showed the screen still below its line as it scrolled.
		movem.l	d0-d1,-(sp)
		moveq	#-1,d0
		cmp.w	splitV(a4),d0
		bne.w	.changed
		cmp.w	winV(a4),d0
		bne.w	.changed
		cmp.w	splitBlank(a4),d0
		bne.w	.changed
		tst.w	partLineNew(a4)
		bne.w	.changed
		cmpi.w	#$E7,partHideY(a4)
		bne.w	.changed
		move.w	splitScrX(a4),d1	; X: none, or the frame's
		cmp.w	d0,d1
		beq.s	.x_same
		cmp.b	ppuTX+1(a4),d1
		bne.w	.changed
.x_same:
		move.w	splitCtrlX(a4),d1	; nametable X: none, or the frame's
		cmp.w	d0,d1
		beq.s	.nt_same
		move.w	ppuTX(a4),d0
		lsr.w	#8,d0
		eor.w	d0,d1
		btst	#0,d1
		bne.w	.changed
.nt_same:
		move.b	splitChrBank+1(a4),d1	; the BG table (bit 7)
		move.b	ppuChrBank+1(a4),d0
		eor.b	d0,d1
		bmi.w	.changed
		move.l	mmc3RegsSplit(a4),d1	; CHR banks R0-R5
		cmp.l	mmc3Regs(a4),d1
		bne.w	.changed
		move.w	mmc3RegsSplit+4(a4),d1
		cmp.w	mmc3Regs+4(a4),d1
		bne.w	.changed
		movem.l	(sp)+,d0-d1
		move.w	sr,-(sp)
		move.w	#$2700,sr
		clr.w	splitShow(a4)		; (as for a frame with no IRQ:
		clr.w	splitWinNt(a4)		; ppuFrameStart)
		move.w	#$E7,sprHideY(a4)
		clr.w	splitKeyOk(a4)
		clr.w	partLine(a4)
		move.w	(sp)+,sr
		rts
.changed:
		movem.l	(sp)+,d0-d1
		cmpi.w	#$FFFF,splitV(a4)
		bne.s	.own
		cmpi.w	#$FFFF,winV(a4)
		beq.s	.own
		move.w	winLine(a4),irqLine(a4)
		move.w	winV(a4),splitV(a4)
		move.w	winCtrlX(a4),splitCtrlX(a4)
.own:
		bsr.w	splitWindow
		move.w	sr,-(sp)
		move.w	#$2700,sr
		movem.l	d0-d2,-(sp)
		move.w	partLineNew(a4),d0	; the strip (splitNext),
		move.l	partVsNew(a4),d1
		tst.w	splitWinNt(a4)		; or under the window, if it shows an
		beq.s	.strip			; earlier handler's rows or blank ones,
		tst.w	splitBlank(a4)		; the planes blank
		bpl.s	.planes
		cmpi.w	#$FFFF,winV(a4)
		beq.s	.own_rows
		move.w	winLine(a4),d2
		cmp.w	irqLine(a4),d2
		bne.s	.strip
		bra.s	.planes
.own_rows:					; (its own rows: blank under them too,
		tst.w	d0			; with no strip to show: The
		bne.s	.strip			; Flintstones' status bar's inside is
		bra.s	.planes_line		; the backdrop, and its level showed there)
.planes:
		tst.w	d0			; (that handler's strip, or none)
		beq.s	.planes_line
		move.w	irqLine(a4),d2
		subi.w	#9,d2			; (its line, as splitNext puts it)
		cmp.w	d0,d2
		bne.s	.strip
.planes_line:
		moveq	#$1F,d2
		and.w	splitShow(a4),d2	; the window's first row
		lsl.w	#3,d2
		subq.w	#1,d2			; (the line before it)
		ble.s	.strip
		move.w	d2,d0
		move.l	#$01000100,d1
.strip:
		move.w	d0,partLine(a4)
		move.l	d1,partVs(a4)
		movem.l	(sp)+,d0-d2
		move.w	(sp)+,sr
		rts

; The window and tile set. If nothing it reads changed since last time
; (splitKey: it's the same most frames), what it set then is still so:
; nothing to do.
splitWindow:
		move.w	sr,-(sp)
		move.w	#$2700,sr
		tst.w	splitKeyOk(a4)
		beq.w	.work
		movem.l	d0-d1/a5,-(sp)
		lea	splitKey(a4),a5		; (the order .done stores it in)
		move.b	splitChrBank+1(a4),d0	; the BG's banks: R0, R1 or R2-R5
		move.b	mmc3Select+1(a4),d1
		eor.b	d1,d0
		smi	d0
		ext.w	d0
		cmp.w	(a5)+,d0
		bne.s	.changed
		move.l	mmc3RegsSplit(a4),d1	; the handler's R0-R5
		cmp.l	(a5)+,d1
		bne.s	.changed
		move.w	mmc3RegsSplit+4(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.l	mmc3Regs+2(a4),d1	; the frame's for the sprites: R2-R5,
		tst.w	d0
		beq.s	.key_spr
		moveq	#0,d1			; or R0, R1
		move.w	mmc3Regs(a4),d1
.key_spr:
		cmp.l	(a5)+,d1
		bne.s	.changed
		move.w	irqLine(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.w	splitV(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.w	splitCtrlX(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.w	ppuSprWide(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.w	partHideY(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		move.w	splitBlank(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
		cmpi.w	#$FFFF,splitV(a4)	; (with no $2006: the frame's scroll)
		bne.s	.unchanged
		move.l	vdpScrlY(a4),d1
		cmp.l	(a5)+,d1
		bne.s	.changed
		move.w	ppuNTblBase(a4),d1
		cmp.w	(a5)+,d1
		bne.s	.changed
.unchanged:
		movem.l	(sp)+,d0-d1/a5
		move.w	(sp)+,sr
		rts
.changed:
		movem.l	(sp)+,d0-d1/a5
.work:
		movem.l	d0-d6/a5,-(sp)
	; the split's tile set: the BG pattern table's 4 KB under its banks,
	; R0 and R1 (2 KB each) if they're there (CHR mode, $8000 bit 7),
	; else R2-R5; the 1 KB parts that are new are DMAed in at VBlank
		lea	splitBank(a4),a5	; (mmc3RegsSplit right after it)
		move.w	splitChrBank(a4),d0	; BG table: $2000 bit 4 (bit 7 here)
		move.b	mmc3Select+1(a4),d1	; and the 2 KB banks' half: bit 7
		eor.b	d1,d0
		move.b	d0,d6			; (bit 7 set: the BG's are R2-R5)
		moveq	#0,d1			; slot (1 KB of the BG table)
.slot:
		moveq	#0,d2
		tst.b	d0
		bmi.s	.one_kb
		move.w	d1,d3			; R0, R1: 2 KB, even then odd
		lsr.w	#1,d3
		move.b	mmc3RegsSplit-splitBank(a5,d3.w),d2
		andi.b	#$FE,d2
		btst	#0,d1
		beq.s	.bank
		addq.b	#1,d2
		bra.s	.bank
.one_kb:
		move.b	mmc3RegsSplit-splitBank+2(a5,d1.w),d2	; R2-R5
.bank:
		andi.w	#chrBankMask,d2
		move.w	d1,d3
		add.w	d3,d3
		cmp.w	(a5,d3.w),d2
		beq.s	.same
		move.w	d2,(a5,d3.w)
		bsr.w	splitChrQueue
.same:
		addq.w	#1,d1
		cmpi.w	#4,d1
		bcs.s	.slot
	; the window: from the MD cell row of the line after the IRQ's on,
	; the nametable rows the handler's $2006 points at, or if it wrote
	; none (Super Mario Bros. 3 on its map), those the frame's vertical
	; scroll puts there; at its $2000's nametable X if it wrote one, and
	; X scroll 0 (as the handler's $2005 sets it); as many as fit
		move.w	irqLine(a4),d1		; the MD row (NES line - 8)
		subq.w	#7,d1
		bmi.w	.no_window
		lsr.w	#3,d1
		move.w	d1,d5			; (its NES line)
		lsl.w	#3,d5
		addq.w	#8,d5
		move.w	splitV(a4),d0
		cmpi.w	#$FFFF,d0
		bne.s	.v_set
		move.w	vdpScrlY(a4),d0		; no $2006: the frame's Y scroll (+8,
		moveq	#0,d3			; wrPPU_Scroll), nametable Y 0 if plane
		move.w	vdpScrlY+2(a4),d2	; A's is the lower
		cmp.w	d2,d0
		bls.s	.nt_y
		move.w	d2,d0
		move.w	#$800,d3
.nt_y:
		subq.w	#8,d0			; + the window's line
		add.w	d5,d0
		cmpi.w	#240,d0
		bcs.s	.row
		subi.w	#240,d0			; (into the other nametable)
		eori.w	#$800,d3
.row:
		move.w	d0,d2			; as a PPU address: fine Y (bits 14-12),
		andi.w	#7,d2
		ror.w	#4,d2
		lsl.w	#2,d0			; row * 32,
		andi.w	#$3E0,d0
		or.w	d2,d0
		or.w	d3,d0
		btst	#6,ppuNTblBase+1(a4)	; and the frame's nametable X
		beq.s	.v_set
		bset	#10,d0
.v_set:
		btst	#14,d0			; fine Y 4-7: from the next row on (the
		beq.s	.v_row			; window starts on a cell row)
		move.w	d0,d2
		andi.w	#$3E0,d2
		eor.w	d2,d0
		addi.w	#$20,d2
		cmpi.w	#30<<5,d2		; past the nametable's last row: the
		bne.s	.v_next			; other's first (and row 31's next is
		moveq	#0,d2			; 0, as on the NES)
		eori.w	#$800,d0
.v_next:
		andi.w	#$3E0,d2
		or.w	d2,d0
.v_row:
		move.w	splitCtrlX(a4),d2
		bmi.s	.nt_x
		bclr	#10,d0
		lsl.w	#8,d2
		lsl.w	#2,d2
		or.w	d2,d0
.nt_x:
		andi.w	#$0FE0,d0		; nametable, row; column 0
		ori.w	#$2000,d0
		moveq	#28,d2			; rows: to the screen's bottom (MD row 28)
		sub.w	d1,d2
		ble.w	.no_window
		move.w	d0,d3			; or the nametable's (row 30)
		lsr.w	#5,d3
		andi.w	#31,d3
		moveq	#30,d4
		sub.w	d3,d4
		ble.w	.no_window
		cmp.w	d4,d2
		bls.s	.rows
		move.w	d4,d2
.rows:
		moveq	#0,d4			; blank cells: none, or from the first
		move.w	splitBlank(a4),d3	; row all below the line where the
		bmi.s	.no_blank		; background was turned off (splitBlank)
		lsr.w	#3,d3			; to the screen's bottom
		cmpi.w	#28,d3
		bcc.s	.no_blank
		sub.w	d1,d3			; (the window's rows above it)
		bpl.s	.above
		moveq	#0,d3
.above:
		cmp.w	d3,d2
		bls.s	.fill
		move.w	d3,d2
.fill:
		moveq	#28,d4
		sub.w	d1,d4
		sub.w	d2,d4
		lsl.w	#5,d4
.no_blank:
		lsl.w	#5,d2			; nametable bytes
		move.w	d1,d3			; VRAM: row * 64
		lsl.w	#6,d3
		addi.w	#splitWinBase,d3
		ori.w	#$80,d1			; VDP $92: from row d1 down
		move.w	d1,splitShow(a4)
		cmp.w	splitWinNt(a4),d0	; drawn already?
		bne.s	.draw
		cmp.w	splitWinVram(a4),d3
		bne.s	.draw
		cmp.w	splitWinLen(a4),d2
		bne.s	.draw
		cmp.w	splitWinFill(a4),d4
		beq.s	.drawn
.draw:
		move.w	d0,splitWinNt(a4)
		move.w	d3,splitWinVram(a4)
		move.w	d2,splitWinLen(a4)
		move.w	d4,splitWinFill(a4)
		bsr.w	ppuWinRedraw
.drawn:
	; sprites from the window's line on: hidden if the handler switched
	; their tiles (Super Mario Bros. 3 in a level: to blank ones; on the
	; map it doesn't), with more than half of them below it
		lea	mmc3Regs+2(a4),a5	; the sprites' half: R2-R5,
		moveq	#4-1,d2
		tst.b	d6
		bpl.s	.spr_banks
		lea	mmc3Regs(a4),a5		; or R0, R1
		moveq	#2-1,d2
.spr_banks:
		move.b	(a5)+,d3
		cmp.b	mmc3RegsSplit-mmc3Regs-1(a5),d3
		dbne	d2,.spr_banks
		bne.s	.spr_hide
		move.w	#$E7,d5			; the same tiles: shown
		bra.s	.spr_set
.spr_hide:
		subq.w	#4,d5			; 8x8: 4 lines up
		tst.w	ppuSprWide(a4)
		beq.s	.spr_set
		subq.w	#4,d5			; 8x16: 8
.spr_set:
		cmpi.w	#$E7,d5
		bls.s	.spr_ok
		move.w	#$E7,d5
.spr_ok:
		cmp.w	partHideY(a4),d5	; (or from an IRQ before this one's
		bls.s	.spr_part		; line: splitNext)
		move.w	partHideY(a4),d5
.spr_part:
		move.w	splitBlank(a4),d3	; (or from where the background was
		bmi.s	.spr_shown		; turned off, the line after the
		subq.w	#3,d3			; handler's: more than half below it)
		tst.w	ppuSprWide(a4)
		beq.s	.spr_off
		subq.w	#4,d3
.spr_off:
		cmp.w	d5,d3
		bcc.s	.spr_shown
		move.w	d3,d5
.spr_shown:
		move.w	d5,sprHideY(a4)
.done:
		lea	splitKey(a4),a5		; what it read, for next time (in the
		move.b	splitChrBank+1(a4),d0	; order the start compares it in)
		move.b	mmc3Select+1(a4),d1
		eor.b	d1,d0
		smi	d0
		ext.w	d0
		move.w	d0,(a5)+
		move.l	mmc3RegsSplit(a4),(a5)+
		move.w	mmc3RegsSplit+4(a4),(a5)+
		tst.w	d0
		bne.s	.key_01
		move.l	mmc3Regs+2(a4),(a5)+
		bra.s	.key_rest
.key_01:
		clr.w	(a5)+
		move.w	mmc3Regs(a4),(a5)+
.key_rest:
		move.w	irqLine(a4),(a5)+
		move.w	splitV(a4),(a5)+
		move.w	splitCtrlX(a4),(a5)+
		move.w	ppuSprWide(a4),(a5)+
		move.w	partHideY(a4),(a5)+
		move.w	splitBlank(a4),(a5)+
		move.l	vdpScrlY(a4),(a5)+
		move.w	ppuNTblBase(a4),(a5)+
		move.w	#1,splitKeyOk(a4)
		movem.l	(sp)+,d0-d6/a5
		move.w	(sp)+,sr
		rts
.no_window:
		clr.w	splitShow(a4)		; (the handler didn't move the PPU)
		clr.w	splitWinNt(a4)
		move.w	partHideY(a4),sprHideY(a4)	; ($E7, or an IRQ's before this one)
		bra.s	.done

; ----------------------------------------------------------------
; The window's cells, from the copy of the nametables (a3): the
; split's tile set, the palettes from the attribute bytes
; ----------------------------------------------------------------

ppuWinRedraw:
		movem.l	d0-d6,-(sp)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		move.w	splitWinNt(a4),d0	; PPU address
		beq.w	.done
		move.w	splitWinLen(a4),d1	; bytes
		move.w	splitWinVram(a4),d2
		andi.w	#$3FFF,d2
		ori.w	#$4000,d2
		move.w	d2,4(a6)
		move.w	#splitWinBase>>14,4(a6)
		subq.w	#1,d1
		bmi.s	.fill			; (none: all blank)
.cell:
		move.w	d0,d2			; its attribute byte: nametable, $3C0,
		andi.w	#$2C00,d2		; row / 4 * 8, column / 4
		ori.w	#$3C0,d2
		move.w	d0,d3
		lsr.w	#4,d3
		andi.w	#$38,d3
		or.w	d3,d2
		move.w	d0,d3
		lsr.w	#2,d3
		andi.w	#7,d3
		or.w	d3,d2
		moveq	#0,d4
		move.b	(a3,d2.w),d4
		move.w	d0,d3			; its 2 bits: row bit 1 -> 4, column
		lsr.w	#4,d3			; bit 1 -> 2
		andi.w	#4,d3
		move.w	d0,d5
		andi.w	#2,d5
		or.w	d5,d3
		lsr.w	d3,d4
		andi.w	#3,d4
		ror.w	#3,d4			; palette, high priority
		ori.w	#$8000,d4
		moveq	#0,d5
		move.b	(a3,d0.w),d5		; and the tile, in the split's set
		addi.w	#splitTiles,d5
		or.w	d4,d5
		move.w	d5,(a6)
		addq.w	#1,d0
		dbf	d1,.cell
.fill:
		move.w	splitWinFill(a4),d1	; then blank ones (splitBlank: the
		beq.s	.done			; planes are blank there too, splitDone)
		subq.w	#1,d1
.blank:
		move.w	#$300,(a6)
		dbf	d1,.blank
.done:
		move.w	(sp)+,sr
		movem.l	(sp)+,d0-d6
		rts

; An attribute byte (d7.w, its PPU address) changed: the window again,
; if it covers some of its cells
ppuWinAttr:
		movem.l	d0/d5-d6,-(sp)
		move.w	splitWinNt(a4),d6
		beq.s	.done
		move.w	d7,d5			; its nametable, or the mirrored one
		andi.w	#$2C00,d5
		move.w	d6,d0
		andi.w	#$2C00,d0
		cmp.w	d0,d5
		beq.s	.rows
		eor.w	d0,d5
		cmp.w	ppuNtXor(a4),d5
		bne.s	.done
.rows:
		move.w	d7,d5			; its rows (4 from row/4 * 4) against
		andi.w	#$38,d5			; the window's
		lsr.w	#1,d5			; first row
		move.w	d6,d0
		lsr.w	#5,d0
		andi.w	#31,d0
		addq.w	#3,d5			; its last below the window's first?
		cmp.w	d0,d5
		bcs.s	.done
		subq.w	#3,d5
		move.w	splitWinLen(a4),d6	; its first past the window's last?
		lsr.w	#5,d6
		add.w	d6,d0
		cmp.w	d0,d5
		bcc.s	.done
		bsr.w	ppuWinRedraw
.done:
		movem.l	(sp)+,d0/d5-d6
		rts

; ----------------------------------------------------------------
; A 1 KB part of the split's tile set into the DMA queue (chrDma at
; VBlank): its CHR-ROM bank's BG tiles (CHR_MD), 2 KB
;
; d1.w - the part (0-3), d2.w - the bank
; ----------------------------------------------------------------

splitChrQueue:
		movem.l	d1-d5/a5,-(sp)
		lea	(RAM_Fami_ChrDma).l,a5	; (the entry: as chrUpdate's)
		adda.w	chrDmaTail(a4),a5
		move.l	#$93009404,(a5)+	; $400 words,
		moveq	#0,d5			; from CHR_MD + bank * 2 KB
		move.w	d2,d5
		moveq	#10,d3
		lsl.l	d3,d5			; (in words)
		addi.l	#CHR_MD/2,d5
		move.l	#$97009600,(a5)
		move.w	#$9500,4(a5)
		movep.w	d5,3(a5)		; bits 15-8 to $96, 7-0 to $95
		swap	d5
		move.b	d5,1(a5)		; 23-16 to $97
		addq.w	#6,a5
		lsl.w	#8,d1			; to splitTiles + part * 64 tiles
		lsl.w	#3,d1
		addi.w	#splitTiles*32,d1
		move.w	d1,d3
		andi.w	#$3FFF,d3
		ori.w	#$4000,d3
		move.w	d3,(a5)+
		rol.w	#2,d1
		andi.w	#3,d1
		ori.w	#$80,d1
		move.w	d1,(a5)+
		move.w	#$400,(a5)
		move.w	chrDmaTail(a4),d5
		addi.w	#16,d5
		andi.w	#$7FF,d5
		cmp.w	chrDmaHead(a4),d5
		bne.s	.room
		bsr.w	chrFlush		; full: copy the others now
.room:
		move.w	d5,chrDmaTail(a4)
		movem.l	(sp)+,d1-d5/a5
		rts

; ----------------------------------------------------------------
; VBlank (MD_Vint): the window on or off
; ----------------------------------------------------------------

splitVblank:
		move.w	splitShow(a4),d0
		cmp.w	splitShown(a4),d0
		beq.s	.done
		move.w	d0,splitShown(a4)
		ori.w	#$9200,d0
		move.w	d0,4(a6)
.done:
		rts
		endif
