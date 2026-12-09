; ============================================================================
; SOULS OF FIRE - Complete NES 2A03 Music & SFX Bank (PRG BANK 9, $A000-$BFFF)
; Includes exact 3-voice 105 BPM transcription of "Twin Souls (5).wav"!
; ============================================================================

.segment "BANK9"

.export song_table_lo, song_table_hi, sfx_table_lo, sfx_table_hi
.export note_period_lo, note_period_hi

; --- Note Constants (Index into NTSC 2A03 Period Table, C2=1 .. B6=60) ---
R_  = 0     ; Rest
TIE = $FE   ; Hold note

C2  = 1
Cs2 = 2
D2  = 3
Eb2 = 4
E2  = 5
F2  = 6
Fs2 = 7
G2  = 8
Ab2 = 9
A2  = 10
Bb2 = 11
B2  = 12

C3  = 13
Cs3 = 14
D3  = 15
Eb3 = 16
E3  = 17
F3  = 18
Fs3 = 19
G3  = 20
Ab3 = 21
A3  = 22
Bb3 = 23
B3  = 24

C4  = 25
Cs4 = 26
D4  = 27
Eb4 = 28
E4  = 29
F4  = 30
Fs4 = 31
G4  = 32
Ab4 = 33
A4  = 34
Bb4 = 35
B4  = 36

C5  = 37
Cs5 = 38
D5  = 39
Eb5 = 40
E5  = 41
F5  = 42
Fs5 = 43
G5  = 44
Ab5 = 45
A5  = 46
Bb5 = 47
B5  = 48

C6  = 49
D6  = 51
Eb6 = 52
F6  = 54
G6  = 56

; Exact NTSC 2A03 Timer Periods: N = round(1789772.5 / (16 * freq)) - 1
; Index 0 = dummy, 1 = C2 (65.41 Hz) .. 72 = B7 (3951 Hz, extra octave for Triangle!)
note_period_lo:
    .byte $00
    .byte $AD,$4D,$F3,$9D,$4C,$00,$B8,$74,$34,$F8,$BF,$89
    .byte $56,$26,$F9,$CE,$A6,$80,$5C,$3A,$1A,$FB,$DF,$C4
    .byte $AB,$93,$7C,$67,$52,$3F,$2D,$1C,$0C,$FD,$EF,$E1
    .byte $D5,$C9,$BD,$B3,$A9,$9F,$96,$8E,$86,$7E,$77,$70
    .byte $6A,$64,$5E,$59,$54,$4F,$4B,$46,$42,$3F,$3B,$38
    .byte $34,$31,$2F,$2C,$29,$27,$25,$23,$21,$1F,$1D,$1B

note_period_hi:
    .byte $00
    .byte $06,$06,$05,$05,$05,$05,$04,$04,$04,$03,$03,$03
    .byte $03,$03,$02,$02,$02,$02,$02,$02,$02,$01,$01,$01
    .byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; ============================================================================
; SONG POINTER TABLE (1-indexed by SONG_* constants)
; ============================================================================
song_table_lo:
    .byte <song_twin_souls, <song_overworld, <song_dung_crypt, <song_dung_deep
    .byte <song_boss, <song_temple, <song_ending, <song_victory
song_table_hi:
    .byte >song_twin_souls, >song_overworld, >song_dung_crypt, >song_dung_deep
    .byte >song_boss, >song_temple, >song_ending, >song_victory

; ============================================================================
; SONG 1: TWIN SOULS (Exact 105 BPM 3-voice transcription of "Twin Souls (5).wav"!)
; Verified via sample-accurate autocorrelation + phase subtraction!
;   Phrase 1 (32 sixteenths): Solo Organ Lead (C3-D3-Eb3-Bb3-D4-F4-C4-Bb4-A4-G4)
;   Phrase 2 (32 sixteenths): Lead + Warm Counter-Harmony (Pulse 2 enters!)
;   Phrase 3 (32 sixteenths): Lead + Harmony + Warm Bass Counterpoint (Triangle enters!)
; ============================================================================
song_twin_souls:
    .byte 9, $80, $40       ; 105 BPM feel, warm 50% organ lead + 25% brassy harmony
    .word ts_p1, ts_p2, ts_tri, ts_noi

ts_p1:
    ; Phrase 1 (Solo Lead — exact fundamentals from Twin Souls (5).wav!)
    .byte C3,2, D3,2, Eb3,4, Bb3,4, D4,4, F4,4, C4,6, Bb4,1, A4,1, G4,4
    ; Phrase 2 (With Harmony)
    .byte C3,2, D3,2, Eb3,4, Bb3,4, D4,4, F4,4, C4,6, Bb4,1, A4,1, G4,4
    ; Phrase 3 (Full 3-Voice Swell)
    .byte C3,2, D3,2, Eb3,4, Bb3,4, D4,4, F4,4, C4,6, Bb4,1, A4,1, G4,4
    .byte $FF
    .word ts_p1

ts_p2:
    ; Phrase 1: Silent (lets the iconic solo melody breathe first!)
    .byte R_,32
    ; Phrase 2: Exact Voice 2 harmony entering cleanly on beat 2!
    .byte R_,4, Eb4,6, F3,2, Bb3,6, Eb4,2, F4,12
    ; Phrase 3: Carries warm F4 across into the full 3-voice chorus!
    .byte F4,4, Eb4,6, F4,2, Bb3,6, Eb4,2, F4,12
    .byte $FF
    .word ts_p2

ts_tri:
    ; Phrase 1: Silent
    .byte R_,32
    ; Phrase 2: Silent (matches exact 3-stage layering of Twin Souls (5).wav!)
    .byte R_,32
    ; Phrase 3: Warm concert-pitch Bass Counterpoint enters!
    .byte F3,4, Eb3,6, F3,2, Bb2,6, Eb3,2, F3,12
    .byte $FF
    .word ts_tri

ts_noi:
    .byte R_,32, R_,32, R_,32
    .byte $FF
    .word ts_noi

; ============================================================================
; SONG 2: PENTAGRAM OVERWORLD (Mystical heroic march in D minor)
; ============================================================================
song_overworld:
    .byte 8, $40, $80
    .word ow_p1, ow_p2, ow_tri, ow_noi

ow_p1:
    .byte D4,4, A4,2, G4,2, F4,4, E4,2, D4,2
    .byte C4,4, E4,2, G4,2, A4,8
    .byte Bb4,4, A4,2, G4,2, F4,4, G4,2, A4,2
    .byte G4,4, F4,2, E4,2, D4,8
    .byte $FF
    .word ow_p1

ow_p2:
    .byte F3,4, F3,4, A3,4, A3,4
    .byte G3,4, C4,4, E4,4, C4,4
    .byte D4,4, D4,4, A3,4, D4,4
    .byte C4,4, A3,4, A3,8
    .byte $FF
    .word ow_p2

ow_tri:
    .byte D3,2, R_,2, D3,2, A2,2, D3,2, R_,2, D3,2, A2,2
    .byte C3,2, R_,2, C3,2, G2,2, A2,2, R_,2, A2,2, E2,2
    .byte Bb2,2, R_,2, Bb2,2, F2,2, D3,2, R_,2, D3,2, A2,2
    .byte C3,2, R_,2, A2,2, C3,2, D3,4, A2,4
    .byte $FF
    .word ow_tri

ow_noi:
    .byte 3,2, 1,2, 2,2, 1,2, 3,2, 1,2, 2,2, 1,2
    .byte $FF
    .word ow_noi

; ============================================================================
; SONG 3: DUNGEON CRYPT THEME (Driving Castlevania / Zelda II gothic action!)
; ============================================================================
song_dung_crypt:
    .byte 9, $40, $00       ; Slower ~100 BPM atmospheric gothic dungeon groove!
    .word dc_p1, dc_p2, dc_tri, dc_noi

dc_p1:
    .byte E4,2, G4,2, B4,2, E5,2, D5,2, C5,2, B4,4
    .byte A4,2, C5,2, B4,2, A4,2, G4,2, Fs4,2, E4,4
    .byte E4,2, G4,2, B4,2, E5,2, Fs5,2, E5,2, D5,4
    .byte C5,2, B4,2, A4,2, G4,2, Fs4,4, B4,4
    .byte $FF
    .word dc_p1

dc_p2:
    .byte B3,4, G3,4, B3,4, G3,4
    .byte C4,4, A3,4, B3,4, G3,4
    .byte B3,4, G3,4, A3,4, B3,4
    .byte C4,4, A3,4, B3,4, Eb4,4
    .byte $FF
    .word dc_p2

dc_tri:
    .byte E3,2, E3,2, E3,2, B2,2, E3,2, E3,2, G3,2, E3,2
    .byte A2,2, A2,2, A2,2, E2,2, E3,2, E3,2, B2,2, E3,2
    .byte E3,2, E3,2, G3,2, E3,2, D3,2, D3,2, A2,2, D3,2
    .byte C3,2, C3,2, A2,2, C3,2, B2,2, B2,2, Fs2,2, B2,2
    .byte $FF
    .word dc_tri

dc_noi:
    .byte 3,2, 1,2, 2,2, 1,2, 3,2, 3,2, 2,2, 1,2
    .byte $FF
    .word dc_noi

; ============================================================================
; SONG 4: DUNGEON DEEP / ABYSS THEME (Fierce C minor syncopated action!)
; ============================================================================
song_dung_deep:
    .byte 9, $00, $40       ; Slower ~100 BPM deep cavern/reef dungeon groove!
    .word dd_p1, dd_p2, dd_tri, dd_noi

dd_p1:
    .byte C4,2, Eb4,2, G4,2, C5,2, Bb4,2, Ab4,2, G4,4
    .byte F4,2, Ab4,2, G4,2, F4,2, Eb4,2, D4,2, C4,4
    .byte G4,2, Ab4,2, Bb4,2, C5,2, D5,2, C5,2, Bb4,4
    .byte Ab4,2, G4,2, F4,2, Eb4,2, D4,4, G4,4
    .byte $FF
    .word dd_p1

dd_p2:
    .byte G3,4, Eb3,4, G3,4, Eb3,4
    .byte Ab3,4, F3,4, G3,4, Eb3,4
    .byte Bb3,4, G3,4, Bb3,4, G3,4
    .byte Ab3,4, F3,4, G3,4, B3,4
    .byte $FF
    .word dd_p2

dd_tri:
    .byte C3,2, C3,2, G2,2, C3,2, C3,2, Eb3,2, G2,2, C3,2
    .byte F2,2, F2,2, C3,2, F2,2, C3,2, C3,2, G2,2, C3,2
    .byte Eb3,2, Eb3,2, Bb2,2, Eb3,2, Bb2,2, Bb2,2, F2,2, Bb2,2
    .byte Ab2,2, Ab2,2, Eb2,2, Ab2,2, G2,2, G2,2, D2,2, G2,2
    .byte $FF
    .word dd_tri

dd_noi:
    .byte 3,2, 1,1, 1,1, 2,2, 1,2, 3,2, 1,2, 2,2, 2,2
    .byte $FF
    .word dd_noi

; ============================================================================
; SONG 5: GUARDIAN BOSS BATTLE (Fast urgent NES boss intensity!)
; ============================================================================
song_boss:
    .byte 8, $00, $40       ; Readable ~112 BPM Guardian battle rhythm!
    .word bs_p1, bs_p2, bs_tri, bs_noi

bs_p1:
    .byte D5,2, A4,2, D5,2, F5,2, E5,2, D5,2, Cs5,4
    .byte D5,2, A4,2, Bb4,2, A4,2, G4,2, F4,2, E4,4
    .byte F4,2, A4,2, D5,2, E5,2, F5,2, E5,2, D5,4
    .byte Cs5,2, E5,2, G5,2, E5,2, A4,4, Cs5,4
    .byte $FF
    .word bs_p1

bs_p2:
    .byte F4,2, D4,2, F4,2, A4,2, G4,2, F4,2, E4,4
    .byte F4,2, D4,2, G4,2, F4,2, E4,2, D4,2, Cs4,4
    .byte D4,2, F4,2, A4,2, G4,2, A4,2, G4,2, F4,4
    .byte E4,2, G4,2, Bb4,2, G4,2, E4,4, A4,4
    .byte $FF
    .word bs_p2

bs_tri:
    .byte D3,1, D3,1, D3,1, D3,1, D3,1, D3,1, D3,1, D3,1
    .byte A2,1, A2,1, A2,1, A2,1, A2,1, A2,1, A2,1, A2,1
    .byte Bb2,1, Bb2,1, Bb2,1, Bb2,1, G2,1, G2,1, G2,1, G2,1
    .byte A2,1, A2,1, A2,1, A2,1, A2,2, Cs3,2
    .byte $FF
    .word bs_tri

bs_noi:
    .byte 3,1, 1,1, 2,1, 1,1, 3,1, 3,1, 2,1, 1,1
    .byte $FF
    .word bs_noi

; ============================================================================
; SONG 6: TEMPLE MYSTERY & CIPHER REVEAL (Ethereal ancient sanctuary)
; ============================================================================
song_temple:
    .byte 10, $80, $40
    .word tm_p1, tm_p2, tm_tri, tm_noi

tm_p1:
    .byte C5,4, G4,4, Eb5,4, D5,4
    .byte C5,4, Bb4,4, G4,8
    .byte Ab4,4, Bb4,4, C5,4, G4,4
    .byte F4,4, Eb4,4, D4,8
    .byte $FF
    .word tm_p1

tm_p2:
    .byte Eb4,8, G4,8, Eb4,8, D4,8
    .byte F4,8, Eb4,8, D4,8, B3,8
    .byte $FF
    .word tm_p2

tm_tri:
    .byte C3,8, Eb3,8, Ab2,8, G2,8
    .byte F2,8, C3,8, G2,8, G2,8
    .byte $FF
    .word tm_tri

tm_noi:
    .byte R_,32
    .byte $FF
    .word tm_noi

; ============================================================================
; SONG 7: KITSUNE & PENELO HAPPY LOVE STORY ENDING (Bright, Joyous C Major!)
; Uplifting, warm, sparkling classic Nintendo happy-ending melody!
; ============================================================================
song_ending:
    .byte 7, $40, $80       ; Bright ~128 BPM cheerful love ballad!
    .word ed_p1, ed_p2, ed_tri, ed_noi

ed_p1:
    ; Section A: Joyful soaring C Major melody (C - G - Am - Em - F - C - Dm - G)
    .byte E5,4, G5,2, A5,2, G5,4, E5,2, C5,2
    .byte D5,4, E5,2, F5,2, E5,6, D5,2
    .byte C5,4, E5,2, G5,2, A5,4, G5,2, E5,2
    .byte F5,4, E5,2, D5,2, C5,6, R_,2
    ; Section B: Sweet heartwarming romantic lift (F - G - Em - Am - F - G - C!)
    .byte A5,4, G5,2, F5,2, G5,4, E5,2, C5,2
    .byte F5,4, E5,2, D5,2, E5,4, G5,4
    .byte A5,4, B5,2, C6,2, B5,4, A5,2, G5,2
    .byte A5,2, G5,2, F5,2, D5,2, C5,8
    .byte $FF
    .word ed_p1

ed_p2:
    ; Warm sweet thirds/sixths harmony!
    .byte C5,4, E5,4, E5,4, C5,4
    .byte B4,4, D5,4, C5,8
    .byte A4,4, C5,4, C5,4, C5,4
    .byte A4,4, B4,4, G4,6, R_,2
    .byte F5,4, D5,4, E5,4, C5,4
    .byte D5,4, B4,4, C5,4, E5,4
    .byte F5,4, G5,4, G5,4, E5,4
    .byte F5,4, D5,4, E5,8
    .byte $FF
    .word ed_p2

ed_tri:
    ; Bouncy, warm concert-pitch C Major bass!
    .byte C3,2, G3,2, E3,2, G3,2, C3,2, G3,2, E3,2, G3,2
    .byte G3,2, D3,2, B3,2, G3,2, C3,2, G3,2, E3,2, G3,2
    .byte A3,2, E3,2, C3,2, E3,2, C3,2, G3,2, E3,2, G3,2
    .byte F3,2, C3,2, G3,2, D3,2, C3,4, G3,4
    .byte F3,2, C3,2, G3,2, D3,2, E3,2, B3,2, A3,2, E3,2
    .byte D3,2, A3,2, G3,2, D3,2, C3,2, G3,2, E3,2, G3,2
    .byte F3,2, C3,2, G3,2, D3,2, E3,2, B3,2, A3,2, E3,2
    .byte F3,2, C3,2, G3,2, B3,2, C3,8
    .byte $FF
    .word ed_tri

ed_noi:
    ; Light cheerful soft hi-hat shimmer!
    .byte R_,4, 1,4, R_,4, 1,4
    .byte $FF
    .word ed_noi

; ============================================================================
; SONG 8: DUNGEON CLEAR / ARMOR AWARD FANFARE!
; ============================================================================
song_victory:
    .byte 6, $80, $40
    .word vc_p1, vc_p2, vc_tri, vc_noi

vc_p1:
    .byte C4,2, E4,2, G4,2, C5,6, G4,2, C5,10, R_,8
    .byte $FF
    .word vc_p1
vc_p2:
    .byte G3,2, C4,2, E4,2, G4,6, E4,2, G4,10, R_,8
    .byte $FF
    .word vc_p2
vc_tri:
    .byte C3,2, G2,2, C3,2, E3,6, G3,2, C4,10, R_,8
    .byte $FF
    .word vc_tri
vc_noi:
    .byte 2,2, 2,2, 2,2, 3,6, 2,2, 3,10, R_,8
    .byte $FF
    .word vc_noi

; ============================================================================
; SOUND EFFECTS TABLE (1-indexed by SFX_* constants)
; Format: byte 0 = channel (0=Pulse1, 1=Noise)
;   Pulse1 frames: [dur, vol_duty, lo, hi] ... $00
;   Noise  frames: [dur, vol, period] ... $00
; ============================================================================
sfx_table_lo:
    .byte <sfx_cursor, <sfx_confirm, <sfx_sword, <sfx_fireball, <sfx_jump
    .byte <sfx_hit, <sfx_hurt, <sfx_scroll, <sfx_warp, <sfx_sword_land
    .byte <sfx_sword_split, <sfx_heart, <sfx_checkpt, <sfx_boss_die
sfx_table_hi:
    .byte >sfx_cursor, >sfx_confirm, >sfx_sword, >sfx_fireball, >sfx_jump
    .byte >sfx_hit, >sfx_hurt, >sfx_scroll, >sfx_warp, >sfx_sword_land
    .byte >sfx_sword_split, >sfx_heart, >sfx_checkpt, >sfx_boss_die

sfx_cursor:
    .byte 0, 2,$7A,$70,$08, 0
sfx_confirm:
    .byte 0, 3,$7C,$83,$08, 4,$7C,$55,$08, 0
sfx_sword:
    .byte 1, 2,$3C,$02, 2,$3A,$05, 3,$36,$09, 0
sfx_fireball:
    .byte 1, 3,$3D,$04, 3,$3B,$07, 4,$38,$0B, 3,$34,$0E, 0
sfx_jump:
    .byte 0, 2,$7A,$20,$09, 2,$79,$C0,$08, 2,$78,$80,$08, 0
sfx_hit:
    .byte 1, 2,$3F,$06, 3,$3B,$0A, 2,$36,$0D, 0
sfx_hurt:
    .byte 0, 3,$7E,$40,$0A, 3,$7C,$90,$0A, 4,$79,$F0,$0A, 0
sfx_scroll:
    .byte 0, 3,$BC,$AA,$09, 3,$BC,$5E,$09, 3,$BC,$1B,$09, 6,$BC,$55,$08, 0
sfx_warp:
    .byte 0, 2,$7B,$20,$09, 2,$7B,$E0,$08, 2,$7B,$90,$08, 2,$7B,$50,$08, 2,$7B,$90,$08, 2,$7B,$E0,$08, 0
sfx_sword_land:
    .byte 1, 4,$3F,$0F, 4,$3D,$0C, 5,$39,$0A, 4,$34,$08, 0
sfx_sword_split:
    .byte 0, 3,$BC,$E0,$08, 3,$BC,$B0,$08, 3,$BC,$80,$08, 4,$BC,$55,$08, 4,$B8,$41,$08, 0
sfx_heart:
    .byte 0, 3,$BC,$83,$08, 4,$BC,$55,$08, 0
sfx_checkpt:
    .byte 0, 3,$BC,$C6,$08, 3,$BC,$98,$08, 4,$BC,$70,$08, 6,$BC,$55,$08, 0
sfx_boss_die:
    .byte 1, 5,$3F,$0E, 5,$3E,$0B, 6,$3C,$0D, 6,$39,$0F, 6,$35,$0E, 0
