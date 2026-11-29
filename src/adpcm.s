; ===========================================================================
; ADPCM (MSM5205 + 64KB RAM behind $1808-$180E)
; ===========================================================================

ad_reset:
        lda     #$80
        sta     AD_CTRL
        stz     AD_CTRL
        stz     AD_RATE
        lda     #$0C
        trb     CD_CTRL                 ; no ADPCM interrupts
        stz     adp_mode
        lda     cp_st                   ; AD_CPLAY : a block that is on its way from the
        cmp     #2                      ; drive is still taken (the drive would stay busy
        bne     :+                      ; otherwise); programs wait for cp_n to become 0
        inc     cp_st
        rts
:       cmp     #3
        beq     :+
        stz     AD_DMA
        stz     cp_st
        stz     cp_n
:       rts

; A = low, X = high.  The register sequences follow the hardware protocol.
adp_setwr:
        sta     AD_ADRL
        stx     AD_ADRH
        lda     #$03                    ; the control bits are set and cleared
        tsb     AD_CTRL                 ; one by one on top of what the
        lda     #$01                    ; register reads back
        trb     AD_CTRL
        lda     #$02
        trb     AD_CTRL
        rts
adp_setrd:
        sta     AD_ADRL
        stx     AD_ADRH
        lda     #$08
        tsb     AD_CTRL
        lda     AD_DATA                 ; starts the first fetch
        jsr     adp_rdwait
        lda     #$08
        trb     AD_CTRL
        rts
adp_rdwait:
        phx
        clx
:       lda     AD_STATUS
        bpl     :+
        dex
        bne     :-
:       plx
        rts
adp_setlen:
        sta     AD_ADRL
        stx     AD_ADRH
        lda     #$10
        tsb     AD_CTRL
        trb     AD_CTRL
        rts

; ---------------------------------------------------------------------------
; AD_TRANS : CD records -> ADPCM RAM
;   _cl,_ch,_dl = record, _al = number of records
;   _dh = 0 : _bx = ADPCM address, else continue at the current write address
; ---------------------------------------------------------------------------
ad_trans:
        lda     _dh
        bne     :+
        lda     _bl
        ldx     _bh
        jsr     adp_setwr
:       clx
        jsr     rec2lba
        tii     rd_lba, $20FC, 3
        lda     _al
        sta     rd_secs
        bne     :+
        rts
:
; read rd_secs records from rd_lba straight into the ADPCM RAM
adp_load:
        jsr     read_cmd
        jsr     scsi_send
        cmp     #PH_DATAIN
        bne     @fin
        lda     #$02
        sta     AD_DMA                  ; drive -> ADPCM RAM
        lda     #60
        sta     tmo+2
        stz     tmo
        stz     tmo+1
@w:     lda     CD_STAT
        bpl     @stop                   ; bus released
        and     #$F8
        cmp     #PH_STATUS
        beq     @stop
        dec     tmo
        bne     @w
        dec     tmo+1
        bne     @w
        dec     tmo+2
        bne     @w
@stop:  stz     AD_DMA
        jsr     scsi_phase
@fin:   jsr     scsi_end
        beq     :+
        jmp     scsi_sense
:       jsr     adp_wrwait
        lda     #0
        rts

adp_wrwait:
        clx
:       lda     AD_STATUS
        and     #$04
        beq     :+
        dex
        bne     :-
:       rts

; set up the user side of AD_READ / AD_WRITE.
;   _dh = 0 memory at _bx, $FF VRAM at _bx, 2-6 bank _bl through that MPR
adp_user:
        lda     zl2                     ; _di belongs to the caller : keep it
        sta     mpr_sav+2
        lda     zh2
        sta     mpr_sav+3
        lda     _dh
        beq     @mem
        cmp     #$FF
        beq     @rts
        tax
        jsr     mpr_get
        sta     rd_mprsv
        lda     _bl
        sta     rd_bank
        ldx     _dh
        jsr     mpr_set
        lda     _dh
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        sta     zh2
        stz     zl2
        rts
@mem:   lda     _bl
        sta     zl2
        lda     _bh
        sta     zh2
@rts:   rts

adp_userend:
        lda     _dh
        beq     @mem
        cmp     #$FF
        beq     @v
        tax
        lda     rd_mprsv
        jsr     mpr_set
        bra     @rst
@mem:   lda     zl2                     ; memory mode : _bx follows the data
        sta     _bl
        lda     zh2
        sta     _bh
        bra     @rst
@v:     stz     vdtin_flg
@rst:   lda     mpr_sav+2
        sta     zl2
        lda     mpr_sav+3
        sta     zh2
        rts

; next user address (with bank switching in MPR mode) and count down _ax.
; Z set when the count reached 0
adp_step:
        lda     _dh
        cmp     #$FF
        beq     @cnt
        inc     zl2
        bne     @cnt
        inc     zh2
        cmp     #0
        beq     @cnt                    ; plain memory : no window
        lda     zh2
        and     #$1F
        bne     @cnt
        lda     zh2                     ; end of the MPR window : next bank
        sec
        sbc     #$20
        sta     zh2
        inc     rd_bank
        lda     rd_bank
        ldx     _dh
        jsr     mpr_set
@cnt:   lda     _al
        bne     :+
        dec     _ah
:       dec     _al
        lda     _al
        ora     _ah
        rts

; ---------------------------------------------------------------------------
; AD_READ : ADPCM RAM (_cx) -> user, _ax bytes
; ---------------------------------------------------------------------------
ad_read:
        lda     _dh
        cmp     #$FF
        bne     :+
        lda     #1
        sta     vdtin_flg
        lda     _bl
        ldx     _bh
        jsr     ex_setwrt
:       jsr     adp_user
        lda     _cl
        ldx     _ch
        jsr     adp_setrd
        lda     AD_DATA                 ; prime the read latch
        cly
@l:     bit     AD_STATUS               ; a count of 0 means 65536 bytes
        bpl     :+
        jsr     adp_rdwait
:       lda     AD_DATA
        ldx     _dh
        cpx     #$FF
        beq     @v
        sta     (zx2)
        bra     @n
@v:     sta     a:VDC_DL,y
        tya
        eor     #1
        tay
@n:     jsr     adp_step
        bne     @l
        jsr     adp_userend
        lda     #0
        rts

; ---------------------------------------------------------------------------
; AD_WRITE : user -> ADPCM RAM (_cx), _ax bytes
; ---------------------------------------------------------------------------
ad_write:
        lda     _dh
        cmp     #$FF
        bne     :+
        lda     #1
        sta     vdtin_flg
        lda     _bl
        ldx     _bh
        jsr     ex_setred
:       jsr     adp_user
        lda     _cl
        ldx     _ch
        jsr     adp_setwr
        cly
@l:     ldx     _dh                     ; a count of 0 means 65536 bytes
        cpx     #$FF
        beq     @v
        lda     (zx2)
        bra     @w
@v:     lda     a:VDC_DL,y
        pha
        tya
        eor     #1
        tay
        pla
@w:     pha
:       lda     AD_STATUS
        and     #$04
        bne     :-
        pla
        sta     AD_DATA
        jsr     adp_step
        bne     @l
@done:  jsr     adp_wrwait
        jsr     adp_userend
        lda     #0
        rts

; ---------------------------------------------------------------------------
; AD_PLAY : _bx = start, _ax = length, _dh = rate, _dl = mode
;           (bit 0 : reuse the previous settings, bit 7 : repeat)
; ---------------------------------------------------------------------------
ad_play:
        lda     AD_STATUS
        and     #$08
        beq     :+
        lda     #$20                    ; still playing
        rts
:       lda     _dl
        sta     adp_mode
        bit     #$01
        bne     adp_start
        tii     $20F8, adp_size, 2
        tii     $20FA, adp_addr, 2
        lda     _dh
        sta     adp_rate
adp_start:
        lda     adp_addr
        ldx     adp_addr+1
        jsr     adp_setrd
        lda     adp_size
        ldx     adp_size+1
        jsr     adp_setlen
        phx
        ldx     adp_rate
        stx     AD_RATE
        plx
        lda     #$08
        tsb     CD_CTRL                 ; the end interrupt stops or restarts it
        lda     #$60
        sta     AD_CTRL
        lda     #0
        rts

; ---------------------------------------------------------------------------
; AD_CPLAY : play ADPCM data straight from the disc
;   _cl,_ch,_dl = record, _al,_ah,_bl = number of records, _dh = rate
; The first 32 records (the size of the ADPCM RAM) are loaded and played.
; Each time the buffer has run half empty the interrupt handler loads the
; next 16 records behind the playing position (cp_fill / cp_done below).
; ---------------------------------------------------------------------------
ad_cplay:
        jsr     ad_reset
        lda     _dh
        sta     adp_rate
        sta     AD_RATE
        lda     #0
        tax
        jsr     adp_setwr
        lda     _ah                     ; records = min(count, 32)
        ora     _bl
        bne     @max
        lda     _al
        cmp     #$20
        bcc     :+
@max:   lda     #$20
:       sta     rd_secs
        cmp     #0
        bne     :+
        lda     #$22
        rts
:       pha
        clx
        jsr     rec2lba
        sec                             ; what is left for later
        lda     _al
        sbc     rd_secs
        sta     cp_left
        lda     _ah
        sbc     #0
        sta     cp_left+1
        lda     _bl
        sbc     #0
        sta     cp_left+2
        clc
        lda     rd_lba+2
        adc     rd_secs
        sta     cp_lba+2
        lda     rd_lba+1
        adc     #0
        sta     cp_lba+1
        lda     rd_lba
        adc     #0
        sta     cp_lba
        jsr     adp_load
        plx
        cmp     #0
        bne     @rts
        txa                             ; length in bytes, $FFFF for a full buffer
        ldy     #0
        cmp     #$20
        bcc     :+
        lda     #$1F
        ldy     #$FF
:       asl     a
        asl     a
        asl     a
        cpy     #$FF
        bne     :+
        ora     #$07
:       tax
        tya
        jsr     adp_setlen
        stz     adp_mode
        lda     cp_left
        ora     cp_left+1
        ora     cp_left+2
        beq     :+
        lda     #1
        sta     cp_st
        lda     #$04                    ; "half played" interrupt as well
:       ora     #$08
        tsb     CD_CTRL
        lda     #$60
        sta     AD_CTRL
        lda     #0
@rts:   rts

; ---- AD_CPLAY : the buffer is half empty, start loading the next block -----
; Runs inside an interrupt.  Only starts the transfer (drive -> ADPCM RAM by
; DMA); cp_done finishes the command when the drive has delivered everything.
cp_fill:
        lda     #$04
        trb     CD_CTRL
        lda     CD_STAT
        bpl     :+
        lda     #4                      ; the drive is in use : try again later
        sta     cp_st
        rts
:       ldx     #5                      ; the command buffer may be in use
:       lda     scsi_cmd,x
        pha
        dex
        bpl     :-
        lda     scsists
        pha
        lda     cp_left+1
        ora     cp_left+2
        bne     :+
        lda     cp_left
        cmp     #16
        bcc     :++
:       lda     #16
:       sta     cp_n
        sta     scsi_cmd+4
        lda     #$08
        sta     scsi_cmd
        lda     cp_lba
        and     #$1F
        sta     scsi_cmd+1
        lda     cp_lba+1
        sta     scsi_cmd+2
        lda     cp_lba+2
        sta     scsi_cmd+3
        stz     scsi_cmd+5
        lda     #2
        sta     scsi_flg
        jsr     scsi_send
        stz     scsi_flg
        lda     #2
        sta     AD_DMA
        sta     cp_st
        lda     #$20                    ; "transfer done" interrupt
        tsb     CD_CTRL
        pla
        sta     scsists
        clx
:       pla
        sta     scsi_cmd,x
        inx
        cpx     #6
        bne     :-
        rts

; the drive has sent the whole block
cp_done:
        lda     #$20
        trb     CD_CTRL
        stz     AD_DMA
        lda     scsists
        pha
        jsr     scsi_phase
        jsr     scsi_end
        pla
        sta     scsists
        clc
        lda     cp_lba+2
        adc     cp_n
        sta     cp_lba+2
        bcc     :+
        inc     cp_lba+1
        bne     :+
        inc     cp_lba
:       sec
        lda     cp_left
        sbc     cp_n
        sta     cp_left
        bcs     :++
        lda     cp_left+1
        bne     :+
        dec     cp_left+2
:       dec     cp_left+1
:       lda     cp_st
        cmp     #3
        beq     @off
        lda     cp_left
        ora     cp_left+1
        ora     cp_left+2
        beq     @off
        stz     cp_n                    ; (no block on its way)
        lda     #1
        sta     cp_st
        lda     #$04
        tsb     CD_CTRL
        rts
@off:   stz     cp_st
        stz     cp_n
        rts

; called once per frame : the things the two interrupts above may have missed
cp_poll:
        lda     cp_st
        cmp     #4
        bne     :+
        lda     #1
        sta     cp_st
        jmp     cp_fill
:       cmp     #2
        bcc     @rts
        lda     CD_STAT
        and     #$F8
        cmp     #PH_STATUS
        bne     @rts
        jmp     cp_done
@rts:   rts

ad_stop:
        lda     #$0C
        trb     CD_CTRL
        stz     adp_mode
        lda     cp_st                   ; a block that is on its way is still taken
        cmp     #2
        bne     :+
        inc     cp_st
        bra     :++
:       cmp     #3
        beq     :+
        stz     cp_st
:
        lda     #$60
        trb     AD_CTRL
        rts

; out : A = 0 idle / else busy, X = 0 playing (more than half left),
;       4 playing (less than half left), 1 stopped
ad_stat:
        ldx     #1
        lda     AD_STATUS
        lsr     a                       ; end reached -> X = 1
        bcs     :+
        lda     CD_IRQ
        and     #$04                    ; less than half of the data left
        tax
:       lda     AD_STATUS
        and     #$08
        beq     :+
        lda     #$20
:       rts
