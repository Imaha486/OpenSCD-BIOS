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
.org $4000
start:  stz $10
        REGS name, $33B2, $0040, 0
        jsr bm_read
        jsr log
        jsr bm_free
        jsr log
        REGS name, $33B2, $07DE, 0
        jsr bm_delete
        jsr log
        REGS name, data, $0040, 0
        jsr bm_write
        jsr log
        REGS name, $33B2, $0040, 0
        jsr bm_read
        jsr log
:       bra :-
log:    php
        ldx $10
        sta $6000,x
        pla
        sta $6001,x
        lda _cl
        sta $6002,x
        lda _ch
        sta $6003,x
        inx
        inx
        inx
        inx
        stx $10
        rts
        .res 256
name:   .byte 0,9,"ISLAND.SCR"
data:   .res 64, $5A
