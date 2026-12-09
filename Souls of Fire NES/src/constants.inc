; ============================================================================
; SOULS OF FIRE - Hardware & Game Constants (NES / MMC3 Mapper 4)
; Author: Alexander VonFox (2026)
; ============================================================================

; --- NES PPU Registers ---
PPUCTRL         = $2000
PPUMASK         = $2001
PPUSTATUS       = $2002
OAMADDR         = $2003
OAMDATA         = $2004
PPUSCROLL       = $2005
PPUADDR         = $2006
PPUDATA         = $2007
OAMDMA          = $4014

; --- NES APU Registers ---
SQ1_VOL         = $4000
SQ1_SWEEP       = $4001
SQ1_LO          = $4002
SQ1_HI          = $4003
SQ2_VOL         = $4004
SQ2_SWEEP       = $4005
SQ2_LO          = $4006
SQ2_HI          = $4007
TRI_LINEAR      = $4008
TRI_LO          = $400A
TRI_HI          = $400B
NOISE_VOL       = $400C
NOISE_LO        = $400E
NOISE_HI        = $400F
DMC_FREQ        = $4010
DMC_RAW         = $4011
APU_STATUS      = $4015
APU_FRAME       = $4017

; --- NES Controller ---
JOY1            = $4016
JOY2            = $4017

BTN_A           = $80
BTN_B           = $40
BTN_SELECT      = $20
BTN_START       = $10
BTN_UP          = $08
BTN_DOWN        = $04
BTN_LEFT        = $02
BTN_RIGHT       = $01

; --- MMC3 (Mapper 4) Registers ---
MMC3_BANK_SEL   = $8000
MMC3_BANK_DATA  = $8001
MMC3_MIRROR     = $A000
MMC3_PRG_RAM    = $A001
MMC3_IRQ_LATCH  = $C000
MMC3_IRQ_RELOAD = $C001
MMC3_IRQ_DIS    = $E000
MMC3_IRQ_EN     = $E001

; MMC3 Bank Select IDs (CHR A12 inversion = 0, PRG mode = 0)
MMC3_R0_BG0     = $00   ; 2KB BG at $0000-$07FF (even 1KB bank)
MMC3_R1_BG1     = $01   ; 2KB BG at $0800-$0FFF (even 1KB bank)
MMC3_R2_SP0     = $02   ; 1KB SP at $1000-$13FF
MMC3_R3_SP1     = $03   ; 1KB SP at $1400-$17FF
MMC3_R4_SP2     = $04   ; 1KB SP at $1800-$1BFF
MMC3_R5_SP3     = $05   ; 1KB SP at $1C00-$1FFF
MMC3_R6_PRG0    = $06   ; 8KB PRG at $8000-$9FFF
MMC3_R7_PRG1    = $07   ; 8KB PRG at $A000-$BFFF

; --- PRG Bank IDs ---
PRG_TITLE       = 0
PRG_OVERWORLD   = 1
PRG_DUNGEON     = 2
PRG_TEMPLE      = 3
PRG_DUNG1_DATA  = 4
PRG_DUNG2_DATA  = 5
PRG_DUNG3_DATA  = 6
PRG_DUNG4_DATA  = 7
PRG_DUNG5_DATA  = 8
PRG_MUSIC_DATA  = 9

; --- CHR 1KB Bank IDs (64KB total = banks 0..63) ---
; BG 2KB pairs (must be even for R0/R1):
CHR_BG_FONT     = 0     ; 0-1: Font, UI borders, HUD icons, 10 mystery rune symbols
CHR_BG_KITSUNE  = 2     ; 2-3: Kitsune Silver-Armor Skeleton HUD portraits (all 6 stages!)
CHR_BG_TITLE0   = 4     ; 4-5: Title Screen sky, grass, split swords, banner base
CHR_BG_TITLE1   = 6     ; 6-7: Title Screen "SOULS OF FIRE" giant stylized lettering & angled swords
CHR_BG_MAP0     = 8     ; 8-9: Overworld map terrain, mountains, trees, castles, temple
CHR_BG_MAP1     = 10    ; 10-11: Pentagram line segments, glow tiles, castle badges
CHR_BG_DUNG_A   = 12    ; 12-13: Dungeon tileset A (D1 Black Wolf / D2 Red Wolf stone fortress)
CHR_BG_DUNG_B   = 14    ; 14-15: Dungeon tileset B (D3 Alligator swamp / D4 Frost Fox / D5 Shark reef)
CHR_BG_END0     = 16    ; 16-17: Ending meadow, grand oak tree, carved "A+C" bark
CHR_BG_END1     = 18    ; 18-19: Ending Kitsune & Penelo embracing under the tree + Temple grand scroll
CHR_BG_EXTRA0   = 20    ; 20-21: Cipher chart & Temple interior pillars

; Sprite 1KB banks (for R2/R3/R4/R5):
CHR_SP_PL_0     = 32    ; Player armor stage 0 (Cloaked Youngling)
CHR_SP_PL_1     = 33    ; Player armor stage 1 (+Gold Left Arm)
CHR_SP_PL_2     = 34    ; Player armor stage 2 (+Gold Right Arm)
CHR_SP_PL_3     = 35    ; Player armor stage 3 (+Gold Left Leg)
CHR_SP_PL_4     = 36    ; Player armor stage 4 (+Gold Right Leg)
CHR_SP_PL_5     = 37    ; Player armor stage 5 (+Gold Torso & Helm)
CHR_SP_WEAPONS  = 38    ; Sword slashes, fireballs, scrolls, hearts, sparkles, falling title sword
CHR_SP_TITLE_SW = 39    ; Title screen animated falling/splitting silver-gold sword sprites
CHR_SP_ENEMY_D1 = 40    ; Dungeon 1: Black Wolf People + Alpha Wolf Guardian
CHR_SP_ENEMY_D2 = 41    ; Dungeon 2: Red Wolf People + Crimson Guardian
CHR_SP_ENEMY_D3 = 42    ; Dungeon 3: Green Alligator People + Swamp King Guardian
CHR_SP_ENEMY_D4 = 43    ; Dungeon 4: White Fox People + Frost Kitsune Guardian
CHR_SP_ENEMY_D5 = 44    ; Dungeon 5: Yellow Shark People + Abyssal Shark Guardian
CHR_SP_OVERWLD  = 45    ; Overworld player sprite, temple sparkle, pentagram pulse orb
CHR_SP_ENDING   = 46    ; Ending: Unmasked Penelo (Yellow Armored Shark) & Kitsune (Silver Skeleton)

; --- Game States ---
STATE_TITLE     = 0
STATE_CODE_ENT  = 1
STATE_OVERWORLD = 2
STATE_DUNGEON   = 3
STATE_TEMPLE    = 4
STATE_ENDING    = 5

; --- Music Track IDs ---
SONG_NONE       = 0
SONG_TWIN_SOULS = 1     ; Exact Twin Souls (5).wav 3-voice transcription!
SONG_OVERWORLD  = 2     ; Mystical pentagram overworld theme
SONG_DUNG_CRYPT = 3     ; Driving gothic action theme (D1, D2, D4)
SONG_DUNG_DEEP  = 4     ; Fierce cavern/abyss theme (D3, D5)
SONG_BOSS       = 5     ; Intense guardian battle theme
SONG_TEMPLE     = 6     ; Sacred mystery & cipher reveal theme
SONG_ENDING     = 7     ; Tender love story variation of Twin Souls
SONG_VICTORY    = 8     ; Dungeon clear & armor fanfare

; --- SFX IDs ---
SFX_NONE        = 0
SFX_CURSOR      = 1
SFX_CONFIRM     = 2
SFX_SWORD       = 3
SFX_FIREBALL    = 4
SFX_JUMP        = 5
SFX_HIT         = 6
SFX_HURT        = 7
SFX_SCROLL      = 8
SFX_WARP        = 9
SFX_SWORD_LAND  = 10
SFX_SWORD_SPLIT = 11
SFX_HEART       = 12
SFX_CHECKPOINT  = 13
SFX_BOSS_DIE    = 14

; --- Dungeon Metatile Types (16x16 metatiles) ---
MT_AIR          = 0
MT_SOLID        = 1     ; Main dungeon brick/wall
MT_FLOOR        = 2     ; Top floor stone with trim
MT_PLAT         = 3     ; One-way jump-through platform
MT_SPIKE        = 4     ; Hazard spikes
MT_LADDER       = 5     ; Climbable ladder / vine
MT_PILLAR       = 6     ; Decorative background pillar (passable)
MT_TORCH        = 7     ; Decorative wall torch (passable)
MT_EXIT_L       = 8     ; Room exit left / doorway
MT_EXIT_R       = 9     ; Room exit right / doorway
MT_EXIT_UP      = 10    ; Vertical exit up (climb ladder)
MT_EXIT_DN      = 11    ; Vertical exit down (drop / ladder)
MT_WATER        = 12    ; Hazard pit / lava / deep water
MT_CHECKPT      = 13    ; Checkpoint brazier
MT_SWORD_PED    = 14    ; Dungeon 1 Sword pedestal!
MT_SCROLL_PED   = 15    ; Scroll shrine pedestal

; --- Gameplay Constants ---
HUD_SPLIT_LINE  = 183   ; MMC3 IRQ fires at scanline 184 (rows 23..29 = static bottom HUD)
PLAY_BOTTOM_Y   = 180   ; Sprites clipped below here so they never bleed into bottom HUD
MAX_ENEMIES     = 6
MAX_FIREBALLS   = 3
MAX_EPROJS      = 4
ROOMS_PER_DUNG  = 24    ; 24 full rooms/screens per dungeon (~SMB 8-1 length + vertical shafts!)
