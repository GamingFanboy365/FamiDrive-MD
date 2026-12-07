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
; the screen has the pages (mmc5ShowTop, mmc5ShowBot, mmc5ShowR):
; drawn again
; ----------------------------------------------------------------

mmc5ShowByte:
		movem.l	d0-d7,-(sp)
		move.w	d0,d7			; d7: the page
		move.w	d1,d6			; d6: where in it
		moveq	#3,d0			; d0: each nametable
.nametable:
		tst.w	mmc5ShowR(a4)		; the rows above the IRQ's
		beq.s	.no_top
		move.w	mmc5ShowTop(a4),d3
		move.w	d0,d4
		add.w	d4,d4
		lsr.w	d4,d3
		andi.w	#3,d3
		cmp.w	d7,d3
		bne.s	.no_top
		moveq	#1,d4
		bsr.s	.region
.no_top:
		move.w	mmc5ShowBot(a4),d3	; and from it on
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

; nametable d0's cells for byte d6, in the rows above the IRQ's (d4 1)
; or from it on (d4 0)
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
		cmp.w	mmc5ShowR(a4),d1
		bcs.s	.above
		tst.w	d4
		bne.s	.out
		bra.w	mmc5Cell
.above:
		tst.w	d4
		bne.w	mmc5Cell
.out:
		rts

; ----------------------------------------------------------------
; One MD plane cell: nametable d0.w (0-3), row d1.w (0-29), column
; d2.w (0-31), from the page the screen shows there (mmc5ShowTop above
; row mmc5ShowR, with the BG set at tile $340; mmc5ShowBot from it on,
; with the set at tile 0). Plane A has nametables 0 and 1 side by side,
; B 2 and 3, as ppuRedrawPlanes draws them. Keeps d0-d2.
; ----------------------------------------------------------------

mmc5Cell:
		movem.l	d3-d7/a5,-(sp)
		move.w	mmc5ShowBot(a4),d3
		moveq	#0,d7			; d7: the BG set's first tile
		cmp.w	mmc5ShowR(a4),d1
		bcc.s	.below
		move.w	mmc5ShowTop(a4),d3
		move.w	#$340,d7
.below:
		move.w	d0,d4			; the page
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
		btst	#1,d0
		beq.s	.plane_a
		addi.w	#$2000,d4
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
		movem.l	(sp)+,d3-d7/a5
		rts

; ----------------------------------------------------------------
; Both planes drawn again, all four nametables (mmc5Cell)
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
		rts

; ----------------------------------------------------------------
; MMC5's IRQ is taken (mmc5IrqCheck): the frame as it is now is what
; the rows above the IRQ's show (mmc5Commit), once a frame
; ----------------------------------------------------------------

mmc5IrqSnap:
		tst.w	mmc5IrqTook(a4)
		bne.s	.taken
		move.w	mmc5IrqLine(a4),d5
		bne.s	.line
		moveq	#1,d5
.line:
		move.w	d5,mmc5IrqTook(a4)
		move.w	mmc5NtMap(a4),mmc5TopMap(a4)
		move.l	mmc5ChrRegs+8(a4),mmc5TopChr(a4)
.taken:
		rts

; ----------------------------------------------------------------
; A game frame ended (doVint, right after ppuFrameStart): its banks and
; pages onto the screen. The sprites' and BG's banks as the frame left
; them, and, if its IRQ came, the BG's for the rows above the IRQ's
; line as they were then (the set at tile $340), with the pages then;
; the planes are drawn again where the pages or that line changed.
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
		move.w	#-1,chrDest(a4)		; the BG's (chrDest -1)
.bg:
		lea	mmc5ChrRegs(a4),a5
		lea	mmc5ShownChr(a4),a3
		bsr.w	.bank
		addq.w	#1,d0
		cmpi.w	#12,d0
		bne.s	.bg
		moveq	#0,d1			; d1: the IRQ's row (0: none)
		move.w	mmc5NtMap(a4),d2	; d2: the pages from it on,
		move.w	d2,d3			; d3: above it
		move.w	mmc5IrqTook(a4),d4
		beq.s	.no_irq
		clr.w	mmc5IrqTook(a4)
		move.w	d4,d1			; its line, to the nearest row
		addq.w	#4,d1
		lsr.w	#3,d1
		cmpi.w	#30,d1
		bls.s	.row_ok
		moveq	#30,d1
.row_ok:
		move.w	mmc5TopMap(a4),d3
		move.w	#-2,chrDest(a4)		; the BG's then (chrDest -2)
		moveq	#0,d0
.top:
		lea	mmc5TopChr(a4),a5
		lea	mmc5ShownTop(a4),a3
		bsr.s	.bank_top
		addq.w	#1,d0
		cmpi.w	#4,d0
		bne.s	.top
.no_irq:
		clr.w	chrDest(a4)
		movea.l	a2,a3
		cmp.w	mmc5ShowR(a4),d1	; the screen's pages: drawn again if
		bne.s	.redraw			; they changed
		cmp.w	mmc5ShowBot(a4),d2
		bne.s	.redraw
		tst.w	d1
		beq.s	.done
		cmp.w	mmc5ShowTop(a4),d3
		beq.s	.done
.redraw:
		move.w	d1,mmc5ShowR(a4)
		move.w	d2,mmc5ShowBot(a4)
		move.w	d3,mmc5ShowTop(a4)
		bsr.w	mmc5Redraw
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
