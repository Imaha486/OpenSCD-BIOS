; ===========================================================================
; OpenSCD BIOS - bank 1 ($C000) : start-up screen, disc boot, drivers
; ===========================================================================
.setcpu "huc6280"
.include "defs.inc"

.export boot_main, boot_fail, grp_entry
.import ex_vsync, ex_joysns, ex_scrmod, ex_scrsiz, ex_dspon, ex_dspoff, ex_bgon
.import cd_contnts, cd_read, cd_stat, cd_dinfo, ipl_run, ad_reset, rti_stub
.import scsi_test_ready, msf2lba, bcd2bin, ex_colorcmd, cd_reset_drive, ex_irqon
.import ex_setwrt, trk_lba

TILE0   = $40                           ; first font tile
sptr    = zx0

.segment "ASCFONT"
ascfont:
.incbin "font/ascii8x16.bin"

.segment "VERSTR"
        .byte   "VER. 3.00 OpenSCD"

.segment "BOOT"

boot_fail:
        jmp     $E000

rts_stub:
        rts

boot_main:
        ; ---- system variables ----
        ldx     #6
:       lda     #<rti_stub
        sta     irq2_hook,x
        lda     #>rti_stub
        sta     irq2_hook+1,x
        dex
        dex
        bpl     :-
        lda     #<rts_stub
        sta     vsync_hook
        sta     hsync_hook
        lda     #>rts_stub
        sta     vsync_hook+1
        sta     hsync_hook+1
        stz     reset_hook
        lda     #$E0
        sta     reset_hook+1
        lda     #$1F
        sta     joyena
        lda     #$10
        sta     sat_adr+1
        lda     #$80
        sta     main_sw                 ; PSG driver off
        ; ---- sound off ----
        ldx     #5
:       stx     PSG_SEL
        stz     PSG_CTL
        stz     PSG_PAN
        stz     PSG_NOISE
        dex
        bpl     :-
        stz     PSG_MVOL
        stz     PSG_LFOC
        ; ---- CD interface ----
        stz     CD_CTRL
        stz     CD_FADER
        jsr     ad_reset
        jsr     cd_reset_drive
        ; ---- video ----
        stz     vdc_crl
        stz     vdc_crh
        st0     #5
        st1     #0
        st2     #0
        st0     #6
        st1     #0
        st2     #0
        st0     #7
        st1     #0
        st2     #0
        st0     #8
        st1     #0
        st2     #0
        st0     #9
        st1     #0
        st2     #0
        st0     #15
        st1     #0
        st2     #0
        lda     #0
        ldx     #32
        ldy     #30
        jsr     ex_scrmod
        ; clear VRAM
        st0     #0
        st1     #0
        st2     #0
        st0     #2
        ldx     #$80
        cly
:       st1     #0
        st2     #0
        dey
        bne     :-
        dex
        bne     :-
        ; palette
        stz     VCE_AL
        stz     VCE_AH
        clx
        ldy     #2
:       stz     VCE_DL
        stz     VCE_DH
        dex
        bne     :-
        dey
        bne     :-
        stz     VCE_AL
        stz     VCE_AH
        stz     VCE_DL                  ; black backdrop
        stz     VCE_DH
        lda     #$FF                    ; white text
        sta     VCE_DL
        lda     #$01
        sta     VCE_DH
        stz     VCE_AL
        lda     #$01
        sta     VCE_AH
        stz     VCE_DL                  ; black border
        stz     VCE_DH
        ; font : 96 characters, two 8x8 tiles each
        lda     #<(TILE0*16)
        ldx     #>(TILE0*16)
        jsr     ex_setwrt
        lda     #<ascfont
        sta     sptr
        lda     #>ascfont
        sta     sptr+1
        ldx     #192                    ; tiles
@tile:  cly
:       lda     (sptr),y
        sta     a:VDC_DL
        st2     #0
        iny
        cpy     #8
        bcc     :-
:       st1     #0
        st2     #0
        dey
        bne     :-
        lda     sptr
        clc
        adc     #8
        sta     sptr
        bcc     :+
        inc     sptr+1
:       dex
        bne     @tile
        ; blank screen = space character
        lda     #0
        clx
        jsr     ex_setwrt
        ldx     #4
        cly
:       st1     #TILE0
        st2     #0
        dey
        bne     :-
        dex
        bne     :-
        ; ---- interrupts on ----
        stz     IRQ_MASK
        lda     #$88
        sta     vdc_crl
        jsr     ex_irqon
        cli
        ldx     #0
        jsr     print
        ldx     #2
        jsr     print
        ldx     #4
        jsr     print

@held:  jsr     ex_vsync                ; (RUN still down from a soft reset does not count)
        lda     joy
        and     #$08
        bne     @held
@wait:  jsr     ex_vsync
        lda     joytrg
        and     #$08
        beq     @wait
        lda     joy                     ; not together with SELECT
        and     #$04
        bne     @wait

        ; ---- boot the disc ----
        ldx     #6
        jsr     print
        lda     #120                    ; give the drive two seconds
        sta     tmp0
@rdy:   jsr     scsi_test_ready
        beq     @toc
        jsr     ex_vsync
        dec     tmp0
        bne     @rdy
@nodsc: ldx     #8
@msg:   jsr     print
        bra     @wait
@toc:   jsr     cd_contnts
        bne     @nodsc
        lda     tnomin
        sta     tmp0
@trk:   lda     tmp0                    ; look for the first data track
        jsr     trk_lba
        bne     @nodsc
        lda     scsi_rcv+3
        and     #$04
        bne     @found
        lda     tmp0
        cmp     tnomax
        bcs     @nodat
        sed
        clc
        adc     #1
        cld
        sta     tmp0
        bra     @trk
@nodat: ldx     #10
        bra     @msg
@found: tii     rd_lba, recbase0, 3
        tii     rd_lba, recbase1, 3
        stz     _cl
        stz     _ch
        stz     _dl
        lda     #1
        sta     _dh
        lda     #2
        sta     _al
        stz     _bl
        lda     #$28
        sta     _bh
        jsr     cd_read
        cmp     #0
        bne     @nodat
        ldx     #22
:       lda     $3020,x
        cmp     idstr,x
        bne     @nodat
        dex
        bpl     :-
        jmp     ipl_run

; print message X (index into msgtbl)
print:  lda     msgtbl,x
        sta     sptr
        lda     msgtbl+1,x
        sta     sptr+1
        lda     (sptr)                  ; row
        sta     tmp0
        jsr     @row
        lda     tmp0
        inc     a
        sta     tmp0
        jmp     @row
; one tile row of the text line
@row:   lda     tmp0
        stz     math_t
        lsr     a
        ror     math_t
        lsr     a
        ror     math_t
        lsr     a
        ror     math_t
        tax
        lda     math_t
        jsr     ex_setwrt
        lda     tmp0
        and     #1
        sta     math_t+1
        ldy     #1
:       lda     (sptr),y
        beq     @end
        sec
        sbc     #$20
        asl     a
        clc
        adc     #TILE0
        adc     math_t+1
        sta     a:VDC_DL
        st2     #0
        iny
        bra     :-
@end:   rts

idstr:  .byte   "PC Engine CD-ROM SYSTEM"

msgtbl: .word   m_title, m_sub, m_run, m_load, m_nodsc, m_nodat
;                 0123456789012345678901234567890 1
m_title:.byte   4,  "     OpenSCD  BIOS  v0.9        ",0
m_sub:  .byte   8,  " Super System Card compatible   ",0
m_run:  .byte   16, "      Press RUN to start        ",0
m_load: .byte   16, "          Loading ...           ",0
m_nodsc:.byte   16, "  No disc found  -  press RUN   ",0
m_nodat:.byte   16, "  Not a PC Engine CD  (RUN)     ",0

; ===========================================================================
; drivers (not implemented yet)
; ===========================================================================
grp_entry:
        lda     #0
        rts
