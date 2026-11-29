.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  jsr ad_reset
        lda #$20
        sta _al
        stz _ah
        stz _bl
        stz _bh
        stz _cl
        stz _ch
        lda #$40
        sta _dl
        stz _dh
        jsr ad_trans
        sta $6000
        ; read 64K (count 0) through MPR6 starting at bank $68
        stz _al
        stz _ah
        lda #$68
        sta _bl
        lda #$80
        sta _bh
        stz _cl
        stz _ch
        lda #$32
        sta _dl
        lda #6
        sta _dh
        jsr ad_read
        sta $6001
        tii $20F8,$6008,8
        tma #$40
        sta $6002
        ; sample each bank
        ldx #0
        lda #$68
        sta $10
@b:     lda $10
        tam #$20
        lda $A000
        sta $6010,x
        lda $A001
        sta $6011,x
        lda $BFFE
        sta $6012,x
        lda $BFFF
        sta $6013,x
        inx
        inx
        inx
        inx
        inc $10
        lda $10
        cmp #$71
        bne @b
        ; small local read with count 0 would need 64K of space : skip
:       bra :-
