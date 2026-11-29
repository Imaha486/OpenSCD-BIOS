; ===========================================================================
; OpenSCD BIOS  -  an independently written Super System Card compatible ROM
;
; Bank 0 ($E000-$FFFF): jump table, interrupt handlers and all API functions
; that must work with any user memory mapping.
;
; This file was written from public documentation only.  No code or data
; of the original System Card is contained in it.
; ===========================================================================

.setcpu "huc6280"
.include "defs.inc"

.import boot_main, boot_fail, grp_entry
.export ex_vsync, ex_joysns, ex_scrmod, ex_scrsiz, ex_dspon, ex_dspoff, ex_bgon
.export cd_contnts, cd_read, cd_stat, cd_dinfo, ipl_run, ad_reset, rti_stub
.export scsi_test_ready, msf2lba, bcd2bin, ex_colorcmd, cd_reset_drive, ex_irqon
.export ex_setwrt, bm_check, trk_lba

.macro vreg n
        lda     #n
        sta     vdc_reg
        sta     a:VDC_AR
.endmacro

; ---------------------------------------------------------------------------
.segment "JMPTBL"
        jmp     cd_boot         ; E000
        jmp     cd_reset        ; E003
        jmp     cd_base         ; E006
        jmp     cd_read         ; E009
        jmp     cd_seek         ; E00C
        jmp     cd_exec         ; E00F
        jmp     cd_play         ; E012
        jmp     cd_search       ; E015
        jmp     cd_pause        ; E018
        jmp     cd_stat         ; E01B
        jmp     cd_subq         ; E01E
        jmp     cd_dinfo        ; E021
        jmp     cd_contnts      ; E024
        jmp     cd_subrd        ; E027
        jmp     cd_pcmrd        ; E02A
        jmp     cd_fade         ; E02D
        jmp     ad_reset        ; E030
        jmp     ad_trans        ; E033
        jmp     ad_read         ; E036
        jmp     ad_write        ; E039
        jmp     ad_play         ; E03C
        jmp     ad_cplay        ; E03F
        jmp     ad_stop         ; E042
        jmp     ad_stat         ; E045
        jmp     bm_format       ; E048
        jmp     bm_free         ; E04B
        jmp     bm_read         ; E04E
        jmp     bm_write        ; E051
        jmp     bm_delete       ; E054
        jmp     bm_files        ; E057
        jmp     ex_getver       ; E05A
        jmp     ex_setvec       ; E05D
        jmp     ex_getfnt       ; E060
        jmp     ex_joysns       ; E063
        jmp     ex_joyrep       ; E066
        jmp     ex_scrsiz       ; E069
        jmp     ex_dotmod       ; E06C
        jmp     ex_scrmod       ; E06F
        jmp     ex_imode        ; E072
        jmp     ex_vmode        ; E075
        jmp     ex_hmode        ; E078
        jmp     ex_vsync        ; E07B
        jmp     ex_rcron        ; E07E
        jmp     ex_rcroff       ; E081
        jmp     ex_irqon        ; E084
        jmp     ex_irqoff       ; E087
        jmp     ex_bgon         ; E08A
        jmp     ex_bgoff        ; E08D
        jmp     ex_spron        ; E090
        jmp     ex_sproff       ; E093
        jmp     ex_dspon        ; E096
        jmp     ex_dspoff       ; E099
        jmp     ex_dmamod       ; E09C
        jmp     ex_sprdma       ; E09F
        jmp     ex_satclr       ; E0A2
        jmp     ex_sprput       ; E0A5
        jmp     ex_setrcr       ; E0A8
        jmp     ex_setred       ; E0AB
        jmp     ex_setwrt       ; E0AE
        jmp     ex_setdma       ; E0B1
        jmp     ex_binbcd       ; E0B4
        jmp     ex_bcdbin       ; E0B7
        jmp     ex_rnd          ; E0BA
        jmp     ma_mul8u        ; E0BD
        jmp     ma_mul8s        ; E0C0
        jmp     ma_mul16u       ; E0C3
        jmp     ma_div16s       ; E0C6
        jmp     ma_div16u       ; E0C9
        jmp     ma_sqrt         ; E0CC
        jmp     ma_sin          ; E0CF
        jmp     ma_cos          ; E0D2
        jmp     ma_atni         ; E0D5
        jmp     psg_bios        ; E0D8
        jmp     grp_bios        ; E0DB
        jmp     ex_memopen      ; E0DE
        jmp     psg_driver      ; E0E1
        jmp     ex_colorcmd     ; E0E4
        jmp     ad_strm_start   ; E0E7
        jmp     ad_strm_poll    ; E0EA
        jmp     ma_mul16s       ; E0ED
        jmp     ma_div8u        ; E0F0

.segment "CODE"

; ===========================================================================
; Reset / boot
; ===========================================================================
cd_boot:
reset:
        sei
        cld
        csh
        ldx     #$FF
        txs
        lda     #$F8                    ; work RAM
        tam     #$02
        txa                             ; I/O page
        tam     #$01
        stz     TMR_CNT
        stz     TMR_CTL
        stz     bios_remap
        lda     #$07
        sta     IRQ_MASK
        sta     IRQ_STAT
        bit     a:VDC_AR
        ldx     #5                      ; MPR2-5 = first CD RAM banks, MPR6 = boot code
:       lda     @map-2,x
        jsr     mpr_set
        dex
        cpx     #2
        bcs     :-
        stz     $2000                   ; clear the work RAM (and the stack)
        tii     $2000,$2001,$1FFF
        lda     #BANK_BOOT
        tam     #$40
        jmp     boot_main
@map:   .byte   RAMBASE, RAMBASE+1, RAMBASE+2, RAMBASE+3

rti_stub:
        rti

; ---------------------------------------------------------------------------
; ipl_run : execute the IPL information block at $3000 (2 sectors of the
;           data track have been loaded to $2800-$37FF by the boot code).
; ---------------------------------------------------------------------------
ipl_fail:
        lda     #BANK_BOOT
        tam     #$40
        jmp     boot_fail

ipl_run:
        ldx     $300D                   ; opening mode, 0 selects the default
        bne     :+
        ldx     #$60
:       stx     $00
        ; ---- opening picture --------------------------------------------
        bbr0    $00, @sound
        jsr     ex_dspoff
        lda     $3011                   ; number of picture records : 1-$21
        dec     a
        cmp     #$21
        bcs     @nopic
        lda     #0                      ; record 0 : 512 bytes of colours -> $3800
        jsr     @picrec
        lda     #$38
        jsr     @dest
        lda     #2
        sta     _ah
        stz     _al
        lda     #0
        jsr     @read
        bne     @nopic
        ldx     #3                      ; hand the colours to the vsync handler
:       stz     bgc_ptr,x
        lda     #$38
        sta     bgc_ptr+1,x
        lda     #$10
        sta     bgc_len,x
        dex
        dex
        dex
        bpl     :-
        inc     sprc_ptr+1              ; sprite colours follow at $3900
        lda     #2
        sta     color_cmd
        lda     #1                      ; record 1 : name table -> VRAM 0
        jsr     @picrec
        lda     #0
        jsr     @dest
        lda     #$FF
        ldx     #1
        jsr     @read
        bne     @sound
        lda     #2                      ; records 2.. : characters -> VRAM
        jsr     @picrec
        lda     $3012
        sta     _bl
        lda     $3013
        sta     _bh
        lda     #$FF
        ldx     $3011
        jsr     @read
        beq     @sound
@nopic: rmb0    $00
        ; ---- opening sound ----------------------------------------------
@sound: bbr1    $00, @show
        lda     $3017                   ; number of ADPCM records : 1-$20
        dec     a
        cmp     #$20
        bcs     @show
        ldy     #$14
        lda     #0
        jsr     @rec
        lda     #0
        jsr     @dest
        stz     _dh
        lda     $3017
        sta     _al
        jsr     ad_trans
        tax
        bne     @show
        bbs6    $00, @show
        lda     #0
        jsr     @dest
        lda     $3017                   ; length = records * 2048, at most $FFFF
        ldx     #0
        cmp     #$20
        bcc     :+
        lda     #$1F
        ldx     #$FF
:       stx     _al
        asl     a
        asl     a
        asl     a
        cpx     #$FF
        bne     :+
        ora     #$07
:       sta     _ah
        lda     $00
        and     #$80
        sta     _dl
        lda     $3018
        sta     _dh
        jsr     ad_play
        ; ---- picture on ? -----------------------------------------------
@show:  lda     $00
        and     #$21
        cmp     #$01
        bne     :+
        jsr     ex_bgon
        ; ---- memory map for the program ---------------------------------
:       ldx     #2
:       lda     $3006,x
        clc
        adc     max_mapping
        jsr     mpr_set
        inx
        cpx     #7
        bcc     :-
        ldx     #7                      ; keep a copy of the boot parameters
:       lda     $3000,x
        sta     $01,x
        dex
        bpl     :-
        lda     $04
        bne     @load
        lda     #$30                    ; no records : the program is in the IPL sector
        clc
        adc     $08
        sta     $08
        bra     @go
@load:  ldy     #0
        tya
        jsr     @rec
        lda     $05
        sta     _bl
        lda     $06
        sta     _bh
        lda     #1
        ldx     $04
        jsr     @read
        beq     @go
        jmp     ipl_fail
@go:    ldx     #$FF
        txs
        jmp     ($2007)

; record address of the picture data + A
@picrec:
        ldy     #$0E
; _cl,_ch,_dl = 24 bit big endian number at $3000,y  +  A
@rec:   clc
        adc     $3002,y
        sta     _dl
        lda     $3001,y
        adc     #0
        sta     _ch
        lda     $3000,y
        adc     #0
        sta     _cl
        rts
; _bx = A * 256
@dest:  stz     _bl
        sta     _bh
        rts
; cd_read with mode A and count X.  Z set when the read worked
@read:  sta     _dh
        cmp     #0
        beq     :+                      ; byte mode : _ax was set by the caller
        stx     _al
        stz     _ah
:       jsr     cd_read
        tax
        rts

; ===========================================================================
; Interrupts
; ===========================================================================
irq2:   bbr0    irq_vec, :+
        jmp     (irq2_hook)
:       pha
        lda     CD_IRQ
        and     CD_CTRL
        and     #$7C
        sta     cdi_b
        bbr5    cdi_b, @nd              ; AD_CPLAY : a block has arrived
        lda     cp_st
        cmp     #2
        bcc     @nd
        phx
        phy
        jsr     cp_done
        ply
        plx
        rmb5    cdi_b
@nd:    bbr2    cdi_b, @nh              ; AD_CPLAY : half of the buffer played
        lda     cp_st
        cmp     #1
        bne     @nh
        phx
        phy
        jsr     cp_fill
        ply
        plx
        rmb2    cdi_b
@nh:    bbr3    cdi_b, @mask            ; ADPCM end
        lda     adp_mode
        bpl     @stop
        phx
        phy
        jsr     adp_start               ; repeat playback
        ply
        plx
        rmb3    cdi_b
        bra     @mask
@stop:  stz     AD_CTRL                 ; playback finished
        lda     #$0C
        trb     CD_CTRL
        lda     cp_st
        cmp     #2
        bne     :+
        inc     cp_st
        bra     @mask
:       cmp     #3
        beq     @mask
        stz     cp_st
@mask:  lda     cdi_b                   ; silence everything we do not handle
        beq     @done
        eor     #$FF
        and     CD_CTRL
        sta     CD_CTRL
@done:  pla
        rti

timer:  bbr2    irq_vec, :+
        jmp     (timer_hook)
:       pha
        sta     IRQ_STAT                ; acknowledge
        cli                             ; raster interrupts must not wait for us
        lda     main_sw
        bne     @out                    ; 0 = PSG driver runs from the timer
        lda     psg_tflag               ; nothing playing and no new tempo : the
        bit     #$40                    ; driver has nothing to do (this interrupt
        bne     @drv                    ; can come 7000 times a second)
        and     #$81
        cmp     #$81
        beq     @drv
        phx                             ; (same cost as the original card, programs
        plx                             ; are tuned to the time this takes)
        phx
        plx
        nop
@out:   pla
        rti
; A tick runs with interrupts enabled, so that raster interrupts are not held
; up.  A timer interrupt that arrives meanwhile is kept pending (one, as the
; hardware would) and the tick runs again when this one is done.
; (bit 5 of the flag = tick running, bit 3 = one pending.  The flags of TSB /
; TRB are not used : emulators do not agree on them.)
@drv:   sei
        lda     psg_tflag
        bit     #$20
        bne     @pend
        ora     #$20
        sta     psg_tflag
        lda     bios_remap              ; (for irq1_tick)
        bne     :+
        jsr     gm_record
:       ora     #2
        sta     bios_remap
        phx
        phy
@again: cli
        jsr     psg_driver
        sei
        lda     psg_tflag
        bit     #$08
        beq     @fin
        and     #$F7
        sta     psg_tflag
        bra     @again
@fin:   and     #$DF
        sta     psg_tflag
        lda     #2
        trb     bios_remap
        ply
        plx
        pla
        rti
@pend:  ora     #$08
        sta     psg_tflag
        pla
        rti

nmi:    bbr3    irq_vec, :+
        jmp     (nmi_hook)
:       rti

irq1:   bbs1    irq_vec, @user
        pha
        phx
        phy
        lda     bios_remap              ; the BIOS has its own banks mapped : see
        bne     @tick                   ; irq1_tick
        lda     a:VDC_AR
        sta     vdc_sr
        and     #$20
        beq     @line
        ; ---- vertical blank ----
        inc     irq_cnt
        lda     cp_st
        beq     :+
        jsr     cp_poll
:       st0     #5                      ; control register from its shadow
        ldx     vdc_crl
        ldy     vdc_crh
        stx     a:VDC_DL
        sty     a:VDC_DH
        bbs5    irq_vec, @vuser
        clx
        jsr     irq1_scroll
        jsr     ex_colorcmd
        inc     rndseed
        lda     main_sw
        dec     a
        bne     :+
        jsr     psg_driver
:       jsr     ex_joysns
@vuser: bbr4    irq_vec, @line
        jsr     @jv
        ; ---- raster compare ----
@line:  bbr2    vdc_sr, @exit
        bbs7    irq_vec, @huser
        ldx     #2
        jsr     irq1_scroll
@huser: bbr6    irq_vec, @exit
        jsr     @jh
@exit:  lda     vdc_reg
        sta     a:VDC_AR
        ply
        plx
        pla
        rti
@tick:  jmp     irq1_tick
@user:  jmp     (irq1_hook)
@jv:    jmp     (vsync_hook)
@jh:    jmp     (hsync_hook)
; scroll registers from bg_x1/bg_y1 (X = 0) or bg_x2/bg_y2 (X = 2)
irq1_scroll:
        st0     #7
        lda     bg_x1,x
        ldy     bg_x1+1,x
        sta     a:VDC_DL
        sty     a:VDC_DH
        st0     #8
        lda     bg_y1,x
        ldy     bg_y1+1,x
        sta     a:VDC_DL
        sty     a:VDC_DH
        rts

; ===========================================================================
; EX : system
; ===========================================================================
ex_getver:
        ldx     #3
        ldy     #0
        rts

ex_setvec:
        php
        sei
        cmp     #6
        bcc     @tbl
        bne     @out
        stx     reset_hook
        sty     reset_hook+1
        bra     @out
@tbl:   asl     a
        sax
        sta     irq2_hook,x
        tya
        sta     irq2_hook+1,x
@out:   plp
        rts

ex_memopen:
        ldx     #$03                    ; three 64KB blocks
        lda     #$68                    ; starting at bank $68
        clc
        rts

; ---- joypad ---------------------------------------------------------------
ex_joysns:
        phx
        ldx     #$01                    ; reset the multitap : CLR pulse with SEL high
        stx     JOYPORT
        ldy     #$03
        sty     JOYPORT
        cly
@pad:   stx     JOYPORT                 ; SEL high : direction keys
        jsr     @settle
        lda     JOYPORT
        asl     a
        asl     a
        asl     a
        asl     a
        sta     joy_wk
        stz     JOYPORT                 ; SEL low : buttons
        jsr     @settle
        lda     JOYPORT
        and     #$0F
        ora     joy_wk
        eor     #$FF                    ; pressed = 1
        pha
        lda     joy,y
        sta     joyold,y
        eor     #$FF
        sta     joy_wk
        pla
        sta     joy,y
        and     joy_wk
        sta     joytrg,y
        iny
        cpy     #5
        bcc     @pad
        ; soft reset : SELECT pressed while RUN is held, on an enabled pad
        ldy     #4
        lda     joyena
        asl     a
        asl     a
        asl     a
@rst:   asl     a
        bcc     @next
        ldx     joytrg,y
        cpx     #$04
        bne     @next
        ldx     joy,y
        cpx     #$0C
        bne     @next
        plx                             ; the hook may be a subroutine that returns
        jmp     (reset_hook)            ; to the caller of EX_JOYSNS
@next:  dey
        bpl     @rst
        plx
@settle:
        rts

ex_joyrep:
        rts

; ---- VDC control ----------------------------------------------------------
ex_scrsiz:
        and     #$07
        asl     a
        asl     a
        asl     a
        asl     a
        sta     joy_tmp
        lda     mwr_m
        and     #$8F
        bra     set_mwr
ex_dotmod:
        and     #$0F
        sta     joy_tmp
        lda     mwr_m
        and     #$F0
set_mwr:
        ora     joy_tmp
        sta     mwr_m
        pha
        lda     #9
        sta     vdc_reg
        st0     #9
        pla                             ; (the low byte only)
        sta     a:VDC_DL
        lda     #9
        rts
; write VDC register A with X (low) / Y (high), keeping the register shadow
vdc_put:
        sta     vdc_reg
        sta     a:VDC_AR
        stx     a:VDC_DL
        sty     a:VDC_DH
        rts
xy_put0:
        jsr     vdc_put
        ply
        plx
        rts

; A = mode (bit 0 : 0=5MHz 1=7MHz dot clock, bit 2 : field setting of the
; colour encoder)  X = columns  Y = rows
ex_scrmod:
        cpy     #10
        bcc     @err
        cpy     #31
        bcs     @err
        bit     #1
        bne     @hi
        cpx     #10
        bcc     @err
        cpx     #35
        bcs     @err
        jsr     @ok
        clc
        rts
@err:   lda     #0                      ; fall back to the default screen
        ldx     #32
        ldy     #30
        jsr     @ok
        lda     #1
        ldx     #31
        cly
        sec
        rts
@hi:    cpx     #16
        bcc     @err
        cpx     #45
        bcs     @err
        jsr     @ok
        clc
        rts
@ok:    sta     vce_m
        stx     hdw_m
        sty     vdw_m
        lda     #30                     ; lines above and below : (30 - rows) * 4
        sec
        sbc     vdw_m
        asl     a
        asl     a
        sta     joy_tmp
        lda     #12                     ; VPR : display start
        jsr     @sel
        lda     #2                      ; (sync width)
        sta     a:VDC_DL
        lda     joy_tmp
        clc
        adc     #15
        sta     a:VDC_DH
        lda     #13                     ; VDW
        jsr     @sel
        lda     vdw_m
        asl     a
        asl     a
        asl     a
        dec     a
        sta     a:VDC_DL
        stz     a:VDC_DH
        lda     #14                     ; VCR
        jsr     @sel
        lda     vdw_m
        asl     a
        asl     a
        asl     a
        clc
        adc     #6
        adc     joy_tmp
        sta     a:VDC_DL
        stz     a:VDC_DH
        lda     vce_m                   ; dot clock
        and     #$05
        eor     #$04
        sta     VCE_CR
        and     #1
        tay
        lda     #10                     ; HSR : display start
        jsr     @sel
        tya                             ; sync width 2 / 3
        inc     a
        inc     a
        sta     a:VDC_DL
        lda     @hds,y
        sec
        sbc     hdw_m
        lsr     a
        sta     a:VDC_DH
        lda     #11                     ; HDR : display width, display end
        jsr     @sel
        lda     hdw_m
        dec     a
        sta     a:VDC_DL
        lda     @hde,y
        sec
        sbc     hdw_m
        lsr     a
        sta     a:VDC_DH
        lda     mwr_m                   ; memory access width for the dot clock
        and     #$F0
        cpy     #0
        beq     :+
        ora     #$0A
:       sta     mwr_m
        lda     #9
        jsr     @sel
        lda     mwr_m
        sta     a:VDC_DL
        rts
@sel:   sta     vdc_reg
        sta     a:VDC_AR
        rts
@hds:   .byte   37, 49
@hde:   .byte   40, 56

ex_imode:
        and     #$03
        asl     a
        asl     a
        asl     a
        sta     joy_tmp
        lda     vdc_crh
        and     #$E7
        ora     joy_tmp
        sta     vdc_crh
wr_cr:  phx
        phy
        ldx     vdc_crl
        ldy     vdc_crh
        lda     #5
xy_put: jsr     vdc_put
        ply
        plx
        rts

ex_vmode:
        lda     mwr_m                   ; increment = virtual screen width
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        and     #$03
        cmp     #3
        bcc     :+
        lda     #2
:       inc     a
        bra     ex_imode
ex_hmode:
        lda     #0
        bra     ex_imode

ex_vsync:
        bbs1    irq_vec, @ret
        lda     vdc_crl
        bit     #$08
        bne     :+
        jsr     ex_irqon
:       cli                             ; the wait needs interrupts
        lda     irq_cnt
:       cmp     irq_cnt
        beq     :-
@ret:   rts

ex_rcron:
        lda     #$04
        bra     cr_on
ex_irqon:
        lda     #$08
cr_on:  tsb     vdc_crl
        bra     wr_cr
ex_rcroff:
        lda     #$04
        bra     cr_off
ex_irqoff:
        lda     #$08
cr_off: trb     vdc_crl
        bra     wr_cr
; display switches only change the shadow, the vsync handler applies them
ex_dspon:
        lda     #$C0
        bra     sh_on
ex_spron:
        lda     #$40
        bra     sh_on
ex_bgon:
        lda     #$80
sh_on:  tsb     vdc_crl
        rts
ex_dspoff:
        lda     #$C0
        bra     sh_off
ex_sproff:
        lda     #$40
        bra     sh_off
ex_bgoff:
        lda     #$80
sh_off: trb     vdc_crl
        rts

ex_dmamod:
        sta     dcr_m
        phx
        phy
        tax
        ldy     #0
        lda     #15
        jmp     xy_put

ex_sprdma:
        phx
        phy
        ldx     sat_adr
        ldy     sat_adr+1
        lda     #19
        jmp     xy_put

ex_satclr:
        jsr     ex_hmode
        lda     sat_adr
        ldx     sat_adr+1
        jsr     ex_setwrt
        clx
:       stz     a:VDC_DL
        stz     a:VDC_DH
        dex
        bne     :-
        stz     sprptr
        rts

ex_sprput:
        phx
        jsr     ex_hmode
        lda     sprptr
        asl     a
        asl     a
        clc
        adc     sat_adr
        pha
        lda     sat_adr+1
        adc     #0
        tax
        pla
        jsr     ex_setwrt
        clx
:       lda     spryl,x
        sta     a:VDC_DL
        lda     spryh,x
        sta     a:VDC_DH
        inx
        inx
        cpx     #8
        bcc     :-
        inc     sprptr
        plx
        rts

ex_setrcr:
        phy
        ldy     #6
        bra     vdc_ax
ex_setred:
        phy
        ldy     #1
        bra     :+
ex_setwrt:
        phy
        ldy     #0
:       jsr     vdc_axw
        lda     #2                      ; select the data register
        sta     vdc_reg
        sta     a:VDC_AR
        ply
        rts
vdc_ax: jsr     vdc_axw
        ply
        rts
; register Y = X:A
vdc_axw:
        sty     vdc_reg
        sty     a:VDC_AR
        sta     a:VDC_DL
        stx     a:VDC_DH
        rts

ex_setdma:
        phx
        phy
        ldx     _bl                     ; source
        ldy     _bh
        lda     #16
        jsr     vdc_put
        ldx     _dl                     ; destination
        ldy     _dh
        lda     #17
        jsr     vdc_put
        ldx     _cl                     ; length
        ldy     _ch
        lda     #18
        jmp     xy_put

; ---- palette --------------------------------------------------------------
; color_cmd: 1 = read palette into the buffers, 2 = write buffers to the VCE
ex_colorcmd:
        lda     color_cmd
        beq     @rts
        cmp     #1
        beq     @read
        cmp     #2
        bne     @clr
        lda     #$E3                    ; TIA
        bra     :+
@read:  lda     #$F3                    ; TAI
:       sta     color_tia
        lda     #$60
        sta     color_tia+7
        ; background colours
        lda     bgc_len
        beq     @spr
        stz     VCE_AL
        stz     VCE_AH
        ldx     #0
        jsr     @xfer
@spr:   lda     sprc_len
        beq     @clr
        stz     VCE_AL
        lda     #1
        sta     VCE_AH
        lda     sprc_len
        ldx     #3
        jsr     @xfer
@clr:   stz     color_cmd
@rts:   rts
; X = 0 (bg) / 3 (sprite) : index into bgc_ptr / sprc_ptr, A = block count
@xfer:  stz     color_tia+5
        lsr     a
        ror     color_tia+5
        lsr     a
        ror     color_tia+5
        lsr     a
        ror     color_tia+5             ; length = blocks * 32
        sta     color_tia+6
        lda     color_tia
        cmp     #$E3
        bne     @in
        lda     bgc_ptr,x
        sta     color_tia+1
        lda     bgc_ptr+1,x
        sta     color_tia+2
        lda     #<VCE_DL
        sta     color_tia+3
        lda     #>VCE_DL
        sta     color_tia+4
        jmp     color_tia
@in:    lda     bgc_ptr,x
        sta     color_tia+3
        lda     bgc_ptr+1,x
        sta     color_tia+4
        lda     #<VCE_DL
        sta     color_tia+1
        lda     #>VCE_DL
        sta     color_tia+2
        jmp     color_tia

; ---- number conversion ----------------------------------------------------
ex_binbcd:
        cmp     #100
        bcs     @err
        phx
        ldx     #$FF
        sec
:       inx
        sbc     #10
        bcs     :-
        adc     #10
        sta     joy_tmp
        txa
        asl     a
        asl     a
        asl     a
        asl     a
        ora     joy_tmp
        plx
        clc
        rts
@err:   sec
        rts

ex_bcdbin:
        pha
        and     #$0F
        cmp     #10
        bcs     @err
        sta     joy_tmp
        pla
        pha
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        cmp     #10
        bcs     @err
        phx
        tax
        lda     joy_tmp
        clc
        adc     ten_tbl,x
        plx
        sta     joy_tmp
        pla
        lda     joy_tmp
        clc
        rts
@err:   pla                             ; A unchanged
        sec
        rts
ten_tbl: .byte   0,10,20,30,40,50,60,70,80,90

bcd2bin:                                ; internal: A (BCD) -> A, no validation
        phx
        pha
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        tax
        pla
        and     #$0F
        clc
        adc     ten_tbl,x
        plx
        rts

ex_rnd: lda     rndh                    ; 16 bit Galois LFSR stirred by rndm
        lsr     a
        ror     rndl
        bcc     :+
        eor     #$B4
:       sta     rndh
        eor     rndl
        adc     rndm
        inc     rndm
        rts

; ===========================================================================
; MA : arithmetic
; ===========================================================================
ma_mul8u:                               ; _cx = _al * _bl
        lda     _bl
        sta     math_t
        lda     #0
        ldx     #8
        lsr     math_t
@l:     bcc     :+
        clc
        adc     _al
:       ror     a
        ror     math_t
        dex
        bne     @l
        sta     _ch
        tax
        lda     math_t
        sta     _cl
        rts

ma_mul8s:                               ; signed 8x8 -> 16
        jsr     ma_mul8u
        lda     _al
        bpl     :+
        lda     _ch
        sec
        sbc     _bl
        sta     _ch
:       lda     _bl
        bpl     :+
        lda     _ch
        sec
        sbc     _al
        sta     _ch
:       rts

ma_mul16u:                              ; _dx:_cx = _ax * _bx
        lda     _bl
        sta     math_t
        lda     _bh
        sta     math_t+1
        stz     _dl
        stz     _dh
        ldx     #16
        lsr     math_t+1
        ror     math_t
@l:     bcc     :+
        clc
        lda     _dl
        adc     _al
        sta     _dl
        lda     _dh
        adc     _ah
        sta     _dh
:       ror     _dh
        ror     _dl
        ror     math_t+1
        ror     math_t
        dex
        bne     @l
        lda     math_t
        sta     _cl
        lda     math_t+1
        sta     _ch
        rts

ma_mul16s:
        jsr     ma_mul16u
        lda     _ah
        bpl     :+
        sec
        lda     _dl
        sbc     _bl
        sta     _dl
        lda     _dh
        sbc     _bh
        sta     _dh
:       lda     _bh
        bpl     :+
        sec
        lda     _dl
        sbc     _al
        sta     _dl
        lda     _dh
        sbc     _ah
        sta     _dh
:       rts

ma_div16u:                              ; _cx = _ax / _bx, _dx = remainder
        lda     _bl
        ora     _bh
        bne     :+
        sec                             ; division by zero
        rts
:       lda     _al
        sta     _cl
        lda     _ah
        sta     _ch
        stz     _dl
        stz     _dh
        phy
        ldx     #16
@l:     asl     _cl
        rol     _ch
        rol     _dl
        rol     _dh
        lda     _dl
        sec
        sbc     _bl
        tay
        lda     _dh
        sbc     _bh
        bcc     :+
        sta     _dh
        sty     _dl
        inc     _cl
:       dex
        bne     @l
        ply
        clc
        rts

ma_div16s:                              ; signed: _cx = _ax / _bx, _dx = remainder
        tii     $20F8, math_t+4, 4      ; keep the operands
        lda     _ah
        sta     math_sgn+1              ; sign of the remainder
        eor     _bh
        sta     math_sgn                ; sign of the quotient
        bbr7    _ah, :+
        sec
        lda     #0
        sbc     _al
        sta     _al
        lda     #0
        sbc     _ah
        sta     _ah
:       bbr7    _bh, :+
        sec
        lda     #0
        sbc     _bl
        sta     _bl
        lda     #0
        sbc     _bh
        sta     _bh
:       jsr     ma_div16u
        lda     math_sgn
        bpl     :+
        sec
        lda     #0
        sbc     _cl
        sta     _cl
        lda     #0
        sbc     _ch
        sta     _ch
:       lda     math_sgn+1
        bpl     :+
        sec
        lda     #0
        sbc     _dl
        sta     _dl
        lda     #0
        sbc     _dh
        sta     _dh
:       tii     math_t+4, $20F8, 4
        rts

ma_div8u:                               ; _cx = _al / _bl, _dx = remainder
        stz     _ch
        stz     _dh
        lda     _al
        sta     _cl
        lda     #0
        ldx     #8
@l:     asl     _cl
        rol     a
        cmp     _bl
        bcc     :+
        sbc     _bl
        inc     _cl
:       dex
        bne     @l
        sta     _dl
        tax
        lda     _cl
        rts

ma_sqrt:                                ; _cl = sqrt(_ax)
        stz     math_t                  ; root
        stz     math_t+1                ; remainder lo
        stz     math_t+2                ; remainder hi
        lda     _al
        sta     math_t+3
        lda     _ah
        sta     math_t+4
        phx
        ldx     #8
@l:     asl     math_t+3
        rol     math_t+4
        rol     math_t+1
        rol     math_t+2
        asl     math_t+3
        rol     math_t+4
        rol     math_t+1
        rol     math_t+2
        asl     math_t                  ; root*2
        lda     math_t
        asl     a                       ; trial = root*4 + 1 (9 bits)
        tay
        lda     #0
        rol     a
        sta     math_t+5
        tya
        ora     #1
        sta     math_t+6
        lda     math_t+1
        sec
        sbc     math_t+6
        tay
        lda     math_t+2
        sbc     math_t+5
        bcc     :+
        sta     math_t+2
        sty     math_t+1
        inc     math_t
:       dex
        bne     @l
        plx
        lda     math_t
        sta     _cl
        rts

; sin/cos : A = angle in degrees (0-90), result = value*256 in A, carry set
;           when the result is exactly 1.0
ma_cos: sta     math_t
        lda     #90
        sec
        sbc     math_t
ma_sin: cmp     #87                     ; 87 degrees and up round to 1.0
        bcs     @one
        tax
        lda     sintbl,x
        clc
        rts
@one:   sec
        rts

; atan : A = (y/x)*64 (0-64)  ->  A = angle in degrees (0-45)
ma_atni:
        cmp     #65
        bcc     :+
        lda     #64
:       phx
        tax
        lda     @atn,x
        plx
        rts
@atn:
.include "atntbl.inc"

; ===========================================================================
; PSG / graphics drivers live in the boot bank (mapped at $C000 like the
; documentation describes for the original drivers).
; ===========================================================================
psg_bios:
        phx
        phy
        tma     #$40
        pha
        lda     #BANK_PSG
        tam     #$40
        jsr     $C000
        tax
        pla
        tam     #$40
        ply
        txa                             ; result in A, X / Y are kept
        plx
        cmp     #0
        rts
psg_driver:
        pha
        phx
        phy
        tma     #$40
        pha
        lda     #BANK_PSG
        tam     #$40
        jsr     $C003
        pla
        tam     #$40
        ply
        plx
        pla
        rts
grp_bios:
        tma     #$40
        pha
        lda     #BANK_BOOT
        tam     #$40
        jsr     grp_entry
        tay
        pla
        tam     #$40
        tya
        rts

ad_strm_start:
ad_strm_poll:
        lda     #0
        clc
        rts

.include "font.s"

sintbl:
.include "sintbl.inc"

; The drive / ADPCM / backup RAM code starts at $ED00.  Emulators identify a
; System Card by the addresses in the first jump table entries, so CD_SEEK
; has to live in page $ED.
.segment "CODE2"
cd_seek:
        jmp     cd_seek_r
.include "cd.s"
.include "adpcm.s"
.include "bram.s"


; ---------------------------------------------------------------------------
; VDC interrupt while the BIOS has its own banks mapped with interrupts enabled
; (PSG tick, EX_GETFNT) : the program's hooks must see the program's banks.
; ---------------------------------------------------------------------------
irq1_tick:
        tma     #$08
        pha
        tma     #$10
        pha
        tma     #$20
        pha
        tma     #$40
        pha
        lda     gm_sav
        tam     #$08
        lda     gm_sav+1
        tam     #$10
        lda     gm_sav+2
        tam     #$20
        lda     gm_sav+3
        tam     #$40
        lda     a:VDC_AR
        sta     vdc_sr
        and     #$20
        beq     @line2
        ; ---- vertical blank ----
        inc     irq_cnt
        lda     cp_st
        beq     :+
        jsr     cp_poll
:       st0     #5                      ; control register from its shadow
        ldx     vdc_crl
        ldy     vdc_crh
        stx     a:VDC_DL
        sty     a:VDC_DH
        bbs5    irq_vec, @vuser2
        clx
        jsr     irq1_scroll
        jsr     ex_colorcmd
        inc     rndseed
        lda     main_sw
        dec     a
        bne     :+
        jsr     psg_driver
:       jsr     ex_joysns
@vuser2: bbr4    irq_vec, @line2
        jsr     @jv2
        ; ---- raster compare ----
@line2:  bbr2    vdc_sr, @exit2
        bbs7    irq_vec, @huser2
        ldx     #2
        jsr     irq1_scroll
@huser2: bbr6    irq_vec, @exit2
        jsr     @jh2
@exit2: pla
        tam     #$40
        pla
        tam     #$20
        pla
        tam     #$10
        pla
        tam     #$08
        lda     vdc_reg
        sta     a:VDC_AR
        ply
        plx
        pla
        rti
@jv2:   jmp     (vsync_hook)
@jh2:   jmp     (hsync_hook)
gm_record:
        pha
        tma     #$08
        sta     gm_sav
        tma     #$10
        sta     gm_sav+1
        tma     #$20
        sta     gm_sav+2
        tma     #$40
        sta     gm_sav+3
        pla
        rts

.segment "MAXMAP"
max_mapping:
        .byte   RAMBASE

.segment "VECTORS"
        .word   irq2
        .word   irq1
        .word   timer
        .word   nmi
        .word   reset
