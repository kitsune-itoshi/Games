; ============================================================================
; SOULS OF FIRE - iNES Header & 64KB CHR-ROM Inclusion (MMC3 Mapper 4)
; ============================================================================

.segment "HEADER"
    .byte "NES", $1A        ; iNES magic
    .byte 8                 ; 8 x 16KB PRG-ROM = 128KB (16 x 8KB MMC3 banks)
    .byte 8                 ; 8 x 8KB CHR-ROM  = 64KB  (64 x 1KB MMC3 banks)
    .byte $41               ; Mapper 4 (MMC3) low nibble = 4, Vertical Mirroring = 1
    .byte $00               ; Mapper high nibble = 0, iNES 1.0
    .byte $00, $00, $00, $00, $00, $00, $00, $00

.segment "CHARS"
    .incbin "../assets/chr_full.chr"
