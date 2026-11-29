.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  lda #$EE
        sta $8000
        tii $8000,$8001,$3FFF      ; banks $82,$83 filled
        lda #1
        sta _al
        stz _ah
        lda #$82
        sta _bl
        lda #$10
        sta _bh
        stz _cl
        stz _ch
        lda #$40
        sta _dl
        lda #6
        sta _dh
        jsr cd_read
        sta $6000
        tii $20F8,$6001,8
        tii $8000,$6010,8          ; bank $82 start
        tii $9000,$6018,8          ; bank $82 + $1000
        tii $97F8,$6020,16
        ; 4 records starting at offset $1800 : crosses the bank end
        lda #4
        sta _al
        lda #$82
        sta _bl
        lda #$18
        sta _bh
        lda #$41
        sta _dl
        lda #5
        sta _dh
        jsr cd_read
        sta $6030
        tii $20F8,$6031,8
        tii $9800,$6040,8
        tii $9FF8,$6048,16
        tii $B7F8,$6058,16
:       bra :-
