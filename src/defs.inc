; ---------------------------------------------------------------------------
; OpenSCD BIOS - common definitions
; Written from public documentation (Hudson "Hu7 CD System BIOS Manual",
; HuC/PCEAS include files, emulator hardware documentation).
; ---------------------------------------------------------------------------

; ---- hardware -------------------------------------------------------------
VDC_AR      = $0000
VDC_DL      = $0002
VDC_DH      = $0003
VCE_CR      = $0400
VCE_AL      = $0402
VCE_AH      = $0403
VCE_DL      = $0404
VCE_DH      = $0405
PSG_SEL     = $0800
PSG_MVOL    = $0801
PSG_FLO     = $0802
PSG_FHI     = $0803
PSG_CTL     = $0804
PSG_PAN     = $0805
PSG_WAVE    = $0806
PSG_NOISE   = $0807
PSG_LFOF    = $0808
PSG_LFOC    = $0809
TMR_CNT     = $0C00
TMR_CTL     = $0C01
JOYPORT     = $1000
IRQ_MASK    = $1402
IRQ_STAT    = $1403
CD_STAT     = $1800      ; R: SCSI bus signals  W: select
CD_DATA     = $1801
CD_CTRL     = $1802      ; bit7 = ACK, bits 2-6 irq enables
CD_IRQ      = $1803      ; R: irq flags (also BRAM lock)
CD_RESET    = $1804
CD_PCML     = $1805
CD_PCMH     = $1806
CD_SUBC     = $1807      ; R: subcode  W: bit7 = BRAM unlock
CD_AUTO     = $1808      ; R: data with auto handshake  W: ADPCM addr low
AD_ADRL     = $1808
AD_ADRH     = $1809
AD_DATA     = $180A
AD_DMA      = $180B
AD_STATUS   = $180C
AD_CTRL     = $180D
AD_RATE     = $180E
CD_FADER    = $180F

PH_DATAIN   = $C8        ; BSY REQ IO
PH_CMD      = $D0        ; BSY REQ CD
PH_STATUS   = $D8        ; BSY REQ CD IO
PH_MSGIN    = $F8        ; BSY REQ MSG CD IO

; ---- zero page (physical $2000+) -----------------------------------------
time_sw     = $E6
main_sw     = $E7
psg_si      = $E8
psg_r0      = $EA
zx0         = $EC        ; _bp
zl0         = $EC
zh0         = $ED
zx1         = $EE        ; _si
zl1         = $EE
zh1         = $EF
zx2         = $F0        ; _di
zl2         = $F0
zh2         = $F1
cdi_b       = $F2
vdc_crl     = $F3
vdc_crh     = $F4
irq_vec     = $F5
vdc_sr      = $F6
vdc_reg     = $F7
_ax         = $F8
_al         = $F8
_ah         = $F9
_bx         = $FA
_bl         = $FA
_bh         = $FB
_cx         = $FC
_cl         = $FC
_ch         = $FD
_dx         = $FE
_dl         = $FE
_dh         = $FF

; ---- documented work RAM --------------------------------------------------
irq2_hook   = $2200
irq1_hook   = $2202
timer_hook  = $2204
nmi_hook    = $2206
vsync_hook  = $2208
hsync_hook  = $220A
bg_x1       = $220C
bg_x2       = $220E
bg_y1       = $2210
bg_y2       = $2212
sat_adr     = $2214
sprptr      = $2216
spryl       = $2217
spryh       = $2218
sprxl       = $2219
sprxh       = $221A
sprnl       = $221B
sprnh       = $221C
spral       = $221D
sprah       = $221E
color_cmd   = $221F
bgc_ptr     = $2220
bgc_len     = $2222
sprc_ptr    = $2223
sprc_len    = $2225
joykeyflg   = $2226
joyena      = $2227
joy         = $2228
joytrg      = $222D
joyold      = $2232
irq_cnt     = $2241
mwr_m       = $2242
dcr_m       = $2243
vce_m       = $2244
hdw_m       = $2245
vdw_m       = $2246
notrdyflg   = $2247
rndseed     = $2249
rndl        = $2249
rndh        = $224A
rndm        = $224B
scsi_cmd    = $224C      ; 10 bytes
scsi_rcv    = $2256      ; 10 bytes
param_sav   = $2260      ; 8 bytes
tnomin      = $226A
tnomax      = $226B
outmin      = $226C
outsec      = $226D
outfrm      = $226E
vdtin_flg   = $2272
recbase0    = $2274      ; H,M,L
recbase1    = $2277      ; H,M,L
scsists     = $227B
suberrc     = $227C
subcode     = $227E
reset_hook  = $2284
color_tia   = $2286      ; 8 bytes of RAM code: TIA src,dst,len / RTS
ramend      = $22D0

; ---- private work RAM (inside the BIOS reserved area) ---------------------
rd_mode     = $228E
rd_try      = $228F
rd_mprsv    = $2290
rd_bank     = $2291
rd_lba      = $2292      ; H,M,L
rd_secs     = $2295
rd_cnt      = $2296      ; 2 bytes (byte counted transfers)
tmo         = $2298      ; 3 bytes
cdplay_mode = $229C
tmp0        = $229B
rcv_cnt     = $22BF
scsi_flg    = $22C8
joy_wk      = $2280      ; scratch of EX_JOYSNS (runs inside the vsync interrupt)
adp_mode    = $22A5
cp_left     = $229D      ; 3 (L,M,H) : records AD_CPLAY still has to load
cp_lba      = $22A0      ; 3 (H,M,L) : where they start
cp_st       = $22A3      ; 0 off, 1 waiting for the buffer to run half empty, 2 loading,
                         ; 3 loading the last block, 4 wants to load but the drive was busy
gm_sav      = $2616      ; 4 : the program's banks at $6000-$DFFF while bios_remap is set
bios_remap  = $261A      ; the BIOS has its own banks mapped with interrupts enabled :
                         ; bit 0 EX_GETFNT, bit 1 PSG tick
psg_tflag   = $2615      ; PSG driver : bit 6 = a track may be active, $81 = new timer period
cp_n        = $22A4      ; records of the block that is being loaded, 0 = none (programs
                         ; look at this address before they use the drive themselves)
adp_size    = $22A6
adp_addr    = $22A8
adp_rate    = $22AA
bm_ptr      = $22AB      ; 2
bm_end      = $22AD      ; 2
bm_tmp      = $22AF      ; 4
bm_len      = $22B3      ; 2
mpr_sav     = $22B5      ; 8
joy_tmp     = $22BD
math_sgn    = $22BE
math_t      = $22C0      ; 8

BANK_BOOT   = 1
BANK_PSG    = 26
BANK_F16    = 2
BANK_F12    = 17
RAMBASE     = $80
