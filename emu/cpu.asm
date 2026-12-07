; ====================================================================
; ----------------------------------------------------------------
; 6502 CPU
;
; mosCpu is the opcode jump table, one handler per opcode.
; emuVint in md.asm dispatches into it with an 8-bit PC-relative
; jump, so this file must be included right after it. Register
; use is described above emuLoop.
; ----------------------------------------------------------------

; ----------------------------------------------------------------
mosCpu:		dc.w mos_BRK-mosCpu	; $00
		dc.w mos_ORA_indx-mosCpu	; $01
		dc.w mos_Null-mosCpu	; $02
		dc.w mos_Null-mosCpu	; $03
		dc.w mos_Null-mosCpu	; $04
		dc.w mos_ORA_zp-mosCpu	; $05
		dc.w mos_ASL_zp-mosCpu	; $06
		dc.w mos_Null-mosCpu	; $07
		dc.w mos_PHP-mosCpu	; $08
		dc.w mos_ORA_imm-mosCpu	; $09
		dc.w mos_ASL_acc-mosCpu	; $0A
		dc.w mos_Null-mosCpu	; $0B
		dc.w mos_Null-mosCpu	; $0C
		dc.w mos_ORA_abs-mosCpu	; $0D
		dc.w mos_ASL_abs-mosCpu	; $0E
		dc.w mos_Null-mosCpu	; $0F
		dc.w mos_BPL-mosCpu	; $10
		dc.w mos_ORA_indy-mosCpu	; $11
		dc.w mos_Null-mosCpu	; $12
		dc.w mos_Null-mosCpu	; $13
		dc.w mos_Null-mosCpu	; $14
		dc.w mos_ORA_zpx-mosCpu	; $15
		dc.w mos_ASL_zpx-mosCpu	; $16
		dc.w mos_Null-mosCpu	; $17
		dc.w mos_CLC-mosCpu	; $18
		dc.w mos_ORA_absy-mosCpu	; $19
		dc.w mos_Null-mosCpu	; $1A
		dc.w mos_Null-mosCpu	; $1B
		dc.w mos_Null-mosCpu	; $1C
		dc.w mos_ORA_absx-mosCpu	; $1D
		dc.w mos_ASL_absx-mosCpu	; $1E
		dc.w mos_Null-mosCpu	; $1F
		dc.w mos_JSR-mosCpu	; $20
		dc.w mos_AND_indx-mosCpu	; $21
		dc.w mos_Null-mosCpu	; $22
		dc.w mos_Null-mosCpu	; $23
		dc.w mos_BIT_zp-mosCpu	; $24
		dc.w mos_AND_zp-mosCpu	; $25
		dc.w mos_ROL_zp-mosCpu	; $26
		dc.w mos_Null-mosCpu	; $27
		dc.w mos_PLP-mosCpu	; $28
		dc.w mos_AND_imm-mosCpu	; $29
		dc.w mos_ROL_acc-mosCpu	; $2A
		dc.w mos_Null-mosCpu	; $2B
		dc.w mos_BIT_abs-mosCpu	; $2C
		dc.w mos_AND_abs-mosCpu	; $2D
		dc.w mos_ROL_abs-mosCpu	; $2E
		dc.w mos_Null-mosCpu	; $2F
		dc.w mos_BMI-mosCpu	; $30
		dc.w mos_AND_indy-mosCpu	; $31
		dc.w mos_Null-mosCpu	; $32
		dc.w mos_Null-mosCpu	; $33
		dc.w mos_Null-mosCpu	; $34
		dc.w mos_AND_zpx-mosCpu	; $35
		dc.w mos_ROL_zpx-mosCpu	; $36
		dc.w mos_Null-mosCpu	; $37
		dc.w mos_SEC-mosCpu	; $38
		dc.w mos_AND_absy-mosCpu	; $39
		dc.w mos_Null-mosCpu	; $3A
		dc.w mos_Null-mosCpu	; $3B
		dc.w mos_Null-mosCpu	; $3C
		dc.w mos_AND_absx-mosCpu	; $3D
		dc.w mos_ROL_absx-mosCpu	; $3E
		dc.w mos_Null-mosCpu	; $3F
		dc.w mos_RTI-mosCpu	; $40
		dc.w mos_EOR_indx-mosCpu	; $41
		dc.w mos_Null-mosCpu	; $42
		dc.w mos_Null-mosCpu	; $43
		dc.w mos_Null-mosCpu	; $44
		dc.w mos_EOR_zp-mosCpu	; $45
		dc.w mos_LSR_zp-mosCpu	; $46
		dc.w mos_Null-mosCpu	; $47
		dc.w mos_PHA-mosCpu	; $48
		dc.w mos_EOR_imm-mosCpu	; $49
		dc.w mos_LSR_acc-mosCpu	; $4A
		dc.w mos_Null-mosCpu	; $4B
		dc.w mos_JMP_abs-mosCpu	; $4C
		dc.w mos_EOR_abs-mosCpu	; $4D
		dc.w mos_LSR_abs-mosCpu	; $4E
		dc.w mos_Null-mosCpu	; $4F
		dc.w mos_BVC-mosCpu	; $50
		dc.w mos_EOR_indy-mosCpu	; $51
		dc.w mos_Null-mosCpu	; $52
		dc.w mos_Null-mosCpu	; $53
		dc.w mos_Null-mosCpu	; $54
		dc.w mos_EOR_zpx-mosCpu	; $55
		dc.w mos_LSR_zpx-mosCpu	; $56
		dc.w mos_Null-mosCpu	; $57
		dc.w mos_CLI-mosCpu	; $58
		dc.w mos_EOR_absy-mosCpu	; $59
		dc.w mos_Null-mosCpu	; $5A
		dc.w mos_Null-mosCpu	; $5B
		dc.w mos_Null-mosCpu	; $5C
		dc.w mos_EOR_absx-mosCpu	; $5D
		dc.w mos_LSR_absx-mosCpu	; $5E
		dc.w mos_Null-mosCpu	; $5F
		dc.w mos_RTS-mosCpu	; $60
		dc.w mos_ADC_indx-mosCpu	; $61
		dc.w mos_Null-mosCpu	; $62
		dc.w mos_Null-mosCpu	; $63
		dc.w mos_Null-mosCpu	; $64
		dc.w mos_ADC_zp-mosCpu	; $65
		dc.w mos_ROR_zp-mosCpu	; $66
		dc.w mos_Null-mosCpu	; $67
		dc.w mos_PLA-mosCpu	; $68
		dc.w mos_ADC_imm-mosCpu	; $69
		dc.w mos_ROR_acc-mosCpu	; $6A
		dc.w mos_Null-mosCpu	; $6B
		dc.w mos_JMP_ind-mosCpu	; $6C
		dc.w mos_ADC_abs-mosCpu	; $6D
		dc.w mos_ROR_abs-mosCpu	; $6E
		dc.w mos_Null-mosCpu	; $6F
		dc.w mos_BVS-mosCpu	; $70
		dc.w mos_ADC_indy-mosCpu	; $71
		dc.w mos_Null-mosCpu	; $72
		dc.w mos_Null-mosCpu	; $73
		dc.w mos_Null-mosCpu	; $74
		dc.w mos_ADC_zpx-mosCpu	; $75
		dc.w mos_ROR_zpx-mosCpu	; $76
		dc.w mos_Null-mosCpu	; $77
		dc.w mos_SEI-mosCpu	; $78
		dc.w mos_ADC_absy-mosCpu	; $79
		dc.w mos_Null-mosCpu	; $7A
		dc.w mos_Null-mosCpu	; $7B
		dc.w mos_Null-mosCpu	; $7C
		dc.w mos_ADC_absx-mosCpu	; $7D
		dc.w mos_ROR_absx-mosCpu	; $7E
		dc.w mos_Null-mosCpu	; $7F
		dc.w mos_Null-mosCpu	; $80
		dc.w mos_STA_indx-mosCpu	; $81
		dc.w mos_Null-mosCpu	; $82
		dc.w mos_Null-mosCpu	; $83
		dc.w mos_STY_zp-mosCpu	; $84
		dc.w mos_STA_zp-mosCpu	; $85
		dc.w mos_STX_zp-mosCpu	; $86
		dc.w mos_Null-mosCpu	; $87
		dc.w mos_DEY-mosCpu	; $88
		dc.w mos_Null-mosCpu	; $89
		dc.w mos_TXA-mosCpu	; $8A
		dc.w mos_Null-mosCpu	; $8B
		dc.w mos_STY_abs-mosCpu	; $8C
		dc.w mos_STA_abs-mosCpu	; $8D
		dc.w mos_STX_abs-mosCpu	; $8E
		dc.w mos_Null-mosCpu	; $8F
		dc.w mos_BCC-mosCpu	; $90
		dc.w mos_STA_indy-mosCpu	; $91
		dc.w mos_Null-mosCpu	; $92
		dc.w mos_Null-mosCpu	; $93
		dc.w mos_STY_zpx-mosCpu	; $94
		dc.w mos_STA_zpx-mosCpu	; $95
		dc.w mos_STX_zpy-mosCpu	; $96
		dc.w mos_Null-mosCpu	; $97
		dc.w mos_TYA-mosCpu	; $98
		dc.w mos_STA_absy-mosCpu	; $99
		dc.w mos_TXS-mosCpu	; $9A
		dc.w mos_Null-mosCpu	; $9B
		dc.w mos_Null-mosCpu	; $9C
		dc.w mos_STA_absx-mosCpu	; $9D
		dc.w mos_Null-mosCpu	; $9E
		dc.w mos_Null-mosCpu	; $9F
		dc.w mos_LDY_imm-mosCpu	; $A0
		dc.w mos_LDA_indx-mosCpu	; $A1
		dc.w mos_LDX_imm-mosCpu	; $A2
		dc.w mos_Null-mosCpu	; $A3
		dc.w mos_LDY_zp-mosCpu	; $A4
		dc.w mos_LDA_zp-mosCpu	; $A5
		dc.w mos_LDX_zp-mosCpu	; $A6
		dc.w mos_Null-mosCpu	; $A7
		dc.w mos_TAY-mosCpu	; $A8
		dc.w mos_LDA_imm-mosCpu	; $A9
		dc.w mos_TAX-mosCpu	; $AA
		dc.w mos_Null-mosCpu	; $AB
		dc.w mos_LDY_abs-mosCpu	; $AC
		dc.w mos_LDA_abs-mosCpu	; $AD
		dc.w mos_LDX_abs-mosCpu	; $AE
		dc.w mos_Null-mosCpu	; $AF
		dc.w mos_BCS-mosCpu	; $B0
		dc.w mos_LDA_indy-mosCpu	; $B1
		dc.w mos_Null-mosCpu	; $B2
		dc.w mos_Null-mosCpu	; $B3
		dc.w mos_LDY_zpx-mosCpu	; $B4
		dc.w mos_LDA_zpx-mosCpu	; $B5
		dc.w mos_LDX_zpy-mosCpu	; $B6
		dc.w mos_Null-mosCpu	; $B7
		dc.w mos_CLV-mosCpu	; $B8
		dc.w mos_LDA_absy-mosCpu	; $B9
		dc.w mos_TSX-mosCpu	; $BA
		dc.w mos_Null-mosCpu	; $BB
		dc.w mos_LDY_absx-mosCpu	; $BC
		dc.w mos_LDA_absx-mosCpu	; $BD
		dc.w mos_LDX_absy-mosCpu	; $BE
		dc.w mos_Null-mosCpu	; $BF
		dc.w mos_CPY_imm-mosCpu	; $C0
		dc.w mos_CMP_indx-mosCpu	; $C1
		dc.w mos_Null-mosCpu	; $C2
		dc.w mos_Null-mosCpu	; $C3
		dc.w mos_CPY_zp-mosCpu	; $C4
		dc.w mos_CMP_zp-mosCpu	; $C5
		dc.w mos_DEC_zp-mosCpu	; $C6
		dc.w mos_Null-mosCpu	; $C7
		dc.w mos_INY-mosCpu	; $C8
		dc.w mos_CMP_imm-mosCpu	; $C9
		dc.w mos_DEX-mosCpu	; $CA
		dc.w mos_Null-mosCpu	; $CB
		dc.w mos_CPY_abs-mosCpu	; $CC
		dc.w mos_CMP_abs-mosCpu	; $CD
		dc.w mos_DEC_abs-mosCpu	; $CE
		dc.w mos_Null-mosCpu	; $CF
		dc.w mos_BNE-mosCpu	; $D0
		dc.w mos_CMP_indy-mosCpu	; $D1
		dc.w mos_Null-mosCpu	; $D2
		dc.w mos_Null-mosCpu	; $D3
		dc.w mos_Null-mosCpu	; $D4
		dc.w mos_CMP_zpx-mosCpu	; $D5
		dc.w mos_DEC_zpx-mosCpu	; $D6
		dc.w mos_Null-mosCpu	; $D7
		dc.w mos_CLD-mosCpu	; $D8
		dc.w mos_CMP_absy-mosCpu	; $D9
		dc.w mos_Null-mosCpu	; $DA
		dc.w mos_Null-mosCpu	; $DB
		dc.w mos_Null-mosCpu	; $DC
		dc.w mos_CMP_absx-mosCpu	; $DD
		dc.w mos_DEC_absx-mosCpu	; $DE
		dc.w mos_Null-mosCpu	; $DF
		dc.w mos_CPX_imm-mosCpu	; $E0
		dc.w mos_SBC_indx-mosCpu	; $E1
		dc.w mos_Null-mosCpu	; $E2
		dc.w mos_Null-mosCpu	; $E3
		dc.w mos_CPX_zp-mosCpu	; $E4
		dc.w mos_SBC_zp-mosCpu	; $E5
		dc.w mos_INC_zp-mosCpu	; $E6
		dc.w mos_Null-mosCpu	; $E7
		dc.w mos_INX-mosCpu	; $E8
		dc.w mos_SBC_imm-mosCpu	; $E9
		dc.w mos_NOP-mosCpu	; $EA
		dc.w mos_Null-mosCpu	; $EB
		dc.w mos_CPX_abs-mosCpu	; $EC
		dc.w mos_SBC_abs-mosCpu	; $ED
		dc.w mos_INC_abs-mosCpu	; $EE
		dc.w mos_Null-mosCpu	; $EF
		dc.w mos_BEQ-mosCpu	; $F0
		dc.w mos_SBC_indy-mosCpu	; $F1
		dc.w mos_Null-mosCpu	; $F2
		dc.w mos_Null-mosCpu	; $F3
		dc.w mos_Null-mosCpu	; $F4
		dc.w mos_SBC_zpx-mosCpu	; $F5
		dc.w mos_INC_zpx-mosCpu	; $F6
		dc.w mos_Null-mosCpu	; $F7
		dc.w mos_SED-mosCpu	; $F8
		dc.w mos_SBC_absy-mosCpu	; $F9
		dc.w mos_Null-mosCpu	; $FA
		dc.w mos_Null-mosCpu	; $FB
		dc.w mos_Null-mosCpu	; $FC
		dc.w mos_SBC_absx-mosCpu	; $FD
		dc.w mos_INC_absx-mosCpu	; $FE
		dc.w mos_Null-mosCpu	; $FF

; ----------------------------------------------------------------

mos_Null:
		lsr.w	#1,d4
		bra.s	*

; ----------------------------------------------------------------

mos_ADC_imm:
		move.b	(a0)+,d7
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_ADC_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		ori.b	#4,d3
		move	d3,sr
		addx.b	d7,d0
		move	sr,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_imm:
		move.b	(a0)+,d7
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_AND_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		and.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ASL_acc:
		lsl.b	#1,d0
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ASL_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		lsl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ASL_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		lsl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ASL_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwASL
		bcc.w	rmwASL
		move.b	(a2,d6.w),d7
		lsl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ASL_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwASL
		bcc.w	rmwASL
		move.b	(a2,d6.w),d7
		lsl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_BCC:
		move.b	(a0)+,d6
		move	d3,sr
		bcs.s	.next
		ext.w	d6
		adda.w	d6,a0
.next:
		emuNext
; ----------------------------------------------------------------

mos_BCS:
		move.b	(a0)+,d6
		move	d3,sr
		bcc.s	.next
		ext.w	d6
		adda.w	d6,a0
.next:
		emuNext
; ----------------------------------------------------------------

mos_BEQ:
		move.b	(a0)+,d6
		move	d3,sr
		bne.s	.next
		ext.w	d6
		adda.w	d6,a0
.next:
		emuNext
; ----------------------------------------------------------------

mos_BIT_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		move.b	d7,d4
		andi.b	#$F1,d3
		lsl.b	#1,d7
		bcc.s	.no_n
		ori.b	#8,d3
.no_n:
		lsl.b	#1,d7
		bcc.s	.no_v
		ori.b	#2,d3
.no_v:
		and.b	d0,d4
		bne.s	.next
		ori.b	#4,d3
.next:
		emuNext
; ----------------------------------------------------------------

mos_BIT_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		move.b	d7,d4
		andi.b	#$F1,d3
		lsl.b	#1,d7
		bcc.s	.no_n
		ori.b	#8,d3

.no_n:
		lsl.b	#1,d7
		bcc.s	.no_v
		ori.b	#2,d3

.no_v:
		and.b	d0,d4
		bne.s	.next
		ori.b	#4,d3

.next:
		emuNext
; ----------------------------------------------------------------

mos_BMI:
		move.b	(a0)+,d6
		move	d3,sr
		bpl.s	.next
		ext.w	d6
		adda.w	d6,a0

.next:
		emuNext
; ----------------------------------------------------------------

mos_BNE:
		move.b	(a0)+,d6
		move	d3,sr
		beq.s	.next
		ext.w	d6
		adda.w	d6,a0

.next:
		emuNext
; ----------------------------------------------------------------

mos_BPL:
		move.b	(a0)+,d6
		move	d3,sr
		bmi.s	.next
		ext.w	d6
		adda.w	d6,a0

.next:
		emuNext

; ----------------------------------------------------------------
; $00 - BRK
; ----------------------------------------------------------------

mos_BRK:
		addq.l	#1,a0			; skip the padding byte
		bsr.w	famiGetP		; P with B set
		swap	d3			; push PC, P
		if CODE_6000
		bsr.w	pcOf
		else
		move.w	a0,d4
		endif
		move.b	d4,d6
		lsr.w	#8,d4
		if CODE_6000=0
		or.b	#$80,d4
		endif
		move.b	d4,(a2,d3.w)
		subq.b	#1,d3
		move.b	d6,(a2,d3.w)
		subq.b	#1,d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		move.w	#1,cpuModeIntDis(a4)

		movea.l	a1,a5			; PRG at $8000-$FFFF
		move.w	#cpuIRQ,d6		; go to IRQ
		add.w	d6,a5
		moveq	#0,d6
		move.b	1(a5),d6
		lsl.w	#8,d6
		move.b	(a5),d6
		if CODE_6000
		bsr.w	pcGo
		else
		and.w	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l	a1,a0
		add.l	d6,a0
		endif
		endif
		emuNext
; ----------------------------------------------------------------

mos_BVC:
		move.b	(a0)+,d6
		move	d3,sr
		bvs.s	.next
		ext.w	d6
		adda.w	d6,a0

.next:
		emuNext
; ----------------------------------------------------------------

mos_BVS:
		move.b	(a0)+,d6
		move	d3,sr
		bvc.s	.next
		ext.w	d6
		adda.w	d6,a0

.next:
		emuNext
; ----------------------------------------------------------------

mos_CLC:
		andi.b	#$EE,d3
		emuNext

; ----------------------------------------------------------------
; CLD - Clear Decimal mode
; ----------------------------------------------------------------

mos_CLD:
		move.w	#0,cpuModeDec(a4)
		emuNext

; ----------------------------------------------------------------
; CLI - Clear Interrupt disable
; ----------------------------------------------------------------

mos_CLI:
		move.w	#0,cpuModeIntDis(a4)
		if MMC3_IRQ
		bra.w	irqDue			; (MMC3's IRQ, if it waits)
		else
		emuNext
		endif

; ----------------------------------------------------------------

mos_CLV:
		andi.b	#$FD,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_imm:
		move.b	(a0)+,d7
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_indx:
		clr.w	d5
		clr.w	d4
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CMP_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		cmp.b	d7,d0
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPX_imm:
		move.b	(a0)+,d7
		cmp.b	d7,d1
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPX_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		cmp.b	d7,d1
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPX_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		cmp.b	d7,d1
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPY_imm:
		move.b	(a0)+,d7
		cmp.b	d7,d2
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPY_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		cmp.b	d7,d2
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_CPY_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		cmp.b	d7,d2
		move	sr,d5
		andi.w	#$D,d5
		eori.b	#1,d5
		andi.b	#2,d3
		or.b	d5,d3
		andi.b	#1,d5
		lsl.b	#4,d5
		or.b	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEC_zp:
		clr.w	d6
		move.b	(a0)+,d6
		subq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEC_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		subq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEC_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwDEC
		bcc.w	rmwDEC
		subq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEC_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwDEC
		bcc.w	rmwDEC
		subq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEX:
		subq.b	#1,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_DEY:
		subq.b	#1,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_imm:
		move.b	(a0)+,d7
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_EOR_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eor.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INC_zp:
		clr.w	d6
		move.b	(a0)+,d6
		addq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INC_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		addq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INC_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwINC
		bcc.w	rmwINC
		addq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INC_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwINC
		bcc.w	rmwINC
		addq.b	#1,(a2,d6.w)
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INX:
		addq.b	#1,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_INY:
		addq.b	#1,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------
; $4C - JMP $xxxx
; ----------------------------------------------------------------

mos_JMP_abs:
		moveq	#0,d6
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif
		emuNext

; ----------------------------------------------------------------
; $6C - JMP ($xxxx)
; ----------------------------------------------------------------

mos_JMP_ind:
		if CODE_6000			; (mapper 40: the pointer may be in
		moveq	#0,d6			; PRG-ROM: SMB2's JMP ($DFFC))
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		bsr.w	codeByte
		move.b	d5,d4
		addq.b	#1,d6			; (the high byte from the same page)
		bsr.w	codeByte
		lsl.w	#8,d5
		move.b	d4,d5
		move.w	d5,d6
		bsr.w	pcGo
		emuNext
		endif
		moveq	#0,d4
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		move.b	(a2,d6.w),d4
		add.b	#1,d6
		move.b	(a2,d6.w),d6
		lsl.w	#8,d6
		or.b	d4,d6

	; TODO: Check for more jump locations
		tst.w	d6
		bmi.s	.to_rom
		move.l	a2,a0
		adda	d6,a0
		emuNext
.to_rom:
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif
		emuNext

; ----------------------------------------------------------------
; $20 - JSR $xxxx
; ----------------------------------------------------------------

mos_JSR:
		moveq	#0,d6
		move.b	(a0)+,d4
		move.b	(a0),d6
		lsl.w	#8,d6
		move.b	d4,d6

		swap	d3
		if CODE_6000
		bsr.w	pcOf
		else
		move.w	a0,d4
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
		swap	d3
		
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif
		emuNext
; ----------------------------------------------------------------
; $A9 - LDA #$xx
; ----------------------------------------------------------------

mos_LDA_imm:
		move.b	(a0)+,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_abs:
		clr.w	d4
		clr.w	d6
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		bsr.w	addr_Read
		move.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		move.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		move.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------
; LDA (oper,X)

mos_LDA_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		move.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDA_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		move.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDX_imm:
		move.b	(a0)+,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDX_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDX_zpy:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d2,d6
		move.b	(a2,d6.w),d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDX_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		move.b	d7,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDX_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		move.b	d7,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDY_imm:
		move.b	(a0)+,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDY_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDY_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDY_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		move.b	d7,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LDY_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		move.b	d7,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LSR_acc:
		lsr.b	#1,d0
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_LSR_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		lsr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_LSR_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		lsr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_LSR_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwLSR
		bcc.w	rmwLSR
		move.b	(a2,d6.w),d7
		lsr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_LSR_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwLSR
		bcc.w	rmwLSR
		move.b	(a2,d6.w),d7
		lsr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------
; $EA - nop

mos_NOP:
		nop
		emuNext
; ----------------------------------------------------------------

mos_ORA_imm:
		move.b	(a0)+,d7
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		bsr.w	addr_Read
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ORA_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		or.b	d7,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_PHA:
		swap	d3
		move.b	d0,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		emuNext

; ----------------------------------------------------------------
; $08 - PHP
; ----------------------------------------------------------------

mos_PHP:
		bsr	famiGetP
		swap	d3
		move.b	d5,(a2,d3.w)
		subq.b	#1,d3
		swap	d3
		emuNext

; ----------------------------------------------------------------
; Convert between the 6502 P register and the emulator's flags
;
; N, Z, V and C live in the 68k CCR (low byte of d3, X mirrors C),
; I and D live in cpuModeIntDis and cpuModeDec.
; d3 must not be swapped when calling these.
; ----------------------------------------------------------------

; ----------------------------------------------------------------
; Read-modify-write instructions (ASL, LSR, ROL, ROR, INC, DEC, abs and
; abs,X) on an address past the 2 KB of RAM, $0800 on (its mirrors, PRG
; RAM, the PPU's, APU's and mapper's registers): the byte through
; addr_Read, and back through addr_Write, as LDA and STA do
;
; d6.w - the address
; ----------------------------------------------------------------

	; d7: the byte at d6.w
rmwRead:
		move.w	d6,d4			; d4: its low byte, d6: its high one
		andi.w	#$FF,d4
		lsr.w	#8,d6
		bra.w	addr_Read

rmwASL:
		move.w	d6,-(sp)		; (the address, for rmwWrite)
		bsr.s	rmwRead
		lsl.b	#1,d7
		bra.s	rmwShift
rmwLSR:
		move.w	d6,-(sp)
		bsr.s	rmwRead
		lsr.b	#1,d7
		bra.s	rmwShift
rmwROL:
		move.w	d6,-(sp)
		bsr.s	rmwRead
		move	d3,sr
		roxl.b	#1,d7
		bra.s	rmwShift
rmwROR:
		move.w	d6,-(sp)
		bsr.s	rmwRead
		move	d3,sr
		roxr.b	#1,d7
rmwShift:
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		bra.s	rmwWrite
rmwINC:
		move.w	d6,-(sp)
		bsr.s	rmwRead
		addq.b	#1,d7
		bra.s	rmwStep
rmwDEC:
		move.w	d6,-(sp)
		bsr.s	rmwRead
		subq.b	#1,d7
rmwStep:
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
rmwWrite:
		move.w	(sp)+,d6
		move.w	d6,d4
		andi.w	#$FF,d4
		lsr.w	#8,d6
		bra.w	addr_Write

		if PRG_8K
; MMC3, 8 KB banks (PRG_8K, PRG_FRAMES): a0 for the code at $8000 +
; d6.w ($0000-$7FFF), in R6's frame for R6's 8 KB (PRG_R6), else in
; R7's (a1)
prgPc:
		movea.l	a1,a0
		btst	#14,d6			; R6's: bits 14, 13 = 1, 0 at $C000
		if PRG_R6=$C000			; (PRG mode 1), or 0, 0 at $8000
		beq.s	.frame
		else
		bne.s	.frame
		endif
		btst	#13,d6
		bne.s	.frame
		movea.l	prgFrameC(a4),a0
.frame:
		adda.w	d6,a0
		rts
		endif

		if CODE_6000
; ----------------------------------------------------------------
; Mapper 40 (CODE_6000): code at $6000-$7FFF too, in RAM_Fami_WRAM
; (PRG-ROM's bank 6, copied there), and in NES RAM. pcGo: a0 for the
; 6502 address d6.w (d6 changed); pcOf: the 6502 address a0 is at, in
; d4.w.
; ----------------------------------------------------------------

pcGo:
		cmpi.w	#$8000,d6
		bcc.s	.rom
		cmpi.w	#$6000,d6
		bcs.s	.ram
		andi.l	#$1FFF,d6
		lea	(RAM_Fami_WRAM).l,a0
		adda.l	d6,a0
		rts
.ram:
		andi.l	#$7FF,d6
		movea.l	a2,a0
		adda.l	d6,a0
		rts
.rom:
		andi.l	#$7FFF,d6
		movea.l	a1,a0
		adda.l	d6,a0
		rts

; codeByte: the byte at the 6502 address d6.w in RAM, PRG-ROM at
; $6000-$7FFF or at $8000 on, in d5.b (uses a5)
codeByte:
		cmpi.w	#$8000,d6
		bcc.s	.rom
		cmpi.w	#$6000,d6
		bcc.s	.wram
		move.w	d6,d5
		andi.w	#$7FF,d5
		move.b	(a2,d5.w),d5
		rts
.wram:
		move.w	d6,d5
		andi.w	#$1FFF,d5
		lea	(RAM_Fami_WRAM).l,a5
		move.b	(a5,d5.w),d5
		rts
.rom:
		move.w	d6,d5
		andi.w	#$7FFF,d5
		move.b	(a1,d5.w),d5
		rts

pcOf:
		move.l	a0,d4
		cmpi.l	#RAM_Fami_WRAM,d4	; (PRG_IMAGES are below RAM)
		bcs.s	.rom
		cmpi.l	#RAM_Fami_WRAM+$2000,d4
		bcc.s	.ram
		addi.w	#$6000,d4
		rts
.ram:
		sub.l	a2,d4
		rts
.rom:
		ori.w	#$8000,d4
		rts
		endif

; Build P in d5 (bits 5 and 4 set; clear bit 4 for NMI/IRQ)
; Uses: d5, a5
famiGetP:
		lea	tblCcrToP(pc),a5
		move.w	d3,d5
		andi.w	#$0F,d5
		move.b	(a5,d5.w),d5
		tst.w	cpuModeIntDis(a4)
		beq.s	.no_i
		ori.b	#$04,d5
.no_i:
		tst.w	cpuModeDec(a4)
		beq.s	.no_d
		ori.b	#$08,d5
.no_d:
		rts

; Load flags from P in d5
; Uses: d5, a5
famiSetP:
		lea	tblPToCcr(pc),a5
		andi.w	#$FF,d5
		andi.b	#$E0,d3
		or.b	(a5,d5.w),d3
		clr.w	cpuModeIntDis(a4)
		btst	#2,d5
		beq.s	.no_i
		move.w	#1,cpuModeIntDis(a4)
.no_i:
		clr.w	cpuModeDec(a4)
		btst	#3,d5
		beq.s	.no_d
		move.w	#1,cpuModeDec(a4)
.no_d:
		rts

; CCR (N Z V C) -> P (N V 1 B . . Z C)
tblCcrToP:
.ccr := 0
		rept 16
		dc.b $30|((.ccr&8)<<4)|((.ccr&4)>>1)|((.ccr&2)<<5)|(.ccr&1)
.ccr := .ccr+1
		endm

; P -> CCR (X N Z V C, X = C)
tblPToCcr:
.p := 0
		rept 256
		dc.b ((.p&$80)>>4)|((.p&$40)>>5)|((.p&2)<<1)|((.p&1)*$11)
.p := .p+1
		endm
		align 2
; ----------------------------------------------------------------

mos_PLA:
		addi.l	#$10000,d3
		move.l	d3,d5
		swap	d5
		move.b	(a2,d5.w),d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext

; ----------------------------------------------------------------
; $28 - PLP
; ----------------------------------------------------------------

mos_PLP:
		swap	d3
		addq.b	#1,d3
		move.b	(a2,d3.w),d5
		swap	d3
		bsr	famiSetP
		emuNext
; ----------------------------------------------------------------

mos_ROL_acc:
		move	d3,sr
		roxl.b	#1,d0
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ROL_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROL_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROL_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwROL
		bcc.w	rmwROL
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROL_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwROL
		bcc.w	rmwROL
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxl.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROR_acc:
		move	d3,sr
		roxr.b	#1,d0
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_ROR_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROR_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROR_abs:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwROR
		bcc.w	rmwROR
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext
; ----------------------------------------------------------------

mos_ROR_absx:
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		lsl.w	#8,d6
		move.b	d4,d6
		add.w	d1,d6
		cmpi.w	#$800,d6		; past the 2 KB of RAM: rmwROR
		bcc.w	rmwROR
		move.b	(a2,d6.w),d7
		move	d3,sr
		roxr.b	#1,d7
		move	sr,d5
		andi.w	#$1D,d5
		andi.b	#$E2,d3
		or.w	d5,d3
		move.b	d7,(a2,d6.w)
		emuNext

; ----------------------------------------------------------------
; $40 - RTI
; 
; NOTE: Interrupt exit
; ----------------------------------------------------------------

mos_RTI:
		if MMC5
		tst.w	mmc5InIrq(a4)		; MMC5's IRQ handler's RTI (not the
		beq.s	.not_mmc5		; NMI handler's)
		clr.w	mmc5InIrq(a4)
		bra.w	.nonint
.not_mmc5:
		endif
		if CODE_6000
		tst.w	m40InIrq(a4)		; mapper 40's IRQ handler's RTI (in the
		beq.s	.not_m40		; NMI handler: not that one's)
		clr.w	m40InIrq(a4)
		bra.w	.nonint
.not_m40:
		endif
		tst.w	cpuFamiVint(a4)
		if RECOMP
		beq.s	.nonint
		else
		beq.w	.nonint			; (past the hold's code below)
		endif
		
		swap	d3			; Restore SR, PC
		moveq	#0,d6
		addq.b	#1,d3
		move.b	(a2,d3.w),d5
		addq.b	#1,d3
		move.b	(a2,d3.w),d4
		addq.b	#1,d3
		move.b	(a2,d3.w),d6
		lsl.w	#8,d6
		move.b	d4,d6
		swap	d3
		bsr	famiSetP
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif

		subq.w	#1,cpuFamiVint(a4)	; of an NMI taken in the NMI handler
		beq.s	.outer			; (famiVInt): back in that handler
		emuNext
.outer:
		bsr.w	chrBgDue		; (the BG table its VBlank work picked)
		move.l	#emuLoop,(RAM_EmuLoop+2).l
		if NMI_TAIL
		bsr.w	nmiTailStart
		endif
		if RECOMP
		tst.w	vbLate(a4)		; a VBlank came while the handler ran:
		beq.s	.on_time		; the next NMI now, not a frame later
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
		else
		clr.b	(nhShort).w		; (emuLoopHold, md.asm)
		if NMI_TAIL
		tst.b	nmiTail(a4)		; (the handler's work after its RTI
		beq.s	.no_tail		; holds NMIs its own way: famiVInt)
		clr.b	(nhOwed).w
		tst.w	vbLate(a4)
		beq.s	.on_time
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
		bra.s	.on_time
.no_tail:
		endif
		tst.b	(nhOwed).w		; the NMI a hold kept back until this
		beq.s	.none_owed		; one's VBlank: now
		clr.b	(nhOwed).w
		move.w	#1,FamiMdVint(a4)
		bra.s	.on_time
.none_owed:
		jsr	(nhWaits).l
		bne.s	.at_work
		move.w	vbLate(a4),d4		; the NMI came as the code it returns
		or.w	FamiMdVint(a4),d4	; to waited for it: that has its turn
		beq.s	.in_time		; before the next one, if a VBlank came
		moveq	#2,d4			; while the handler ran,
		bra.s	.hold
.in_time:
		jsr	ppuClock		; or if it returns in the last third
		move.w	d5,d4			; of the frame (famiVInt)
		add.w	d5,d5
		add.w	d4,d5
		move.w	mdLines(a4),d4
		add.w	d4,d4
		cmp.w	d4,d5
		scc	(nhShort).w
		bra.s	.on_time
.at_work:
		move.w	vbLate(a4),d4		; a VBlank came while the handler ran:
		or.w	FamiMdVint(a4),d4	; the next NMI not a frame later, but
		beq.s	.on_time		; not before that code had till the
		moveq	#1,d4			; next VBlank, or waits
.hold:
		clr.w	vbLate(a4)
		jsr	(nhStart).l
		endif
.on_time:
		if MMC3_IRQ
		move.w	irqNmiSave(a4),cpuInIrq(a4)	; (one that came in the IRQ handler
		bra.w	irqDue				; goes back to it) MMC3's IRQ
		else
		emuNext
		endif

.nonint:
		swap	d3
		moveq	#0,d6
		addq.b	#1,d3
		move.b	(a2,d3.w),d5
		addq.b	#1,d3
		move.b	(a2,d3.w),d4
		addq.b	#1,d3
		move.b	(a2,d3.w),d6
		lsl.w	#8,d6
		move.b	d4,d6
		swap	d3
		bsr	famiSetP
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif
		if MMC3_IRQ
		tst.w	cpuInIrq(a4)		; the IRQ handler's (MMC3_IRQ): the
		beq.s	.not_irq		; next one this frame, if it left one
		bsr.w	splitNext		; on (splitNext), or what's below its
		bne.w	irqTake			; line, as it set it
		clr.w	cpuInIrq(a4)
		bsr.w	splitDone
		tst.w	vbLate(a4)		; a VBlank came in the handlers
		beq.s	.not_irq		; (famiVInt): its NMI now
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
.not_irq:
		endif
		emuNext

		if MMC3_IRQ
; ----------------------------------------------------------------
; MMC3's scanline IRQ (MMC3_IRQ), once the game has turned it on
; ($E001: irqOn): taken when the NMI handler returns, if the I flag is
; clear then, else where the game clears it with CLI, but not in the
; NMI handler: its line is further down the screen than any the game
; draws then (its frame starts at VBlank). Not while the screen is
; off ($2001): the MMC3 counts the lines the PPU draws, and a game may
; be drawing to VRAM (the handler's $2006 would move its address).
; Not at a PLP or RTI: those come anywhere in the game's code, and the
; handler may count on what's in the switched banks then. The NMI
; handler's is the frame's first (the IRQ handler's RTI doesn't take
; one an NMI in it set: that would leave no time for the game's own
; work, where the interpreter is slow); a handler that leaves the IRQ
; on gets the next at its RTI (splitNext). Its PPU and CHR writes only
; go to what's below its line (cpuInIrq, splitBegin, splitDone).
; ----------------------------------------------------------------

irqDue:
		tst.w	irqOn(a4)
		beq.s	.none
		tst.w	ppuMaskOn(a4)		; (the MMC3 counts lines only while the
		beq.s	.none			; PPU draws them)
		tst.w	cpuInIrq(a4)
		bne.s	.none
		tst.w	cpuModeIntDis(a4)
		bne.s	.held
		tst.w	cpuFamiVint(a4)
		beq.s	irqTake
.none:
		emuNext
.held:
		move.w	#1,irqHeld(a4)		; (the I flag: ppuFrameStart)
		emuNext

irqTake:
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
		bsr.w	splitBegin
		movea.l	a1,a0			; and to the IRQ vector's address
		move.w	#cpuIRQ,d6
		adda.w	d6,a0
		move.b	1(a0),d6
		lsl.w	#8,d6
		move.b	(a0),d6
		and.w	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l	a1,a0
		adda.w	d6,a0
		endif
		emuNext
		endif

; ----------------------------------------------------------------
; $60 - RTS
; ----------------------------------------------------------------

mos_RTS:
		swap	d3
		moveq	#0,d6
		addq.b	#1,d3
		move.b	(a2,d3.w),d4
		addq.b	#1,d3
		move.b	(a2,d3.w),d6
		lsl.w	#8,d6
		move.b	d4,d6
		swap	d3
		addq.w	#1,d6
		if NMI_TAIL
		tst.b	nmiTail(a4)		; the end of the NMI handler's work
		bne.s	.tail			; after its RTI?
.not_tail:
		endif
		if CODE_6000
		bsr.w	pcGo
		else
		and.l	#$7FFF,d6
		if PRG_8K
		bsr.w	prgPc
		else
		movea.l a1,a0
		add.l 	d6,a0
		endif
		endif
		emuNext
		if NMI_TAIL
.tail:
		move.w	d6,d4
		bsr.s	nmiTailEnd
		bra.s	.not_tail
		endif

		if NMI_TAIL
; ----------------------------------------------------------------
; NMI_TAIL: the NMI handler's RTI (mos_RTI), not to where the NMI came:
; the handler changed its return address, to go on with its work there,
; and NMIs wait (famiVInt, rcNmiDue) until that returns there, with the
; stack as it is now (nmiTailEnd). Mega Man 3 runs its sound code that
; way, which a second NMI must not come into: it would switch the
; first's banks away. (rcTailStart in emu/recomp.asm does the same.)
; ----------------------------------------------------------------

nmiTailStart:
		move.l	a0,d4
		sub.l	a1,d4
		ori.w	#$8000,d4
		cmp.w	nmiRetPc(a4),d4
		beq.s	.no_tail
		move.b	#1,nmiTail(a4)
		clr.b	nmiTailMain(a4)
		move.l	d3,d4
		swap	d4
		move.b	d4,nmiRetSp(a4)
.no_tail:
		rts

; ----------------------------------------------------------------
; NMI_TAIL: an RTS to d4.w, leaving the stack in d3 (mos_RTS, and the
; RTS that ends the handler's work in translated code: Gen.tail_rts in
; tools/recomp6502.py). If it's the end of the NMI handler's work, back
; where the NMI came with the stack as its RTI left it, NMIs come again:
; recompiled, those due as the handler's RTI would have had them (rcRti
; leaves them to here): where the game next waits, or at once if one is
; a frame late or came while the handler ran; interpreted, from the next
; VBlank (not one that came meanwhile, at once: the code it comes back
; to, which the game's frames are made in, would never get to run where
; this takes a frame). d5 is lost.
; ----------------------------------------------------------------

nmiTailEnd:
		tst.b	nmiTailMain(a4)
		bne.s	.not_end
		cmp.w	nmiRetPc(a4),d4
		bne.s	.not_end
		move.l	d3,d5
		swap	d5
		cmp.b	nmiRetSp(a4),d5
		bne.s	.not_end
		if RECOMP
		tst.w	nmiCredit(a4)
		beq.s	.none_due
		move.w	#1,nmiWaitDue(a4)
		cmpi.w	#2,nmiCredit(a4)
		bcc.s	.now
.none_due:
		tst.w	vbLate(a4)
		beq.s	.no_vblank
.now:
		clr.w	vbLate(a4)
		move.w	#1,FamiMdVint(a4)
		move.w	#1,nmiWaitDue(a4)
.no_vblank:
		endif
		clr.b	nmiTail(a4)
.not_end:
		rts

; ----------------------------------------------------------------
; NMI_TAIL: R6 gets the bank in d7.b (mmc3Prg1, Gen.prg1_switch in
; tools/recomp6502.py; d4 is lost). The NMI handler's work
; after its RTI switches banks; the first it puts in R6 is noted, and
; if the game's own code puts that one there (Mega Man 3 does its sound
; work there itself when an NMI came as it switched banks, which the
; handler's work then left for it), NMIs are held as for the handler's
; until it puts another there: on a NES that work is done long before
; the next NMI, which would come into it here and do it again, and
; switch its banks away. Not one that came meanwhile then, but the next
; VBlank's: Mega Man 3 puts its bank back before it marks its switch
; done ($F6), and the handler's work, which an NMI there would find it
; in, would leave the sound work to it again, and so on each frame.
; ----------------------------------------------------------------
nmiTailR6:
		tst.b	nmiTail(a4)
		bne.s	.held
		move.w	nmiTailBank(a4),d4
		beq.s	.done
		cmp.b	d7,d4
		bne.s	.done
		move.b	#1,nmiTail(a4)
		st	nmiTailMain(a4)
.done:
		rts
.held:
		tst.b	nmiTailMain(a4)
		beq.s	.handler
		cmp.b	nmiTailBank+1(a4),d7	; the game's: done with that bank?
		beq.s	.done
		clr.b	nmiTail(a4)
		clr.b	nmiTailMain(a4)
		rts
.handler:
		tst.w	nmiTailBank(a4)		; the handler's work: its first
		bne.s	.done
		moveq	#0,d4
		move.b	d7,d4
		addi.w	#$100,d4
		move.w	d4,nmiTailBank(a4)
		rts
		endif
; ----------------------------------------------------------------

mos_SBC_imm:
		move.b	(a0)+,d7
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_zp:
		clr.w	d6
		move.b	(a0)+,d6
		move.b	(a2,d6.w),d7
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_zpx:
		clr.w	d6
		move.b	(a0)+,d6
		add.b	d1,d6
		move.b	(a2,d6.w),d7
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		bsr.w	addr_Read
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_absy:
		clr.w	d4
		clr.w	d5
		clr.b	d7
		move.b	(a0)+,d4
		move.b	(a0)+,d6
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_indx:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6

		bsr.w	addr_Read
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SBC_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		bsr.w	addr_Read
		eori.b	#$11,d3
		ori.b	#4,d3
		move	d3,sr
		subx.b	d7,d0
		move	sr,d3
		eori.b	#$11,d3
		emuNext
; ----------------------------------------------------------------

mos_SEC:
		ori.b	#$11,d3
		emuNext

; ----------------------------------------------------------------
; SED - Set Decimal mode
; ----------------------------------------------------------------

mos_SED:
		move.w	#1,cpuModeDec(a4)
		emuNext

; ----------------------------------------------------------------
; SEI - Set Interrupt disable
; ----------------------------------------------------------------

mos_SEI:
		move.w	#1,cpuModeIntDis(a4)
		emuNext

; ----------------------------------------------------------------

mos_STA_zp:
		clr.w	d4
		move.b	(a0)+,d4
		move.b	d0,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STA_zpx:
		clr.w	d4
		move.b	(a0)+,d4
		add.b	d1,d4
		move.b	d0,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STA_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		move.b	d0,d7
		bra.w	addr_Write
; ----------------------------------------------------------------
		emuNext
; ----------------------------------------------------------------

mos_STA_absx:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d1,d4
		addx.b	d7,d6
		move.b	d0,d7
		bra.w	addr_Write
; ----------------------------------------------------------------

mos_STA_absy:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		move.b	d0,d7
		bra.w	addr_Write
; ----------------------------------------------------------------
; STA (oper,X)

mos_STA_indx:
		clr.w	d5
		clr.w	d4
		clr.w	d6
		move.b	(a0)+,d5
		add.b	d1,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		move.b	d0,d7
		bra.w	addr_Write
; ----------------------------------------------------------------

mos_STA_indy:
		clr.w	d4
		clr.w	d5
		clr.w	d6
		move.b	(a0)+,d5
		move.b	(a2,d5.w),d4
		add.b	#1,d5
		move.b	(a2,d5.w),d6
		clr.b	d7
		add.b	d2,d4
		addx.b	d7,d6
		move.b	d0,d7
		bra.w	addr_Write
; ----------------------------------------------------------------

mos_STX_zp:
		clr.w	d4
		move.b	(a0)+,d4
		move.b	d1,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STX_zpy:
		clr.w	d4
		move.b	(a0)+,d4
		add.b	d2,d4
		move.b	d1,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STX_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		move.b	d1,d7
		bra.w	addr_Write
; ----------------------------------------------------------------
		emuNext
; ----------------------------------------------------------------

mos_STY_zp:
		clr.w	d4
		move.b	(a0)+,d4
		move.b	d2,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STY_zpx:
		clr.w	d4
		move.b	(a0)+,d4
		add.b	d1,d4
		move.b	d2,(a2,d4.w)
		emuNext
; ----------------------------------------------------------------

mos_STY_abs:
		clr.w	d4
		move.b	(a0)+,d4
		clr.w	d6
		move.b	(a0)+,d6
		move.b	d2,d7
		bra.w	addr_Write
; ----------------------------------------------------------------
		emuNext
; ----------------------------------------------------------------

mos_TAX:
		move.b	d0,d1
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_TAY:
		move.b	d0,d2
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------
; TSX

mos_TSX:
		swap	d3
		move.b	d3,d1
		swap	d3
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_TXA:
		move.b	d1,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
; ----------------------------------------------------------------

mos_TXS:
		swap	d3
		move.b	d1,d3
		swap	d3
		emuNext
; ----------------------------------------------------------------

mos_TYA:
		move.b	d2,d0
		move	sr,d5
		andi.w	#$C,d5
		andi.b	#$F3,d3
		or.w	d5,d3
		emuNext
