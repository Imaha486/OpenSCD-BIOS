; BIOS behaviour probe.  Results are logged to $6000.. and compared between
; the original card and the replacement (black-box comparison).
.setcpu "huc6280"
.include "../src/defs.inc"
.include "bios.inc"

rp      = $10           ; result pointer
t0      = $12
t1      = $13
BUF     = $8000
BUF2    = $9000

.macro LOGR
        jsr     logregs
.endmacro
.macro CALL fn
        jsr     fn
        jsr     logregs
.endmacro
.macro R8 reg, val
        lda     #val
        sta     reg
.endmacro
.macro R16 reg, val
        lda     #<(val)
        sta     reg
        lda     #>(val)
        sta     reg+1
.endmacro
.macro REGS ax, bx, cx, dx
        R16     _ax, ax
        R16     _bx, bx
        R16     _cx, cx
        R16     _dx, dx
.endmacro
.macro LOGM addr, len
        lda     #<(addr)
        sta     t0
        lda     #>(addr)
        sta     t1
        ldx     #len
        jsr     logmem
.endmacro
.macro TAG n
        lda     #n
        jsr     logtag
.endmacro

.org $4000
start:  sei
        lda     #$00
        sta     rp
        lda     #$60
        sta     rp+1
        cli
; ------------------------------------------------------------- MA
        TAG     $01
        REGS    $00C8, $0007, 0, 0
        CALL    ma_mul8u
        REGS    $00FF, $00FF, 0, 0
        CALL    ma_mul8u
        REGS    $00F0, $0007, 0, 0
        CALL    ma_mul8s
        REGS    $0090, $0090, 0, 0
        CALL    ma_mul8s
        REGS    $1234, $5678, 0, 0
        CALL    ma_mul16u
        REGS    $FFFF, $FFFF, 0, 0
        CALL    ma_mul16u
        REGS    $FF00, $0123, 0, 0
        CALL    $E0ED
        REGS    $FFFF, $0007, 0, 0
        CALL    ma_div16u
        REGS    $1234, $0000, 0, 0
        CALL    ma_div16u
        REGS    $FF85, $0007, 0, 0
        CALL    ma_div16s
        REGS    $007B, $FFF9, 0, 0
        CALL    ma_div16s
        REGS    $FF85, $FFF9, 0, 0
        CALL    ma_div16s
        REGS    $00C8, $0007, 0, 0
        CALL    $E0F0
        REGS    $0000, 0, 0, 0
        CALL    ma_sqrt
        REGS    $0010, 0, 0, 0
        CALL    ma_sqrt
        REGS    $FFFF, 0, 0, 0
        CALL    ma_sqrt
        REGS    $1000, 0, 0, 0
        CALL    ma_sqrt
        REGS    $0063, 0, 0, 0
        CALL    ma_sqrt
        TAG     $02                     ; sin 0..99
        clx
:       phx
        txa
        jsr     ma_sin
        jsr     logac
        plx
        inx
        cpx     #100
        bne     :-
        TAG     $03                     ; cos
        clx
:       phx
        txa
        jsr     ma_cos
        jsr     logac
        plx
        inx
        cpx     #100
        bne     :-
        TAG     $04                     ; atan
        clx
:       phx
        txa
        jsr     ma_atni
        jsr     logac
        plx
        inx
        cpx     #72
        bne     :-
; ------------------------------------------------------------- EX
        TAG     $05
        clx
:       phx
        txa
        jsr     ex_binbcd
        jsr     logac
        plx
        inx
        cpx     #104
        bne     :-
        TAG     $06
        lda     #$00
        jsr     ex_bcdbin
        jsr     logac
        lda     #$99
        jsr     ex_bcdbin
        jsr     logac
        lda     #$47
        jsr     ex_bcdbin
        jsr     logac
        lda     #$1A
        jsr     ex_bcdbin
        jsr     logac
        lda     #$A1
        jsr     ex_bcdbin
        jsr     logac
        TAG     $07
        CALL    ex_getver
        CALL    ex_memopen
        TAG     $08
        lda     #0
        ldx     #$11
        ldy     #$A1
        jsr     ex_setvec
        lda     #4
        ldx     #$44
        ldy     #$A4
        jsr     ex_setvec
        lda     #5
        ldx     #$55
        ldy     #$A5
        jsr     ex_setvec
        LOGM    $2200, 12
        TAG     $09
        lda     #5
        jsr     ex_scrsiz
        LOGM    mwr_m, 1
        lda     #$0A
        jsr     ex_dotmod
        LOGM    mwr_m, 1
        lda     #0
        jsr     ex_dotmod
        lda     #1
        jsr     ex_scrsiz
        LOGM    mwr_m, 1
        lda     #2
        jsr     ex_imode
        LOGM    $20F3, 2
        jsr     ex_vmode
        LOGM    $20F3, 2
        jsr     ex_hmode
        LOGM    $20F3, 2
        jsr     ex_rcron
        LOGM    $20F3, 2
        jsr     ex_rcroff
        jsr     ex_spron
        LOGM    $20F3, 2
        jsr     ex_dspoff
        LOGM    $20F3, 2
        jsr     ex_dspon
        LOGM    $20F3, 2
        lda     #$10
        jsr     ex_dmamod
        LOGM    dcr_m, 1
        TAG     $0A
        lda     #1
        ldx     #40
        ldy     #28
        jsr     ex_scrmod
        jsr     logac
        LOGM    $2244, 3
        lda     #0
        ldx     #36
        ldy     #28
        jsr     ex_scrmod
        jsr     logac
        LOGM    $2244, 3
        lda     #0
        ldx     #32
        ldy     #31
        jsr     ex_scrmod
        jsr     logac
        lda     #2
        ldx     #32
        ldy     #28
        jsr     ex_scrmod
        jsr     logac
        lda     #0
        ldx     #32
        ldy     #28
        jsr     ex_scrmod
        jsr     logac
        LOGM    $2244, 3
        TAG     $0B                     ; sprites
        R16     sat_adr, $7F00
        jsr     ex_satclr
        LOGM    sprptr, 1
        R16     spryl, $0123
        R16     sprxl, $0045
        R16     sprnl, $0167
        R16     spral, $8189
        jsr     ex_sprput
        R16     spryl, $00AA
        jsr     ex_sprput
        LOGM    sprptr, 1
        lda     #$00
        ldx     #$7F
        jsr     ex_setred
        ldx     #16
:       lda     a:VDC_DL
        jsr     logbyte
        lda     a:VDC_DH
        jsr     logbyte
        dex
        bne     :-
        TAG     $0C                     ; palette
        ldx     #0
:       txa
        sta     BUF,x
        lda     #1
        sta     BUF+$100,x
        inx
        bne     :-
        R16     bgc_ptr, BUF
        R8      bgc_len, 2
        R16     sprc_ptr, BUF+$40
        R8      sprc_len, 1
        R8      color_cmd, 2
        jsr     ex_vsync
        jsr     ex_vsync
        LOGM    color_cmd, 1
        R16     bgc_ptr, BUF2
        R8      bgc_len, 3
        R16     sprc_ptr, BUF2+$80
        R8      sprc_len, 2
        R8      color_cmd, 1
        jsr     ex_vsync
        jsr     ex_vsync
        LOGM    BUF2, $60
        LOGM    BUF2+$80, $40
        LOGM    color_cmd, 7
; ------------------------------------------------------------- font
        TAG     $0D
        ldx     #0
@fl:    phx
        lda     fcodes,x
        sta     _al
        lda     fcodes+1,x
        sta     _ah
        lda     fcodes+2,x
        sta     _dh
        R16     _bx, BUF
        lda     #$EE
        ldy     #40
:       sta     BUF,y
        dey
        bpl     :-
        jsr     ex_getfnt
        jsr     logbyte
        LOGM    BUF, 34
        plx
        inx
        inx
        inx
        cpx     #(fcend-fcodes)
        bne     @fl
; ------------------------------------------------------------- CD info
        TAG     $10
        lda     #0
        jsr     cd_stat
        jsr     logbyte
        lda     #1
        jsr     cd_stat
        jsr     logbyte
        CALL    cd_contnts
        LOGM    tnomin, 5
        ldx     #0
@di:    phx
        lda     ditab,x
        sta     _al
        lda     ditab+1,x
        sta     _ah
        R16     _bx, BUF
        lda     #$EE
        sta     BUF
        sta     BUF+1
        sta     BUF+2
        sta     BUF+3
        jsr     cd_dinfo
        jsr     logbyte
        LOGM    BUF, 4
        plx
        inx
        inx
        cpx     #(diend-ditab)
        bne     @di
        TAG     $11                     ; cd_base
        LOGM    recbase0, 6
        REGS    $0201, $0003, $0001, 0
        CALL    cd_base
        LOGM    recbase0, 6
        REGS    $0200, $4010, $0002, 0
        CALL    cd_base
        LOGM    recbase0, 6
        REGS    $0003, $8000, $0003, 0
        CALL    cd_base
        LOGM    recbase0, 6
        REGS    $0002, $8000, $0000, 0
        CALL    cd_base
        LOGM    recbase0, 6
; ------------------------------------------------------------- CD read
        TAG     $12
        jsr     fillbuf
        REGS    $0001, BUF, $0000, $0140        ; rec 64, 1 record, local
        CALL    cd_read
        jsr     sumbuf
        jsr     fillbuf
        REGS    $0003, BUF, $0000, $0141        ; rec 65, 3 records
        CALL    cd_read
        jsr     sumbuf
        jsr     fillbuf
        REGS    $0123, BUF, $0000, $0042        ; bytes
        CALL    cd_read
        jsr     sumbuf
        jsr     fillbuf
        REGS    $0900, BUF, $0000, $0043        ; bytes, more than one record
        CALL    cd_read
        jsr     sumbuf
        jsr     fillbuf
        REGS    $0000, BUF, $0000, $0143        ; zero records
        CALL    cd_read
        jsr     sumbuf
        TAG     $13                     ; MPR mode
        jsr     fillbuf
        REGS    $0005, $0083, $0000, $0348      ; 5 records via MPR3 into bank $83/$84
        CALL    cd_read
        tma     #$08
        jsr     logbyte
        lda     #$83
        tam     #$10
        lda     #$84
        tam     #$20
        jsr     sumbuf2
        lda     #$82
        tam     #$10
        lda     #$83
        tam     #$20
        TAG     $14                     ; VRAM
        REGS    $0001, $2000, $0000, $FF46
        CALL    cd_read
        LOGM    vdtin_flg, 1
        jsr     sumvram
        REGS    $0101, $3000, $0000, $FE47
        CALL    cd_read
        jsr     sumvram3
        TAG     $15                     ; errors
.ifndef NOERR
        REGS    $0001, BUF, $FF00, $0100        ; beyond the disc
        CALL    cd_read
        LOGM    scsists, 2
.endif
; ------------------------------------------------------------- ADPCM
        TAG     $20
        jsr     ad_reset
        CALL    ad_stat
        ldx     #0
:       txa
        eor     #$5A
        sta     BUF,x
        inx
        bne     :-
        REGS    $0100, BUF, $0200, $0000
        CALL    ad_write
        jsr     fillbuf
        REGS    $0040, BUF, $0200, $0000
        CALL    ad_read
        LOGM    BUF, $44
        REGS    $0002, $1000, $0000, $0050      ; ad_trans rec 80 -> $1000
        CALL    ad_trans
        jsr     fillbuf
        REGS    $0020, BUF, $1000, $0000
        CALL    ad_read
        LOGM    BUF, $22
        REGS    $0010, BUF, $17F8, $0000
        CALL    ad_read
        LOGM    BUF, $10
        REGS    $0001, $0000, $0000, $FF52      ; append at current address
        CALL    ad_trans
        REGS    $0010, BUF, $2000, $0000
        CALL    ad_read
        LOGM    BUF, $10
        TAG     $21
        REGS    $4000, $1000, $0000, $0E00
        CALL    ad_play
        CALL    ad_stat
        CALL    ad_play
        jsr     ad_stop
        jsr     ex_vsync
        jsr     ex_vsync
        CALL    ad_stat
        REGS    $0100, $1000, $0000, $0E00
        CALL    ad_play
        ldx     #10
:       phx
        jsr     ex_vsync
        plx
        dex
        bne     :-
        CALL    ad_stat
; ------------------------------------------------------------- CD audio
        TAG     $30
        REGS    $0003, $8000, $0000, $C300      ; play track 3 to the end
        CALL    cd_play
        jsr     wait30
        jsr     subq
        CALL    cd_pause
        jsr     subq
        REGS    $0000, $C000, $0000, $C400      ; resume, same mode
        CALL    cd_play
        jsr     wait30
        jsr     subq
        REGS    $0003, $8100, $0000, $0000      ; search track 3, mode 1
        CALL    cd_search
        jsr     wait30
        jsr     subq
        REGS    $0003, $8200, $0000, $0000
        CALL    cd_search
        jsr     wait30
        jsr     subq
        REGS    $0003, $8300, $0000, $0000
        CALL    cd_search
        jsr     wait30
        jsr     subq
        REGS    $0003, $8000, $0000, $0000
        CALL    cd_search
        jsr     wait30
        jsr     subq
        REGS    $1000, $4005, $1500, $4100      ; 00:10:05 to 00:15:00 repeat
        CALL    cd_play
        jsr     wait30
        jsr     subq
        REGS    $0000, $0064, $0000, $C200      ; record 100 .. mode 2 (data area!)
        CALL    cd_play
        jsr     subq
        REGS    $0003, $8000, $0000, $C000      ; mute play
        CALL    cd_play
        jsr     subq
        CALL    cd_pause
        lda     #0
        jsr     cd_fade
; ------------------------------------------------------------- BRAM
        TAG     $40
        CALL    bm_free
        R16     _ax, badpw
        CALL    bm_format
        R16     _ax, goodpw
        CALL    bm_format
        CALL    bm_free
        jsr     bmraw
        ldx     #0
:       txa
        sta     BUF,x
        inx
        bne     :-
        REGS    name1, BUF, $0020, $0000
        CALL    bm_write
        CALL    bm_free
        jsr     bmraw
        REGS    name2, BUF+$40, $0005, $0003
        CALL    bm_write
        CALL    bm_free
        jsr     bmraw
        jsr     fillbuf
        REGS    name1, BUF, $0100, $0000
        CALL    bm_read
        LOGM    BUF, $24
        jsr     fillbuf
        REGS    name1, BUF, $0008, $0004
        CALL    bm_read
        LOGM    BUF, $0C
        jsr     fillbuf
        REGS    name3, BUF, $0008, $0000
        CALL    bm_read
        jsr     fillbuf
        REGS    $0001, BUF, 0, 0
        CALL    bm_files
        LOGM    BUF, $14
        jsr     fillbuf
        REGS    $0002, BUF, 0, 0
        CALL    bm_files
        LOGM    BUF, $14
        REGS    $0003, BUF, 0, 0
        CALL    bm_files
        ldx     #0
:       txa
        eor     #$FF
        sta     BUF,x
        inx
        bne     :-
        REGS    name1, BUF, $0030, $0000        ; grow file 1
        CALL    bm_write
        jsr     bmraw
        REGS    name1, BUF+$80, $0004, $0002    ; partial overwrite
        CALL    bm_write
        jsr     bmraw
        REGS    name2, 0, 0, 0
        CALL    bm_delete
        CALL    bm_delete
        CALL    bm_free
        jsr     bmraw
        REGS    name3, BUF, $0700, $0000        ; nearly fills
        CALL    bm_write
        CALL    bm_free
        REGS    name2, BUF, $0100, $0000        ; does not fit
        CALL    bm_write
        CALL    bm_free
        REGS    name3, 0, 0, 0
        CALL    bm_delete
        jsr     bmraw
        TAG     $FF
        tii     $6000, $3000, $1000     ; copy of the log in base RAM
done:   jsr     ex_vsync
        bra     done

; ---------------------------------------------------------------------------
fcodes: .byte   $9F,$88,0,  $9F,$88,1,  $40,$81,0,  $60,$82,0,  $A0,$82,1
        .byte   $72,$98,0,  $9F,$98,0,  $A4,$EA,0,  $41,$00,0,  $B1,$00,0
        .byte   $80,$80,0,  $FC,$81,1,  $40,$84,0,  $9E,$88,0,  $A0,$82,2
fcend:
ditab:  .byte   0,0, 1,0, 2,1, 2,2, 2,3, 2,4, 3,1, 3,2, 3,3, 3,4, 2,0, 4,1
diend:
badpw:  .byte   "!BM FORMAT?",0
goodpw: .byte   "!BM FORMAT!",0
name1:  .byte   $00,$00,"TESTFILE01"
name2:  .byte   $00,$00,"OTHERFILE2"
name3:  .byte   $00,$00,"BIGFILE003"

wait30: ldx     #30
:       phx
        jsr     ex_vsync
        plx
        dex
        bne     :-
        rts

subq:   R16     _bx, BUF
        jsr     cd_subq
        jsr     logbyte
        lda     BUF
        jsr     logbyte
        lda     BUF+1
        jsr     logbyte
        lda     BUF+2
        jmp     logbyte

; raw dump of the first 96 bytes of backup RAM
bmraw:  sei
        lda     #$80
        sta     $1807
        tma     #$10
        pha
        lda     #$F7
        tam     #$10
        ldx     #0
:       lda     $8000,x
        sta     $3E00,x
        inx
        cpx     #$70
        bne     :-
        pla
        tam     #$10
        lda     $1803
        cli
        LOGM    $3E00, $70
        rts

fillbuf:
        lda     #$EE
        sta     BUF
        tii     BUF, BUF+1, $1FFF
        rts
; 16 bit sum of BUF..BUF+$1FFF, plus first 2 and the bytes around the ends
sumbuf: stz     t0
        stz     t1
        R16     $14, BUF
        ldx     #$20
        cly
:       lda     ($14),y
        clc
        adc     t0
        sta     t0
        bcc     :+
        inc     t1
:       iny
        bne     :--
        inc     $15
        dex
        bne     :--
        lda     t0
        jsr     logbyte
        lda     t1
        jsr     logbyte
        LOGM    BUF, 4
        LOGM    BUF+$7FC, 8
        LOGM    BUF+$120, 8
        LOGM    BUF+$17FC, 8
        rts
sumbuf2:
        stz     t0
        stz     t1
        R16     $14, BUF
        ldx     #$40
        cly
:       lda     ($14),y
        clc
        adc     t0
        sta     t0
        bcc     :+
        inc     t1
:       iny
        bne     :--
        inc     $15
        dex
        bne     :--
        lda     t0
        jsr     logbyte
        lda     t1
        jsr     logbyte
        LOGM    BUF, 4
        LOGM    BUF+$1FFC, 8
        LOGM    BUF+$27FC, 8
        rts
sumvram:
        lda     #$00
        ldx     #$20
        jsr     ex_setred
        ldx     #8
:       lda     a:VDC_DL
        jsr     logbyte
        lda     a:VDC_DH
        jsr     logbyte
        dex
        bne     :-
        lda     #$FC
        ldx     #$23
        jsr     ex_setred
        ldx     #8
:       lda     a:VDC_DL
        jsr     logbyte
        lda     a:VDC_DH
        jsr     logbyte
        dex
        bne     :-
        rts
sumvram3:
        lda     #$00
        ldx     #$30
        jsr     ex_setred
        ldx     #4
:       lda     a:VDC_DL
        jsr     logbyte
        lda     a:VDC_DH
        jsr     logbyte
        dex
        bne     :-
        lda     #$7E
        ldx     #$30
        jsr     ex_setred
        ldx     #6
:       lda     a:VDC_DL
        jsr     logbyte
        lda     a:VDC_DH
        jsr     logbyte
        dex
        bne     :-
        rts

; ---------------------------------------------------------------------------
logtag: pha
        lda     #$7E
        jsr     logbyte
        pla
logbyte:
        sta     (rp)
        inc     rp
        bne     :+
        inc     rp+1
:       rts
logac:  php                             ; A + carry
        jsr     logbyte
        pla
        and     #$01
        bra     logbyte
logregs:
        php
        jsr     logbyte
        txa
        jsr     logbyte
        tya
        jsr     logbyte
        pla
        and     #$01
        jsr     logbyte
        phx
        clx
:       lda     $20F8,x
        jsr     logbyte
        inx
        cpx     #8
        bne     :-
        plx
        rts
logmem: cly
:       lda     (t0),y
        jsr     logbyte
        iny
        dex
        bne     :-
        rts
