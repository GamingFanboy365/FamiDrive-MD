; ====================================================================
; ----------------------------------------------------------------
; CPU memory map
;
; Reads and writes from 6502 code: RAM, PRG-ROM and the
; mapper, APU/controller registers, and PPU register
; reads (kept next to addr_Read so its branches stay
; short). PPU register writes are in ppu.asm.
; ----------------------------------------------------------------

; ====================================================================
; ----------------------------------------------------------------
; Read request
; 
; d6 - XX00
; d4 - 00XX
; ----------------------------------------------------------------

addr_Read:
		tst.b	d6		; $8000
		bmi	rdFrom_PRG
		cmp.b	#$60,d6		; $6000
		bge	rdFrom_WRAM
		cmp.b	#$40,d6		; $4000
		bge	rdFrom_APU
		cmp.b	#$20,d6		; $2000
		bge	rdFrom_PPU

; ----------------------------------------------------------------

rdFrom_RAM:
		lsl.w	#8,d6
		move.b	d4,d6
		andi.w	#$7FF,d6
		move.b	(a2,d6.w),d7
		rts
; ----------------------------------------------------------------

rdFrom_PRG:
		lsl.w	#8,d6
		move.b	d4,d6
		andi.w	#$7FFF,d6
		if PRG_8K
		btst	#14,d6			; MMC3, 8 KB banks: R6's in R6's frame
		if PRG_R6=$C000			; (prgPc)
		beq.s	.frame
		else
		bne.s	.frame
		endif
		btst	#13,d6
		bne.s	.frame
		movea.l	prgFrameC(a4),a5
		move.b	(a5,d6.w),d7
		rts
.frame:
		endif
		move.b	(a1,d6.w),d7
		rts
; ----------------------------------------------------------------

; $6000-$7FFF: PRG RAM, when there is some (cpuWram). Without it,
; as $4000-$5FFF.
rdFrom_WRAM:
		tst.w	cpuWram(a4)
		beq.s	rdFrom_APU
		lsl.w	#8,d6
		move.b	d4,d6
		andi.w	#$1FFF,d6
		lea	(RAM_Fami_WRAM).l,a5
		move.b	(a5,d6.w),d7
		rts
; ----------------------------------------------------------------

rdFrom_APU:
		if MMC5
		cmpi.b	#$50,d6			; MMC5's registers and ExRAM
		bcc.w	mmc5Read
		endif
		cmpi.b	#$1F,d4
		bhi.w	rdAPU_OpenBus

		cmp.b	#$16,d4		; $4016
		beq.s	APU_Input_1
		cmp.b	#$17,d4		; $4017
		beq.s	APU_Input_2

; ----------------------------------------------------------------

APU_Rd_Null:
		rts

; ----------------------------------------------------------------

rdAPU_OpenBus:
		move.w	d3,d7
		rts

; ----------------------------------------------------------------

APU_Input_1:
		move.w	cpuInputData(a4),d7
		andi.w	#1,d7
		lsr	cpuInputData(a4)
		rts
; ----------------------------------------------------------------

APU_Input_2:
		move.w	cpuInputData+2(a4),d7
		andi.w	#1,d7
		lsr	cpuInputData+2(a4)
		rts
; ----------------------------------------------------------------

rdFrom_PPU:
		andi.w	#7,d4
		add.w	d4,d4
		move.w	rdPPU_Table(pc,d4.w),d4
		jmp	rdPPU_Table(pc,d4.w)
; ----------------------------------------------------------------
rdPPU_Table:	dc.w rdPPU_OpenBus-rdPPU_Table		; $2000
		dc.w rdPPU_OpenBus-rdPPU_Table		; $2001
		dc.w rdPPU_Status-rdPPU_Table	; $2002
		dc.w rdPPU_OpenBus-rdPPU_Table		; $2003
		dc.w rdPPU_OamData-rdPPU_Table	; $2004
		dc.w rdPPU_OpenBus-rdPPU_Table		; $2005
		dc.w rdPPU_OpenBus-rdPPU_Table		; $2006
		dc.w rdPPU_Data-rdPPU_Table	; $2007
; ----------------------------------------------------------------

rdPPU_OpenBus:
		move.b	(a1,d3.w),d7	; byte read: d3 can be odd (word read = address error)
		rts
; ----------------------------------------------------------------

rdPPU_Status:
		move.w	#0,ppuAddrLatch(a4)
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in the IRQ handler (MMC3_IRQ): just
		beq.s	.main			; the latch. Its line is after VBlank,
		moveq	#0,d7			; whose flag is clear there (the game
		rts				; may still wait for it), and its time
.main:						; isn't this frame's (sprite 0)
		endif
		move.w	ppuStatus(a4),d7
		move.w	#0,ppuStatus(a4)

	; Sprite 0 hit. The NES sets the flag on sprite 0's first opaque line
	; (sp0FirstRow) and clears it at the pre-render line; hidden sprites
	; (Y >= $EF) never hit. FamiDrive's frames don't keep the NES's
	; timing (code runs at other speeds, a game frame can span several
	; MD frames), so it goes by what the game does instead: a read from
	; the same place as the last one (a loop waiting for the flag to
	; change) moves ppuSp0State on, 0 (VBlank: set from the last frame)
	; -> 1 (clear: the screen is being drawn) -> 2 (set: sprite 0 hit).
	; Other reads, such as resetting the address latch before $2006
	; writes, see it as it is. Scroll changes after the hit are splits
	; (ppuXChanged), timed from sprite 0's line.
	;
	; With sprite 0 hidden there is no hit this frame. A game that runs
	; in its NMI handler and waits there for the hit (Life Force, on a
	; stage's first frame: its sprites go up at the handler's start,
	; sprite 0 among them only from the next) waits on a NES until the
	; next VBlank's NMI, which it takes in the handler; that one does
	; the frame's work and ends the wait. Elsewhere an NMI waits for
	; the handler's RTI (rcNmiDue, famiVInt: a slow frame here is no lag
	; frame to the game). So reads with sprite 0 hidden are counted
	; while they come from the same place (ppuSp0Wait; a $2006 write
	; between two, as after a read for the latch, starts again), and
	; after 8 in a row, a loop, each one in the NMI handler with NMIs
	; on and a VBlank come since the handler began asks for that NMI at
	; the loop's next check (ppuSp0Wait's bit 15, which the check
	; clears).
		move.w	#$2700,sr
		move.w	ppuSp0Ypos(a4),d4
		cmpi.w	#$EF,d4
		bcc.w	.hidden
		move.l	d5,-(sp)
		move.l	4(sp),d5		; the caller's return address, plus the
		add.l	a0,d5			; 6502 PC when interpreted: which read
		move.w	ppuSp0State(a4),d6
		cmp.l	ppuRdSite(a4),d5
		bne.s	.other_site
		clr.l	ppuRdSite2(a4)		; (one place again: not a loop of two)
		bra.s	.again
.other_site:
		cmpi.w	#1,d6			; or, waiting for the hit, from where
		bne.s	.one_site		; the read before that came, each place
		cmp.l	ppuRdSite2(a4),d5	; read once in turn: a loop with two
		beq.s	.again_2		; (Castlevania's: one waits for the
.one_site:					; hit, one ends it)
		move.l	ppuRdSite(a4),ppuRdSite2(a4)
		move.l	d5,ppuRdSite(a4)
		cmpi.w	#1,d6			; a first read: as it is
		beq.w	.no_hit_d5
		bra.w	.hit
.again_2:
		move.l	ppuRdSite(a4),ppuRdSite2(a4)
		move.l	d5,ppuRdSite(a4)
.again:
		cmpi.w	#1,d6			; read again: let it change
		bhi.s	.hit			; (once hit, it stays set)
		beq.s	.to_hit
		tst.b	ppuRdLast+1(a4)		; the last read had VBlank's flag (now
		bmi.s	.hit			; clear): a loop waiting for that ends,
						; one for the hit flag reads again
		move.w	#1,ppuSp0State(a4)	; VBlank is over: the hit flag clears,
		tst.w	hsCurN(a4)		; (scroll changes so far were VBlank
		beq.s	.no_early		; work, here longer than VBlank: the
		clr.w	hsCurN(a4)		; top's, not splits. Castlevania sets
		move.w	vdpScrlX(a4),hsTopCur(a4)	; both $2005 bytes, and later
		move.w	vdpScrlX(a4),hsTopCur+2(a4)	; its status bar's)
.no_early:
		bsr.w	chrBgDue		; (and the BG table it picked)
		bsr.w	ppuLine			; and the NES is at the top of the
		add.w	vNmi(a4),d5		; screen, line 0 (Excitebike's scroll
		bpl.s	.top_lo			; splits are timed from here)
		add.w	mdLines(a4),d5
.top_lo:
		cmp.w	mdLines(a4),d5
		bcs.s	.top_ok
		sub.w	mdLines(a4),d5
.top_ok:
		move.w	d5,vNmi(a4)
		bra.s	.no_hit_d5
.to_hit:
		move.w	#2,ppuSp0State(a4)
		move.w	hsCurN(a4),hsHitN(a4)	; (its split comes next: hsChoose)
	; The NES is on sprite 0's line now: the frame's line count
	; (ppuLine, from vNmi) goes from here.
		bsr.w	ppuLine
		sub.w	d4,d5
		subq.w	#1,d5			; lines from sprite 0's (Y+1)
		add.w	vNmi(a4),d5
		bpl.s	.not_before
		add.w	mdLines(a4),d5
.not_before:
		cmp.w	mdLines(a4),d5
		bcs.s	.in_frame
		sub.w	mdLines(a4),d5
.in_frame:
		move.w	d5,vNmi(a4)
.hit:
		ori.w	#$40,d7
.no_hit_d5:
		move.l	(sp)+,d5
.no_hit:

		tst.w	FamiPPUVint(a4)
		beq.s	.novflag
		clr.w	FamiPPUVint(a4)
		
; 		move.w	(vdp_ctrl),d4
; 		btst	#bitVint,d4
; 		beq.s	.novflag
		ori.w	#$80,d7
.novflag:
		move.w	d7,ppuRdLast(a4)
		move.w	#$2000,sr
		rts

; Sprite 0 is hidden: does the NMI handler wait here for its hit?
.hidden:
		move.l	(sp),d4			; where this read is (as above)
		add.l	a0,d4
		cmp.l	ppuRdSite(a4),d4
		beq.s	.hid_again
		move.l	d4,ppuRdSite(a4)
		clr.l	ppuRdSite2(a4)
		clr.w	ppuSp0Wait(a4)
		bra.w	.no_hit
.hid_again:
		cmpi.w	#7,ppuSp0Wait(a4)	; (7 more from there, or asked already)
		bcc.s	.hid_loop
		addq.w	#1,ppuSp0Wait(a4)
		bra.w	.no_hit
.hid_loop:
		tst.w	cpuFamiVint(a4)
		beq.w	.no_hit
		tst.w	ppuNmiFlag(a4)
		beq.w	.no_hit
		move.w	FamiMdVint(a4),d6	; (a VBlank since: one due, held back
		or.w	vbLate(a4),d6		; or due where the game waits)
		or.w	nmiWaitDue(a4),d6
		beq.w	.no_hit
		bset	#7,ppuSp0Wait(a4)
		move.w	#1,FamiMdVint(a4)
		if RECOMP=0
		move.l	#emuLoop,(RAM_EmuLoop+2).l	; (the loop checks for it again)
		endif
		bra.w	.no_hit
; ----------------------------------------------------------------

rdPPU_OamData:
		rts
; ----------------------------------------------------------------

rdPPU_Data:
		move.w	ppuDataLast(a4),d7
		move.w	ppuAddrBase(a4),d4
		andi.w	#$3FFF,d4
		cmpi.w	#$2000,d4
		bcs.s	.pattern
		cmpi.w	#$3F00,d4
		bcc.s	.palette
.copy:
		move.b	(a3,d4.w),ppuDataLast+1(a4)
.next:
		move.w	ppuAddrIncr(a4),d4
		add.w	d4,ppuAddrBase(a4)
		rts
.palette:
		andi.w	#$3F1F,d4		; (repeated every 32 bytes: wrPPU_Data)
		bra.s	.copy
.pattern:
		move.w	d4,d5			; MMC3: a 1 KB the copy is out of
		rol.w	#6,d5			; date for (chrStale; bits 2-0 =
		btst	d5,chrStale+1(a4)	; d4 / 1 KB)? Then from its bank
		beq.s	.copy
		andi.w	#7,d5
		lsl.w	#2,d5
		lea	chrSlotPtr(a4),a5
		movea.l	(a5,d5.w),a5
		andi.w	#$3FF,d4
		move.b	(a5,d4.w),ppuDataLast+1(a4)
		bra.s	.next

; ====================================================================
; ----------------------------------------------------------------
; Write request
; 
; d6 - XX00
; d4 - 00XX
; d7 - data
; ----------------------------------------------------------------

addr_Write:
		tst.b	d6		; $8000
		bmi	wrTo_PRG
		cmp.b	#$60,d6		; $6000
		bge	wrTo_WRAM
		cmp.b	#$40,d6		; $4000
		bge.w	wrTo_APU
		cmp.b	#$20,d6		; $2000
		bge.w	wrTo_PPU

; ====================================================================
; ----------------------------------------------------------------
; WRITE request to RAM
; ----------------------------------------------------------------

wrTo_RAM:
		lsl.w	#8,d6
		move.b	d4,d6
		andi.w	#$7FF,d6
		move.b	d7,(a2,d6.w)
		emuNext

; ====================================================================
; ----------------------------------------------------------------
; WRITE request to PRG RAM ($6000-$7FFF), when there is some
; (cpuWram). Without it, as $4000-$5FFF.
; ----------------------------------------------------------------

wrTo_WRAM:
		if CODE_6000			; (mapper 40: PRG-ROM there)
		emuNext
		endif
		tst.w	cpuWram(a4)
		beq.w	wrTo_APU
		lsl.w	#8,d6
		move.b	d4,d6
		andi.w	#$1FFF,d6
		lea	(RAM_Fami_WRAM).l,a5
		move.b	d7,(a5,d6.w)
		emuNext

; ====================================================================
; ----------------------------------------------------------------
; WRITE request to ROM area, mappers
; ----------------------------------------------------------------

wrTo_PRG:
		move.w	cpuMapper(a4),d5
		if NES_MAPPER=1
		cmpi.w	#1,d5
		beq.w	mmc1Write
		endif
		subq.w	#2,d5
		beq.s	mapper2Write
		subq.w	#1,d5
		beq.s	.mapper_3
		subq.w	#1,d5
		beq.w	mmc3Write
		cmpi.w	#71-4,d5
		beq.s	mapper71Write
		if CODE_6000
		cmpi.w	#40-4,d5
		beq.w	mapper40Write
		endif
		emuNext

; --------------------------------------------------------
; Mapper $03, CNROM
; 
; Bank select ($8000-$FFFF)
; 
; 7  bit  0
; ---- ----
; xxDD xxCC
;   ||   ||
;   ||   ++- Select 8 KB CHR ROM bank for PPU $0000-$1FFF
;   ++------ Security diodes config
; --------------------------------------------------------

.mapper_3:
		move.l	a4,-(sp)
		movea.l	emuChrRom(a4),a5
		move.w	d7,d4
		and.w	#%11,d4
		lsl.w	#8,d4
		lsl.w	#5,d4
		adda	d4,a5
		move.l	a3,a4
		move.w	#($2000/4)-1,d4
.copychr:
		move.l	(a5)+,(a4)+
		dbf	d4,.copychr
		move.l	(sp)+,a4
		bsr.w	Nemul_LoadChr
		emuNext

; --------------------------------------------------------
; Mapper $02, UxROM: any write picks the 16 KB PRG bank at $8000
; (the last is at $C000). Recompiled code calls this directly.
; --------------------------------------------------------

mapper2Write:
		moveq	#0,d5
		move.b	d7,d5
		bsr.w	prgSwitch
		emuNext

; --------------------------------------------------------
; Mapper $47 (71), Camerica and Codemasters' boards (BF9093, BF9097):
; as UxROM, but a write to $9000-$9FFF is the BF9097's one-screen
; mirroring (Fire Hawk), which isn't supported: it does nothing. Their
; games pick the bank at $C000-$FFFF; others dumped as mapper 71 pick
; it at $8000 (Dooly Bravo Land, as FCEUX takes them). Recompiled code
; calls mapper2Write for writes outside $9000-$9FFF.
; --------------------------------------------------------

mapper71Write:
		move.b	d6,d5
		andi.b	#$F0,d5
		cmpi.b	#$90,d5			; $9000-$9FFF
		bne.s	mapper2Write
		emuNext

; --------------------------------------------------------
; Mapper $01, MMC1: a serial port. A write with bit 7 set clears it
; (and sets PRG mode 3); otherwise bit 0 goes in, and the fifth one
; sets the register that address bits 14-13 pick: $8000 control
; (bits 1-0 mirroring: 2 vertical, 3 horizontal, 0 and 1 one-screen,
; which isn't supported; 3-2 PRG mode; 4 CHR mode: 8 KB, or 4 KB
; each), $A000 and $C000 CHR banks (CHR-ROM: its MD tiles made with
; the ROM, as MMC3's, chrUpdate; CHR-RAM: nothing), $E000 the 16 KB
; PRG bank at $8000 (bit 4, PRG RAM off, is ignored). PRG mode 3 is
; supported, the last bank at $C000 (as at power on), or for a game
; that switches 32 KB at a time (MMC1_32K, nesinfo.py), modes 0 and 1
; (and 3 as it starts: a 32 KB game's code to set its mode is at the
; top of each bank); a game's other modes show an error.
; Recompiled code calls this directly, with d6 the address' high byte.
;
; d6.b - address bits 15-8
; d7.b - value
; --------------------------------------------------------

		if NES_MAPPER=1
mmc1Write:
		tst.b	d7
		bpl.s	.bit
		move.b	#$10,mmc1Shift(a4)	; cleared, and PRG mode 3
		ori.b	#$0C,mmc1Ctrl(a4)
		emuNext
.bit:
		move.b	mmc1Shift(a4),d5
		lsr.b	#1,d7			; bit 0 in at the top; out comes the
		roxr.b	#1,d5			; 1 below the bits so far after the
		bcs.s	.full			; fifth
		move.b	d5,mmc1Shift(a4)
		emuNext
.full:
		move.b	#$10,mmc1Shift(a4)
		lsr.b	#3,d5			; the 5 bits
		andi.b	#$60,d6
		beq.w	.control
		cmpi.b	#$60,d6
		bne.s	.chr
		andi.w	#$0F,d5			; $E000: the PRG bank
		if MMC1_32K
		lsr.b	#1,d5			; (32 KB: bit 0 doesn't count)
		endif
		bsr.w	prgSwitch
		emuNext
.chr:
		tst.w	ppuChrRam(a4)		; $A000, $C000: CHR-ROM banks (CHR-RAM:
		bne.w	.done			; nothing)
		moveq	#0,d4			; CHR0 at $0000
		btst	#4,mmc1Ctrl(a4)
		bne.s	.chr_4k
		cmpi.b	#$20,d6			; 8 KB mode: CHR0's even 4 KB bank and
		bne.w	.done			; the next, CHR1 does nothing
		andi.b	#$1E,d5
		move.w	#$2000,d6
		bra.s	.chr_copy
.chr_4k:
		cmpi.b	#$20,d6			; 4 KB mode: CHR1 at $1000
		beq.s	.chr_4k_0
		move.w	#$1000,d4
.chr_4k_0:
		move.w	#$1000,d6
.chr_copy:
		andi.l	#chrBankMask>>2,d5	; (the ROM's 4 KB banks)
		movem.l	d0/a0,-(sp)
		movea.l	emuChrRom(a4),a0
		lsl.l	#8,d5
		lsl.l	#4,d5
		adda.l	d5,a0
		move.w	d6,d0			; its MD tiles made with the ROM, 2 KB
		rol.w	#5,d0			; at a time (chrUpdate, as MMC3's)
.chr_2kb:
		move.w	#$800,d6
		bsr.w	chrUpdate
		lea	$800(a0),a0
		addi.w	#$800,d4
		subq.w	#1,d0
		bne.s	.chr_2kb
		movem.l	(sp)+,d0/a0
		emuNext
.control:
		move.b	d5,mmc1Ctrl(a4)
		moveq	#$0C,d7
		and.b	d5,d7
		if MMC1_32K=0
		cmpi.b	#$0C,d7			; PRG mode 3 only (MMC1_32K: modes 0-1,
		bne.s	.prg_mode		; and 3 for its reset code, which every
		endif				; 32 KB bank has at its top)
		btst	#1,d5			; mirroring 2, 3: vertical (ppuMirror
		beq.s	.done			; 1), horizontal (0)
		moveq	#1,d7
		and.b	d5,d7
		eori.b	#1,d7
		bsr.w	ppuSetMirror
.done:
		emuNext
		if MMC1_32K=0
.prg_mode:
		lea	(errStrMmc1Prg).l,a0
		jmp	(MD_ShowError).l
		endif
		endif

		if CODE_6000
; --------------------------------------------------------
; Mapper $28 (40), NTDEC 2722: the cartridge conversions of the
; Famicom Disk System's Super Mario Bros. 2. 8 KB banks: 6 at $6000
; (RAM_Fami_WRAM, copied there at startup), 4 at $8000, 5 at $A000,
; the bank a write to $E000-$FFFF picks at $C000 (PRG_IMAGES: one for
; each), 7 at $E000. A write to $A000-$BFFF starts a counter of CPU
; cycles, which asks for an IRQ at 4096 (m40IrqCheck); one to $8000-
; $9FFF stops it, back to 0, and takes the IRQ back.
; --------------------------------------------------------

mapper40Write:
		move.b	d6,d5
		andi.b	#$E0,d5
		cmpi.b	#$A0,d5
		bcs.s	.irq_off
		beq.s	.irq_on
		cmpi.b	#$E0,d5
		bne.s	.done
		moveq	#0,d5			; $E000-$FFFF: the bank at $C000
		move.b	d7,d5
		andi.b	#7,d5
		bsr.w	prgSwitch
.done:
		emuNext
.irq_off:
		clr.w	m40IrqOn(a4)
		clr.w	m40IrqOnW(a4)
		emuNext
.irq_on:
		bsr.w	ppuClock
		move.w	d5,m40IrqLine(a4)
		move.w	#1,m40IrqOn(a4)
		move.w	#1,m40IrqOnW(a4)
		if RECOMP=0
		move.l	#emuLoop,(RAM_EmuLoop+2).l	; (the loop looks at it: m40IrqCheck)
		endif
		emuNext
		endif

		if MMC5
; --------------------------------------------------------
; Mapper 5, MMC5, as Castlevania III uses it: PRG mode 2 (a 16 KB bank
; at $8000, $5115, and an 8 KB one at $C000, $5116; the last at $E000:
; PRG_FRAMES, a1 and prgFrameC as MMC3's R7 and R6), CHR mode 3 (1 KB
; banks: $5120-$5127 the sprites', $5128-$512B the BG's, chrDest), the
; nametables' pages ($5105), the IRQ's line ($5203, $5204), the
; multiplier ($5205, $5206) and ExRAM ($5C00-$5FFF). Its sound
; ($5000-$5015) isn't played.
;
; d6.b - $50-$5F, d4.b - the address's low byte, d7.b - the value
; --------------------------------------------------------

mmc5Write:
		cmpi.b	#$5C,d6
		bcc.s	.exram
		cmpi.b	#$51,d6
		beq.w	.r51
		cmpi.b	#$52,d6
		beq.w	.r52
		emuNext
.exram:
		move.w	d6,d5
		lsl.w	#8,d5
		move.b	d4,d5
		andi.w	#$3FF,d5
		lea	(RAM_Fami_ExRam).l,a5
		move.b	d7,(a5,d5.w)
		movem.l	d0-d1,-(sp)		; and onto the cells that show it
		moveq	#2,d0
		move.w	d5,d1
		jsr	mmc5ShowByte
		movem.l	(sp)+,d0-d1
		emuNext
.r52:
		cmpi.b	#$03,d4
		bne.s	.not_line
		move.b	d7,mmc5IrqLine+1(a4)
		bra.s	.arm
.not_line:
		cmpi.b	#$04,d4
		bne.s	.not_irq
		andi.w	#$80,d7
		move.w	d7,mmc5IrqOn(a4)
		moveq	#0,d7
.arm:
		move.w	mmc5IrqOn(a4),mmc5IrqArm(a4)	; (it comes at its line: mmc5IrqCheck,
		if RECOMP				; rcMmc5Due, ...
		move.w	mmc5IrqOn(a4),mmc5IrqArmW(a4)
		endif
		tst.w	mmc5InIrq(a4)			; its lines from here, but for the next
		bne.s	.armed				; one's, set in its handler)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		bsr.w	ppuClock
		move.w	(sp)+,sr
		move.w	d5,mmc5ArmClock(a4)
.armed:
		if RECOMP=0
		move.l	#emuLoop,(RAM_EmuLoop+2).l
		endif
		emuNext
.not_irq:
		cmpi.b	#$05,d4
		bne.s	.not_mul_a
		move.b	d7,mmc5Mul(a4)
		emuNext
.not_mul_a:
		cmpi.b	#$06,d4
		bne.s	.r52_done
		move.b	d7,mmc5Mul+1(a4)
.r52_done:
		emuNext
.r51:
		cmpi.b	#$20,d4
		bcc.w	mmc5WrChr
		cmpi.b	#$13,d4
		bcc.w	mmc5WrPrg
		moveq	#0,d5
		move.b	d7,d5
		cmpi.b	#$00,d4
		bne.s	.not_prg_mode
		andi.w	#3,d5
		move.w	d5,mmc5PrgMode(a4)
		emuNext
.not_prg_mode:
		cmpi.b	#$01,d4
		bne.s	.not_chr_mode
		andi.w	#3,d5
		move.w	d5,mmc5ChrMode(a4)
		emuNext
.not_chr_mode:
		cmpi.b	#$04,d4
		bne.s	.not_ex_mode
		andi.w	#3,d5
		move.w	d5,mmc5ExMode(a4)
		emuNext
.not_ex_mode:
		cmpi.b	#$05,d4
		bne.s	.not_nt
		move.w	d5,mmc5NtMap(a4)	; (on screen as the frame ends: mmc5Commit)
		emuNext
.not_nt:
		cmpi.b	#$06,d4
		bne.s	.not_fill
		move.w	d5,mmc5FillTile(a4)
		move.w	#$FFFF,mmc5ShowBot(a4)	; (drawn again: mmc5Commit)
		emuNext
.not_fill:
		cmpi.b	#$07,d4
		bne.s	.done
		andi.w	#3,d5
		move.w	d5,mmc5FillAttr(a4)
		move.w	#$FFFF,mmc5ShowBot(a4)
.done:
		emuNext

; $5113-$5117: PRG banks. Mode 2: $5115 the 16 KB at $8000 (its frame
; in a1), $5116 the 8 KB at $C000 (prgFrameC, as MMC3's R6: mmc3Prg1);
; the last is at $E000 in every frame ($5117). PRG RAM is always at
; $6000 ($5113).
mmc5WrPrg:
		cmpi.b	#$16,d4
		bne.s	.not_c000
		moveq	#6,d5			; $C000: as MMC3's R6 at $C000
		andi.b	#$7F,d7
		bra.w	mmc3Prg1
.not_c000:
		cmpi.b	#$15,d4
		bne.s	.done
		moveq	#0,d6			; $8000-$BFFF: the frame of its first
		move.b	d7,d6			; 8 KB
		andi.w	#prgBank8Mask&$FE,d6
		if RECOMP
		moveq	#7,d5			; (its code there: emu/recomp.asm)
		jsr	(rcPrgSlot).l
		endif
		swap	d6
		lsr.l	#1,d6			; * 32 KB
		addi.l	#PRG_FRAMES,d6
		cmpa.l	d6,a1
		beq.s	.done
		if RECOMP
		move.l	a0,d4			; translated code: a0 = a1+$8000,
		sub.l	a1,d4			; which goes with a1
		cmpi.l	#$8000,d4
		bne.s	.pc
		movea.l	d6,a1
		move.l	d6,cpuPrgImg(a4)
		lea	(a1,d4.l),a0
		emuNext
.pc:
		endif
		move.l	a0,d4			; the code's place in its frame: if it
		andi.l	#$7FFF,d4		; runs there ($8000-$BFFF, not in
		movea.l	d6,a1			; RAM), it goes on in the new one
		move.l	d6,cpuPrgImg(a4)
		btst	#14,d4
		bne.s	.done
		cmpa.l	#$400000,a0
		bcc.s	.done
		movea.l	d6,a0
		adda.w	d4,a0
.done:
		emuNext

; $5120-$512B: CHR banks of 1 KB (mode 3): the sprites' tile set from
; $5120-$5127 ($0000-$1FFF), the BG's from $5128-$512B ($0000-$0FFF,
; whichever table $2000 picks), apart (mmc5Commit, chrDest). The BG's
; as its IRQ handler writes them are kept apart (mmc5IrqBg): on a NES
; Castlevania III's NMI handler sets the status bar's long before the
; IRQ, here the IRQ can come in the middle of that (the 6502 is slower).
mmc5WrChr:
		cmpi.b	#$2C,d4
		bcc.s	.done
		moveq	#0,d5
		move.b	d4,d5
		subi.w	#$20,d5
		cmpi.w	#8,d5
		bcs.s	.regs
		tst.w	mmc5InIrq(a4)
		beq.s	.regs
		subq.w	#8,d5
		lea	mmc5IrqBg(a4),a5
		move.b	d7,(a5,d5.w)
		bset	d5,mmc5IrqBgMask+1(a4)
		move.w	mmc5IrqAt(a4),mmc5BgAt(a4)	; (in the IRQ at this line)
		emuNext
.regs:
		lea	mmc5ChrRegs(a4),a5	; (on screen as the frame ends:
		move.b	d7,(a5,d5.w)		; mmc5Commit)
.done:
		emuNext

; Reads: $5204 the IRQ's status (bit 7: it came, cleared by the read),
; $5205, $5206 the product, $5C00-$5FFF ExRAM. Else open bus.
mmc5Read:
		cmpi.b	#$5C,d6
		bcc.s	.exram
		cmpi.b	#$52,d6
		bne.w	rdAPU_OpenBus
		cmpi.b	#$04,d4
		bne.s	.not_status
		move.b	mmc5IrqPend+1(a4),d7	; bit 7: the IRQ came (and no more)
		clr.w	mmc5IrqPend(a4)
		move.w	ppuMaskOn(a4),d5	; bit 6: the PPU draws the screen now
		andi.w	#$18,d5			; (its lines 0-239, rendering on: as
		beq.s	.status			; the frame's line count has it)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		move.l	d5,-(sp)
		jsr	ppuLine
		cmpi.w	#240,d5			; (unsigned: VBlank's are below 0)
		movem.l	(sp)+,d5		; (flags kept)
		bcc.s	.vblank
		ori.b	#$40,d7
.vblank:
		move.w	(sp)+,sr
.status:
		rts
.not_status:
		cmpi.b	#$05,d4
		bcs.w	rdAPU_OpenBus
		cmpi.b	#$06,d4
		bhi.w	rdAPU_OpenBus
		moveq	#0,d5
		move.b	mmc5Mul(a4),d5
		moveq	#0,d6
		move.b	mmc5Mul+1(a4),d6
		mulu	d6,d5
		cmpi.b	#$05,d4
		beq.s	.low
		lsr.w	#8,d5
.low:
		move.b	d5,d7
		rts
.exram:
		move.w	d6,d5
		lsl.w	#8,d5
		move.b	d4,d5
		andi.w	#$3FF,d5
		lea	(RAM_Fami_ExRam).l,a5
		move.b	(a5,d5.w),d7
		rts
		endif

; --------------------------------------------------------
; Mapper $04, MMC3. Its registers go by address bits 14-13 and 0:
; $8000 bank select (bits 2-0: the register $8001 sets, bit 6: PRG
; mode, bit 7: CHR mode), $8001 bank data, $A000 mirroring, $A001
; PRG RAM protect (PRG RAM stays on), $C000-$E001 the scanline IRQ
; (for a game that turns it on, MMC3_IRQ: mmc3WrIrq).
;
; PRG: R6 at $8000 and R7 at $A000 (8 KB banks), the last two banks
; at $C000. Only R6 and R7 as a 16 KB pair (R6 even, R7 = R6+1) are
; supported, the way games such as Super Mario Bros. 2 use them:
; PRG_IMAGES has an image for each pair. The pair is switched once
; both registers make one (the game writes them one at a time).
;
; Recompiled code calls the handlers of $8000, $8001 and $A000
; directly (mmc3WrSelect, mmc3WrData, mmc3WrMirror, value in d7; and
; the IRQ's, MMC3_IRQ), or does their work itself where it knows
; enough (mmc3_store in tools/recomp6502.py), with mmc3Pair for R6
; and R7.
; --------------------------------------------------------

mmc3Write:
		btst	#6,d6			; $C000-$FFFF: the IRQ
		if MMC3_IRQ
		bne.w	mmc3WrIrq
		else
		bne.s	mmc3Ignore
		endif
		btst	#0,d4
		bne.s	.odd
		btst	#5,d6
		bne.s	mmc3WrMirror
		bra.s	mmc3WrSelect
.odd:
		btst	#5,d6			; $A001: PRG RAM protect
		beq.s	mmc3WrData
mmc3Ignore:
		emuNext

mmc3WrMirror:
		moveq	#1,d5			; $A000 bit 0: 0 vertical, 1
		and.w	d5,d7			; horizontal (ppuMirror: 1, 0)
		eor.w	d5,d7
		bsr.w	ppuSetMirror
		emuNext

mmc3WrSelect:
		move.b	mmc3Select+1(a4),d5	; $8000
		move.b	d7,mmc3Select+1(a4)
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; (in the IRQ handler: below its line)
		bne.s	.same
		endif
		eor.b	d7,d5			; a new CHR mode (bit 7): all the
		bmi.s	.chr_all		; CHR banks moved
.same:
		emuNext
.chr_all:
		moveq	#6-1,d5
.chr_bank:
		move.w	d5,-(sp)
		bsr.s	mmc3Chr
		move.w	(sp)+,d5
		dbf	d5,.chr_bank
		emuNext

mmc3WrData:
		move.w	mmc3Select(a4),d5	; $8001: bank data
		andi.w	#7,d5
		lea	mmc3Regs(a4),a5
		cmpi.w	#6,d5
		bcc.s	.prg
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; R0-R5 in the IRQ handler: the CHR
		beq.s	.chr			; below its line (splitDone)
		lea	mmc3RegsSplit(a4),a5
		move.b	d7,(a5,d5.w)
		emuNext
.chr:
		endif
		cmp.b	(a5,d5.w),d7		; R0-R5: CHR, a new bank
		beq.s	.done			; (games set them every frame)
		move.b	d7,(a5,d5.w)
		bsr.s	mmc3Chr
.done:
		emuNext
.prg:
		if PRG_8K
		cmp.b	(a5,d5.w),d7		; R6, R7 (PRG_8K: a bank each): a
		beq.s	.done			; new bank (games set them again and
		move.b	d7,(a5,d5.w)		; again)
		bra.w	mmc3Prg1
		else
		move.b	d7,(a5,d5.w)
		moveq	#0,d5
		move.b	6(a5),d5		; R6, R7: PRG
		lsr.b	#1,d5
		bcs.s	.done
		move.b	7(a5),d6
		lsr.b	#1,d6
		bcc.s	.done
		cmp.b	d5,d6
		bne.s	.done
		btst	#6,mmc3Select+1(a4)	; PRG mode 1: R6 at $C000
		bne.s	.prg_mode_1
		bsr.w	prgSwitch
		emuNext
.prg_mode_1:
		lea	(errStrMmc3Prg).l,a0
		jmp	(MD_ShowError).l
		endif

; --------------------------------------------------------
; MMC3: a CHR bank register -> the MD tiles that show its bank, and
; chrSlotPtr, the bank each 1 KB of the pattern tables shows
; (chrUpdate). The copy of them (a3) is left as it was: chrStale
; has the 1 KB parts it's out of date for (chrSync). CHR mode 0:
; R0, R1 are 2 KB at $0000, $0800, R2-R5 1 KB at $1000-$1C00;
; mode 1 swaps the halves.
;
; d5.w - the register, 0-5
; --------------------------------------------------------

mmc3Chr:
		tst.w	ppuChrRam(a4)		; CHR-RAM: the registers do nothing
		beq.s	.chr_rom
		rts
.chr_rom:
		movem.l	d0/a0,-(sp)
		lea	mmc3Regs(a4),a5
		moveq	#0,d0
		move.b	(a5,d5.w),d0		; the bank, in 1 KB
		cmpi.w	#2,d5
		bcc.s	.one_kb
		andi.b	#$FE,d0			; R0, R1: 2 KB
		move.w	d5,d4
		ror.w	#5,d4			; * $800
		move.w	#$800,d6
		bra.s	.place
.one_kb:
		move.w	d5,d4			; R2-R5: 1 KB
		subq.w	#2,d4
		lsl.w	#8,d4
		lsl.w	#2,d4
		addi.w	#$1000,d4
		move.w	#$400,d6
.place:
		tst.b	mmc3Select+1(a4)	; mode 1
		bpl.s	.mode_0
		eori.w	#$1000,d4
.mode_0:
		andi.w	#chrBankMask,d0
		lsl.l	#8,d0			; * 1 KB
		lsl.l	#2,d0
		movea.l	emuChrRom(a4),a0
		adda.l	d0,a0
		cmpi.w	#$400,d6		; 2 KB: as one if the data there now
		beq.s	.update			; is 2 KB in a row too, else 1 KB at
		move.w	d4,d5			; a time
		rol.w	#6,d5
		lsl.w	#2,d5
		lea	chrSlotPtr(a4),a5
		move.l	(a5,d5.w),d0
		addi.l	#$400,d0
		cmp.l	4(a5,d5.w),d0
		beq.s	.update
		move.w	#$400,d6
		bsr.w	chrUpdate
		lea	$400(a0),a0
		addi.w	#$400,d4
.update:
		bsr.w	chrUpdate
		movem.l	(sp)+,d0/a0
		rts

		if MMC3_IRQ
; --------------------------------------------------------
; MMC3's scanline IRQ (MMC3_IRQ): $C000 its line, $C001 reload (the
; counter isn't kept: the IRQ comes when the NMI handler returns, for
; the line $E001 set, see irqDue and splitDone), $E000 off, $E001
; on. In the IRQ handler, $E000 and $E001 say whether another comes
; this frame, $C000's lines further down (irqEn: splitNext); the next
; frame's first is the NMI handler's to set. Recompiled code calls
; these directly (value in d7).
; --------------------------------------------------------

mmc3WrIrq:
		btst	#5,d6
		bne.s	.e
		btst	#0,d4
		bne.s	mmc3WrIrqReload
		bra.s	mmc3WrIrqLatch
.e:
		btst	#0,d4
		bne.s	mmc3WrIrqOn
		bra.s	mmc3WrIrqOff

mmc3WrIrqLatch:
		move.b	d7,irqLatch+1(a4)
		emuNext
mmc3WrIrqReload:
		move.w	cpuInIrq(a4),irqReload(a4)	; (in the IRQ handler: splitNext)
		emuNext

mmc3WrIrqOff:
		tst.w	cpuInIrq(a4)
		bne.s	.in_irq
		clr.w	irqOn(a4)
		emuNext
.in_irq:
		clr.w	irqEn(a4)
		emuNext

mmc3WrIrqOn:
		tst.w	cpuInIrq(a4)
		bne.s	.in_irq
		move.w	#1,irqOn(a4)
		move.w	irqLatch(a4),irqLine(a4)
		emuNext
.in_irq:
		move.w	#1,irqEn(a4)
		emuNext
		endif

		if PRG_8K
; --------------------------------------------------------
; MMC3, 8 KB banks apart (PRG_8K): R6 (d5 = 6) picks the 8 KB bank at
; PRG_R6, R7 the one at $A000 (PRG_FRAMES: the frame of R7's bank is
; a1, R6's prgFrameC). Code running there goes on in the new bank.
;
; d7.b - the bank
; --------------------------------------------------------

mmc3Prg1:
		if NMI_TAIL
		cmpi.w	#6,d5
		bne.s	.not_r6
		bsr.w	nmiTailR6		; (emu/cpu.asm)
.not_r6:
		endif
		moveq	#0,d6
		move.b	d7,d6
		andi.w	#prgBank8Mask,d6
		if RECOMP
		jsr	(rcPrgSlot).l		; its code there (emu/recomp.asm)
		endif
		swap	d6
		lsr.l	#1,d6			; * 32 KB
		addi.l	#PRG_FRAMES,d6
		move.l	a0,d4			; the code's place in its frame: if it
		andi.l	#$7FFF,d4		; runs there, a0 moves to the new one
		cmpi.w	#7,d5
		beq.s	.r7
		move.l	d6,prgFrameC(a4)	; R6, at PRG_R6: bits 14, 13 = 1, 0
		if RECOMP
		move.l	a0,d5			; translated code: a0 = a1+$8000 (its
		sub.l	a1,d5			; low bits 0 aren't a PC at $8000),
		cmpi.l	#$8000,d5		; which stays with a1
		beq.s	.done
		endif
		btst	#14,d4			; ($C000) or 0, 0 ($8000)
		if PRG_R6=$C000
		beq.s	.done
		else
		bne.s	.done
		endif
		btst	#13,d4
		bne.s	.done
		bra.s	.move
.r7:
		if RECOMP
		move.l	a0,d4			; translated code: a0 = a1+$8000,
		sub.l	a1,d4			; which goes with a1
		cmpi.l	#$8000,d4
		bne.s	.r7_pc
		movea.l	d6,a1
		move.l	d6,cpuPrgImg(a4)
		lea	(a1,d4.l),a0
		emuNext
.r7_pc:
		move.l	a0,d4
		andi.l	#$7FFF,d4
		endif
		movea.l	d6,a1			; R7, at $A000: 0, 1
		move.l	d6,cpuPrgImg(a4)
		btst	#14,d4
		bne.s	.done
		btst	#13,d4
		beq.s	.done
.move:
		cmpa.l	#$400000,a0		; (not code in RAM)
		bcc.s	.done
		movea.l	d6,a0
		adda.w	d4,a0
.done:
		emuNext
		endif

; --------------------------------------------------------
; Banked PRG (PRG_BANKED): switch the 16 KB bank at $8000.
; a1 moves to the bank's image in PRG_IMAGES, and so does the PC
; (a0), unless it's in RAM. Recompiled code keeps a1+$8000 in a0,
; which moves too, and its dispatch goes by the bank's rcTable.
;
; d5.l - bank
; --------------------------------------------------------

prgSwitch:
		if PRG_BANKED&&(PRG_8K=0)		; (PRG mode 1: mmc3WrData)
		andi.l	#prgImageMask,d5
		cmpi.w	#prgImages,d5
		bcs.s	.bank_ok
		subi.w	#prgImages,d5
.bank_ok:
		move.l	d5,d6			; image: bank * $8000
		swap	d6
		lsr.l	#1,d6
		addi.l	#PRG_IMAGES,d6
		cmpa.l	d6,a1			; there already (games often pick
		beq.s	.done			; the bank they're in)
		if RECOMP
		lsl.w	#2,d5			; the bank's code (emu/recomp.asm)
		lea	(rcBankTables).l,a5
		move.l	(a5,d5.w),rcCurTable(a4)
		endif
		move.l	a0,d5
		sub.l	a1,d5
		cmpi.l	#$8000,d5
		bhi.s	.pc_elsewhere
		movea.l	d6,a0
		adda.l	d5,a0
.pc_elsewhere:
		movea.l	d6,a1
		move.l	d6,cpuPrgImg(a4)
.done:
		endif
		rts

		if RECOMP
; Recompiled code that knows $8000 picked R6 or R7 (PRG mode 0) puts
; the value there itself, then calls this: the pair, as mmc3WrData.
mmc3Pair:
		moveq	#0,d5
		move.b	mmc3Regs+6(a4),d5
		lsr.b	#1,d5
		bcs.s	.done
		move.b	mmc3Regs+7(a4),d6
		lsr.b	#1,d6
		bcc.s	.done
		cmp.b	d5,d6
		beq.s	prgSwitch
.done:
		rts
		endif

; ====================================================================
; ----------------------------------------------------------------
; WRITE to APU
; ----------------------------------------------------------------

wrTo_APU:
		if MMC5
		cmpi.b	#$50,d6			; MMC5's registers and ExRAM
		bcc.w	mmc5Write
		endif
		cmpi.b	#$1F,d4
		bhi.s	APU_Null
		move.w	d4,d5			; register, for apuStore
		add.w	d4,d4
		move.w	wrAPU_Table(pc,d4.w),d4
		jmp	wrAPU_Table(pc,d4.w)

; ----------------------------------------------------------------
wrAPU_Table:	dc.w apuStore-wrAPU_Table	; $4000
		dc.w apuStore-wrAPU_Table	; $4001
		dc.w apuStore-wrAPU_Table	; $4002
		dc.w apuStore-wrAPU_Table	; $4003
		dc.w apuStore-wrAPU_Table	; $4004
		dc.w apuStore-wrAPU_Table	; $4005
		dc.w apuStore-wrAPU_Table	; $4006
		dc.w apuStore-wrAPU_Table	; $4007
		dc.w apuStore-wrAPU_Table	; $4008
		dc.w apuStore-wrAPU_Table	; $4009
		dc.w apuStore-wrAPU_Table	; $400A
		dc.w apuStore-wrAPU_Table	; $400B
		dc.w apuStore-wrAPU_Table	; $400C
		dc.w apuStore-wrAPU_Table	; $400D
		dc.w apuStore-wrAPU_Table	; $400E
		dc.w apuStore-wrAPU_Table	; $400F
		dc.w apuStore-wrAPU_Table	; $4010
		dc.w apuStore-wrAPU_Table	; $4011
		dc.w apuStore-wrAPU_Table	; $4012
		dc.w apuStore-wrAPU_Table	; $4013
		dc.w APU_OAMDMA-wrAPU_Table	; $4014
		dc.w apuStore-wrAPU_Table	; $4015
		dc.w APU_Input-wrAPU_Table	; $4016
		dc.w apuStore-wrAPU_Table	; $4017
		dc.w APU_Null-wrAPU_Table	; $4018
		dc.w APU_Null-wrAPU_Table	; $4019
		dc.w APU_Null-wrAPU_Table	; $401A
		dc.w APU_Null-wrAPU_Table	; $401B
		dc.w APU_Null-wrAPU_Table	; $401C
		dc.w APU_Null-wrAPU_Table	; $401D
		dc.w APU_Null-wrAPU_Table	; $401E
		dc.w APU_Null-wrAPU_Table	; $401F

APU_Null:
		emuNext


; Strobe: latch the buttons read at the last VBlank
APU_Input:
		tst.b	d7
		beq.s	APU_Null
		move.l	padState(a4),cpuInputData(a4)
		emuNext

; ----------------------------------------------------------------
; Read both pads into padState, once per frame from MD_Vint
;
; A 6-button pad counts TH changes and, after more than one read
; within about 1.5 ms, answers with its extra buttons (X Y Z Mode)
; in place of the d-pad. Games may strobe $4016 many times a frame,
; so the pads are read here, one TH cycle per frame, and the strobe
; only latches the result.
; ----------------------------------------------------------------

readInput:
		lea	($A10003).l,a3
		lea	padState(a4),a5
		bsr	.this_pad
		if FPS
		jsr	(readXyz).l			; pad 1's X Y Z toggle the FPS counter
		endif
		addq.w	#2,a3

.this_pad:
		move.b	#0,(a3)
		nop
		nop
		move.b	(a3),d5
		lsl.b	#2,d5
		andi.b	#$C0,d5
		move.b	#$40,(a3)
		nop
		nop
		move.b	(a3),d4
		andi.b	#$3F,d4
		or.b	d4,d5
		not.b	d5
		clr.w	d4
		lsl.b	#1,d5
		addx.b	d4,d4
		lsl.w	#1,d5
		lsl.b	#1,d5
		addx.b	d4,d4
		lsr.w	#1,d5
		lsl.b	#1,d5
		addx.b	d4,d4
		lsl.b	#1,d5
		addx.b	d4,d4
		or.b	d5,d4
		move.w	d4,(a5)+
		rts


; ----------------------------------------------------------------
; Sprite 0's Y for the hit, from OAM at a5: the NES only reports the
; hit where sprite 0 has an opaque pixel, so start at its first row
; that has one (rows of a flipped sprite count from the bottom). A
; sprite with no opaque pixel never hits.
;
; a3 - PPU buffer (pattern tables at the start, see chrStale)
; ----------------------------------------------------------------

sp0FirstRow:
		moveq	#0,d4
		move.b	1(a5),d4		; tile
		moveq	#8-1,d5			; rows - 1
		tst.w	ppuSprWide(a4)
		beq.s	.small
		moveq	#16-1,d5		; 8x16: bit 0 picks the table
		lsr.w	#1,d4
		bcc.s	.big
		addi.w	#$1000/32,d4
.big:
		lsl.w	#5,d4
		bra.s	.addr
.small:
		lsl.w	#4,d4
		btst	#6,ppuChrBank+1(a4)	; $2000 bit 3: sprites at $1000
		beq.s	.addr
		addi.w	#$1000,d4
.addr:
		movem.l	d0-d1/a0,-(sp)
		lea	(a3,d4.w),a0
		move.w	d4,d0			; MMC3: a 1 KB the copy is out of
		rol.w	#6,d0			; date for (chrStale; bits 2-0 =
		btst	d0,chrStale+1(a4)	; d4 / 1 KB)? Then from its bank
		beq.s	.copy
		andi.w	#7,d0
		lsl.w	#2,d0
		lea	chrSlotPtr(a4),a0
		movea.l	(a0,d0.w),a0
		andi.w	#$3FF,d4
		adda.w	d4,a0
.copy:
	; four rows at a time: a long of each plane, ORed (rows 8-15 are the
	; next tile's)
		tst.b	2(a5)			; vertically flipped: from the bottom
		bmi.s	.flip
		moveq	#0,d0
		move.l	(a0),d4
		or.l	8(a0),d4
		bne.s	.first
		moveq	#4,d0
		move.l	4(a0),d4
		or.l	12(a0),d4
		bne.s	.first
		cmpi.w	#7,d5			; (8x8: no more)
		beq.s	.none
		moveq	#8,d0
		move.l	16(a0),d4
		or.l	24(a0),d4
		bne.s	.first
		moveq	#12,d0
		move.l	20(a0),d4
		or.l	28(a0),d4
		beq.s	.none
.first:					; the first of rows d0 to d0+3 with a pixel
		swap	d4
		tst.w	d4
		bne.s	.first2
		addq.w	#2,d0
		swap	d4
.first2:
		cmpi.w	#$100,d4
		bcc.s	.down
		addq.w	#1,d0
		bra.s	.down
.flip:
		cmpi.w	#7,d5
		beq.s	.flip8
		moveq	#12,d1
		move.l	20(a0),d4
		or.l	28(a0),d4
		bne.s	.last
		moveq	#8,d1
		move.l	16(a0),d4
		or.l	24(a0),d4
		bne.s	.last
.flip8:
		moveq	#4,d1
		move.l	4(a0),d4
		or.l	12(a0),d4
		bne.s	.last
		moveq	#0,d1
		move.l	(a0),d4
		or.l	8(a0),d4
		beq.s	.none
.last:					; the last of rows d1 to d1+3 with a pixel
		addq.w	#3,d1
		tst.w	d4
		bne.s	.last2
		subq.w	#2,d1
		swap	d4
.last2:
		tst.b	d4
		bne.s	.last1
		subq.w	#1,d1
.last1:
		move.w	d5,d0			; rows below it
		sub.w	d1,d0
		bra.s	.down
.none:
		move.w	#$FF,ppuSp0Ypos(a4)	; all transparent
		bra.s	.done
.down:
		moveq	#0,d4
		move.b	(a5),d4			; Y
		add.w	d0,d4
		cmpi.w	#$EE,d4
		bls.s	.y_ok
		move.w	#$EE,d4
		cmpi.b	#$EF,(a5)		; hidden stays hidden
		bcs.s	.y_ok
		move.w	#$FF,d4
.y_ok:
		move.w	d4,ppuSp0Ypos(a4)
.done:
		movem.l	(sp)+,d0-d1/a0
		rts

APU_OAMDMA:
		movem.l	d0-d3/d7/a3/a6,-(sp)	; d7: handlers leave its upper bits clear
		lsl.w	#8,d7
		move.w	ppuOamUnk(a4),d6
		eori.w	#1,d6
		move.b	ppuOamAddr(a4,d6.w),d7
		lea	(a2,d7.w),a5
		move.w	d7,sprOam(a4)		; (sprRemode)
		bsr	sp0FirstRow

	; NES OAM (Y, tile, attributes, X) to the MD's sprite table. Only
	; sprites that can show are listed (the NES hides Y >= $EF, the MD
	; shows NES lines up to 231), so the list and its DMA are shorter.
	; It goes in the table for this game frame (sprWrite): MD_Vint shows
	; the previous frame's sprites while it shows that frame's scroll.
		lea	vdpSprData(a4),a3
		adda.w	sprWrite(a4),a3
		lea	(oamAttr).l,a6		; MD tiles $100: table 0, $200: table 1
		moveq	#1,d4			; 8x16: tile bit 0 picks the table
		move.w	ppuSprWide(a4),sprMode(a4)	; (sprRemode)
		bne.s	.tall
		moveq	#0,d4			; 8x8: $2000 bit 3 does
		btst	#6,ppuChrBank+1(a4)
		beq.s	.tall
		move.w	#$40,sprMode(a4)
		lea	(oamAttr1).l,a6
.tall:
		move.w	ppuSprWide(a4),d6
		addq.w	#1,d6			; size, and the link to the next sprite
		moveq	#$79,d0			; NES line L+1 is MD line L-8, +128
		move.w	#$80,d1
		moveq	#0,d2
		if MMC3_IRQ
		move.w	sprHideY(a4),d5		; Y $E7 on (or below the split): hidden
		else
		moveq	#$E7-$100,d5		; Y $E7 on: hidden
		endif
	; unrolled: a hidden sprite (most of them, often) is a compare and a
	; branch
oamSpr		set	0
		rept	64
		if (oamSpr==62)&&FPS
		tst.w	fpsOn(a4)		; the counter takes the last two slots
		bne.w	.listed
		endif
		cmp.b	oamSpr*4(a5),d5		; Y at d5 on: hidden
		bls.s	+
		move.b	oamSpr*4(a5),d2		; Y
		move.w	d2,d7
		add.w	d0,d7
		move.w	d7,(a3)+
		move.w	d6,(a3)+
		addq.w	#1,d6
		move.b	oamSpr*4+1(a5),d2	; tile
		move.w	d2,d7			; 8x16, an odd one: table 1 ($100
		and.w	d4,d7			; on) and the even tile, + $FF
		neg.b	d7
		add.w	d2,d7
		moveq	#0,d3
		move.b	oamSpr*4+2(a5),d3	; attributes
		add.w	d3,d3
		add.w	(a6,d3.w),d7
		move.w	d7,(a3)+
		move.b	oamSpr*4+3(a5),d2	; X
		move.w	d2,d7
		add.w	d1,d7
		move.w	d7,(a3)+
+
oamSpr		set	oamSpr+1
		endm
.listed:
		lea	vdpSprData(a4),a6
		adda.w	sprWrite(a4),a6
		cmpa.l	a6,a3
		bne.s	.end_list
		clr.l	(a3)+			; none: one sprite above the screen
		clr.l	(a3)+
.end_list:
		sf	-5(a3)			; the last one ends the list,
		if FPS
		tst.w	fpsOn(a4)
		beq.s	.no_counter
		move.b	#fpsSprite,-5(a3)	; or links to the FPS counter
.no_counter:
		endif
		suba.l	a6,a3
		move.l	a3,d7
		lsr.w	#1,d7
		move.w	d7,vdpSprWords-vdpSprData(a6)	; for the DMA (MD_Vint)
		move.w	sprWrite(a4),sprLatest(a4)
		movem.l	(sp)+,d0-d3/d7/a3/a6
		emuNext

; ----------------------------------------------------------------
; The sprite size or 8x8 table changed ($2000) since this game frame's
; OAM DMA: the list it made goes by the new ones. A NES takes both as
; it draws, so the ones set after the DMA count. Contra and Castlevania
; write $2000 = 0 before the DMA in their NMI handler and their 8x16
; sprites' $2000 after it, and FamiDrive showed their sprites' top
; halves only.
;
; d4 - the new mode (as sprMode)
; ----------------------------------------------------------------

sprRemode:
		move.w	sprLatest(a4),d5	; no DMA this game frame yet: the
		cmp.w	sprWrite(a4),d5		; next one takes the new mode
		bne.w	.none
		movem.l	d0-d3/a0/a5,-(sp)
		move.w	sr,-(sp)
		move.w	#$2700,sr		; (as MD_Vint may show this list)
		move.w	sprMode(a4),d0
		move.w	d4,sprMode(a4)
		move.w	#$100,d1		; new tiles' base: table 0
		cmpi.w	#$40,d4
		bne.s	.base
		move.w	#$200,d1		; table 1
.base:
		lea	vdpSprData(a4),a0
		adda.w	d5,a0
		move.w	vdpSprWords-vdpSprData(a0),d3
		lsr.w	#2,d3			; sprites listed
		subq.w	#1,d3
		bcs.s	.listed
.sprite:
		move.w	4(a0),d2		; tile: back to the NES's
		move.w	d2,d5
		andi.w	#$F800,d5		; (priority, palette, flips)
		andi.w	#$7FF,d2
		cmpi.w	#$100,d0
		bne.s	.old_small
		subi.w	#$100,d2		; 8x16: table 1's are odd ($1FF + tile)
		btst	#8,d2
		beq.s	.new
		subi.w	#$FF,d2
		bra.s	.new
.old_small:
		andi.w	#$FF,d2
.new:
		bclr	#0,2(a0)		; (8x8)
		cmpi.w	#$100,d4
		bne.s	.new_small
		bset	#0,2(a0)		; 8x16
		btst	#0,d2
		beq.s	.new_small
		addi.w	#$FF,d2
.new_small:
		add.w	d1,d2
		or.w	d5,d2
		move.w	d2,4(a0)
		addq.w	#8,a0
		dbf	d3,.sprite
.listed:
		move.w	sprOam(a4),d5		; and sprite 0's first opaque row
		lea	(a2,d5.w),a5
		bsr	sp0FirstRow
		move.w	(sp)+,sr
		movem.l	(sp)+,d0-d3/a0/a5
.none:
		rts

; NES sprite attributes to the MD's: priority (inverted: the NES's bit
; puts the sprite behind the background), palette, vertical and
; horizontal flip, and the first tile of the sprite tile set: $100
; for table 0 (and 8x16 sprites, added to the tile), $200 for table 1
oamAttrs	macro tiles
oamAttrI	set	0
		rept	256
		dc.w	tiles|(((~oamAttrI)&$20)<<10)|((oamAttrI&3)<<13)|((oamAttrI&$C0)<<5)
oamAttrI	set	oamAttrI+1
		endm
		endm
oamAttr:	oamAttrs $100
oamAttr1:	oamAttrs $200
