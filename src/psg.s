; ===========================================================================
; OpenSCD BIOS - PSG driver (PSG_BIOS / PSG_DRIVER)
;
; Lives in its own ROM bank, mapped at $C000 while one of its two entry
; points runs.  Written from the "Hu7 CD System - PSG Driver" manual (data
; formats, function list) and from measurements of what the original
; driver writes to the PSG for test sequences (see psg/ in the source tree).
;
; 12 tracks : 0-5 = main track of channel 1-6, 6-11 = sub track (sound
; effects) of channel 1-6.  A sub track takes its channel over while it runs.
; ===========================================================================

.setcpu "huc6280"
.include "defs.inc"

PSG_FL    = $0802
PSG_FH    = $0803
PSG_WAV   = $0806

NT        = 12                          ; tracks

; ---- work RAM ($22D0-$2615 is the driver's area) --------------------------
p_sys     = $22D0
p_bk4     = $22D1
p_bk5     = $22D2
p_trk     = $22D3                       ; 2 : sound index table
p_wav     = $22D5                       ; 2 : user waveforms (45-)
p_env     = $22D7                       ; 2 : user envelopes (16-)
p_fm      = $22D9                       ; 2
p_pe      = $22DB                       ; 2
p_pc      = $22DD                       ; 2
p_tempo   = $22DF
p_dcnt    = $22E0
p_dcur    = $22E1
p_fdsp    = $22E2                       ; fade out speed, 0 = no fade
p_fdlv    = $22E3                       ; current attenuation
p_fdfr    = $22E4
s_fdsp    = $22EE                       ; the same three for the sub tracks
s_fdlv    = $22EF
s_fdfr    = $2614
GM_SAV    = $2616                       ; (BIOS variables, see defs.inc)
BIOS_REMAP = $261A
p_tflag   = $2615                       ; the timer period has to be written
p_sv4     = $22E5
p_sv5     = $22E6
p_new     = $22E7                       ; a note started in this tick
p_ch      = $22E8
p_t0      = $22E9
p_t1      = $22EA
p_t2      = $22EB
p_set     = $22EC                       ; bit 0-4 : tables registered (wave,env,fm,pe,pc)
psg_reg   = $22ED                       ; (BIOS variable) channel selected by the user

A0        = $22F0
.define F(k) A0 + NT * (k)
t_st      = F(0)                        ; 7 playing 6 paused 5 muted 3 percussion 2 sounding 1 tie 0 key on
t_pl      = F(1)
t_ph      = F(2)
t_len     = F(3)
t_gate    = F(4)
t_mode    = F(5)
t_oct     = F(6)
t_tb      = F(7)
t_ratio   = F(8)
t_vol     = F(9)
t_volf    = F(10)
t_pan     = F(11)
t_prf     = F(12)
t_plf     = F(13)
t_vsl     = F(14)
t_prs     = F(15)
t_pls     = F(16)
t_env     = F(17)
t_el      = F(18)
t_eh      = F(19)
t_epl     = F(20)
t_eph     = F(21)
t_et      = F(22)
t_edl     = F(23)
t_edh     = F(24)
t_erl     = F(25)
t_erh     = F(26)
t_wave    = F(27)
t_fm      = F(28)
t_fmd     = F(29)
t_fmc     = F(30)
t_fmp     = F(31)
t_fmt     = F(32)
t_pe      = F(33)
t_ped     = F(34)
t_pep     = F(35)
t_pet     = F(36)
t_det     = F(37)
t_swp     = F(38)
t_swt     = F(39)
t_swc     = F(40)
t_swl     = F(41)
t_swh     = F(42)
t_trn     = F(43)
t_nl      = F(44)
t_nh      = F(45)
t_nz      = F(46)
t_sp      = F(47)
t_sgl     = F(48)
t_sgh     = F(49)
t_pcl     = F(50)
t_pch     = F(51)
stk       = F(52)                       ; 6 x 20 bytes (main) + 6 x 8 bytes (sub)
c_own     = stk + 6 * 20 + 6 * 8        ; 6 : track that had the channel last ($FF none)
c_wd      = c_own + 6                   ; 6 : waveform has to be loaded
work_end  = c_wd + 6
.assert work_end <= $2616, error, "PSG work area too large"

ST_PLAY   = $80
ST_PAUSE  = $40
ST_MUTE   = $20
ST_PERC   = $08
ST_SOUND  = $04
ST_TIE    = $02
ST_KEY    = $01

si        = psg_si
r0        = psg_r0

.macro trb_x addr
        eor     #$FF
        and     addr,x
        sta     addr,x
.endmacro
.macro tsb_x addr
        ora     addr,x
        sta     addr,x
.endmacro

.segment "PSG"
        jmp     psg_entry               ; $C000 : PSG_BIOS
        jmp     psg_irq                 ; $C003 : PSG_DRIVER

.include "psgtbl.inc"

sysdiv: .byte   0,0,0,1,3,4             ; main tracks run every (n + 1)th tick
stkbase:.byte   0,20,40,60,80,100, 120,128,136,144,152,160
stksize:.byte   20,20,20,20,20,20, 8,8,8,8,8,8
bitmask:.byte   1,2,4,8,16,32

; ===========================================================================
; PSG_BIOS : _dh = function, _al / _ah = arguments
; ===========================================================================
psg_entry:
        lda     _dh
        cmp     #21
        bcs     @bad
        asl     a
        tax
        jmp     (@tbl,x)
@bad:   lda     #0
        rts
@tbl:   .word   f_on, f_off, f_init, f_bank, f_track, f_wave, f_env, f_fm
        .word   f_pe, f_pc, f_tempo, f_play, f_mstat, f_sstat, f_mstop
        .word   f_sstop, f_astop, f_mvoff, f_cont, f_fdout, f_dcnt

f_on:   jsr     f_astop                 ; whatever is playing stops
        lda     _al
        and     #1
        sta     main_sw
        bne     :+
        lda     #1                      ; timer driven : start the timer.  Its period is
        tsb     p_tflag                 ; only written once something has been played
        sta     $0C01
        lda     #$04
        trb     $1402
:       lda     _al
        rts

f_off:  lda     #$80
        sta     main_sw
        stz     $0C01                   ; the timer stops as well
        jsr     hush
        lda     #1
        rts

; clear everything and put the sound chip into a known state
f_init: php
        sei
        stz     p_sys
        tii     p_sys, p_sys + 1, psg_reg - p_sys - 1
        stz     A0
        tii     A0, A0 + 1, work_end - A0 - 1
        lda     _al
        sta     p_sys
        cmp     #6
        bcs     :+
        tax
        lda     sysdiv,x
        sta     p_dcnt
:       lda     #38
        sta     p_tempo
        lda     #1
        sta     p_tflag
        ldx     #5
:       lda     #$FF
        sta     c_own,x
        stx     PSG_SEL
        lda     #$40
        sta     PSG_CTL
        stz     PSG_CTL
        stz     si
        jsr     wave_in                 ; waveform 0
        dex
        bpl     :-
        lda     #$FF
        sta     PSG_MVOL
        lda     #$01
        sta     PSG_LFOF
        stz     PSG_LFOC
        lda     psg_reg
        sta     PSG_SEL
        plp
        lda     _al
        rts

f_bank: lda     _al
        sta     p_bk4
        lda     _ah
        sta     p_bk5
        rts
f_track:ldx     #p_trk - p_sys
        lda     #0
        bra     setptr
f_wave: ldx     #p_wav - p_sys
        lda     #1
        bra     setptr
f_env:  ldx     #p_env - p_sys
        lda     #2
        bra     setptr
f_fm:   ldx     #p_fm - p_sys
        lda     #4
        bra     setptr
f_pe:   ldx     #p_pe - p_sys
        lda     #8
        bra     setptr
f_pc:   ldx     #p_pc - p_sys
        lda     #16
setptr: tsb     p_set
        lda     _al
        sta     p_sys,x
        lda     _ah
        sta     p_sys + 1,x
        rts

f_tempo:lda     _al
        cmp     #35
        bcs     :+
        lda     #35
:       sta     p_tempo
        lda     #$11                    ; (bit 4 : a tempo has been given, the fixed
        tsb     p_tflag                 ; rates of systems 3-5 no longer apply)
        lda     p_tempo
        rts

; timer reload for the current system number / tempo.
; Systems 0-2 : one tick every 4395 / tempo timer counts (measured : tempo 60
; gives 94.5 ticks per second).  Systems 3-5 : fixed 1/120, 1/240, 1/300 s
; until a tempo is given (PSG_TEMPO or the tempo command), then as above.
timer_set:
        ldx     p_sys
        cpx     #6
        bcs     @var
        cpx     #3
        bcc     @var
        lda     p_tflag
        bit     #$10
        bne     @var
        lda     @rate - 3,x
        sta     $0C00
        rts
@var:   lda     p_tempo                 ; 4370 / tempo, rounded
        lsr     a
        clc
        adc     #<4370
        sta     p_t0
        lda     #>4370
        adc     #0
        sta     p_t1
        clx
:       sec
        lda     p_t0
        sbc     p_tempo
        tay
        lda     p_t1
        sbc     #0
        bcc     :+
        sta     p_t1
        sty     p_t0
        inx
        bpl     :-                      ; (tempo 0, driver not initialised yet : slowest)
:       txa
        cmp     #128
        bcc     :+
        lda     #127
:       sta     $0C00
        rts
@rate:  .byte   57,28,22

; ---- PSG_PLAY : _al = sound number -----------------------------------------
; Starting a sound takes more than a scan line, so interrupts stay enabled :
; ticks are held off with time_sw, and the VDC interrupt gives the program its
; banks back while bit 2 of bios_remap is set (see irq1_tick in bios.s).
f_play: php
        sei
        ldx     time_sw
        ldy     BIOS_REMAP
        bne     :+
        tma     #$08
        sta     GM_SAV
        tma     #$10
        sta     GM_SAV + 1
        tma     #$20
        sta     GM_SAV + 2
        tma     #$40
        sta     GM_SAV + 3
:       tya
        ora     #4
        sta     BIOS_REMAP
        lda     #1
        sta     time_sw
        plp
        phx
        phy
        tma     #$10
        pha
        tma     #$20
        pha
        lda     p_bk4
        tam     #$10
        lda     p_bk5
        tam     #$20
        lda     _al
        asl     a
        tay
        lda     p_trk
        sta     r0
        lda     p_trk + 1
        sta     r0 + 1
        bcc     :+
        inc     r0 + 1
:       lda     (r0),y
        pha
        iny
        lda     (r0),y
        sta     r0 + 1
        pla
        sta     r0                      ; r0 -> switch byte + track addresses
        lda     #$C0
        tsb     p_tflag
        lda     (r0)
        sta     p_t0                    ; switch
        bmi     @sgrp
        stz     p_fdsp                  ; a new main sound ends a fade out
        stz     p_fdlv
        clx
        bra     :+
@sgrp:  stz     s_fdsp                  ; and a new sub sound that of the sub tracks
        stz     s_fdlv
        ldx     #6
:       ldy     #6                      ; ... and a pause of its group
:       lda     t_st,x
        and     #<~ST_PAUSE
        sta     t_st,x
        inx
        dey
        bne     :-
        ldy     #1
        clx
@ch:    lsr     p_t0
        bcc     @next
        phx
        lda     p_t0                    ; bit 7 came down to bit (6 - x)
        and     @sub,x
        beq     :+
        txa
        clc
        adc     #6
        tax
:       jsr     trk_reset
        lda     (r0),y
        sta     t_pl,x
        iny
        lda     (r0),y
        sta     t_ph,x
        iny
        lda     #ST_PLAY
        sta     t_st,x
        plx
        lda     #1
        sta     c_wd,x
@next:  inx
        cpx     #6
        bne     @ch
        pla
        tam     #$20
        pla
        tam     #$10
        ply
        plx
        sty     BIOS_REMAP
        stx     time_sw
        lda     #1
        rts
@sub:   .byte   $40,$20,$10,$08,$04,$02 ; where bit 7 of the switch is after x+1 shifts

; default state of a track (X)
trk_reset:
        phy
        txa
        clc
        adc     #<A0
        sta     si
        lda     #>A0
        adc     #0
        sta     si + 1
        ldy     #52
:       lda     #0
        sta     (si)
        clc
        lda     si
        adc     #NT
        sta     si
        bcc     :+
        inc     si + 1
:       dey
        bne     :--
        lda     #1
        sta     t_len,x
        lda     #4
        sta     t_oct,x
        lda     #8
        sta     t_ratio,x
        lda     #31
        sta     t_vol,x
        lda     #$FF
        sta     t_pan,x
        ply
        rts

f_mstat:clx
        bra     stat
f_sstat:ldx     #6
stat:   stz     p_t0
        ldy     #6
:       lda     t_st,x
        asl     a                       ; playing -> carry
        ror     p_t0
        inx
        dey
        bne     :-
        lda     p_t0                    ; bits 7-2 hold tracks 5-0 reversed ...
        lsr     a
        lsr     a
        rts

f_mstop:clx
        bra     stop
f_sstop:ldx     #6
stop:   php
        sei
        lda     _al
        sta     p_t0
        ldy     #6
@l:     bit     _al
        bmi     @pause                  ; bit 7 : every track of the group pauses
        lsr     p_t0
        bcc     @n
        stz     t_st,x
        bra     @n
@pause: lda     t_st,x
        bpl     @n
        ora     #ST_PAUSE
        sta     t_st,x
@n:     inx
        dey
        bne     @l
        jsr     settle
        plp
        lda     #0
        rts

f_astop:php
        sei
        ldx     #NT - 1
:       stz     t_st,x
        dex
        bpl     :-
        stz     p_fdsp
        stz     p_fdlv
        stz     s_fdsp
        stz     s_fdlv
        jsr     settle
        plp
        lda     #0
        rts

f_mvoff:php
        sei
        lda     _al
        sta     p_t0
        clx
@l:     lda     t_st,x                  ; (a muted track stays muted until it is played again)
        lsr     p_t0
        bcc     :+
        ora     #ST_MUTE
:       sta     t_st,x
        inx
        cpx     #6
        bne     @l
        jsr     settle
        plp
        lda     #0
        rts

f_cont: php
        sei
        lda     _al
        cmp     #1
        beq     @sub
        clx
        jsr     @six
        lda     _al
        beq     @done
@sub:   ldx     #6
        jsr     @six
@done:  plp
        lda     #0
        rts
@six:   ldy     #6
:       lda     t_st,x
        and     #<~ST_PAUSE
        sta     t_st,x
        inx
        dey
        bne     :-
        rts

f_fdout:lda     _al
        bpl     :+
        eor     #$FF
        inc     a
:       sta     p_fdsp
        stz     p_fdlv
        stz     p_fdfr
        rts

f_dcnt: lda     _al
        and     #7
        sta     p_dcnt
        sta     p_dcur
        rts

; silence the channels nobody plays on any more (after a stop request)
settle: tma     #$10
        pha
        tma     #$20
        pha
        lda     p_bk4
        tam     #$10
        lda     p_bk5
        tam     #$20
        jsr     output
        pla
        tam     #$20
        pla
        tam     #$10
        lda     psg_reg
        sta     PSG_SEL
        rts

; switch every channel the driver was using off
hush:   php
        sei
        ldx     #5
:       lda     c_own,x
        bmi     :+
        stx     PSG_SEL
        stz     PSG_CTL
        lda     #$FF
        sta     c_own,x
:       dex
        bpl     :--
        lda     psg_reg
        sta     PSG_SEL
        plp
        rts

; ===========================================================================
; PSG_DRIVER : one tick (called from the vsync or the timer interrupt)
; ===========================================================================
psg_irq:
        lda     time_sw
        bne     tmr_ret
        ldx     #NT - 1                 ; nothing playing : nothing to do (the timer may
:       lda     t_st,x                  ; be running at full speed then)
        bne     :+
        dex
        bpl     :-
        lda     #$40                    ; one more tick after the last track has ended,
        bit     p_tflag                 ; then the driver is skipped
        beq     tmr_chk
        trb     p_tflag
:       inc     time_sw
        tma     #$10
        sta     p_sv4
        tma     #$20
        sta     p_sv5
        lda     p_bk4
        tam     #$10
        lda     p_bk5
        tam     #$20
        dec     p_dcur
        bpl     @sub
        lda     p_dcnt
        sta     p_dcur
        clx
:       jsr     track
        inx
        cpx     #6
        bne     :-
@sub:   ldx     #6
:       jsr     track
        inx
        cpx     #NT
        bne     :-
        jsr     fade
        jsr     output
        lda     p_sv4
        tam     #$10
        lda     p_sv5
        tam     #$20
        lda     psg_reg
        sta     PSG_SEL
        stz     time_sw
; timer driven : write the period for the tempo if it changed.  Bit 0 of the
; flag = to be written, bit 7 = a sound has been played since PSG_INIT,
; bit 6 = a track may be active.
tmr_chk:lda     p_tflag
        and     #$81
        cmp     #$81
        bne     tmr_ret
        lda     main_sw
        bne     tmr_ret
        lda     #1
        trb     p_tflag
        jmp     timer_set
tmr_ret:rts

; ---- fade out ---------------------------------------------------------------
fade:   lda     p_fdsp
        beq     @sub
        clc
        adc     p_fdfr
        bmi     :+
        sta     p_fdfr
        bra     @sub
:       and     #$7F
        sta     p_fdfr
        inc     p_fdlv
        lda     p_fdlv
        cmp     #30
        bcc     @sub
        ldx     #5                      ; faded out : the main tracks stop
:       stz     t_st,x
        dex
        bpl     :-
        stz     p_fdsp
        stz     p_fdlv
@sub:   lda     s_fdsp                  ; the sub tracks have a fade out of their own
        beq     @rts
        clc
        adc     s_fdfr
        bmi     :+
        sta     s_fdfr
        rts
:       and     #$7F
        sta     s_fdfr
        inc     s_fdlv
        lda     s_fdlv
        cmp     #30
        bcc     @rts
        ldx     #NT - 1
:       stz     t_st,x
        dex
        cpx     #6
        bcs     :-
        stz     s_fdsp
        stz     s_fdlv
@rts:   rts

; ---- one track, one tick ---------------------------------------------------
track:  lda     t_st,x
        bpl     @rts
        bit     #ST_PAUSE
        bne     @rts
        stz     p_new
        lda     t_gate,x
        beq     :+
        dec     t_gate,x
        bne     :+
        lda     #ST_KEY                 ; gate time is over : release
        trb_x   t_st
:       dec     t_len,x
        bne     @fx
        jsr     parse
        lda     t_st,x
        bpl     @rts
@fx:    jmp     effects
@rts:   rts


; ---- sequence data ---------------------------------------------------------
.macro GETB
        lda     (si)
        inc     si
        bne     :+
        inc     si + 1
:
.endmacro

parse:  lda     t_pl,x
        sta     si
        lda     t_ph,x
        sta     si + 1
@next:  GETB
        cmp     #$D0
        bcc     @note
        sta     p_t2
        phx
        sec
        sbc     #$D0
        asl     a
        tax
        lda     cmdtbl,x
        sta     r0
        lda     cmdtbl + 1,x
        sta     r0 + 1
        plx
        jsr     @go
        bcc     @next                   ; carry set : the track has ended
        rts
@go:    jmp     ($2000 + r0)

; --- note or rest : A = code
@note:  sta     p_t0
        lda     t_tb,x
        bne     @tbm
        GETB                            ; direct length
        bra     @len
@tbm:   sta     p_t1                    ; time base x (low nibble + 1)
        lda     p_t0
        and     #$0F
        tay
        lda     p_t1
:       dey
        bmi     @len
        clc
        adc     p_t1
        bra     :-
@len:   sta     t_len,x
        lda     si
        sta     t_pl,x
        lda     si + 1
        sta     t_ph,x
        lda     p_t0
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        bne     @tone
        lda     #ST_KEY | ST_SOUND | ST_TIE | ST_PERC   ; rest : silent at once
        trb_x   t_st
        stz     t_gate,x
        rts
@tone:  dec     a                       ; 0-11
        sta     p_t0
        ; gate time = length * ratio / 8 (+1), ratio 8 = until the next note
        stz     t_gate,x
        lda     t_ratio,x
        cmp     #8
        bcs     @pitch
        tay
        beq     @pitch
        stz     p_t1
        stz     p_t2
:       clc
        lda     p_t1
        adc     t_len,x
        sta     p_t1
        bcc     :+
        inc     p_t2
:       dey
        bne     :--
        lsr     p_t2
        ror     p_t1
        lsr     p_t2
        ror     p_t1
        lsr     p_t2
        ror     p_t1
        lda     p_t1
        inc     a
        sta     t_gate,x
@pitch: lda     t_mode,x
        beq     @norm
        cmp     #2
        beq     @noise
        ; percussion
        lda     p_set
        and     #16
        beq     @noise0
        lda     p_t0
        asl     a
        tay
        lda     p_pc
        sta     r0
        lda     p_pc + 1
        sta     r0 + 1
        lda     (r0),y
        sta     t_pcl,x
        iny
        lda     (r0),y
        sta     t_pch,x
        lda     #ST_PERC
        tsb_x   t_st
@noise0:lda     #$80
        bra     @nset
@noise: lda     p_t0
        clc
        adc     t_trn,x
        ora     #$80
@nset:  sta     t_nz,x
        stz     t_nl,x
        stz     t_nh,x
        bra     @on
@norm:  stz     t_nz,x
        lda     t_oct,x
        dec     a
        sta     p_t1
        asl     a
        adc     p_t1
        asl     a
        asl     a                       ; (octave - 1) * 12
        clc
        adc     p_t0
        clc
        adc     t_trn,x
        cmp     #84
        bcc     :+
        lda     #83
:       asl     a
        tay
        lda     psg_freq,y
        sta     t_nl,x
        lda     psg_freq + 1,y
        sta     t_nh,x
@on:    lda     t_st,x
        bit     #ST_TIE
        beq     :+
        and     #<~ST_TIE               ; tied : the sound just goes on
        sta     t_st,x
        rts
:       ora     #ST_KEY | ST_SOUND
        sta     t_st,x
        inc     p_new
        stz     t_swl,x
        stz     t_swh,x
        lda     t_swt,x
        sta     t_swc,x
        stz     t_fmp,x
        lda     t_fmd,x
        sta     t_fmt,x
        dec     a
        bne     :+
        inc     t_fmp,x                 ; delay 1 : starts with the note
:       stz     t_pep,x
        lda     t_ped,x
        sta     t_pet,x
        dec     a
        bne     :+
        inc     t_pep,x
:
        ; fall into env_start

; ---- envelope --------------------------------------------------------------
env_start:
        stz     t_el,x
        stz     t_eh,x
        stz     t_erl,x
        lda     #$84                    ; default release : immediately
        sta     t_erh,x
        stz     t_et,x
        lda     t_env,x
        cmp     #16
        bcs     @user
        asl     a
        tay
        lda     psg_envidx,y
        sta     t_epl,x
        lda     psg_envidx + 1,y
        sta     t_eph,x
        bra     env_items
@user:  sbc     #16
        asl     a
        tay
        lda     p_env
        sta     r0
        lda     p_env + 1
        sta     r0 + 1
        lda     (r0),y
        sta     t_epl,x
        iny
        lda     (r0),y
        sta     t_eph,x
        ; fall through

; read envelope items up to the next timed one
env_items:
        lda     t_epl,x
        sta     r0
        lda     t_eph,x
        sta     r0 + 1
@l:     lda     (r0)
        cmp     #$FF
        beq     @end
        ldy     #1
        cmp     #$FB
        beq     @rel
        cmp     #$FC
        beq     @lev
        sta     t_et,x                  ; time, change
        lda     (r0),y
        sta     t_edl,x
        iny
        lda     (r0),y
        sta     t_edh,x
        jsr     @adv
        bra     @end
@rel:   lda     (r0),y
        sta     t_erl,x
        iny
        lda     (r0),y
        sta     t_erh,x
        jsr     @adv
        bra     @l
@lev:   lda     (r0),y
        sta     t_el,x
        iny
        lda     (r0),y
        sta     t_eh,x
        jsr     @adv
        bra     @l
@end:   lda     r0
        sta     t_epl,x
        lda     r0 + 1
        sta     t_eph,x
        rts
@adv:   clc
        lda     r0
        adc     #3
        sta     r0
        bcc     :+
        inc     r0 + 1
:       rts

; level += A:Y (low:high), kept inside 0 - $7C00
env_add:
        cpy     #$80
        bcs     @neg
        clc
        adc     t_el,x
        sta     t_el,x
        tya
        adc     t_eh,x
        cmp     #$7C
        bcc     :+
        stz     t_el,x
        lda     #$7C
:       sta     t_eh,x
        rts
@neg:   clc
        adc     t_el,x
        sta     t_el,x
        tya
        adc     t_eh,x
        bcs     :+
        stz     t_el,x                  ; went below zero
        lda     #0
:       sta     t_eh,x
        rts

; ---- per tick effects ------------------------------------------------------
effects:
        lda     t_st,x
        bit     #ST_PERC
        beq     :+
        jsr     perc
        lda     t_st,x
:       bit     #ST_SOUND
        bne     @snd
        jmp     @slide
@snd:   lda     p_new
        bne     @sweep                  ; first tick of a note : level as set
        lda     t_st,x
        lsr     a
        bcs     @keyon
        lda     t_erl,x                 ; released
        ldy     t_erh,x
        jsr     env_add
        bra     @sweep
@keyon: lda     t_et,x
        bne     :+
        jsr     env_items               ; fetching the next item takes the tick
        bra     @sweep
:       dec     t_et,x
        lda     t_edl,x
        ldy     t_edh,x
        jsr     env_add
@sweep: lda     t_swp,x
        beq     @vib
        ldy     t_swt,x
        beq     :+
        ldy     t_swc,x
        cpy     #2
        bcc     @vib
        dec     t_swc,x
:       cly
        cmp     #0
        bpl     :+
        dey
:       clc
        adc     t_swl,x
        sta     t_swl,x
        tya
        adc     t_swh,x
        sta     t_swh,x
@vib:   lda     p_new
        bne     @slide
        lda     t_fmt,x                 ; delay 0 : no vibrato
        beq     @pe
        lda     t_fmp,x
        beq     :+
        inc     t_fmp,x
        bra     @pe
:       dec     t_fmt,x
        lda     t_fmt,x
        cmp     #1
        bne     @pe
        inc     t_fmp,x
@pe:    lda     t_pet,x
        beq     @slide
        lda     t_pep,x
        beq     :+
        inc     t_pep,x
        bra     @slide
:       dec     t_pet,x
        lda     t_pet,x
        cmp     #1
        bne     @slide
        inc     t_pep,x
@slide: lda     t_vsl,x                 ; volume / pan slides : |rate| / 128 steps per tick
        beq     @pr
        ldy     #t_volf - t_volf
        jsr     slide_step
        beq     @pr
        clc
        adc     t_vol,x
        bpl     :+
        lda     #0
:       cmp     #32
        bcc     :+
        lda     #31
:       sta     t_vol,x
@pr:    lda     t_prs,x
        beq     @pl
        ldy     #1
        jsr     slide_step
        beq     @pl
        sta     p_t0
        lda     t_pan,x
        and     #$0F
        clc
        adc     p_t0
        jsr     nib
        sta     p_t0
        lda     t_pan,x
        and     #$F0
        ora     p_t0
        sta     t_pan,x
@pl:    lda     t_pls,x
        beq     @rts
        ldy     #2
        jsr     slide_step
        beq     @rts
        sta     p_t0
        lda     t_pan,x
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        clc
        adc     p_t0
        jsr     nib
        asl     a
        asl     a
        asl     a
        asl     a
        sta     p_t0
        lda     t_pan,x
        and     #$0F
        ora     p_t0
        sta     t_pan,x
@rts:   rts

; A = signed rate, Y = 0 volume / 1 pan right / 2 pan left.
; out : A = 0 (Z set), +1 or -1
slide_step:
        sta     p_t1
        cmp     #0
        bpl     :+
        eor     #$FF
        inc     a
:       sta     p_t0                    ; |rate|
        cpy     #1
        beq     @r
        bcs     @l
        clc
        adc     t_volf,x
        bpl     :+
        and     #$7F
        sta     t_volf,x
        bra     @step
:       sta     t_volf,x
        lda     #0
        rts
@r:     clc
        adc     t_prf,x
        bpl     :+
        and     #$7F
        sta     t_prf,x
        bra     @step
:       sta     t_prf,x
        lda     #0
        rts
@l:     clc
        adc     t_plf,x
        bpl     :+
        and     #$7F
        sta     t_plf,x
        bra     @step
:       sta     t_plf,x
        lda     #0
        rts
@step:  lda     p_t1
        bmi     :+
        lda     #1
        rts
:       lda     #$FF
        rts
; keep A (signed sum) inside 0-15
nib:    bpl     :+
        lda     #0
:       cmp     #16
        bcc     :+
        lda     #15
:       rts

; ---- percussion sequence : one unit per tick -----------------------------
perc:   lda     t_pcl,x
        sta     r0
        lda     t_pch,x
        sta     r0 + 1
@l:     lda     (r0)
        inc     r0
        bne     :+
        inc     r0 + 1
:       cmp     #$C0
        bcc     @unit
        cmp     #$F0
        bcs     @end
        and     #$F0
        sta     p_t0
        lda     (r0)
        inc     r0
        bne     :+
        inc     r0 + 1
:       ldy     p_t0
        cpy     #$C0
        bne     :+
        sta     t_env,x                 ; envelope
        phy
        jsr     @save
        jsr     env_start
        jsr     @load
        ply
        bra     @l
:       cpy     #$D0
        bne     :+
        sta     t_pan,x
        bra     @l
:       sta     t_wave,x                ; $E0 : waveform
        jsr     wave_dirty
        bra     @l
@unit:  and     #$1F
        ora     #$80
        sta     t_nz,x
@save:  lda     r0
        sta     t_pcl,x
        lda     r0 + 1
        sta     t_pch,x
        rts
@load:  lda     t_pcl,x
        sta     r0
        lda     t_pch,x
        sta     r0 + 1
        rts
@end:   lda     #ST_PERC | ST_SOUND | ST_KEY
        trb_x   t_st
        rts

; the channel of track X needs its waveform loaded
wave_dirty:
        phx
        cpx     #6
        bcc     :+
        txa
        sbc     #6
        tax
:       lda     #1
        sta     c_wd,x
        plx
        rts

; ---- commands : return with carry clear to go on, set when the track ended -
.macro ARG
        GETB
.endmacro
cmdtbl: .word   c_tb, c_oct, c_oct, c_oct, c_oct, c_oct, c_oct, c_oct     ; D0-D7
        .word   c_ou, c_od, c_tie, c_tempo, c_vol, c_pan, c_ratio, c_rvol ; D8-DF
        .word   c_nop, c_dals, c_segno, c_rep, c_rend, c_wave, c_env, c_fm ; E0-E7
        .word   c_fmd, c_fmc, c_pe, c_ped, c_det, c_swp, c_swt, c_jump     ; E8-EF
        .word   c_call, c_ret, c_trn, c_rtrn, c_trn, c_vsl, c_prs, c_pls   ; F0-F7
        .word   c_mode, c_nop, c_nop, c_nop, c_nop, c_nop, c_fade, c_end   ; F8-FF

c_tb:   ARG
        sta     t_tb,x
        clc
c_nop:  clc
        rts
c_oct:  lda     p_t2                    ; $D1-$D7
        and     #$07
        sta     t_oct,x
        clc
        rts
c_ou:   inc     t_oct,x
        clc
        rts
c_od:   dec     t_oct,x
        clc
        rts
c_tie:  lda     #ST_TIE
        tsb_x   t_st
        clc
        rts
c_tempo:ARG
        cmp     #35
        bcs     :+
        lda     #35
:       sta     p_tempo
        lda     #$11                    ; (bit 4 : a tempo has been given, the fixed
        tsb     p_tflag                 ; rates of systems 3-5 no longer apply)
        clc
        rts
c_vol:  ARG
        and     #$1F
        sta     t_vol,x
        stz     t_volf,x
        stz     t_vsl,x                 ; a new volume ends a volume slide
        clc
        rts
c_pan:  ARG
        sta     t_pan,x
        stz     t_prs,x
        stz     t_pls,x
        clc
        rts
c_ratio:ARG
        sta     t_ratio,x
        clc
        rts
c_rvol: ARG
        clc
        adc     t_vol,x
        bpl     :+
        lda     #0
:       cmp     #32
        bcc     :+
        lda     #31
:       sta     t_vol,x
        clc
        rts
c_segno:lda     si
        sta     t_sgl,x
        lda     si + 1
        sta     t_sgh,x
        clc
        rts
c_dals: lda     t_sgh,x
        beq     c_end                   ; no segno : stop
        sta     si + 1
        lda     t_sgl,x
        sta     si
        clc
        rts
c_end:  stz     t_st,x
        sec
        rts

; stack helpers : Y = index of the first free byte of the track's stack
stk_y:  lda     stkbase,x
        clc
        adc     t_sp,x
        tay
        rts
c_rep:  ARG
        cmp     #0
        bne     :+
        lda     #2
:       pha
        lda     t_sp,x
        clc
        adc     #3
        cmp     stksize,x
        beq     :+
        bcs     @full
:       jsr     stk_y
        lda     si
        sta     stk,y
        lda     si + 1
        sta     stk + 1,y
        pla
        sta     stk + 2,y
        lda     t_sp,x
        clc
        adc     #3
        sta     t_sp,x
        clc
        rts
@full:  pla
        clc
        rts
c_rend: lda     t_sp,x
        cmp     #3
        bcc     @rts
        jsr     stk_y
        lda     stk - 1,y
        dec     a
        sta     stk - 1,y
        beq     @pop
        lda     stk - 3,y
        sta     si
        lda     stk - 2,y
        sta     si + 1
        clc
        rts
@pop:   lda     t_sp,x
        sec
        sbc     #3
        sta     t_sp,x
@rts:   clc
        rts
c_jump: ARG
        pha
        ARG
        sta     si + 1
        pla
        sta     si
        clc
        rts
c_call: ARG
        sta     p_t0
        ARG
        sta     p_t1
        lda     t_sp,x
        clc
        adc     #2
        cmp     stksize,x
        beq     :+
        bcs     @rts
:       jsr     stk_y
        lda     si
        sta     stk,y
        lda     si + 1
        sta     stk + 1,y
        inc     t_sp,x
        inc     t_sp,x
        lda     p_t0
        sta     si
        lda     p_t1
        sta     si + 1
@rts:   clc
        rts
c_ret:  lda     t_sp,x
        cmp     #2
        bcs     @ok
        jmp     c_end
@ok:
        jsr     stk_y
        lda     stk - 2,y
        sta     si
        lda     stk - 1,y
        sta     si + 1
        dec     t_sp,x
        dec     t_sp,x
        clc
        rts
c_wave: ARG
        sta     t_wave,x
        jsr     wave_dirty
        clc
        rts
.macro STORE var
        ARG
        sta     var,x
        clc
        rts
.endmacro
c_env:  STORE   t_env
c_fm:   STORE   t_fm
c_fmd:  STORE   t_fmd
c_fmc:  STORE   t_fmc
c_pe:   STORE   t_pe
c_ped:  STORE   t_ped
c_det:  STORE   t_det
c_swp:  STORE   t_swp
c_swt:  STORE   t_swt
c_trn:  STORE   t_trn
c_vsl:  stz     t_volf,x
        STORE   t_vsl
c_prs:  stz     t_prf,x
        STORE   t_prs
c_pls:  stz     t_plf,x
        STORE   t_pls
c_mode: STORE   t_mode
c_rtrn: ARG
        clc
        adc     t_trn,x
        sta     t_trn,x
        clc
        rts
c_fade: ARG
        cmp     #0
        bpl     :+
        eor     #$FF
        inc     a
:       cpx     #6
        bcs     :+
        sta     p_fdsp
        stz     p_fdlv
        stz     p_fdfr
        clc
        rts
:       sta     s_fdsp                  ; in a sub track : the sub tracks fade
        stz     s_fdlv
        stz     s_fdfr
        clc
        rts

; ===========================================================================
; write the state of the six channels to the sound chip
; ===========================================================================
output: ldx     #5
@ch:    stx     p_ch
        txa
        clc
        adc     #6
        tay                             ; sub track first
        lda     t_st,y
        and     #ST_PLAY | ST_PAUSE
        cmp     #ST_PLAY
        beq     @own
        ldy     p_ch
        lda     t_st,y
        and     #ST_PLAY | ST_PAUSE
        cmp     #ST_PLAY
        beq     @own
        lda     c_own,x                 ; nobody : switch it off once
        bmi     @none
        lda     #$FF
        sta     c_own,x
        stx     PSG_SEL
        stz     PSG_CTL
@none:  jmp     @next
@own:   tya
        cmp     c_own,x
        beq     :+
        sta     c_own,x
        lda     #1
        sta     c_wd,x
:       stx     PSG_SEL
        lda     c_wd,x
        beq     @regs
        lda     t_mode,y
        bne     @regs                   ; noise / percussion : no waveform
        stz     c_wd,x
        lda     #$40
        sta     PSG_CTL
        stz     PSG_CTL
        phy
        lda     t_wave,y
        sta     si
        jsr     wave_in
        ply
@regs:  cpx     #4
        bcc     :+
        lda     t_nz,y
        sta     PSG_NOISE
:       jsr     period
        lda     r0
        sta     PSG_FL
        lda     r0 + 1
        and     #$0F
        sta     PSG_FH
        lda     t_pan,y
        sta     PSG_PAN
        lda     t_st,y
        and     #ST_SOUND | ST_MUTE
        cmp     #ST_SOUND
        bne     @off
        lda     t_eh,y
        lsr     a
        lsr     a                       ; envelope level 0-31
        clc
        adc     t_vol,y
        sec
        sbc     #31
        cpy     #6
        bcs     :+
        sec
        sbc     p_fdlv
        bra     :++
:       sbc     s_fdlv                  ; (carry is set)
:       cmp     #0
        beq     @off
        bmi     @off
        ora     #$80
        bra     :+
@off:   lda     #0
:       sta     PSG_CTL
@next:  ldx     p_ch
        dex
        bmi     :+
        jmp     @ch
:       rts

; r0 = period of track Y : note + detune + sweep + vibrato + pitch envelope
period: clc
        lda     t_nl,y
        adc     t_swl,y
        sta     r0
        lda     t_nh,y
        adc     t_swh,y
        sta     r0 + 1
        lda     t_det,y
        jsr     @add
        lda     t_fmp,y
        beq     @pe
        sta     p_t1
        lda     p_fm
        sta     si
        lda     p_fm + 1
        sta     si + 1
        lda     t_fm,y
        jsr     tblget
        bne     :+
        lda     #1                      ; end of the table : start again
        sta     t_fmp,y
        lda     (si)
:       jsr     fmscale
        clc
        lda     p_t0
        adc     r0
        sta     r0
        lda     p_t1
        adc     r0 + 1
        sta     r0 + 1
@pe:    lda     t_pep,y
        beq     @rts
        sta     p_t1
        lda     p_pe
        sta     si
        lda     p_pe + 1
        sta     si + 1
        lda     t_pe,y
        jsr     tblget
        bne     :+
        lda     t_pep,y                 ; end : stay on the last entry
        dec     a
        sta     t_pep,y
        beq     @rts
        phy
        tay
        dey
        lda     (si),y
        ply
:       jsr     @add
@rts:   rts
@add:   cmp     #0                      ; r0 += signed A
        bpl     :+
        dec     r0 + 1
:       clc
        adc     r0
        sta     r0
        bcc     :+
        inc     r0 + 1
:       rts

; A = vibrato value -> p_t0 / p_t1 = value * 2^(correction - octave)
; (correction 0 : the value as it is)
fmscale:
        sta     p_t0
        stz     p_t1
        cmp     #0
        bpl     :+
        dec     p_t1
:       lda     t_fmc,y
        beq     @rts
        sec
        sbc     t_oct,y
        beq     @rts
        bmi     @down
        phx
        tax
:       asl     p_t0
        rol     p_t1
        dex
        bne     :-
        plx
        rts
@down:  phx
        eor     #$FF
        inc     a
        tax
:       lda     p_t1
        asl     a                       ; arithmetic shift right
        ror     p_t1
        ror     p_t0
        dex
        bne     :-
        plx
@rts:   rts

; si = index table, A = table number, p_t1 = position (1 = first entry)
; out : A = entry, si = table, Z set on the end mark
tblget: phy
        asl     a
        tay
        lda     (si),y
        pha
        iny
        lda     (si),y
        sta     si + 1
        pla
        sta     si
        ldy     p_t1
        dey
        lda     (si),y
        ply
        cmp     #$80
        rts

; load waveform number (si low byte) into the selected channel
wave_in:
        phx
        lda     si
        cmp     #45
        bcs     @user
        stz     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        clc
        adc     #<psg_waves
        sta     si
        lda     si + 1
        adc     #>psg_waves
        sta     si + 1
        bra     @copy
@user:  sbc     #45
        stz     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        asl     a
        rol     si + 1
        clc
        adc     p_wav
        sta     si
        lda     si + 1
        adc     p_wav + 1
        sta     si + 1
@copy:  cly
:       lda     (si),y
        sta     PSG_WAV
        iny
        cpy     #32
        bne     :-
        plx
        rts
