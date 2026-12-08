; ====================================================================
; ----------------------------------------------------------------
; Recompiled code support (RECOMP=1)
;
; tools/recomp6502.py translates the game's 6502 code into 68000
; code (out/recomp.asm) that runs instead of the interpreter. It
; keeps the interpreter's registers (see emuLoop) and calls the
; same memory, PPU and APU handlers, which end with an rts in this
; build (emuNext); so do the interpreter's instructions' routines,
; which rcInterpStep calls in turn. (RAM_EmuLoop is an rts too.)
;
; MMC1 32 KB at a time (MMC1_32K): each bank's rcTable is for all of
; $8000-$FFFF, and there is no fixed bank's.
;
; Banked PRG (PRG_BANKED): each bank's code has its own rcTable,
; for $8000-$BFFF while it's at $8000 (rcCurTable, set by
; prgSwitch); the fixed bank's rcTable is for $C000-$FFFF.
; MMC3 with 8 KB banks apart (PRG_8K): a bank's code at $A000 has an
; rcTable for $A000-$BFFF (rcCurTable, less $8000) and one at R6's
; place (PRG_R6: $C000 in PRG mode 1, $8000 in mode 0) for its 8 KB
; (rcCurTableC), set by rcPrgSlot; the fixed code's is for $8000-
; $9FFF, then $E000-$FFFF (mode 1), or $C000-$FFFF (mode 0): each
; by the address's low 14 bits. Translated code reads PRG through
; R7's frame (a1, a0 = a1+$8000), but in R6's 8 KB through R6's
; (prgFrameC, rcFrameC = prgFrameC+$8000).
; Translated code reads and writes PRG RAM at rcWram+addr(a4).
; ----------------------------------------------------------------

rcWram		equ RAM_Fami_WRAM-RAM_Fami_Emu-$6000

rcStart:
		move.l	sp,(RAM_RcStack).l
		clr.w	rcNestPc(a4)		; no copy's NMI out (rcNmiIn)
		move.w	#$4E75,(RAM_EmuLoop).l	; rts
		lea	(RAM_RcRet).w,a5	; return caches: none kept (an RTS to
		move.w	#2*120-1,d5		; $0000 would find rcDispatch)
.ret_cache:
		clr.w	(a5)+
		move.l	#rcDispatch,(a5)+
		dbf	d5,.ret_cache
		if PRG_8K
		moveq	#7,d5			; the code of R7's bank at $A000 and
		move.l	a1,d6			; of R6's (and rcFrameC)
		bsr.s	.slot
		moveq	#6,d5
		move.l	prgFrameC(a4),d6
		bsr.s	.slot
		movea.l	a1,a0			; translated code reads PRG through a0
		adda.l	#$8000,a0
		bra.s	.go
.slot:
		subi.l	#PRG_FRAMES,d6		; its bank: frame / 32 KB
		add.l	d6,d6
		swap	d6
		bra.w	rcPrgSlot
.go:
		elseif CODE_6000
		move.l	a1,d4			; (mapper 40: one table for $6000-$FFFF,
		subi.l	#PRG_IMAGES,d4		; and the bank at $C000's own)
		lsr.l	#8,d4			; image / $8000 * 4
		lsr.l	#5,d4
		lea	(rcBankTables).l,a5
		move.l	(a5,d4.w),rcCurTable(a4)
		movea.l	a1,a0
		adda.l	#$8000,a0
		elseif PRG_BANKED
		move.l	a1,d4			; the code of the bank at $8000
		subi.l	#PRG_IMAGES,d4
		lsr.l	#8,d4			; image / $8000 * 4
		lsr.l	#5,d4
		lea	(rcBankTables).l,a5
		move.l	(a5,d4.w),rcCurTable(a4)
		movea.l	a1,a0			; translated code reads PRG through a0
		adda.l	#$8000,a0
		else
		lea	(RAM_Fami_ROM+$8000).l,a0	; translated code reads PRG through a0
		endif
		move.w	#rcVecReset,d4		; falls into rcDispatch

; ----------------------------------------------------------------
; Jump to the code for a 6502 address
;
; d4.w - 6502 address
;
; Routines called with the 68000's jsr (see routine_body in
; tools/recomp6502.py) may leave through here, after an NMI or a
; computed jump; their return addresses are dropped.
; ----------------------------------------------------------------

rcDispatch:
		movea.l	(RAM_RcStack).w,sp
		if PRG_8K
		moveq	#0,d5
		move.w	d4,d5
		bpl.s	.ram			; below $8000
		lsl.w	#2,d5			; the offset in 8 KB, x 4 (and bit 15
		if MMC5				; for $A000 and $E000); out went bit
		bcc.s	.a			; 14 (C) and bit 13 is bit 15 (N)
		bmi.s	.e			; (MMC5: $8000-$BFFF, the 16 KB's code,
		movea.l	rcCurTableC(a4),a5	; by the offset in it x 4; $C000-$DFFF,
		bra.s	.look			; $5116's bank's; $E000-$FFFF, the
.e:						; fixed code's)
		lea	(rcTable-$8000).l,a5
		bra.s	.look
		elseif PRG_R6=$C000
		bcs.s	.c_e
		bmi.s	.a
		else
		bcs.s	.fixed			; ($C000-$FFFF)
		bmi.s	.a
		movea.l	rcCurTableC(a4),a5	; $8000-$9FFF: R6's bank's code
		bra.s	.look
		endif
		if MMC5=0
.fixed:
		lea	(rcTable).l,a5		; $8000-$9FFF, $E000-$FFFF: the fixed code
		bra.s	.look			; (mode 0: $C000-$FFFF)
		if PRG_R6=$C000
.c_e:
		bmi.s	.fixed
		movea.l	rcCurTableC(a4),a5	; $C000-$DFFF: R6's bank's code
		bra.s	.look
		endif
		endif
.a:
		movea.l	rcCurTable(a4),a5	; $A000-$BFFF: R7's (less $8000)
.look:
		move.l	(a5,d5.l),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.interpret:
		move.w	d4,d6			; not translated: interpret it, in its
		andi.w	#$7FFF,d6		; frame (prgPc)
		bsr.w	prgPc
		bra.w	rcInterp
		elseif MMC1_32K
		moveq	#0,d5
		move.w	d4,d5
		bpl.s	.ram			; below $8000
		andi.w	#$7FFF,d5		; MMC1 32 KB at a time: all of it is
		lsl.l	#2,d5			; the bank's (rcCurTable)
		movea.l	rcCurTable(a4),a5
		move.l	(a5,d5.l),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.interpret:
		andi.l	#$7FFF,d4		; not translated: interpret it, in
		movea.l	a1,a0			; the image
		adda.l	d4,a0
		bra.s	rcInterp
		elseif CODE_6000
		moveq	#0,d5			; mapper 40: code at $6000-$FFFF, in
		move.w	d4,d5			; one table, and the bank at $C000's
		cmpi.w	#$6000,d5		; own at $C000-$DFFF in its table
		bcs.s	.ram			; (rcCurTable)
		subi.w	#$6000,d5
		lsl.l	#2,d5
		lea	(rcTable).l,a5
		move.l	(a5,d5.l),d5
		beq.s	.bank
		movea.l	d5,a5
		jmp	(a5)
.bank:
		move.w	d4,d5
		subi.w	#$C000,d5
		cmpi.w	#$2000,d5
		bcc.s	.interpret
		lsl.w	#2,d5
		movea.l	rcCurTable(a4),a5
		move.l	(a5,d5.w),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.interpret:
		move.w	d4,d6
		jsr	(pcGo).l
		bra.w	rcInterp
		elseif PRG_BANKED
		moveq	#0,d5
		move.w	d4,d5
		bpl.s	.ram			; below $8000
		lsl.w	#2,d5			; the offset in a 16 KB bank, x 4
		bcs.s	.fixed			; (out went bit 14)
		movea.l	rcCurTable(a4),a5	; $8000-$BFFF: the bank at $8000's
		move.l	(a5,d5.l),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.fixed:
		lea	(rcTable).l,a5		; $C000-$FFFF: the fixed bank's code
		move.l	(a5,d5.l),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.interpret:
		andi.l	#$7FFF,d4		; not translated: interpret it, in
		movea.l	a1,a0			; the image
		adda.l	d4,a0
		bra.s	rcInterp
		else
		cmpi.w	#$8000,d4
		bcs.s	.ram
		andi.l	#rcPrgMask,d4
		lsl.l	#2,d4
		lea	(rcTable).l,a5
		move.l	(a5,d4.l),d5
		beq.s	.interpret
		movea.l	d5,a5
		jmp	(a5)
.interpret:
		lsr.l	#2,d4			; not translated: interpret it
		movea.l	a1,a0
		adda.l	d4,a0
		bra.s	rcInterp
		endif

	; code in RAM: a JMP written there (a common way to make a jump
	; table) goes straight to its target, anything else is interpreted
.ram:
		andi.w	#$7FF,d4
		cmpi.b	#$4C,(a2,d4.w)
		bne.s	.ram_code
		move.b	2(a2,d4.w),d5
		lsl.w	#8,d5
		move.b	1(a2,d4.w),d5
		move.w	d5,d4
		bra.s	rcDispatch
.ram_code:
		movea.l	a2,a0
		adda.w	d4,a0

; ----------------------------------------------------------------
; Interpret code that wasn't translated, one instruction at a time,
; until it reaches an entry of translated code (rcSafe): elsewhere
; the translated code may count on what the code before it left,
; such as the carry in the X flag.
;
; a0 - 6502 PC (in the PRG copy or RAM, like the interpreter)
; ----------------------------------------------------------------

rcInterp:					; (each instruction's routine is called,
rcInterpStep:					; and returns: emuNext)
		if PRG_8K
		move.l	a0,d4			; 6502 address of the next instruction:
		cmpi.l	#$400000,d4		; in PRG (not RAM), a0's low 15 bits
		bcc.s	.in_ram			; (its frame is 32 KB aligned)
		ori.w	#$8000,d4
		if MMC5
		tst.l	FamiMdVint(a4)		; (and MMC5's IRQ: mmc5IrqArm)
		else
		tst.w	FamiMdVint(a4)
		endif
		bne.s	.vblank
		moveq	#0,d5			; translated? (as rcDispatch)
		move.w	d4,d5
		lsl.w	#2,d5
		if MMC5
		bcc.s	.a			; (MMC5: the 16 KB's table, not less
		bmi.s	.e			; $8000)
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
.e:
		lea	(rcTable-$8000).l,a5	; (its rcSafe at rcTable-4)
		move.l	(a5,d5.l),d6
		beq.s	.step
		movea.l	$7FFC(a5),a5
		bra.s	.safe
.a:
		movea.l	rcCurTable(a4),a5
.look:
		elseif PRG_R6=$C000
		bcs.s	.c_e
		bmi.s	.a
		else
		bcs.s	.fixed
		bmi.s	.a
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
		endif
		if MMC5=0
.fixed:
		lea	(rcTable).l,a5
		bra.s	.look
		if PRG_R6=$C000
.c_e:
		bmi.s	.fixed
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
		endif
.a:
		movea.l	rcCurTable(a4),a5	; (less $8000: its rcSafe at $7FFC)
		move.l	(a5,d5.l),d6
		beq.s	.step
		movea.l	$7FFC(a5),a5
		bra.s	.safe
.look:
		endif
		else
		if CODE_6000
		jsr	(pcOf).l		; 6502 address of the next instruction
		cmpi.w	#$6000,d4		; (mapper 40: PRG-ROM at $6000 too)
		bcs.w	.in_ram
		tst.w	FamiMdVint(a4)
		bne.w	.vblank
		else
		move.l	a0,d4			; 6502 address of the next instruction
		sub.l	a1,d4
		cmpi.l	#$8000,d4
		bcc.s	.in_ram
		ori.w	#$8000,d4
		tst.w	FamiMdVint(a4)
		bne.s	.vblank
		endif
		move.l	d4,d5			; translated?
		if MMC1_32K
		movea.l	rcCurTable(a4),a5	; (MMC1, 32 KB: all of it the bank's)
		andi.l	#$7FFF,d5
		lsl.l	#2,d5
		elseif CODE_6000
		andi.l	#$FFFF,d5		; ($6000-$FFFF: one table, and the
		subi.l	#$6000,d5		; bank at $C000's for its own code)
		lsl.l	#2,d5
		lea	(rcTable).l,a5
		move.l	(a5,d5.l),d6
		bne.s	.m40_found
		subi.l	#($C000-$6000)*4,d5
		cmpi.l	#$2000*4,d5
		bcc.s	.step
		movea.l	rcCurTable(a4),a5
		move.l	(a5,d5.l),d6
		beq.s	.step
		movea.l	-4(a5),a5
		move.w	d4,d5
		subi.w	#$C000,d5
		bra.s	.m40_safe
.m40_found:
		movea.l	-4(a5),a5
		move.w	d4,d5
		subi.w	#$6000,d5
.m40_safe:
		lsr.w	#3,d5
		btst	d4,(a5,d5.w)
		bne.s	.translated
		bra.s	.step
		elseif PRG_BANKED
		lea	(rcTable).l,a5		; $C000-$FFFF: the fixed bank's code
		btst	#14,d5
		bne.s	.fixed
		movea.l	rcCurTable(a4),a5	; $8000-$BFFF: the bank at $8000's
.fixed:
		andi.l	#$3FFF,d5
		lsl.l	#2,d5
		else
		andi.l	#rcPrgMask,d5
		lsl.l	#2,d5
		lea	(rcTable).l,a5
		endif
		endif
		move.l	(a5,d5.l),d6		; translated,
		beq.s	.step
		movea.l	-4(a5),a5		; and an entry? (rcSafe: a bit for
.safe:						; each address, by its offset, set at
		move.w	d4,d5			; entries)
		if CODE_6000
		subi.w	#$6000,d5
		elseif PRG_BANKED&&(MMC1_32K=0)
		andi.w	#$3FFF,d5
		else
		andi.w	#rcPrgMask,d5
		endif
		lsr.w	#3,d5
		btst	d4,(a5,d5.w)
		bne.s	.translated
.step:
		clr.w	d4
		move.b	(a0)+,d4
		add.w	d4,d4
		lea	(mosCpu).l,a5
		move.w	(a5,d4.w),d6
		jsr	(a5,d6.w)
		bra.w	rcInterpStep

.in_ram:
		move.l	a0,d4
		sub.l	a2,d4
		if MMC5
		tst.l	FamiMdVint(a4)		; (and MMC5's IRQ)
		else
		tst.w	FamiMdVint(a4)
		endif
		beq.s	.step
.vblank:					; rcNmi may enter translated code
		move.w	rcNmiInterp(a4),-(sp)	; (and its RTI go on interpreting
		move.w	#1,rcNmiInterp(a4)	; here, rcRti; one the NMI handler
		move.l	a0,-(sp)		; is in keeps its own), which reads
		if PRG_BANKED			; PRG through a0, as .translated
		movea.l	a1,a0
		adda.l	#$8000,a0
		else
		lea	(RAM_Fami_ROM+$8000).l,a0
		endif
		jsr	rcNmi
		movea.l	(sp)+,a0		; no NMI taken: carry on
		move.w	(sp)+,rcNmiInterp(a4)
		if MMC5
		bra.s	.step			; (MMC5: its IRQ, to come, still there:
						; the instruction first)
		else
		bra.w	rcInterp
		endif

.translated:
		if PRG_BANKED
		movea.l	a1,a0
		adda.l	#$8000,a0
		else
		lea	(RAM_Fami_ROM+$8000).l,a0
		endif
		movea.l	d6,a5
		jmp	(a5)

; ----------------------------------------------------------------
; An RTS with a return cache (one tools/recomp6502.py can't guess the
; returns of): as rcDispatch, keeping the code it finds there for the
; next time, unless that can change: below $8000, or for an RTS in the
; fixed bank's code (rcDispatchCF), $8000-$BFFF, whose code goes by
; the bank there then. (A bank's RTS returns to its own code there.)
; A cache keeps the last two: an address and its code, twice; the new
; one goes first, the first second.
;
; d4.w - 6502 address
; a5 - its cache + 2: the first address before, its code at (a5)
; ----------------------------------------------------------------

		if PRG_8K&&(PRG_R6=$8000)
; MMC3 PRG mode 0, 8 KB banks apart: the fixed code's RTSs
; (rcDispatchCF) keep none to $8000-$BFFF, an $A000 bank's
; (rcDispatchCA) none to $8000-$9FFF, an $8000 bank's (rcDispatchCC)
; none to $A000-$BFFF.
rcDispatchCF:
		btst	#14,d4
		beq.w	rcDispatch
		bra.s	rcDispatchC
rcDispatchCA:
		move.w	d4,d5			; (as rcDispatch: C bit 14, N bit 13)
		lsl.w	#2,d5
		bcs.s	rcDispatchC
		bpl.w	rcDispatch		; $8000-$9FFF
		bra.s	rcDispatchC
rcDispatchCC:
		move.w	d4,d5
		lsl.w	#2,d5
		bcs.s	rcDispatchC
		bmi.w	rcDispatch		; $A000-$BFFF
		elseif MMC5
; MMC5: the fixed code's RTSs (rcDispatchCF) keep none to $8000-$DFFF,
; the 16 KB at $8000's (rcDispatchCA) none to $C000-$DFFF, the bank at
; $C000's (rcDispatchCC) none to $8000-$BFFF.
rcDispatchCF:
		move.w	d4,d5			; (as rcDispatch: C bit 14, N bit 13)
		lsl.w	#2,d5
		bcc.w	rcDispatch		; $8000-$BFFF
		bpl.w	rcDispatch		; $C000-$DFFF
		bra.s	rcDispatchC
rcDispatchCA:
		move.w	d4,d5
		lsl.w	#2,d5
		bcc.s	rcDispatchC
		bpl.w	rcDispatch		; $C000-$DFFF
		bra.s	rcDispatchC
rcDispatchCC:
		move.w	d4,d5
		lsl.w	#2,d5
		bcc.w	rcDispatch		; $8000-$BFFF
		elseif PRG_8K
; MMC3 PRG mode 1: the fixed code's RTSs (rcDispatchCF) keep none
; to $A000-$DFFF, an $A000 bank's (rcDispatchCA) none to $C000-
; $DFFF, a $C000 bank's (rcDispatchCC) none to $A000-$BFFF.
rcDispatchCF:
		move.w	d4,d5			; (as rcDispatch: C bit 14, N bit 13)
		lsl.w	#2,d5
		bcs.s	.c_e
		bmi.w	rcDispatch		; $A000-$BFFF
		bra.s	rcDispatchC
.c_e:
		bpl.w	rcDispatch		; $C000-$DFFF
		bra.s	rcDispatchC
rcDispatchCA:
		move.w	d4,d5
		lsl.w	#2,d5
		bcc.s	rcDispatchC
		bpl.w	rcDispatch		; $C000-$DFFF
		bra.s	rcDispatchC
rcDispatchCC:
		move.w	d4,d5
		lsl.w	#2,d5
		bcs.s	rcDispatchC
		bmi.w	rcDispatch		; $A000-$BFFF
		else
rcDispatchCF:
		if MMC1_32K			; (MMC1, 32 KB: nothing is fixed)
		bra.w	rcDispatch
		elseif CODE_6000		; (mapper 40: the bank at $C000's code
		elseif PRG_BANKED		; isn't translated: no entries there)
		btst	#14,d4
		beq.w	rcDispatch
		endif
		endif
rcDispatchC:
		tst.w	d4
		bpl.w	rcDispatch
		move.l	a5,d6
		movea.l	(RAM_RcStack).w,sp
		moveq	#0,d5
		move.w	d4,d5
		if PRG_8K
		lsl.w	#2,d5			; (as rcDispatch)
		if MMC5
		bcc.s	.a
		bmi.s	.e
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
.e:
		lea	(rcTable-$8000).l,a5
		bra.s	.look
		elseif PRG_R6=$C000
		bcs.s	.c_e
		bmi.s	.a
		else
		bcs.s	.fixed
		bmi.s	.a
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
		endif
		if MMC5=0
.fixed:
		lea	(rcTable).l,a5
		bra.s	.look
		if PRG_R6=$C000
.c_e:
		bmi.s	.fixed
		movea.l	rcCurTableC(a4),a5
		bra.s	.look
		endif
		endif
.a:
		movea.l	rcCurTable(a4),a5
.look:
		elseif MMC1_32K
		andi.w	#$7FFF,d5
		lsl.l	#2,d5
		movea.l	rcCurTable(a4),a5
		elseif CODE_6000
		subi.w	#$6000,d5		; (mapper 40: $8000-$FFFF here)
		lsl.l	#2,d5
		lea	(rcTable).l,a5
		elseif PRG_BANKED
		lsl.w	#2,d5
		bcs.s	.fixed
		movea.l	rcCurTable(a4),a5
		bra.s	.look
.fixed:
		lea	(rcTable).l,a5
.look:
		else
		andi.w	#rcPrgMask,d5
		lsl.l	#2,d5
		lea	(rcTable).l,a5
		endif
		move.l	(a5,d5.l),d5
		beq.w	rcDispatch		; not translated
		movea.l	d6,a5
		move.w	-2(a5),4(a5)
		move.l	(a5),6(a5)
		move.w	d4,-2(a5)
		move.l	d5,(a5)
		movea.l	d5,a5
		jmp	(a5)

; ----------------------------------------------------------------
; NMI checks, on backward jumps
;
; d4.w - 6502 address the code continues at
; Returns if no NMI is taken, else jumps to the NMI handler.
;
; Each VBlank makes an NMI due (nmiCredit, MD_Vint). In a loop that
; waits for VBlank (one tools/recomp6502.py recognises) it's taken
; as soon as it's due: rcNmiWait (nmiWaitDue), or rcNmiIdle.
; Elsewhere (rcNmi, FamiMdVint) it comes at once, as on a NES, or,
; if the game took its last NMI waiting for it (nmiHold), when the
; game waits again, up to a frame later. A game whose frame needs a
; bit more than an MD frame then takes a bit more than one, instead
; of two: an NMI in the middle of its frame would make it wait for
; the next VBlank after finishing. NMIs keep VBlank's pace (music
; doesn't slow down): one a frame late (nmiCredit 2) comes wherever
; the game is, and the next ones come at once until the game takes
; one waiting again.
;
; rcNmiIdle is the check in a JMP-to-itself loop, where a game that
; runs in its NMI handler waits: each NMI taken there is a frame (FPS
; counter, emu/fps.asm). rcNmiCount counts them the same way in an
; MMC5 game's short loop that only stirs zero page (Castlevania III's
; random number), and takes them as rcNmi does, as the interpreter
; takes them there.
;
; In a routine's copy, called with the 68000's jsr, the checks are
; rcNmiIn, rcNmiWaitIn and rcNmiIdleIn (Gen.nmi_check): an NMI taken
; there comes back to the copy when its handler's RTI (or that of the
; IRQ rcRti takes right after it) goes on where the check was, at the
; same 6502 stack (rcNestPc), so the copy's caller needn't have pushed
; the 6502 return address. a5 is kept (a loop's fast copy reads
; through it), and rcDispatch in the handlers keeps the copy's 68000
; stack (RAM_RcStack). A handler that goes on anywhere else leaves the
; copy behind, as an NMI taken outside one does: the next NMI forgets
; it.
; ----------------------------------------------------------------

rcNmiIdle:
		if FPS
		tst.w	cpuFamiVint(a4)
		bne.s	rcNmiWait
		tst.w	ppuNmiFlag(a4)
		beq.s	rcNmiWait
		addq.w	#1,fpsIdle(a4)
		endif
rcNmiWait:
		moveq	#1,d5			; (nmiHold, if it's taken)
		bra.s	rcNmiTop
		if MMC5
rcNmiCount:
		if FPS
		tst.w	cpuFamiVint(a4)
		bne.s	rcNmi
		tst.w	ppuNmiFlag(a4)
		beq.s	rcNmi
		addq.w	#1,fpsIdle(a4)
		endif
		endif
rcNmi:
		moveq	#0,d5
rcNmiTop:
		moveq	#0,d7			; (taken: not returning)
		bra.s	rcNmiDue

rcNmiIdleIn:
		if FPS
		tst.w	cpuFamiVint(a4)
		bne.s	rcNmiWaitIn
		tst.w	ppuNmiFlag(a4)
		beq.s	rcNmiWaitIn
		addq.w	#1,fpsIdle(a4)
		endif
rcNmiWaitIn:
		moveq	#1,d5
		moveq	#1,d7			; (taken: back to the copy)
		bra.s	rcNmiDue
		if MMC5
rcNmiCountIn:
		if FPS
		tst.w	cpuFamiVint(a4)
		bne.s	rcNmiIn
		tst.w	ppuNmiFlag(a4)
		beq.s	rcNmiIn
		addq.w	#1,fpsIdle(a4)
		endif
		endif
rcNmiIn:
		moveq	#0,d5
		moveq	#1,d7
rcNmiDue:
		if CODE_6000
		tst.w	m40IrqOn(a4)		; mapper 40's IRQ (the checks look at
		beq.s	.no_m40			; it too: tst.l), taken as an NMI is,
		bsr.w	rcM40Due		; to the IRQ handler (.go)
		beq.s	.no_m40
		jsr	m40IrqTaken
		move.w	#1,m40Taking(a4)
		bra.w	.take
.no_m40:
		elseif MMC5
		tst.w	mmc5IrqArm(a4)		; MMC5's IRQ, yet to come this frame
		beq.s	.no_mmc5		; (the checks look at it too: tst.l),
		bsr.w	rcMmc5Due		; taken as an NMI is, to the IRQ handler
		beq.s	.no_mmc5		; (.go)
		move.w	#1,mmc5Taking(a4)
		bra.w	.take
.no_mmc5:
		endif
		if CODE_6000||MMC5
		tst.w	d5			; then the NMI, if that's due
		bne.s	.wait
		tst.w	FamiMdVint(a4)
		bne.s	.nmi_due
		rts
.wait:
		tst.w	nmiWaitDue(a4)
		bne.s	.nmi_due
		rts
.nmi_due:
		endif
		clr.w	FamiMdVint(a4)
		clr.w	nmiWaitDue(a4)
		move.w	#$80,ppuStatus(a4)
		tst.w	cpuFamiVint(a4)		; already in the NMI handler: the
		beq.s	.first			; next NMI when it returns (rcRti),
		bclr	#7,ppuSp0Wait(a4)	; unless the handler waits for a
		beq.w	.late			; sprite 0 hit that this NMI must end
		tst.w	ppuNmiFlag(a4)		; (rdPPU_Status): taken in it, as on
		beq.w	.late			; a NES
		clr.w	vbLate(a4)
		bra.s	.on
.first:
		tst.w	ppuNmiFlag(a4)
		beq.w	.none
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in MMC3's IRQ handler: when its
		beq.s	.not_irq		; last returns (rcRti), as on a NES,
		addq.w	#1,irqVbls(a4)		; where it's long done by VBlank (one
		cmpi.w	#8,irqVbls(a4)		; taken in it splits its $8000/$8001
		bcs.w	.late			; pairs), unless it isn't after 8
.not_irq:
		endif
		if NMI_TAIL
		tst.b	nmiTail(a4)		; what the NMI handler left for after
		beq.s	.on			; its RTI (rcTailStart), or the game's
		cmpi.b	#17,nmiTail(a4)		; code doing it (nmiTailR6), still
		bcc.s	.tail_done		; runs: the NMI waits until it's done
		rts				; (as on a NES, where it's long done:
.tail_done:					; nmiTailEnd, nmiTailR6), unless after
						; 16 VBlanks it never is
		clr.b	nmiTail(a4)
		clr.b	nmiTailMain(a4)
		endif
.on:
		move.w	d5,nmiHold(a4)
		clr.b	(RAM_NmiVbls).w		; (MD_Vint: $2001)
		subq.w	#1,nmiCredit(a4)	; (one for each VBlank)
		bpl.s	.take
		clr.w	nmiCredit(a4)
.take:
		tst.w	cpuFamiVint(a4)		; (in the handler: the copy its own
		bne.s	.fresh			; NMI came in is still to go back to)
		tst.w	rcNestPc(a4)		; a copy's NMI whose handler went on
		beq.s	.fresh			; elsewhere: what rcDispatch goes
		move.l	a5,d6			; back to as it was before it
		movea.l	(RAM_RcStack).w,a5
		move.l	(a5),(RAM_RcStack).w
		movea.l	d6,a5
		clr.w	rcNestPc(a4)
.fresh:
		tst.w	d7
		bne.s	.nest
		addq.l	#4,sp			; not returning
		bra.s	.go
.nest:
		move.l	a5,-(sp)		; a routine's copy: kept, with a5
		move.l	rcNestPc(a4),-(sp)	; (and the copy the handler this one
		move.l	(RAM_RcStack).w,-(sp)	; is taken in came in: rcNestPc and
		move.l	sp,(RAM_RcStack).w	; rcNestSp), under where rcDispatch
						; goes back to (and that, for rcRti)
		move.w	d4,rcNestPc(a4)		; and where the RTI that comes back
		move.l	d3,d6			; to it goes on
		swap	d6
		move.w	d6,rcNestSp(a4)
.go:
		if CODE_6000
		tst.w	m40Taking(a4)
		beq.s	.nmi_go
		clr.w	m40Taking(a4)
		swap	d3			; mapper 40's IRQ: push the PC
		move.w	d4,d6
		lsr.w	#8,d6
		move.b	d6,(a2,d3.w)
		subq.b	#1,d3
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		jsr	famiGetP		; and P, B clear
		andi.b	#$EF,d5
		swap	d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)
		jmp	(rcVecIrqGo).l		; (its code, recomp6502.py)
.nmi_go:
		elseif MMC5
		tst.w	mmc5Taking(a4)
		beq.s	.nmi_go
		clr.w	mmc5Taking(a4)
		swap	d3			; MMC5's IRQ: push the PC
		move.w	d4,d6
		lsr.w	#8,d6
		move.b	d6,(a2,d3.w)
		subq.b	#1,d3
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		jsr	famiGetP		; and P, B clear
		andi.b	#$EF,d5
		swap	d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)
		jmp	(rcVecIrqGo).l		; (its code, recomp6502.py)
.nmi_go:
		move.w	mmc5IrqArm(a4),mmc5IrqLeft(a4)	; (one yet to come: mmc5Commit)
		tst.w	mmc5IrqOn(a4)		; the NMI: MMC5's IRQ is to come each
		beq.s	.no_arm			; frame while it's on, at its line, from
		move.w	#1,mmc5IrqArm(a4)	; line 0 (as doVint has it)
		move.w	#1,mmc5IrqArmW(a4)
		move.w	vNmi(a4),d5
		addi.w	#21,d5
		cmp.w	mdLines(a4),d5
		bcs.s	.arm_clock
		sub.w	mdLines(a4),d5
.arm_clock:
		move.w	d5,mmc5ArmClock(a4)
.no_arm:
		endif
		if NMI_TAIL
		tst.w	cpuFamiVint(a4)			; where the handler's RTI comes back
		bne.s	.nested				; to, unless it goes on elsewhere
		move.w	d4,nmiRetPc(a4)			; (rcRti)
.nested:
		endif
		if MMC3_IRQ
		tst.w	cpuFamiVint(a4)			; (one taken in the handler: saved already)
		bne.s	.in_handler
		move.w	cpuInIrq(a4),irqNmiSave(a4)	; (the NMI handler's writes are above the split)
		clr.w	cpuInIrq(a4)
.in_handler:
		endif
		addq.w	#1,cpuFamiVint(a4)		; (how many NMI handlers deep)
		jsr	ppuFrameStart
		if MMC5
		jsr	(mmc5Commit).l			; (the frame that ended, on screen)
		endif
		swap	d3			; push PC
		move.w	d4,d6
		lsr.w	#8,d6
		move.b	d6,(a2,d3.w)
		subq.b	#1,d3
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		jsr	famiGetP		; push P, B clear
		andi.b	#$EF,d5
		swap	d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)
		jmp	(rcVecNmiGo).l		; (its code, recomp6502.py)
.late:
		move.w	#1,vbLate(a4)
		rts
.none:
		clr.w	nmiCredit(a4)		; NMIs off: none due
		rts

		if NMI_TAIL
; ----------------------------------------------------------------
; The NMI handler's RTI (rcRti), to d4: not to where the NMI came, the
; handler changed its return address, to go on with its work there, and
; the next NMI waits for that to return (rcNmiDue, nmiTailEnd), as
; nmiTailStart has it for the interpreter (emu/cpu.asm)
; ----------------------------------------------------------------

rcTailStart:
		cmp.w	nmiRetPc(a4),d4
		beq.s	.no_tail
		move.b	#1,nmiTail(a4)
		clr.b	nmiTailMain(a4)
		move.l	d3,d6
		swap	d6
		move.b	d6,nmiRetSp(a4)
.no_tail:
		rts
		endif

; ----------------------------------------------------------------
; RTI, after the 6502 code popped P and the PC (d4)
;
; A game whose frame outlasts an MD frame would otherwise wait for
; the VBlank after next: each frame would take two. Its next NMI
; comes as soon as the handler returns instead (vbLate: a VBlank
; came while it ran), or when the game next waits for it (one due).
; (NMI_TAIL: when the handler's work after its RTI ends: nmiTailEnd.)
; ----------------------------------------------------------------

rcRti:
		if MMC5
		tst.w	mmc5InIrq(a4)		; MMC5's IRQ handler's RTI (as mos_RTI
		beq.s	.not_mmc5		; has it: not the NMI handler's)
		clr.w	mmc5InIrq(a4)
		bra.w	.back
.not_mmc5:
		endif
		if CODE_6000
		tst.w	m40InIrq(a4)		; mapper 40's IRQ handler's RTI (in the
		beq.s	.not_m40		; NMI handler: not that one's)
		clr.w	m40InIrq(a4)
		bra.w	.back
.not_m40:
		endif
		if MMC3_IRQ
		tst.w	cpuFamiVint(a4)		; the IRQ handler's (MMC3_IRQ): what's
		bne.s	.nmi			; below its line, as it set it
		tst.w	cpuInIrq(a4)
		beq.w	.resume
		jsr	splitNext		; the next one this frame, if the handler
		beq.s	.irq_last		; left one on
		move.w	irqInterp(a4),rcNmiInterp(a4)
		bra.w	rcIrq
.irq_last:
		clr.w	cpuInIrq(a4)
		jsr	splitDone
		move.w	irqInterp(a4),rcNmiInterp(a4)	; (on as the NMI handler's RTI went)
		tst.w	vbLate(a4)		; a VBlank came in the handlers
		beq.w	.resume			; (rcNmiDue): its NMI now
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
		move.w	#1,nmiWaitDue(a4)
		bra.w	.resume
.nmi:
		endif
		tst.w	cpuFamiVint(a4)
		beq.s	.outer
		subq.w	#1,cpuFamiVint(a4)	; of an NMI taken in the NMI handler
		bne.w	.back			; (rcNmiDue): back in that handler
		jsr	chrBgDue		; (the BG table its VBlank work picked)
.outer:
		if NMI_TAIL
		bsr.w	rcTailStart
		tst.b	nmiTail(a4)		; its work after the RTI holds NMIs:
		bne.s	.on_time		; those due come when it ends
		endif
		tst.w	nmiCredit(a4)
		beq.s	.none_due
		move.w	#1,nmiWaitDue(a4)
		cmpi.w	#2,nmiCredit(a4)	; a frame late: wherever the game is
		bcc.s	.now
.none_due:
		tst.w	vbLate(a4)
		beq.s	.on_time
.now:
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
		move.w	#1,nmiWaitDue(a4)
.on_time:
		if MMC3_IRQ
		move.w	irqNmiSave(a4),cpuInIrq(a4)	; (one that came in the IRQ handler
		bne.s	.resume				; goes back to it) MMC3's IRQ, as
.irq_due:						; irqDue takes it (emu/cpu.asm)
		tst.w	irqOn(a4)
		beq.s	.resume
		tst.w	ppuMaskOn(a4)
		beq.s	.resume
		tst.w	cpuModeIntDis(a4)
		beq.s	rcIrq
		move.w	#1,irqHeld(a4)		; (the I flag: ppuFrameStart)
.resume:
		endif
.back:
		tst.w	rcNestPc(a4)		; where a routine's copy took the NMI
		beq.s	.dispatch		; (rcNmiIn), at the same 6502 stack:
		cmp.w	rcNestPc(a4),d4		; back into the copy
		bne.s	.dispatch
		move.l	d3,d6
		swap	d6
		cmp.w	rcNestSp(a4),d6
		bne.s	.dispatch
		movea.l	(RAM_RcStack).w,sp
		move.l	(sp)+,(RAM_RcStack).w
		move.l	(sp)+,rcNestPc(a4)	; (none, or the outer handler's)
		movea.l	(sp)+,a5
		rts
.dispatch:
		tst.w	rcNmiInterp(a4)		; taken while interpreting (rcInterpStep):
		beq.w	rcDispatch		; go on interpreting there, as the code
		tst.w	cpuFamiVint(a4)		; there may be translated but not an
		bne.s	.interp			; entry (back in an outer NMI handler,
		clr.w	rcNmiInterp(a4)		; either may have been: for its RTI too)
.interp:
		tst.w	d4
		bpl.w	rcDispatch		; (in RAM: rcDispatch interprets it)
		if PRG_8K
		move.w	d4,d6
		andi.w	#$7FFF,d6
		bsr.w	prgPc
		elseif PRG_BANKED
		andi.l	#$7FFF,d4
		movea.l	a1,a0
		adda.l	d4,a0
		else
		andi.l	#rcPrgMask,d4
		movea.l	a1,a0
		adda.l	d4,a0
		endif
		bra.w	rcInterp

		if MMC3_IRQ
; ----------------------------------------------------------------
; MMC3's scanline IRQ (MMC3_IRQ), as irqDue and irqTake take it (emu/
; cpu.asm): from rcRti, or where translated code clears the I flag
; with CLI (rcIrqCli). Its RTI goes on at d4, where the code would
; have, and interprets there if it would have (irqInterp)
; ----------------------------------------------------------------

rcIrqCli:
		tst.w	ppuMaskOn(a4)
		beq.s	.no
		tst.w	cpuModeIntDis(a4)
		bne.s	.no
		tst.w	cpuInIrq(a4)
		bne.s	.no
		tst.w	cpuFamiVint(a4)
		bne.s	.no
		addq.l	#4,sp			; taken: not returning
		bra.s	rcIrq
.no:
		rts

rcIrq:
		move.w	rcNmiInterp(a4),irqInterp(a4)
		clr.w	rcNmiInterp(a4)
		swap	d3			; push the PC
		move.w	d4,d6
		lsr.w	#8,d6
		move.b	d6,(a2,d3.w)
		subq.b	#1,d3
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		jsr	famiGetP		; and P, B clear
		andi.b	#$EF,d5
		swap	d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)
		jsr	splitBegin
		jmp	(rcVecIrqGo).l		; (its code, recomp6502.py)
		endif

		if MMC5
; ----------------------------------------------------------------
; A nametable byte stored to $2007 (recomp6502.py, Gen.ppu_store):
; d4 its address ($2000-$3EFF), d7 the byte. Written (mmc5NtWrite) if
; the page its nametable has now holds another; else only the copy
; at a3, for reads, as mmc5NtWrite has it. Other translated code goes
; by that copy (unchanged: nothing to write), but here it needn't be
; what the page holds: a page shows in more than one nametable, and
; the game changes which ($5105). Uses d4-d7 and a5.
; ----------------------------------------------------------------

rcMmc5Nt:
		andi.w	#$2FFF,d4
		move.b	d7,(a3,d4.w)
		move.w	d4,d6
		rol.w	#6,d6
		andi.w	#3,d6			; its nametable
		add.w	d6,d6
		move.w	mmc5NtMap(a4),d5
		lsr.w	d6,d5
		andi.w	#3,d5			; its page
		move.w	d4,d6
		andi.w	#$3FF,d6		; where in it
		lea	(RAM_Fami_Ciram).l,a5
		subq.w	#1,d5
		bcs.s	.page			; (0)
		lea	$400(a5),a5
		beq.s	.page			; (1)
		lea	(RAM_Fami_ExRam).l,a5
		subq.w	#1,d5
		bne.s	.same			; (3: fill mode, nothing to write)
.page:
		cmp.b	(a5,d6.w),d7
		bne.w	mmc5NtWrite
.same:
		rts

; ----------------------------------------------------------------
; MMC5's scanline IRQ, from rcNmiDue while it's to come this frame
; (mmc5IrqArm): due (d6 and Z clear), as mmc5IrqCheck has it for the
; interpreter (md.asm), at its line ($5203) of lines counted from where
; the game turned it on (mmc5ArmClock), if the I flag lets it in; and
; then taken as there. Off, or at line 0 (never on a NES): not to come
; this frame. rcNmiDue takes it as it takes an NMI (in a routine's copy
; too: its RTI comes back there, rcRti), to the IRQ handler, its RTI
; going on at d4.
; ----------------------------------------------------------------

rcMmc5Due:
		tst.w	mmc5IrqOn(a4)
		beq.s	.off
		tst.w	mmc5IrqLine(a4)
		beq.s	.off
		tst.w	cpuModeIntDis(a4)
		bne.s	.no
		movem.l	d4-d5,-(sp)
		move.w	sr,-(sp)
		move.w	#$2700,sr
		jsr	ppuClock
		move.w	(sp)+,sr
		sub.w	mmc5ArmClock(a4),d5
		bpl.s	.since
		add.w	mdLines(a4),d5
.since:
		cmp.w	mmc5IrqLine(a4),d5
		bcs.s	.not_yet
		clr.w	mmc5IrqArm(a4)
		clr.w	mmc5IrqArmW(a4)
		jsr	(mmc5IrqSnap).l		; (the frame above its line: mmc5Commit)
		move.w	#$80,mmc5IrqPend(a4)
		move.w	#1,mmc5InIrq(a4)
		move.w	#2,ppuSp0State(a4)
		move.w	hsCurN(a4),hsHitN(a4)
		move.w	#1,mmc5Split(a4)
		movem.l	(sp)+,d4-d5
		moveq	#1,d6
		rts
.not_yet:
		movem.l	(sp)+,d4-d5
.no:
		moveq	#0,d6
		rts
.off:
		clr.w	mmc5IrqArm(a4)
		clr.w	mmc5IrqArmW(a4)
		moveq	#0,d6
		rts
		endif

		if CODE_6000
; ----------------------------------------------------------------
; Mapper 40's IRQ, from rcNmiDue while its counter runs: due (d6 and
; Z clear), as m40IrqCheck has it for the interpreter, 36 lines after
; the write that started it, if the I flag lets it in. rcNmiDue takes
; it as it takes an NMI (in a routine's copy too: its RTI comes back
; there, rcRti), to the IRQ handler, its RTI going on at d4.
; ----------------------------------------------------------------

rcM40Due:
		tst.w	cpuModeIntDis(a4)
		bne.s	.no
		movem.l	d4-d5,-(sp)
		jsr	ppuClock
		sub.w	m40IrqLine(a4),d5
		bpl.s	.since
		add.w	mdLines(a4),d5
.since:
		cmpi.w	#36,d5
		scc	d6			; (36 lines on: due)
		movem.l	(sp)+,d4-d5
		tst.b	d6
		rts
.no:
		moveq	#0,d6
		rts
		endif

; ----------------------------------------------------------------
; Read/write at a computed address
;
; d6.w - 6502 address
; d7 - value read / to write
;
; rcRead16P: rcRead16 for a (zp),Y read between two $2006 stores
; that translated code makes at once (recomp6502.py, Gen.pairs_2006).
; The first's byte is still to be written: the low byte of the word on
; the stack where the read's code calls this, unless bit 15 says it
; was. A PPU register sees it written first.
; ----------------------------------------------------------------

rcRead16P:
		cmpi.w	#$2000,d6
		bcs.w	rcRead16
		cmpi.w	#$4000,d6
		bcc.w	rcRead16
		tst.w	4(sp)
		bmi.w	rcRead16
		bset	#7,4(sp)		; (the second store writes alone)
		move.b	5(sp),d7
		move.w	d6,-(sp)
		jsr	wrPPU_Addr
		move.w	(sp)+,d6

rcRead16:
		cmpi.w	#$2000,d6
		bcc.s	.not_ram
		andi.w	#$7FF,d6
		move.b	(a2,d6.w),d7
		rts
.not_ram:
		tst.w	d6
		bpl.s	.io
		if PRG_8K
		if PRG_R6=$C000
		cmpi.w	#$C000,d6		; $C000-$DFFF: R6's bank, through
		bcs.s	.prg			; rcFrameC
		cmpi.w	#$E000,d6
		bcc.s	.prg
		else
		cmpi.w	#$A000,d6		; $8000-$9FFF: R6's bank, through
		bcc.s	.prg			; rcFrameC
		endif
		movea.l	rcFrameC(a4),a5
		move.b	(a5,d6.w),d7
		rts
.prg:
		endif
		move.b	(a0,d6.w),d7		; a0 = PRG copy + $8000
		rts
.io:
		if PRG_BANKED
		cmpi.w	#$6000,d6		; PRG RAM (always there: md.asm)
		bcs.s	.regs
		lea	(RAM_Fami_WRAM-$6000).l,a5
		move.b	(a5,d6.w),d7
		rts
.regs:
		endif
		move.w	d6,d4
		andi.w	#$FF,d4
		lsr.w	#8,d6
		bra	addr_Read

rcWrite16:
		cmpi.w	#$2000,d6
		bcc.s	.not_ram
		andi.w	#$7FF,d6
		move.b	d7,(a2,d6.w)
		rts
.not_ram:
		if PRG_BANKED
		cmpi.w	#$6000,d6		; PRG RAM (always there: md.asm)
		bcs.s	.regs
		tst.w	d6
		bmi.s	.regs
		lea	(RAM_Fami_WRAM-$6000).l,a5
		move.b	d7,(a5,d6.w)
		rts
.regs:
		endif
		move.w	d6,d4
		andi.w	#$FF,d4
		lsr.w	#8,d6
		bra	addr_Write		; (its handlers return: emuNext)

; ----------------------------------------------------------------
; Read from a controller port: $4016/$4017, or $4016,X and the
; like, which games use to read either pad. Saves the trip through
; addr_Read to APU_Input_1/2.
;
; d4.w - 6502 address - $4016 (0: $4016, 1: $4017)
; d7 - value read
; ----------------------------------------------------------------

rcReadPad:
		cmpi.w	#1,d4
		bhi.s	.other
		add.w	d4,d4
		move.w	cpuInputData(a4,d4.w),d7
		andi.w	#1,d7
		lsr	cpuInputData(a4,d4.w)
		rts
.other:
		move.w	d4,d6
		addi.w	#$4016,d6
		if PRG_BANKED
		bra.w	rcRead16		; (past the PRG RAM code)
		else
		bra.s	rcRead16
		endif

; ----------------------------------------------------------------
; Each byte with its bits the other way round: a pad's 8 buttons as a
; game's 8 reads put them together, the first in bit 7 (a loop that
; reads the pads, tools/recomp6502.py: Gen.emit_pads)
; ----------------------------------------------------------------

rcPadBits:
		dc.b $00,$80,$40,$C0,$20,$A0,$60,$E0,$10,$90,$50,$D0,$30,$B0,$70,$F0
		dc.b $08,$88,$48,$C8,$28,$A8,$68,$E8,$18,$98,$58,$D8,$38,$B8,$78,$F8
		dc.b $04,$84,$44,$C4,$24,$A4,$64,$E4,$14,$94,$54,$D4,$34,$B4,$74,$F4
		dc.b $0C,$8C,$4C,$CC,$2C,$AC,$6C,$EC,$1C,$9C,$5C,$DC,$3C,$BC,$7C,$FC
		dc.b $02,$82,$42,$C2,$22,$A2,$62,$E2,$12,$92,$52,$D2,$32,$B2,$72,$F2
		dc.b $0A,$8A,$4A,$CA,$2A,$AA,$6A,$EA,$1A,$9A,$5A,$DA,$3A,$BA,$7A,$FA
		dc.b $06,$86,$46,$C6,$26,$A6,$66,$E6,$16,$96,$56,$D6,$36,$B6,$76,$F6
		dc.b $0E,$8E,$4E,$CE,$2E,$AE,$6E,$EE,$1E,$9E,$5E,$DE,$3E,$BE,$7E,$FE
		dc.b $01,$81,$41,$C1,$21,$A1,$61,$E1,$11,$91,$51,$D1,$31,$B1,$71,$F1
		dc.b $09,$89,$49,$C9,$29,$A9,$69,$E9,$19,$99,$59,$D9,$39,$B9,$79,$F9
		dc.b $05,$85,$45,$C5,$25,$A5,$65,$E5,$15,$95,$55,$D5,$35,$B5,$75,$F5
		dc.b $0D,$8D,$4D,$CD,$2D,$AD,$6D,$ED,$1D,$9D,$5D,$DD,$3D,$BD,$7D,$FD
		dc.b $03,$83,$43,$C3,$23,$A3,$63,$E3,$13,$93,$53,$D3,$33,$B3,$73,$F3
		dc.b $0B,$8B,$4B,$CB,$2B,$AB,$6B,$EB,$1B,$9B,$5B,$DB,$3B,$BB,$7B,$FB
		dc.b $07,$87,$47,$C7,$27,$A7,$67,$E7,$17,$97,$57,$D7,$37,$B7,$77,$F7
		dc.b $0F,$8F,$4F,$CF,$2F,$AF,$6F,$EF,$1F,$9F,$5F,$DF,$3F,$BF,$7F,$FF

; ----------------------------------------------------------------
; A delay loop: DEX or DEY, then BNE back to it, or two of them nested
; (tools/recomp6502.py)
;
; Games use these to time raster effects (Excitebike's scroll split,
; Balloon Trip's score bar). It takes no time here: the NES time it
; would take moves the game's frame clock (vNmi) on, so what comes
; after happens at the NES's line.
;
; d4.w - turns (0: 256)
; d5.w - NES cycles a turn
; d6.w - and cycles to add (-1: the last branch isn't taken)
; ----------------------------------------------------------------

rcDelay:
		andi.w	#$FF,d4
		bne.s	.turns
		move.w	#256,d4
.turns:
		mulu	d5,d4
		ext.l	d6
		add.l	d6,d4			; cycles
		move.l	d4,d5
		add.l	d4,d4
		add.l	d5,d4			; PPU dots: 3 a cycle
		moveq	#0,d5
		move.w	rcDelayDots(a4),d5	; with what was left over
		add.l	d5,d4
		divu	#341,d4			; lines, and dots left over
		move.l	d4,d5
		swap	d5
		move.w	d5,rcDelayDots(a4)
		andi.l	#$FFFF,d4
		divu	mdLines(a4),d4		; (whole frames don't change the line)
		swap	d4
		move.w	vNmi(a4),d5		; the frame began that much earlier
		sub.w	d4,d5
		bpl.s	.vnmi
		add.w	mdLines(a4),d5
.vnmi:
		move.w	d5,vNmi(a4)
		rts

; ----------------------------------------------------------------
; A JSR to a routine that multiplies hi by m into hi:lo, shifting and
; adding eight times (tools/recomp6502.py: mul_pattern, emit_mul_call):
; the product, and what the routine leaves besides. A is hi:lo's high
; byte as it last added m (the multiplier's lowest 1 bit: hi:lo is then
; the product shifted down as far as that bit is up), 0 if it never
; did; V from that add's high byte, which crosses $80 only if hi:lo
; went from below $8000 to $8000 or more; as it was if it never added.
; Y is 0, N clear and Z set (DEY), C clear (the product fits 16 bits).
;
; d6.w - hi, the multiplier (in: 0-255; out: the product)
; d5.w - m (0-255; kept)
; ----------------------------------------------------------------

rcMul8:
		andi.b	#$E2,d3			; N, Z, C (and X) clear, then Z set
		ori.b	#4,d3
		moveq	#0,d2
		tst.w	d6
		beq.s	.none			; never added: A 0, V kept
		move.w	d6,d7
		moveq	#-1,d4
.low:		addq.w	#1,d4			; the multiplier's lowest 1 bit
		lsr.w	#1,d7
		bcc.s	.low
		mulu	d5,d6
		move.w	d6,d7
		lsr.w	d4,d7			; hi:lo as it last added m
		move.w	d7,d0
		lsr.w	#8,d0			; A
		bclr	#1,d3
		tst.w	d7
		bpl.s	.v
		sub.w	d5,d7
		bmi.s	.v
		bset	#1,d3			; V: from below $8000 to $8000 or more
.v:		rts
.none:		moveq	#0,d0
		rts

		if PRG_8K
; ----------------------------------------------------------------
; MMC3, 8 KB banks: R6 or R7 picked a bank (mmc3Prg1, rcStart): the
; code of that bank at PRG_R6 or at $A000 (rcCurTableC, rcCurTable)
; and the copies of its routines other code calls (rcCurCallC,
; rcCurCallA: tools/recomp6502.py, Gen.dyn_call), and for R6 rcFrameC.
; Each bank's record (rcBankRecsC, rcBankRecsA: tools/recomp6502.py,
; mode1) holds those and its frame (prgFrameC; a1 and cpuPrgImg) and
; the frame +$8000 (rcFrameC; a0): translated code that switches a
; bank takes them all from it (Gen.prg1_switch).
;
; d5.w - 6 or 7
; d6.w - the bank (kept)
; ----------------------------------------------------------------

rcPrgSlot:
		move.w	d6,d4
		lsl.w	#4,d4			; (16 bytes a bank)
		cmpi.w	#7,d5
		beq.s	.r7
		lea	(rcBankRecsC).l,a5
		adda.w	d4,a5
		move.l	(a5)+,rcCurTableC(a4)
		move.l	(a5)+,rcCurCallC(a4)
		move.l	4(a5),rcFrameC(a4)
		rts
.r7:
		lea	(rcBankRecsA).l,a5
		adda.w	d4,a5
		move.l	(a5)+,rcCurTable(a4)
		move.l	(a5),rcCurCallA(a4)
		rts
		endif
