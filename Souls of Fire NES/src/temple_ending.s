; ============================================================================
; SOULS OF FIRE - Central Temple Cipher Reveal & Love Story Ending (PRG BANK 3)
; ============================================================================

.macpack longbranch
.include "constants.inc"
.include "ram.inc"

.import wait_nmi, ppu_off, ppu_on, clear_nt, push_oam, load_palette
.import set_chr_r0, set_chr_r1, set_chr_r2, set_chr_r3, set_chr_r4, set_chr_r5
.import draw_str_nt_xy, queue_str_xy, draw_box_ppu
.import enter_state, audio_play_song, audio_play_sfx, row_nt_lo, row_nt_hi

.export temple_init, temple_update, ending_init, ending_update

.segment "BANK3"

.include "ending_art.inc"

; ============================================================================
; CENTRAL TEMPLE INITIALIZATION
; ============================================================================
temple_init:
    JSR ppu_off
    JSR clear_nt

    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA irq_enable_flag
    STA sub_state
    STA state_timer

    LDA #CHR_BG_FONT
    JSR set_chr_r0
    LDA #CHR_BG_KITSUNE
    JSR set_chr_r1
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r2

    LDA #<temple_palette
    STA ptr0
    LDA #>temple_palette
    STA ptr0+1
    JSR load_palette

    LDA #SONG_TEMPLE
    JSR audio_play_song

    ; Check if player has collected all 10 scrolls (or cleared all 5 dungeons)!
    LDA dungeons_cleared
    CMP #5
    BCS @all_scrolls
    LDA scrolls_total
    CMP #10
    BCS @all_scrolls

    ; --- Fewer than 10 scrolls: show Scroll Sanctuary Progress ---
    LDA #$00
    STA sub_state           ; 0 = partial progress sanctuary
    JSR temple_draw_progress
    JSR ppu_on
    RTS

@all_scrolls:
    ; --- ALL 10 SCROLLS COLLECTED! Reveal the Key Chart! ---
    LDA #$01
    STA sub_state           ; 1 = Key Chart (10 Mystery Runes -> 5 Letter Pairs)
    JSR temple_draw_key_chart
    JSR ppu_on
    RTS

; Draw Temple Progress Screen (when < 10 scrolls)
temple_draw_progress:
    LDA #2
    STA tmp0
    LDA #2
    STA tmp1
    LDA #28
    STA tmp2
    LDA #24
    STA tmp3
    JSR draw_box_ppu

    LDX #6
    LDY #4
    LDA #<str_tm_title
    STA ptr0
    LDA #>str_tm_title
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #5
    LDY #7
    LDA #<str_tm_need1
    STA ptr0
    LDA #>str_tm_need1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #5
    LDY #9
    LDA #<str_tm_need2
    STA ptr0
    LDA #>str_tm_need2
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Show progress of the 5 pairs earned so far!
    LDX #0
@pr_lp:
    STX tmp5
    TXA
    ASL A
    CLC
    ADC #12
    STA tmp1                ; row 12,14,16,18,20
    BIT PPUSTATUS
    LDY tmp1
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #7
    STA PPUADDR

    ; "DUNGEON X: "
    LDA #$24                ; 'D'
    STA PPUDATA
    LDA tmp5
    CLC
    ADC #$11                ; '1'..'5'
    STA PPUDATA
    LDA #$1A                ; ':'
    STA PPUDATA
    LDA #$20
    STA PPUDATA

    LDA tmp5
    CMP dungeons_cleared
    BCS @locked_pair
    ; Show the 2 Mystery Rune tiles ($40 + d*2, $41 + d*2) + " = " + letter pair!
    LDA tmp5
    ASL A
    CLC
    ADC #$40
    STA PPUDATA
    CLC
    ADC #$01
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA #$3B                ; '-'
    STA PPUDATA
    LDA #$3D                ; '>'
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA tmp5
    ASL A
    TAX
    LDA pair_chars, X
    SEC
    SBC #$20
    TAY
    ; Direct A-Z -> tile ($21..$3A)
    LDA pair_tiles, X
    STA PPUDATA
    LDA pair_tiles+1, X
    STA PPUDATA
    JMP @nxt_p
@locked_pair:
    LDA #$1D                ; '?'
    STA PPUDATA
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA #$3B
    STA PPUDATA
    LDA #$3D
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA #$1D
    STA PPUDATA
    STA PPUDATA
@nxt_p:
    LDX tmp5
    INX
    CPX #5
    jne @pr_lp

    LDX #6
    LDY #23
    LDA #<str_press_ret
    STA ptr0
    LDA #>str_press_ret
    STA ptr0+1
    JSR draw_str_nt_xy
    RTS

; Draw Full 10-Scroll Mystery Rune -> 5 Letter Pair Key Chart!
temple_draw_key_chart:
    LDA #2
    STA tmp0
    LDA #2
    STA tmp1
    LDA #28
    STA tmp2
    LDA #25
    STA tmp3
    JSR draw_box_ppu

    LDX #5
    LDY #4
    LDA #<str_kc_title
    STA ptr0
    LDA #>str_kc_title
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #6
    LDA #<str_kc_sub
    STA ptr0
    LDA #>str_kc_sub
    STA ptr0+1
    JSR draw_str_nt_xy

    ; List all 5 pairs: [Rune A] [Rune B]  ->  XX
    LDX #0
@kc_lp:
    STX tmp5
    TXA
    ASL A
    CLC
    ADC #9
    TAY                     ; rows 9, 11, 13, 15, 17
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #6
    STA PPUADDR

    ; Scroll icon + Rune 1 + Rune 2 + "  -->  " + Letter Pair!
    LDA #$0F                ; scroll icon
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA tmp5
    ASL A
    CLC
    ADC #$40                ; Mystery Rune 0..9
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA tmp5
    ASL A
    CLC
    ADC #$41
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA #$3B                ; '-'
    STA PPUDATA
    LDA #$3B
    STA PPUDATA
    LDA #$3D                ; '>'
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA #$20
    STA PPUDATA

    LDA tmp5
    ASL A
    TAX
    LDA pair_tiles, X
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    LDA pair_tiles+1, X
    STA PPUDATA

    LDX tmp5
    INX
    CPX #5
    BNE @kc_lp

    LDX #5
    LDY #21
    LDA #<str_kc_comb
    STA ptr0
    LDA #>str_kc_comb
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #6
    LDY #24
    LDA #<str_press_a_cont
    STA ptr0
    LDA #>str_press_a_cont
    STA ptr0+1
    JSR draw_str_nt_xy
    RTS

; Draw the Large Unfurled Scroll spelling out "ALEJAVELLA"!
temple_draw_grand_scroll:
    JSR ppu_off
    JSR clear_nt

    ; Outer Temple frame
    LDA #2
    STA tmp0
    LDA #2
    STA tmp1
    LDA #28
    STA tmp2
    LDA #24
    STA tmp3
    JSR draw_box_ppu

    LDX #5
    LDY #5
    LDA #<str_gs_hdr
    STA ptr0
    LDA #>str_gs_hdr
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Draw ornate Large Unfurled Scroll (cols 4..27, rows 9..16) using scroll border tiles $50..$56!
    ; Top roller row 9
    BIT PPUSTATUS
    LDA row_nt_hi + 9
    STA PPUADDR
    LDA row_nt_lo + 9
    CLC
    ADC #4
    STA PPUADDR
    LDA #$50
    STA PPUDATA
    LDX #22
    LDA #$51
@gs_t:
    STA PPUDATA
    DEX
    BNE @gs_t
    LDA #$52
    STA PPUDATA

    ; Side borders rows 10..15
    LDY #10
@gs_s:
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #4
    STA PPUADDR
    LDA #$55
    STA PPUDATA
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #27
    STA PPUADDR
    LDA #$56
    STA PPUDATA
    INY
    CPY #16
    BNE @gs_s

    ; Bottom roller row 16
    BIT PPUSTATUS
    LDA row_nt_hi + 16
    STA PPUADDR
    LDA row_nt_lo + 16
    CLC
    ADC #4
    STA PPUADDR
    LDA #$53
    STA PPUDATA
    LDX #22
    LDA #$51
@gs_b:
    STA PPUDATA
    DEX
    BNE @gs_b
    LDA #$54
    STA PPUDATA

    ; Inside the Grand Scroll: All 10 Mystery Runes on row 11, and "A L E J A V E L L A" on row 13!
    BIT PPUSTATUS
    LDA row_nt_hi + 11
    STA PPUADDR
    LDA row_nt_lo + 11
    CLC
    ADC #6
    STA PPUADDR
    LDX #0
@gs_r:
    TXA
    CLC
    ADC #$40
    STA PPUDATA
    LDA #$20
    STA PPUDATA
    INX
    CPX #10
    BNE @gs_r

    LDX #6
    LDY #13
    LDA #<str_alejavella_sp
    STA ptr0
    LDA #>str_alejavella_sp
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #19
    LDA #<str_gs_enter1
    STA ptr0
    LDA #>str_gs_enter1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #6
    LDY #22
    LDA #<str_press_a_ent
    STA ptr0
    LDA #>str_press_a_ent
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Give the Grand Scroll area golden palette attributes!
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$D0
    STA PPUADDR
    LDX #16
    LDA #$55                ; Pal 1 (Radiant Gold Scroll!)
@gs_at:
    STA PPUDATA
    DEX
    BNE @gs_at

    JSR ppu_on
    RTS

temple_update:
    ; Sparkling magic sprites around the Temple
    LDA frame_lo
    LSR A
    LSR A
    AND #$0F
    CLC
    ADC #40
    STA tmp0
    LDA #40
    STA tmp1
    LDA #$09
    STA tmp2
    LDA #$00
    STA tmp3
    JSR push_oam

    LDA #210
    SEC
    SBC tmp0
    CLC
    ADC #40
    STA tmp0
    JSR push_oam

    LDA joy_press
    AND #(BTN_A | BTN_B | BTN_START)
    BEQ @wait

    LDA sub_state
    BEQ @exit_to_ow
    CMP #1
    BEQ @go_grand_scroll

    ; Sub-state 2 (Grand Scroll shown) -> Open Text Box to enter "ALEJAVELLA"!
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #STATE_TEMPLE
    STA code_return_state
    LDA #STATE_CODE_ENT
    JMP enter_state

@go_grand_scroll:
    LDA #SFX_SCROLL
    JSR audio_play_sfx
    LDA #2
    STA sub_state
    JSR temple_draw_grand_scroll
    RTS

@exit_to_ow:
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    LDA #STATE_OVERWORLD
    JMP enter_state

@wait:
    RTS

; ============================================================================
; ENDING SEQUENCE: PENELO & KITSUNE REVEAL, JOURNEY MONTAGE & "A+C" TREE!
; ============================================================================
ending_init:
    LDA #$00
    STA end_scene           ; 0=Identity Reveal, 1=Parallel Journey Montage, 2=Green Field & A+C Tree!
    STA end_step
    STA state_timer
    STA state_timer_hi
    LDA #40
    STA end_char_x
    LDA #18
    STA end_kitsune_x

    ; Play the heartfelt major-key Twin Souls Love Story Reprise!
    LDA #SONG_ENDING
    JSR audio_play_song

    JSR ending_load_scene0
    RTS

; --- ENDING SCENE 0: REVEAL OF PENELO (YELLOW ARMORED SHARK) & KITSUNE (SILVER SKELETON) ---
ending_load_scene0:
    JSR ppu_off
    JSR clear_nt
    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA irq_enable_flag

    LDA #CHR_BG_FONT
    JSR set_chr_r0
    LDA #CHR_BG_KITSUNE
    JSR set_chr_r1
    LDA #CHR_SP_ENDING
    JSR set_chr_r2
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r3

    LDA #<ending_reveal_pal
    STA ptr0
    LDA #>ending_reveal_pal
    STA ptr0+1
    JSR load_palette

    ; Frame box
    LDA #2
    STA tmp0
    LDA #2
    STA tmp1
    LDA #28
    STA tmp2
    LDA #24
    STA tmp3
    JSR draw_box_ppu

    LDX #4
    LDY #4
    LDA #<str_end0_hdr
    STA ptr0
    LDA #>str_end0_hdr
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Labels under Penelo (left) and Kitsune (right) sprites!
    LDX #7
    LDY #12
    LDA #<str_penelo
    STA ptr0
    LDA #>str_penelo
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #18
    LDY #12
    LDA #<str_kitsune
    STA ptr0
    LDA #>str_kitsune
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #15
    LDA #<str_end0_l1
    STA ptr0
    LDA #>str_end0_l1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #17
    LDA #<str_end0_l2
    STA ptr0
    LDA #>str_end0_l2
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #19
    LDA #<str_end0_l3
    STA ptr0
    LDA #>str_end0_l3
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #21
    LDA #<str_end0_l4
    STA ptr0
    LDA #>str_end0_l4
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #8
    LDY #24
    LDA #<str_press_a_cont
    STA ptr0
    LDA #>str_press_a_cont
    STA ptr0+1
    JSR draw_str_nt_xy

    JSR ppu_on
    RTS

; --- ENDING SCENE 1: KITSUNE COMPLETING THE SAME JOURNEY ALONGSIDE PENELO! ---
ending_load_scene1:
    JSR ppu_off
    JSR clear_nt
    LDA #$00
    STA irq_enable_flag
    STA end_step
    LDA #64
    STA end_char_x
    LDA #24
    STA end_kitsune_x

    LDA #CHR_BG_FONT
    JSR set_chr_r0
    LDA #CHR_BG_KITSUNE
    JSR set_chr_r1
    LDA #CHR_SP_ENDING
    JSR set_chr_r2

    LDA #<ending_reveal_pal
    STA ptr0
    LDA #>ending_reveal_pal
    STA ptr0+1
    JSR load_palette

    ; Starry journey horizon line (row 12) + Story text box (rows 15..25)
    BIT PPUSTATUS
    LDA row_nt_hi + 12
    STA PPUADDR
    LDA row_nt_lo + 12
    STA PPUADDR
    LDX #32
    LDA #$02                ; ornate stone path
@path_lp:
    STA PPUDATA
    DEX
    BNE @path_lp

    ; Scatter sparkling stars above them
    LDX #0
@es_lp:
    LDA end_star_r, X
    CMP #$FF
    BEQ @es_done
    TAY
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC end_star_c, X
    STA PPUADDR
    LDA #$57
    STA PPUDATA
    INX
    JMP @es_lp
@es_done:

    ; Story box
    LDA #2
    STA tmp0
    LDA #14
    STA tmp1
    LDA #28
    STA tmp2
    LDA #12
    STA tmp3
    JSR draw_box_ppu

    LDX #4
    LDY #16
    LDA #<str_end1_l1
    STA ptr0
    LDA #>str_end1_l1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #18
    LDA #<str_end1_l2
    STA ptr0
    LDA #>str_end1_l2
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #20
    LDA #<str_end1_l3
    STA ptr0
    LDA #>str_end1_l3
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #4
    LDY #22
    LDA #<str_end1_l4
    STA ptr0
    LDA #>str_end1_l4
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #8
    LDY #24
    LDA #<str_press_a_cont
    STA ptr0
    LDA #>str_press_a_cont
    STA ptr0+1
    JSR draw_str_nt_xy

    JSR ppu_on
    RTS

; --- ENDING SCENE 2: GREEN FIELD UNDER THE "A+C" TREE - KITSUNE & PENELO EMBRACING! ---
ending_load_scene2:
    JSR ppu_off
    JSR clear_nt
    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt

    ; Upper 19 rows (scanlines 0..151): Lossless Ending Illustration (CHR_BG_END0 + CHR_BG_END1)!
    LDA #CHR_BG_END0
    JSR set_chr_r0
    LDA #CHR_BG_END1
    JSR set_chr_r1
    ; Lower 11 rows (scanlines 152..239): MMC3 Scanline IRQ switches R0 -> CHR_BG_FONT!
    LDA #CHR_BG_FONT
    STA hud_bg0_chr
    LDA #CHR_BG_KITSUNE
    STA hud_bg1_chr
    LDA #CHR_SP_ENDING
    JSR set_chr_r2

    LDA #<ending_tree_pal
    STA ptr0
    LDA #>ending_tree_pal
    STA ptr0+1
    JSR load_palette

    ; Copy all 20 rows (640 bytes) of ending_tree_nt to $2000!
    BIT PPUSTATUS
    LDA #$20
    STA PPUADDR
    LDA #$00
    STA PPUADDR
    LDA #<ending_tree_nt
    STA ptr0
    LDA #>ending_tree_nt
    STA ptr0+1
    LDA #20
    STA tmp4
@nt_row:
    LDY #0
@nt_col:
    LDA (ptr0), Y
    STA PPUDATA
    INY
    CPY #32
    BNE @nt_col
    LDA ptr0
    CLC
    ADC #32
    STA ptr0
    BCC @nc
    INC ptr0+1
@nc:
    DEC tmp4
    BNE @nt_row

    ; Draw lower RPG story box cleanly on 16x16 attribute boundary (rows 20..29)!
    LDA #1
    STA tmp0
    LDA #20
    STA tmp1
    LDA #30
    STA tmp2
    LDA #9
    STA tmp3
    JSR draw_box_ppu

    LDX #3
    LDY #21
    LDA #<str_end2_l1
    STA ptr0
    LDA #>str_end2_l1
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #3
    LDY #23
    LDA #<str_end2_l2
    STA ptr0
    LDA #>str_end2_l2
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #3
    LDY #25
    LDA #<str_end2_l3
    STA ptr0
    LDA #>str_end2_l3
    STA ptr0+1
    JSR draw_str_nt_xy

    LDX #3
    LDY #27
    LDA #<str_end2_l4
    STA ptr0
    LDA #>str_end2_l4
    STA ptr0+1
    JSR draw_str_nt_xy

    ; Write full 64-byte attribute table for Ending Postcard + Text Box!
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$C0
    STA PPUADDR
    LDX #0
@ea_lp:
    LDA ending_tree_attr, X
    STA PPUDATA
    INX
    CPX #64
    BNE @ea_lp

    ; Arm MMC3 Scanline Split IRQ at scanline 159 (exact 16x16 boundary before row 20 text box!)
    LDA #159
    STA irq_split_line
    LDA #$01
    STA irq_enable_flag

    JSR ppu_on
    RTS

; ============================================================================
; ENDING PER-FRAME UPDATE
; ============================================================================
ending_update:
    LDA end_scene
    BEQ @upd_s0
    CMP #1
    BEQ @upd_s1
    JMP @upd_s2

@upd_s0:
    ; Scene 0: Draw Unmasked PENELO (Yellow Shark + Purple Hair + 3 Black Tail Stripes) & KITSUNE (White Fox + Red Ear/Tail Tips)!
    ; Penelo at (74, 66)
    LDA #74
    STA tmp4
    LDA #66
    STA tmp5
    LDA #0                  ; Penelo idle tiles 0..5
    JSR draw_penelo_full

    ; Kitsune at (166, 66)
    LDA #166
    STA tmp4
    LDA #66
    STA tmp5
    LDA #12                 ; Kitsune idle tiles 12..17
    JSR draw_kitsune_full

    ; Floating heart bobbing cleanly above them (zero 8-sprite scanline conflict!)
    LDA #122
    STA tmp0
    LDA frame_lo
    LSR A
    LSR A
    LSR A
    AND #$03
    CLC
    ADC #54
    STA tmp1
    LDA #24                 ; Heart sprite
    STA tmp2
    LDA #$02                ; Warm pink/red heart!
    STA tmp3
    JSR push_oam

    LDA joy_press
    AND #(BTN_A | BTN_START)
    BEQ @ret_e
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #1
    STA end_scene
    JSR ending_load_scene1
@ret_e:
    RTS

@upd_s1:
    ; Scene 1: Kitsune & Penelo walking side-by-side through the starry journey!
    LDA frame_lo
    AND #$01
    BNE @no_walk
    INC end_char_x
    INC end_kitsune_x
    LDA end_char_x
    CMP #228
    BCC @no_walk
    LDA #58
    STA end_char_x
    LDA #22
    STA end_kitsune_x
@no_walk:
    ; Walking animation toggle
    LDA frame_lo
    AND #$08
    BEQ @wf0
    LDA #6
    JMP @wf_ok
@wf0:
    LDA #0
@wf_ok:
    STA tmp6                ; 0 or 6

    ; Draw Penelo walking (with Purple Hair & 3-Black-Striped Yellow Shark Tail)!
    LDA end_char_x
    STA tmp4
    LDA #72
    STA tmp5
    LDA tmp6
    JSR draw_penelo_full

    ; Draw Kitsune walking right beside her (White Fox + Red Ear Tips + Red-Tipped Tail)!
    LDA end_kitsune_x
    STA tmp4
    LDA #72
    STA tmp5
    LDA tmp6
    CLC
    ADC #12
    JSR draw_kitsune_full

    ; Little floating heart between them!
    LDA end_kitsune_x
    CLC
    ADC #18
    STA tmp0
    LDA frame_lo
    LSR A
    LSR A
    AND #$03
    CLC
    ADC #62
    STA tmp1
    LDA #24
    STA tmp2
    LDA #$02
    STA tmp3
    JSR push_oam

    LDA joy_press
    AND #(BTN_A | BTN_START)
    BEQ @ret_e1
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #2
    STA end_scene
    JSR ending_load_scene2
@ret_e1:
    RTS

@upd_s2:
    ; Scene 2: Green Field under the "A+C" Oak Tree — Multi-palette Sprite Overlays!
    ; 1. Penelo's flowing PURPLE HAIR (tiles 37..40, SP3) right on her head at (146, 78)!
    LDA #146
    STA tmp4
    LDA #78
    STA tmp5
    LDA #37
    LDX #$03                ; SP3 = Vibrant Purple Hair!
    JSR draw_2x2_spr

    ; 2. Penelo's 3-BLACK-STRIPED YELLOW SHARK TAIL (tiles 29..32 H-flipped, SP0) sweeping right at (162, 105)!
    LDA #162
    STA tmp4
    LDA #105
    STA tmp5
    LDA #29
    LDX #$40                ; H-flip + SP0 (Yellow + 3 Black Stripes!)
    JSR draw_2x2_spr_flip

    ; 3. Kitsune's FLUFFY WHITE FOX TAIL WITH RED TIP (tiles 33..36, SP1) curling left at (104, 103)!
    LDA #104
    STA tmp4
    LDA #103
    STA tmp5
    LDA #33
    LDX #$01                ; SP1 = White Fox Tail + Bright Red Tip!
    JSR draw_2x2_spr

    ; 4. Gently bobbing Rose Pink Heart above them!
    LDA #136
    STA tmp0
    LDA frame_lo
    LSR A
    LSR A
    LSR A
    AND #$07
    STA tmp6
    LDA #62
    SEC
    SBC tmp6
    STA tmp1
    LDA #24                 ; Heart
    STA tmp2
    LDA #$02                ; SP2 = Rose Pink Heart!
    STA tmp3
    JSR push_oam

    ; Press START to return gracefully to Title Screen!
    LDA joy_press
    AND #BTN_START
    BEQ @ret_e2
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #STATE_TITLE
    JMP enter_state
@ret_e2:
    RTS

; Draw full Penelo (Purple Hair SP3 on top + Yellow Shark Body SP0 + 3-Black-Striped Tail SP0 behind!)
; Inputs: tmp4=X, tmp5=Y, A=body base tile (0 or 6)
draw_penelo_full:
    PHA
    ; Purple hair overlay (draw FIRST so it has front OAM priority over head!)
    LDA tmp4
    PHA
    LDA tmp5
    PHA
    DEC tmp5                ; hair sits 1px above top of head
    DEC tmp5
    LDA #25                 ; Purple Hair tiles 25..28
    LDX #$03                ; SP3 = Purple Hair!
    JSR draw_2x2_spr
    PLA
    STA tmp5
    PLA
    STA tmp4
    ; Body (16x24, SP0)
    PLA
    LDX #$00
    JSR draw_end_char
    ; 3-Black-Striped Yellow Shark Tail (16x16 extending left behind her at X-12, Y+9)
    LDA tmp4
    SEC
    SBC #12
    STA tmp4
    LDA tmp5
    CLC
    ADC #9
    STA tmp5
    LDA #29                 ; 3-Black-Striped Shark Tail tiles 29..32
    LDX #$00                ; SP0 = Yellow + 3 Black Stripes!
    JMP draw_2x2_spr

; Draw full Kitsune (White Fox + Red Ear Tips + Silver Armor SP1 + Fluffy Red-Tipped Tail SP1 behind!)
; Inputs: tmp4=X, tmp5=Y, A=body base tile (12 or 18)
draw_kitsune_full:
    LDX #$01                ; SP1 = White Fox + Red Ear Tips + Silver Armor
    JSR draw_end_char
    ; Fluffy White Fox Tail with Red Tip (extending left behind him at X-12, Y+8)
    LDA tmp4
    SEC
    SBC #12
    STA tmp4
    LDA tmp5
    CLC
    ADC #8
    STA tmp5
    LDA #33                 ; Red-Tipped White Fox Tail tiles 33..36
    LDX #$01                ; SP1 = White + Red Tip!
    JMP draw_2x2_spr

; Helper: draw 2x2 sprite block (16x16) at (tmp4, tmp5), base tile A, attr X
draw_2x2_spr:
    STA tmp2
    STX tmp3
    LDA tmp4
    STA tmp0
    LDA tmp5
    STA tmp1
    JSR push_oam
    INC tmp2
    LDA tmp4
    CLC
    ADC #8
    STA tmp0
    JSR push_oam
    INC tmp2
    LDA tmp4
    STA tmp0
    LDA tmp5
    CLC
    ADC #8
    STA tmp1
    JSR push_oam
    INC tmp2
    LDA tmp4
    CLC
    ADC #8
    STA tmp0
    JMP push_oam

; Helper: draw H-flipped 2x2 sprite block (swaps left/right columns!) at (tmp4, tmp5), base tile A, attr X
draw_2x2_spr_flip:
    STA tmp2
    STX tmp3
    ; Top-left draws tile+1, Top-right draws tile+0
    LDA tmp4
    CLC
    ADC #8
    STA tmp0
    LDA tmp5
    STA tmp1
    JSR push_oam
    INC tmp2
    LDA tmp4
    STA tmp0
    JSR push_oam
    INC tmp2
    LDA tmp4
    CLC
    ADC #8
    STA tmp0
    LDA tmp5
    CLC
    ADC #8
    STA tmp1
    JSR push_oam
    INC tmp2
    LDA tmp4
    STA tmp0
    JMP push_oam

; Helper: draw 16x24 ending character at (tmp4, tmp5), base tile A, sprite palette X
draw_end_char:
    STA tmp2                ; current tile
    STX tmp3                ; attr
    LDY #0                  ; row 0..2
@rlp:
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC tmp5
    STA tmp1
    LDA tmp4
    STA tmp0
    STY tmp7
    JSR push_oam
    INC tmp2
    LDA tmp4
    CLC
    ADC #8
    STA tmp0
    JSR push_oam
    INC tmp2
    LDY tmp7
    INY
    CPY #3
    BNE @rlp
    RTS

; ============================================================================
; PALETTES & STORY STRINGS (BANK 3)
; ============================================================================
temple_palette:
    .byte $0F,$00,$10,$30   ; BG0: Crisp white marble & runes
    .byte $0F,$17,$28,$38   ; BG1: Radiant Gold Grand Scroll!
    .byte $0F,$02,$12,$30   ; BG2: Mystic Sanctuary Indigo
    .byte $0F,$16,$27,$38   ; BG3: Flame accents
    .byte $0F,$17,$28,$38   ; SP0: Gold sparkles
    .byte $0F,$00,$10,$30
    .byte $0F,$16,$26,$30
    .byte $0F,$0A,$1A,$2A

ending_reveal_pal:
    .byte $0F,$00,$10,$30   ; BG0: Starry night & crisp white text
    .byte $0F,$17,$28,$38   ; BG1: Gold border
    .byte $0F,$02,$12,$30
    .byte $0F,$16,$27,$38
    .byte $0F,$0F,$28,$38   ; SP0: PENELO (Black 3-stripes & eyes, Bright Yellow Shark & Gold Armor, Cream!)
    .byte $0F,$16,$10,$30   ; SP1: KITSUNE (Red Ear Tips & Red Tail Tip, Silver Armor, Snow-White Fox Fur!)
    .byte $0F,$06,$16,$35   ; SP2: Glowing Love Heart!
    .byte $0F,$04,$14,$24   ; SP3: PENELO'S VIBRANT PURPLE HAIR!

ending_tree_pal:
    ; Postcard sky blue ($21) with green field, A+C Oak Tree, White Fox Kitsune & Yellow Shark Penelo!
    .byte $21,$0A,$1A,$2A   ; BG0: Beautiful Green Field & Oak Tree Canopy
    .byte $21,$07,$17,$38   ; BG1: Oak Trunk & Carved "A+C" Bark!
    .byte $21,$16,$10,$30   ; BG2: KITSUNE (Red Ear Tips, Silver Armor, White Fox!) & Crisp Text!
    .byte $21,$0F,$28,$38   ; BG3: PENELO (Black Eyes/Outline, Yellow Shark & Gold Armor, Cream!)
    .byte $21,$0F,$28,$38   ; SP0: Penelo's 3-Black-Striped Yellow Shark Tail!
    .byte $21,$16,$10,$30   ; SP1: Kitsune's Fluffy White Fox Tail with Red Tip!
    .byte $21,$15,$25,$35   ; SP2: Soft Rose Floating Hearts!
    .byte $21,$04,$14,$24   ; SP3: Penelo's Vibrant Purple Hair!

pair_chars:     .byte "ALEJAVELLA"
; Direct CHR_BG_FONT tile IDs for A,L, E,J, A,V, E,L, L,A
pair_tiles:     .byte $21,$2C, $25,$2A, $21,$36, $25,$2C, $2C,$21

end_star_r:     .byte 2, 3, 4, 2, 5, 3, 6, 4, 2, 5, $FF
end_star_c:     .byte 3, 9, 15, 22, 28, 6, 12, 19, 25, 4

str_tm_title:    .asciiz "TEMPLE OF TWIN SOULS"
str_tm_need1:    .asciiz "BRING ALL 10 SCROLLS"
str_tm_need2:    .asciiz "FROM THE 5 DUNGEONS!"
str_press_ret:   .asciiz "PRESS A TO RETURN"

str_kc_title:    .asciiz "ANCIENT KEY CHART!"
str_kc_sub:      .asciiz "10 SCROLLS -> 5 PAIRS:"
str_kc_comb:     .asciiz "THE SECRET WORD FORMS!"
str_press_a_cont:.asciiz "PRESS A TO CONTINUE"

str_gs_hdr:      .asciiz "THE GRAND SCROLL OPENS"
str_alejavella_sp:.asciiz "A L E J A V E L L A"
str_gs_enter1:   .asciiz "ENTER THIS SACRED WORD:"
str_press_a_ent: .asciiz "PRESS A FOR TEXT BOX"

str_end0_hdr:    .asciiz "REVELATION OF THE SOULS"
str_penelo:      .asciiz "PENELO"
str_kitsune:     .asciiz "KITSUNE"
str_end0_l1:     .asciiz "YOU ARE PENELO, A SHARK"
str_end0_l2:     .asciiz "IN GOLDEN ARMOR. THE"
str_end0_l3:     .asciiz "SILVER SKELETON AT YOUR"
str_end0_l4:     .asciiz "SIDE IS KITSUNE!"

str_end1_l1:     .asciiz "THROUGH ALL 5 DUNGEONS,"
str_end1_l2:     .asciiz "KITSUNE WALKED WITH HER."
str_end1_l3:     .asciiz "GOLD AND SILVER FORGE"
str_end1_l4:     .asciiz "ONE ETERNAL LOVE STORY..."

str_end2_l1:     .asciiz "KITSUNE AND PENELO TAKE"
str_end2_l2:     .asciiz "THEIR REST IN A BEAUTIFUL"
str_end2_l3:     .asciiz "FIELD, THEIR HEARTS"
str_end2_l4:     .asciiz "TOGETHER FOREVER."
