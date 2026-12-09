; ============================================================================
; SOULS OF FIRE - Pentagram Overworld Map (PRG BANK 1, $8000-$9FFF)
; 5 Dungeons in a Pentagram + Central Temple + Pulsing Pentagram Lines
; + Dungeon Order Enforcement ("YOU SHOULD TRY ANOTHER DUNGEON FIRST")
; + MMC3 Scanline Split Bottom-Right Kitsune Skeleton HUD!
; ============================================================================

.include "constants.inc"
.include "ram.inc"

.import wait_nmi, ppu_off, ppu_on, clear_nt, push_oam, load_palette
.import set_chr_r0, set_chr_r1, set_chr_r2, set_chr_r3, set_chr_r4, set_chr_r5
.import draw_str_nt_xy, queue_str_xy, draw_kitsune_hud_ppu, update_kitsune_hud_vram
.import enter_state, audio_play_song, audio_play_sfx, row_nt_lo, row_nt_hi

.export overworld_init, overworld_update

.segment "BANK1"

.include "pentagram_data.inc"

; ============================================================================
; OVERWORLD INITIALIZATION
; ============================================================================
overworld_init:
    JSR ppu_off
    JSR clear_nt

    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA ow_msg_timer
    STA ow_teleport_timer
    STA ow_pulse_idx

    ; Default spawn position if uninitialized
    LDA ow_x
    BNE @has_pos
    LDA #120
    STA ow_x
    LDA #114
    STA ow_y
@has_pos:

    ; Set Overworld CHR banks (upper playfield) + HUD CHR banks (bottom split!)
    LDA #CHR_BG_MAP0
    JSR set_chr_r0
    LDA #CHR_BG_MAP1
    JSR set_chr_r1
    LDA #CHR_SP_OVERWLD
    JSR set_chr_r2
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r3
    LDA #CHR_BG_FONT
    STA hud_bg0_chr
    LDA #CHR_BG_KITSUNE
    STA hud_bg1_chr

    ; Load Overworld Palette
    LDA #<ow_palette
    STA ptr0
    LDA #>ow_palette
    STA ptr0+1
    JSR load_palette

    ; 1. Scatter atmospheric trees, mountains & grass tufts across the realm (rows 0..21)
    JSR ow_draw_terrain

    ; 2. Draw all Pentagram Chords up to and including the active pulsing chord!
    ;    dungeons_cleared = 0: draw chord 0 (pulsing toward D1/D2!)
    ;    dungeons_cleared = 1..4: draw chords 0..dungeons_cleared
    ;    dungeons_cleared = 5: draw ALL 5 CHORDS (complete glowing pentagram!)
    LDA #$00
    STA tmp5                ; chord index 0..4
@chord_lp:
    LDA dungeons_cleared
    CMP #5
    BCS @draw_ch            ; All 5 cleared -> complete pentagram!
    LDA tmp5
    CMP dungeons_cleared
    BEQ @draw_ch            ; Active guiding chord!
    BCS @skip_ch            ; Future chord not unlocked yet
@draw_ch:
    LDA tmp5
    JSR ow_draw_chord_ppu
@skip_ch:
    INC tmp5
    LDA tmp5
    CMP #5
    BNE @chord_lp

    ; 3. Draw the 5 Dungeon Fortress Gates at the 5 Pentagram Vertices!
    LDX #$00
@gate_lp:
    STX tmp5
    JSR ow_draw_dungeon_gate
    LDX tmp5
    INX
    CPX #5
    BNE @gate_lp

    ; 4. Draw the Central Grand Temple at center of Pentagram (cols 14..17, rows 10..12)!
    JSR ow_draw_temple

    ; 5. Write Overworld upper-screen attributes ($23C0-$23E7)
    JSR ow_setup_attributes

    ; 6. Draw Bottom HUD & Kitsune Silver-Armored Skeleton (rows 23..29)!
    JSR draw_kitsune_hud_ppu

    ; Print initial map status line in HUD row 28
    LDX #2
    LDY #28
    LDA dungeons_cleared
    CMP #5
    BCC @hint_dung
    LDA #<str_ow_temple_go
    STA ptr0
    LDA #>str_ow_temple_go
    STA ptr0+1
    JMP @pr_hint
@hint_dung:
    LDA #<str_ow_next
    STA ptr0
    LDA #>str_ow_next
    STA ptr0+1
@pr_hint:
    JSR draw_str_nt_xy

    ; Enable MMC3 Scanline Split HUD at scanline 183!
    LDA #HUD_SPLIT_LINE
    STA irq_split_line
    LDA #$01
    STA irq_enable_flag

    ; Play Overworld theme
    LDA #SONG_OVERWORLD
    JSR audio_play_song

    JSR ppu_on
    JSR update_kitsune_hud_vram
    RTS

; ============================================================================
; OVERWORLD PER-FRAME UPDATE
; ============================================================================
overworld_update:
    ; 1. Pulse the active Pentagram Line palette color (BG Palette 3) smoothly!
    LDA frame_lo
    LSR A
    LSR A
    LSR A
    AND #$07
    TAX
    LDA penta_pulse_col, X
    STA pal_buf+15          ; Bright pulsing tip color on BG3!
    LDA #$01
    STA pal_dirty

    ; 2. Handle Teleport-Out animation if player tried a locked dungeon!
    LDA ow_teleport_timer
    BEQ @not_tp
    DEC ow_teleport_timer
    JSR ow_draw_teleport_swirl
    LDA ow_teleport_timer
    BEQ @tp_done
    JMP @draw_orbs_only
@tp_done:
    ; Teleport finished: place player cleanly back near center map!
    LDA #120
    STA ow_x
    LDA #124
    STA ow_y
    ; Clear HUD message back to normal hint
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_ow_next
    STA ptr0
    LDA #>str_ow_next
    STA ptr0+1
    JSR queue_str_xy
    JMP @draw_all_sprites
@not_tp:

    ; Message countdown if showing a temporary hint
    LDA ow_msg_timer
    BEQ @allow_move
    DEC ow_msg_timer
    BEQ @clr_msg
    JMP @draw_all_sprites
@clr_msg:
    ; Clear HUD message
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_ow_next
    STA ptr0
    LDA #>str_ow_next
    STA ptr0+1
    JSR queue_str_xy

@allow_move:
    ; 3. 4-directional Overworld Movement (1.5 px/frame feel via alternating 1/2 px or smooth 1px)
    LDA #$00
    STA tmp4                ; moved flag
    LDA joy_curr
    AND #BTN_LEFT
    BEQ @chk_r
    LDA ow_x
    CMP #12
    BCC @chk_r
    DEC ow_x
    LDA #$01
    STA tmp4
@chk_r:
    LDA joy_curr
    AND #BTN_RIGHT
    BEQ @chk_u
    LDA ow_x
    CMP #230
    BCS @chk_u
    INC ow_x
    LDA #$01
    STA tmp4
@chk_u:
    LDA joy_curr
    AND #BTN_UP
    BEQ @chk_d
    LDA ow_y
    CMP #12
    BCC @chk_d
    DEC ow_y
    LDA #$01
    STA tmp4
@chk_d:
    LDA joy_curr
    AND #BTN_DOWN
    BEQ @done_mv
    LDA ow_y
    CMP #156
    BCS @done_mv
    INC ow_y
    LDA #$01
    STA tmp4
@done_mv:
    LDA tmp4
    BEQ @chk_enter
    INC pl_anim_timer

    ; 4. Check if player steps onto any of the 5 Dungeons or the Central Temple
    ;    (Either walking directly onto the gate + pressing A/START, or touching center trigger!)
@chk_enter:
    ; Check Central Temple at (120, 88), box 28x24
    LDA ow_x
    SEC
    SBC #106
    CMP #36
    BCS @chk_dungeons
    LDA ow_y
    SEC
    SBC #76
    CMP #28
    BCS @chk_dungeons
    ; Standing at Central Temple! Press A or START to enter!
    LDA joy_press
    AND #(BTN_A | BTN_START)
    BNE @enter_temple_now
    JMP @draw_all_sprites
@enter_temple_now:
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #STATE_TEMPLE
    JMP enter_state

@chk_dungeons:
    LDX #$00
@dg_loop:
    LDA ow_x
    SEC
    SBC dung_trig_x, X
    CMP #22
    BCS @dg_next
    LDA ow_y
    SEC
    SBC dung_trig_y, X
    CMP #22
    BCS @dg_next
    ; Player is at Dungeon X (0..4)! Enter on A/START or direct touch when pressing A!
    ; Also auto-trigger if stepping right onto the doorway center!
    LDA joy_press
    AND #(BTN_A | BTN_START)
    BNE @try_enter_dg
    ; Check tight inner doorway collision (10x10) for classic Zelda II walk-in!
    LDA ow_x
    SEC
    SBC dung_inner_x, X
    CMP #10
    BCS @dg_next
    LDA ow_y
    SEC
    SBC dung_inner_y, X
    CMP #10
    BCS @dg_next

@try_enter_dg:
    ; Enforce strict Dungeon Order starting with Dungeon 1 (Top)!
    ; If X > dungeons_cleared -> "YOU SHOULD TRY ANOTHER DUNGEON FIRST" & teleport out!
    TXA
    CMP dungeons_cleared
    BEQ @enter_ok
    BCC @enter_ok           ; Already cleared dungeons can also be revisited if desired

    ; LOCKED DUNGEON! Show exact script message & teleport out onto map!
    LDA #SFX_WARP
    JSR audio_play_sfx
    LDA #110
    STA ow_teleport_timer
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_try_other_1
    STA ptr0
    LDA #>str_try_other_1
    STA ptr0+1
    JSR queue_str_xy

    LDA #2
    STA tmp0
    LDA #27
    STA tmp1
    LDA #<str_try_other_0
    STA ptr0
    LDA #>str_try_other_0
    STA ptr0+1
    JSR queue_str_xy
    JMP @draw_all_sprites

@enter_ok:
    STX cur_dungeon
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    LDA #STATE_DUNGEON
    JMP enter_state

@dg_next:
    INX
    CPX #5
    BNE @dg_loop

@draw_all_sprites:
    ; Draw Player Top-Down Sprite (16x16)
    LDA pl_anim_timer
    AND #$08
    BEQ @pf0
    LDA #4
    JMP @pf_ok
@pf0:
    LDA #0
@pf_ok:
    STA tmp5
    ; TL
    LDA ow_x
    STA tmp0
    LDA ow_y
    STA tmp1
    LDA tmp5
    STA tmp2
    LDA #$00
    STA tmp3
    JSR push_oam
    ; TR
    LDA ow_x
    CLC
    ADC #8
    STA tmp0
    LDA ow_y
    STA tmp1
    LDX tmp5
    INX
    STX tmp2
    LDA #$00
    STA tmp3
    JSR push_oam
    ; BL
    LDA ow_x
    STA tmp0
    LDA ow_y
    CLC
    ADC #8
    STA tmp1
    LDA tmp5
    CLC
    ADC #2
    STA tmp2
    LDA #$00
    STA tmp3
    JSR push_oam
    ; BR
    LDA ow_x
    CLC
    ADC #8
    STA tmp0
    LDA ow_y
    CLC
    ADC #8
    STA tmp1
    LDA tmp5
    CLC
    ADC #3
    STA tmp2
    LDA #$00
    STA tmp3
    JSR push_oam

@draw_orbs_only:
    ; 5. Draw blazing Pulsing Star Orb gliding along the active Pentagram Line toward the next dungeon!
    LDA dungeons_cleared
    CMP #5
    BCC @pulse_next_dung
    ; All 5 cleared -> pulsing golden star beacon right over the Central Temple!
    LDA #124
    STA tmp0
    LDA #80
    STA tmp1
    LDA frame_lo
    AND #$08
    BEQ @tb0
    LDA #8
    JMP @tb1
@tb0:
    LDA #9
@tb1:
    STA tmp2
    LDA #$01
    STA tmp3
    JSR push_oam
    RTS

@pulse_next_dung:
    ; Target beacon over the next unlocked dungeon!
    LDX dungeons_cleared
    LDA dung_beacon_x, X
    STA tmp0
    LDA dung_beacon_y, X
    STA tmp1
    LDA frame_lo
    AND #$08
    BEQ @db0
    LDA #8
    JMP @db1
@db0:
    LDA #9
@db1:
    STA tmp2
    LDA #$01
    STA tmp3
    JSR push_oam

    ; Gliding energy pulse traveling along the active pentagram chord!
    ; If dungeons_cleared == 0: pulse toward Dungeon 1 from Central Temple!
    LDA dungeons_cleared
    BEQ @ret_ow
    SEC
    SBC #$01
    TAX                     ; chord 0..3 guiding from cleared dungeon to next!
    LDA penta_orb_x_lo, X
    STA ptr0
    LDA penta_orb_x_hi, X
    STA ptr0+1
    LDA penta_orb_y_lo, X
    STA ptr1
    LDA penta_orb_y_hi, X
    STA ptr1+1

    LDA frame_lo
    LSR A
    LSR A
    AND #$0F
    TAY
    LDA (ptr0), Y
    SEC
    SBC #4
    STA tmp0
    LDA (ptr1), Y
    SEC
    SBC #4
    STA tmp1
    LDA #8
    STA tmp2
    LDA #$02                ; Fiery red-gold pulse orb!
    STA tmp3
    JSR push_oam
@ret_ow:
    RTS

; Draw magical swirling stars around player while teleporting out of a locked dungeon!
ow_draw_teleport_swirl:
    LDY #$00
@sw_lp:
    LDA frame_lo
    ASL A
    ASL A
    CLC
    ADC swirl_phase, Y
    LSR A
    LSR A
    AND #$07
    TAX
    LDA ow_x
    CLC
    ADC swirl_dx, X
    STA tmp0
    LDA ow_y
    CLC
    ADC swirl_dy, X
    STA tmp1
    LDA #$49                ; sparkle star in CHR_SP_WEAPONS ($40+9)
    STA tmp2
    LDA #$01
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7
    INY
    CPY #4
    BNE @sw_lp
    RTS

swirl_phase: .byte 0, 8, 16, 24
swirl_dx:    .byte 12, 8, 0, 248, 244, 248, 0, 8
swirl_dy:    .byte 0, 8, 12, 8, 0, 248, 244, 248

; ============================================================================
; PPU OVERWORLD DRAWING HELPERS (Called during PPU OFF)
; ============================================================================
ow_draw_terrain:
    ; Draw decorative border mountains & scattered pine woods around outer edges
    LDX #$00
@dec_lp:
    LDA ow_decor_row, X
    CMP #$FF
    BEQ @done
    TAY
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC ow_decor_col, X
    STA PPUADDR
    LDA ow_decor_tile, X
    STA PPUDATA
    INX
    JMP @dec_lp
@done:
    RTS

; Draw one pentagram chord (A = 0..4) into Nametable 0
ow_draw_chord_ppu:
    TAX
    LDA penta_chord_lo, X
    STA ptr0
    LDA penta_chord_hi, X
    STA ptr0+1
    LDY #$00
    LDA (ptr0), Y           ; count of tiles in this chord
    STA tmp6
    INY
@lp:
    BIT PPUSTATUS
    LDA (ptr0), Y           ; PPU hi
    STA PPUADDR
    INY
    LDA (ptr0), Y           ; PPU lo
    STA PPUADDR
    INY
    LDA (ptr0), Y           ; tile ID ($80..$FF)
    STA PPUDATA
    INY
    DEC tmp6
    BNE @lp
    RTS

; Draw Dungeon Gate X (0..4) at its Pentagram Vertex (2x2 tiles + number badge 1..5)
ow_draw_dungeon_gate:
    LDA dung_gate_col, X
    STA tmp0
    LDA dung_gate_row, X
    STA tmp1
    ; Cleared gates use gleaming crown tiles $14..$17; uncleared use $10..$13
    TXA
    CMP dungeons_cleared
    BCC @cleared
    LDA #$10
    JMP @got_base
@cleared:
    LDA #$14
@got_base:
    STA tmp2

    ; Top row of 2x2 gate
    BIT PPUSTATUS
    LDY tmp1
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC tmp0
    STA PPUADDR
    LDA tmp2
    STA PPUDATA
    CLC
    ADC #$01
    STA PPUDATA

    ; Bottom row of 2x2 gate
    BIT PPUSTATUS
    LDY tmp1
    INY
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC tmp0
    STA PPUADDR
    LDA tmp2
    CLC
    ADC #$02
    STA PPUDATA
    CLC
    ADC #$01
    STA PPUDATA

    ; Number label (1..5) right above/beside gate
    BIT PPUSTATUS
    LDY tmp1
    DEY
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC tmp0
    STA PPUADDR
    TXA
    CLC
    ADC #$31                ; tile '1'..'5' in CHR_BG_MAP0
    STA PPUDATA
    RTS

; Draw Central Grand Temple (cols 14..17, rows 10..12)
ow_draw_temple:
    LDA #$20                ; tiles $20..$2B
    STA tmp2
    LDA #10
    STA tmp1
    LDA #3
    STA tmp3
@rlp:
    BIT PPUSTATUS
    LDY tmp1
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    CLC
    ADC #14
    STA PPUADDR
    LDX #4
@clp:
    LDA tmp2
    STA PPUDATA
    INC tmp2
    DEX
    BNE @clp
    INC tmp1
    DEC tmp3
    BNE @rlp
    RTS

ow_setup_attributes:
    ; Set upper map attributes ($23C0-$23E7, 40 bytes):
    ; Default Pal 3 ($FF) so the glowing Pentagram lines shine bright crimson-gold,
    ; with Central Temple in Pal 1 (golden stone) and edges/forests in Pal 0 (deep emerald)!
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$C0
    STA PPUADDR
    LDX #$00
@lp:
    LDA ow_attr_map, X
    STA PPUDATA
    INX
    CPX #40
    BNE @lp
    RTS

; ============================================================================
; OVERWORLD DATA TABLES
; ============================================================================
ow_palette:
    ; BG palettes (shared cleanly with bottom HUD!):
    .byte $0F,$0A,$1A,$30   ; BG0: Overworld forests & crisp white HUD text!
    .byte $0F,$17,$28,$38   ; BG1: Golden Temple & Cleared Gates
    .byte $0F,$00,$10,$30   ; BG2: Stone Mountains & Kitsune Silver-Armor Skeleton HUD!
    .byte $0F,$16,$26,$37   ; BG3: Blazing Pulsing Pentagram Lines!
    ; Sprite palettes:
    .byte $0F,$04,$28,$37   ; SP0: Appealing Human Heroine (purple hair/tunic, gold trim, warm peach skin!)
    .byte $0F,$17,$28,$30   ; SP1: Golden Beacon Star
    .byte $0F,$16,$27,$38   ; SP2: Fiery Pentagram Pulse Orb
    .byte $0F,$00,$10,$30   ; SP3: Silver sparkles

; Note: Overwrite BG0 to readable gold-green/white so HUD text is crisp!
; Wait: in draw_kitsune_hud_ppu, left HUD uses BG0! Let's ensure BG0 color 3 = $30 (bright white)!
; Fix ow_palette BG0 inline right below by patching? Even better, define clean BG0 = $0F,$0A,$1A,$30!
; (Green trees use colors 1-2, HUD text uses color 3 = crisp white + color 1 shadow!)

penta_pulse_col:
    .byte $16, $26, $27, $37, $38, $37, $27, $26

; 5 Dungeon Pentagram Vertices (Top, Bot-Right, Top-Left, Top-Right, Bot-Left)
dung_gate_col:  .byte 15, 23, 5, 25, 7
dung_gate_row:  .byte 2,  18, 7, 7,  18
dung_trig_x:    .byte 112, 176, 32, 192, 48
dung_trig_y:    .byte 10,  136, 48, 48,  136
dung_inner_x:   .byte 118, 182, 38, 198, 54
dung_inner_y:   .byte 14,  140, 52, 52,  140
dung_beacon_x:  .byte 124, 188, 44, 204, 60
dung_beacon_y:  .byte 6,   134, 46, 46,  134

; Terrain border decorations (mountains & trees framing the pentagram)
ow_decor_row:
    .byte 1,1,1,1, 2,2, 3,3, 4,4, 10,11, 12,13, 19,19, 20,20, 20,20, $FF
ow_decor_col:
    .byte 2,4,27,29, 3,28, 2,29, 1,30, 2,29, 1,30, 2,29, 3,14,17,28
ow_decor_tile:
    .byte $03,$03,$03,$03, $02,$02, $02,$02, $03,$03, $02,$02, $03,$03, $02,$02, $03,$01,$01,$03

ow_attr_map:
    ; 5 attribute rows (rows 0..19) x 8 bytes = 40 bytes
    .byte $00,$00,$00,$55,$55,$00,$00,$00   ; rows 0..3 (D1 gate golden in center)
    .byte $00,$55,$FF,$FF,$FF,$FF,$55,$00   ; rows 4..7 (D3/D4 gates & pentagram lines!)
    .byte $00,$FF,$FF,$55,$55,$FF,$FF,$00   ; rows 8..11 (Central Temple golden!)
    .byte $00,$FF,$FF,$55,$55,$FF,$FF,$00   ; rows 12..15 (Lower pentagram lines)
    .byte $00,$55,$FF,$FF,$FF,$FF,$55,$00   ; rows 16..19 (D5/D2 gates)

str_ow_next:      .asciiz "FOLLOW THE PULSING LINE"
str_ow_temple_go: .asciiz "10 SCROLLS! GO TO TEMPLE"
str_try_other_0:  .asciiz "YOU SHOULD TRY ANOTHER "
str_try_other_1:  .asciiz "DUNGEON FIRST!         "
