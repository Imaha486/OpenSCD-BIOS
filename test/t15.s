; ex_scrmod / ex_scrsiz / ex_dotmod : which values go to the video registers
; (run with T_VLOG, the writes are compared between the two ROMs)
.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  sei
        clx
loop:   lda #$1E                ; marker
        sta a:VDC_AR
        lda tbl,x
        cmp #$FF
        beq done
        phx
        sta $10
        ldy tbl+2,x
        lda tbl+1,x
        tax
        lda $10
        jsr ex_scrmod
        plx
        inx
        inx
        inx
        bra loop
done:   lda #$1D
        sta a:VDC_AR
        lda #5
        jsr ex_scrsiz
        lda #$0A
        jsr ex_dotmod
        lda #$1D
        sta a:VDC_AR
:       bra :-
tbl:    .byte 0,32,28, 0,32,30, 0,32,24, 0,32,10, 0,32,9, 0,32,31, 0,32,20
        .byte 0,10,28, 0,9,28, 0,20,28, 0,30,28, 0,34,28, 0,35,28, 0,33,28
        .byte 1,40,30, 1,40,28, 1,40,24, 1,16,28, 1,15,28, 1,32,28, 1,42,28, 1,44,28, 1,45,28, 1,43,28
        .byte 2,40,28, 2,64,28, 2,45,28, 3,40,28, 4,32,28, $0A,40,30, $81,40,30
        .byte $FF
