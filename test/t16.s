; CPU time left to the main program while the PSG driver runs from the timer
; with nothing playing (the timer then runs at whatever period it was left at)
.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  jsr ex_irqon
        cli
        lda #5
        sta _al
        stz _ah
        lda #2
        sta _dh
        jsr psg_bios
        stz _al
        stz _dh
        jsr psg_bios
        stz $2F10
        stz $2F11
        stz $2F12
loop:   inc $2F10
        bne loop
        inc $2F11
        bne loop
        inc $2F12
        bra loop
