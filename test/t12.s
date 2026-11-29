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
.org $4000
start:  stz $10
        jsr ad_reset
        REGS $0010, $8000, $0000, $0000
        CHK ad_write
        REGS $0010, $8000, $0000, $0000
        CHK ad_read
        REGS $0010, $0082, $0000, $0300
        CHK ad_read
        REGS $0001, $0082, $0000, $0340
        CHK cd_read
        REGS $0001, $8000, $0000, $0140
        CHK cd_read
        REGS $0001, $2000, $0000, $FF40
        CHK cd_read
        REGS $0001, $0000, $0000, $0040
        CHK ad_trans
        REGS name, $8000, $0010, $0000
        CHK bm_write
        REGS name, $8000, $0010, $0000
        CHK bm_read
        CHK bm_free
        REGS $0001, $8000, 0, 0
        CHK bm_files
        REGS name, 0, 0, 0
        CHK bm_delete
        REGS $889F, $8000, 0, 0
        CHK ex_getfnt
        REGS $889F, $8000, 0, $0100
        CHK ex_getfnt
        REGS $0003, $8000, $0000, $C300
        CHK cd_play
        CHK cd_pause
        REGS $0000, $8000, 0, 0
        CHK cd_subq
        REGS $0002, $8000, 0, 0
        CHK cd_dinfo
        REGS $0002, $8000, $0003, 0
        CHK cd_base
        REGS $1234, $0056, 0, 0
        CHK ma_mul16u
        CHK ma_div16s
        CHK ma_sqrt
        lda #45
        CHK ma_sin
        CHK ex_joysns
        CHK ex_colorcmd
        lda #0
        ldx #32
        ldy #28
        CHK ex_scrmod
        CHK ex_satclr
        CHK ex_sprput
        CHK ex_rnd
        lda #12
        CHK ex_binbcd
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
