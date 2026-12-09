; ============================================================================
; SOULS OF FIRE - 4-Channel NES 2A03 APU Audio & SFX Driver (FIXED BANK 14)
; Plays songs stored in PRG_MUSIC_DATA (Bank 9, $A000-$BFFF) safely inside NMI!
; ============================================================================

.include "constants.inc"
.include "ram.inc"

.import song_table_lo, song_table_hi, sfx_table_lo, sfx_table_hi
.import note_period_lo, note_period_hi

.export audio_init, audio_play_song, audio_play_sfx, audio_tick

.segment "FIXED14"

; ============================================================================
; audio_init: Silence and initialize NES 2A03 APU
; ============================================================================
audio_init:
    LDA #$0F                ; Enable Pulse 1, Pulse 2, Triangle, Noise
    STA APU_STATUS
    LDA #$30                ; Constant volume 0
    STA SQ1_VOL
    STA SQ2_VOL
    STA NOISE_VOL
    LDA #$08                ; Disable sweep units (prevent low-note muting!)
    STA SQ1_SWEEP
    STA SQ2_SWEEP
    LDA #$00
    STA TRI_LINEAR
    STA cur_song
    STA sfx_active_sq1
    STA sfx_active_noi
    STA mus_paused
    RTS

; ============================================================================
; audio_play_song: A = SONG_* ID (0 = silence)
; ============================================================================
audio_play_song:
    CMP cur_song
    BNE @diff
    RTS
@diff:
    STA cur_song
    BNE @start_song
    JMP @stop_all
@start_song:
    TXA
    PHA
    TYA
    PHA
    LDA ptr0
    PHA
    LDA ptr0+1
    PHA

    ; Save current PRG1 bank and switch $A000 -> PRG_MUSIC_DATA
    LDA prg1_bank
    PHA
    LDA #MMC3_R7_PRG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA #PRG_MUSIC_DATA
    STA MMC3_BANK_DATA

    LDX cur_song
    DEX
    LDA song_table_lo, X
    STA ptr0
    LDA song_table_hi, X
    STA ptr0+1

    ; Song Header format (11 bytes):
    ;   +0: speed (frames per 16th-note tick)
    ;   +1: duty0 (Pulse 1 duty/env flags, e.g. $80=50%, $40=25%)
    ;   +2: duty1 (Pulse 2 duty/env flags)
    ;   +3..4: ptr to Pulse 1 track
    ;   +5..6: ptr to Pulse 2 track
    ;   +7..8: ptr to Triangle track
    ;   +9..10: ptr to Noise track
    LDY #$00
    LDA (ptr0), Y
    STA mus_speed
    INY
    LDA (ptr0), Y
    STA mus_duty0
    INY
    LDA (ptr0), Y
    STA mus_duty1
    INY
    LDA (ptr0), Y
    STA mus_ptr0
    INY
    LDA (ptr0), Y
    STA mus_ptr0+1
    INY
    LDA (ptr0), Y
    STA mus_ptr1
    INY
    LDA (ptr0), Y
    STA mus_ptr1+1
    INY
    LDA (ptr0), Y
    STA mus_ptr2
    INY
    LDA (ptr0), Y
    STA mus_ptr2+1
    INY
    LDA (ptr0), Y
    STA mus_ptr3
    INY
    LDA (ptr0), Y
    STA mus_ptr3+1

    LDA #$01
    STA mus_wait0
    STA mus_wait1
    STA mus_wait2
    STA mus_wait3
    STA mus_tick
    LDA #$00
    STA mus_vol0
    STA mus_vol1

    ; Restore PRG1 bank, ptr0, Y, X
    PLA
    STA prg1_bank
    LDA #MMC3_R7_PRG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA prg1_bank
    STA MMC3_BANK_DATA
    PLA
    STA ptr0+1
    PLA
    STA ptr0
    PLA
    TAY
    PLA
    TAX
@same:
    RTS

@stop_all:
    LDA #$30
    STA SQ1_VOL
    STA SQ2_VOL
    STA NOISE_VOL
    LDA #$00
    STA TRI_LINEAR
    RTS

; ============================================================================
; audio_play_sfx: A = SFX_* ID (100% register & ZP scratch safe!)
; ============================================================================
audio_play_sfx:
    CMP #$00
    BEQ @done
    PHA                     ; Save SFX ID on stack (never clobber tmp7!)
    TXA
    PHA
    TYA
    PHA
    LDA ptr2
    PHA
    LDA ptr2+1
    PHA

    ; Switch $A000 -> PRG_MUSIC_DATA temporarily
    LDA prg1_bank
    PHA
    LDA #MMC3_R7_PRG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA #PRG_MUSIC_DATA
    STA MMC3_BANK_DATA

    ; Read SFX ID cleanly from stack: SP+6 = SFX ID
    TSX
    LDA $0106, X
    TAX
    DEX
    LDA sfx_table_lo, X
    STA ptr2
    LDA sfx_table_hi, X
    STA ptr2+1
    LDY #$00
    LDA (ptr2), Y           ; Channel byte: 0 = Pulse 1, 1 = Noise
    BNE @is_noise
    ; Pulse 1 SFX
    LDA ptr2
    CLC
    ADC #$01
    STA sfx_ptr_sq1
    LDA ptr2+1
    ADC #$00
    STA sfx_ptr_sq1+1
    LDA #$01
    STA sfx_active_sq1
    STA sfx_timer_sq1
    JMP @restore
@is_noise:
    LDA ptr2
    CLC
    ADC #$01
    STA sfx_ptr_noi
    LDA ptr2+1
    ADC #$00
    STA sfx_ptr_noi+1
    LDA #$01
    STA sfx_active_noi
    STA sfx_timer_noi

@restore:
    PLA
    STA prg1_bank
    LDA #MMC3_R7_PRG1
    STA mmc3_sel_shadow
    STA MMC3_BANK_SEL
    LDA prg1_bank
    STA MMC3_BANK_DATA
    PLA
    STA ptr2+1
    PLA
    STA ptr2
    PLA
    TAY
    PLA
    TAX
    PLA                     ; Pop saved SFX ID
@done:
    RTS

; ============================================================================
; audio_tick: Called ONCE per frame inside NMI!
; Saves/restores PRG1 bank ($A000-$BFFF) cleanly.
; ============================================================================
audio_tick:
    LDA prg1_bank
    PHA
    LDA #MMC3_R7_PRG1
    STA MMC3_BANK_SEL
    LDA #PRG_MUSIC_DATA
    STA MMC3_BANK_DATA

    ; --- 1. Update SFX Pulse 1 ---
    LDA sfx_active_sq1
    BEQ @no_sfx1
    DEC sfx_timer_sq1
    BNE @no_sfx1
    LDY #$00
    LDA (sfx_ptr_sq1), Y    ; duration (0 = end)
    BNE @sfx1_play
    STA sfx_active_sq1
    LDA #$30
    STA SQ1_VOL
    JMP @no_sfx1
@sfx1_play:
    STA sfx_timer_sq1
    INY
    LDA (sfx_ptr_sq1), Y    ; vol/duty
    STA SQ1_VOL
    INY
    LDA (sfx_ptr_sq1), Y    ; timer lo
    STA SQ1_LO
    INY
    LDA (sfx_ptr_sq1), Y    ; timer hi
    STA SQ1_HI
    LDA sfx_ptr_sq1
    CLC
    ADC #$04
    STA sfx_ptr_sq1
    BCC @no_sfx1
    INC sfx_ptr_sq1+1
@no_sfx1:

    ; --- 2. Update SFX Noise ---
    LDA sfx_active_noi
    BEQ @no_sfxn
    DEC sfx_timer_noi
    BNE @no_sfxn
    LDY #$00
    LDA (sfx_ptr_noi), Y
    BNE @sfxn_play
    STA sfx_active_noi
    LDA #$30
    STA NOISE_VOL
    JMP @no_sfxn
@sfxn_play:
    STA sfx_timer_noi
    INY
    LDA (sfx_ptr_noi), Y    ; vol
    STA NOISE_VOL
    INY
    LDA (sfx_ptr_noi), Y    ; period
    STA NOISE_LO
    LDA #$08
    STA NOISE_HI
    LDA sfx_ptr_noi
    CLC
    ADC #$03
    STA sfx_ptr_noi
    BCC @no_sfxn
    INC sfx_ptr_noi+1
@no_sfxn:

    ; --- 3. Update Music ---
    LDA cur_song
    BEQ @done_audio
    LDA mus_paused
    BNE @done_audio

    ; Gentle warm sustained organ-like envelope (slow decay to steady vol 7/6, never spooky/thin!)
    LDA frame_lo
    AND #$07
    BNE @no_env
    LDA mus_vol0
    CMP #$08
    BCC @env1
    DEC mus_vol0
    LDA sfx_active_sq1
    BNE @env1
    LDA mus_vol0
    ORA mus_duty0
    ORA #$30
    STA SQ1_VOL
@env1:
    LDA mus_vol1
    CMP #$06
    BCC @no_env
    DEC mus_vol1
    LDA mus_vol1
    ORA mus_duty1
    ORA #$30
    STA SQ2_VOL
@no_env:

    DEC mus_tick
    BNE @done_audio
    LDA mus_speed
    STA mus_tick

    ; ---- Channel 0: Pulse 1 ----
    JSR tick_ch0
    ; ---- Channel 1: Pulse 2 ----
    JSR tick_ch1
    ; ---- Channel 2: Triangle ----
    JSR tick_ch2
    ; ---- Channel 3: Noise Percussion ----
    JSR tick_ch3

@done_audio:
    ; Restore PRG1 bank
    PLA
    STA prg1_bank
    LDA #MMC3_R7_PRG1
    STA MMC3_BANK_SEL
    LDA prg1_bank
    STA MMC3_BANK_DATA
    RTS

; Track byte stream format:
;   Note byte: $01..$48 = MIDI-relative note index (C2..B7), followed by duration (1..64 ticks)
;   $00 = Rest, followed by duration
;   $FE = Sustain/Tie (hold current note), followed by duration
;   $FF = Loop: followed by 16-bit target address (lo, hi)

tick_ch0:
    DEC mus_wait0
    BNE @ret
@fetch:
    LDY #$00
    LDA (mus_ptr0), Y
    CMP #$FF
    BNE @not_loop
    INY
    LDA (mus_ptr0), Y
    TAX
    INY
    LDA (mus_ptr0), Y
    STA mus_ptr0+1
    STX mus_ptr0
    JMP @fetch
@not_loop:
    STA mus_note0
    INY
    LDA (mus_ptr0), Y
    STA mus_wait0
    LDA mus_ptr0
    CLC
    ADC #$02
    STA mus_ptr0
    BCC @nc
    INC mus_ptr0+1
@nc:
    LDA mus_note0
    CMP #$FE
    BEQ @ret                ; tie/hold
    CMP #$00
    BNE @play
    ; Rest
    LDA #$00
    STA mus_vol0
    LDA sfx_active_sq1
    BNE @ret
    LDA #$30
    STA SQ1_VOL
    RTS
@play:
    TAX
    LDA #$0B                ; Attack volume 11
    STA mus_vol0
    LDA sfx_active_sq1
    BNE @ret
    LDA mus_duty0
    ORA #$3B
    STA SQ1_VOL
    LDA note_period_lo, X
    STA SQ1_LO
    LDA note_period_hi, X
    ORA #$08
    STA SQ1_HI
@ret:
    RTS

tick_ch1:
    DEC mus_wait1
    BNE @ret
@fetch:
    LDY #$00
    LDA (mus_ptr1), Y
    CMP #$FF
    BNE @not_loop
    INY
    LDA (mus_ptr1), Y
    TAX
    INY
    LDA (mus_ptr1), Y
    STA mus_ptr1+1
    STX mus_ptr1
    JMP @fetch
@not_loop:
    STA mus_note1
    INY
    LDA (mus_ptr1), Y
    STA mus_wait1
    LDA mus_ptr1
    CLC
    ADC #$02
    STA mus_ptr1
    BCC @nc
    INC mus_ptr1+1
@nc:
    LDA mus_note1
    CMP #$FE
    BEQ @ret
    CMP #$00
    BNE @play
    LDA #$00
    STA mus_vol1
    LDA #$30
    STA SQ2_VOL
    RTS
@play:
    TAX
    LDA #$09                ; Slightly softer harmony attack
    STA mus_vol1
    LDA mus_duty1
    ORA #$39
    STA SQ2_VOL
    LDA note_period_lo, X
    STA SQ2_LO
    LDA note_period_hi, X
    ORA #$08
    STA SQ2_HI
@ret:
    RTS

tick_ch2:
    DEC mus_wait2
    BNE @ret
@fetch:
    LDY #$00
    LDA (mus_ptr2), Y
    CMP #$FF
    BNE @not_loop
    INY
    LDA (mus_ptr2), Y
    TAX
    INY
    LDA (mus_ptr2), Y
    STA mus_ptr2+1
    STX mus_ptr2
    JMP @fetch
@not_loop:
    STA mus_note2
    INY
    LDA (mus_ptr2), Y
    STA mus_wait2
    LDA mus_ptr2
    CLC
    ADC #$02
    STA mus_ptr2
    BCC @nc
    INC mus_ptr2+1
@nc:
    LDA mus_note2
    CMP #$FE
    BEQ @ret
    CMP #$00
    BNE @play
    LDA #$80                ; Silence triangle
    STA TRI_LINEAR
    RTS
@play:
    ; NES Triangle plays 1 octave lower than Pulse for the same timer,
    ; so add +12 semitones to look up exact concert pitch!
    CLC
    ADC #12
    TAX
    LDA #$FF                ; Full triangle linear counter
    STA TRI_LINEAR
    LDA note_period_lo, X
    STA TRI_LO
    LDA note_period_hi, X
    ORA #$08
    STA TRI_HI
@ret:
    RTS

tick_ch3:
    DEC mus_wait3
    BNE @ret
@fetch:
    LDY #$00
    LDA (mus_ptr3), Y
    CMP #$FF
    BNE @not_loop
    INY
    LDA (mus_ptr3), Y
    TAX
    INY
    LDA (mus_ptr3), Y
    STA mus_ptr3+1
    STX mus_ptr3
    JMP @fetch
@not_loop:
    TAX                     ; drum type: 0=rest, 1=hihat, 2=snare, 3=kick
    INY
    LDA (mus_ptr3), Y
    STA mus_wait3
    LDA mus_ptr3
    CLC
    ADC #$02
    STA mus_ptr3
    BCC @nc
    INC mus_ptr3+1
@nc:
    LDA sfx_active_noi
    BNE @ret
    TXA
    BEQ @rest
    CMP #$01
    BEQ @hat
    CMP #$02
    BEQ @snare
    ; kick
    LDA #$16
    STA NOISE_VOL
    LDA #$0D
    STA NOISE_LO
    LDA #$08
    STA NOISE_HI
    RTS
@hat:
    LDA #$12
    STA NOISE_VOL
    LDA #$02
    STA NOISE_LO
    LDA #$08
    STA NOISE_HI
    RTS
@snare:
    LDA #$17
    STA NOISE_VOL
    LDA #$07
    STA NOISE_LO
    LDA #$08
    STA NOISE_HI
    RTS
@rest:
    LDA #$30
    STA NOISE_VOL
@ret:
    RTS
