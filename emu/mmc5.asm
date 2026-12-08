; ====================================================================
; ----------------------------------------------------------------
; MMC5's screen (MMC5: Castlevania III)
;
; MMC5 maps each of the four nametables ($5105, 2 bits each) to a page
; of the PPU's own nametable RAM (0, 1: RAM_Fami_Ciram), to its ExRAM
; (2) or to fill mode (3: $5106's tile, $5107's palette everywhere),
; and a game changes that, and its 1 KB CHR banks, in its scanline
; IRQ's handler, partway down the screen: Castlevania III's status bar
; is ExRAM with the status bar's BG banks, and the level below it the
; PPU's pages with the level's.
;
; A NES's vertical position goes on down the screen whatever the IRQ
; handler writes (only the X scroll and nametable X take effect
; there, as splits: mmc5SplitLine), so each MD plane cell shows one
; nametable cell: rows above the IRQ's row as the frame had them when
; the IRQ came (mmc5ShowTop's pages, the BG set at tile $340 with
; those banks), and the rows from it on as the frame ends
; (mmc5ShowBot, the BG set at tile 0). The cells are drawn from the
; pages themselves (mmc5Cell), not from the copy in a3, which holds
; the bytes as written through $2007 (for reads).
;
; Banks and pages change on the screen once a game frame, as it ends
; (mmc5Commit, from doVint): Castlevania III sets the status bar's in
; its NMI handler and the level's in its IRQ handler, every frame.
; ----------------------------------------------------------------

; The pages' bytes as written (2 KB: page 0, page 1)
RAM_Fami_Ciram	equ RAM_Fami_Mmc5+$800

; ----------------------------------------------------------------
; A $2007 write to a nametable ($2000-$3EFF), d4 its address, d7 the
; byte (from wrPPU_Data and wrPPU_DataNt): into the page the
; nametable is mapped to now, and onto the cells that show it
; ----------------------------------------------------------------

mmc5NtWrite:
		andi.w	#$2FFF,d4
		move.b	d7,(a3,d4.w)		; (for reads)
		movem.l	d0-d1,-(sp)
		move.w	d4,d0			; its nametable
		rol.w	#6,d0
		andi.w	#3,d0
		move.w	mmc5NtMap(a4),d1
		add.w	d0,d0
		lsr.w	d0,d1
		andi.w	#3,d1			; its page
		move.w	d4,d0
		andi.w	#$3FF,d0
		exg	d0,d1			; d0: the page, d1: where in it
		cmpi.w	#3,d0
		beq.s	.done			; (fill mode: nothing to write)
		lea	(RAM_Fami_ExRam).l,a5
		cmpi.w	#2,d0
		beq.s	.page
		lea	(RAM_Fami_Ciram).l,a5
		tst.w	d0
		beq.s	.page
		lea	$400(a5),a5
.page:
		move.b	d7,(a5,d1.w)
		bsr.s	mmc5ShowByte
.done:
		movem.l	(sp)+,d0-d1
		moveq	#0,d7
		emuNext

; ----------------------------------------------------------------
; The cells that show byte d1.w ($000-$3FF) of page d0.w (0-2), as
; the screen has the pages: drawn again. All four nametables' rows
; with the pages the frame ended with (mmc5ShowBot), and the rows
; above the IRQ's line shown (mmc5TopR0-mmc5TopR1, of nametables
; mmc5TopNt and the next, and on from their last row into the two
; below) with those it had then (mmc5ShowTop).
; ----------------------------------------------------------------

mmc5ShowByte:
		movem.l	d0-d7,-(sp)
		move.w	d0,d7			; d7: the page
		move.w	d1,d6			; d6: where in it
		moveq	#3,d0			; d0: each nametable
.nametable:
		move.w	mmc5TopR1(a4),d3	; the rows above the IRQ's line
		cmp.w	mmc5TopR0(a4),d3
		blt.s	.no_top
		move.w	mmc5ShowTop(a4),d3
		move.w	d0,d4
		add.w	d4,d4
		lsr.w	d4,d3
		andi.w	#3,d3
		cmp.w	d7,d3
		bne.s	.no_top
		moveq	#1,d4			; (d4 - 1: its rows' first in the
		move.w	d0,d3			; rows above the line, 0 or 30)
		andi.w	#2,d3
		cmp.w	mmc5TopNt(a4),d3
		beq.s	.top_first
		moveq	#1+30,d4
		bchg	#1,d0			; (mmc5Cell: as rows 30 on of the
		bsr.s	.region			; nametables above)
		bchg	#1,d0
		bra.s	.no_top
.top_first:
		bsr.s	.region
.no_top:
		move.w	mmc5ShowBot(a4),d3	; and all of them
		move.w	d0,d4
		add.w	d4,d4
		lsr.w	d4,d3
		andi.w	#3,d3
		cmp.w	d7,d3
		bne.s	.no_bot
		moveq	#0,d4
		bsr.s	.region
.no_bot:
		dbf	d0,.nametable
		movem.l	(sp)+,d0-d7
		rts

; nametable d0's cells for byte d6, above the IRQ's line (d4 1 or 31:
; its rows from 0 or 30 there) or all of them (d4 0)
.region:
		cmpi.w	#$3C0,d6
		bcc.s	.attribute
		move.w	d6,d1			; a tile: its row and column
		lsr.w	#5,d1
		move.w	d6,d2
		andi.w	#31,d2
		bra.s	.cell
.attribute:
		move.w	d6,d1			; an attribute byte: its 4 x 4 cells
		subi.w	#$3C0,d1
		move.w	d1,d2
		lsr.w	#3,d1
		lsl.w	#2,d1			; first row
		andi.w	#7,d2
		lsl.w	#2,d2			; first column
		moveq	#4-1,d5
.attr_row:
		moveq	#4-1,d3
.attr_col:
		bsr.s	.cell
		addq.w	#1,d2
		dbf	d3,.attr_col
		subq.w	#4,d2
		addq.w	#1,d1
		dbf	d5,.attr_row
		rts
; cell d1, d2 of nametable d0, if it's in the region
.cell:
		cmpi.w	#30,d1
		bcc.s	.out
		tst.w	d4
		beq.w	mmc5Cell
		move.w	d1,-(sp)
		add.w	d4,d1
		subq.w	#1,d1
		cmp.w	mmc5TopR0(a4),d1
		blt.s	.not_top
		cmp.w	mmc5TopR1(a4),d1
		bgt.s	.not_top
		bset	#8,d0
		bsr.s	mmc5Cell
		bclr	#8,d0
.not_top:
		move.w	(sp)+,d1
.out:
		rts

; ----------------------------------------------------------------
; One MD plane cell: nametable d0.w (0-3), row d1.w (0-29), column
; d2.w (0-31). Plane A has nametables 0 and 1 side by side, B 2 and 3,
; as ppuRedrawPlanes draws them, with the pages the frame ended with
; (mmc5ShowBot) and the BG set at tile 0. With bit 8 of d0, a row
; above the IRQ's line instead, d1 counted from row 0 of nametable d0
; (0-59: from 30 on, the nametable below's): in plane A from row 32 on
; (row 32 the first, mmc5TopR0), with the pages then (mmc5ShowTop) and
; the BG set at tile $340. Keeps d0-d2.
; ----------------------------------------------------------------

mmc5Cell:
		movem.l	d0-d7/a5,-(sp)
		move.w	mmc5ShowBot(a4),d3
		moveq	#0,d7			; d7: the BG set's first tile
		btst	#8,d0
		beq.s	.below
		move.w	d1,d4			; above the line: its plane A row
		sub.w	mmc5TopR0(a4),d4	; (32 on, into d0's bits 9-14)
		addi.w	#32,d4
		lsl.w	#8,d4
		add.w	d4,d4
		andi.w	#$1FF,d0
		or.w	d4,d0
		cmp.w	mmc5TopBlk(a4),d1	; (blank from mmc5TopBlk: tile $300)
		bcs.s	.not_blank
		move.w	#$300,d5
		bra.w	.cell
.not_blank:
		cmpi.w	#30,d1			; its nametable and row
		bcs.s	.top_nt
		subi.w	#30,d1
		bchg	#1,d0
.top_nt:
		move.w	mmc5ShowTop(a4),d3
		move.w	#$340,d7
.below:
		move.w	d0,d4			; the page
		andi.w	#3,d4
		add.w	d4,d4
		lsr.w	d4,d3
		andi.w	#3,d3
		cmpi.w	#3,d3
		beq.s	.fill
		lea	(RAM_Fami_ExRam).l,a5
		cmpi.w	#2,d3
		beq.s	.page
		lea	(RAM_Fami_Ciram).l,a5
		tst.w	d3
		beq.s	.page
		lea	$400(a5),a5
.page:
		move.w	d1,d4			; the tile
		lsl.w	#5,d4
		add.w	d2,d4
		moveq	#0,d5
		move.b	(a5,d4.w),d5
		move.w	d1,d4			; its attribute byte
		lsr.w	#2,d4
		lsl.w	#3,d4
		move.w	d2,d6
		lsr.w	#2,d6
		add.w	d6,d4
		moveq	#0,d6
		lea	$3C0(a5),a5
		move.b	(a5,d4.w),d6
		move.w	d1,d4			; its 2 bits: row bit 1 -> 4, column
		andi.w	#2,d4			; bit 1 -> 2
		add.w	d4,d4
		move.w	d2,d3
		andi.w	#2,d3
		add.w	d3,d4
		lsr.w	d4,d6
		andi.w	#3,d6
		bra.s	.word
.fill:
		move.w	mmc5FillTile(a4),d5
		andi.w	#$FF,d5
		move.w	mmc5FillAttr(a4),d6
		andi.w	#3,d6
.word:
		add.w	d7,d5			; the MD cell: priority, palette, tile
		ror.w	#3,d6
		or.w	d6,d5
		ori.w	#$8000,d5
.cell:
		move.w	d1,d4			; its VRAM: row * 128, + $40 for 1 and
		lsl.w	#7,d4			; 3, plane A or B, + column * 2
		move.w	d2,d6
		add.w	d6,d6
		add.w	d6,d4
		btst	#0,d0
		beq.s	.left
		addi.w	#$40,d4
.left:
		addi.w	#$C000,d4
		btst	#8,d0
		bne.s	.top			; (above the line: plane A, row 32 on)
		btst	#1,d0
		beq.s	.plane_a
		addi.w	#$2000,d4
		bra.s	.plane_a
.top:
		andi.w	#$C07F,d4		; (its row from d0)
		move.w	d0,d6
		lsr.w	#2,d6
		andi.w	#$1F80,d6
		add.w	d6,d4
.plane_a:
		moveq	#0,d6			; -> VDP command
		move.w	d4,d6
		lsl.l	#2,d6
		lsr.w	#2,d6
		swap	d6
		ori.l	#$40000000,d6
		move.w	sr,-(sp)
		move.w	#$2700,sr
		move.w	#$8F02,4(a6)
		move.l	d6,4(a6)
		move.w	d5,(a6)
		move.w	(sp)+,sr
		movem.l	(sp)+,d0-d7/a5
		rts

; ----------------------------------------------------------------
; Both planes drawn again: all four nametables, and the rows above the
; IRQ's line shown (mmc5Cell)
; ----------------------------------------------------------------

mmc5Redraw:
		movem.l	d0-d2,-(sp)
		moveq	#3,d0
.nametable:
		moveq	#0,d1
.row:
		moveq	#0,d2
.column:
		bsr.w	mmc5Cell
		addq.w	#1,d2
		cmpi.w	#32,d2
		bne.s	.column
		addq.w	#1,d1
		cmpi.w	#30,d1
		bne.s	.row
		dbf	d0,.nametable
		movem.l	(sp)+,d0-d2

; and only the rows above the line
mmc5RedrawTop:
		movem.l	d0-d2,-(sp)
		move.w	mmc5TopR0(a4),d1
		cmp.w	mmc5TopR1(a4),d1
		bgt.s	.done
		move.w	mmc5TopNt(a4),d0
		ori.w	#$100,d0
.top_row:
		moveq	#0,d2
.top_col:
		bsr.w	mmc5Cell
		bchg	#0,d0			; (nametables 0 and 1, or 2 and 3)
		bsr.w	mmc5Cell
		bchg	#0,d0
		addq.w	#1,d2
		cmpi.w	#32,d2
		bne.s	.top_col
		addq.w	#1,d1
		cmp.w	mmc5TopR1(a4),d1
		ble.s	.top_row
.done:
		movem.l	(sp)+,d0-d2
		rts

; ----------------------------------------------------------------
; MMC5's IRQ handler wrote $2006's second byte (wrPPU_Addr,
; wrPPU_AddrPair): the Y it points the PPU at, from the IRQ's line on
; (mmc5LvY; a NES's scroll Y doesn't change in the frame, its $2006
; address does). Castlevania III's handler points it at the level's
; rows below its status bar, from the line of the IRQ it's written in
; (mmc5LvAt: in 1-02's stained glass room, the third of four a frame).
; The first one a frame.
; ----------------------------------------------------------------

mmc5Addr:
		tst.w	mmc5LvY(a4)
		bpl.s	.taken
		move.w	mmc5IrqAt(a4),mmc5LvAt(a4)
		movem.l	d4-d5,-(sp)
		move.w	ppuAddrBase(a4),d4
		move.w	d4,d5			; coarse Y * 8
		lsr.w	#2,d5
		andi.w	#$F8,d5
		rol.w	#4,d4			; + fine Y (bits 12-14)
		andi.w	#7,d4
		add.w	d4,d5
		btst	#3,ppuAddrBase(a4)	; + 240 for nametable Y 1 (bit 11)
		beq.s	.nt_y0
		addi.w	#240,d5
.nt_y0:
		move.w	d5,mmc5LvY(a4)
		movem.l	(sp)+,d4-d5
.taken:
		rts

; The lines from its IRQ's to where its handler's bank and scroll writes
; show on a NES: Castlevania III's switch the banks in the line after the
; IRQ's, too late for the PPU's fetches for that line and the next, which
; show the rows above in the banks above (black under its status bar)
MMC5_LATE	equ 2

; ----------------------------------------------------------------
; MMC5's IRQ is taken (mmc5IrqCheck): the frame as it is now is what
; the rows above the IRQ's show (mmc5Commit), once a frame
; ----------------------------------------------------------------

mmc5IrqSnap:
		move.w	mmc5IrqLine(a4),mmc5IrqAt(a4)	; (each one's line: mmc5Addr)
		tst.w	mmc5IrqTook(a4)
		bne.s	.taken
		move.w	mmc5IrqLine(a4),d5
		bne.s	.line
		moveq	#1,d5
.line:
		move.w	d5,mmc5IrqTook(a4)
		move.w	#-1,mmc5LvY(a4)		; (its handler's $2006: mmc5Addr)
		clr.w	mmc5Irq2At(a4)
		clr.w	mmc5BgAt(a4)
		move.w	mmc5NtMap(a4),mmc5TopMap(a4)
		rts
.taken:
		tst.w	mmc5Irq2At(a4)		; (the next one's line)
		bne.s	.later
		move.w	mmc5IrqLine(a4),mmc5Irq2At(a4)
.later:
		rts

; ----------------------------------------------------------------
; A game frame ended (doVint, right after ppuFrameStart): its banks and
; pages onto the screen. The sprites' and BG's banks as the frame left
; them, and, if its IRQ came, the BG's for the rows above the IRQ's
; line as written outside its handler (the set at tile $340), with the
; pages as the IRQ came; the BG's from the line on with its handler's
; writes over those (mmc5WrChr). The planes are drawn again where the
; pages or that line changed. If the IRQ is on but didn't come (the
; game's CPU didn't get to its line before this VBlank), the screen
; stays as it was.
; ----------------------------------------------------------------

mmc5Commit:
		movem.l	d0-d7/a0-a3/a5,-(sp)
		movea.l	a3,a2			; (chrUpdate's a3: the PPU buffer)
		moveq	#0,d0			; the sprites' banks (chrDest 1)
		move.w	#1,chrDest(a4)
.sprites:
		lea	mmc5ChrRegs(a4),a5
		lea	mmc5ShownChr(a4),a3
		bsr.w	.bank
		addq.w	#1,d0
		cmpi.w	#8,d0
		bne.s	.sprites
		move.w	mmc5IrqTook(a4),d1	; d1: the IRQ's line (0: none)
		beq.s	.bg_none
		tst.w	mmc5IrqLeft(a4)		; but if one of its handlers set another
		beq.s	.bg_irq			; for a line of this frame that didn't
		move.w	mmc5IrqLine(a4),d4	; come (Castlevania III's 1-02 sets
		beq.s	.bg_irq			; three, the game's CPU here slower),
		cmpi.w	#240,d4			; as if none had (on a NES they come
		bcc.s	.bg_irq			; every frame)
		clr.w	mmc5IrqTook(a4)
		moveq	#0,d1
.bg_none:
		tst.w	mmc5IrqOn(a4)		; (on, but it didn't come: the BG's
		beq.s	.bg_merge		; banks as they were)
		tst.w	mmc5IrqLine(a4)
		bne.s	.bg_done
		bra.s	.bg_merge
.bg_irq:
		move.l	mmc5ChrRegs+8(a4),mmc5TopChr(a4)	; (above the line)
.bg_merge:
		move.w	mmc5IrqBgMask(a4),d4	; the handler's over them
		beq.s	.bg_merged
		clr.w	mmc5IrqBgMask(a4)
		lea	mmc5IrqBg(a4),a3
		lea	mmc5ChrRegs+8(a4),a5
		moveq	#3,d5
.bg_merge_kb:
		btst	d5,d4
		beq.s	.bg_merge_next
		move.b	(a3,d5.w),(a5,d5.w)
.bg_merge_next:
		dbf	d5,.bg_merge_kb
.bg_merged:
		move.w	#-1,chrDest(a4)		; the BG's (chrDest -1)
.bg:
		lea	mmc5ChrRegs(a4),a5
		lea	mmc5ShownChr(a4),a3
		bsr.w	.bank
		addq.w	#1,d0
		cmpi.w	#12,d0
		bne.s	.bg
.bg_done:
		move.w	mmc5NtMap(a4),d2	; d2: the pages, d3: above the line
		move.w	d2,d3
		moveq	#0,d6			; d6: the rows above it shown (none)
		moveq	#-1,d7
		tst.w	d1
		bne.s	.irq
		tst.w	mmc5IrqOn(a4)		; it's on, but the game's CPU didn't
		beq.s	.split_off		; get to it before this VBlank: the
		tst.w	mmc5IrqLine(a4)		; screen as it was (a NES takes it
		beq.s	.split_off		; every frame, the game lagging or not)
		move.w	mmc5ShowTop(a4),d3
		move.w	mmc5TopR0(a4),d6
		move.w	mmc5TopR1(a4),d7
		move.w	mmc5TopNt(a4),mmc5TopNtNew(a4)
		move.w	mmc5TopBlk(a4),mmc5TopBlkNew(a4)
		bra.w	.no_irq
.split_off:
		move.w	mmc5TopBlk(a4),mmc5TopBlkNew(a4)
		clr.w	mmc5VsOn(a4)
		clr.w	mmc5HintLine(a4)
		bra.w	.no_irq
.irq:
		clr.w	mmc5IrqTook(a4)
		clr.w	mmc5BlkLine(a4)
		tst.w	mmc5LvY(a4)		; its handler's $2006 in a later IRQ
		bmi.s	.at_first		; (Castlevania III's 1-02, the third of
		move.w	mmc5LvAt(a4),d0		; four): the split there, or at a later
		cmp.w	mmc5BgAt(a4),d0		; one that sets the BG's banks (the
		bcc.s	.lv_at			; fourth), the rows above it the first
		move.w	mmc5BgAt(a4),d0		; one's, but blank from the next one's
.lv_at:						; line (the second, where it shows
		cmp.w	d1,d0			; another page)
		bls.s	.at_first
		move.w	mmc5Irq2At(a4),d5
		beq.s	.no_blank
		cmp.w	d0,d5
		bcc.s	.no_blank
		move.w	d5,mmc5BlkLine(a4)
.no_blank:
		move.w	d0,d1
.at_first:
		move.w	mmc5TopMap(a4),d3
		move.w	#-2,chrDest(a4)		; the BG's then (chrDest -2)
		moveq	#0,d0
.top:
		lea	mmc5TopChr(a4),a5
		lea	mmc5ShownTop(a4),a3
		bsr.w	.bank_top
		addq.w	#1,d0
		cmpi.w	#4,d0
		bne.s	.top
	; Above the line, the frame's Y (vdpScrlY: the plane with the lower
	; is its nametable Y's, ppuNTblBase): its rows in plane A from row 32
	; (mmc5Cell), plane B's blank there. From the line on, the planes as
	; the frame's Y would have them there, or as its handler's $2006
	; points the PPU (mmc5LvY), from the line interrupt (MD_Hint).
		move.w	vdpScrlY(a4),d4		; d4: Y + 8, d5: its nametables
		moveq	#0,d5
		move.w	vdpScrlY+2(a4),d0
		cmp.w	d4,d0
		bcc.s	.top_nt
		move.w	d0,d4
		moveq	#2,d5
.top_nt:
		move.w	d5,mmc5TopNtNew(a4)
		move.w	d4,d6			; the rows: from Y's
		subq.w	#8,d6
		moveq	#-1,d5			; (blank from the row of the line from
		move.w	mmc5BlkLine(a4),d0	; which they are, and the handler's
		beq.s	.blank_set		; two: MMC5_LATE)
		add.w	d6,d0
		addq.w	#MMC5_LATE,d0
		cmpi.w	#240,d0
		bcs.s	.blank_y0
		subi.w	#240,d0
		lsr.w	#3,d0
		addi.w	#30,d0
		bra.s	.blank_row
.blank_y0:
		lsr.w	#3,d0
.blank_row:
		move.w	d0,d5
.blank_set:
		move.w	d5,mmc5TopBlkNew(a4)
		move.w	d6,d7			; to the line's, and the handler's two
		add.w	d1,d7			; (MMC5_LATE), on into the nametables
		addi.w	#MMC5_LATE-1,d7		; below from row 30 (mmc5Cell)
		cmpi.w	#240,d7
		bcs.s	.rows_y0
		subi.w	#240,d7
		lsr.w	#3,d7
		addi.w	#30,d7
		bra.s	.rows_y1
.rows_y0:
		lsr.w	#3,d7
.rows_y1:
		move.w	d6,d0			; their scroll: Y's fine Y, + 8, in
		andi.w	#7,d0			; plane A from row 32
		addi.w	#256+8,d0
		move.w	d0,mmc5VsTop(a4)
		move.w	d0,mmc5VsTop+2(a4)
		lsr.w	#3,d6
		move.w	d6,d0			; (32 rows at most there)
		addi.w	#31,d0
		cmp.w	d0,d7
		ble.s	.rows_ok
		move.w	d0,d7
.rows_ok:
		move.l	vdpScrlY(a4),mmc5VsLv(a4)	; from the line: the frame's Y
		move.w	mmc5LvY(a4),d0
		bmi.s	.lv_done
		cmpi.w	#240,d0			; or the Y the line shows: in its
		bcs.s	.lv_nt			; nametable Y's plane (as one of the
		subi.w	#240,d0			; frame's, the other's 240 lines on)
.lv_nt:
		sub.w	mmc5LvAt(a4),d0		; less the line, as a scroll from the
		addq.w	#8-(MMC5_LATE-1),d0	; top (the $2006 write moves the PPU
		cmpi.w	#240,mmc5LvY(a4)	; in the line it's written in,
		bcc.s	.lv_nt1			; MMC5_LATE - 1, and it steps Y at
		move.w	d0,mmc5VsLv(a4)		; that line's end)
		addi.w	#$110,d0		; (nametable Y 0: plane A's)
		move.w	d0,mmc5VsLv+2(a4)
		bra.s	.lv_done
.lv_nt1:
		move.w	d0,mmc5VsLv+2(a4)	; (nametable Y 1: plane B's)
		addi.w	#$110,d0
		move.w	d0,mmc5VsLv(a4)
.lv_done:
		move.w	#1,mmc5VsOn(a4)
		move.w	d1,d0			; the line interrupt: on the MD line
		subi.w	#8+1-MMC5_LATE,d0	; before the line's (NES line - 8)
		bgt.s	.hint
		move.l	mmc5VsLv(a4),mmc5VsTop(a4)	; (the line is above the MD's
		moveq	#0,d0				; screen: no rows above it)
		moveq	#0,d6
		moveq	#-1,d7
.hint:
		move.w	d0,mmc5HintLine(a4)
.no_irq:
		move.w	#-1,mmc5LvY(a4)
		clr.w	chrDest(a4)
		movea.l	a2,a3
		cmp.w	mmc5ShowBot(a4),d2	; the screen's pages and rows: drawn
		bne.s	.redraw			; again if they changed
		cmp.w	mmc5TopR1(a4),d7
		bne.s	.redraw
		cmp.w	mmc5TopR0(a4),d6
		bne.s	.redraw
		cmp.w	d6,d7
		blt.s	.done
		cmp.w	mmc5ShowTop(a4),d3
		bne.s	.redraw
		move.w	mmc5TopNtNew(a4),d0
		cmp.w	mmc5TopNt(a4),d0
		bne.s	.redraw
		move.w	mmc5TopBlkNew(a4),d0
		cmp.w	mmc5TopBlk(a4),d0
		beq.s	.done
.redraw:
		move.w	d3,mmc5ShowTop(a4)
		move.w	mmc5TopBlkNew(a4),mmc5TopBlk(a4)
		move.w	d6,mmc5TopR0(a4)
		move.w	d7,mmc5TopR1(a4)
		move.w	mmc5TopNtNew(a4),mmc5TopNt(a4)
		cmp.w	mmc5ShowBot(a4),d2
		beq.s	.redraw_top
		move.w	d2,mmc5ShowBot(a4)
		bsr.w	mmc5Redraw
		bra.s	.done
.redraw_top:
		bsr.w	mmc5RedrawTop		; (the rest as it was)
.done:
		movem.l	(sp)+,d0-d7/a0-a3/a5
		rts

; register d0 (a5: the registers, a3: the banks shown, both by d0):
; its bank to its tile set if it's another one (chrUpdate, chrDest
; set): the sprites' 1 KB d0 (0-7), the BG's d0-8 (8-11), or for the
; BG set then (.bank_top), d0 (0-3)
.bank:
		move.w	d0,d4			; (the BG's: their own 1 KB, 0-3)
		cmpi.w	#8,d4
		bcs.s	.bank_go
		subq.w	#8,d4
		bra.s	.bank_go
.bank_top:
		move.w	d0,d4
.bank_go:
		move.b	(a5,d0.w),d7
		cmp.b	(a3,d0.w),d7
		beq.s	.same
		move.b	d7,(a3,d0.w)
		moveq	#0,d5
		move.b	d7,d5
		andi.w	#chrBankMask,d5
		lsl.l	#8,d5			; * 1 KB
		lsl.l	#2,d5
		movea.l	emuChrRom(a4),a0
		adda.l	d5,a0
		lsl.w	#8,d4			; where: * 1 KB
		lsl.w	#2,d4
		move.w	#$400,d6
		exg	a2,a3			; (chrUpdate: a3 the PPU buffer)
		bsr.w	chrUpdate
		exg	a2,a3
.same:
		rts

; IDs no tile has (chrUpdate: a 1 KB with no bank yet)
chrNoIds:
		rept 64
		dc.w $FFFF
		endm
