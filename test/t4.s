.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
.org $4000
start:  lda #$A1
        sta $6000
        lda irq_cnt
        sta $6001
        jsr ex_vsync
        sta $6002
        php
        pla
        sta $6003
        lda irq_cnt
        sta $6004
        ; vsync irq disabled in the VDC
        jsr ex_irqoff
        jsr ex_vsync
        lda $20F3
        sta $6005
        lda #$A2
        sta $6006
        ; psg / grp calls must return
        lda #12
        sta _dh
        jsr psg_bios
        sta $6007
        lda #$A3
        sta $6008
        lda #1
        sta _dh
        jsr grp_bios
        lda #$A4
        sta $6009
        jsr ex_joyrep
        lda #$A5
        sta $600A
        jsr $E0E7
        sta $600B
        jsr $E0EA
        sta $600C
        lda #0
        jsr cd_stat
        sta $600D
        ; with interrupts masked
        sei
        jsr ex_vsync
        php
        pla
        sta $600E
        cli
        lda #$A6
        sta $600F
:       bra :-
