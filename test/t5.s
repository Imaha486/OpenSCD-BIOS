.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  tii $2000,$6000,$0100
        tii $2200,$6100,$0100
        ldx #20
:       phx
        jsr ex_vsync
        plx
        dex
        bne :-
        jsr ad_stat
        sta $6200
        stx $6201
:       bra :-
