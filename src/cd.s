; ===========================================================================
; CD-ROM drive access (SCSI bus on $1800-$1804, NEC CD-ROM command set)
; ===========================================================================

; ---------------------------------------------------------------------------
; scsi_phase : wait until the target requests a transfer or leaves the bus.
;   out : A = bus phase (CD_STAT & $F8) or 0 when the bus is free / timed out
; ---------------------------------------------------------------------------
scsi_phase:
        lda     #40
        sta     tmo+2
        stz     tmo
        stz     tmo+1
@l:     lda     CD_STAT
        bpl     @free
        bit     #$40
        bne     @req
        dec     tmo
        bne     @l
        dec     tmo+1
        bne     @l
        dec     tmo+2
        bne     @l
@free:  lda     #0
        rts
@req:   and     #$F8
        rts

; acknowledge the byte on the bus
scsi_ack:
        phx
        lda     #$80
        tsb     CD_CTRL
        clx
:       lda     CD_STAT
        bpl     :+
        bit     #$40
        beq     :+
        dex
        bne     :-
:       lda     #$80
        trb     CD_CTRL
        plx
        rts

; finish whatever the drive still wants to tell us (a play command that was
; started without waiting for its status).  Gives up after about one frame.
scsi_drain:
        phx
        phy
        lda     #$20
        trb     CD_CTRL
@l:     ldx     #0
        ldy     #$20
@p:     lda     CD_STAT
        bpl     @out
        bit     #$40
        bne     @req
        dex
        bne     @p
        dey
        bne     @p
@out:   ply
        plx
        rts
@req:   and     #$F8
        cmp     #PH_DATAIN
        bne     :+
        lda     CD_AUTO
        bra     @l
:       cmp     #PH_STATUS
        beq     :+
        cmp     #PH_MSGIN
        bne     @out
:       lda     CD_DATA
        jsr     scsi_ack
        bra     @l

; hard reset of the drive / bus
cd_reset_drive:
        lda     CD_RESET
        ora     #$02
        sta     CD_RESET
        ldx     #0
:       pha
        pla
        dex
        bne     :-
        and     #$FD
        sta     CD_RESET
        ldx     #0
        ldy     #0
:       lda     CD_STAT
        bpl     :+
        dex
        bne     :-
        dey
        bne     :-
:       rts

; ---------------------------------------------------------------------------
; scsi_send : select the drive and send the command in scsi_cmd
;   out : A = phase that follows the command phase
; ---------------------------------------------------------------------------
scsi_send:
        lda     #$FF
        sta     scsists
        lda     #$81
        sta     CD_DATA
        lda     CD_STAT
        bpl     @sel
        jsr     scsi_drain              ; an earlier command was left unfinished
@sel:   lda     #$81
        sta     CD_STAT                 ; selection
        clx
:       lda     CD_STAT                 ; wait for the target to respond
        bmi     @cmd
        dex
        bne     :-
        lda     #0
        rts
@cmd:   clx
@c:     jsr     scsi_phase
        cmp     #PH_CMD
        bne     @done
        lda     scsi_cmd,x
        inx
        sta     CD_DATA
        jsr     scsi_ack
        cpx     #6
        bne     :+
        lda     scsi_flg                ; 2 : do not wait for the answer to a
        cmp     #2                      ; 6 byte command either
        beq     @nowait
:       cpx     #10
        bne     @c
        lda     scsi_flg                ; set : do not wait for the drive's
        beq     @c                      ; answer to a 10 byte command
@nowait:stz     scsi_flg
        lda     #0
@done:  rts

; ---------------------------------------------------------------------------
; scsi_end : consume status / message phases.  in: A = phase, out: A = status
; ---------------------------------------------------------------------------
scsi_end:
@l:     cmp     #PH_STATUS
        bne     @m
        lda     CD_DATA
        sta     scsists
        bra     @a
@m:     cmp     #PH_MSGIN
        bne     @d
        lda     CD_DATA
@a:     jsr     scsi_ack
@n:     jsr     scsi_phase
        bra     @l
@d:     cmp     #PH_DATAIN              ; unexpected data : throw it away
        bne     @x
        lda     CD_AUTO
        bra     @n
@x:     lda     scsists
        rts

; read a short data-in block into scsi_rcv (10 bytes max) and finish
scsi_get:
        stz     rcv_cnt
        clx
@l:     cmp     #PH_DATAIN
        bne     scsi_end
        lda     CD_AUTO
        cpx     #10
        bcs     :+
        sta     scsi_rcv,x
        inx
        stx     rcv_cnt
:       jsr     scsi_phase
        bra     @l

; clear the command buffer, A = opcode
cmd_clr:
        stz     scsi_cmd+1
        tii     scsi_cmd+1, scsi_cmd+2, 8
        sta     scsi_cmd
        rts

; ---------------------------------------------------------------------------
; scsi_do : run the command in scsi_cmd (data-in goes to scsi_rcv)
;   out : A = 0 or sub error code (Z flag valid)
; ---------------------------------------------------------------------------
scsi_do:
        jsr     scsi_send
        jsr     scsi_get
        bne     scsi_sense
        stz     suberrc
        lda     #0
        rts

; fetch sense data after a failed command, out : A = sub error code
scsi_sense:
        cmp     #$FF
        beq     @nr                     ; drive did not answer at all
        lda     #$03
        jsr     cmd_clr
        lda     #10
        sta     scsi_cmd+4
        jsr     scsi_send
        jsr     scsi_get
        bne     @nr
        lda     scsi_rcv+2
        and     #$0F
        tax
        lda     @key,x
        bra     @set
@nr:    lda     #$04
@set:   sta     suberrc
        cmp     #$04
        bne     :+
        sta     notrdyflg
:       lda     suberrc
        rts
@key:   .byte   $20,$11,$04,$11,$15,$22,$04,$1D,$20,$20,$20,$20,$20,$25,$20,$20

scsi_test_ready:
        lda     #0
        jsr     cmd_clr
        jsr     scsi_do
        bne     :+
        stz     notrdyflg
:       rts

; ===========================================================================
; CD_RESET
; ===========================================================================
cd_reset:
        jsr     cd_reset_drive
        lda     #0
        rts

; ===========================================================================
; CD_BASE : set the base record address(es)
; ===========================================================================
cd_base:
        lda     _bh
        and     #$C0
        beq     @lba
        cmp     #$40
        beq     @msf
        lda     _al                     ; track number
        jsr     trk_lba
        beq     @store
        rts
@msf:   lda     _al
        jsr     bcd2bin
        sta     math_t
        lda     _ah
        jsr     bcd2bin
        sta     math_t+1
        lda     _bl
        jsr     bcd2bin
        sta     math_t+2
        jsr     msf2lba
        bra     @store
@lba:   lda     _al
        sta     rd_lba
        lda     _ah
        sta     rd_lba+1
        lda     _bl
        sta     rd_lba+2
@store: lda     rd_lba
        sta     _al
        lda     rd_lba+1
        sta     _ah
        lda     rd_lba+2
        sta     _bl
        lda     _cl
        and     #$03
        cmp     #3
        beq     @ok
        cmp     #2
        beq     @b1
        tii     rd_lba, recbase0, 3
        cmp     #1
        beq     @ok
@b1:    tii     rd_lba, recbase1, 3
@ok:    lda     #0
        rts

; A = track (BCD) -> scsi_rcv = M,S,F (BCD), control.  Z set when ok
trk_info:
        pha
        lda     #$DE
        jsr     cmd_clr
        lda     #2
        sta     scsi_cmd+1
        pla
        sta     scsi_cmd+2
        jmp     scsi_do

; A = track (BCD) -> rd_lba = start record.  Z set when ok
trk_lba:
        jsr     trk_info
        bne     @rts
        ldx     #2
:       lda     scsi_rcv,x
        jsr     bcd2bin
        sta     math_t,x
        dex
        bpl     :-
        jsr     msf2lba
        lda     #0
@rts:   rts

; math_t = M,S,F (binary) -> rd_lba = (M*60+S)*75+F-150   (H,M,L)
msf2lba:
        phx
        stz     math_t+4
        lda     math_t+1                ; v = S + 60*M
        sta     math_t+3
        ldx     math_t
        beq     @v
:       clc
        lda     math_t+3
        adc     #60
        sta     math_t+3
        bcc     :+
        inc     math_t+4
:       dex
        bne     :--
@v:     stz     rd_lba
        stz     rd_lba+1
        lda     math_t+2                ; F
        sta     rd_lba+2
        ldx     #75
:       clc
        lda     rd_lba+2
        adc     math_t+3
        sta     rd_lba+2
        lda     rd_lba+1
        adc     math_t+4
        sta     rd_lba+1
        bcc     :+
        inc     rd_lba
:       dex
        bne     :--
        sec
        lda     rd_lba+2
        sbc     #150
        sta     rd_lba+2
        bcs     :+
        lda     rd_lba+1
        bne     @dec
        dec     rd_lba
@dec:   dec     rd_lba+1
:       plx
        rts

; ===========================================================================
; CD_READ
;   _cl,_ch,_dl = record (H,M,L, relative to the base address)
;   _dh = $00 memory (_bx = address, _ax = bytes)
;         $01 memory (_bx = address, _al = records)
;         $02-$06 map into that MPR (_bl = bank, _al = records)
;         $FE VRAM (_bx = address, _ax = bytes)
;         $FF VRAM (_bx = address, _al = records)
;   out : A = 0 or sub error code
; ===========================================================================
cd_read:
        tii     $20F8, param_sav, 8
        lda     #3
        sta     rd_try
@retry: tii     param_sav, $20F8, 8
        clx
        lda     rd_try
        cmp     #1
        bne     :+
        ldx     #3                      ; last attempt : alternate base
:       jsr     rec2lba
        lda     _dh
        beq     @bytes
        cmp     #$FE
        beq     @bytes
        lda     _al
        bra     @secs
@bytes: lda     _al
        sta     rd_cnt
        clc
        adc     #$FF
        lda     _ah
        sta     rd_cnt+1
        adc     #$07
        ror     a
        lsr     a
        lsr     a
@secs:  sta     rd_secs
        cmp     #0
        bne     :+
        tii     rd_lba, $20FC, 3
        lda     #$22                    ; invalid parameter
        clc
        rts
:       jsr     read_cmd
        jsr     scsi_send
        tay                             ; keep the phase
        lda     _dh
        beq     @m0
        cmp     #1
        beq     @m1
        cmp     #$FE
        bcs     @mv
        jsr     rd_mpr
        bra     @fin
@m0:    tya
        jsr     rd_bytes
        bra     @fin
@m1:    tya
        jsr     rd_local
        bra     @fin
@mv:    tya
        jsr     rd_vram
@fin:   jsr     scsi_end
        bne     @err
        stz     suberrc
        tii     rd_lba, $20FC, 3        ; leave the absolute record behind
        lda     _dh
        cmp     #2
        bcs     :++
        lda     _bl                     ; _bh = page of the last byte stored
        bne     :+
        dec     _bh
:       lda     param_sav+2
        sta     _bl
:       stz     _al
        lda     _dh
        cmp     #$FF
        beq     :+
        stz     _ah
:       lda     #0
        sec
        rts
@err:   jsr     scsi_sense
        dec     rd_try
        beq     :+
        jmp     @retry
:       lda     suberrc
        clc
        rts

; _cl,_ch,_dl + base(X = 0 / 3) -> rd_lba
rec2lba:
        clc
        lda     _dl
        adc     recbase0+2,x
        sta     rd_lba+2
        lda     _ch
        adc     recbase0+1,x
        sta     rd_lba+1
        lda     _cl
        adc     recbase0,x
        sta     rd_lba
        rts

; build READ(6) from rd_lba / rd_secs
read_cmd:
        lda     #$08
        jsr     cmd_clr
        lda     rd_lba
        and     #$1F
        sta     scsi_cmd+1
        lda     rd_lba+1
        sta     scsi_cmd+2
        lda     rd_lba+2
        sta     scsi_cmd+3
        lda     rd_secs
        sta     scsi_cmd+4
        rts

; ---- transfer loops : A = phase on entry, A = phase on exit ----------------
; quick polls for the next byte of a sector (REQ), slow path with timeout
.macro NEXTBYTE out
        bit     CD_STAT
        bvs     :+
        bit     CD_STAT
        bvs     :+
        bit     CD_STAT
        bvs     :+
        bit     CD_STAT
        bvs     :+
        jsr     scsi_phase
        cmp     #PH_DATAIN
        bne     out
:
.endmacro

rd_local:
@sec:   cmp     #PH_DATAIN              ; one record = 8 pages
        bne     @out
        ldx     #8
        cly
@b:     NEXTBYTE @out
        lda     CD_AUTO
        sta     (_bx),y
        iny
        bne     @b
        inc     _bh
        dex
        bne     @b
        jsr     scsi_phase              ; next record or status
        bra     @sec
@out:   rts

rd_bytes:
        cmp     #PH_DATAIN
        bne     @out
@b:     lda     CD_STAT
        and     #$F8
        cmp     #PH_DATAIN
        beq     @rd
        jsr     scsi_phase
        cmp     #PH_DATAIN
        bne     @out
@rd:    lda     CD_AUTO
        ldx     rd_cnt
        bne     @st
        ldx     rd_cnt+1
        beq     @b                      ; past the requested length
        dec     rd_cnt+1
@st:    dec     rd_cnt
        sta     (_bx)
        inc     _bl
        bne     @b
        inc     _bh
        bra     @b
@out:   rts

rd_vram:
        pha
        lda     #1
        sta     vdtin_flg
        lda     _bl
        ldx     _bh
        jsr     ex_setwrt
        lda     _dh
        cmp     #$FF
        bne     :+
        lda     #$FF                    ; record mode : no byte limit
        sta     rd_cnt
        sta     rd_cnt+1
:       cly
        pla
        cmp     #PH_DATAIN
        bne     @out
@b:     lda     CD_STAT
        and     #$F8
        cmp     #PH_DATAIN
        beq     @rd
        jsr     scsi_phase
        cmp     #PH_DATAIN
        bne     @out
@rd:    lda     CD_AUTO
        ldx     _dh
        cpx     #$FF
        beq     @st
        ldx     rd_cnt
        bne     @dc
        ldx     rd_cnt+1
        beq     @b
        dec     rd_cnt+1
@dc:    dec     rd_cnt
@st:    sta     a:VDC_DL,y
        tya
        eor     #1
        tay
        bra     @b
@out:   stz     vdtin_flg
        rts

; read into a bank mapped through MPR (_dh), starting with bank _bl
rd_mpr: phy
        lda     zl2                     ; _di belongs to the caller : keep it
        sta     mpr_sav+4
        lda     zh2
        sta     mpr_sav+5
        ldx     _dh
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
        pla
@sec:   cmp     #PH_DATAIN
        bne     @out
        lda     #8
        sta     rd_cnt
        cly
@b:     NEXTBYTE @out
        lda     CD_AUTO
        sta     (zx2),y
        iny
        bne     @b
        inc     zh2
        lda     zh2
        and     #$1F
        bne     @pg
        lda     zh2                     ; end of the window : next bank
        sec
        sbc     #$20
        sta     zh2
        inc     rd_bank
        lda     rd_bank
        ldx     _dh
        jsr     mpr_set
@pg:    dec     rd_cnt
        bne     @b
        jsr     scsi_phase
        bra     @sec
@out:   pha
        lda     rd_mprsv
        ldx     _dh
        jsr     mpr_set
        lda     mpr_sav+4
        sta     zl2
        lda     mpr_sav+5
        sta     zh2
        pla
        rts

; X = MPR number (2-6), A = bank
mpr_set:
        cpx     #3
        bcc     @2
        beq     @3
        cpx     #5
        bcc     @4
        beq     @5
        tam     #$40
        rts
@2:     tam     #$04
        rts
@3:     tam     #$08
        rts
@4:     tam     #$10
        rts
@5:     tam     #$20
        rts
mpr_get:
        cpx     #3
        bcc     @2
        beq     @3
        cpx     #5
        bcc     @4
        beq     @5
        tma     #$40
        rts
@2:     tma     #$04
        rts
@3:     tma     #$08
        rts
@4:     tma     #$10
        rts
@5:     tma     #$20
        rts

; ===========================================================================
; CD_SEEK / CD_EXEC
; ===========================================================================
cd_seek_r:
        lda     #0
        rts

cd_exec:
        jsr     cd_read
        cmp     #0
        bne     @err
        lda     param_sav+7             ; _dh
        cmp     #2
        bcs     @mpr
        jmp     (param_sav+2)           ; original _bx
@mpr:   asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        sta     zh2
        stz     zl2
        ldx     param_sav+7
        lda     param_sav+2
        jsr     mpr_set
        jmp     (zx2)
@err:   pha
        jsr     cd_reset_drive
        pla
        rts

; ===========================================================================
; audio
; ===========================================================================
; put an address into the command (bytes 2-4), A = address type
; X = 0 : _al,_ah,_bl    X = 4 : _cl,_ch,_dl
cmd_addr:
        sta     scsi_cmd+9
        lda     _al,x
        sta     scsi_cmd+2
        bit     scsi_cmd+9
        bmi     @rts                    ; track number : one byte only
        lda     _ah,x
        sta     scsi_cmd+3
        cpx     #0
        bne     :+
        lda     _bl
        bra     @l
:       lda     _dl
@l:     sta     scsi_cmd+4
@rts:   rts

cd_play:
        lda     _bh
        and     #$C0
        cmp     #$C0
        beq     @end                    ; start from the current position
        pha
        lda     #$D8
        jsr     cmd_clr
        pla
        clx
        jsr     cmd_addr
        jsr     scsi_do
        beq     @end
        rts
@end:   lda     _dh
        and     #$0F
        sta     cdplay_mode
        lda     #$D9
        jsr     cmd_clr
        lda     _dh
        and     #$C0
        cmp     #$C0
        bne     @adr
        lda     #$40                    ; up to the last frame before the lead-out
        sta     scsi_cmd+9
        tii     outmin, scsi_cmd+2, 3
        ldx     #2                      ; BCD decrement of M:S:F
        lda     #$74
        sta     joy_tmp
@bd:    lda     scsi_cmd+2,x
        beq     @wrap
        sed
        sec
        sbc     #1
        cld
        sta     scsi_cmd+2,x
        bra     @go
@wrap:  lda     joy_tmp
        sta     scsi_cmd+2,x
        lda     #$59
        sta     joy_tmp
        dex
        bpl     @bd
        bra     @go
@adr:   ldx     #4
        jsr     cmd_addr
@go:    lda     cdplay_mode
        sta     scsi_cmd+1
        cmp     #2
        beq     :+
        jmp     scsi_do
:       lda     #1
        sta     scsi_flg
        jsr     scsi_send               ; mode 2 : the drive reports when the
        lda     #40                     ; music has ended.  Only wait until it
        sta     tmo+2                   ; has taken the command (the bus leaves
        stz     tmo                     ; the command phase, with or without a
        stz     tmo+1                   ; request for the status byte)
@w:     lda     CD_STAT
        bpl     @taken
        and     #$B8
        cmp     #$90
        bne     @taken
        dec     tmo
        bne     @w
        dec     tmo+1
        bne     @w
        dec     tmo+2
        bne     @w
@taken: lda     #$20
        tsb     CD_CTRL
        stz     suberrc
        lda     #0
        rts

; _bh : bits 7-6 = address type, bit 1 = start playing when found
cd_search:
        lda     #$D8
        jsr     cmd_clr
        lda     _bh
        and     #$C0
        clx
        jsr     cmd_addr
        lda     _bh
        and     #$02
        lsr     a
        sta     scsi_cmd+1
        jmp     scsi_do

cd_pause:
        lda     #$DD                    ; only pause when something is playing
        jsr     cmd_clr
        lda     #10
        sta     scsi_cmd+1
        jsr     scsi_do
        bne     @rts
        lda     scsi_rcv
        bne     @ok
        lda     #$DA
        jsr     cmd_clr
        jmp     scsi_do
@ok:    lda     #0
@rts:   rts

cd_fade:
        sta     CD_FADER
        rts

; A = 0 : busy check   A != 0 : ready check
cd_stat:
        cmp     #0
        bne     @rdy
        lda     CD_STAT
        and     #$80
        rts
@rdy:   jmp     scsi_test_ready

; _bx -> 10 byte buffer
cd_subq:
        lda     #$DD
        jsr     cmd_clr
        lda     #10
        sta     scsi_cmd+1
        jsr     scsi_do
        bne     @rts
        phy
        ldy     #9
:       lda     scsi_rcv,y
        sta     (_bx),y
        dey
        bpl     :-
        ply
        lda     #0
@rts:   rts

; _al = type, _ah = track, _bx -> buffer (2, 3 or 4 bytes are returned)
cd_dinfo:
        lda     #$DE
        jsr     cmd_clr
        lda     _al
        sta     scsi_cmd+1
        lda     _ah
        sta     scsi_cmd+2
        jsr     scsi_do
        bne     @rts
        phy
        ldy     rcv_cnt                 ; hand over what the drive returned
        beq     @ok
        cpy     #5
        bcc     :+
        ldy     #4
:       dey
:       lda     scsi_rcv,y
        sta     (_bx),y
        dey
        bpl     :-
@ok:    ply
        lda     #0
@rts:   rts

cd_contnts:
        lda     #$DE
        jsr     cmd_clr
        jsr     scsi_do
        bne     @rts
        lda     scsi_rcv
        sta     tnomin
        lda     scsi_rcv+1
        sta     tnomax
        lda     #$DE
        jsr     cmd_clr
        inc     scsi_cmd+1
        jsr     scsi_do
        bne     @rts
        tii     scsi_rcv, outmin, 3
        lda     #0
@rts:   rts

cd_subrd:
        lda     CD_IRQ
        and     #$10
        beq     @none
        lda     CD_SUBC
        sta     subcode
        clc
        rts
@none:  lda     #0
        sec
        rts

; A = 0 right, 1 left -> X = low, Y = high of the current sample
cd_pcmrd:
        and     #$01
        asl     a
        sta     joy_tmp
        lda     CD_IRQ                  ; reading toggles the channel
        and     #$02
        cmp     joy_tmp
        beq     :+
        lda     CD_IRQ
:       ldx     CD_PCML
        ldy     CD_PCMH
        rts
