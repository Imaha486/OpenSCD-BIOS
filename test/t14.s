.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
; how many loop turns fit into one frame = how much CPU the vsync handler takes
.org $4000
start:  jsr ex_irqon
        cli
        ldy #0
m:      lda irq_cnt
w1:     cmp irq_cnt
        beq w1
        lda irq_cnt
        stz $10
        stz $11
lp:     inc $10
        bne :+
        inc $11
:       cmp irq_cnt
        beq lp
        lda $10
        sta $6000,y
        lda $11
        sta $6001,y
        iny
        iny
        cpy #32
        bne m
        lda #$7E
        sta $6020
:       bra :-
