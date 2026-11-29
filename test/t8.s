.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.macro RD secs, mode, bl_, bh_
        lda #secs
        sta _al
        stz _ah
        lda #bl_
        sta _bl
        lda #bh_
        sta _bh
        stz _cl
        stz _ch
        lda #$40
        sta _dl
        lda #mode
        sta _dh
        ldx $10
        lda irq_cnt
        sta $6000,x
        inc $10
        jsr cd_read
        ldx $10
        lda irq_cnt
        sta $6000,x
        inc $10
.endmacro
.org $4000
start:  stz $10
        RD 8, 1, $00, $80
        RD 8, 1, $00, $80
        RD 24, 3, $82, $00
        RD 24, $FF, $00, $20
        RD 1, 1, $00, $80
        RD 2, 1, $00, $80
        RD 4, 1, $00, $80
:       bra :-
