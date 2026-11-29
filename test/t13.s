.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.macro REGS ax, bx, cx, dx
        lda #<(ax)
        sta _al
        lda #>(ax)
        sta _ah
        lda #<(bx)
        sta _bl
        lda #>(bx)
        sta _bh
        lda #<(cx)
        sta _cl
        lda #>(cx)
        sta _ch
        lda #<(dx)
        sta _dl
        lda #>(dx)
        sta _dh
.endmacro
.macro CHK fn
        ldx #$5A
        ldy #$A5
        jsr fn
        jsr log
.endmacro
.macro CHK2 fn
        ldx #$5A
        ldy #$A5
        jsr fn
        jsr log
.endmacro
.org $4000
start:  stz $10
        lda #1
        ldx #$5A
        ldy #$A5
        jsr ex_setvec
        jsr log
        REGS $0102, $0304, $0010, $7000
        CHK ex_getver
        CHK ex_vsync
        CHK ex_rcron
        CHK ex_rcroff
        CHK ex_irqon
        CHK ex_bgon
        CHK ex_bgoff
        CHK ex_spron
        CHK ex_sproff
        CHK ex_dspon
        CHK ex_dspoff
        CHK ex_sprdma
        CHK ex_vmode
        CHK ex_hmode
        CHK ex_memopen
        CHK ad_reset
        CHK ad_stop
        CHK ad_stat
        CHK cd_contnts
        CHK ex_joyrep
        CHK ex_setdma
        CHK ma_mul8u
        CHK ma_mul8s
        CHK ma_div16u
        CHK $E0ED
        CHK $E0F0
        lda #1
        CHK ex_scrsiz
        lda #0
        CHK ex_dotmod
        lda #0
        CHK ex_imode
        lda #0
        CHK ex_dmamod
        lda #18
        CHK ex_bcdbin
        lda #30
        CHK ma_cos
        lda #20
        CHK ma_atni
        lda #0
        CHK cd_fade
        lda #0
        CHK cd_stat
        lda #1
        CHK cd_stat
        lda #$10
        CHK2 ex_setrcr
        lda #$00
        CHK2 ex_setred
        lda #$00
        CHK2 ex_setwrt
:       bra :-
fill:   pha
        phx
        ldx #5
:       lda pat,x
        sta $EC,x
        dex
        bpl :-
        plx
        pla
        rts
log:    php
        sta $2F00
        stx $2F01
        sty $2F02
        pla
        sta $2F03
        ldx $10
        ldy #0
:       lda $2F00,y
        sta $6000,x
        inx
        iny
        cpy #4
        bne :-
        stx $10
        rts
pat:    .byte $A1,$A2,$A3,$A4,$A5,$A6
name:   .byte 0,1,"ZPTESTFILE"
