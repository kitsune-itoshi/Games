; ============================================================================
; SOULS OF FIRE - Fixed Kernel (PRG Banks 14 & 15, $C000-$FFFF)
; Reset, NMI, MMC3 Scanline IRQ Split HUD, Banking, OAM/VRAM, Joypad, Helpers
; ============================================================================

DEFINE_RAM = 1
.include "constants.inc"
.include "ram.inc"

.import title_init, title_update, code_entry_init, code_entry_update
.import overworld_init, overworld_update
.import dungeon_init, dungeon_update
.import temple_init, temple_update, ending_init, ending_update
.import audio_init, audio_play_song, audio_play_sfx, audio_tick

.export reset, nmi, irq
.export wait_nmi, ppu_off, ppu_on, clear_nt, clear_all_nt, clear_oam, push_oam
.export set_prg0, set_prg1, set_chr_r0, set_chr_r1, set_chr_r2, set_chr_r3, set_chr_r4, set_chr_r5
.export load_palette, draw_str_ppu, draw_str_nt_xy, queue_str_xy, queue_tile_xy
.export draw_box_ppu, draw_kitsune_hud_ppu, update_kitsune_hud_vram
.export next_rng, ascii_to_tile, enter_state, read_joypad
.export mul16_table_lo, mul16_table_hi, row_nt_lo, row_nt_hi

; ============================================================================
; VECTORS ($FFFA-$FFFF)
; ============================================================================
.segment "VECTORS"
    .word nmi
    .word reset
    .word irq

; ============================================================================
; FIXED BANK 15 ($E000-$FFFF)
; ============================================================================
.segment "CODE"

reset:
    SEI
    CLD
    LDX #$40
    STX APU_FRAME           ; Disable APU frame IRQ
    LDX #$FF
    TXS                     ; Init stack pointer
    INX                     ; X = 0
    STX PPUCTRL             ; Disable NMI
    STX PPUMASK             ; Disable rendering
    STX DMC_FREQ            ; Disable DMC IRQ
    STX MMC3_IRQ_DIS        ; Disable MMC3 IRQ

    ; Wait 1st VBlank
@vb1:
    BIT PPUSTATUS
    BPL @vb1

    ; Clear Zero Page & RAM ($0000-$07FF)
    LDA #$00
    TAX
@clr_ram:
    STA $0000, X
    STA $0100, X
    STA $0300, X
    STA $0400, X
    STA $0500, X
    STA $0600, X
    STA $0700, X
    LDA #$FE
    STA oam_buf, X
    LDA #$00
    INX
    BNE @clr_ram

    ; Wait 2nd VBlank
@vb2:
    BIT PPUSTATUS
    BPL @vb2

    ; Initialize MMC3 defaults
    LDA #$00
    STA MMC3_MIRROR         ; Vertical mirroring
    LDA #$80
    STA MMC3_PRG_RAM        ; Enable WRAM

    ; Default HUD CHR banks
    LDA #CHR_BG_FONT
    STA hud_bg0_chr
    LDA #CHR_BG_KITSUNE
    STA hud_bg1_chr
    LDA #HUD_SPLIT_LINE
    STA irq_split_line

    ; Seed RNG
    LDA #$A7
    STA rng_lo
    LDA #$5C
    STA rng_hi

    ; Initialize Quest Progress defaults
    LDA #$00
    STA dungeons_cleared
    STA has_sword
    STA scrolls_total
    STA scrolls_mask_lo
    STA scrolls_mask_hi
    STA cur_dungeon
    LDA #6
    STA pl_max_hp
    STA pl_hp
    LDA #6
    STA pl_max_mp
    STA pl_mp

    ; Init Audio
    JSR audio_init

    ; Enable NMI (BG=$0000, SPR=$1000 for clean MMC3 A12 scanline clocking!)
    LDA #%10001000
    STA ppuctrl_shadow
    STA PPUCTRL
    LDA #%00011110
    STA ppumask_shadow

    ; Boot directly into Title Screen!
    LDA #STATE_TITLE
    JSR enter_state

    CLI

; ============================================================================
; MAIN GAME LOOP (60 FPS locked to NMI)
; ============================================================================
main_loop:
    JSR read_joypad
    JSR clear_oam

    ; Dispatch current game state in its respective PRG0 bank ($8000-$9FFF)
    LDA game_state
    CMP #STATE_TITLE
    BNE @chk_code
    LDA #PRG_TITLE
    JSR set_prg0
    JSR title_update
    JMP @frame_done

@chk_code:
    CMP #STATE_CODE_ENT
    BNE @chk_ow
    LDA #PRG_TITLE
    JSR set_prg0
    JSR code_entry_update
    JMP @frame_done

@chk_ow:
    CMP #STATE_OVERWORLD
    BNE @chk_dung
    LDA #PRG_OVERWORLD
    JSR set_prg0
    JSR overworld_update
    JMP @frame_done

@chk_dung:
    CMP #STATE_DUNGEON
    BNE @chk_temple
    LDA #PRG_DUNGEON
    JSR set_prg0
    JSR dungeon_update
    JMP @frame_done

@chk_temple:
    CMP #STATE_TEMPLE
    BNE @chk_ending
    LDA #PRG_TEMPLE
    JSR set_prg0
    JSR temple_update
    JMP @frame_done

@chk_ending:
    LDA #PRG_TEMPLE
    JSR set_prg0
    JSR ending_update

@frame_done:
    JSR wait_nmi
    JMP main_loop

; ============================================================================
; STATE TRANSITION HELPER
; A = new game_state
; ============================================================================
enter_state:
    STA game_state
    LDA #$00
    STA sub_state
    STA state_timer
    STA state_timer_hi
    STA irq_enable_flag
    STA MMC3_IRQ_DIS

    LDA game_state
    CMP #STATE_TITLE
    BNE @s1
    LDA #PRG_TITLE
    JSR set_prg0
    JMP title_init
@s1:
    CMP #STATE_CODE_ENT
    BNE @s2
    LDA #PRG_TITLE
    JSR set_prg0
    JMP code_entry_init
@s2:
    CMP #STATE_OVERWORLD
    BNE @s3
    LDA #PRG_OVERWORLD
    JSR set_prg0
    JMP overworld_init
@s3:
    CMP #STATE_DUNGEON
    BNE @s4
    LDA #PRG_DUNGEON
    JSR set_prg0
    JMP dungeon_init
@s4:
    CMP #STATE_TEMPLE
    BNE @s5
    LDA #PRG_TEMPLE
    JSR set_prg0
    JMP temple_init
@s5:
    LDA #PRG_TEMPLE
    JSR set_prg0
    JMP ending_init

; ============================================================================
; NMI HANDLER (VBlank: OAM DMA, VRAM Buffer, Palette, Scroll, MMC3 IRQ Arm, Audio)
; ============================================================================
nmi:
    PHA
    TXA
    PHA
    TYA
    PHA

    ; Increment frame counter
    INC frame_lo
    BNE @no_fhi
    INC frame_hi
@no_fhi:

    ; Always disable MMC3 IRQ during VBlank
    STA MMC3_IRQ_DIS

    ; Only touch PPU if main thread finished preparing frame
    LDA nmi_ready
    BNE @do_ppu
    JMP @skip_ppu
@do_ppu:

    ; 1. OAM DMA ($0200 -> PPU OAM)
    LDA #$00
    STA OAMADDR
    LDA #>oam_buf
    STA OAMDMA

    ; 2. Flush VRAM buffer if pending
    LDA vram_len
    BEQ @no_vram
    LDX #$00
@vram_loop:
    LDA vram_buf, X
    BEQ @vram_done          ; 0 = terminator
    STA PPUADDR
    INX
    LDA vram_buf, X
    STA PPUADDR
    INX
    LDA vram_buf, X         ; length
    TAY
    INX
@vram_copy:
    LDA vram_buf, X
    STA PPUDATA
    INX
    DEY
    BNE @vram_copy
    JMP @vram_loop
@vram_done:
    LDA #$00
    STA vram_len
    STA vram_buf
@no_vram:

    ; 3. Upload Palette if dirty
    LDA pal_dirty
    BEQ @no_pal
    BIT PPUSTATUS
    LDA #$3F
    STA PPUADDR
    LDA #$00
    STA PPUADDR
    LDX #$00
@pal_loop:
    LDA pal_buf, X
    STA PPUDATA
    INX
    CPX #32
    BNE @pal_loop
    LDA #$00
    STA pal_dirty
@no_pal:

    ; 4. Restore upper-screen BG CHR banks (R0 & R1) for start of frame!
    LDA #MMC3_R0_BG0
    STA MMC3_BANK_SEL
    LDA bg0_chr_bank
    STA MMC3_BANK_DATA
    LDA #MMC3_R1_BG1
    STA MMC3_BANK_SEL
    LDA bg1_chr_bank
    STA MMC3_BANK_DATA

    ; 5. Set PPUCTRL, PPUMASK, and Scroll
    BIT PPUSTATUS
    LDA scroll_x
    STA PPUSCROLL
    LDA scroll_y
    STA PPUSCROLL
    LDA ppuctrl_shadow
    ORA scroll_nt
    STA PPUCTRL
    LDA ppumask_shadow
    STA PPUMASK

    ; 6. Arm MMC3 Scanline IRQ if split HUD is enabled
    LDA irq_enable_flag
    BEQ @no_irq_arm
    LDA irq_split_line
    STA MMC3_IRQ_LATCH
    STA MMC3_IRQ_RELOAD
    STA MMC3_IRQ_EN
@no_irq_arm:

    LDA #$00
    STA nmi_ready

@skip_ppu:
    ; 7. Tick 2A03 Audio Driver safely (saves/restores PRG1 bank & MMC3 select)
    JSR audio_tick

    ; Restore MMC3 bank select register shadow for main-thread safety
    LDA mmc3_sel_shadow
    STA MMC3_BANK_SEL

    PLA
    TAY
    PLA
    TAX
    PLA
    RTI

; ============================================================================
; MMC3 SCANLINE IRQ HANDLER (Mid-Frame Bank Switch for Bottom-Right Kitsune HUD!)
; Fires cleanly at scanline 184 (rows 23..29 = 56px static HUD bar)
; ============================================================================
irq:
    PHA
    TXA
    PHA

    ; Acknowledge & disable further IRQs this frame immediately
    STA MMC3_IRQ_DIS

    ; Short delay into HBlank so CHR switch happens cleanly between scanlines
    LDX #10
@hblank_wait:
    DEX
    BNE @hblank_wait

    ; Switch BG Pattern Tables R0 -> Font/UI, R1 -> Kitsune Silver-Armor Skeleton!
    LDA #MMC3_R0_BG0
    STA MMC3_BANK_SEL
    LDA hud_bg0_chr
    STA MMC3_BANK_DATA

    LDA #MMC3_R1_BG1
    STA MMC3_BANK_SEL
    LDA hud_bg1_chr
    STA MMC3_BANK_DATA

    ; Restore MMC3 bank select shadow
    LDA mmc3_sel_shadow
    STA MMC3_BANK_SEL

    PLA
    TAX
    PLA
    RTI

; ============================================================================
; WAIT FOR NMI / PPU ON-OFF HELPERS
; ============================================================================
wait_nmi:
    LDA #$01
    STA nmi_ready
@wloop:
    LDA nmi_ready
    BNE @wloop
    RTS

ppu_off:
    LDA #$00
    STA irq_enable_flag
    STA MMC3_IRQ_DIS
    STA ppumask_shadow
    JSR wait_nmi
    LDA #$00
    STA PPUMASK
    RTS

ppu_on:
    LDA #%00011110
    STA ppumask_shadow
    JSR wait_nmi
    RTS

; ============================================================================
; MMC3 SAFE BANK SWITCHING HELPERS
; ============================================================================
set_prg0:
    STA prg0_bank
    LDA #MMC3_R6_PRG0
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA prg0_bank
    STA MMC3_BANK_DATA
    RTS

set_prg1:
    STA prg1_bank
    LDA #MMC3_R7_PRG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA prg1_bank
    STA MMC3_BANK_DATA
    RTS

set_chr_r0:
    STA bg0_chr_bank
    LDA #MMC3_R0_BG0
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA bg0_chr_bank
    STA MMC3_BANK_DATA
    RTS

set_chr_r1:
    STA bg1_chr_bank
    LDA #MMC3_R1_BG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA bg1_chr_bank
    STA MMC3_BANK_DATA
    RTS

set_chr_r2:
    PHA
    LDA #MMC3_R2_SP0
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    PLA
    STA MMC3_BANK_DATA
    RTS

set_chr_r3:
    PHA
    LDA #MMC3_R3_SP1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    PLA
    STA MMC3_BANK_DATA
    RTS

set_chr_r4:
    PHA
    LDA #MMC3_R4_SP2
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    PLA
    STA MMC3_BANK_DATA
    RTS

set_chr_r5:
    PHA
    LDA #MMC3_R5_SP3
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    PLA
    STA MMC3_BANK_DATA
    RTS

; ============================================================================
; CONTROLLER READER (Standard NES $4016 strobe)
; ============================================================================
read_joypad:
    LDA joy_curr
    STA joy_prev
    LDA #$01
    STA JOY1
    LDA #$00
    STA JOY1
    LDX #$08
@jloop:
    LDA JOY1
    LSR A
    ROL joy_curr
    DEX
    BNE @jloop
    LDA joy_prev
    EOR #$FF
    AND joy_curr
    STA joy_press
    LDA joy_curr
    EOR #$FF
    AND joy_prev
    STA joy_rel
    RTS

; ============================================================================
; OAM SPRITE HELPERS
; ============================================================================
clear_oam:
    LDA #$00
    STA oam_ptr
    LDA #$FE
    LDX #$00
@cl:
    STA oam_buf, X
    INX
    INX
    INX
    INX
    BNE @cl
    RTS

; push_oam: tmp0=X, tmp1=Y, tmp2=Tile, tmp3=Attr
push_oam:
    LDX oam_ptr
    CPX #$FC
    BCS @full
    LDA tmp1
    STA oam_buf, X
    INX
    LDA tmp2
    STA oam_buf, X
    INX
    LDA tmp3
    STA oam_buf, X
    INX
    LDA tmp0
    STA oam_buf, X
    INX
    STX oam_ptr
@full:
    RTS

; ============================================================================
; PPU NAMETABLE & PALETTE HELPERS (Call while PPU is OFF!)
; ============================================================================
clear_nt:
    BIT PPUSTATUS
    LDA #$20
    STA PPUADDR
    LDA #$00
    STA PPUADDR
    LDY #$04
    LDX #$00
    LDA #$00
@lp:
    STA PPUDATA
    INX
    BNE @lp
    DEY
    BNE @lp
    RTS

clear_all_nt:
    BIT PPUSTATUS
    LDA #$20
    STA PPUADDR
    LDA #$00
    STA PPUADDR
    LDY #$08
    LDX #$00
    LDA #$00
@lp:
    STA PPUDATA
    INX
    BNE @lp
    DEY
    BNE @lp
    RTS

; load_palette: ptr0 points to 32-byte palette table
load_palette:
    LDY #$00
@lp:
    LDA (ptr0), Y
    STA pal_buf, Y
    INY
    CPY #32
    BNE @lp
    LDA #$01
    STA pal_dirty
    RTS

; draw_str_ppu: PPU must be OFF, PPUADDR already set, ptr0 = null-terminated ASCII
draw_str_ppu:
    LDY #$00
@lp:
    LDA (ptr0), Y
    BEQ @done
    SEC
    SBC #$20
    TAX
    LDA ascii_to_tile, X
    STA PPUDATA
    INY
    BNE @lp
@done:
    RTS

; draw_str_nt_xy: PPU OFF, X = col (0..31), Y = row (0..29), ptr0 = ASCII string
draw_str_nt_xy:
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    TXA
    CLC
    ADC row_nt_lo, Y
    STA PPUADDR
    JMP draw_str_ppu

; queue_tile_xy: Safe during rendering! X=col, Y=row, A=tile ID
queue_tile_xy:
    STA tmp7
    LDX vram_len
    CPX #150
    BCS @skip
    LDA row_nt_hi, Y
    STA vram_buf, X
    INX
    LDA tmp6                ; caller puts col in tmp6? Better: save X before clobber!
@skip:
    RTS

; queue_str_xy: Safe during rendering! tmp0=col, tmp1=row, ptr0=null-terminated ASCII
queue_str_xy:
    ; Measure length first (max 32)
    LDY #$00
@cnt:
    LDA (ptr0), Y
    BEQ @gotlen
    INY
    CPY #32
    BNE @cnt
@gotlen:
    STY tmp2                ; string length
    TYA
    BEQ @done
    CLC
    ADC vram_len
    ADC #$04
    CMP #156
    BCS @done               ; buffer full this frame

    LDX vram_len
    LDY tmp1                ; row
    LDA row_nt_hi, Y
    STA vram_buf, X
    INX
    LDA row_nt_lo, Y
    CLC
    ADC tmp0                ; col
    STA vram_buf, X
    INX
    LDA tmp2                ; len
    STA vram_buf, X
    INX

    LDY #$00
@cp:
    LDA (ptr0), Y
    SEC
    SBC #$20
    STX tmp3
    TAX
    LDA ascii_to_tile, X
    LDX tmp3
    STA vram_buf, X
    INX
    INY
    CPY tmp2
    BNE @cp

    LDA #$00
    STA vram_buf, X
    STX vram_len
@done:
    RTS

; draw_box_ppu: PPU OFF, tmp0=x, tmp1=y, tmp2=w, tmp3=h (uses frame tiles $01..$09)
draw_box_ppu:
    LDY tmp1
    LDA #$00
    STA tmp4                ; row idx 0..h-1
@row_lp:
    BIT PPUSTATUS
    LDY tmp1
    TYA
    CLC
    ADC tmp4
    TAY
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC tmp0
    STA PPUADDR

    ; Choose left/mid/right tile for top, middle, or bottom row
    LDA tmp4
    BEQ @is_top
    CLC
    ADC #$01
    CMP tmp3
    BEQ @is_bot
    ; middle
    LDA #$04
    STA tmp5
    LDA #$05
    STA tmp6
    LDA #$06
    STA tmp7
    JMP @draw_cols
@is_top:
    LDA #$01
    STA tmp5
    LDA #$02
    STA tmp6
    LDA #$03
    STA tmp7
    JMP @draw_cols
@is_bot:
    LDA #$07
    STA tmp5
    LDA #$08
    STA tmp6
    LDA #$09
    STA tmp7
@draw_cols:
    LDA tmp5
    STA PPUDATA
    LDX tmp2
    DEX
    DEX
    BEQ @right_edge
    LDA tmp6
@mid_lp:
    STA PPUDATA
    DEX
    BNE @mid_lp
@right_edge:
    LDA tmp7
    STA PPUDATA

    INC tmp4
    LDA tmp4
    CMP tmp3
    BNE @row_lp
    RTS

; ============================================================================
; BOTTOM HUD & KITSUNE SILVER-ARMOR SKELETON RENDERER (Rows 23..29!)
; Bottom-right corner (cols 26..29, rows 24..28) = 4x5 Kitsune Skeleton!
; ============================================================================
draw_kitsune_hud_ppu:
    ; Draw full bottom HUD border box (x=0, y=23, w=32, h=7)
    LDA #$00
    STA tmp0
    LDA #23
    STA tmp1
    LDA #32
    STA tmp2
    LDA #7
    STA tmp3
    JSR draw_box_ppu

    ; Set bottom HUD attributes ($23E8-$23FF):
    ; Left 24 cols = Palette 0 (Gold/White HUD text & red/orange icons)
    ; Right 8 cols (Kitsune corner!) = Palette 2 (Gleaming Silver Armor & Bone!)
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$E8
    STA PPUADDR
    LDX #$00
@attr_lp:
    LDA hud_attr_bytes, X
    STA PPUDATA
    INX
    CPX #24
    BNE @attr_lp

    ; Draw Kitsune's 4x5 Skeleton portrait in bottom-right corner (cols 26..29, rows 24..28)!
    ; Base tile = $80 + dungeons_cleared * 20
    LDA dungeons_cleared
    CMP #6
    BCC @ok_st
    LDA #5
@ok_st:
    TAX
    LDA kitsune_stage_tile, X
    STA tmp2                ; current tile ID ($80..$F7)

    LDA #24
    STA tmp1                ; row 24..28
    LDA #5
    STA tmp3                ; 5 rows
@krow:
    BIT PPUSTATUS
    LDY tmp1
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #26
    STA PPUADDR
    LDX #4
@kcol:
    LDA tmp2
    STA PPUDATA
    INC tmp2
    DEX
    BNE @kcol
    INC tmp1
    DEC tmp3
    BNE @krow
    RTS

; Live VRAM update of HUD HP / MP / Scrolls / Sword / Armor during gameplay!
update_kitsune_hud_vram:
    ; Check room in VRAM buffer
    LDA vram_len
    CMP #96
    BCC @ok
    RTS
@ok:
    ; Row 24, col 2: "HP:" + 6 heart tiles + " SWD:" + icon + " " + scroll + 2 digits = 19 bytes!
    LDX vram_len
    LDA row_nt_hi + 24
    STA vram_buf, X
    INX
    LDA row_nt_lo + 24
    CLC
    ADC #2
    STA vram_buf, X
    INX
    LDA #19
    STA vram_buf, X
    INX

    LDA #$28                ; 'H'
    STA vram_buf, X
    INX
    LDA #$30                ; 'P'
    STA vram_buf, X
    INX
    LDA #$1A                ; ':'
    STA vram_buf, X
    INX
    LDY #$00
@hp_lp:
    TYA
    CMP pl_hp
    BCC @hp_full
    LDA #$0B                ; empty heart
    JMP @hp_st
@hp_full:
    LDA #$0A                ; full heart
@hp_st:
    STA vram_buf, X
    INX
    INY
    CPY #6
    BNE @hp_lp

    LDA #$20                ; space
    STA vram_buf, X
    INX
    LDA #$33                ; 'S'
    STA vram_buf, X
    INX
    LDA #$37                ; 'W'
    STA vram_buf, X
    INX
    LDA #$24                ; 'D'
    STA vram_buf, X
    INX
    LDA #$1A                ; ':'
    STA vram_buf, X
    INX
    LDA has_sword
    BEQ @no_swd
    LDA #$0E                ; sword icon!
    JMP @st_swd
@no_swd:
    LDA #$3B                ; '-'
@st_swd:
    STA vram_buf, X
    INX
    LDA #$20
    STA vram_buf, X
    INX
    LDA #$0F                ; scroll icon
    STA vram_buf, X
    INX
    LDA scrolls_total
    CMP #10
    BCC @sc_one
    LDA #$11                ; '1'
    STA vram_buf, X
    INX
    LDA #$10                ; '0'
    STA vram_buf, X
    INX
    JMP @row26_hud
@sc_one:
    LDA #$10                ; '0'
    STA vram_buf, X
    INX
    LDA scrolls_total
    CLC
    ADC #$10
    STA vram_buf, X
    INX
@row26_hud:

    ; Row 26, col 2: "MP:" + 6 fire pips + " ARM:" + armor count + "/5"
    LDA row_nt_hi + 26
    STA vram_buf, X
    INX
    LDA row_nt_lo + 26
    CLC
    ADC #2
    STA vram_buf, X
    INX
    LDA #19
    STA vram_buf, X
    INX

    LDA #$2D                ; 'M'
    STA vram_buf, X
    INX
    LDA #$30                ; 'P'
    STA vram_buf, X
    INX
    LDA #$1A                ; ':'
    STA vram_buf, X
    INX
    LDY #$00
@mp_lp:
    TYA
    CMP pl_mp
    BCC @mp_full
    LDA #$0D                ; empty fire pip
    JMP @mp_st
@mp_full:
    LDA #$0C                ; full fire pip
@mp_st:
    STA vram_buf, X
    INX
    INY
    CPY #6
    BNE @mp_lp

    LDA #$20
    STA vram_buf, X
    INX
    LDA #$4A                ; Gold armor icon
    STA vram_buf, X
    INX
    LDA #$21                ; 'A'
    STA vram_buf, X
    INX
    LDA #$32                ; 'R'
    STA vram_buf, X
    INX
    LDA #$2D                ; 'M'
    STA vram_buf, X
    INX
    LDA #$1A                ; ':'
    STA vram_buf, X
    INX
    LDA dungeons_cleared
    CLC
    ADC #$10
    STA vram_buf, X
    INX
    LDA #$3C                ; '/'
    STA vram_buf, X
    INX
    LDA #$15                ; '5'
    STA vram_buf, X
    INX
    LDA #$4B                ; Silver armor icon
    STA vram_buf, X
    INX

    LDA #$00
    STA vram_buf, X
    STX vram_len
    RTS

; ============================================================================
; 16-BIT GALOIS LFSR RNG
; ============================================================================
next_rng:
    LDA rng_lo
    LSR A
    ROR rng_hi
    BCC @no_xor
    EOR #$B4
@no_xor:
    STA rng_lo
    EOR rng_hi
    RTS

; ============================================================================
; COMMON LOOKUP TABLES
; ============================================================================
kitsune_stage_tile:
    .byte $80, $94, $A8, $BC, $D0, $E4

; Attribute bytes for bottom HUD rows 23..29 ($23E8-$23FF)
; Columns 0..23 -> pal 0 ($00), Columns 24..31 -> pal 2 ($AA)
hud_attr_bytes:
    .byte $00,$00,$00,$00,$00,$00,$AA,$AA
    .byte $00,$00,$00,$00,$00,$00,$AA,$AA
    .byte $00,$00,$00,$00,$00,$00,$AA,$AA

; Nametable row start addresses (row 0..29 -> $2000 + row*32)
row_nt_lo:
    .byte $00,$20,$40,$60,$80,$A0,$C0,$E0
    .byte $00,$20,$40,$60,$80,$A0,$C0,$E0
    .byte $00,$20,$40,$60,$80,$A0,$C0,$E0
    .byte $00,$20,$40,$60,$80,$A0
row_nt_hi:
    .byte $20,$20,$20,$20,$20,$20,$20,$20
    .byte $21,$21,$21,$21,$21,$21,$21,$21
    .byte $22,$22,$22,$22,$22,$22,$22,$22
    .byte $23,$23,$23,$23,$23,$23

mul16_table_lo:
    .byte $00,$10,$20,$30,$40,$50,$60,$70,$80,$90,$A0,$B0,$C0,$D0,$E0,$F0
mul16_table_hi:
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; ASCII ($20..$5F) -> CHR_BG_FONT Tile IDs
; Note: '^' ($5E) maps to copyright (c) symbol $1F!
ascii_to_tile:
    ; $20..$2F: space ! " # $ % & ' ( ) * + , - . /
    .byte $20,$1C,$20,$20,$20,$20,$20,$3E,$20,$20,$4C,$1E,$3F,$3B,$1B,$3C
    ; $30..$3F: 0 1 2 3 4 5 6 7 8 9 : ; < = > ?
    .byte $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1A,$20,$3B,$3D,$1D
    ; $40..$4F: @ A B C D E F G H I J K L M N O
    .byte $1F,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F
    ; $50..$5F: P Q R S T U V W X Y Z [ \ ] ^ _
    .byte $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3A,$20,$20,$20,$1F,$20
