; ===========================================================================
; +-----------------------------------------------------------------+
; FamiDrive beta
; A Modification of Nemul by Mairtrus
; 
; Now works on real hardware
; +-----------------------------------------------------------------+

		include	"system/macros.asm"	; Assembler macros

		ifndef RECOMP
RECOMP		equ 0			; 1: run recompiled code (build.sh --recompile)
		endif
		ifndef FPS
FPS		equ 0			; 1: FPS counter (build.sh --fps, needs RECOMP)
		endif
		ifndef PALETTE
PALETTE		equ 0			; 1: the NES palette of out/palette.asm (build.sh --palette)
		endif
		include	"system/md/const.asm"	; RAM / Variables are here
		include	"system/md/map.asm"	; Genesis hardware map
		include	"out/nes_info.asm"	; the NES ROM's mapper and PRG size (tools/nesinfo.py)
MMC5		equ NES_MAPPER=5	; MMC5 (Castlevania III): PRG mode 2 in PRG_FRAMES, CHR's 1 KB banks for sprites and BG apart (mmc5Write)
PRG_BANKED	equ (NES_MAPPER=1)||(NES_MAPPER=2)||(NES_MAPPER=4)||MMC5||(NES_MAPPER=40)||(NES_MAPPER=71)	; PRG-ROM in 16 KB banks: PRG_IMAGES
CODE_6000	equ NES_MAPPER=40		; mapper 40: PRG-ROM at $6000-$7FFF, with code (RAM_Fami_WRAM, pcGo, pcOf)
CHR_BANKED	equ ((NES_MAPPER=1)||(NES_MAPPER=4)||MMC5)&&(NES_CHR8<>0)	; CHR-ROM in banks: MD tiles made with the ROM (CHR_MD, chrUpdate)
MMC1_32K	equ (NES_MAPPER=1)&&(NES_MMC1_32K<>0)	; MMC1 in its PRG modes 0-1: PRG_IMAGES are its 32 KB banks
PRG_8K		equ ((NES_MAPPER=4)&&((NES_MMC3_PRG1<>0)||(NES_MMC3_PRG8<>0)))||MMC5	; MMC3, R6's and R7's 8 KB banks apart: PRG_FRAMES
		if (NES_MMC3_PRG1<>0)||MMC5
PRG_R6		equ $C000		; where R6's bank is: PRG mode 1 (R7's at $A000, the last two at $8000 and $E000),
		else
PRG_R6		equ $8000		; or mode 0 (R7's at $A000, the last two at $C000 and $E000)
		endif
MMC3_IRQ	equ (NES_MAPPER=4)&&((NES_MMC3_IRQ<>0)||(NES_SP0_SPLIT<>0))	; MMC3's scanline IRQ: what's below its line
					; (splitDone), or below sprite 0's where a $2000 write after its hit switches the BG table (sp0Split)
NMI_TAIL	equ NES_NMI_TAIL<>0	; the NMI handler goes on after its RTI, to an address it puts in its
					; interrupt frame: the next NMI waits for that too (mos_RTI, mos_RTS)
splitWinBase	equ $A000		; MMC3_IRQ: the window's cells (VDP $83), rows 0-27 of 32
splitTiles	equ $340		; and the tile set below the split (VRAM $6800-$87FF)
prgBankMask	set 1			; its banks, rounded up to a power of 2, -1
		while prgBankMask<NES_PRG16
prgBankMask	set prgBankMask*2
		endm
prgBankMask	set prgBankMask-1
prgBank8Mask	equ prgBankMask*2+1	; and its 8 KB banks'
		if MMC1_32K
prgImages	equ NES_PRG16/2		; PRG_IMAGES: one for each 32 KB bank (MMC1_32K),
prgImageMask	equ prgBankMask>>1
		elseif NES_MAPPER=40
prgImages	equ NES_PRG16*2		; for each 8 KB bank at $C000 (mapper 40),
prgImageMask	equ prgBank8Mask
		else
prgImages	equ NES_PRG16		; or for each 16 KB bank at $8000
prgImageMask	equ prgBankMask
		endif
chrBankMask	set 1			; its CHR-ROM's 1 KB banks, rounded up likewise
		while chrBankMask<NES_CHR8*8
chrBankMask	set chrBankMask*2
		endm
chrBankMask	set chrBankMask-1

; ====================================================================
; ----------------------------------------------------------------
; Emulator variables
; ----------------------------------------------------------------

; ------------------------------------------------
; RAM
; ------------------------------------------------

RAM_Fami_ROM	equ $FFFF0000		; PRG-ROM (not banked)
RAM_Fami_WRAM	equ $FFFF0000		; PRG RAM, $6000-$7FFF (banked PRG: PRG_IMAGES)
RAM_Fami_ChrDma	equ $FFFF2000		; MMC3: MD tiles for VRAM, queued for VBlank (chrUpdate, chrDma), 2 KB
RAM_Fami_ChrCache equ $FFFF2800		; MMC3: bank switches seen before, 32 lines of 512 bytes (chrUpdate)
RAM_Fami_Split	equ $FFFF7F00		; MMC3_IRQ: the split below the IRQ's line, $100 bytes (by a4 too)
RAM_Fami_Emu	equ $FFFF8000		; Emulator buffer
RAM_RcRet	equ RAM_Fami_Emu+$A50	; recompiled code: RTS return caches (rcDispatchC), 120 of 12 bytes
RAM_Fami_RAM	equ $FFFF9000		; RAM size: $800
RAM_Fami_PPU	equ $FFFFA000		; PPU size: $3EF8 (TODO: still uses negative variables)

; ----------------------------------------------------------------
; CPU
; ----------------------------------------------------------------

cpuNMI		equ $7FFA
cpuEntry	equ $7FFC
cpuIRQ		equ $7FFE

; ----------------------------------------------------------------
; Emulator
; ---------------------------------------------------------------

		struct RAM_Fami_Emu+$FF0
RAM_EmuLoop	ds.w 3
RAM_RcStack	ds.l 1			; recompiled code: stack at dispatch (emu/recomp.asm)
RAM_HintCount	ds.w 1			; line interrupts taken (MD_Hint, ppuMeasureLines)
RAM_NmiVbls	ds.b 1			; VBlanks that came in the NMI handler since it was taken (MD_Vint: $2001)
		ds.b 1
RAM_HsTopLine	ds.w 1			; the NES line the top's X scroll was last set at, this game frame (ppuXChanged)
		finish
		if RAM_HsTopLine+2>RAM_Fami_RAM
		error "the variables after RAM_EmuLoop run into the NES's RAM"
		endif

; The interpreter's hold of an NMI until the game's own code waits for it
; (emuLoopHold), in the recompiled code's RTS caches' RAM.
		if RECOMP=0
		struct RAM_RcRet
nhPc		ds.w 1			; where the game's code was seen (a0's low word),
nhX		ds.b 1			; with these in X, Y and S,
nhY		ds.b 1
nhS		ds.b 1
nhCnt		ds.b 1			; and the times to see it there again, the same, before it counts as waiting
nhWin		ds.b 1			; instructions until it's looked at from where it is then
nhLeft		ds.b 1			; VBlanks the hold may last yet
nhShort		ds.b 1			; the last NMI handler returned in the last third of its frame, to code that waited
nhOwed		ds.b 1			; a hold ended at a VBlank: the NMI it kept back is due as that one's handler returns
nhLook		ds.b 1			; times nhWin ran out since the code was last looked at from where it was
		finish
		endif

; NMI_TAIL: NMIs held while the NMI handler's work after its RTI runs,
; or the same work in the game's own code (emu/cpu.asm: nmiTailStart,
; nmiTailEnd, nmiTailR6). By a4 too, in the RAM after the NES's.
		struct RAM_Fami_RAM+$800-RAM_Fami_Emu
nmiTail		ds.b 1			; not 0 while NMIs are held: 1 + the VBlanks come since (MD_Vint)
nmiTailMain	ds.b 1			; and not 0 if it's the game's code that does the handler's work
nmiRetSp	ds.b 1			; the stack the handler's work ends with (as its RTI left it)
		ds.b 1
nmiRetPc	ds.w 1			; where the NMI came (doVint, rcNmiDue): an RTI to elsewhere goes on to its work
nmiTailBank	ds.w 1			; $100 + the first bank that work put in R6, 0: none seen yet
		finish

; The end of an emulated instruction's routine and of a handler: on to
; the interpreter's loop (RAM_EmuLoop). In a recompiled build a return:
; translated code calls the handlers, and rcInterpStep each
; instruction's routine (emu/recomp.asm)
emuNext		macro
		if RECOMP
		rts
		else
		jmp	(RAM_EmuLoop).l
		endif
		endm

; ----------------------------------------------------------------
; Unsorted
; ----------------------------------------------------------------

		struct 0
emuPrgRom	ds.l 1
emuChrRom	ds.l 1
famiVintSave	ds.l 8
famiVintSave2	ds.w 1
cpuSprHint	ds.w 1;equ -$38
vdpReg00	ds.w 1
vdpReg01	ds.w 1;equ -$36
ppuMirror	ds.w 1;equ -$34
cpuMapper	ds.w 1;equ -$32
cpuFamiVint	ds.w 1;equ -$30
cpuInputData	ds.w 2;equ -$28
padState	ds.w 2			; pads as NES buttons, read each VBlank
cpuModeDec	ds.w 1;equ -$22
ppuSp0Wait	ds.w 1			; $2002 reads with sprite 0 hidden since the first from the same place (to 7);
					; bit 15: the NMI handler waits there for its hit: the next NMI is taken in it (rdPPU_Status)
cpuModeIntDis	ds.w 1;equ -$1E
ppuNTblBase	ds.w 1;equ -$1A
ppuChrBank	ds.w 1;equ -$18
ppuOamAddr	ds.w 1;equ -$16
ppuAddrIncr	ds.w 1;equ -$14
ppuAddrBase	ds.w 1;equ -$12
ppuDataLast	ds.w 1;equ -$10
ppuSprWide	ds.w 1;equ -$E
ppuSp0Ypos	ds.w 1;equ -$C
ppuAddrLatch	ds.w 1;equ -$A
ppuOamUnk	ds.w 1;equ -6
ppuNmiFlag	ds.w 1;equ -4
ppuStatus	ds.w 1;equ -2
vdpHintSp0	ds.w 1
FamiMdVint	ds.w 1
		if CODE_6000
m40IrqOn	ds.w 1			; mapper 40: 1 while its IRQ counter runs (translated code's
					; NMI checks see it: tst.l FamiMdVint, rcNmiDue)
		elseif MMC5&&RECOMP
mmc5IrqArm	ds.w 1			; MMC5, recompiled: mmc5IrqArm, here for the same (rcMmc5Due)
		endif
FamiPPUVint	ds.w 1
ppuChrRam	ds.w 1			; 1 - pattern tables are CHR-RAM
vdpScrlX	ds.l 1
vdpScrlY	ds.l 1
vdpPalette	ds.w 64
vdpPalDirty	ds.b 1			; vdpPalette changed since the last DMA
		ds.b 1
vdpSprData	ds.w 4*64		; sprite tables (APU_OAMDMA), two: one for the game
vdpSprWords	ds.w 1			; frame being run, one for the frame before it,
vdpSprData2	ds.w 4*64		; each with its words in use. sprWrite etc. are
vdpSprWords2	ds.w 1			; offsets from vdpSprData: 0 or sprTable2
sprWrite	ds.w 1			; the table this game frame's OAM DMA goes to
sprLatest	ds.w 1			; the table with the newest sprites
sprDone		ds.w 1			; the previous game frame's
		if (MMC3_IRQ=0)&&(MMC5=0)
sprMode		ds.w 1			; the sprite size and table the list at sprWrite was made
					; for (APU_OAMDMA: ppuSprWide, else $40 for table 1; sprRemode)
sprOam		ds.w 1			; and its OAM in NES RAM (offset from a2)
		endif
hsShowDone	ds.w 1			; MD_Vint shows the previous game frame (hsChoose)
hsHitN		ds.w 1			; hsCurN when the game saw sprite 0 hit (rdPPU_Status)
hsFrame		ds.w 1			; game frames begun (ppuFrameStart)
hsShownF	ds.w 1			; and the one MD_Vint showed last (hsChoose)
vsDone		ds.l 1			; and its vertical scroll
fpsIdle		ds.w 1			; FPS counter (emu/fps.asm)
fpsTick		ds.w 1
fpsShow		ds.w 1
fpsOn		ds.w 1
fpsWasOn	ds.w 1
padXyz		ds.w 1
vNmi		ds.w 1			; ppuClock when the game's frame began (ppuFrameStart)
hsTopCur	ds.l 1			; this game frame's scroll from the top (planes A, B)
hsCurN		ds.w 1			; and its splits: line, scroll
hsCur		ds.l 8
hsTopDone	ds.l 1			; the previous game frame's
hsDoneN		ds.w 1
hsDone		ds.l 8
hsShown		ds.l 1			; the scroll last set (hsApply): as hsTopCur,
		ds.w 1			; hsCurN
		ds.l 8			; and hsCur
hsShownOk	ds.w 1			; hsShown is valid
ppuTX		ds.w 1			; the PPU's horizontal scroll (t register): nametable X, coarse X, fine X
ppuMaskOn	ds.w 1			; $2001 shows the background or sprites
ppuMaskNew	ds.w 1			; $2001 write for the next VBlank (bit 15: pending)
ppuSp0State	ds.w 1			; what the game saw of sprite 0 hit this frame (rdPPU_Status)
ppuRdSite	ds.l 1			; where the last $2002 read came from (rdPPU_Status)
vbLate		ds.w 1			; a VBlank came during the NMI handler: next NMI on its RTI
rcDelayDots	ds.w 1			; NES time left over from rcDelay, in PPU dots
ppuRdLast	ds.w 1			; what the last $2002 read returned (rdPPU_Status)
ppuScrollSet	ds.w 1			; the game wrote both $2005 bytes this frame (ppuXChanged)
ppuNtXor	ds.w 1			; nametable address xor for the mirrored copy ($400 or $800)
ppuCmdXor	ds.l 1			; and VDP command xor for its cells (ppuDrwCell)
mdLines		ds.w 1			; lines the console draws a frame: 262 on a Mega Drive
vOddLine	ds.w 1			; line for odd V values in VBlank (AtGames), -1: none
vLineTbl	ds.w 512		; lines since VBlank began, for each V counter value
				; (the second half: ppuMeasureLines' scratch)
ppuRdSite2	equ vLineTbl+512*2-4	; and after (in that scratch): where the $2002 read before the last came from (rdPPU_Status)
cpuPrgImg	ds.l 1			; $8000-$FFFF: RAM_Fami_ROM, or a PRG_IMAGES image (a1)
cpuWram		ds.w 1			; 1: PRG RAM at $6000-$7FFF (RAM_Fami_WRAM)
mmc3Select	ds.w 1			; MMC3 (mapper 4): the last $8000 write
mmc3Regs	ds.b 8			; and its bank registers R0-R7 (mmc3Write)
mmc1Shift	equ mmc3Regs		; MMC1 (mapper 1), in MMC3's place: the serial port's bits so far, below a 1 (mmc1Write)
mmc1Ctrl	equ mmc3Regs+1		; and its control register
rcCurTable	ds.l 1			; recompiled banked PRG: the bank at $8000's rcTable (prgSwitch, rcPrgSlot)
chrDmaHead	ds.w 1			; MMC3: the first MD tiles queued for VRAM (RAM_Fami_ChrDma)
chrDmaTail	ds.w 1			; and where the next go
nmiCredit	ds.w 1			; recompiled code: VBlanks not yet answered by an NMI (rcNmi)
nmiWaitDue	ds.w 1			; and 1: one is due where the game waits for it (rcNmiWait)
		if CODE_6000
m40IrqOnW	ds.w 1			; m40IrqOn again, for the checks in loops that wait (tst.l nmiWaitDue)
		elseif MMC5&&RECOMP
mmc5IrqArmW	ds.w 1			; mmc5IrqArm again, for the same
		endif
nmiHold		ds.w 1			; 1: the game took its last NMI waiting for it
chrSlotPtr	ds.l 8			; MMC3: the CHR-ROM data each 1 KB of the pattern tables shows,
chrStale	ds.w 1			; and those a3's copy is out of date for (bits 0-7, chrSync)
prgFrameC	ds.l 1			; MMC3, 8 KB banks (PRG_8K): the frame of R6's bank, at PRG_R6 (PRG_FRAMES)
rcCurTableC	ds.l 1			; and recompiled: the code of R6's bank there (rcCurTable: R7's)
rcFrameC	ds.l 1			; and prgFrameC+$8000, to read R6's bank through (emu/recomp.asm)
		if PRG_8K&&((MMC5=0)||(RECOMP=0))	; (MMC5 recompiled: with its variables, for room)
rcCurCallA	ds.l 1			; and the routines of R7's bank, R6's, that other code calls (rcPrgSlot)
rcCurCallC	ds.l 1
		endif
rcNmiInterp	ds.w 1			; recompiled code: an NMI came while interpreting (rcInterpStep, rcRti)
ppuCtrlLast	ds.w 1			; the last $2000 written, as wrPPU_Ctrl set the PPU for it ($FFFF: none)
rcNestPc	ds.w 1			; recompiled code: while an NMI a routine's copy took is out (rcNmiIn), the
rcNestSp	ds.w 1			; 6502 PC and stack ($0100+SP) its RTI comes back to the copy at (0: none)
emuVarsEnd	equ *
		finish
		if emuVarsEnd>$A00
		error "the emulator's variables run into RAM_Fami_Apu (emu/apu.asm)"
		endif

; ----------------------------------------------------------------
; MMC3's scanline IRQ, and the split below its line (MMC3_IRQ): a4
; points at these too, below the above, in RAM an MMC3 game leaves
; free (RAM_Fami_ChrCache ends before it)
; ----------------------------------------------------------------

		if MMC3_IRQ
		if RAM_Fami_ChrCache+32*512>RAM_Fami_Split
		error "RAM_Fami_Split is in RAM_Fami_ChrCache"
		endif
		struct RAM_Fami_Split-RAM_Fami_Emu
irqLatch	ds.w 1			; the IRQ's line ($C000)
irqOn		ds.w 1			; and 1: one is due this game frame ($E001), after the NMI handler
irqLine		ds.w 1			; and its line, as $E001 set it
cpuInIrq	ds.w 1			; 1: in the IRQ handler, whose PPU and CHR writes are below its line
irqNmiSave	ds.w 1			; cpuInIrq while an NMI handler runs
splitV		ds.w 1			; the IRQ handler's $2006 address (the rows below), $FFFF: none
splitCtrlX	ds.w 1			; and its $2000 nametable X bit (bit 0), $FFFF: none
splitSeen	ds.w 1			; this game frame took the IRQ (ppuFrameStart)
splitShow	ds.w 1			; VDP $92 for the window (the split), and the value written
splitShown	ds.w 1
splitWinNt	ds.w 1			; the window shows the nametable from this PPU address, 0: none
splitWinVram	ds.w 1			; from this VRAM address (its first row's)
splitWinLen	ds.w 1			; for so many nametable bytes (rows * 32)
irqInterp	ds.w 1			; recompiled: rcNmiInterp when the IRQ was taken (rcIrq, rcRti)
splitBank	ds.w 4			; the split's tile set: the CHR-ROM 1 KB bank in each part, $FFFF: none yet
mmc3RegsSplit	ds.b 8			; the CHR registers below the split
sprHideY	ds.w 1			; OAM DMA: sprites from this Y on are hidden ($E7, or the split's)
ppuCellAddr	ds.w 1			; the nametable byte ppuDrwCell draws (for the window)
splitKeyOk	ds.w 1			; 1: splitKey holds what splitDone read last time, and what it set is so
splitKey	ds.b 30			; (BG banks R0, R1 or R2-R5, mmc3RegsSplit R0-R5, the sprites' mmc3Regs,
					; irqLine, splitV, splitCtrlX, ppuSprWide, partHideY, splitBlank, vdpScrlY,
					; ppuNTblBase)
irqEn		ds.w 1			; in the IRQ handler: 1 while the IRQ is on ($E000, $E001 there): another
irqCount	ds.w 1			; comes this frame, irqLatch lines on (splitNext); how many more have
irqReload	ds.w 1			; and 1: the handler wrote $C001, which starts the count again from there
splitScrX	ds.w 1			; the IRQ handler's $2005 X scroll ($FFFF: none)
partHideY	ds.w 1			; sprites hidden from this Y by an IRQ handler before the frame's last ($E7: none)
partLine	ds.w 1			; such a handler's $2006 rows (splitNext): the MD line before their first (0: none),
partLinePrev	ds.w 1			; the last game frame's,
partVs		ds.l 1			; and the planes' vertical scroll from there (MD_Hint)
partLineNew	ds.w 1			; partLine and partVs as this game frame's IRQ handlers set them so far:
partVsNew	ds.l 1			; splitDone takes them, or blanks the planes under the window
partOn		ds.w 1			; this MD frame's line interrupt is still to set it (MD_Vint)
splitChrBank	ds.w 1			; the BG pattern table below the split (bit 7), as ppuChrBank (splitDone)
sp0Due		ds.w 1			; (byte) a $2000 write after sprite 0's hit switched it (wrPPU_Ctrl: sp0Split)
winLine		ds.w 1			; an IRQ handler's $2006 rows before the frame's last (splitNext): its line,
winV		ds.w 1			; the address ($FFFF: none) and its $2000 nametable X bit, for the window
winCtrlX	ds.w 1			; if the last writes none (splitDone)
splitBlank	ds.w 1			; an IRQ handler turned the background off ($2001) at this line ($FFFF: none)
splitWinFill	ds.w 1			; the window's blank cells after splitWinLen's (below splitBlank)
splitOffV	ds.w 1			; splitV, splitCtrlX and splitChrBank as an IRQ handler turned the background
splitOffCtrlX	ds.w 1			; off (splitBlank): the split's, if it's still off as the handler returns
splitOffChr	ds.w 1			; (splitNext)
irqHeld		ds.w 1			; 1: the I flag held the IRQ off as the NMI handler returned (irqDue, rcRti)
irqIncrSave	ds.w 1			; ppuAddrIncr as the frame's first IRQ handler began: again once the last returns
splitMiss	ds.w 1			; 1: the game frame before took no IRQ, as the I flag held it off (ppuFrameStart)
irqVbls		ds.w 1			; VBlanks that came in the IRQ handler (rcNmiDue, famiVInt): their NMI waits for it
sprMode		ds.w 1			; as without MMC3_IRQ (no room among those)
sprOam		ds.w 1
splitVarsEnd	equ *
		finish
		if splitVarsEnd>RAM_Fami_Split-RAM_Fami_Emu+$100
		error "the split's variables run past RAM_Fami_Split's $100 bytes"
		endif
		endif

; Mapper 40's IRQ (CODE_6000): 4096 CPU cycles after a write to
; $A000-$BFFF turns it on (36 lines: mapper40Write, m40IrqCheck), in
; the RAM MMC3 games use for their split
		if CODE_6000
		struct RAM_Fami_Split-RAM_Fami_Emu
m40IrqLine	ds.w 1			; the counter runs from this line (ppuClock: since the MD's VBlank began)
m40Split	ds.w 1			; 1: its handler is yet to write $2000 or $2005 (m40SplitLine)
m40InIrq	ds.w 1			; 1: in its handler (mos_RTI, rcRti: its RTI isn't the NMI handler's)
m40Taking	ds.w 1			; 1: rcNmiDue takes it (not an NMI)
		finish
		endif

; MMC5 (Castlevania III): its registers as the game set them, its 1 KB
; of extra RAM (ExRAM), and the pages of the nametables, in RAM the
; MMC3's CHR cache leaves (RAM_Fami_ChrCache ends at $FFFF6800)
		if MMC5
RAM_Fami_Mmc5	equ $FFFF6800
RAM_Fami_ExRam	equ RAM_Fami_Mmc5+$400		; 1 KB ($5C00-$5FFF)
		if RAM_Fami_ChrCache+32*512>RAM_Fami_Mmc5
		error "RAM_Fami_Mmc5 is in RAM_Fami_ChrCache"
		endif
		struct RAM_Fami_Mmc5-RAM_Fami_Emu
mmc5PrgMode	ds.w 1			; $5100: PRG mode (2: 16 KB at $8000, 8 KB at $C000)
mmc5ChrMode	ds.w 1			; $5101: CHR mode (3: 1 KB banks)
mmc5ExMode	ds.w 1			; $5104: what ExRAM is for (0: a nametable)
mmc5NtMap	ds.w 1			; $5105: the nametables' pages, 2 bits each
mmc5FillTile	ds.w 1			; $5106, $5107: fill mode's tile and attribute
mmc5FillAttr	ds.w 1
mmc5IrqLine	ds.w 1			; $5203: the IRQ's line
mmc5IrqOn	ds.w 1			; $5204 bit 7: it's on
mmc5IrqPend	ds.w 1			; and bit 7 of a $5204 read: it came
mmc5Mul		ds.b 2			; $5205, $5206: the multiplier's operands
mmc5ChrRegs	ds.b 12			; $5120-$512B: sprites' 1 KB banks, then the BG's
chrDest		ds.w 1			; chrUpdate: 0 both tile sets, 1 the sprites', -1 the BG's
chrBgSlotPtr	ds.l 4			; the CHR-ROM data each 1 KB of the BG set shows (chrDest -1)
sprMode		ds.w 1			; as without MMC3_IRQ (no room among those)
sprOam		ds.w 1
		if RECOMP=0
mmc5IrqArm	ds.w 1			; 1: its IRQ is to come this frame, at mmc5IrqLine (mmc5IrqCheck)
		else
mmc5Taking	ds.w 1			; (recompiled: mmc5IrqArm is after FamiMdVint) 1: rcNmiDue takes the IRQ
		endif
mmc5InIrq	ds.w 1			; 1: in its handler (mos_RTI: its RTI isn't the NMI handler's)
mmc5Split	ds.w 1			; 1: its handler is yet to write $2000 or $2005 (mmc5SplitLine)
mmc5ArmClock	ds.w 1			; ppuClock as the game turned it on, its lines counted from there
mmc5ShownChr	ds.b 12			; the banks the sprites' and BG's tile sets show (mmc5Commit)
mmc5ShownTop	ds.b 4			; and the BG set at tile $340
mmc5TopChr	ds.b 4			; the BG's banks above the IRQ's line this frame (mmc5Commit)
mmc5TopMap	ds.w 1			; and $5105
mmc5IrqTook	ds.w 1			; and its line (0: it didn't come)
mmc5ShowTop	ds.w 1			; the screen: the pages above the IRQ's line,
mmc5ShowBot	ds.w 1			; and from it on (mmc5Cell)
chrTopSlotPtr	ds.l 4			; the CHR-ROM data each 1 KB of the BG set at tile $340 shows (chrDest -2)
mmc5LvY		ds.w 1			; the Y its handler's $2006 points the PPU at (0-479; -1: none)
mmc5LvAt	ds.w 1			; and the line of the IRQ it came in (mmc5IrqAt then)
mmc5IrqAt	ds.w 1			; the line of the IRQ last taken
mmc5Irq2At	ds.w 1			; the second one's this frame (0: none)
mmc5BgAt	ds.w 1			; the last one's this frame that set the BG's banks (0: none)
mmc5BlkLine	ds.w 1			; the line from which the rows above the split are blank (0: none)
mmc5TopBlk	ds.w 1			; the first of those rows shown blank (mmc5Cell; -1: none),
mmc5TopBlkNew	ds.w 1			; and this frame's (mmc5Commit)
mmc5IrqLeft	ds.w 1			; its IRQ was yet to come as the frame ended (mmc5IrqArm then)
mmc5TopR0	ds.w 1			; the rows above the IRQ's line shown (plane A, rows 32 on):
mmc5TopR1	ds.w 1			; first and last (last < first: none),
mmc5TopNt	ds.w 1			; of nametables 0 and 1 (0) or 2 and 3 (2)
mmc5TopNtNew	ds.w 1			; (and this frame's: mmc5Commit)
mmc5VsTop	ds.l 1			; the planes' vertical scroll above the IRQ's line (MD_Vint),
mmc5VsLv	ds.l 1			; and from it on (MD_Hint),
mmc5HintLine	ds.w 1			; from MD line ($8A: the line before; 0: no line interrupt)
mmc5VsOn	ds.w 1			; 1: the IRQ came (mmc5VsTop at VBlank)
mmc5HintOn	ds.w 1			; 1: MD_Hint is to write mmc5VsLv
mmc5IrqBg	ds.b 4			; the BG's banks as its IRQ handler wrote them this frame,
mmc5IrqBgMask	ds.w 1			; and which it wrote (bits 0-3: mmc5WrChr, mmc5Commit)
		if RECOMP
rcCurCallA	ds.l 1			; recompiled: as in the emulator's variables for MMC3 (rcPrgSlot)
rcCurCallC	ds.l 1
		endif
mmc5VarsEnd	equ *
		finish
		if mmc5VarsEnd>RAM_Fami_Mmc5-RAM_Fami_Emu+$400
		error "MMC5's variables run into its ExRAM"
		endif
		endif
sprTable2	equ vdpSprData2-vdpSprData

; ====================================================================
; Header
; ====================================================================

		dc.l 0
		dc.l MD_Entry
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Hint
		dc.l MD_Error
		dc.l MD_Vint
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Error
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.l MD_Entry
		dc.b "SEGA MEGA DRIVE "
		dc.b "(C)GF64 2020.???"
		dc.b "FamiDrive                                       "
		dc.b "FamiDrive                                       "
		dc.b "GM HOMEBREW-00"
		dc.w 0
		dc.w 0
		dc.b "              "
		dc.l 0
		dc.l EndOfRom-1
		dc.l $FF0000
		dc.l $FFFFFF
		dc.l $20202020
		dc.l $20202020
		dc.l $20202020
		dc.b "                                                    "
		dc.b "JUE             "

; ====================================================================
; ----------------------------------------------------------------
; Error
; ----------------------------------------------------------------

MD_Error:
		lea	(errStrException).l,a0
		jmp	(MD_ShowError).l

; ====================================================================
; ----------------------------------------------------------------
; Entry
; ----------------------------------------------------------------

MD_Entry:
		move	#$2700,sr
		tst.l	($A10008).l
		bne.s	.reset_check
		tst.w	($A1000C).l
.reset_check:
		bne.w	MD_HotStart
		lea	(list_InitRegs).l,a5
		movem.w	(a5)+,d5-d7
		movem.l	(a5)+,a0-a4
		move.b	($A10001).l,d0
		andi.b	#$F,d0
		beq.w	old_md
		move.l	#"SEGA",($A14000).l
old_md:
		clr.l	d0
		movea.l	d0,a6
		move	a6,usp
clrstack:
		move.l	d0,-(a6)
		dbf	d6,clrstack
		bsr.w	Sound_LoadZ80
		bsr.w	Sound_PsgInit
		bsr.w	Video_Init
		movem.l	(a6),d0-a6
		move.b	#$40,($A10009).l
		move.b	#$40,($A1000B).l
MD_HotStart:
		bra.w	MD_Init
; ----------------------------------------------------------------
list_InitRegs:	dc.w $8000		; d5
		dc.w $3FFF		; d6
		dc.w $100		; d7
		dc.l $A00000		; a0
		dc.l $A11100		; a1
		dc.l $A11200		; a2
		dc.l $C00000		; a3
		dc.l $C00004		; a4
		dc.b $AF, 1, $D9, $1F, $11, $27, 0, $21, $26, 0, $F9, $77
		dc.b $ED, $B0, $DD, $E1, $FD, $E1, $ED,	$47, $ED, $4F
		dc.b $D1, $E1, $F1, 8, $D9, $C1, $D1, $E1, $F1,	$F9, $F3
		dc.b $ED, $56, $36, $E9, $E9, $81, 4, $8F, 1
		dc.b $9F
		dc.b $BF
		dc.b $DF
		dc.b $FF
; ----------------------------------------------------------------


Fami_InitVideo:
		move.w	#$8124,4(a6)		; display off: the VDP takes VRAM writes much
						; faster (ppuMaskApply turns it on with the
						; game's rendering)
		move.w	#$8F02,4(a6)

	; Clear all of VRAM: a real console (and some emulators, like
	; AtGames') starts with garbage there
		move.l	#$40000000,4(a6)
		move.w	#($10000/4)-1,d7
.clrvram:
		move.l	#0,(a6)
		dbf	d7,.clrvram

		move.l	#$40000003,4(a6)	; plane A
		bsr.s	.plane
		move.l	#$60000003,4(a6)	; plane B
		bsr.s	.plane
		move.l	#$60000001,4(a6)	; tile $300 (VRAM $6000): blank
		moveq	#32/4-1,d7
.blank_tile:
		move.l	#0,(a6)
		dbf	d7,.blank_tile
		move.l	#$68000002,4(a6)
		move.l	#0,(a6)
		move.l	#$40000010,4(a6)
		move.l	#0,(a6)
		moveq	#$3F,d7
		move.l	#$C0000000,4(a6)

.clrpal:
		move.w	#0,(a6)
		dbf	d7,.clrpal
		rts

; The NES nametables' rows (0-29) as the empty copy of them in RAM
; (tile 0, attribute 0) draws them, so that writing a byte that
; doesn't change can skip VRAM (wrPPU_Data); rows 30-63 (the other
; plane shows through them) with tile $300, past the NES tile sets
; ($000-$2FF, Nemul_LoadChr): blank
.plane:
		move.w	#30*64-1,d7
.cells:
		move.w	#$8000,(a6)
		dbf	d7,.cells
		move.w	#2*64+$1000/2-1,d7
.blank:
		move.w	#$300,(a6)
		dbf	d7,.blank
		rts


Sound_LoadZ80:
		move.w	d7,(a1)
		move.w	d7,(a2)

.wait_bus:
		btst	d0,(a1)
		bne.s	.wait_bus
		moveq	#$25,d2
.copy:
		move.b	(a5)+,(a0)+
		dbf	d2,.copy
		move.w	d0,(a2)
		move.w	d0,(a1)
		move.w	d7,(a2)
		rts


Sound_PsgInit:
		moveq	#3,d1

.psg:
		move.b	(a5)+,$11(a3)
		dbf	d1,.psg
		move.w	d0,(a2)
		rts


Video_Init:
		moveq	#$17,d0
		lea	(Video_RegList).l,a0
.regs:
		move.b	(a0)+,d5
		move.w	d5,(a4)
		add.w	d7,d5
		dbf	d0,.regs
		rts

; ----------------------------------------------------------------
Video_RegList:
		dc.b $04			; HBlank int on, HV Counter on
		dc.b $64			; Display ON, VBlank int on
		dc.b (($C000)>>10)		; ForeGrd at VRAM $C000 (%00xxx000)
		if MMC3_IRQ
		dc.b ((splitWinBase)>>10)	; Window  at splitWinBase
		else
		dc.b (($D000)>>10)		; Window  at VRAM $D000 (%00xxxxy0)
		endif
		dc.b (($E000)>>13)		; BackGrd at VRAM $E000 (%00000xxx)
		dc.b (($BC00)>>9)		; Sprites at VRAM $BC00 (%0xxxxxxy)
		dc.b $00			; Nothing
		dc.b $00			; Background color
		dc.b $00			; Nothing
		dc.b $00			; Nothing
		dc.b $DF			; HInt value
		dc.b (%000|%00)			; No ExtInt, Scroll: VSCR:full HSCR:full (per line when split, MD_Vint)
		dc.b $00			; H40, No shadow mode, Normal resolution
		dc.b (($B800)>>10)		; HScroll at VRAM $B800 (%00xxxxxx)
		dc.b $00			; Nothing
		dc.b $02			; VDP Auto increment by $02
		dc.b (%01<<4)|%01		; Layer size: V64 H64
		dc.b $00
		dc.b $00
		align 2

; ====================================================================

MD_Init:
		move.b	#$40,($A10009).l
		move.b	#$40,($A1000B).l
		move.b	#$40,($A10003).l		; TH high between reads
		move.b	#$40,($A10005).l
		move.w	#$100,(z80_bus).l		; Stop Z80
		move.w	#$100,(z80_reset).l		; Reset cancel
.wait:
		btst	#0,(z80_bus).l			; Wait bus
		bne.s	.wait

		move.w	#0,(z80_reset).l		; Reset request
		nop
		nop
		nop
		move.w	#0,(z80_bus).l			; Start Z80
		move.w	#$100,(z80_reset).l		; Reset cancel
		
		bra.w	emuStart

; ====================================================================
; ----------------------------------------------------------------
; VBlank
; ----------------------------------------------------------------

MD_Vint:
		movem.l	d0-d7/a0-a6,-(sp)
		lea	(RAM_Fami_Emu).l,a4		; whatever the interrupted code had there
		lea	($C00000).l,a6
		jsr	ppuClock			; when this began (see the end)
		move.w	d5,-(sp)

		if CODE_6000=0				; (mapper 40: Super Mario Bros. 2 runs
		tst.w	ppuNmiFlag(a4)			; its frame's work with NMIs off, from
		bne.s	.nmi_on				; one NMI to the next: its frames start
		tst.w	cpuFamiVint(a4)			; at the NMI only)
		bne.s	.nmi_on				; No NMI (and not in the NMI handler,
		jsr	ppuFrameStart			; which turns it off while it runs):
.nmi_on:						; frames start at VBlank
		endif
		tst.w	cpuFamiVint(a4)			; $2001 takes effect here, not
		beq.s	.mask				; mid-screen, and not while the game
		cmpi.w	#2,ppuSp0State(a4)		; is in its VBlank work (in its NMI
		beq.s	.mask				; handler, before sprite 0 hit):
							; that only shows from the next frame.
		addq.b	#1,(RAM_NmiVbls).w		; But a handler still at it at its
		bcc.s	.counted			; second VBlank that turned rendering
		st	(RAM_NmiVbls).w			; off draws a screen, over frames what
.counted:						; a NES does in one: off, then (Dig
		cmpi.b	#2,(RAM_NmiVbls).w		; Dug's draws its title so at power on,
		bcs.s	.mask_later			; for 9 frames, which showed half drawn)
		move.w	ppuMaskNew(a4),d0
		bpl.s	.mask_later
		andi.w	#$18,d0
		bne.s	.mask_later
.mask:
		jsr	ppuMaskApply
.mask_later:
		jsr	hsChoose			; the game frame to show: its
		lea	vdpScrlY(a4),a0		; vertical scroll, sprites and
		move.w	sprLatest(a4),d2		; horizontal scroll (hsApply)
		tst.w	hsShowDone(a4)
		beq.s	.this_frame
		lea	vsDone(a4),a0
		move.w	sprDone(a4),d2
.this_frame:
		move.w	#$8F02,4(a6)
		move.l	#$40000010,4(a6)
		move.l	(a0),(a6)
		if MMC5
		tst.w	mmc5VsOn(a4)			; (MMC5: above its IRQ's line, the
		beq.s	.vs_mmc5			; rows of plane A from 32: mmc5Commit)
		move.l	#$40000010,4(a6)
		move.l	mmc5VsTop(a4),(a6)
.vs_mmc5:
		endif
		lea	vdpSprData(a4),a0		; its sprite table
		adda.w	d2,a0
		if FPS
		jsr	(fpsUpdate).l			; the counter's sprites, in that table
		endif
		move.w	vdpSprWords-vdpSprData(a0),d0	; the sprites listed
		bne.s	.spr_words
		moveq	#4,d0				; none yet
.spr_words:
		move.w	#$9300,d1
		move.b	d0,d1
		move.w	d1,4(a6)
		lsr.w	#8,d0
		ori.w	#$9400,d0
		move.w	d0,4(a6)
		move.w	#$0100,(z80_bus).l
		move.l	a0,d0				; DMA source: the table
		lsr.l	#1,d0
		move.w	#$9500,d1
		move.b	d0,d1
		move.w	d1,4(a6)
		lsr.l	#8,d0
		move.w	#$9600,d1
		move.b	d0,d1
		move.w	d1,4(a6)
		lsr.l	#8,d0
		andi.w	#$7F,d0
		ori.w	#$9700,d0
		move.w	d0,4(a6)
		move.w	#$7C00,4(a6)
		move.w	#$0002|$80,-(sp)
.wait:		btst	#0,(z80_bus).l
		bne.s	.wait
		move.w	(sp)+,4(a6)
		if FPS
		move.l	#$94009308,4(a6)		; and the counter's two, which the last
		move.l	a0,d0				; listed one links to (8 words)
		addi.l	#fpsSprite*8,d0
		lsr.l	#1,d0
		move.w	#$9500,d1
		move.b	d0,d1
		move.w	d1,4(a6)
		lsr.l	#8,d0
		move.w	#$9600,d1
		move.b	d0,d1
		move.w	d1,4(a6)
		lsr.l	#8,d0
		andi.w	#$7F,d0
		ori.w	#$9700,d0
		move.w	d0,4(a6)
		move.w	#$4000|(($BC00+fpsSprite*8)&$3FFF),4(a6)	; (the table at $BC00)
		move.w	#(($BC00+fpsSprite*8)>>14)|$80,-(sp)
		move.w	(sp)+,4(a6)
		endif
		tst.b	vdpPalDirty(a4)			; palette, if it changed
		beq.s	.same_palette
		sf	vdpPalDirty(a4)
		move.l	#$94009340,4(a6)
		move.l	#$96009500+(((RAM_Fami_Emu+vdpPalette)<<7)&$FF0000)|(((RAM_Fami_Emu+vdpPalette)>>1)&$FF),4(a6)
		move.w	#$9700|(((RAM_Fami_Emu+vdpPalette)>>17)&$7F),4(a6)
		move.w	#$C000,4(a6)
		move.w	#$0000|$80,-(sp)
.wait2:		btst	#0,(z80_bus).l
		bne.s	.wait2
		move.w	(sp)+,4(a6)
.same_palette:
		jsr	hsApply				; horizontal scroll
		if CHR_BANKED
		jsr	(chrVblank).l			; MMC1, MMC3: tiles that changed (chrUpdate)
		if MMC3_IRQ
		jsr	(splitVblank).l			; and below the IRQ's line: the window
		move.w	partLine(a4),d0			; a strip of other rows above the split
		bne.s	.part				; (splitNext): the line interrupt before
		move.w	partLinePrev(a4),d0		; its first line sets the planes' vertical
.part:							; scroll for it (MD_Hint). (After the
		move.w	d0,partOn(a4)			; tiles: chrVblank has the time before
		beq.s	.part_off			; the screen starts.)
		ori.w	#$8A00,d0
		move.w	d0,4(a6)
		bset	#4,vdpReg00+1(a4)		; line interrupts on
		bne.s	.part_done
		move.w	vdpReg00(a4),4(a6)
		bra.s	.part_done
.part_off:
		bclr	#4,vdpReg00+1(a4)		; and off
		beq.s	.part_done
		move.w	vdpReg00(a4),4(a6)
		move.w	#$8ADF,4(a6)
.part_done:
		endif
		if MMC5
		move.w	mmc5HintLine(a4),d0		; MMC5: the line interrupt before
		move.w	d0,mmc5HintOn(a4)		; its IRQ's line sets the planes'
		beq.s	.hint_off			; vertical scroll for the rows from
		ori.w	#$8A00,d0			; there (MD_Hint)
		move.w	d0,4(a6)
		bset	#4,vdpReg00+1(a4)		; line interrupts on
		bne.s	.hint_done
		move.w	vdpReg00(a4),4(a6)
		bra.s	.hint_done
.hint_off:
		bclr	#4,vdpReg00+1(a4)		; and off
		beq.s	.hint_done
		move.w	vdpReg00(a4),4(a6)
		move.w	#$8ADF,4(a6)
.hint_done:
		endif
		endif
		bsr.w	apuUpdate			; needs the Z80 bus
		move.w	#0,(z80_bus).l			; Release Z80
		bsr.w	readInput

		clr.w	vdpHintSp0(a4)
		if RECOMP
		move.w	#1,nmiWaitDue(a4)		; an NMI is due: at once, or when the
		tst.w	ppuNmiFlag(a4)			; game next waits for it, if it does,
		if NMI_TAIL				; up to a frame later (emu/recomp.asm)
		bne.s	.nmi_due			; (with NMIs off, none: the checks
		tst.w	cpuFamiVint(a4)			; just clear the flags. NMI_TAIL: but
		beq.s	.nmi_now			; in the NMI handler, which turns them
.nmi_due:					; off while it runs, one is due as it
		else
		beq.s	.nmi_now
		endif
		addq.w	#1,nmiCredit(a4)		; turns them on again, on a NES, and
		tst.w	nmiHold(a4)			; the work after its RTI holds it)
		beq.s	.nmi_now
		cmpi.w	#2,nmiCredit(a4)
		bcs.s	.nmi_set
.nmi_now:
		move.w	#1,FamiMdVint(a4)
.nmi_set:
		else
		move.w	#1,FamiMdVint(a4)
		endif
		if NMI_TAIL
		tst.b	nmiTail(a4)			; NMIs held: the VBlanks since
		beq.s	.no_tail			; (famiVInt, rcNmiDue)
		addq.b	#1,nmiTail(a4)
		bcc.s	.no_tail
		st	nmiTail(a4)
.no_tail:
		endif
		move.w	#1,FamiPPUVint(a4)

	; The game's code didn't run meanwhile: its frame's clock (vNmi,
	; for raster timing) skips the lines this took
		jsr	ppuClock
		sub.w	(sp)+,d5
		bpl.s	.took
		add.w	mdLines(a4),d5
.took:
		add.w	vNmi(a4),d5
		cmp.w	mdLines(a4),d5
		bcs.s	.vnmi_ok
		sub.w	mdLines(a4),d5
.vnmi_ok:
		move.w	d5,vNmi(a4)
		movem.l	(sp)+,d0-d7/a0-a6
		rte

; ====================================================================
; ----------------------------------------------------------------
; HBlank
; ----------------------------------------------------------------

; ppuMeasureLines counts them. With MMC3's IRQ (MMC3_IRQ), one comes
; on the line before a strip of other nametable rows begins (partLine,
; from MD_Vint): the planes' vertical scroll for the strip, from the
; next line on, and no more this frame.
MD_Hint:
		addq.w	#1,(RAM_HintCount).w
		if MMC3_IRQ
		tst.w	(RAM_Fami_Emu+partOn).l
		beq.s	.done
		clr.w	(RAM_Fami_Emu+partOn).l
		move.l	#$40000010,($C00004).l
		move.l	(RAM_Fami_Emu+partVs).l,($C00000).l
		move.w	#$8AFF,($C00004).l
.done:
		endif
		if MMC5
		tst.w	(RAM_Fami_Emu+mmc5HintOn).l
		beq.s	.done_mmc5
		clr.w	(RAM_Fami_Emu+mmc5HintOn).l
		move.l	#$40000010,($C00004).l
		move.l	(RAM_Fami_Emu+mmc5VsLv).l,($C00000).l
		move.w	#$8AFF,($C00004).l
.done_mmc5:
		endif
		rte

; ====================================================================
; ----------------------------------------------------------------
; Load ROM
; ----------------------------------------------------------------

Fami_LoadRom:
		cmpi.l	#$4E45531A,(a0)		; "NES",$1A
		beq.s	.header_ok
		lea	(errStrBadHeader).l,a0
		jmp	(MD_ShowError).l
.header_ok:

	; Mapper number. Old dumps can have junk (e.g. "DiskDude!") in
	; bytes 7-15, so ignore byte 7 then unless it's an NES 2.0 header.
		move.b	7(a0),d6
		move.b	d6,d7
		andi.b	#%00001100,d7
		cmpi.b	#%00001000,d7
		beq.s	.mapper_hi
		tst.l	12(a0)
		beq.s	.mapper_hi
		moveq	#0,d6
.mapper_hi:
		andi.w	#%11110000,d6
		moveq	#0,d1
		move.b	6(a0),d1
		lsr.b	#4,d1
		or.b	d6,d1
		move.w	d1,d5			; keep for cpuMapper
		beq.s	.mapper_ok
		cmpi.b	#1,d1
		beq.s	.mapper_ok
		cmpi.b	#2,d1
		beq.s	.mapper_ok
		cmpi.b	#3,d1
		beq.s	.mapper_ok
		cmpi.b	#4,d1
		beq.s	.mapper_ok
		if CODE_6000
		cmpi.b	#40,d1
		beq.s	.mapper_ok
		endif
		cmpi.b	#71,d1
		beq.s	.mapper_ok
		if MMC5
		cmpi.b	#5,d1
		beq.s	.mapper_ok
		endif
		lea	(errStrMapper).l,a0
		jmp	(MD_ShowError).l
.mapper_ok:
		move.b	4(a0),d1		; PRG-ROM size in 16 KB units
		if PRG_BANKED
		cmpi.b	#2,d1			; banked: 32 KB to 512 KB
		bcs.s	.prg_bad
		cmpi.b	#32,d1
		bls.s	.prg_ok
		else
		cmpi.b	#1,d1
		beq.s	.prg_ok
		cmpi.b	#2,d1
		beq.s	.prg_ok
		endif
.prg_bad:
		lea	(errStrPrgSize).l,a0
		jmp	(MD_ShowError).l
.prg_ok:

		lea	(RAM_Fami_RAM).l,a5
		moveq	#0,d0
		move.w	#$7FF/4,d1
.clrram:
		move.l	d0,(a5)+
		dbf	d1,.clrram
		lea	(RAM_Fami_PPU).l,a5
		moveq	#0,d0
		move.w	#($4000/4)-1,d1
.clrvram:
		move.l	d0,(a5)+
		dbf	d1,.clrvram
		lea	(RAM_Fami_PPU+$3F00).l,a5	; the palette entries: none written
		moveq	#-1,d0				; yet (wrPPU_Data)
		moveq	#32/4-1,d1
.nopal:
		move.l	d0,(a5)+
		dbf	d1,.nopal
		lea 	($C00000),a6
		bsr	Fami_InitVideo

		lea	(RAM_Fami_Emu).l,a3
		if PRG_BANKED
		if PRG_8K
		move.l	#PRG_FRAMES+$8000,cpuPrgImg(a3)	; bank 1 at $A000 (R7) and 0
		move.l	#PRG_FRAMES,prgFrameC(a3)	; at PRG_R6 (R6) to begin with
		elseif MMC1_32K
		move.l	#PRG_IMAGES+(prgImages-1)*$8000,cpuPrgImg(a3) ; the last 32 KB: its
						; last 16 KB at $C000, as at power on
		else
		move.l	#PRG_IMAGES,cpuPrgImg(a3) ; bank 0 at $8000 to begin with
		endif
		move.l	#$00020405,mmc3Regs(a3)	; MMC3: as the CHR copied below (the
		move.l	#$06070001,mmc3Regs+4(a3) ; first 8 KB) and PRG image 0
		if NES_MAPPER=1
		move.b	#$10,mmc1Shift(a3)	; MMC1: no bits yet, PRG mode 3 (the
		move.b	#$0C,mmc1Ctrl(a3)	; last bank at $C000)
		endif
		if MMC3_IRQ
		lea	(RAM_Fami_Split).l,a5	; no split yet (MMC3_IRQ)
		moveq	#$100/4-1,d7
.split_clr:
		clr.l	(a5)+
		dbf	d7,.split_clr
		move.w	#$E7,sprHideY(a3)
		move.w	#$FFFF,splitV(a3)
		move.w	#$FFFF,winV(a3)
		move.w	#$FFFF,splitBlank(a3)
		move.l	#$FFFFFFFF,splitBank(a3)
		move.l	#$FFFFFFFF,splitBank+4(a3)
		endif
		if MMC5
		lea	(RAM_Fami_Mmc5).l,a5	; MMC5's registers, ExRAM and the
		move.w	#$1000/4-1,d7		; nametable pages: 0
.mmc5_clr:
		clr.l	(a5)+
		dbf	d7,.mmc5_clr
		move.w	#3,mmc5PrgMode(a3)	; (at power on)
		move.w	#3,mmc5ChrMode(a3)
		move.l	#$00010203,mmc5ShownChr(a3)	; the tile sets as Nemul_LoadChr
		move.l	#$04050607,mmc5ShownChr+4(a3)	; makes them: the first 8 KB, the
		move.l	#$00010203,mmc5ShownChr+8(a3)	; BG's its first 4 KB; the set at
		move.l	#$FFFFFFFF,mmc5ShownTop(a3)	; tile $340, nothing yet
		move.w	#$FFFF,mmc5ShowTop(a3)		; (the planes drawn at the first
		move.w	#$FFFF,mmc5ShowBot(a3)		; NMI: mmc5Commit)
		move.w	#-1,mmc5LvY(a3)
		move.w	#-1,mmc5TopR1(a3)
		move.w	#-1,mmc5TopBlk(a3)
		move.w	#-1,mmc5TopBlkNew(a3)
		endif
		move.w	#1,cpuWram(a3)
		lea	(RAM_Fami_WRAM).l,a5	; and PRG RAM, cleared
		if CODE_6000
		lea	(PRG_6000).l,a6		; (mapper 40: PRG-ROM's bank 6 there)
		move.w	#$2000/4-1,d1
.wram_rom:
		move.l	(a6)+,(a5)+
		dbf	d1,.wram_rom
		lea	($C00000).l,a6
		move.w	#$FFFF,m40IrqLine(a3)	; (no IRQ: the counter held at 0)
		clr.w	m40IrqOn(a3)
		clr.w	m40IrqOnW(a3)
		clr.w	m40Split(a3)
		clr.w	m40InIrq(a3)
		clr.w	m40Taking(a3)
		else
		moveq	#0,d7
		move.w	#$2000/4-1,d1
.clrwram:
		move.l	d7,(a5)+
		dbf	d1,.clrwram
		endif
		if CHR_BANKED
		lea	(RAM_Fami_ChrCache).l,a5 ; no bank switches seen yet
		moveq	#32-1,d1		; (chrUpdate)
.chr_cache:
		clr.l	(a5)
		lea	512(a5),a5
		dbf	d1,.chr_cache
		endif
		movea.l	a0,a4			; CHR-ROM: after PRG-ROM (as romGrabPrg
		if PRG_8K			; leaves a4), or right after the header
		adda.l	#$10,a4			; (PRG mode 1: ROM_FILE)
		else
		adda.l	#$10+NES_PRG16*$4000,a4
		endif
		else
		moveq	#0,d7			; PRG-ROM copy
		move.b	4(a0),d7
		bsr	romGrabPrg
		lea	(RAM_Fami_Emu).l,a3	; romGrabPrg uses a3
		move.l	#RAM_Fami_ROM,cpuPrgImg(a3)
		endif
		move.w	d5,cpuMapper(a3)
	
	; Mirror check
		move.w	#0,d7			; 0 - horizontal
		btst	#0,6(a0)		; PPU mirroring
		beq.s	.mirror_set
		move.w	#1,d7			; 1 - vertical
.mirror_set:
		move.w	d7,ppuMirror(a3)
		move.w	#$400,ppuNtXor(a3)	; horizontal: 0 = 1, 2 = 3, the other half
		move.l	#$00400000,ppuCmdXor(a3) ; of the plane
		tst.w	d7
		beq.s	.xor_set
		move.w	#$800,ppuNtXor(a3)	; vertical: 0 = 2, 1 = 3, the other plane
		move.l	#$20000000,ppuCmdXor(a3)
.xor_set:
		
	; COPY CHR-ROM TO RAM, or use the (cleared) buffer as CHR-RAM
		move.l	a4,emuChrRom(a3)
		tst.b	5(a0)
		bne.s	.chr_rom
		move.w	#1,ppuChrRam(a3)
		bra.s	.chr_done
.chr_rom:
		if CHR_BANKED
		lea	chrSlotPtr(a3),a5	; the CHR-ROM each 1 KB of the
		move.l	a4,d7			; pattern tables shows (chrUpdate),
		moveq	#8-1,d1			; the first 8 KB as copied below
.chr_slots:
		move.l	d7,(a5)+
		addi.l	#$400,d7
		dbf	d1,.chr_slots
		if MMC5
		lea	chrBgSlotPtr(a3),a5	; (MMC5: and the BG set: the first
		move.l	a4,d7			; 4 KB, as Nemul_LoadChr makes it)
		moveq	#4-1,d1
.bg_slots:
		move.l	d7,(a5)+
		addi.l	#$400,d7
		dbf	d1,.bg_slots
		endif
		endif
		lea	(RAM_Fami_PPU).l,a5
		move.l	#$7FF,d7
.copy_chr:
		move.l	(a4)+,(a5)+
		dbf	d7,.copy_chr
.chr_done:
		adda	#$10,a0
		move.l	a0,emuPrgRom(a3)
		rts

; ====================================================================
; ----------------------------------------------------------------
; Copy PRG-ROM to RAM
;
; d7 - PRG-ROM size in 16 KB units (1 or 2)
; a0 - iNES file
; ----------------------------------------------------------------

romGrabPrg:
		lea	$10(a0),a4
		cmpi.b	#1,d7
		beq.w	.prg_16k
		cmpi.b	#2,d7
		beq.w	.prg_32k
		trap	#2
; ----------------------------------------------------------------
.prg_16k:
		lea	(RAM_Fami_ROM).l,a5
		lea	(RAM_Fami_ROM+$4000).l,a3
		move.l	#$FFF,d7
.rom_1:
		move.l	(a4)+,d3
		move.l	d3,(a5)+
		move.l	d3,(a3)+
		dbf	d7,.rom_1
		rts
; ----------------------------------------------------------------

.prg_32k:
		lea	(RAM_Fami_ROM).l,a5
		move.l	#$1FFF,d7
.copy:
		move.l	(a4)+,(a5)+
		dbf	d7,.copy
		rts

; ====================================================================
; ----------------------------------------------------------------
; Emulator start
; ----------------------------------------------------------------

emuStart:
		lea 	($FFFF8000),a0
		move.w	#$2FFF/4,d1
		moveq	#0,d0
.clrram:
		move.l	d0,(a0)+
		dbf	d1,.clrram

		lea	(ROM_FILE).l,a0
		bsr	Fami_LoadRom
		
		lea	($C00000).l,a6
		jsr	ppuMeasureLines
		bsr.w	apuInit
		lea 	(RAM_Fami_Emu),a4
		lea	(RAM_Fami_PPU).w,a3
		lea	(RAM_Fami_RAM).w,a2
		if FPS
		jsr	(fpsInit).l
		endif
		bsr.w	Nemul_LoadChr
		movea.l	cpuPrgImg(a4),a1	; PRG at $8000-$FFFF
		movea.l	a1,a0
		move.w	#cpuEntry,d0		; go to Entry
		add.w	d0,a0
		move.b	1(a0),d0
		lsl.w	#8,d0
		move.b	(a0),d0
		and.w	#$7FFF,d0
		movea.l	a1,a0
		adda	d0,a0
		move.w	#$8004,vdpReg00(a4)
		move.w	#$8174,vdpReg01(a4)
		move.w	#1,ppuAddrIncr(a4)		; $2000 is 0 at power on: +1
		move.w	#$FFFF,ppuCtrlLast(a4)		; (none written yet)
		if NMI_TAIL
		clr.b	nmiTail(a4)
		endif
		move.w	#$4EF9,(RAM_EmuLoop).l		; JMP opcode
		move.l	#emuLoop,(RAM_EmuLoop+2).l	; default emulation loop
		if RECOMP=0
		clr.b	(nhShort).w
		clr.b	(nhOwed).w
		endif
		moveq	#0,d0
		moveq	#0,d1
		moveq	#0,d2
		move.l	#$01002000,d3
		if RECOMP
		jmp	rcStart
		bra.s	emuLoop
		else
		bra.w	emuLoop			; (past emuLoopHold)
		endif

; --------------------------------------------------------
; a0 - Fami CPU current PC
; a1 - Fami PRG address
; a2 - Fami RAM address (for zero addressing)
; a3 - Fami PPU Buffer
; a4 - Fami EMU Buffer
; a5 - Used on temporal tasks
; a6 - VDP data point
; 
; d0 - A register
; d1 - X register
; d2 - Y register
; d3 - Fami STACK Point | Current SR
; d4 - free
; d5 - free
; d6 - free
; d7 - emu temporal input/output
; --------------------------------------------------------

; The 6502's N, Z, V and C flags are kept in the 68k CCR
; (low byte of d3, with X mirroring C) so opcodes can use
; the 68k's own flag results. I and D are kept separately.
; famiGetP/famiSetP convert to and from the 6502's P byte.

; ------------------------------------------------
; VBlank
; ------------------------------------------------

; An NMI held until the game's own code waits for it. On a NES the NMI
; handler takes a part of a frame, and the code it returns to has done
; its frame's work, and waits, long before the next NMI. An interpreted
; handler can take most of a frame, or more (Pac-Man's reads 21 tiles
; back through $2007): the next NMI then came into the middle of that
; work (Pac-Man's, as it copied a list for the handler to draw: the
; handler ran off its unfinished end, forever), or, taken as the handler
; returned, before any of it. So (mos_RTI):
; - where an NMI came as the game's code waited for it (nhWaits: the
;   game keeps up, and counts on its turn) and its handler returns in
;   the last third of its frame, or after the next VBlank, the next NMI
;   waits until that code waits again, or until the next VBlank (the
;   one after, for a handler that outlasted its own);
; - where it came into the game's work (the game is behind, and copes,
;   as on a NES: Super Mario Bros. 2 mostly is) or into a loop that
;   waits for nothing (Super Mario Bros.' JMP to itself: all its work is
;   in the handler), NMIs come as ever, at each VBlank; but after a
;   handler that outlasted its frame, not as it returns: that code has
;   until the next VBlank first, or until it waits.
; It waits when it's in a loop nhWaits knows (looked for every 32
; instructions), or is seen at the same place with the same X, Y and S
; a third time (whatever it does to A or memory meanwhile, as Contra's
; loop stirring its random seed, or between, as Ice Climber's, which
; calls a routine with a loop of its own; a loop at work steps one of
; them), looked at from where it is then after 256 instructions that
; didn't come there. A hold that ends at a VBlank keeps the NMI it held
; back for when that one's handler returns (nhOwed), so none is lost.
; (Recompiled code has its own way: rcNmiDue.)
		if RECOMP=0
nhArm:
		move.w	a0,(nhPc).w
		move.b	d1,(nhX).w
		move.b	d2,(nhY).w
		swap	d3
		move.b	d3,(nhS).w
		swap	d3
		move.b	#2,(nhCnt).w
		move.b	#32,(nhWin).w
		move.b	#8,(nhLook).w
		rts

; d4 - the VBlanks the hold may last.
nhStart:
		move.b	d4,(nhLeft).w
		bsr.s	nhArm
		clr.w	FamiMdVint(a4)
		move.l	#emuLoopHold,(RAM_EmuLoop+2).l
		rts

; Is the code at a0 in a loop that waits for something: up to 6
; instructions on, loads, compares and branches only (nhOps), a branch
; back to no more than 12 bytes before a0? (Or a JMP back there, past a
; branch out: not with 8 KB banks.) Returns Z set if so.
nhWaits:
		movem.l	d6/a5,-(sp)
		movea.l	a0,a5
		moveq	#0,d4
		moveq	#5,d6			; (bit 31: a branch seen)
.next:
		move.b	(a5),d4
		move.b	nhOps(pc,d4.w),d4
		beq.s	.no
		bmi.s	.branch
		btst	#6,d4
		bne.s	.jmp
		adda.w	d4,a5
		dbra	d6,.next
		bra.s	.no
.branch:
		bset	#31,d6
		move.b	1(a5),d4
		addq.l	#2,a5
		ext.w	d4
		bpl.s	.on			; forward: a way out, go on past it
		lea	(a5,d4.w),a5		; where it goes back to
.back:
		cmpa.l	a0,a5
		bhi.s	.no
		lea	12(a5),a5
		cmpa.l	a0,a5
		bcs.s	.no
		moveq	#0,d4			; (Z)
		bra.s	.out
.on:
		moveq	#0,d4
		dbra	d6,.next
.no:
		moveq	#1,d4
.out:
		movem.l	(sp)+,d6/a5
		rts
.jmp:
		if PRG_8K
		bra.s	.no
		else
		tst.l	d6			; only past a branch out
		bpl.s	.no
		move.b	2(a5),d4
		lsl.w	#8,d4
		move.b	1(a5),d4
		andi.l	#$7FFF,d4
		lea	(a1,d4.l),a5
		bra.s	.back
		endif

; nhWaits' instructions: 1-3, the bytes of one it goes on past; $80: a
; branch; $40: JMP; 0: any other
nhOps:
		dc.b $00,$00,$00,$00,$00,$02,$00,$00,$00,$02,$00,$00,$00,$03,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00
		dc.b $00,$00,$00,$00,$02,$02,$00,$00,$00,$02,$00,$00,$03,$03,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00
		dc.b $00,$00,$00,$00,$00,$02,$00,$00,$00,$02,$00,$00,$40,$03,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$01,$00,$00,$00,$00,$00,$00,$00
		dc.b $02,$00,$02,$00,$02,$02,$02,$00,$01,$02,$01,$00,$03,$03,$03,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b $02,$00,$00,$00,$02,$02,$00,$00,$00,$02,$00,$00,$03,$03,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
		dc.b $02,$00,$00,$00,$02,$00,$00,$00,$00,$00,$01,$00,$03,$00,$00,$00
		dc.b $80,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

emuLoopHold:
		tst.w	FamiMdVint(a4)		; the next VBlank: its last?
		bne.s	.vblank
		move.w	a0,d4
		cmp.w	(nhPc).w,d4
		bne.s	.away
		cmp.b	(nhX).w,d1
		bne.s	.away
		cmp.b	(nhY).w,d2
		bne.s	.away
		swap	d3
		cmp.b	(nhS).w,d3
		bne.s	.away_s
		swap	d3
		subq.b	#1,(nhCnt).w
		bne.w	emuVint
		bra.s	.take			; it waits: its NMI
.away_s:
		swap	d3
.away:
		subq.b	#1,(nhWin).w
		bne.w	emuVint
		move.b	#32,(nhWin).w
		bsr.w	nhWaits			; in a loop that waits?
		beq.s	.take
		subq.b	#1,(nhLook).w
		bne.w	emuVint
		bsr.w	nhArm			; (not there again for long: from here)
		bra.w	emuVint
.vblank:
		subq.b	#1,(nhLeft).w
		beq.s	.last
		clr.w	FamiMdVint(a4)
		bra.w	emuVint
.last:
		st	(nhOwed).w		; this VBlank's NMI, and the one kept
.take:						; back as its handler returns (mos_RTI)
		move.l	#emuLoop,(RAM_EmuLoop+2).l
		endif
famiVInt:
		clr.w	FamiMdVint(a4)
		move.w	#$80,ppuStatus(a4)
		tst.w	cpuFamiVint(a4)		; in the NMI handler: the next NMI
		beq.s	.first			; when it returns (mos_RTI), unless
		bclr	#7,ppuSp0Wait(a4)	; the handler waits for a sprite 0
		beq.s	.late			; hit that this NMI must end
		tst.w	ppuNmiFlag(a4)		; (rdPPU_Status)
		beq.s	.late
		clr.w	vbLate(a4)
		bra.s	.take
.first:
		tst.w	ppuNmiFlag(a4)
		beq.s	emuVint
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; in MMC3's IRQ handler: when its last
		beq.s	.not_irq		; returns (mos_RTI), as on a NES, where
		addq.w	#1,irqVbls(a4)		; it's long done by VBlank, unless it
		cmpi.w	#8,irqVbls(a4)		; isn't after 8
		bcs.s	.late
.not_irq:
		endif
		if NMI_TAIL
		tst.b	nmiTail(a4)		; what the handler left for after its
		bne.s	.tail			; RTI still runs (nmiTailStart,
		endif				; nmiTailR6)
		if RECOMP=0
		tst.b	(nhShort).w		; after a handler that left the game's
		beq.s	.take			; code little of the frame: once that
		clr.b	(nhShort).w		; waits again (emuLoopHold), if it
		bsr.w	nhWaits			; doesn't already
		beq.s	.take
		moveq	#1,d4
		bsr.w	nhStart
		bra.w	emuVint
		endif
.take:
		jmp	doVint			; NMI: out of line, see after cpu.asm
.late:
		move.w	#1,vbLate(a4)
		bra.s	emuVint
		if NMI_TAIL
.tail:
		cmpi.b	#17,nmiTail(a4)		; no NMI for this VBlank (as on a
		bcs.w	emuVint			; NES, where the work is long done),
						; unless after 16 it never ends
		clr.b	nmiTail(a4)
		clr.b	nmiTailMain(a4)
		bra.s	.take
		endif


; ------------------------------------------------
; Main Loop
; ------------------------------------------------

		if RECOMP=0
famiVIntFar:					; (famiVInt is too far for emuLoop's
		bra.w	famiVInt		; short branch with the hold's code)
		endif
emuLoop:
		tst.w	FamiMdVint(a4)
		if RECOMP
		bne.s	famiVInt
		else
		bne.s	famiVIntFar
		endif
		if CODE_6000
		tst.w	m40IrqOn(a4)		; mapper 40's IRQ counter runs
		bne.w	m40IrqCheck
		endif
		if MMC5
		tst.w	mmc5IrqArm(a4)		; MMC5's IRQ is yet to come
		bne.w	mmc5IrqCheck
		endif
emuVint:
		clr.w	d4
		move.b	(a0)+,d4
		add.w	d4,d4
		move.w	mosCpu(pc,d4.w),d6
		jmp	mosCpu(pc,d6.w)	; mosCpu must stay right after this

		
; ====================================================================

		include	"emu/cpu.asm"		; 6502 CPU, must follow emuVint

; ------------------------------------------------
; Take the NMI (from famiVInt)
doVint:
		move.l	#emuVint,(RAM_EmuLoop+2).l
		if CODE_6000
		tst.w	m40IrqOn(a4)			; (mapper 40's IRQ counter runs:
		beq.s	.no_m40				; emuLoop looks at it)
		move.l	#emuLoop,(RAM_EmuLoop+2).l
.no_m40:
		endif
		if MMC5
		move.w	mmc5IrqArm(a4),mmc5IrqLeft(a4)	; (one yet to come: mmc5Commit)
		tst.w	mmc5IrqOn(a4)			; (MMC5's IRQ: each frame while it's
		beq.s	.no_mmc5			; on, at its line, mmc5IrqCheck,
		move.w	#1,mmc5IrqArm(a4)		; from line 0: VBlank's 21 on)
		move.w	vNmi(a4),d5
		addi.w	#21,d5
		cmp.w	mdLines(a4),d5
		bcs.s	.arm_clock
		sub.w	mdLines(a4),d5
.arm_clock:
		move.w	d5,mmc5ArmClock(a4)
		move.l	#emuLoop,(RAM_EmuLoop+2).l
.no_mmc5:
		endif
		clr.b	(RAM_NmiVbls).w			; (MD_Vint: $2001)
		if NMI_TAIL
		tst.w	cpuFamiVint(a4)			; where the handler's RTI comes back
		bne.s	.nested				; to, unless it goes on elsewhere
		move.l	a0,d4				; (mos_RTI)
		sub.l	a1,d4
		ori.w	#$8000,d4
		move.w	d4,nmiRetPc(a4)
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
		bsr.w	ppuFrameStart
		if MMC5
		jsr	(mmc5Commit).l			; (the frame that ended, on screen)
		endif

		bsr	famiGetP		; Save PC and P (B clear)
		move.b	d5,d7
		andi.b	#$EF,d7
		swap	d3
		if CODE_6000
		bsr.w	pcOf
		else
		move.l	a0,d4
		sub.l	a1,d4
		endif
		move.b	d4,d5
		lsr.w	#8,d4
		if CODE_6000=0
		or.b	#$80,d4
		endif
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		move.b	d7,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)

		movea.l	a1,a0			; PRG at $8000-$FFFF
		move.w	#cpuNMI,d6		; go to NMI
		add.w	d6,a0
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		if CODE_6000
		bsr.w	pcGo
		else
		and.w	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l	a1,a0
		add.w	d6,a0
		endif
		endif
		jmp	emuVint

		if CODE_6000
; ------------------------------------------------
; Mapper 40's IRQ is taken (m40IrqCheck, rcM40Irq): the counter stops,
; and its handler's $2000 and $2005 writes are a split, as after sprite
; 0's hit (hsChoose), from line 32 (m40SplitLine); its RTI is its own
; (m40InIrq)
m40IrqTaken:
		clr.w	m40IrqOn(a4)
		clr.w	m40IrqOnW(a4)
		move.w	#2,ppuSp0State(a4)
		move.w	hsCurN(a4),hsHitN(a4)
		move.w	#1,m40Split(a4)
		move.w	#1,m40InIrq(a4)
		rts

; ------------------------------------------------
; Mapper 40's IRQ (from emuLoop, while its counter runs): due 4096 CPU
; cycles after the write that started it, 36 lines (m40IrqLine, by
; the V counter: ppuClock), if the I flag lets it in. The counter
; stops at 4096 until a write to $8000-$9FFF; one IRQ is taken.
m40IrqCheck:
		tst.w	cpuModeIntDis(a4)
		bne.w	emuVint
		bsr.w	ppuClock
		sub.w	m40IrqLine(a4),d5
		bpl.s	.since
		add.w	mdLines(a4),d5
.since:
		cmpi.w	#36,d5
		bcs.w	emuVint
		bsr.w	m40IrqTaken
		bsr	famiGetP		; push the PC and P (B clear), as doVint
		move.b	d5,d7
		andi.b	#$EF,d7
		swap	d3
		bsr.w	pcOf
		move.b	d4,d5
		lsr.w	#8,d4
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		move.b	d7,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		moveq	#0,d7
		move.w	#1,cpuModeIntDis(a4)
		movea.l	a1,a0			; and to the IRQ vector's address
		move.w	#cpuIRQ,d6
		adda.w	d6,a0
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		bsr.w	pcGo
		bra.w	emuVint
		endif

		if MMC5
; ------------------------------------------------
; MMC5's scanline IRQ (from emuLoop, while it's to come this frame):
; taken at its line ($5203) of the frame's line count (ppuLine), if
; the I flag lets it in. $5204's bit 7 says it came. Its handler's
; $2000 and $2005 writes are a split from that line, as after sprite
; 0's hit (mmc5SplitLine); its RTI is its own (mmc5InIrq).
mmc5IrqCheck:
		tst.w	mmc5IrqOn(a4)
		beq.w	.off
		tst.w	mmc5IrqLine(a4)		; (line 0: never, as on a NES: Castlevania
		beq.w	.off			; III's opening sets it to end its chain)
		tst.w	cpuModeIntDis(a4)
		bne.w	emuVint
		move.w	sr,-(sp)		; its lines from where the game turned
		move.w	#$2700,sr		; it on (mmc5ArmClock): there its VBlank
		bsr.w	ppuClock		; work is done, here however long that
		move.w	(sp)+,sr		; took (Castlevania III's, in its NMI
		sub.w	mmc5ArmClock(a4),d5	; handler, sets the banks above the
		bpl.s	.since			; IRQ's line after its CLI)
		add.w	mdLines(a4),d5
.since:
		cmp.w	mmc5IrqLine(a4),d5
		bcs.w	emuVint
		clr.w	mmc5IrqArm(a4)
		jsr	(mmc5IrqSnap).l		; (the frame above its line: mmc5Commit)
		move.w	#$80,mmc5IrqPend(a4)
		move.w	#1,mmc5InIrq(a4)
		move.w	#2,ppuSp0State(a4)
		move.w	hsCurN(a4),hsHitN(a4)
		move.w	#1,mmc5Split(a4)
		bsr	famiGetP		; push the PC and P (B clear), as doVint
		move.b	d5,d7
		andi.b	#$EF,d7
		swap	d3
		move.l	a0,d4
		sub.l	a1,d4
		move.b	d4,d5
		lsr.w	#8,d4
		or.b	#$80,d4
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		move.b	d7,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		moveq	#0,d7
		move.w	#1,cpuModeIntDis(a4)
		movea.l	a1,a0			; and to the IRQ vector's address
		move.w	#cpuIRQ,d6
		adda.w	d6,a0
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		and.w	#$7FFF,d6
		bsr.w	prgPc
		bra.w	emuVint
.off:
		clr.w	mmc5IrqArm(a4)
		bra.w	emuVint
		endif

		include	"emu/memory.asm"	; CPU memory map
		include	"emu/ppu.asm"		; PPU
		if MMC5
		include	"emu/mmc5.asm"		; MMC5's screen
		endif
		include	"emu/vlines.asm"	; lines a frame, and the V counter's
		include	"emu/apu.asm"		; APU (sound)
		if RECOMP
		include	"emu/recomp.asm"	; recompiled code support
		include	"out/recomp.asm"	; from tools/recomp6502.py
		endif
		if FPS
		include	"emu/fps.asm"		; FPS counter
		endif

; ====================================================================

		include	"system/md/error.asm"	; Error screen

		include	"emu/ppu_tables.asm"	; PPU lookup tables (big: last)

; ====================================================================

		align $8000
EndOfRom:

; ====================================================================
; ----------------------------------------------------------------
; ROM are here
; ----------------------------------------------------------------

		if PRG_8K
ROM_FILE:	binclude "out/nes_rom.bin",0,$10	; copied here by build.sh: its header,
		binclude "out/nes_rom.bin",$10+NES_PRG16*$4000	; then CHR-ROM (PRG mode 1:
		else					; its PRG is in PRG_FRAMES, below)
ROM_FILE:	binclude "out/nes_rom.bin"	; copied here by build.sh
		endif

; ----------------------------------------------------------------
; Banked PRG-ROM (mappers 2 and 4): a 32 KB image of $8000-$FFFF
; for each 16 KB bank at $8000, with the last bank at $C000. The
; CPU runs code and reads PRG through a1, the image's start, so a
; bank switch only moves a1 (and the PC in it, a0: prgSwitch). The
; images are 32 KB aligned: a0's low 15 bits are the PC's (mos_JSR).
; ----------------------------------------------------------------

		if PRG_8K
; MMC3 with R6's and R7's 8 KB banks switched apart (PRG_8K): R7's at
; $A000, and R6's at $C000 with the second to last bank at $8000 (PRG
; mode 1, as Super Mario Bros. 3), or at $8000 with the second to last
; at $C000 (mode 0, as Mega Man 3: PRG_R6); the last at $E000. A 32 KB
; frame for each bank, of the fixed banks and the bank at both R6's
; place and R7's: the CPU runs code and reads PRG through R7's (a1),
; but in R6's 8 KB through R6's (prgFrameC, prgPc). They are 32 KB
; aligned too.
		align $8000
PRG_FRAMES:
prgImage	set 0
		rept NES_PRG16*2
		if MMC5			; (MMC5, PRG mode 2: the 16 KB bank at
		binclude "out/nes_rom.bin",$10+(prgImage&$FE)*$2000,$4000	; $8000 that has this
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000		; 8 KB, and this one at
		elseif PRG_R6=$C000	; $C000: mmc5Write)
		binclude "out/nes_rom.bin",$10+(NES_PRG16*2-2)*$2000,$2000
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000
		else
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000
		binclude "out/nes_rom.bin",$10+(NES_PRG16*2-2)*$2000,$2000
		endif
		binclude "out/nes_rom.bin",$10+(NES_PRG16*2-1)*$2000,$2000
prgImage	set prgImage+1
		endm
		elseif PRG_BANKED
		align $8000
PRG_IMAGES:
prgImage	set 0
		if MMC1_32K			; (MMC1's 32 KB banks as they are)
		binclude "out/nes_rom.bin",$10,NES_PRG16*$4000
		elseif NES_MAPPER=40		; (mapper 40: banks 4, 5, the one at
		rept NES_PRG16*2		; $C000 and 7; bank 6 is at $6000)
		binclude "out/nes_rom.bin",$10+4*$2000,$2000
		binclude "out/nes_rom.bin",$10+5*$2000,$2000
		binclude "out/nes_rom.bin",$10+prgImage*$2000,$2000
		binclude "out/nes_rom.bin",$10+7*$2000,$2000
prgImage	set prgImage+1
		endm
PRG_6000:	binclude "out/nes_rom.bin",$10+6*$2000,$2000
		else
		rept NES_PRG16
		binclude "out/nes_rom.bin",$10+prgImage*$4000,$4000
		binclude "out/nes_rom.bin",$10+(NES_PRG16-1)*$4000,$4000
prgImage	set prgImage+1
		endm
		endif
		endif

; ----------------------------------------------------------------
; MMC3 games' CHR-ROM as MD tiles, from tools/nesinfo.py: for the
; BG, then for sprites (opaque pixels +8), 2 bytes for each byte of
; CHR-ROM. Their bank switches copy these to VRAM (chrUpdate), which
; is much faster than converting the tiles. Then a word for each
; tile, its ID: the number of the first tile like it.
; ----------------------------------------------------------------

		if CHR_BANKED
		rompad	(*+$1FFFF)&$FFFE0000	; 128 KB aligned (a DMA can't cross 128 KB)
CHR_MD:		binclude "out/chr_md.bin"
CHR_ID		equ CHR_MD+NES_CHR8*$8000
		else
CHR_MD		equ 0
CHR_ID		equ 0
		endif
