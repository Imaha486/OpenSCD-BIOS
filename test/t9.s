.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  stz $10
        ldx #7
:       stz $F8,x
        dex
        bpl :-
        jsr cd_read
        jsr log
        lda #$FE
        sta _dh
        jsr cd_read
        jsr log
        lda #$03
        sta _dh
        lda #$82
        sta _bl
        jsr cd_read
        jsr log
:       bra :-
log:    php
        ldx $10
        sta $6000,x
        pla
        sta $6001,x
        tii $20F8,$6100,8
        txa
        clc
        adc #2
        sta $10
        rts
