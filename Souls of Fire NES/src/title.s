; ============================================================================
; SOULS OF FIRE - Title Screen & Code Entry Screen (PRG BANK 0, $8000-$9FFF)
; Author: Alexander VonFox (2026)
; ============================================================================

.include "constants.inc"
.include "ram.inc"

.import wait_nmi, ppu_off, ppu_on, clear_nt, push_oam, load_palette
.import set_chr_r0, set_chr_r1, set_chr_r2, set_chr_r3, set_chr_r4, set_chr_r5
.import draw_str_nt_xy, queue_str_xy, draw_box_ppu, enter_state
.import audio_play_song, audio_play_sfx, row_nt_lo, row_nt_hi, ascii_to_tile

.export title_init, title_update, code_entry_init, code_entry_update

.segment "BANK0"

.include "title_art.inc"

; ============================================================================
; TITLE SCREEN INITIALIZATION
; ============================================================================
title_init:
    JSR ppu_off
    JSR clear_nt

    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA irq_enable_flag
    STA sub_state           ; 0=sky, 1=sword falling, 2=splitting+logo, 3=idle
    STA state_timer
    STA state_timer_hi
    STA title_split_step
    STA title_reveal_row
    STA title_flash
    STA title_menu_sel
    LDA #$04
    STA title_sword_y       ; Start sword near top of starry sky

    ; Setup Title CHR banks
    LDA #CHR_BG_TITLE0
    JSR set_chr_r0
    LDA #CHR_BG_TITLE1
    JSR set_chr_r1
    LDA #CHR_SP_TITLE_SW
    JSR set_chr_r2
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r3
    LDA #CHR_SP_TITLE_SW
    JSR set_chr_r4
    LDA #CHR_SP_TITLE_SW
    JSR set_chr_r5

    ; Load Title Screen Palette
    LDA #<title_palette
    STA ptr0
    LDA #>title_palette
    STA ptr0+1
    JSR load_palette

    ; Draw sparkling night sky stars in BG (rows 0..19)
    LDX #$00
@star_lp:
    LDA title_star_row, X
    CMP #$FF
    BEQ @stars_done
    TAY
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC title_star_col, X
    STA PPUADDR
    LDA title_star_tile, X
    STA PPUDATA
    INX
    JMP @star_lp
@stars_done:

    ; Draw lush grassy field across rows 22..23!
    BIT PPUSTATUS
    LDA row_nt_hi + 22
    STA PPUADDR
    LDA row_nt_lo + 22
    STA PPUADDR
    LDX #$00
@gr1:
    TXA
    AND #$01
    CLC
    ADC #$60                ; Grass top blade tiles $60/$61
    STA PPUDATA
    INX
    CPX #32
    BNE @gr1

    LDX #$00
@gr2:
    TXA
    AND #$01
    CLC
    ADC #$62                ; Grass meadow fill $62/$63
    STA PPUDATA
    INX
    CPX #32
    BNE @gr2

    ; Write Title Screen Attribute Table
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$C0
    STA PPUADDR
    LDX #$00
@attr_lp:
    LDA title_attr_tbl, X
    STA PPUDATA
    INX
    CPX #64
    BNE @attr_lp

    ; Start "Twin Souls (5).wav" NES chiptune IMMEDIATELY during title animation!
    LDA #SONG_TWIN_SOULS
    JSR audio_play_song

    JSR ppu_on
    RTS

; ============================================================================
; TITLE SCREEN PER-FRAME UPDATE
; ============================================================================
title_update:
    ; Always draw twinkling night sky star sprites!
    JSR title_draw_twinkling_stars

    ; Subtle fire shimmer on "SOULS OF FIRE" / Gold Sword palette when revealed
    LDA sub_state
    CMP #3
    BNE @no_shimmer
    LDA frame_lo
    AND #$1F
    BNE @no_shimmer
    LDA frame_lo
    AND #$20
    BEQ @shim_a
    LDA #$27
    STA pal_buf+6
    LDA #$38
    STA pal_buf+7
    JMP @shim_set
@shim_a:
    LDA #$28
    STA pal_buf+6
    LDA #$37
    STA pal_buf+7
@shim_set:
    LDA #$01
    STA pal_dirty
@no_shimmer:

    ; Allow pressing START during intro animation to snap straight to finished Title Screen!
    LDA sub_state
    CMP #3
    BNE @not_idle
    JMP @state_idle
@not_idle:
    LDA joy_press
    AND #BTN_START
    BEQ @run_intro
    JSR title_finish_instant
    RTS

@run_intro:
    LDA sub_state
    BEQ @st_sky
    CMP #1
    BEQ @st_fall
    JMP @st_split

; --- Sub-state 0: Opening black sky with sparkling stars (72 frames, ~50% slower!) ---
@st_sky:
    INC state_timer
    LDA state_timer
    CMP #72
    BCC @ret0
    LDA #$00
    STA state_timer
    LDA #1
    STA sub_state
@ret0:
    RTS

; --- Sub-state 1: Silver/Gold vertically divided sword falls majestically into grassy field (~50% slower!) ---
@st_fall:
    ; 1.5 px/frame smooth descent (2 on even frames, 1 on odd frames -> 80 frames!)
    LDA frame_lo
    AND #$01
    CLC
    ADC #$01
    CLC
    ADC title_sword_y
    STA title_sword_y
    CMP #124                ; Tip at y+46 = 170 (planted right in the grassy meadow!)
    BCC @draw_falling
    LDA #124
    STA title_sword_y
    ; Impact! Play SFX, flash, move to splitting phase!
    LDA #SFX_SWORD_LAND
    JSR audio_play_sfx
    LDA #2
    STA sub_state
    LDA #$00
    STA state_timer
    STA title_split_step
    LDA #6
    STA title_flash
@draw_falling:
    LDA #$00                ; spread = 0 (unified vertical Silver/Gold sword!)
    JSR title_draw_vertical_sword
    RTS

; --- Sub-state 2: Sword splits into TWO 45-degree swords & "SOULS OF FIRE" draws between them (~50% slower!) ---
@st_split:
    INC state_timer

    ; First 36 frames: dramatic pause & gleam with unified sword planted in grass + turf sparkles
    LDA state_timer
    CMP #36
    BCS @do_split_sep
    LDA #$00
    JSR title_draw_vertical_sword
    JSR title_draw_impact_sparks
    RTS

@do_split_sep:
    ; Frame 36: trigger split sound!
    CMP #36
    BNE @chk_spread
    LDA #SFX_SWORD_SPLIT
    JSR audio_play_sfx
@chk_spread:
    ; Frames 36..76: animate Silver & Gold halves separating cleanly outward while tips stay pinned!
    LDA state_timer
    CMP #76
    BCS @do_bg_reveal
    SEC
    SBC #36
    LSR A
    LSR A                   ; spread = 0..9 px at hilt smoothly over 40 frames!
    JSR title_draw_vertical_sword
    JSR title_draw_impact_sparks
    RTS

@do_bg_reveal:
    ; Reveal the crisp 45-degree leaning BG Swords & "SOULS OF FIRE" title row by row (20 rows)!
    LDA state_timer
    AND #$03
    BNE @ret2               ; 1 row every 4 frames = smooth 80-frame reveal (~50% slower!)
    LDA title_reveal_row
    CMP #20
    BCS @finish_reveal
    JSR title_stream_art_row
    INC title_reveal_row
    RTS

@finish_reveal:
    ; Print copyright & author at very bottom of screen (rows 27 & 28)
    LDA #13
    STA tmp0
    LDA #27
    STA tmp1
    LDA #<str_copyright
    STA ptr0
    LDA #>str_copyright
    STA ptr0+1
    JSR queue_str_xy

    LDA #6
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_author
    STA ptr0
    LDA #>str_author
    STA ptr0+1
    JSR queue_str_xy

    LDA #3
    STA sub_state
    LDA #$00
    STA state_timer
@ret2:
    RTS

; --- Sub-state 3: Finished Title Screen Idle Loop ---
@state_idle:
    ; Blink "PRESS START" in the middle of the screen below the game title (row 24)!
    LDA frame_lo
    AND #$1F
    CMP #$00
    BEQ @show_ps
    CMP #$14
    BEQ @hide_ps
    JMP @check_input

@show_ps:
    LDA #10
    STA tmp0
    LDA #14
    STA tmp1
    LDA #<str_press_start
    STA ptr0
    LDA #>str_press_start
    STA ptr0+1
    JSR queue_str_xy

    LDA #7
    STA tmp0
    LDA #24
    STA tmp1
    LDA #<str_select_code
    STA ptr0
    LDA #>str_select_code
    STA ptr0+1
    JSR queue_str_xy
    JMP @check_input

@hide_ps:
    LDA #10
    STA tmp0
    LDA #14
    STA tmp1
    LDA #<str_blank12
    STA ptr0
    LDA #>str_blank12
    STA ptr0+1
    JSR queue_str_xy

@check_input:
    ; START -> Begin Quest on the Pentagram Overworld!
    LDA joy_press
    AND #BTN_START
    BEQ @chk_sel
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    ; Reset fresh quest progress if starting new game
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
    STA pl_max_mp
    STA pl_mp
    ; Spawn on Overworld right below the Top Dungeon (or center near Temple!)
    LDA #120
    STA ow_x
    LDA #114
    STA ow_y
    LDA #STATE_OVERWORLD
    JMP enter_state

@chk_sel:
    ; SELECT -> Open Code Entry screen (enter ALEJAVELLA to rewatch Ending!)
    LDA joy_press
    AND #BTN_SELECT
    BEQ @done_idle
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    LDA #STATE_TITLE
    STA code_return_state
    LDA #STATE_CODE_ENT
    JMP enter_state

@done_idle:
    RTS

; ============================================================================
; INSTANT REVEAL (if player presses START during intro animation)
; ============================================================================
title_finish_instant:
    JSR ppu_off
    ; Copy all 20 rows of title_swords_nt into rows 2..21 (preserving stars where tile==0!)
    LDA #<title_swords_nt
    STA ptr0
    LDA #>title_swords_nt
    STA ptr0+1
    LDA #2
    STA tmp1                ; screen row 2..21
@rlp:
    BIT PPUSTATUS
    LDY tmp1
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    STA PPUADDR
    LDY #$00
@clp:
    LDA (ptr0), Y
    STA PPUDATA
    INY
    CPY #32
    BNE @clp
    LDA ptr0
    CLC
    ADC #32
    STA ptr0
    BCC @nc
    INC ptr0+1
@nc:
    INC tmp1
    LDA tmp1
    CMP #22
    BNE @rlp

    ; Re-draw top sky stars above row 2 + copyright + author
    LDX #13
    LDY #27
    LDA #<str_copyright
    STA ptr0
    LDA #>str_copyright
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #6
    LDY #28
    LDA #<str_author
    STA ptr0
    LDA #>str_author
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #10
    LDY #14
    LDA #<str_press_start
    STA ptr0
    LDA #>str_press_start
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #7
    LDY #24
    LDA #<str_select_code
    STA ptr0
    LDA #>str_select_code
    STA ptr0+1
    JSR draw_str_nt_xy

    LDA #3
    STA sub_state
    JSR ppu_on
    RTS

; ============================================================================
; STREAM ONE ROW OF 45-DEG SWORDS + "SOULS OF FIRE" LOGO VIA VRAM BUFFER
; Input: title_reveal_row (0..19 -> screen rows 21 down to 2, growing upward from grass!)
; ============================================================================
title_stream_art_row:
    ; Reveal bottom-up from the planted tip (r = 19 - title_reveal_row) so the swords bloom upward!
    LDA #19
    SEC
    SBC title_reveal_row
    STA tmp4                ; art row 0..19
    CLC
    ADC #2
    STA tmp5                ; screen row 2..21

    ; Compute ptr0 = title_swords_nt + tmp4 * 32
    LDA #$00
    STA ptr0+1
    LDA tmp4
    ASL A
    ASL A
    ASL A
    ASL A
    ROL ptr0+1
    ASL A
    ROL ptr0+1
    CLC
    ADC #<title_swords_nt
    STA ptr0
    LDA ptr0+1
    ADC #>title_swords_nt
    STA ptr0+1

    ; Queue 32 bytes into vram_buf
    LDX vram_len
    LDY tmp5
    LDA row_nt_hi, Y
    STA vram_buf, X
    INX
    LDA row_nt_lo, Y
    STA vram_buf, X
    INX
    LDA #32
    STA vram_buf, X
    INX
    LDY #$00
@cp:
    LDA (ptr0), Y
    STA vram_buf, X
    INX
    INY
    CPY #32
    BNE @cp
    LDA #$00
    STA vram_buf, X
    STX vram_len
    RTS

; ============================================================================
; DRAW VERTICAL SILVER/GOLD SPLIT SWORD SPRITES (A = hilt spread amount 0..9)
; Left half = Silver (palette 0), Right half = Gold (palette 1)!
; Tip stays anchored at center X=120/128, while upper segments fan apart smoothly!
; ============================================================================
title_draw_vertical_sword:
    STA tmp5                ; max spread at pommel (seg 0)
    LDY #$00                ; segment 0 (pommel) .. 5 (tip)
@seg_lp:
    ; Compute spread for this segment: (5 - Y) * spread / 4
    LDA #5
    SEC
    SBC #$00                ; dummy
    TYA
    EOR #$FF
    CLC
    ADC #6                  ; 5..0
    STA tmp6
    ; Multiply roughly by tmp5 >> 1
    LDA tmp5
    BEQ @zero_off
    LSR A
    STA tmp7
    LDA #$00
@mul:
    CLC
    ADC tmp7
    DEC tmp6
    BNE @mul
    LSR A
    JMP @got_off
@zero_off:
    LDA #$00
@got_off:
    STA tmp6                ; horizontal tilt offset for this segment

    ; Y coord = title_sword_y + seg * 8
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC title_sword_y
    STA tmp1

    ; Left Silver Half sprite (tile 0..5, palette 0)
    LDA #120
    SEC
    SBC tmp6
    STA tmp0
    STY tmp2
    LDA #$00                ; Sprite pal 0 (Silver!)
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7

    ; Right Gold Half sprite (tile 6..11, palette 1)
    LDA #128
    CLC
    ADC tmp6
    STA tmp0
    TYA
    CLC
    ADC #6
    STA tmp2
    LDA #$01                ; Sprite pal 1 (Gold!)
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7

    INY
    CPY #6
    BNE @seg_lp
    RTS

; Draw grass impact dust/sparkles at planted sword tip
title_draw_impact_sparks:
    LDA state_timer
    AND #$0F
    ASL A
    STA tmp5
    ; Left spark
    LDA #120
    SEC
    SBC tmp5
    STA tmp0
    LDA #168
    STA tmp1
    LDA #15                 ; turf/spark tile
    STA tmp2
    LDA #$02                ; Green/gold
    STA tmp3
    JSR push_oam
    ; Right spark
    LDA #128
    CLC
    ADC tmp5
    STA tmp0
    LDA #168
    STA tmp1
    LDA #15
    STA tmp2
    LDA #$42                ; H-flipped
    STA tmp3
    JSR push_oam
    RTS

; Draw twinkling sprite stars across the dark sky!
title_draw_twinkling_stars:
    LDY #$00
@lp:
    LDA twinkle_x, Y
    STA tmp0
    LDA twinkle_y, Y
    STA tmp1
    ; Animate sparkle tile per star with staggered phase
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC frame_lo
    LSR A
    LSR A
    LSR A
    AND #$03
    TAX
    LDA twinkle_frames, X
    STA tmp2
    TYA
    AND #$01                ; Alternate silver & gold star sparkles!
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7
    INY
    CPY #8
    BNE @lp
    RTS

twinkle_x:      .byte 24, 58, 96, 160, 198, 228, 38, 214
twinkle_y:      .byte 22, 46, 16, 18, 42, 26, 98, 92
twinkle_frames: .byte 14, 12, 13, 12

; ============================================================================
; CODE ENTRY SCREEN ("ALEJAVELLA" to rewatch Ending, or called from Temple!)
; ============================================================================
code_entry_init:
    JSR ppu_off
    JSR clear_nt

    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA irq_enable_flag
    STA code_cursor
    STA code_len
    STA code_shake
    LDX #11
@clr_cb:
    STA code_buf, X
    DEX
    BPL @clr_cb

    LDA #CHR_BG_FONT
    JSR set_chr_r0
    LDA #CHR_BG_KITSUNE
    JSR set_chr_r1
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r2

    LDA #<code_palette
    STA ptr0
    LDA #>code_palette
    STA ptr0+1
    JSR load_palette

    ; Outer RPG frame
    LDA #2
    STA tmp0
    LDA #2
    STA tmp1
    LDA #28
    STA tmp2
    LDA #24
    STA tmp3
    JSR draw_box_ppu

    ; Header
    LDX #7
    LDY #4
    LDA #<str_code_title
    STA ptr0
    LDA #>str_code_title
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Prompt subtitle
    LDX #6
    LDY #6
    LDA #<str_code_hint
    STA ptr0
    LDA #>str_code_hint
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Text entry box around 10-letter word (row 8..10)
    LDA #9
    STA tmp0
    LDA #8
    STA tmp1
    LDA #14
    STA tmp2
    LDA #3
    STA tmp3
    JSR draw_box_ppu

    ; Draw 10 underscores/dashes
    LDX #11
    LDY #9
    LDA #<str_code_slots
    STA ptr0
    LDA #>str_code_slots
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Draw Letter Grid: 3 rows (A-I, J-R, S-Z + DEL + END)
    LDX #7
    LDY #13
    LDA #<str_grid_r0
    STA ptr0
    LDA #>str_grid_r0
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #7
    LDY #16
    LDA #<str_grid_r1
    STA ptr0
    LDA #>str_grid_r1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #7
    LDY #19
    LDA #<str_grid_r2
    STA ptr0
    LDA #>str_grid_r2
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #10
    LDY #22
    LDA #<str_grid_r3
    STA ptr0
    LDA #>str_grid_r3
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Controls help
    LDX #4
    LDY #24
    LDA #<str_code_ctrl
    STA ptr0
    LDA #>str_code_ctrl
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Music: Temple mystery theme if coming from Temple, else keep Twin Souls
    LDA code_return_state
    CMP #STATE_TEMPLE
    BNE @keep_mus
    LDA #SONG_TEMPLE
    JSR audio_play_song
@keep_mus:
    JSR ppu_on
    RTS

code_entry_update:
    ; Optional shake decay on wrong code
    LDA code_shake
    BEQ @no_shk
    DEC code_shake
    LDA code_shake
    AND #$02
    BEQ @shk0
    LDA #$03
    STA scroll_x
    JMP @no_shk
@shk0:
    LDA #$00
    STA scroll_x
@no_shk:

    ; D-pad navigation over 28 items:
    ;   0..8   = A..I (row 13)
    ;   9..17  = J..R (row 16)
    ;   18..25 = S..Z (row 19)
    ;   26     = DEL  (row 22, left)
    ;   27     = END  (row 22, right)
    LDA joy_press
    AND #BTN_RIGHT
    BEQ @chk_l
    INC code_cursor
    LDA code_cursor
    CMP #28
    BCC @mv_sfx
    LDA #0
    STA code_cursor
    JMP @mv_sfx
@chk_l:
    LDA joy_press
    AND #BTN_LEFT
    BEQ @chk_d
    DEC code_cursor
    BPL @mv_sfx
    LDA #27
    STA code_cursor
    JMP @mv_sfx
@chk_d:
    LDA joy_press
    AND #BTN_DOWN
    BEQ @chk_u
    LDA code_cursor
    CLC
    ADC #9
    CMP #28
    BCC @set_c
    SEC
    SBC #27
@set_c:
    STA code_cursor
    JMP @mv_sfx
@chk_u:
    LDA joy_press
    AND #BTN_UP
    BEQ @chk_btns
    LDA code_cursor
    SEC
    SBC #9
    BPL @set_c2
    CLC
    ADC #27
@set_c2:
    STA code_cursor
@mv_sfx:
    LDA #SFX_CURSOR
    JSR audio_play_sfx

@chk_btns:
    ; B button -> quick backspace
    LDA joy_press
    AND #BTN_B
    BEQ @chk_a
    JSR code_do_delete
    JMP @draw_cur

@chk_a:
    LDA joy_press
    AND #BTN_A
    BEQ @chk_start
    LDA code_cursor
    CMP #26
    BEQ @do_del
    CMP #27
    BEQ @do_submit
    ; Append letter ('A' + code_cursor)
    LDA code_len
    CMP #10
    BCS @draw_cur
    TAX
    LDA code_cursor
    CLC
    ADC #'A'
    STA code_buf, X
    INC code_len
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    JSR code_refresh_box
    JMP @draw_cur
@do_del:
    JSR code_do_delete
    JMP @draw_cur

@chk_start:
    LDA joy_press
    AND #BTN_START
    BEQ @chk_back
@do_submit:
    ; Check if code_buf == "ALEJAVELLA" (10 chars)
    LDA code_len
    CMP #10
    BNE @bad_code
    LDX #$00
@cmp_lp:
    LDA code_buf, X
    CMP secret_word, X
    BNE @bad_code
    INX
    CPX #10
    BNE @cmp_lp
    ; SUCCESS! Unlock & play the Kitsune & Penelo Ending Sequence!
    LDA #SFX_SCROLL
    JSR audio_play_sfx
    LDA #STATE_ENDING
    JMP enter_state

@bad_code:
    LDA #SFX_HURT
    JSR audio_play_sfx
    LDA #18
    STA code_shake
    LDA #8
    STA tmp0
    LDA #11
    STA tmp1
    LDA #<str_try_again
    STA ptr0
    LDA #>str_try_again
    STA ptr0+1
    JSR queue_str_xy
    JMP @draw_cur

@chk_back:
    LDA joy_press
    AND #BTN_SELECT
    BEQ @draw_cur
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    LDA code_return_state
    CMP #STATE_TEMPLE
    BNE @ret_title
    LDA #STATE_OVERWORLD
    JMP enter_state
@ret_title:
    LDA #STATE_TITLE
    JMP enter_state

@draw_cur:
    ; Draw sparkling cursor sprite beside current letter!
    LDX code_cursor
    LDA cur_pos_x, X
    STA tmp0
    LDA cur_pos_y, X
    STA tmp1
    LDA #$09                ; sparkle star from CHR_SP_WEAPONS
    STA tmp2
    LDA #$00
    STA tmp3
    JSR push_oam
    RTS

code_do_delete:
    LDA code_len
    BEQ @ret
    DEC code_len
    LDX code_len
    LDA #$00
    STA code_buf, X
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    JSR code_refresh_box
@ret:
    RTS

code_refresh_box:
    LDX vram_len
    LDA row_nt_hi + 9
    STA vram_buf, X
    INX
    LDA row_nt_lo + 9
    CLC
    ADC #11
    STA vram_buf, X
    INX
    LDA #10
    STA vram_buf, X
    INX
    LDY #$00
@lp:
    TYA
    CMP code_len
    BCS @dash
    LDA code_buf, Y
    SEC
    SBC #$20
    STX tmp7
    TAX
    LDA ascii_to_tile, X
    LDX tmp7
    JMP @st
@dash:
    LDA #$3B                ; '-'
@st:
    STA vram_buf, X
    INX
    INY
    CPY #10
    BNE @lp
    LDA #$00
    STA vram_buf, X
    STX vram_len
    RTS

; ============================================================================
; DATA TABLES (BANK 0)
; ============================================================================
title_palette:
    ; BG palettes:
    .byte $0F,$00,$10,$30   ; BG0: Silver Sword & crisp white text
    .byte $0F,$16,$27,$38   ; BG1: Gold Sword & "SOULS OF FIRE" flames
    .byte $0F,$0A,$1A,$2A   ; BG2: Lush Grassy Field
    .byte $0F,$02,$12,$30   ; BG3: Sparkling Dark Night Sky
    ; Sprite palettes:
    .byte $0F,$00,$10,$30   ; SP0: Falling Silver Sword half & Silver stars
    .byte $0F,$17,$28,$38   ; SP1: Falling Gold Sword half & Gold stars
    .byte $0F,$0A,$1A,$2A   ; SP2: Grass impact turf sparkles
    .byte $0F,$16,$27,$38   ; SP3: Fire sparks

code_palette:
    .byte $0F,$00,$10,$30
    .byte $0F,$17,$28,$38
    .byte $0F,$02,$12,$30
    .byte $0F,$16,$27,$38
    .byte $0F,$17,$28,$38
    .byte $0F,$00,$10,$30
    .byte $0F,$0A,$1A,$2A
    .byte $0F,$16,$27,$38

title_star_row:
    .byte 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 13, 15, 16, 18, $FF
title_star_col:
    .byte 4, 27, 15, 8, 23, 2, 29, 4, 27, 2, 29, 3, 28, 5
title_star_tile:
    .byte $57, $58, $59, $57, $58, $59, $57, $58, $59, $57, $58, $59, $57, $58

str_press_start: .asciiz "PRESS START"
str_select_code: .asciiz "SELECT: CODE ENTRY"
str_blank12:     .asciiz "            "
str_copyright:   .asciiz "^ 2026"
str_author:      .asciiz "BY: ALEXANDER VONFOX"

str_code_title:  .asciiz "ENTER SACRED WORD"
str_code_hint:   .asciiz "UNLOCK THE TRUE TALE"
str_code_slots:  .asciiz "----------"
str_grid_r0:     .asciiz "A B C D E F G H I"
str_grid_r1:     .asciiz "J K L M N O P Q R"
str_grid_r2:     .asciiz "S T U V W X Y Z"
str_grid_r3:     .asciiz "DEL      END"
str_code_ctrl:   .asciiz "A:ADD  B:DEL  START:OK"
str_try_again:   .asciiz "WRONG WORD! TRY AGAIN"
secret_word:     .byte "ALEJAVELLA"

cur_pos_x:
    .byte 48, 64, 80, 96, 112, 128, 144, 160, 176
    .byte 48, 64, 80, 96, 112, 128, 144, 160, 176
    .byte 48, 64, 80, 96, 112, 128, 144, 160
    .byte 72, 144
cur_pos_y:
    .byte 103, 103, 103, 103, 103, 103, 103, 103, 103
    .byte 127, 127, 127, 127, 127, 127, 127, 127, 127
    .byte 151, 151, 151, 151, 151, 151, 151, 151
    .byte 175, 175
