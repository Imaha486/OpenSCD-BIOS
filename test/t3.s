; interrupt / joypad probe
.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"
rp = $10
cnt = $20
cnt2 = $21
cnt3 = $22
.macro LOGB addr
        lda addr
        jsr logbyte
.endmacro
.org $4000
start:  lda #$01
        sta rp
        lda #$60
        sta rp+1
        lda #$A5
        sta $6000
        ; ---- joypad over 60 frames
        ldx #60
@j:     phx
        jsr ex_vsync
        LOGB joy
        LOGB joytrg
        LOGB joyold
        LOGB joy+1
        LOGB joytrg+4
        plx
        dex
        bne @j
        ; ---- vsync hook
        lda #4
        ldx #<vhook
        ldy #>vhook
        jsr ex_setvec
        stz cnt
        smb4 irq_vec
        jsr wait10
        rmb4 irq_vec
        LOGB cnt
        ; ---- skip BIOS vsync work
        lda rndseed
        sta cnt2
        smb5 irq_vec
        jsr wait10
        rmb5 irq_vec
        lda rndseed
        sec
        sbc cnt2
        jsr logbyte
        ; ---- raster interrupt
        lda #5
        ldx #<hhook
        ldy #>hhook
        jsr ex_setvec
        stz cnt
        lda #$A0
        ldx #$00
        jsr ex_setrcr
        lda #$10
        sta bg_y2
        stz bg_y2+1
        lda #$08
        sta bg_x2
        stz bg_x2+1
        smb6 irq_vec
        jsr ex_rcron
        jsr wait10
        jsr ex_rcroff
        rmb6 irq_vec
        LOGB cnt
        LOGB $20F3
        ; ---- timer
        lda #2
        ldx #<thook
        ldy #>thook
        jsr ex_setvec
        stz cnt
        smb2 irq_vec
        lda #$7F
        sta $0C00
        lda #1
        sta $0C01
        jsr wait10
        stz $0C01
        rmb2 irq_vec
        lda cnt
        lsr a
        lsr a
        jsr logbyte
        ; ---- default timer handler (no hook) must not hang
        lda #$7F
        sta $0C00
        lda #1
        sta $0C01
        jsr wait10
        stz $0C01
        lda #$77
        jsr logbyte
        ; ---- irq1 full hook
        lda #1
        ldx #<i1hook
        ldy #>i1hook
        jsr ex_setvec
        stz cnt
        smb1 irq_vec
        ldx #0
:       dex
        bne :-
        ldy #40
:       dex
        bne :-
        dey
        bne :-
        rmb1 irq_vec
        lda cnt
        cmp #2
        lda #0
        rol a
        jsr logbyte
        ; ---- soft reset hook
        lda #6
        ldx #<rhook
        ldy #>rhook
        jsr ex_setvec
        lda #$5A
        sta $6000
        ldx #40
@w:     phx
        jsr ex_vsync
        plx
        dex
        bne @w
        lda #$EE
        jsr logbyte
done:   bra done
rhook:  ldx #$FF
        txs
        lda #$99
        jsr logbyte
        LOGB joy
        cli
        bra done
vhook:  inc cnt
        rts
hhook:  inc cnt
        rts
thook:  pha
        sta $1403
        inc cnt
        pla
        rti
i1hook: pha
        lda $0000
        inc cnt
        pla
        rti
wait10: ldx #10
:       phx
        jsr ex_vsync
        plx
        dex
        bne :-
        rts
logbyte:
        sta (rp)
        inc rp
        bne :+
        inc rp+1
:       rts
