; ===========================================================================
; EX_GETFNT : kanji font (JIS X 0208 rows 1-8 and 16-47)
;   _ax = Shift-JIS code, _bx = 32 byte buffer
;   _dh bit 0 : 0 = 16x16, 1 = 12x12 (left aligned in 16 bit rows, zero padded)
;       bit 1 : swap the two bytes of every row
;   out : A = 0, or 1 when the code has no glyph (buffer untouched)
; The glyph data comes from the public domain Shinonome fonts.
; ===========================================================================
ex_getfnt:
        lda     _ah
        cmp     #$81
        bcc     @err
        cmp     #$A0
        bcs     :+
        sec
        sbc     #$81
        bra     @hi
:       cmp     #$E0
        bcc     @err
        cmp     #$F0
        bcs     @err
        sec
        sbc     #$C1
@hi:    asl     a
        inc     a
        sta     math_t+2                ; row (1..)
        lda     _al
        cmp     #$40
        bcc     @err
        cmp     #$7F
        beq     @err
        cmp     #$FD
        bcs     @err
        cmp     #$80
        bcc     :+
        dec     a
:       sec
        sbc     #$40
        cmp     #94
        bcc     :+
        sbc     #94
        inc     math_t+2
:       sta     math_t                  ; column 0-93
        lda     math_t+2
        cmp     #9
        bcs     :+
        dec     a                       ; rows 1-8 -> 0-7
        bra     @row
:       cmp     #16
        bcc     @err
        cmp     #48
        bcs     @err
        sbc     #7                      ; (carry clear) rows 16-47 -> 8-39
        bra     @row
@err:   lda     #1
        rts
@row:   tax                             ; glyph = row * 94 + column
        stz     math_t+1
        cpx     #0
        beq     @idx
:       clc
        lda     math_t
        adc     #94
        sta     math_t
        bcc     :+
        inc     math_t+1
:       dex
        bne     :--
@idx:   lda     zl0
        pha
        lda     zh0
        pha
        ; The font banks get mapped below.  Interrupts stay enabled meanwhile (a
        ; glyph takes several scan lines, raster interrupts cannot wait that long);
        ; the VDC interrupt gives the program's hooks the program's banks back
        ; while bios_remap is set (irq1_tick).
        php
        sei
        lda     bios_remap
        tax
        bne     :+
        jsr     gm_record
:       ora     #1
        sta     bios_remap
        plp
        phx                             ; previous value
        ; The font banks are mapped where the destination is not:
        ; buffer below $A000 -> window at $A000 (MPR5/6), else $6000 (MPR3/4)
        ldx     #5
        lda     _bh
        cmp     #$A0
        bcc     :+
        ldx     #3
:       stx     math_t+6                ; first MPR of the window
        jsr     mpr_get
        sta     mpr_sav
        inx
        jsr     mpr_get
        sta     mpr_sav+1
        lda     math_t+6                ; window base (high byte)
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        sta     math_t+7
        bbs0    _dh, @f12
        ; ---- 16x16 : 256 glyphs per bank ----
        lda     math_t+1
        clc
        adc     #BANK_F16
        ldx     math_t+6
        jsr     mpr_set
        stz     zl0                     ; address = base + (glyph & 255) * 32
        lda     math_t
        lsr     a
        ror     zl0
        lsr     a
        ror     zl0
        lsr     a
        ror     zl0
        ora     math_t+7
        sta     zh0
        ldy     #31
:       lda     (zx0),y
        pha
        tya
        bbr1    _dh, @ns
        eor     #1                      ; swapped byte order
@ns:    tay
        pla
        sta     (_bx),y
        tya
        bbr1    _dh, @ns2
        eor     #1
@ns2:   tay
        dey
        bpl     :-
        jmp     @out
        ; ---- 12x12 : 18 packed bytes per glyph, banks are contiguous ----
@f12:   lda     math_t                  ; offset = glyph * 18 (17 bits)
        sta     zl0
        lda     math_t+1
        sta     zh0
        jsr     @mul18
        lda     zh0
        lsr     math_t+2
        ror     a
        lsr     a
        lsr     a
        lsr     a
        lsr     a                       ; A = offset >> 13
        clc
        adc     #BANK_F12
        ldx     math_t+6
        jsr     mpr_set
        inc     a
        inx
        jsr     mpr_set
        lda     zh0
        and     #$1F
        ora     math_t+7
        sta     zh0
        stz     math_t+5                ; output index
        ldy     #0
@r:     lda     (zx0),y                 ; three packed bytes -> two rows
        sta     math_t
        iny
        lda     (zx0),y
        pha
        and     #$F0
        sta     math_t+1
        pla
        asl     a
        asl     a
        asl     a
        asl     a
        sta     math_t+2
        iny
        lda     (zx0),y
        pha
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        ora     math_t+2
        sta     math_t+2
        pla
        asl     a
        asl     a
        asl     a
        asl     a
        sta     math_t+3
        iny
        phy
        ldy     math_t+5
        clx
@w:     bbs1    _dh, @sw
        lda     math_t,x
        bra     @st
@sw:    txa
        eor     #1
        tax
        lda     math_t,x
        pha
        txa
        eor     #1
        tax
        pla
@st:    sta     (_bx),y
        iny
        inx
        cpx     #4
        bcc     @w
        sty     math_t+5
        ply
        cpy     #18
        bcc     @r
        ldy     math_t+5
        lda     #0
:       sta     (_bx),y                 ; pad to 32 bytes
        iny
        cpy     #32
        bcc     :-
@out:   ply                             ; bios_remap as it was
        ldx     math_t+6
        php
        sei
        lda     mpr_sav
        jsr     mpr_set
        inx
        lda     mpr_sav+1
        jsr     mpr_set
        sty     bios_remap
        plp
        pla
        sta     zh0
        pla
        sta     zl0
        lda     #0
        rts

; zx0 (16 bit glyph) * 18 -> math_t+2 : zx0 (17 bits)
@mul18: stz     math_t+2
        asl     zl0
        rol     zh0
        lda     zl0
        sta     math_t+3
        lda     zh0
        sta     math_t+4
        ldx     #3
:       asl     zl0
        rol     zh0
        rol     math_t+2
        dex
        bne     :-
        clc
        lda     zl0
        adc     math_t+3
        sta     zl0
        lda     zh0
        adc     math_t+4
        sta     zh0
        bcc     :+
        inc     math_t+2
:       rts
