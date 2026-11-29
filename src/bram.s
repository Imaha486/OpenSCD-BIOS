; ===========================================================================
; Backup memory  (bank $F7, 2KB, unlocked through $1807 / locked by $1803)
;
;   header  +0 "HUBM"   +4 end address   +6 first free address   +8 reserved
;   entry   +0 size (16 + data)  +2 checksum  +4 name (12 bytes)  +16 data
;   a size of 0 terminates the list.  All addresses are based at $8000.
;   checksum + (sum of all bytes from +4 to the end of the entry) = 0
; ===========================================================================
BM_BASE = $8000
BM_SIZE = $0800

; A = byte at (zx0),y of backup RAM
bm_get: phx
        php
        sei
        tma     #$04
        tax
        lda     #$80
        sta     CD_SUBC
        lda     #$F7
        tam     #$04
        lda     zh0
        pha
        sec
        sbc     #$40
        sta     zh0
        lda     (zx0),y
        sta     bm_tmp+3
        pla
        sta     zh0
        txa
        tam     #$04
        plp
        plx
        lda     bm_tmp+3
        rts

; store A at (zx0),y of backup RAM
bm_put: phx
        php
        sei
        sta     bm_tmp+3
        tma     #$04
        tax
        lda     #$80
        sta     CD_SUBC
        lda     #$F7
        tam     #$04
        lda     zh0
        pha
        sec
        sbc     #$40
        sta     zh0
        lda     bm_tmp+3
        sta     (zx0),y
        pla
        sta     zh0
        txa
        tam     #$04
        plp
        plx
        lda     bm_tmp+3
        rts

bm_lock:
        pha
        lda     CD_IRQ
        pla
        rts

; point zx0 at the header
bm_hdr: stz     zl0
        lda     #>BM_BASE
        sta     zh0
        rts

; validate the header.  out: carry clear = ok, bm_end / bm_ptr loaded
bm_check:
        jsr     bm_hdr
        ldy     #3
:       jsr     bm_get
        cmp     @id,y
        bne     @bad
        dey
        bpl     :-
        ldy     #4
        jsr     bm_get
        sta     bm_end
        iny
        jsr     bm_get
        sta     bm_end+1
        iny
        jsr     bm_get
        sta     bm_ptr
        iny
        jsr     bm_get
        sta     bm_ptr+1
        ; $8010 <= free < end <= $A000
        lda     bm_ptr+1
        cmp     #>BM_BASE
        bcc     @bad
        bne     :+
        lda     bm_ptr
        cmp     #$10
        bcc     @bad
:       lda     bm_ptr
        cmp     bm_end
        lda     bm_ptr+1
        sbc     bm_end+1
        bcs     @bad
        lda     bm_end
        cmp     #$01
        lda     bm_end+1
        sbc     #$A0
        bcs     @bad
        clc
        rts
@bad:   sec
        rts
@id:    .byte   "HUBM"

; zx0 -> first entry
bm_first:
        lda     #$10
        sta     zl0
        lda     #>BM_BASE
        sta     zh0
        rts

; read the size of the entry at zx0 into bm_len.  Z set when it is the end
bm_size:
        ldy     #0
        jsr     bm_get
        sta     bm_len
        iny
        jsr     bm_get
        sta     bm_len+1
        ora     bm_len
        beq     @end
        ; reject nonsense : size < 16 or running past the free pointer
        lda     bm_len+1
        bne     :+
        lda     bm_len
        cmp     #$10
        bcc     @zero
:       clc
        lda     zl0
        adc     bm_len
        tax
        lda     zh0
        adc     bm_len+1
        bcs     @zero
        cpx     bm_ptr
        sbc     bm_ptr+1
        beq     :+
        bcs     @zero
:       lda     #1
        rts
@zero:  lda     #0
@end:   rts

; zx0 += bm_len
bm_next:
        clc
        lda     zl0
        adc     bm_len
        sta     zl0
        lda     zh0
        adc     bm_len+1
        sta     zh0
        rts

; look for the file named by (_ax).  carry clear = found (zx0, bm_len)
bm_find:
        jsr     bm_first
@l:     jsr     bm_size
        beq     @no
        ldy     #4
:       jsr     bm_get
        sta     bm_tmp+2
        phy
        tya
        sec
        sbc     #4
        tay
        lda     (_ax),y
        ply
        cmp     bm_tmp+2
        bne     @nx
        iny
        cpy     #16
        bcc     :-
        clc
        rts
@nx:    jsr     bm_next
        bra     @l
@no:    sec
        rts

; checksum of the entry at zx0 (size bm_len) -> bm_tmp+0/1 = -(sum)
bm_sum: lda     zl0
        pha
        lda     zh0
        pha
        stz     bm_tmp
        stz     bm_tmp+1
        sec
        lda     bm_len
        sbc     #4
        sta     zl1
        lda     bm_len+1
        sbc     #0
        sta     zh1
        clc
        lda     zl0
        adc     #4
        sta     zl0
        bcc     :+
        inc     zh0
:       ldy     #0
@l:     lda     zl1
        ora     zh1
        beq     @done
        jsr     bm_get
        clc
        adc     bm_tmp
        sta     bm_tmp
        bcc     :+
        inc     bm_tmp+1
:       inc     zl0
        bne     :+
        inc     zh0
:       lda     zl1
        bne     :+
        dec     zh1
:       dec     zl1
        bra     @l
@done:  sec
        lda     #0
        sbc     bm_tmp
        sta     bm_tmp
        lda     #0
        sbc     bm_tmp+1
        sta     bm_tmp+1
        pla
        sta     zh0
        pla
        sta     zl0
        rts

; write the checksum of the entry at zx0
bm_setsum:
        jsr     bm_sum
        ldy     #2
        lda     bm_tmp
        jsr     bm_put
        iny
        lda     bm_tmp+1
        jmp     bm_put

; store bm_ptr in the header and put a terminator there
bm_setfree:
        lda     zl0
        pha
        lda     zh0
        pha
        jsr     bm_hdr
        ldy     #6
        lda     bm_ptr
        jsr     bm_put
        iny
        lda     bm_ptr+1
        jsr     bm_put
        lda     bm_ptr
        sta     zl0
        lda     bm_ptr+1
        sta     zh0
        ldy     #0
        lda     #0
        jsr     bm_put
        iny
        jsr     bm_put
        pla
        sta     zh0
        pla
        sta     zl0
        rts

; bm_tmp+0/1 = bytes that can still be added (end - free - 2), 0 if none
bm_avail:
        sec
        lda     bm_end
        sbc     bm_ptr
        sta     bm_tmp
        lda     bm_end+1
        sbc     bm_ptr+1
        sta     bm_tmp+1
        lda     #2
bm_less:                                ; bm_tmp -= A, clamped at 0
        sta     bm_tmp+2
        sec
        lda     bm_tmp
        sbc     bm_tmp+2
        sta     bm_tmp
        lda     bm_tmp+1
        sbc     #0
        sta     bm_tmp+1
        bcs     :+
        stz     bm_tmp
        stz     bm_tmp+1
:       rts
; free bytes for the data of a new file
bm_room:
        jsr     bm_avail
        lda     #$10
        bra     bm_less

; ---------------------------------------------------------------------------
bm_format:
        ldy     #10
:       lda     (_ax),y
        cmp     @pw,y
        bne     @no
        dey
        bpl     :-
        jsr     bm_hdr
        ldy     #15
:       lda     @hd,y
        jsr     bm_put
        dey
        bpl     :-
        lda     #$10
        sta     bm_ptr
        lda     #>BM_BASE
        sta     bm_ptr+1
        jsr     bm_setfree
        jsr     bm_lock
        lda     #0
        rts
@no:    lda     #1
        rts
@pw:    .byte   "!BM FORMAT!"
@hd:    .byte   "HUBM"
        .word   BM_BASE+BM_SIZE, BM_BASE+$10
        .byte   0,0,0,0,0,0,0,0

bm_free:
        phy
        jsr     bm_check
        bcc     :+
        ply
        bra     bm_fmterr
:       jsr     bm_room
        lda     bm_tmp
        sta     _cl
        lda     bm_tmp+1
        sta     _ch
        ply
bm_ok:  jsr     bm_lock
        lda     #0
        rts
bm_fmterr:
        jsr     bm_lock
        lda     #$FF
        rts
bm_err1:
        jsr     bm_lock
        lda     #1
        rts

; _ax = name, _bx = buffer, _cx = length, _dx = offset  ->  _cx = bytes read
bm_read:
        jsr     bm_check
        bcs     bm_fmterr
        jsr     bm_find
        bcs     bm_err1
        jsr     bm_sum
        ldy     #2
        jsr     bm_get
        cmp     bm_tmp
        bne     @sum
        iny
        jsr     bm_get
        cmp     bm_tmp+1
        beq     @ok
@sum:   jsr     bm_lock
        lda     #2
        rts
@ok:    jsr     bm_clip                 ; zx1 = bytes available after the offset
        lda     _cl                     ; n = min(_cx, available)
        cmp     zl1
        lda     _ch
        sbc     zh1
        bcc     :+
        lda     zl1
        sta     _cl
        lda     zh1
        sta     _ch
:       jsr     bm_dataptr
        lda     _cl
        sta     zl1
        lda     _ch
        sta     zh1
        lda     _bl
        sta     zl2
        lda     _bh
        sta     zh2
        ldy     #0
@l:     lda     zl1
        ora     zh1
        beq     bm_ok
        jsr     bm_get
        sta     (zx2),y
        jsr     bm_step
        bra     @l

; zx1 = max(0, datalen - _dx)
bm_clip:
        sec
        lda     bm_len
        sbc     #$10
        sta     zl1
        lda     bm_len+1
        sbc     #0
        sta     zh1
        sec
        lda     zl1
        sbc     _dl
        sta     zl1
        lda     zh1
        sbc     _dh
        sta     zh1
        bcs     :+
        stz     zl1
        stz     zh1
:       rts

; zx0 = entry + 16 + _dx  (keeps the entry address in bm_tmp+4/5 ... on stack)
bm_dataptr:
        clc
        lda     zl0
        adc     #$10
        sta     zl0
        bcc     :+
        inc     zh0
:       clc
        lda     zl0
        adc     _dl
        sta     zl0
        lda     zh0
        adc     _dh
        sta     zh0
        rts

; advance zx0, zx2 and count down zx1
bm_step:
        inc     zl0
        bne     :+
        inc     zh0
:       inc     zl2
        bne     :+
        inc     zh2
:       lda     zl1
        bne     :+
        dec     zh1
:       dec     zl1
        rts

; _ax = name, _bx = data, _cx = length, _dx = offset
bm_write:
        jsr     bm_check
        bcc     :+
        jmp     bm_fmterr
:       clc                             ; math_t+0/1 = wanted data length
        lda     _cl
        adc     _dl
        sta     math_t
        lda     _ch
        adc     _dh
        sta     math_t+1
        bcc     :+
@full:  jmp     bm_err1
:       jsr     bm_find
        bcs     @new
        ; ---- existing file ----
        sec                             ; math_t+2/3 = current data length
        lda     bm_len
        sbc     #$10
        sta     math_t+2
        lda     bm_len+1
        sbc     #0
        sta     math_t+3
        lda     math_t+2                ; fits ?
        cmp     math_t
        lda     math_t+3
        sbc     math_t+1
        bcc     :+
        jmp     @store
:       sec                             ; grow by math_t+4/5
        lda     math_t
        sbc     math_t+2
        sta     math_t+4
        lda     math_t+1
        sbc     math_t+3
        sta     math_t+5
        jsr     bm_avail
        lda     bm_tmp
        cmp     math_t+4
        lda     bm_tmp+1
        sbc     math_t+5
        bcc     @full
        jsr     bm_open                 ; make the hole
        jsr     bm_newsize
        bra     @store
        ; ---- new file ----
@new:   jsr     bm_room
        lda     bm_tmp
        cmp     math_t
        lda     bm_tmp+1
        sbc     math_t+1
        bcc     @full
        lda     bm_ptr                  ; entry goes at the free pointer
        sta     zl0
        lda     bm_ptr+1
        sta     zh0
        stz     math_t+2
        stz     math_t+3
        ldy     #4
:       phy
        tya
        sec
        sbc     #4
        tay
        lda     (_ax),y
        ply
        jsr     bm_put
        iny
        cpy     #16
        bcc     :-
        clc                             ; new free pointer
        lda     bm_ptr
        adc     math_t
        sta     bm_ptr
        lda     bm_ptr+1
        adc     math_t+1
        sta     bm_ptr+1
        clc
        lda     bm_ptr
        adc     #$10
        sta     bm_ptr
        bcc     :+
        inc     bm_ptr+1
:       jsr     bm_setfree
        jsr     bm_newsize
        ; zero the part before the offset when the file did not have it
@store: lda     zl0
        pha
        lda     zh0
        pha
        ; clear [old length, offset)
        lda     math_t+2
        sta     zl1
        lda     math_t+3
        sta     zh1
        clc
        lda     zl0
        adc     #$10
        sta     zl0
        bcc     :+
        inc     zh0
:       clc
        lda     zl0
        adc     zl1
        sta     zl0
        lda     zh0
        adc     zh1
        sta     zh0
        ldy     #0
@z:     lda     zl1
        cmp     _dl
        lda     zh1
        sbc     _dh
        bcs     @copy
        lda     #0
        jsr     bm_put
        inc     zl0
        bne     :+
        inc     zh0
:       inc     zl1
        bne     @z
        inc     zh1
        bra     @z
@copy:  pla
        sta     zh0
        pla
        sta     zl0
        pha
        lda     zh0
        pha
        jsr     bm_dataptr
        lda     _cl
        sta     zl1
        lda     _ch
        sta     zh1
        lda     _bl
        sta     zl2
        lda     _bh
        sta     zh2
        ldy     #0
@c:     lda     zl1
        ora     zh1
        beq     @sum
        lda     (zx2),y
        jsr     bm_put
        jsr     bm_step
        bra     @c
@sum:   pla
        sta     zh0
        pla
        sta     zl0
        jsr     bm_size
        jsr     bm_setsum
        jmp     bm_ok

; write the size word (16 + math_t) of the entry at zx0
bm_newsize:
        clc
        lda     math_t
        adc     #$10
        ldy     #0
        jsr     bm_put
        lda     math_t+1
        adc     #0
        iny
        jmp     bm_put

; move everything behind the entry at zx0 (size bm_len) up by math_t+4/5
bm_open:
        lda     zl0
        pha
        lda     zh0
        pha
        jsr     bm_next                 ; zx0 = first byte to move
        lda     zl0
        sta     bm_tmp
        lda     zh0
        sta     bm_tmp+1
        clc                             ; source = old free + 1 (terminator high byte)
        lda     bm_ptr
        adc     #1
        sta     zl0
        lda     bm_ptr+1
        adc     #0
        sta     zh0
        clc
        lda     bm_ptr
        adc     math_t+4
        sta     bm_ptr
        lda     bm_ptr+1
        adc     math_t+5
        sta     bm_ptr+1
@l:     ldy     #0                      ; copy backwards
        jsr     bm_get
        pha
        clc
        lda     zl0
        adc     math_t+4
        sta     zl1
        lda     zh0
        adc     math_t+5
        sta     zh1
        lda     zl0
        ldx     zh0
        phx
        pha
        lda     zl1
        sta     zl0
        lda     zh1
        sta     zh0
        pla
        sta     zl1
        pla
        sta     zh1
        pla
        jsr     bm_put
        lda     zl1
        sta     zl0
        lda     zh1
        sta     zh0
        lda     zl0                     ; done when source == first byte
        cmp     bm_tmp
        bne     :+
        lda     zh0
        cmp     bm_tmp+1
        beq     @done
:       lda     zl0
        bne     :+
        dec     zh0
:       dec     zl0
        bra     @l
@done:  jsr     bm_hdr
        ldy     #6
        lda     bm_ptr
        jsr     bm_put
        iny
        lda     bm_ptr+1
        jsr     bm_put
        pla
        sta     zh0
        pla
        sta     zl0
        rts

; _ax = name
bm_delete:
        jsr     bm_check
        bcc     :+
        jmp     bm_fmterr
:       jsr     bm_find
        bcc     :+
        jmp     bm_err1
:       lda     zl0                     ; zx1 = source = next entry
        clc
        adc     bm_len
        sta     zl1
        lda     zh0
        adc     bm_len+1
        sta     zh1
        sec                             ; new free pointer
        lda     bm_ptr
        sbc     bm_len
        sta     bm_ptr
        lda     bm_ptr+1
        sbc     bm_len+1
        sta     bm_ptr+1
@l:     lda     zl0                     ; until dest reaches the new free pointer
        cmp     bm_ptr
        bne     :+
        lda     zh0
        cmp     bm_ptr+1
        beq     @done
:       jsr     @xchg
        ldy     #0
        jsr     bm_get
        pha
        jsr     @xchg
        pla
        jsr     bm_put
        inc     zl0
        bne     :+
        inc     zh0
:       inc     zl1
        bne     @l
        inc     zh1
        bra     @l
@done:  jsr     bm_setfree
        jmp     bm_ok
@xchg:  lda     zl0
        ldx     zl1
        stx     zl0
        sta     zl1
        lda     zh0
        ldx     zh1
        stx     zh0
        sta     zh1
        rts

; _al = file number (1..), _bx = 14 byte buffer (name + data length)
bm_files:
        jsr     bm_check
        bcc     :+
        jmp     bm_fmterr
:       jsr     bm_first
        stz     bm_tmp+2
@l:     jsr     bm_size
        beq     @no
        inc     bm_tmp+2
        lda     bm_tmp+2
        cmp     _al
        beq     @hit
        jsr     bm_next
        bra     @l
@hit:   ldy     #4
:       jsr     bm_get
        phy
        pha
        tya
        sec
        sbc     #4
        tay
        pla
        sta     (_bx),y
        ply
        iny
        cpy     #16
        bcc     :-
        ldy     #12
        sec
        lda     bm_len
        sbc     #$10
        sta     (_bx),y
        iny
        lda     bm_len+1
        sbc     #0
        sta     (_bx),y
        jmp     bm_ok
@no:    lda     bm_tmp+2
        sta     _al
        jmp     bm_err1
