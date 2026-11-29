.setcpu "huc6280"
.org $4000
start:  lda #$A5
        sta $6000
        tma #$04
        sta $6001
        tma #$08
        sta $6002
        tsx
        stx $6003
        php
        pla
        sta $6004
        tii $2000,$6100,$0100
        tii $2200,$6200,$0100
        st0 #5
        lda #$C8
        sta $0002
:       bra :-
