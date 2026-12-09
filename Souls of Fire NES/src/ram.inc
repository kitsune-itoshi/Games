; ============================================================================
; SOULS OF FIRE - Shared Zero Page & RAM Layout (Exported by kernel.s, Imported elsewhere)
; ============================================================================

.macro ZPVAR name, size
    .ifdef DEFINE_RAM
        .exportzp name
        name: .res size
    .else
        .importzp name
    .endif
.endmacro

.macro RAMVAR name, size
    .ifdef DEFINE_RAM
        .export name
        name: .res size
    .else
        .import name
    .endif
.endmacro

.segment "ZEROPAGE"

; --- System & NMI/IRQ State ---
ZPVAR nmi_ready, 1
ZPVAR frame_lo, 1
ZPVAR frame_hi, 1
ZPVAR ppuctrl_shadow, 1
ZPVAR ppumask_shadow, 1
ZPVAR scroll_x, 1
ZPVAR scroll_y, 1
ZPVAR scroll_nt, 1
ZPVAR irq_enable_flag, 1
ZPVAR irq_split_line, 1
ZPVAR mmc3_sel_shadow, 1
ZPVAR prg0_bank, 1
ZPVAR prg1_bank, 1
ZPVAR bg0_chr_bank, 1
ZPVAR bg1_chr_bank, 1
ZPVAR hud_bg0_chr, 1
ZPVAR hud_bg1_chr, 1
ZPVAR oam_ptr, 1
ZPVAR vram_len, 1
ZPVAR pal_dirty, 1

; --- Input ---
ZPVAR joy_curr, 1
ZPVAR joy_prev, 1
ZPVAR joy_press, 1
ZPVAR joy_rel, 1

; --- General Scratch Pointers & Temps ---
ZPVAR ptr0, 2
ZPVAR ptr1, 2
ZPVAR ptr2, 2
ZPVAR ptr3, 2
ZPVAR tmp0, 1
ZPVAR tmp1, 1
ZPVAR tmp2, 1
ZPVAR tmp3, 1
ZPVAR tmp4, 1
ZPVAR tmp5, 1
ZPVAR tmp6, 1
ZPVAR tmp7, 1
ZPVAR rng_lo, 1
ZPVAR rng_hi, 1

; --- High-Level Game State & Persistent Quest Progress ---
ZPVAR game_state, 1
ZPVAR sub_state, 1
ZPVAR state_timer, 1
ZPVAR state_timer_hi, 1

ZPVAR dungeons_cleared, 1
ZPVAR has_sword, 1
ZPVAR scrolls_total, 1
ZPVAR scrolls_mask_lo, 1
ZPVAR scrolls_mask_hi, 1
ZPVAR cur_dungeon, 1
ZPVAR dung_scrolls_got, 1

; --- Player State ---
ZPVAR pl_x, 1
ZPVAR pl_x_sub, 1
ZPVAR pl_y, 1
ZPVAR pl_y_sub, 1
ZPVAR pl_vx, 1
ZPVAR pl_vy, 1
ZPVAR pl_facing, 1
ZPVAR pl_on_ground, 1
ZPVAR pl_on_ladder, 1
ZPVAR pl_hp, 1
ZPVAR pl_max_hp, 1
ZPVAR pl_mp, 1
ZPVAR pl_max_mp, 1
ZPVAR pl_invuln, 1
ZPVAR pl_atk_timer, 1
ZPVAR pl_cast_timer, 1
ZPVAR pl_anim_timer, 1
ZPVAR pl_anim_frame, 1
ZPVAR pl_jump_hold, 1

; --- Dungeon Room State ---
ZPVAR room_id, 1
ZPVAR chk_room_id, 1
ZPVAR chk_x, 1
ZPVAR chk_y, 1
ZPVAR boss_active, 1
ZPVAR boss_hp, 1
ZPVAR boss_max_hp, 1
ZPVAR boss_dead, 1
ZPVAR hud_dirty, 1
ZPVAR banner_timer, 1
ZPVAR banner_msg_id, 1

; --- Overworld & UI State ---
ZPVAR ow_x, 1
ZPVAR ow_y, 1
ZPVAR ow_msg_timer, 1
ZPVAR ow_teleport_timer, 1
ZPVAR ow_pulse_idx, 1
ZPVAR code_cursor, 1
ZPVAR code_len, 1
ZPVAR code_return_state, 1
ZPVAR code_shake, 1

; --- Audio Engine ZP ---
ZPVAR cur_song, 1
ZPVAR sfx_active_sq1, 1
ZPVAR sfx_active_noi, 1
ZPVAR sfx_ptr_sq1, 2
ZPVAR sfx_ptr_noi, 2
ZPVAR sfx_timer_sq1, 1
ZPVAR sfx_timer_noi, 1
ZPVAR mus_speed, 1
ZPVAR mus_tick, 1
ZPVAR mus_ptr0, 2
ZPVAR mus_ptr1, 2
ZPVAR mus_ptr2, 2
ZPVAR mus_ptr3, 2
ZPVAR mus_wait0, 1
ZPVAR mus_wait1, 1
ZPVAR mus_wait2, 1
ZPVAR mus_wait3, 1
ZPVAR mus_vol0, 1
ZPVAR mus_vol1, 1
ZPVAR mus_note0, 1
ZPVAR mus_note1, 1
ZPVAR mus_note2, 1
ZPVAR mus_duty0, 1
ZPVAR mus_duty1, 1
ZPVAR mus_env0, 1
ZPVAR mus_env1, 1
ZPVAR mus_paused, 1

.segment "OAMBUF"
RAMVAR oam_buf, 256

.segment "BSS"
RAMVAR vram_buf, 160
RAMVAR pal_buf, 32
RAMVAR room_grid, 176
RAMVAR room_exit_l, 1
RAMVAR room_exit_r, 1
RAMVAR room_exit_u, 1
RAMVAR room_exit_d, 1
RAMVAR room_theme, 1
RAMVAR room_flags, 1

RAMVAR en_type, MAX_ENEMIES
RAMVAR en_x, MAX_ENEMIES
RAMVAR en_y, MAX_ENEMIES
RAMVAR en_vx, MAX_ENEMIES
RAMVAR en_vy, MAX_ENEMIES
RAMVAR en_hp, MAX_ENEMIES
RAMVAR en_state, MAX_ENEMIES
RAMVAR en_timer, MAX_ENEMIES
RAMVAR en_facing, MAX_ENEMIES
RAMVAR en_hurt, MAX_ENEMIES

RAMVAR fb_active, MAX_FIREBALLS
RAMVAR fb_x, MAX_FIREBALLS
RAMVAR fb_y, MAX_FIREBALLS
RAMVAR fb_vx, MAX_FIREBALLS
RAMVAR fb_timer, MAX_FIREBALLS

RAMVAR ep_active, MAX_EPROJS
RAMVAR ep_x, MAX_EPROJS
RAMVAR ep_y, MAX_EPROJS
RAMVAR ep_vx, MAX_EPROJS
RAMVAR ep_vy, MAX_EPROJS
RAMVAR ep_timer, MAX_EPROJS

RAMVAR drop_active, 2
RAMVAR drop_type, 2
RAMVAR drop_x, 2
RAMVAR drop_y, 2
RAMVAR drop_timer, 2

RAMVAR code_buf, 12

RAMVAR end_scene, 1
RAMVAR end_step, 1
RAMVAR end_scroll_idx, 1
RAMVAR end_char_x, 1
RAMVAR end_kitsune_x, 1
RAMVAR end_text_ptr, 2
RAMVAR end_text_pos, 1
RAMVAR end_text_delay, 1

RAMVAR title_sword_y, 1
RAMVAR title_split_step, 1
RAMVAR title_reveal_row, 1
RAMVAR title_flash, 1
RAMVAR title_menu_sel, 1
