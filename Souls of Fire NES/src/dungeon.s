; ============================================================================
; SOULS OF FIRE - Side-Scrolling Dungeon Engine (PRG BANK 2, $8000-$9FFF)
; Zelda II / Castlevania action-platforming across 5 x 24-room Dungeons!
; ============================================================================

.macpack longbranch
.include "constants.inc"
.include "ram.inc"

.import wait_nmi, ppu_off, ppu_on, clear_nt, push_oam, load_palette
.import set_prg1, set_chr_r0, set_chr_r1, set_chr_r2, set_chr_r3, set_chr_r4, set_chr_r5
.import draw_str_nt_xy, queue_str_xy, draw_kitsune_hud_ppu, update_kitsune_hud_vram
.import enter_state, audio_play_song, audio_play_sfx, next_rng, row_nt_lo, row_nt_hi, ascii_to_tile

.export dungeon_init, dungeon_update

.segment "BANK2"

; Fixed offsets inside Dungeon Data Bank ($A000-$BFFF)
DUNG_HDR_BASE   = $A000
DUNG_META_BASE  = $A024     ; 24 x 16 = 384 bytes
DUNG_GRID_BASE  = $A1A4     ; 24 x 88 = 2112 bytes

; ============================================================================
; DUNGEON ENTRY INITIALIZATION
; ============================================================================
dungeon_init:
    ; Map this dungeon's PRG Data Bank into $A000-$BFFF
    LDA cur_dungeon
    CLC
    ADC #PRG_DUNG1_DATA
    JSR set_prg1

    LDA #$00
    STA room_id
    STA chk_room_id
    STA boss_active
    STA boss_dead
    STA dung_scrolls_got
    STA sub_state           ; 0=active play, 1=paused, 2=victory armor ceremony!
    STA pl_vx
    STA pl_vy
    STA pl_facing
    STA pl_on_ladder
    STA pl_invuln
    STA pl_atk_timer
    STA pl_cast_timer
    STA banner_timer

    ; Check if scrolls for this dungeon were already collected earlier
    JSR dung_sync_scroll_flags

    ; Full HP & MP on dungeon entry
    LDA pl_max_hp
    STA pl_hp
    LDA pl_max_mp
    STA pl_mp

    ; Spawn player near left side of Room 0
    LDA #28
    STA pl_x
    STA chk_x
    LDA #136
    STA pl_y
    STA chk_y

    ; Setup Sprite CHR Banks:
    ;   R2 ($1000, tiles $00..$3F) = Progressive Gold Armor Player!
    ;   R3 ($1400, tiles $40..$7F) = Sword slash, fireballs, scrolls, hearts
    ;   R4 ($1800, tiles $80..$BF) = This dungeon's unique Enemy Race + Guardian!
    LDA dungeons_cleared
    CMP #6
    BCC @ok_arm
    LDA #5
@ok_arm:
    CLC
    ADC #CHR_SP_PL_0
    JSR set_chr_r2

    LDA #CHR_SP_WEAPONS
    JSR set_chr_r3

    LDA DUNG_HDR_BASE + 1   ; enemy_chr (40..44)
    JSR set_chr_r4
    LDA #CHR_SP_WEAPONS
    JSR set_chr_r5

    ; Setup HUD CHR banks for MMC3 IRQ split
    LDA #CHR_BG_FONT
    STA hud_bg0_chr
    LDA #CHR_BG_KITSUNE
    STA hud_bg1_chr

    ; Play Dungeon Theme
    LDA DUNG_HDR_BASE + 2   ; song_id (3 or 4)
    JSR audio_play_song

    ; Load & Render Room 0!
    JSR dung_load_room
    RTS

; Sync dung_scrolls_got bits 0..1 with global scrolls_mask_lo/hi for cur_dungeon
dung_sync_scroll_flags:
    LDA #$00
    STA dung_scrolls_got
    ; Scroll 1 global index = cur_dungeon * 2
    LDA cur_dungeon
    ASL A
    JSR test_scroll_bit
    BEQ @chk_s2
    LDA dung_scrolls_got
    ORA #$01
    STA dung_scrolls_got
@chk_s2:
    LDA cur_dungeon
    ASL A
    CLC
    ADC #$01
    JSR test_scroll_bit
    BEQ @done
    LDA dung_scrolls_got
    ORA #$02
    STA dung_scrolls_got
@done:
    RTS

; Test scroll bit A (0..9) -> returns Z=0 if set, Z=1 if clear
test_scroll_bit:
    CMP #8
    BCS @hi
    TAX
    LDA bit_mask_tbl, X
    AND scrolls_mask_lo
    RTS
@hi:
    SEC
    SBC #8
    TAX
    LDA bit_mask_tbl, X
    AND scrolls_mask_hi
    RTS

; Set scroll bit A (0..9) and increment scrolls_total if newly collected!
set_scroll_bit:
    STA tmp6
    JSR test_scroll_bit
    BNE @already
    LDA tmp6
    CMP #8
    BCS @set_hi
    TAX
    LDA bit_mask_tbl, X
    ORA scrolls_mask_lo
    STA scrolls_mask_lo
    JMP @inc_tot
@set_hi:
    SEC
    SBC #8
    TAX
    LDA bit_mask_tbl, X
    ORA scrolls_mask_hi
    STA scrolls_mask_hi
@inc_tot:
    INC scrolls_total
@already:
    RTS

bit_mask_tbl:
    .byte $01, $02, $04, $08, $10, $20, $40, $80

; ============================================================================
; LOAD & RENDER ROOM (room_id = 0..23)
; ============================================================================
dung_load_room:
    JSR ppu_off
    JSR clear_nt

    ; Ensure correct Dungeon Data Bank is mapped at $A000
    LDA cur_dungeon
    CLC
    ADC #PRG_DUNG1_DATA
    JSR set_prg1

    LDA #$00
    STA scroll_x
    STA scroll_y
    STA scroll_nt
    STA boss_active
    ; Clear active fireballs, enemy projectiles, drops, enemies
    LDX #MAX_FIREBALLS-1
@cfb:
    STA fb_active, X
    DEX
    BPL @cfb
    LDX #MAX_EPROJS-1
@cep:
    STA ep_active, X
    DEX
    BPL @cep
    STA drop_active
    STA drop_active+1
    LDX #MAX_ENEMIES-1
@cen:
    STA en_type, X
    DEX
    BPL @cen

    ; Set Dungeon BG CHR bank (tileset from header)
    LDA DUNG_HDR_BASE + 0
    JSR set_chr_r0
    LDA #CHR_BG_FONT
    JSR set_chr_r1

    ; Load Dungeon-specific Palette (BG + Enemy Race colors!)
    LDX cur_dungeon
    LDA dung_pal_lo, X
    STA ptr0
    LDA dung_pal_hi, X
    STA ptr0+1
    JSR load_palette

    ; --- 1. Read 16-byte Room Metadata (DUNG_META_BASE + room_id * 16) ---
    LDA #$00
    STA ptr0+1
    LDA room_id
    ASL A
    ASL A
    ASL A
    ASL A
    ROL ptr0+1
    CLC
    ADC #<DUNG_META_BASE
    STA ptr0
    LDA ptr0+1
    ADC #>DUNG_META_BASE
    STA ptr0+1

    LDY #$00
    LDA (ptr0), Y
    STA room_exit_l
    INY
    LDA (ptr0), Y
    STA room_exit_r
    INY
    LDA (ptr0), Y
    STA room_exit_u
    INY
    LDA (ptr0), Y
    STA room_exit_d
    INY
    LDA (ptr0), Y
    STA room_flags

    ; Spawn up to 3 room enemies from meta bytes 5..13!
    ; Also clear horizontal velocity & grant brief safe arrival grace so nothing ever hits on spawn!
    LDA #$00
    STA pl_vx
    STA pl_x_sub
    LDA #30
    STA pl_invuln

    LDX #$00                ; enemy slot 0..2
    LDY #5
@sp_lp:
    LDA (ptr0), Y           ; type (0..4)
    BEQ @sp_next
    ; If Guardian boss and boss already defeated, skip spawning boss!
    CMP #4
    BNE @do_sp
    LDA boss_dead
    BNE @sp_next
    LDA #4
@do_sp:
    STA en_type, X
    INY
    LDA (ptr0), Y           ; x
    STA en_x, X
    INY
    LDA (ptr0), Y           ; y
    STA en_y, X
    INY
    ; Runtime safety check: if regular enemy spawned within 48px of player entry, disable it so zero cheap damage!
    LDA en_type, X
    CMP #4
    BEQ @safe_ok
    LDA en_x, X
    SEC
    SBC pl_x
    CLC
    ADC #48
    CMP #96
    BCS @safe_ok
    LDA #$00
    STA en_type, X
    JMP @sp_adv
@safe_ok:
    LDA #$00
    STA en_vx, X
    STA en_vy, X
    STA en_state, X
    STA en_hurt, X
    LDA #$01
    STA en_facing, X
    LDA #95                 ; Generous initial delay so no enemy leaps/shoots on room entry!
    STA en_timer, X

    ; Assign HP based on enemy type + dungeon difficulty scaling!
    LDA en_type, X
    CMP #4
    BEQ @boss_hp
    ; Regular enemy HP = 2 + (cur_dungeon >> 1)
    LDA cur_dungeon
    LSR A
    CLC
    ADC #2
    STA en_hp, X
    JMP @sp_adv
@boss_hp:
    ; Towering Dungeon Guardian HP = 10 + cur_dungeon * 2
    LDA cur_dungeon
    ASL A
    CLC
    ADC #10
    STA en_hp, X
    STA boss_hp
    STA boss_max_hp
    LDA #$01
    STA boss_active
    ; Switch music to intense Guardian Boss Theme!
    LDA #SONG_BOSS
    JSR audio_play_song
    JMP @sp_adv

@sp_next:
    INY
    INY
    INY
@sp_adv:
    INX
    CPX #3
    jne @sp_lp

    ; --- 2. Unpack 88-byte Nibble-Packed Room Grid -> 176-byte room_grid ---
    ; Compute offset = room_id * 88 = room_id * 64 + room_id * 16 + room_id * 8
    LDA #$00
    STA ptr1+1
    LDA room_id
    ASL A                   ; *2
    ASL A                   ; *4
    ASL A                   ; *8
    STA tmp0                ; lo(*8)
    LDA #$00
    ROL A
    STA tmp1                ; hi(*8)
    ; *16 = *8 * 2
    LDA tmp0
    ASL A
    STA tmp2
    LDA tmp1
    ROL A
    STA tmp3
    ; *64 = *16 * 4
    LDA tmp2
    ASL A
    ROL tmp3
    ASL A
    ROL tmp3
    ; Wait: let's compute clean 16-bit room_id * 88 in a tiny loop (only 24 max -> ~100 cycles!)
    LDA #<DUNG_GRID_BASE
    STA ptr1
    LDA #>DUNG_GRID_BASE
    STA ptr1+1
    LDX room_id
    BEQ @grid_ready
@add88:
    LDA ptr1
    CLC
    ADC #88
    STA ptr1
    BCC @nc88
    INC ptr1+1
@nc88:
    DEX
    BNE @add88
@grid_ready:

    LDY #$00                ; source byte 0..87
    LDX #$00                ; dest byte 0..175
@unpk:
    LDA (ptr1), Y
    LSR A
    LSR A
    LSR A
    LSR A
    STA room_grid, X
    INX
    LDA (ptr1), Y
    AND #$0F
    STA room_grid, X
    INX
    INY
    CPY #88
    BNE @unpk

    ; If sword already taken in D1 Room 1, clear sword pedestal to pillar/air
    LDA has_sword
    BEQ @chk_sc1
    LDX #175
@clr_sw:
    LDA room_grid, X
    CMP #MT_SWORD_PED
    BNE @ns
    LDA #MT_AIR
    STA room_grid, X
@ns:
    DEX
    BPL @clr_sw
@chk_sc1:
    ; If scroll 1 already taken in Room 8, clear pedestal
    LDA room_flags
    AND #$02
    BEQ @render_nt
    LDA dung_scrolls_got
    AND #$01
    BEQ @render_nt
    LDX #175
@clr_sc:
    LDA room_grid, X
    CMP #MT_SCROLL_PED
    BNE @nsc
    LDA #MT_AIR
    STA room_grid, X
@nsc:
    DEX
    BPL @clr_sc

@render_nt:
    ; --- 3. Render 16x11 Metatiles to Nametable 0 (rows 0..21) ---
    LDA #$00
    STA tmp4                ; metatile row 0..10
    STA tmp5                ; index into room_grid (0..175)
@mr_lp:
    ; Top 8px row of metatiles (screen row = tmp4 * 2)
    LDA tmp4
    ASL A
    TAY
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    STA PPUADDR

    LDX tmp5
    LDA #16
    STA tmp6
@mc_top:
    LDA room_grid, X
    ASL A
    ASL A                   ; mt * 4 = TL tile
    STA PPUDATA
    CLC
    ADC #$01                ; TR tile
    STA PPUDATA
    INX
    DEC tmp6
    BNE @mc_top

    ; Bottom 8px row of metatiles (screen row = tmp4 * 2 + 1)
    LDA tmp4
    ASL A
    CLC
    ADC #$01
    TAY
    BIT PPUSTATUS
    LDA row_nt_hi, Y
    STA PPUADDR
    LDA row_nt_lo, Y
    STA PPUADDR

    LDX tmp5
    LDA #16
    STA tmp6
@mc_bot:
    LDA room_grid, X
    ASL A
    ASL A
    CLC
    ADC #$02                ; BL tile
    STA PPUDATA
    CLC
    ADC #$01                ; BR tile
    STA PPUDATA
    INX
    DEC tmp6
    BNE @mc_bot

    LDA tmp5
    CLC
    ADC #16
    STA tmp5
    INC tmp4
    LDA tmp4
    CMP #11
    BNE @mr_lp

    ; --- 4. Write Room Attribute Table ($23C0-$23E7) based on Metatile Palettes! ---
    ; Pal 0 = main bricks/floors, Pal 1 = torches/scrolls/sword/checkpoints (golden fire!),
    ; Pal 2 = pillars/ladders/spikes (silver steel!), Pal 3 = lava/water/hazards!
    BIT PPUSTATUS
    LDA #$23
    STA PPUADDR
    LDA #$C0
    STA PPUADDR
    LDA #$00
    STA tmp4                ; attr row 0..4 (each covers 2 metatile rows: y=r*2, r*2+1)
@ar_lp:
    LDA #$00
    STA tmp5                ; attr col 0..7 (each covers 2 metatile cols: x=c*2, c*2+1)
@ac_lp:
    ; Compute index = (tmp4*2)*16 + tmp5*2 = tmp4*32 + tmp5*2
    LDA tmp4
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    CLC
    ADC tmp5
    ADC tmp5
    TAX                     ; TL metatile index

    ; Pack TL | (TR<<2) | (BL<<4) | (BR<<6)
    LDA room_grid, X
    TAY
    LDA mt_pal_tbl, Y
    STA tmp0                ; TL
    LDA room_grid+1, X
    TAY
    LDA mt_pal_tbl, Y
    ASL A
    ASL A
    ORA tmp0
    STA tmp0                ; TL|TR
    ; Row+1 only valid if tmp4*2 + 1 < 11 (always true for tmp4 = 0..4!)
    TXA
    CLC
    ADC #16
    TAX
    LDA room_grid, X
    TAY
    LDA mt_pal_tbl, Y
    ASL A
    ASL A
    ASL A
    ASL A
    ORA tmp0
    STA tmp0
    LDA room_grid+1, X
    TAY
    LDA mt_pal_tbl, Y
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ORA tmp0
    STA PPUDATA

    INC tmp5
    LDA tmp5
    CMP #8
    BNE @ac_lp
    INC tmp4
    LDA tmp4
    CMP #5
    BNE @ar_lp

    ; --- 5. Draw Bottom HUD & Kitsune Silver-Armor Skeleton (rows 23..29)! ---
    JSR draw_kitsune_hud_ppu

    ; Show Dungeon Name & Room Progress ("RM 01/24") in HUD row 28
    LDX #2
    LDY #28
    LDA #<DUNG_HDR_BASE + 4
    STA ptr0
    LDA #>DUNG_HDR_BASE + 4
    STA ptr0+1
    ; Print first 14 chars of dungeon name + room number
    BIT PPUSTATUS
    LDA row_nt_hi + 28
    STA PPUADDR
    LDA row_nt_lo + 28
    CLC
    ADC #2
    STA PPUADDR
    LDY #$00
@dn_lp:
    LDA DUNG_HDR_BASE + 4, Y
    SEC
    SBC #$20
    TAX
    LDA ascii_to_tile, X
    STA PPUDATA
    INY
    CPY #15
    BNE @dn_lp

    ; Room number: " R" + 2 digits (room_id + 1)
    LDA #$20
    STA PPUDATA
    LDA #$32                ; 'R'
    STA PPUDATA
    LDA room_id
    CLC
    ADC #$01
    LDX #$00
@div10:
    CMP #10
    BCC @got_d
    SEC
    SBC #10
    INX
    JMP @div10
@got_d:
    PHA
    TXA
    CLC
    ADC #$10
    STA PPUDATA
    PLA
    CLC
    ADC #$10
    STA PPUDATA

    ; Arm MMC3 Scanline IRQ HUD Split at scanline 183!
    LDA #HUD_SPLIT_LINE
    STA irq_split_line
    LDA #$01
    STA irq_enable_flag

    JSR ppu_on
    JSR update_kitsune_hud_vram
    RTS

; Palette assignment for each metatile 0..15:
; 0=stone/brick, 1=gold/fire/shrines, 2=steel/ladder/spikes, 3=lava/water
mt_pal_tbl:
    .byte 0, 0, 0, 2, 2, 2, 2, 1, 1, 1, 2, 2, 3, 1, 1, 1

; ============================================================================
; DUNGEON PER-FRAME UPDATE
; ============================================================================
dungeon_update:
    ; Keep Dungeon Data Bank active at $A000
    LDA cur_dungeon
    CLC
    ADC #PRG_DUNG1_DATA
    JSR set_prg1

    LDA sub_state
    BEQ @play_frame
    CMP #1
    BEQ @paused_frame
    JMP dung_victory_update

@paused_frame:
    ; Press START to resume, SELECT to return to Pentagram Overworld!
    LDA joy_press
    AND #BTN_START
    BEQ @chk_ow_ret
    LDA #$00
    STA sub_state
    STA mus_paused
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    JMP @draw_scene
@chk_ow_ret:
    LDA joy_press
    AND #BTN_SELECT
    BEQ @draw_scene
    LDA #$00
    STA mus_paused
    LDA #120
    STA ow_x
    LDA #114
    STA ow_y
    LDA #SFX_WARP
    JSR audio_play_sfx
    LDA #STATE_OVERWORLD
    JMP enter_state

@play_frame:
    ; Check START -> Pause
    LDA joy_press
    AND #BTN_START
    BEQ @no_pause
    LDA #1
    STA sub_state
    STA mus_paused
    LDA #SFX_CURSOR
    JSR audio_play_sfx
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_paused
    STA ptr0
    LDA #>str_paused
    STA ptr0+1
    JSR queue_str_xy
    JMP @draw_scene
@no_pause:

    ; Subtle MP regeneration every 128 frames so player always has fireballs!
    LDA frame_lo
    AND #$7F
    BNE @no_mp_reg
    LDA pl_mp
    CMP pl_max_mp
    BCS @no_mp_reg
    INC pl_mp
    LDA #$01
    STA hud_dirty
@no_mp_reg:

    ; Banner countdown
    LDA banner_timer
    BEQ @no_ban
    DEC banner_timer
@no_ban:

    ; 1. Update Player Movement, Jumping, Ladders, Sword & Fireballs!
    JSR dung_update_player
    ; Check if room transition happened inside player update (if state changed, bail)
    LDA game_state
    CMP #STATE_DUNGEON
    BEQ @still_dung
    RTS
@still_dung:

    ; 2. Update Player Fireballs
    JSR dung_update_fireballs

    ; 3. Update Enemies & Dungeon Guardian AI + Combat Collisions!
    JSR dung_update_enemies

    ; 4. Update Enemy Projectiles & Drops
    JSR dung_update_eprojs
    JSR dung_update_drops

    ; 5. Refresh HUD if HP/MP/Scrolls/Sword changed
    LDA hud_dirty
    BEQ @draw_scene
    LDA #$00
    STA hud_dirty
    JSR update_kitsune_hud_vram

@draw_scene:
    ; Render all Dungeon Sprites (Player, Sword Slash, Fireballs, Enemies, Boss, Scroll 2, Drops!)
    JSR dung_draw_sprites
    RTS

; ============================================================================
; PLAYER PHYSICS, COLLISION, COMBAT & ROOM EXITS
; ============================================================================
dung_update_player:
    ; Invulnerability & attack timers
    LDA pl_invuln
    BEQ @ni
    DEC pl_invuln
@ni:
    LDA pl_atk_timer
    BEQ @na
    DEC pl_atk_timer
@na:
    LDA pl_cast_timer
    BEQ @nc
    DEC pl_cast_timer
@nc:

    ; --- Check if standing on a Ladder tile ---
    LDA pl_x
    CLC
    ADC #8
    STA tmp0
    LDA pl_y
    CLC
    ADC #12
    STA tmp1
    JSR get_mt_at_xy
    CMP #MT_LADDER
    BEQ @near_lad
    CMP #MT_EXIT_UP
    BEQ @near_lad
    CMP #MT_EXIT_DN
    BEQ @near_lad
    LDA #$00
    STA pl_on_ladder
    JMP @horiz_move

@near_lad:
    LDA joy_curr
    AND #(BTN_UP | BTN_DOWN)
    BEQ @horiz_move
    LDA #$01
    STA pl_on_ladder
    LDA #$00
    STA pl_vy

@horiz_move:
    ; --- CALM, HUMAN-FRIENDLY MOMENTUM (pl_vx in quarter-pixels: -6..+6 => max 1.5 px/frame!) ---
    ; Gentle acceleration (+0.25 px/f every 4 frames = 0.4s ramp-up) with responsive braking & smooth glide!
    LDA joy_curr
    AND #BTN_LEFT
    BEQ @acc_r
    LDA #$01
    STA pl_facing
    ; If moving right (braking), brake every 2nd frame; otherwise accelerate gently every 4th frame!
    LDA pl_vx
    BPL @brake_l
    LDA frame_lo
    AND #$03
    BNE @apply_vx
    LDA pl_vx
    CMP #$FA                ; already at -6 (-1.5 px/frame)?
    BEQ @apply_vx
    CMP #$FB
    BCC @apply_vx
    DEC pl_vx
    JMP @apply_vx
@brake_l:
    LDA frame_lo
    AND #$01
    BNE @apply_vx
    DEC pl_vx
    JMP @apply_vx

@acc_r:
    LDA joy_curr
    AND #BTN_RIGHT
    BEQ @decel_vx
    LDA #$00
    STA pl_facing
    ; If moving left (braking), brake every 2nd frame; otherwise accelerate gently every 4th frame!
    LDA pl_vx
    BMI @brake_r
    LDA frame_lo
    AND #$03
    BNE @apply_vx
    LDA pl_vx
    CMP #6                  ; max +6 (+1.5 px/frame)
    BCS @apply_vx
    INC pl_vx
    JMP @apply_vx
@brake_r:
    LDA frame_lo
    AND #$01
    BNE @apply_vx
    INC pl_vx
    JMP @apply_vx

@decel_vx:
    ; Smooth, controlled momentum glide (~10px natural follow-through, never icy!)
    LDA frame_lo
    AND #$01
    BNE @apply_vx
    LDA pl_vx
    BEQ @apply_vx
    BMI @fric_neg
    DEC pl_vx
    JMP @apply_vx
@fric_neg:
    INC pl_vx

@apply_vx:
    ; Convert signed quarter-pixel pl_vx into whole pixel delta this frame via pl_x_sub!
    LDA pl_vx
    jeq @vert_move
    jmi @mv_left_mom

    ; --- Moving Right (pl_vx > 0) ---
    ; Add pl_vx * 64 to pl_x_sub (each 256 = 1 pixel -> pl_vx=4 gives 1.0 px/f, pl_vx=9 gives 2.25 px/f!)
    LDA #$00
    STA tmp5                ; whole pixel step 0..2
    LDA pl_vx
@mr_sub:
    CMP #4
    BCC @mr_frac
    SEC
    SBC #4
    INC tmp5
    JMP @mr_sub
@mr_frac:
    ; Remainder (0..3) * 64 added to pl_x_sub
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    CLC
    ADC pl_x_sub
    STA pl_x_sub
    BCC @mr_do
    INC tmp5
@mr_do:
    LDA tmp5
    jeq @vert_move
    LDA pl_x
    CLC
    ADC tmp5
    CMP #236
    BCC @chk_wr
    ; Hit Right screen edge! Check Right Room Exit!
    LDA room_exit_r
    CMP #255
    BEQ @clamp_r
    STA room_id
    LDA #16
    STA pl_x
    JSR dung_load_room
    RTS
@clamp_r:
    LDA #$00
    STA pl_vx
    LDA #236
    JMP @set_xr
@chk_wr:
    STA tmp6
    CLC
    ADC #13
    STA tmp0
    LDA pl_y
    CLC
    ADC #6
    STA tmp1
    JSR is_mt_solid
    BNE @stop_xr
    LDA tmp6
    CLC
    ADC #13
    STA tmp0
    LDA pl_y
    CLC
    ADC #20
    STA tmp1
    JSR is_mt_solid
    BNE @stop_xr
    LDA tmp6
@set_xr:
    STA pl_x
    INC pl_anim_timer
    JMP @vert_move
@stop_xr:
    LDA #$00
    STA pl_vx
    JMP @vert_move

@mv_left_mom:
    ; --- Moving Left (pl_vx < 0) ---
    LDA #$00
    STA tmp5
    LDA pl_vx
    EOR #$FF
    CLC
    ADC #$01                ; abs(pl_vx) = 1..9
@ml_sub:
    CMP #4
    BCC @ml_frac
    SEC
    SBC #4
    INC tmp5
    JMP @ml_sub
@ml_frac:
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    CLC
    ADC pl_x_sub
    STA pl_x_sub
    BCC @ml_do
    INC tmp5
@ml_do:
    LDA tmp5
    jeq @vert_move
    LDA pl_x
    SEC
    SBC tmp5
    CMP #4
    BCS @chk_wl
    ; Hit Left screen edge! Check Left Room Exit!
    LDA room_exit_l
    CMP #255
    BEQ @clamp_l
    STA room_id
    LDA #224
    STA pl_x
    JSR dung_load_room
    RTS
@clamp_l:
    LDA #$00
    STA pl_vx
    LDA #4
    JMP @set_xl
@chk_wl:
    STA tmp6
    CLC
    ADC #2
    STA tmp0
    LDA pl_y
    CLC
    ADC #6
    STA tmp1
    JSR is_mt_solid
    BNE @stop_xl
    LDA tmp6
    CLC
    ADC #2
    STA tmp0
    LDA pl_y
    CLC
    ADC #20
    STA tmp1
    JSR is_mt_solid
    BNE @stop_xl
    LDA tmp6
@set_xl:
    STA pl_x
    INC pl_anim_timer
    JMP @vert_move
@stop_xl:
    LDA #$00
    STA pl_vx

@vert_move:
    ; --- Ladder Climbing ---
    LDA pl_on_ladder
    BEQ @do_gravity
    LDA joy_curr
    AND #BTN_UP
    BEQ @lad_dn
    LDA pl_y
    SEC
    SBC #2
    CMP #8
    BCS @set_ly_u
    ; Top vertical exit! Center player cleanly on ladder shaft (X=128)
    LDA room_exit_u
    CMP #255
    BEQ @set_ly_u
    STA room_id
    LDA #128
    STA pl_x
    LDA #132
    STA pl_y
    JSR dung_load_room
    RTS
@set_ly_u:
    STA pl_y
    INC pl_anim_timer
    JMP @chk_attack
@lad_dn:
    LDA joy_curr
    AND #BTN_DOWN
    BEQ @chk_lad_jump
    LDA pl_y
    CLC
    ADC #2
    CMP #150
    BCC @set_ly_d
    ; Bottom vertical exit! Center player cleanly on ladder shaft (X=128)
    LDA room_exit_d
    CMP #255
    BEQ @set_ly_d
    STA room_id
    LDA #128
    STA pl_x
    LDA #18
    STA pl_y
    JSR dung_load_room
    RTS
@set_ly_d:
    STA pl_y
    INC pl_anim_timer
@chk_lad_jump:
    LDA joy_press
    AND #BTN_A
    jeq @chk_attack
    LDA #$00
    STA pl_on_ladder
    LDA #$FA                ; -6 generous jump off ladder
    STA pl_vy
    LDA #SFX_JUMP
    JSR audio_play_sfx
    JMP @chk_attack

@do_gravity:
    ; Maintain 8-frame Coyote Time so human players can jump slightly after stepping off a ledge!
    LDA pl_on_ground
    BEQ @dec_coyote
    LDA #8
    STA pl_jump_hold        ; pl_jump_hold = Coyote Time counter!
    JMP @chk_jump
@dec_coyote:
    LDA pl_jump_hold
    BEQ @chk_jump
    DEC pl_jump_hold

@chk_jump:
    ; Jump initiation when on ground OR within Coyote Time!
    LDA pl_jump_hold
    BEQ @in_air
    LDA joy_press
    AND #BTN_A
    BEQ @in_air
    LDA #$FA                ; -6 strong high & far jump!
    STA pl_vy
    LDA #$00
    STA pl_on_ground
    STA pl_jump_hold
    STA pl_y_sub
    LDA #SFX_JUMP
    JSR audio_play_sfx

@in_air:
    ; Variable jump cut if A released while rising fast
    LDA pl_vy
    BPL @apply_grav
    LDA joy_curr
    AND #BTN_A
    BNE @apply_grav
    LDA pl_vy
    CMP #$FE
    BPL @apply_grav
    LDA #$FE                ; gentle upward cut
    STA pl_vy

@apply_grav:
    ; Long, gentle, floaty jump & slow controlled fall for human players:
    ; Rising with A held: gravity every 4 frames; Rising A released: every 3 frames;
    ; Falling (pl_vy >= 0): gravity every 6 frames & gentle max fall speed = +2 px/frame!
    INC pl_y_sub
    LDA pl_vy
    BPL @grav_fall
    LDA joy_curr
    AND #BTN_A
    BEQ @grav_rise_cut
    LDA pl_y_sub
    CMP #4
    BCC @move_y
    JMP @do_grav_inc
@grav_rise_cut:
    LDA pl_y_sub
    CMP #3
    BCC @move_y
    JMP @do_grav_inc
@grav_fall:
    LDA pl_y_sub
    CMP #6
    BCC @move_y
@do_grav_inc:
    LDA #$00
    STA pl_y_sub
    LDA pl_vy
    CLC
    ADC #$01
    CMP #$02                ; slow, gentle terminal fall speed = +2 px/frame!
    BMI @st_vy
    CMP #$80
    BCS @st_vy              ; negative velocity still rising
    LDA #$02
@st_vy:
    STA pl_vy

@move_y:
    LDA pl_vy
    jeq @chk_ground_feet
    BMI @moving_up

    ; --- Falling Down (pl_vy > 0) ---
    LDA pl_y
    CLC
    ADC pl_vy
    CMP #160
    BCC @chk_floor_hit
    ; Check downward shaft exit before abyss hazard!
    LDA room_exit_d
    CMP #255
    BEQ @pit_hurt
    STA room_id
    LDA #128
    STA pl_x
    LDA #16
    STA pl_y
    JSR dung_load_room
    RTS
@pit_hurt:
    ; Fell into lava/water pit! Hurt player and bounce back up!
    JSR dung_hurt_player
    LDA #$F8
    STA pl_vy
    LDA #144
    STA pl_y
    JMP @chk_attack

@chk_floor_hit:
    STA tmp6
    ; Check feet at (pl_x+4, tmp6+23) and (pl_x+11, tmp6+23)
    LDA pl_x
    CLC
    ADC #4
    STA tmp0
    LDA tmp6
    CLC
    ADC #23
    STA tmp1
    JSR is_mt_standable
    BNE @landed
    LDA pl_x
    CLC
    ADC #11
    STA tmp0
    LDA tmp6
    CLC
    ADC #23
    STA tmp1
    JSR is_mt_standable
    BNE @landed
    LDA tmp6
    STA pl_y
    LDA #$00
    STA pl_on_ground
    JMP @chk_attack

@landed:
    ; Snap cleanly to top of metatile!
    LDA tmp6
    CLC
    ADC #23
    AND #$F0
    SEC
    SBC #23
    STA pl_y
    LDA #$00
    STA pl_vy
    LDA #$01
    STA pl_on_ground
    JMP @chk_attack

@moving_up:
    ; --- Rising Up (pl_vy < 0) ---
    LDA pl_y
    CLC
    ADC pl_vy
    CMP #12
    BCS @chk_ceil
    LDA #12
    STA pl_y
    LDA #$00
    STA pl_vy
    JMP @chk_attack
@chk_ceil:
    STA tmp6
    LDA pl_x
    CLC
    ADC #4
    STA tmp0
    LDA tmp6
    CLC
    ADC #2
    STA tmp1
    JSR is_mt_solid
    BNE @hit_ceil
    LDA pl_x
    CLC
    ADC #11
    STA tmp0
    LDA tmp6
    CLC
    ADC #2
    STA tmp1
    JSR is_mt_solid
    BNE @hit_ceil
    LDA tmp6
    STA pl_y
    LDA #$00
    STA pl_on_ground
    JMP @chk_attack
@hit_ceil:
    LDA #$00
    STA pl_vy
    JMP @chk_attack

@chk_ground_feet:
    ; Check if ground disappeared beneath feet
    LDA pl_x
    CLC
    ADC #4
    STA tmp0
    LDA pl_y
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    BNE @still_gnd
    LDA pl_x
    CLC
    ADC #11
    STA tmp0
    LDA pl_y
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    BNE @still_gnd
    LDA #$00
    STA pl_on_ground
@still_gnd:

    ; --- ATTACKS: SWORD SLASH & MAGIC FIREBALLS! ---
@chk_attack:
    ; Check SELECT -> Cast Magic Fireball directly!
    LDA joy_press
    AND #BTN_SELECT
    BNE @try_fireball

    ; Check B button:
    ;   - If UP held -> Cast Magic Fireball!
    ;   - Else if has_sword == 1 -> Sword Slash!
    ;   - Else (before finding Sword in D1) -> Cast Magic Fireball!
    LDA joy_press
    AND #BTN_B
    BEQ @chk_interact
    LDA joy_curr
    AND #BTN_UP
    BNE @try_fireball
    LDA has_sword
    BEQ @try_fireball
    ; SWORD SLASH!
    LDA pl_atk_timer
    BNE @chk_interact
    LDA #14
    STA pl_atk_timer
    LDA #SFX_SWORD
    JSR audio_play_sfx
    JMP @chk_interact

@try_fireball:
    LDA pl_mp
    BEQ @chk_interact
    LDA pl_cast_timer
    BNE @chk_interact
    ; Find free fireball slot
    LDX #$00
@fb_slot:
    LDA fb_active, X
    BEQ @spawn_fb
    INX
    CPX #MAX_FIREBALLS
    BNE @fb_slot
    JMP @chk_interact
@spawn_fb:
    DEC pl_mp
    LDA #$01
    STA hud_dirty
    STA fb_active, X
    LDA #12
    STA pl_cast_timer
    LDA #45
    STA fb_timer, X
    LDA pl_y
    CLC
    ADC #8
    STA fb_y, X
    LDA pl_facing
    BNE @fb_left
    LDA pl_x
    CLC
    ADC #12
    STA fb_x, X
    LDA #4
    STA fb_vx, X
    JMP @fb_sfx
@fb_left:
    LDA pl_x
    SEC
    SBC #4
    STA fb_x, X
    LDA #$FC                ; -4
    STA fb_vx, X
@fb_sfx:
    LDA #SFX_FIREBALL
    JSR audio_play_sfx

    ; --- SPECIAL TILE INTERACTIONS (Spikes, Lava, Checkpoint, Sword Pedestal, Scroll Shrine!) ---
@chk_interact:
    LDA pl_x
    CLC
    ADC #8
    STA tmp0
    LDA pl_y
    CLC
    ADC #16
    STA tmp1
    JSR get_mt_at_xy

    CMP #MT_SPIKE
    BEQ @hit_haz
    CMP #MT_WATER
    BEQ @hit_haz
    CMP #MT_CHECKPT
    BEQ @hit_chkpt
    CMP #MT_SWORD_PED
    BEQ @hit_sword
    CMP #MT_SCROLL_PED
    jeq @hit_scroll1

    ; Also check Boss Scroll #2 pickup in Room 23 after Guardian is defeated!
    LDA room_flags
    AND #$10                ; Boss room?
    BEQ @ret_pl
    LDA boss_dead
    BEQ @ret_pl
    ; Scroll #2 floats at center arena (X=120, Y=136)
    LDA pl_x
    SEC
    SBC #108
    CMP #28
    BCS @ret_pl
    LDA pl_y
    SEC
    SBC #116
    CMP #32
    BCS @ret_pl
    JMP @collect_scroll2
@ret_pl:
    RTS

@hit_haz:
    JSR dung_hurt_player
    RTS

@hit_chkpt:
    ; Save checkpoint & heal full HP/MP!
    LDA room_id
    CMP chk_room_id
    BEQ @chk_heal_only
    STA chk_room_id
    LDA pl_x
    STA chk_x
    LDA pl_y
    STA chk_y
    LDA #SFX_CHECKPOINT
    JSR audio_play_sfx
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_checkpt
    STA ptr0
    LDA #>str_checkpt
    STA ptr0+1
    JSR queue_str_xy
@chk_heal_only:
    LDA pl_max_hp
    STA pl_hp
    LDA pl_max_mp
    STA pl_mp
    LDA #$01
    STA hud_dirty
    RTS

@hit_sword:
    ; DUNGEON 1 TWIN SWORD PICKUP!
    LDA has_sword
    BNE @ret_pl
    LDA #$01
    STA has_sword
    STA hud_dirty
    LDA #SFX_SCROLL
    JSR audio_play_sfx
    ; Clear pedestal from room_grid
    JSR clear_current_mt
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_got_sword
    STA ptr0
    LDA #>str_got_sword
    STA ptr0+1
    JSR queue_str_xy
    RTS

@hit_scroll1:
    ; SCROLL #1 OF THIS DUNGEON!
    LDA dung_scrolls_got
    ORA #$01
    STA dung_scrolls_got
    LDA cur_dungeon
    ASL A                   ; global scroll index 0,2,4,6,8
    JSR set_scroll_bit
    JSR clear_current_mt
    LDA #$01
    STA hud_dirty
    LDA #SFX_SCROLL
    JSR audio_play_sfx
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_got_scroll1
    STA ptr0
    LDA #>str_got_scroll1
    STA ptr0+1
    JSR queue_str_xy
    RTS

@collect_scroll2:
    ; SCROLL #2 OF THIS DUNGEON -> TRIGGER ARMOR AWARD & DUNGEON VICTORY!
    ; Also auto-award Scroll #1 if player somehow bypassed Room 8, so every dungeon grants its 2 scrolls!
    LDA cur_dungeon
    ASL A
    JSR set_scroll_bit
    LDA cur_dungeon
    ASL A
    CLC
    ADC #$01
    JSR set_scroll_bit
    LDA #$03
    STA dung_scrolls_got
    JMP dung_start_victory

; Clear metatile at player center (tmp0, tmp1) -> MT_AIR
clear_current_mt:
    LDA tmp1
    AND #$F0
    STA tmp2
    LDA tmp0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA tmp2
    TAX
    LDA #MT_AIR
    STA room_grid, X
    RTS

; ============================================================================
; METATILE COLLISION LOOKUPS (tmp0=pixel X, tmp1=pixel Y -> returns A=metatile)
; ============================================================================
get_mt_at_xy:
    LDA tmp1
    CMP #176
    BCS @oob
    AND #$F0                ; (Y >> 4) * 16
    STA tmp2
    LDA tmp0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA tmp2
    TAX
    LDA room_grid, X
    RTS
@oob:
    LDA #MT_WATER
    RTS

is_mt_solid:
    STX tmp3
    JSR get_mt_at_xy
    LDX tmp3
    CMP #MT_SOLID
    BEQ @yes
    CMP #MT_FLOOR
    BEQ @yes
    LDA #$00
    RTS
@yes:
    LDA #$01
    RTS

is_mt_standable:
    STX tmp3
    JSR get_mt_at_xy
    LDX tmp3
    CMP #MT_SOLID
    BEQ @yes
    CMP #MT_FLOOR
    BEQ @yes
    CMP #MT_PLAT
    BEQ @yes
    LDA #$00
    RTS
@yes:
    LDA #$01
    RTS

; ============================================================================
; PLAYER HURT & CHECKPOINT RESPAWN
; ============================================================================
dung_hurt_player:
    LDA pl_invuln
    BNE @ret
    LDA #50
    STA pl_invuln
    LDA #SFX_HURT
    JSR audio_play_sfx
    DEC pl_hp
    LDA #$01
    STA hud_dirty
    LDA pl_hp
    BNE @ret
    ; Respawn cleanly at last Checkpoint Shrine!
    LDA pl_max_hp
    STA pl_hp
    LDA pl_max_mp
    STA pl_mp
    LDA chk_room_id
    STA room_id
    LDA chk_x
    STA pl_x
    LDA chk_y
    STA pl_y
    LDA #$00
    STA pl_vy
    STA boss_active
    ; Restore Dungeon music
    LDA DUNG_HDR_BASE + 2
    JSR audio_play_song
    JSR dung_load_room
@ret:
    RTS

; ============================================================================
; FIREBALLS, ENEMIES & GUARDIAN BOSS AI
; ============================================================================
dung_update_fireballs:
    LDX #$00
@lp:
    LDA fb_active, X
    BEQ @nxt
    DEC fb_timer, X
    BEQ @kill
    LDA fb_x, X
    CLC
    ADC fb_vx, X
    CMP #8
    BCC @kill
    CMP #244
    BCS @kill
    STA fb_x, X
    ; Check solid wall collision
    STA tmp0
    LDA fb_y, X
    STA tmp1
    STX tmp7
    JSR is_mt_solid
    LDX tmp7
    BNE @kill
    JMP @nxt
@kill:
    LDA #$00
    STA fb_active, X
@nxt:
    INX
    CPX #MAX_FIREBALLS
    BNE @lp
    RTS

dung_update_enemies:
    LDX #$00
@el:
    STX tmp7
    LDA en_type, X
    jeq @next_e

    ; Hurt flash countdown
    LDA en_hurt, X
    BEQ @nh
    DEC en_hurt, X
@nh:
    ; Dispatch AI by type (1=patrol, 2=leaper, 3=caster, 4=Guardian Boss!)
    LDA en_type, X
    CMP #4
    jeq @ai_boss
    CMP #3
    jeq @ai_caster
    CMP #2
    jeq @ai_leaper

    ; --- Type 1: Slower, Strictly Grounded Race Warrior Patroller (NEVER floats in empty air!) ---
    ; First: verify enemy has solid ground underneath center foot; if not, apply gravity!
    LDA en_x, X
    CLC
    ADC #8
    STA tmp0
    LDA en_y, X
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BNE @p_grounded
    ; Fall gently until landing on solid floor/platform
    LDA en_y, X
    CLC
    ADC #2
    CMP #136
    BCC @p_fall_st
    LDA #136
@p_fall_st:
    STA en_y, X
    JMP @chk_hits

@p_grounded:
    ; Move slowly & fairly: 1 pixel every 4 frames (~15 px/sec, easy for a human to read!)
    LDA frame_lo
    AND #$03
    jne @chk_hits
    LDA en_facing, X
    BNE @p_left

    ; Trying to step RIGHT: check wall ahead AND solid floor under leading right foot!
    LDA en_x, X
    CMP #216
    BCS @p_turn_l
    CLC
    ADC #15
    STA tmp0
    LDA en_y, X
    CLC
    ADC #12
    STA tmp1
    JSR is_mt_solid
    CMP #$00
    BNE @p_turn_l           ; Wall ahead -> turn around!
    LDA en_x, X
    CLC
    ADC #15
    STA tmp0
    LDA en_y, X
    CLC
    ADC #25
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BEQ @p_turn_l           ; Ledge / pit ahead -> turn around, NEVER float in empty space!
    INC en_x, X
    JMP @chk_hits
@p_turn_l:
    LDA #$01
    STA en_facing, X
    JMP @chk_hits

@p_left:
    ; Trying to step LEFT: check wall ahead AND solid floor under leading left foot!
    LDA en_x, X
    CMP #24
    BCC @p_turn_r
    SEC
    SBC #1
    STA tmp0
    LDA en_y, X
    CLC
    ADC #12
    STA tmp1
    JSR is_mt_solid
    CMP #$00
    BNE @p_turn_r           ; Wall ahead -> turn around!
    LDA en_x, X
    SEC
    SBC #1
    STA tmp0
    LDA en_y, X
    CLC
    ADC #25
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BEQ @p_turn_r           ; Ledge / pit ahead -> turn around, NEVER float in empty space!
    DEC en_x, X
    JMP @chk_hits
@p_turn_r:
    LDA #$00
    STA en_facing, X
    JMP @chk_hits

@ai_leaper:
    ; --- Type 2: Slower, Strictly Grounded Leaping Stalker ---
    LDA en_vy, X
    BNE @lp_mv
    ; Ground check while resting so leaper never floats in air!
    LDA en_x, X
    CLC
    ADC #8
    STA tmp0
    LDA en_y, X
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BNE @lp_rest
    LDA #1
    STA en_vy, X
    JMP @lp_mv
@lp_rest:
    DEC en_timer, X
    jne @chk_hits
    LDA #110                ; Generous ~1.8s pause between hops!
    STA en_timer, X
    LDA #$FC                ; Gentler, shorter hop (-4)
    STA en_vy, X
    ; Face player
    LDA pl_x
    CMP en_x, X
    BCC @lf_l
    LDA #$00
    STA en_facing, X
    JMP @lp_mv
@lf_l:
    LDA #$01
    STA en_facing, X
@lp_mv:
    ; Vertical leap & real metatile landing collision!
    LDA en_y, X
    CLC
    ADC en_vy, X
    CMP #20
    BCS @lp_y_ok1
    LDA #20
@lp_y_ok1:
    STA tmp6
    LDA en_vy, X
    BMI @lp_rising          ; Rising -> no floor snap yet
    ; Falling -> check real solid/floor/platform under feet!
    LDA en_x, X
    CLC
    ADC #8
    STA tmp0
    LDA tmp6
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BEQ @lp_no_land
    ; Land cleanly on top of the metatile!
    LDA tmp6
    CLC
    ADC #24
    AND #$F0
    SEC
    SBC #24
    STA en_y, X
    LDA #$00
    STA en_vy, X
    JMP @chk_hits
@lp_no_land:
    LDA tmp6
    CMP #136
    BCC @lp_rising
    LDA #136
    STA en_y, X
    LDA #$00
    STA en_vy, X
    JMP @chk_hits
@lp_rising:
    STA en_y, X
    ; Apply gravity every 3rd frame
    LDA frame_lo
    AND #$03
    BNE @lp_hor
    LDA en_vy, X
    CLC
    ADC #$01
    CMP #$04
    BMI @lp_stvy
    CMP #$80
    BCS @lp_stvy
    LDA #$04
@lp_stvy:
    STA en_vy, X
@lp_hor:
    ; Slow horizontal leap drift (1 px every 2 frames) + wall check!
    LDA frame_lo
    AND #$01
    jne @chk_hits
    LDA en_facing, X
    BNE @lh_l
    LDA en_x, X
    CMP #216
    jcs @chk_hits
    CLC
    ADC #15
    STA tmp0
    LDA en_y, X
    CLC
    ADC #12
    STA tmp1
    JSR is_mt_solid
    CMP #$00
    jne @chk_hits
    ; Also don't jump out over a pit! Check ground at landing row
    LDA en_x, X
    CLC
    ADC #15
    STA tmp0
    LDA #164
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    jeq @chk_hits
    INC en_x, X
    JMP @chk_hits
@lh_l:
    LDA en_x, X
    CMP #24
    jcc @chk_hits
    SEC
    SBC #1
    STA tmp0
    LDA en_y, X
    CLC
    ADC #12
    STA tmp1
    JSR is_mt_solid
    CMP #$00
    jne @chk_hits
    LDA en_x, X
    SEC
    SBC #1
    STA tmp0
    LDA #164
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    jeq @chk_hits
    DEC en_x, X
    JMP @chk_hits

@ai_caster:
    ; --- Type 3: Slower Grounded Mystic Caster (fires slow readable orbs every 2.5s!) ---
    ; Ensure caster always stays grounded on real floor/platform!
    LDA en_x, X
    CLC
    ADC #8
    STA tmp0
    LDA en_y, X
    CLC
    ADC #24
    STA tmp1
    JSR is_mt_standable
    CMP #$00
    BNE @cst_ok
    LDA en_y, X
    CLC
    ADC #2
    CMP #136
    BCC @cst_st
    LDA #136
@cst_st:
    STA en_y, X
@cst_ok:
    DEC en_timer, X
    jne @chk_hits
    LDA #150                ; Slow 2.5-second cadence so human players have plenty of time!
    STA en_timer, X
    JSR spawn_enemy_proj
    JMP @chk_hits

@ai_boss:
    ; --- Type 4: FAIR, READABLE DUNGEON GUARDIAN BOSS! ---
    ; Moves at half speed (0.5 px/frame) with generous 115-frame telegraphs!
    LDA frame_lo
    AND #$01
    BNE @b_act
    LDA en_facing, X
    BNE @b_left
    INC en_x, X
    LDA en_x, X
    CMP #204
    BCC @b_act
    LDA #$01
    STA en_facing, X
    JMP @b_act
@b_left:
    DEC en_x, X
    LDA en_x, X
    CMP #32
    BCS @b_act
    LDA #$00
    STA en_facing, X
@b_act:
    ; Vertical bounce if airborne
    LDA en_vy, X
    BEQ @b_tmr
    LDA en_y, X
    CLC
    ADC en_vy, X
    CMP #128
    BCC @b_yok
    LDA #128
    STA en_y, X
    LDA #$00
    STA en_vy, X
    JMP @b_tmr
@b_yok:
    STA en_y, X
    LDA frame_lo
    AND #$03
    BNE @b_tmr
    INC en_vy, X
@b_tmr:
    DEC en_timer, X
    jne @chk_hits
    LDA #115                ; ~2 seconds between boss actions!
    STA en_timer, X
    ; Alternate between Boss Hop and slow Boss Energy Orb!
    INC en_state, X
    LDA en_state, X
    AND #$01
    BEQ @b_shoot
    LDA #$FC                ; Gentler boss hop
    STA en_vy, X
    JMP @chk_hits
@b_shoot:
    JSR spawn_enemy_proj

    ; --- COMBAT COLLISIONS FOR ENEMY X ---
@chk_hits:
    LDX tmp7
    ; 1. Check Player Sword Slash Hitbox (when pl_atk_timer > 4)
    LDA pl_atk_timer
    CMP #4
    BCC @chk_fb_hit
    LDA pl_facing
    BNE @sw_l
    LDA pl_x
    CLC
    ADC #14
    JMP @sw_got
@sw_l:
    LDA pl_x
    SEC
    SBC #14
@sw_got:
    SEC
    SBC en_x, X
    CLC
    ADC #16
    CMP #32
    BCS @chk_fb_hit
    LDA pl_y
    SEC
    SBC en_y, X
    CLC
    ADC #20
    CMP #40
    BCS @chk_fb_hit
    ; SWORD HIT! (Deals 2 damage!)
    LDA en_hurt, X
    BNE @chk_fb_hit
    LDA #2
    JSR damage_enemy_x
    LDX tmp7
    LDA en_type, X
    BEQ @next_e

@chk_fb_hit:
    ; 2. Check Player Fireballs vs Enemy X
    LDY #$00
@fbl:
    LDA fb_active, Y
    BEQ @fbn
    LDA fb_x, Y
    SEC
    SBC en_x, X
    CLC
    ADC #12
    CMP #28
    BCS @fbn
    LDA fb_y, Y
    SEC
    SBC en_y, X
    CLC
    ADC #16
    CMP #36
    BCS @fbn
    ; FIREBALL HIT! (Deals 2 damage & consumes fireball!)
    LDA #$00
    STA fb_active, Y
    STY tmp6
    LDA #2
    JSR damage_enemy_x
    LDX tmp7
    LDY tmp6
    LDA en_type, X
    BEQ @next_e
@fbn:
    INY
    CPY #MAX_FIREBALLS
    BNE @fbl

    ; 3. Check Enemy touching Player
    LDA pl_x
    SEC
    SBC en_x, X
    CLC
    ADC #12
    CMP #24
    BCS @next_e
    LDA pl_y
    SEC
    SBC en_y, X
    CLC
    ADC #18
    CMP #36
    BCS @next_e
    JSR dung_hurt_player

@next_e:
    LDX tmp7
    INX
    CPX #3
    BNE @go_el
    RTS
@go_el:
    JMP @el

; Apply A damage to enemy X
damage_enemy_x:
    STA tmp5
    LDA #14
    STA en_hurt, X
    LDA #SFX_HIT
    JSR audio_play_sfx
    LDA en_hp, X
    SEC
    SBC tmp5
    BEQ @died
    BCC @died
    STA en_hp, X
    LDA en_type, X
    CMP #4
    BNE @ret_dmg
    LDA en_hp, X
    STA boss_hp
@ret_dmg:
    RTS
@died:
    LDA en_type, X
    CMP #4
    BNE @reg_die
    ; DUNGEON GUARDIAN DEFEATED!!
    LDA #$00
    STA en_type, X
    STA boss_active
    STA boss_hp
    LDA #$01
    STA boss_dead
    LDA #SFX_BOSS_DIE
    JSR audio_play_sfx
    LDA #2
    STA tmp0
    LDA #28
    STA tmp1
    LDA #<str_boss_down
    STA ptr0
    LDA #>str_boss_down
    STA ptr0+1
    JSR queue_str_xy
    RTS
@reg_die:
    ; Regular enemy defeated -> drop heart or mana crystal!
    LDA #$00
    STA en_type, X
    LDA drop_active
    BNE @no_dr
    LDA #$01
    STA drop_active
    JSR next_rng
    AND #$01
    CLC
    ADC #$01                ; 1=heart, 2=mana
    STA drop_type
    LDA en_x, X
    STA drop_x
    LDA en_y, X
    CLC
    ADC #8
    STA drop_y
    LDA #220
    STA drop_timer
@no_dr:
    RTS

; Spawn enemy projectile from enemy X toward player
spawn_enemy_proj:
    LDY #$00
@f_ep:
    LDA ep_active, Y
    BEQ @sp_ep
    INY
    CPY #MAX_EPROJS
    BNE @f_ep
    RTS
@sp_ep:
    LDA #$01
    STA ep_active, Y
    LDA #140
    STA ep_timer, Y
    LDA en_x, X
    STA ep_x, Y
    LDA en_y, X
    CLC
    ADC #8
    STA ep_y, Y
    LDA pl_x
    CMP en_x, X
    BCC @ep_l
    LDA #1                  ; Slow, human-dodgeable 1 px/frame projectile!
    STA ep_vx, Y
    RTS
@ep_l:
    LDA #$FF                ; -1 px/frame
    STA ep_vx, Y
    RTS

dung_update_eprojs:
    LDX #$00
@lp:
    LDA ep_active, X
    BEQ @nxt
    DEC ep_timer, X
    BEQ @kill
    LDA ep_x, X
    CLC
    ADC ep_vx, X
    CMP #8
    BCC @kill
    CMP #244
    BCS @kill
    STA ep_x, X
    ; Hit player?
    SEC
    SBC pl_x
    CLC
    ADC #8
    CMP #18
    BCS @nxt
    LDA ep_y, X
    SEC
    SBC pl_y
    CLC
    ADC #8
    CMP #24
    BCS @nxt
    LDA #$00
    STA ep_active, X
    STX tmp7
    JSR dung_hurt_player
    LDX tmp7
    JMP @nxt
@kill:
    LDA #$00
    STA ep_active, X
@nxt:
    INX
    CPX #MAX_EPROJS
    BNE @lp
    RTS

dung_update_drops:
    LDA drop_active
    BEQ @ret
    DEC drop_timer
    BEQ @clr
    ; Player touches drop?
    LDA pl_x
    SEC
    SBC drop_x
    CLC
    ADC #12
    CMP #24
    BCS @ret
    LDA pl_y
    SEC
    SBC drop_y
    CLC
    ADC #16
    CMP #32
    BCS @ret
    LDA #SFX_HEART
    JSR audio_play_sfx
    LDA drop_type
    CMP #1
    BNE @mana
    LDA pl_hp
    CMP pl_max_hp
    BCS @clr
    INC pl_hp
    JMP @upd
@mana:
    LDA pl_mp
    CLC
    ADC #2
    CMP pl_max_mp
    BCC @st_mp
    LDA pl_max_mp
@st_mp:
    STA pl_mp
@upd:
    LDA #$01
    STA hud_dirty
@clr:
    LDA #$00
    STA drop_active
@ret:
    RTS

; ============================================================================
; DUNGEON VICTORY & GOLD / SILVER ARMOR AWARD CEREMONY!
; ============================================================================
dung_start_victory:
    LDA #2
    STA sub_state
    LDA #$00
    STA state_timer

    ; Increment dungeons_cleared if this is the next dungeon in order!
    LDA cur_dungeon
    CMP dungeons_cleared
    BNE @already_clr
    INC dungeons_cleared
@already_clr:

    ; IMMEDIATELY upgrade Player's Gold Armor Sprite Bank (R2)!
    LDA dungeons_cleared
    CMP #6
    BCC @ok_a
    LDA #5
@ok_a:
    CLC
    ADC #CHR_SP_PL_0
    JSR set_chr_r2

    ; Play Triumph Fanfare!
    LDA #SONG_VICTORY
    JSR audio_play_song

    ; Redraw Kitsune's Silver-Armored Skeleton HUD immediately so the new Silver limb gleams!!
    JSR ppu_off
    JSR draw_kitsune_hud_ppu

    ; Print Armor Reward + Decoded Letter Pair right in the HUD!
    LDX cur_dungeon
    LDA armor_msg_lo, X
    STA ptr0
    LDA armor_msg_hi, X
    STA ptr0+1
    LDX #2
    LDY #27
    JSR draw_str_nt_xy

    LDX cur_dungeon
    LDA pair_msg_lo, X
    STA ptr0
    LDA pair_msg_hi, X
    STA ptr0+1
    LDX #2
    LDY #28
    JSR draw_str_nt_xy

    LDA #HUD_SPLIT_LINE
    STA irq_split_line
    LDA #$01
    STA irq_enable_flag
    JSR ppu_on
    JSR update_kitsune_hud_vram
    RTS

dung_victory_update:
    INC state_timer
    ; Draw celebratory player + gleaming sparkles!
    JSR dung_draw_sprites
    ; After 50 frames, press A or START to return to the Pentagram Overworld!
    LDA state_timer
    CMP #50
    BCC @wait
    LDA joy_press
    AND #(BTN_A | BTN_START)
    BEQ @wait
    LDA #SFX_CONFIRM
    JSR audio_play_sfx
    ; Place player just outside the cleared dungeon on the overworld map
    LDA #120
    STA ow_x
    LDA #114
    STA ow_y
    LDA #STATE_OVERWORLD
    JMP enter_state
@wait:
    RTS

; ============================================================================
; DUNGEON SPRITE RENDERER (Clipped cleanly above Y=180 HUD split!)
; ============================================================================
dung_draw_sprites:
    ; --- 1. Draw Player (16x24, progressive Gold Armor bank R2 = tiles $00..$29!) ---
    ; Blink during invulnerability
    LDA pl_invuln
    AND #$04
    jne @skip_player

    ; Choose pose (0=idle, 1=walkA, 2=walkB, 3=jump, 4=attack, 5=cast, 6=climb)
    LDA pl_atk_timer
    BNE @p_atk
    LDA pl_cast_timer
    BNE @p_cast
    LDA pl_on_ladder
    BNE @p_climb
    LDA pl_on_ground
    BEQ @p_jump
    LDA pl_anim_timer
    AND #$0C
    BEQ @p_idle
    CMP #$04
    BEQ @p_w1
    CMP #$08
    BEQ @p_w2
@p_idle:
    LDA #0
    JMP @got_pose
@p_w1:
    LDA #6
    JMP @got_pose
@p_w2:
    LDA #12
    JMP @got_pose
@p_jump:
    LDA #18
    JMP @got_pose
@p_atk:
    LDA #24
    JMP @got_pose
@p_cast:
    LDA #30
    JMP @got_pose
@p_climb:
    LDA #36
@got_pose:
    STA tmp5                ; base tile index (0,6,12,18,24,30,36)
    LDA pl_facing
    BEQ @p_right
    LDA #$40                ; H-flip attribute, Palette 0 (Gold Armor!)
    JMP @p_attr
@p_right:
    LDA #$00
@p_attr:
    STA tmp6

    ; Emit 2x3 sprites (swap left/right columns when H-flipped!)
    LDY #$00                ; row 0..2
@pr_lp:
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC pl_y
    CMP #PLAY_BOTTOM_Y-8
    BCS @pr_nxt
    STA tmp1                ; Y

    ; Left col
    LDA pl_x
    STA tmp0
    LDA tmp6
    AND #$40
    BNE @pl_flp
    LDA tmp5
    JMP @pl_t
@pl_flp:
    LDA tmp5
    CLC
    ADC #$01
@pl_t:
    STA tmp2
    LDA tmp6
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7

    ; Right col
    LDA pl_x
    CLC
    ADC #8
    STA tmp0
    LDA tmp6
    AND #$40
    BNE @pr_flp
    LDA tmp5
    CLC
    ADC #$01
    JMP @pr_t
@pr_flp:
    LDA tmp5
@pr_t:
    STA tmp2
    LDA tmp6
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7

@pr_nxt:
    INC tmp5
    INC tmp5
    INY
    CPY #3
    BNE @pr_lp

@skip_player:
    ; --- 2. Draw Sweeping Silver-Gold Sword Slash Arc! ---
    LDA pl_atk_timer
    CMP #4
    BCC @draw_fbs
    LDA pl_facing
    BNE @sw_dl
    LDA pl_x
    CLC
    ADC #15
    STA tmp5
    LDA #$01                ; Palette 1 (Silver-Gold Sword!)
    STA tmp6
    JMP @sw_emit
@sw_dl:
    LDA pl_x
    SEC
    SBC #15
    STA tmp5
    LDA #$41                ; H-flip + Pal 1
    STA tmp6
@sw_emit:
    ; 2x2 Slash arc (tiles $40..$43 from CHR_SP_WEAPONS!)
    LDA tmp5
    STA tmp0
    LDA pl_y
    CLC
    ADC #4
    STA tmp1
    LDA #$40
    STA tmp2
    LDA tmp6
    STA tmp3
    JSR push_oam

    LDA tmp5
    CLC
    ADC #8
    STA tmp0
    LDA #$41
    STA tmp2
    JSR push_oam

    LDA tmp5
    STA tmp0
    LDA pl_y
    CLC
    ADC #12
    STA tmp1
    LDA #$42
    STA tmp2
    JSR push_oam

    LDA tmp5
    CLC
    ADC #8
    STA tmp0
    LDA #$43
    STA tmp2
    JSR push_oam

    ; --- 3. Draw Magic Fireballs! ---
@draw_fbs:
    LDY #$00
@fbl:
    LDA fb_active, Y
    BEQ @fbn
    LDA fb_x, Y
    STA tmp0
    LDA fb_y, Y
    STA tmp1
    LDA frame_lo
    LSR A
    LSR A
    AND #$01
    CLC
    ADC #$44                ; Flickering Fireball tiles $44/$45
    STA tmp2
    LDA #$03                ; Fiery orange-yellow Sprite Palette 3!
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7
@fbn:
    INY
    CPY #MAX_FIREBALLS
    BNE @fbl

    ; --- 4. Draw Enemies & Towering Dungeon Guardian! ---
    LDX #$00
@enl:
    STX tmp4
    LDA en_type, X
    jeq @enn
    ; Hurt blink
    LDA en_hurt, X
    AND #$02
    jne @enn

    LDA en_type, X
    CMP #4
    BEQ @draw_boss

    ; Regular Race Enemy (16x24): tile base = $80 + (type-1)*12 + frame*6
    SEC
    SBC #$01
    TAY
    LDA enemy_tile_base, Y
    STA tmp5
    LDA frame_lo
    AND #$10
    BEQ @ef0
    LDA tmp5
    CLC
    ADC #6
    STA tmp5
@ef0:
    LDY #$00
@er_lp:
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC en_y, X
    CMP #PLAY_BOTTOM_Y-8
    BCS @er_n
    STA tmp1
    LDA en_x, X
    STA tmp0
    LDA tmp5
    STA tmp2
    LDA #$02                ; Sprite Pal 2 = Dungeon Race Palette!
    STA tmp3
    STY tmp7
    JSR push_oam
    LDX tmp4
    LDY tmp7

    LDA en_x, X
    CLC
    ADC #8
    STA tmp0
    LDA tmp5
    CLC
    ADC #$01
    STA tmp2
    LDA #$02
    STA tmp3
    STY tmp7
    JSR push_oam
    LDX tmp4
    LDY tmp7
@er_n:
    INC tmp5
    INC tmp5
    INY
    CPY #3
    BNE @er_lp
    JMP @enn

@draw_boss:
    ; Towering 24x32 Guardian Boss (tiles $A4..$BB in R4 = $80 + 36!)
    LDA #$A4
    STA tmp5
    LDA frame_lo
    AND #$10
    BEQ @bf0
    LDA #$B0                ; Frame 1 ($80 + 48)
    STA tmp5
@bf0:
    LDY #$00                ; 4 rows
@br_lp:
    TYA
    ASL A
    ASL A
    ASL A
    CLC
    ADC en_y, X
    CMP #PLAY_BOTTOM_Y-8
    BCS @br_n
    STA tmp1
    ; 3 columns wide!
    LDA #0
    STA tmp6
@bc_lp:
    LDA tmp6
    ASL A
    ASL A
    ASL A
    CLC
    ADC en_x, X
    STA tmp0
    LDA tmp5
    STA tmp2
    INC tmp5
    LDA #$02                ; Race Guardian Palette!
    STA tmp3
    STY tmp7
    JSR push_oam
    LDX tmp4
    LDY tmp7
    INC tmp6
    LDA tmp6
    CMP #3
    BNE @bc_lp
@br_n:
    INY
    CPY #4
    BNE @br_lp

@enn:
    LDX tmp4
    INX
    CPX #3
    BNE @go_enl
    JMP @draw_misc
@go_enl:
    JMP @enl

@draw_misc:
    ; --- 5. Draw Enemy Projectiles ---
    LDY #$00
@epl:
    LDA ep_active, Y
    BEQ @epn
    LDA ep_x, Y
    STA tmp0
    LDA ep_y, Y
    STA tmp1
    LDA #$48
    STA tmp2
    LDA #$03
    STA tmp3
    STY tmp7
    JSR push_oam
    LDY tmp7
@epn:
    INY
    CPY #MAX_EPROJS
    BNE @epl

    ; --- 6. Draw Heart / Mana Drop ---
    LDA drop_active
    BEQ @chk_sc2_spr
    LDA drop_x
    STA tmp0
    LDA drop_y
    STA tmp1
    LDA drop_type
    CLC
    ADC #$45                ; 1->$46 (heart), 2->$47 (mana)
    STA tmp2
    LDA #$03
    STA tmp3
    JSR push_oam

    ; --- 7. Draw Floating Scroll #2 in Boss Arena after Guardian Defeated! ---
@chk_sc2_spr:
    LDA room_flags
    AND #$10
    BEQ @done_spr
    LDA boss_dead
    BEQ @done_spr
    LDA sub_state
    CMP #2
    BEQ @done_spr
    ; Gently bobbing Scroll #2 at X=120, Y=132!
    LDA frame_lo
    LSR A
    LSR A
    LSR A
    AND #$03
    CLC
    ADC #130
    STA tmp1
    LDA #120
    STA tmp0
    LDA #$4A                ; Scroll TL
    STA tmp2
    LDA #$00                ; Radiant Gold!
    STA tmp3
    JSR push_oam
    LDA #128
    STA tmp0
    LDA #$4B                ; Scroll TR
    STA tmp2
    JSR push_oam
@done_spr:
    RTS

enemy_tile_base:
    .byte $80, $8C, $98

; ============================================================================
; DUNGEON PALETTES (Each Dungeon has unique Atmosphere + Exact Enemy Race Colors!)
; ============================================================================
dung_pal_lo:
    .byte <pal_d1, <pal_d2, <pal_d3, <pal_d4, <pal_d5
dung_pal_hi:
    .byte >pal_d1, >pal_d2, >pal_d3, >pal_d4, >pal_d5

; Dungeon 1: Obsidian Howl - BLACK WOLF PEOPLE
pal_d1:
    .byte $0F,$00,$10,$30   ; BG0: Dark Obsidian Stone & crisp HUD text
    .byte $0F,$16,$27,$38   ; BG1: Torches, Gold Sword & Scroll shrines
    .byte $0F,$00,$10,$30   ; BG2: Iron Ladders & Kitsune Silver Skeleton HUD!
    .byte $0F,$06,$16,$27   ; BG3: Abyssal Fire Pit
    .byte $0F,$04,$28,$37   ; SP0: Human Heroine + Progressive GOLD Armor (purple hair, gold plate, peach skin!)
    .byte $0F,$00,$10,$38   ; SP1: Silver-Gold Sword Slash!
    .byte $0F,$00,$10,$16   ; SP2: BLACK WOLF PEOPLE (dark charcoal fur, slate claws, red eyes!)
    .byte $0F,$16,$27,$38   ; SP3: Magic Fireballs & Hearts!

; Dungeon 2: Crimson Fang - RED WOLF PEOPLE
pal_d2:
    .byte $0F,$06,$16,$30   ; BG0: Crimson Crypt Brick & crisp HUD text
    .byte $0F,$17,$28,$38   ; BG1: Torches & Scroll shrines
    .byte $0F,$00,$10,$30   ; BG2: Steel & Kitsune Silver Skeleton HUD!
    .byte $0F,$06,$16,$27   ; BG3: Magma Pit
    .byte $0F,$04,$28,$37   ; SP0: Human Heroine + Progressive GOLD Armor!
    .byte $0F,$00,$10,$38   ; SP1: Sword Slash
    .byte $0F,$06,$16,$37   ; SP2: RED WOLF PEOPLE (crimson fur, bright red, white fangs!)
    .byte $0F,$16,$27,$38   ; SP3: Fireballs

; Dungeon 3: Emerald Mire - GREEN ALLIGATOR PEOPLE
pal_d3:
    .byte $0F,$0A,$1A,$30   ; BG0: Mossy Swamp Temple & crisp HUD text
    .byte $0F,$17,$28,$38   ; BG1: Gold Torches & Scrolls
    .byte $0F,$00,$10,$30   ; BG2: Stone & Kitsune Silver Skeleton HUD!
    .byte $0F,$0B,$1B,$2B   ; BG3: Acidic Swamp Mire
    .byte $0F,$04,$28,$37   ; SP0: Human Heroine + Progressive GOLD Armor!
    .byte $0F,$00,$10,$38   ; SP1: Sword Slash
    .byte $0F,$0A,$1A,$38   ; SP2: GREEN ALLIGATOR PEOPLE (emerald scales, gold teeth!)
    .byte $0F,$16,$27,$38   ; SP3: Fireballs

; Dungeon 4: Frost Kitsune Keep - WHITE FOX PEOPLE
pal_d4:
    .byte $0F,$01,$11,$30   ; BG0: Frost Crystal Keep & crisp HUD text
    .byte $0F,$17,$28,$38   ; BG1: Braziers & Scrolls
    .byte $0F,$00,$10,$30   ; BG2: Ice Pillars & Kitsune Silver Skeleton HUD!
    .byte $0F,$02,$12,$22   ; BG3: Frozen Abyss
    .byte $0F,$04,$28,$37   ; SP0: Human Heroine + Progressive GOLD Armor!
    .byte $0F,$00,$10,$38   ; SP1: Sword Slash
    .byte $0F,$11,$21,$30   ; SP2: WHITE FOX PEOPLE (icy blue eyes, pure snow-white fur!)
    .byte $0F,$16,$27,$38   ; SP3: Fireballs

; Dungeon 5: Gilded Reef Sanctum - YELLOW SHARK PEOPLE
pal_d5:
    .byte $0F,$0C,$1C,$30   ; BG0: Deep Sunken Reef & crisp HUD text
    .byte $0F,$17,$28,$38   ; BG1: Gilded Shrines & Torches
    .byte $0F,$00,$10,$30   ; BG2: Silver Coral & Kitsune Silver Skeleton HUD!
    .byte $0F,$01,$12,$2C   ; BG3: Abyssal Tide
    .byte $0F,$04,$28,$37   ; SP0: Human Heroine + Progressive GOLD Armor!
    .byte $0F,$00,$10,$38   ; SP1: Sword Slash
    .byte $0F,$17,$28,$38   ; SP2: YELLOW SHARK PEOPLE (bright yellow shark & golden fins!)
    .byte $0F,$16,$27,$38   ; SP3: Fireballs

; ============================================================================
; MESSAGES & ARMOR REWARD STRINGS
; ============================================================================
str_paused:      .asciiz "PAUSED  SEL:OVERWORLD"
str_checkpt:     .asciiz "CHECKPOINT! HP/MP FULL"
str_got_sword:   .asciiz "TWIN SWORD! B=SLASH  "
str_got_scroll1: .asciiz "SCROLL 1 FOUND! +RUNE"
str_boss_down:   .asciiz "GUARDIAN SLAIN! SCROLL!"

armor_msg_lo:    .byte <arm_m1, <arm_m2, <arm_m3, <arm_m4, <arm_m5
armor_msg_hi:    .byte >arm_m1, >arm_m2, >arm_m3, >arm_m4, >arm_m5
arm_m1:          .asciiz "GOLD+SILVER LEFT ARM!"
arm_m2:          .asciiz "GOLD+SILVER RIGHT ARM"
arm_m3:          .asciiz "GOLD+SILVER LEFT LEG!"
arm_m4:          .asciiz "GOLD+SILVER RIGHT LEG"
arm_m5:          .asciiz "FULL GOLD+SILVER SUIT"

pair_msg_lo:     .byte <pr_m1, <pr_m2, <pr_m3, <pr_m4, <pr_m5
pair_msg_hi:     .byte >pr_m1, >pr_m2, >pr_m3, >pr_m4, >pr_m5
pr_m1:           .asciiz "PAIR 1: AL  PRESS A! "
pr_m2:           .asciiz "PAIR 2: EJ  PRESS A! "
pr_m3:           .asciiz "PAIR 3: AV  PRESS A! "
pr_m4:           .asciiz "PAIR 4: EL  PRESS A! "
pr_m5:           .asciiz "PAIR 5: LA -> TEMPLE!"
