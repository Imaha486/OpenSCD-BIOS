; palette read probe
.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  ldx #0
:       txa
        sta $8000,x
        inx
        bne :-
        lda #$00
        sta bgc_ptr
        sta sprc_ptr
        lda #$80
        sta bgc_ptr+1
        sta sprc_ptr+1
        lda #8
        sta bgc_len
        sta sprc_len
        lda #2
        sta color_cmd
        jsr ex_vsync
        jsr ex_vsync
        lda #$00
        sta bgc_ptr
        lda #$60
        sta bgc_ptr+1
        lda #$80
        sta sprc_ptr
        lda #$60
        sta sprc_ptr+1
        lda #3
        sta bgc_len
        lda #2
        sta sprc_len
        lda #1
        sta color_cmd
        jsr ex_vsync
        jsr ex_vsync
:       bra :-
