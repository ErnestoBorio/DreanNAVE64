; ==============================================================================
; SPRITES_DATA.ASM - Complete 42 Hardware Sprite Definitions
; ==============================================================================
; Total: 42 Sprites x 64 bytes = 2,688 bytes ($0A80: $3000 - $3A7F)
; Each sprite consists of 63 data bytes (21 rows x 3 bytes) + 1 padding byte.
; Sprites 1..17 are imported from the master sprite sheet.
; Sprites 18..20 provide the new Bonus items (B, E, P).
; Sprites 21..23 provide the 3-frame monochrome explosion sequence.
; Sprites 24..27 provide the 4-sprite (2x2) multicolor Big Skull boss.
; Sprites 28..31 provide the 4-sprite (2x2) multicolor Big Scorpion boss.
; Sprites 32..35 provide the 4-sprite (2x2) multicolor Dreadnought boss.
; Sprites 36..39 provide the 4-sprite (2x2) multicolor All-Seeing Eye boss.
; Sprite  40     provides the Saturn gravitational hazard (Multicolor).
; Sprites 41..42 provide the 2-frame Space Invader enemy (Monochrome Hi-Res).
; ==============================================================================

; ------------------------------------------------------------------------------
; Sprite Block Pointer Indices (Assuming Base $3000 / Block 192)
; ------------------------------------------------------------------------------
SPRITE_PTR_PLAYER_SHIP_1   = 192  ; Sprite 1: Player Ship Stage 1 (Multicolor)
SPRITE_PTR_PLAYER_SHIP_2   = 193  ; Sprite 2: Player Ship Stage 2 (Multicolor)
SPRITE_PTR_PLAYER_SHIP_3   = 194  ; Sprite 3: Player Ship Stage 3 (Multicolor)
SPRITE_PTR_ENEMY_1         = 195  ; Sprite 4: Enemy Ship 1 (Multicolor)
SPRITE_PTR_ENEMY_2         = 196  ; Sprite 5: Enemy Ship 2 (Multicolor)
SPRITE_PTR_ENEMY_3         = 197  ; Sprite 6: Enemy Ship 3 - Interceptor (Multicolor)
SPRITE_PTR_ENEMY_4         = 198  ; Sprite 7: Enemy Ship 4 - Scorpion (Multicolor)
SPRITE_PTR_ENEMY_5         = 199  ; Sprite 8: Enemy Ship 5 - Batplane (Multicolor)
SPRITE_PTR_ENEMY_6         = 200  ; Sprite 9: Enemy Ship 6 - Spider (Multicolor)
SPRITE_PTR_ENEMY_7         = 201  ; Sprite 10: Enemy Ship 7 - The Eye (Multicolor)
SPRITE_PTR_ENEMY_8         = 202  ; Sprite 11: Enemy Ship 8 - Death (Multicolor)
SPRITE_PTR_PLAYER_SHOT_1   = 203  ; Sprite 12: Player Shot Level 1 (Monochrome Hi-Res)
SPRITE_PTR_PLAYER_SHOT_2   = 204  ; Sprite 13: Player Shot Level 2 (Monochrome Hi-Res Dual)
SPRITE_PTR_PLAYER_SHOT_3   = 205  ; Sprite 14: Player Shot Level 3 (Monochrome Hi-Res Triple)
SPRITE_PTR_ENEMY_SHOT_1    = 206  ; Sprite 15: Enemy Shot 1 (Monochrome Hi-Res Single)
SPRITE_PTR_ENEMY_SHOT_2    = 207  ; Sprite 16: Enemy Shot 2 (Monochrome Hi-Res Spread)
SPRITE_PTR_HIT_SPARK       = 208  ; Sprite 17: Hit Spark (Monochrome Hi-Res)
SPRITE_PTR_BONUS_B         = 209  ; Sprite 18: Bonus B - Smart Bomb (Multicolor)
SPRITE_PTR_BONUS_E         = 210  ; Sprite 19: Bonus E - Energy Recovery (Multicolor)
SPRITE_PTR_BONUS_P         = 211  ; Sprite 20: Bonus P - Evolution Level-Up (Multicolor)
SPRITE_PTR_EXPLOSION_1     = 212  ; Sprite 21: Explosion Frame 1 (Monochrome Hi-Res)
SPRITE_PTR_EXPLOSION_2     = 213  ; Sprite 22: Explosion Frame 2 (Monochrome Hi-Res)
SPRITE_PTR_EXPLOSION_3     = 214  ; Sprite 23: Explosion Frame 3 (Monochrome Hi-Res)
SPRITE_PTR_BIG_SKULL_TL    = 215  ; Sprite 24: Big Skull Boss Top-Left (X+0, Y+0) (Multicolor)
SPRITE_PTR_BIG_SKULL_TR    = 216  ; Sprite 25: Big Skull Boss Top-Right (X+24, Y+0) (Multicolor)
SPRITE_PTR_BIG_SKULL_BL    = 217  ; Sprite 26: Big Skull Boss Bottom-Left (X+0, Y+21) (Multicolor)
SPRITE_PTR_BIG_SKULL_BR    = 218  ; Sprite 27: Big Skull Boss Bottom-Right (X+24, Y+21) (Multicolor)
SPRITE_PTR_BIG_SCORPION_TL = 219  ; Sprite 28: Big Scorpion Boss Top-Left (X+0, Y+0) (Multicolor)
SPRITE_PTR_BIG_SCORPION_TR = 220  ; Sprite 29: Big Scorpion Boss Top-Right (X+24, Y+0) (Multicolor)
SPRITE_PTR_BIG_SCORPION_BL = 221  ; Sprite 30: Big Scorpion Boss Bottom-Left (X+0, Y+21) (Multicolor)
SPRITE_PTR_BIG_SCORPION_BR = 222  ; Sprite 31: Big Scorpion Boss Bottom-Right (X+24, Y+21) (Multicolor)
SPRITE_PTR_DREADNOUGHT_TL  = 223  ; Sprite 32: Dreadnought Boss Top-Left (X+0, Y+0) (Multicolor)
SPRITE_PTR_DREADNOUGHT_TR  = 224  ; Sprite 33: Dreadnought Boss Top-Right (X+24, Y+0) (Multicolor)
SPRITE_PTR_DREADNOUGHT_BL  = 225  ; Sprite 34: Dreadnought Boss Bottom-Left (X+0, Y+21) (Multicolor)
SPRITE_PTR_DREADNOUGHT_BR  = 226  ; Sprite 35: Dreadnought Boss Bottom-Right (X+24, Y+21) (Multicolor)
SPRITE_PTR_ALL_SEEING_EYE_TL = 227 ; Sprite 36: All-Seeing Eye Boss Top-Left (X+0, Y+0) (Multicolor)
SPRITE_PTR_ALL_SEEING_EYE_TR = 228 ; Sprite 37: All-Seeing Eye Boss Top-Right (X+24, Y+0) (Multicolor)
SPRITE_PTR_ALL_SEEING_EYE_BL = 229 ; Sprite 38: All-Seeing Eye Boss Bottom-Left (X+0, Y+21) (Multicolor)
SPRITE_PTR_ALL_SEEING_EYE_BR = 230 ; Sprite 39: All-Seeing Eye Boss Bottom-Right (X+24, Y+21) (Multicolor)
SPRITE_PTR_SATURN            = 231 ; Sprite 40: Saturn Gravitational Hazard (Multicolor, 2x Scaled)
SPRITE_PTR_SPACE_INVADER     = 232 ; Sprite 41: Space Invader Frame 1 (Monochrome Hi-Res, 2x Scaled)
SPRITE_PTR_SPACE_INVADER_2   = 233 ; Sprite 42: Space Invader Frame 2 (Monochrome Hi-Res, 2x Scaled)

; Default alias for primary player ship
SPRITE_PTR_PLAYER_SHIP     = 192

; ------------------------------------------------------------------------------
; Sprite 1: Player Ship Stage 1 (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_player_ship_1:
    !byte $30, $00, $00
    !byte $d0, $00, $00
    !byte $54, $00, $00
    !byte $d9, $00, $00
    !byte $1a, $70, $00
    !byte $d9, $00, $00
    !byte $54, $00, $00
    !byte $d0, $00, $00
    !byte $30, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 2: Player Ship Stage 2 (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_player_ship_2:
    !byte $1d, $5c, $00
    !byte $10, $00, $00
    !byte $14, $00, $00
    !byte $14, $00, $00
    !byte $15, $00, $00
    !byte $35, $4d, $00
    !byte $03, $f5, $5c
    !byte $d4, $75, $40
    !byte $55, $5c, $40
    !byte $d7, $67, $10
    !byte $03, $69, $d7
    !byte $d7, $67, $10
    !byte $55, $5c, $40
    !byte $d4, $75, $40
    !byte $03, $f5, $5c
    !byte $35, $4d, $00
    !byte $15, $00, $00
    !byte $14, $00, $00
    !byte $14, $00, $00
    !byte $10, $00, $00
    !byte $1d, $5c, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 3: Player Ship Stage 3 (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_player_ship_3:
    !byte $00, $75, $c0
    !byte $1c, $40, $00
    !byte $57, $50, $00
    !byte $57, $53, $5c
    !byte $1c, $55, $c0
    !byte $00, $d5, $30
    !byte $00, $0f, $d0
    !byte $50, $d1, $d4
    !byte $d4, $55, $70
    !byte $55, $dd, $9c
    !byte $dd, $0d, $a5
    !byte $55, $dd, $9c
    !byte $d4, $55, $70
    !byte $50, $d1, $d4
    !byte $00, $0f, $d0
    !byte $00, $d5, $30
    !byte $1c, $55, $c0
    !byte $57, $53, $5c
    !byte $57, $50, $00
    !byte $1c, $40, $00
    !byte $00, $75, $c0
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 4: Enemy Ship 1 (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_1:
    !byte $00, $33, $00
    !byte $00, $dd, $c0
    !byte $0d, $57, $00
    !byte $00, $37, $70
    !byte $03, $59, $c0
    !byte $d5, $a9, $00
    !byte $03, $59, $c0
    !byte $00, $37, $70
    !byte $0d, $57, $00
    !byte $00, $dd, $c0
    !byte $00, $33, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 5: Enemy Ship 2 (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_2:
    !byte $00, $00, $10
    !byte $00, $f5, $dc
    !byte $00, $00, $10
    !byte $00, $00, $50
    !byte $00, $00, $50
    !byte $00, $01, $7c
    !byte $00, $05, $d7
    !byte $00, $55, $7c
    !byte $01, $69, $50
    !byte $d5, $aa, $70
    !byte $01, $69, $50
    !byte $00, $55, $7c
    !byte $00, $05, $d7
    !byte $00, $01, $7c
    !byte $00, $00, $50
    !byte $00, $00, $50
    !byte $00, $00, $10
    !byte $00, $f5, $dc
    !byte $00, $00, $10
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 6: Enemy Ship 3 - Interceptor (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_3:
    !byte $00, $dd, $57
    !byte $00, $00, $10
    !byte $00, $00, $10
    !byte $00, $00, $d0
    !byte $03, $75, $7c
    !byte $00, $03, $50
    !byte $00, $01, $50
    !byte $00, $0d, $70
    !byte $00, $f6, $50
    !byte $0f, $5a, $9c
    !byte $f5, $7a, $97
    !byte $0f, $5a, $9c
    !byte $00, $f6, $50
    !byte $00, $0d, $70
    !byte $00, $01, $50
    !byte $00, $03, $50
    !byte $03, $75, $7c
    !byte $00, $00, $d0
    !byte $00, $00, $10
    !byte $00, $00, $10
    !byte $00, $dd, $57
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 7: Enemy Ship 4 - Scorpion (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_4:
    !byte $00, $03, $70
    !byte $00, $0d, $5c
    !byte $14, $0d, $57
    !byte $57, $01, $5c
    !byte $05, $00, $40
    !byte $07, $40, $40
    !byte $dc, $f3, $70
    !byte $00, $1d, $c0
    !byte $00, $15, $00
    !byte $0d, $d9, $c0
    !byte $36, $6a, $5f
    !byte $0d, $d9, $c0
    !byte $00, $15, $00
    !byte $00, $1d, $c0
    !byte $dc, $f3, $70
    !byte $07, $40, $40
    !byte $05, $00, $40
    !byte $57, $01, $5c
    !byte $14, $0d, $57
    !byte $00, $0d, $5c
    !byte $00, $03, $70
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 8: Enemy Ship 5 - Batplane (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_5:
    !byte $00, $3f, $00
    !byte $03, $55, $70
    !byte $0d, $55, $5c
    !byte $05, $55, $54
    !byte $30, $d5, $c3
    !byte $00, $04, $00
    !byte $00, $37, $00
    !byte $00, $d5, $70
    !byte $d5, $55, $c0
    !byte $03, $69, $70
    !byte $0d, $aa, $57
    !byte $03, $69, $70
    !byte $d5, $55, $c0
    !byte $00, $d5, $70
    !byte $00, $37, $00
    !byte $00, $04, $00
    !byte $30, $d5, $c3
    !byte $05, $55, $54
    !byte $0d, $55, $5c
    !byte $03, $55, $70
    !byte $00, $3f, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 9: Enemy Ship 6 - Spider (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_6:
    !byte $00, $00, $00
    !byte $0d, $04, $30
    !byte $03, $8e, $08
    !byte $00, $61, $04
    !byte $d4, $22, $18
    !byte $0a, $11, $20
    !byte $01, $22, $20
    !byte $00, $ba, $90
    !byte $80, $e7, $80
    !byte $28, $99, $c0
    !byte $dd, $b6, $ee
    !byte $28, $99, $c0
    !byte $80, $e7, $80
    !byte $00, $ba, $90
    !byte $01, $22, $20
    !byte $0a, $11, $20
    !byte $d4, $22, $18
    !byte $00, $61, $04
    !byte $03, $8e, $08
    !byte $0d, $04, $30
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 10: Enemy Ship 7 - The Eye (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_7:
    !byte $00, $3c, $00
    !byte $03, $3c, $c0
    !byte $03, $55, $c0
    !byte $3d, $55, $7c
    !byte $05, $55, $50
    !byte $05, $69, $50
    !byte $d5, $aa, $57
    !byte $16, $aa, $94
    !byte $16, $82, $94
    !byte $d6, $82, $97
    !byte $d6, $82, $97
    !byte $16, $82, $94
    !byte $16, $aa, $94
    !byte $d5, $aa, $57
    !byte $05, $69, $50
    !byte $05, $55, $50
    !byte $3d, $55, $7c
    !byte $03, $55, $c0
    !byte $03, $3c, $c0
    !byte $00, $3c, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 11: Enemy Ship 8 - Death (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_enemy_8:
    !byte $00, $00, $10
    !byte $10, $00, $1c
    !byte $d0, $00, $d4
    !byte $5c, $03, $40
    !byte $07, $05, $00
    !byte $03, $d5, $70
    !byte $01, $5a, $5c
    !byte $d7, $59, $5c
    !byte $5d, $55, $54
    !byte $57, $75, $54
    !byte $5d, $55, $54
    !byte $d7, $59, $5c
    !byte $01, $5a, $5c
    !byte $03, $d5, $70
    !byte $07, $05, $00
    !byte $5c, $03, $40
    !byte $d0, $00, $d4
    !byte $10, $00, $1c
    !byte $00, $00, $10
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 12: Player Shot Level 1 (Monochrome Hi-Res)
; ------------------------------------------------------------------------------
g_sprite_player_shot_1:
    !byte $00, $9e, $fe
    !byte $97, $7f, $bf
    !byte $00, $57, $fe
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 13: Player Shot Level 2 (Monochrome Hi-Res Dual)
; ------------------------------------------------------------------------------
g_sprite_player_shot_2:
    !byte $00, $9e, $fe
    !byte $97, $7f, $bb
    !byte $00, $57, $fe
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $86, $fe
    !byte $47, $7d, $ef
    !byte $00, $53, $fe
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 14: Player Shot Level 3 (Monochrome Hi-Res Triple)
; ------------------------------------------------------------------------------
g_sprite_player_shot_3:
    !byte $02, $de, $00
    !byte $9b, $f7, $00
    !byte $02, $7e, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $05, $be
    !byte $09, $bf, $ef
    !byte $00, $0b, $be
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $02, $5e, $00
    !byte $9b, $fb, $00
    !byte $01, $76, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 15: Enemy Shot 1 (Monochrome Hi-Res Single)
; ------------------------------------------------------------------------------
g_sprite_enemy_shot_1:
    !byte $70, $00, $00
    !byte $f8, $00, $00
    !byte $f8, $00, $00
    !byte $f8, $00, $00
    !byte $70, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 16: Enemy Shot 2 (Monochrome Hi-Res Spread)
; ------------------------------------------------------------------------------
g_sprite_enemy_shot_2:
    !byte $00, $38, $00
    !byte $00, $7c, $00
    !byte $00, $7c, $00
    !byte $00, $7c, $00
    !byte $00, $38, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $70, $00, $00
    !byte $f8, $00, $00
    !byte $f8, $00, $00
    !byte $f8, $00, $00
    !byte $70, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $38, $00
    !byte $00, $7c, $00
    !byte $00, $7c, $00
    !byte $00, $7c, $00
    !byte $00, $38, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 17: Hit Spark (Monochrome Hi-Res)
; ------------------------------------------------------------------------------
g_sprite_hit_spark:
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $08, $00
    !byte $01, $09, $00
    !byte $00, $9a, $00
    !byte $00, $de, $20
    !byte $0e, $7f, $c0
    !byte $07, $ff, $80
    !byte $01, $fe, $00
    !byte $00, $ff, $e0
    !byte $0f, $ff, $80
    !byte $01, $fe, $00
    !byte $03, $ff, $00
    !byte $07, $ff, $80
    !byte $0c, $fe, $c0
    !byte $00, $ba, $20
    !byte $01, $31, $00
    !byte $00, $10, $00
    !byte $00, $10, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 18: Bonus B - Smart Bomb (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_bonus_b:
    !byte $00, $a8, $00
    !byte $02, $aa, $00
    !byte $0a, $aa, $80
    !byte $0a, $aa, $80
    !byte $2f, $ff, $e0
    !byte $2c, $00, $e0
    !byte $2c, $00, $e0
    !byte $ac, $00, $e8
    !byte $ac, $cc, $e8
    !byte $ac, $cc, $e8
    !byte $ac, $cc, $e8
    !byte $ac, $cc, $e8
    !byte $ac, $cc, $e8
    !byte $ac, $00, $e8
    !byte $2c, $01, $e0
    !byte $2c, $05, $60
    !byte $2b, $35, $60
    !byte $0a, $e5, $40
    !byte $0a, $a9, $80
    !byte $02, $aa, $00
    !byte $00, $a8, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 19: Bonus E - Energy Heal (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_bonus_e:
    !byte $00, $a8, $00
    !byte $02, $aa, $00
    !byte $0a, $aa, $80
    !byte $0a, $aa, $80
    !byte $2a, $aa, $a0
    !byte $2b, $ff, $a0
    !byte $23, $ff, $a0
    !byte $a3, $ff, $a8
    !byte $a3, $33, $a8
    !byte $a3, $33, $a8
    !byte $a3, $33, $a8
    !byte $a3, $33, $98
    !byte $a3, $33, $98
    !byte $a3, $03, $98
    !byte $23, $a3, $60
    !byte $20, $a0, $60
    !byte $2a, $a9, $60
    !byte $0a, $a5, $80
    !byte $0a, $96, $80
    !byte $02, $aa, $00
    !byte $00, $a8, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 20: Bonus P - Evolution Level-Up (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_bonus_p:
    !byte $00, $aa, $00
    !byte $02, $aa, $80
    !byte $0a, $aa, $a0
    !byte $0a, $aa, $a0
    !byte $2a, $aa, $a8
    !byte $20, $00, $28
    !byte $23, $ff, $28
    !byte $a3, $ff, $2a
    !byte $a3, $ff, $2a
    !byte $a0, $33, $2a
    !byte $aa, $33, $2a
    !byte $aa, $33, $2a
    !byte $aa, $33, $2a
    !byte $aa, $3f, $5a
    !byte $2a, $3d, $58
    !byte $2a, $0d, $58
    !byte $2a, $81, $58
    !byte $0a, $a9, $60
    !byte $0a, $aa, $a0
    !byte $02, $aa, $80
    !byte $00, $aa, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 21: Explosion Frame 1 (Monochrome Hi-Res)
; ------------------------------------------------------------------------------
g_sprite_explosion_1:
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $18, $00
    !byte $00, $7e, $00
    !byte $01, $bd, $80
    !byte $03, $ff, $c0
    !byte $07, $ff, $e0
    !byte $0f, $ff, $f0
    !byte $1f, $ff, $f8
    !byte $3f, $ff, $fc
    !byte $1f, $ff, $f8
    !byte $0f, $ff, $f0
    !byte $07, $ff, $e0
    !byte $03, $ff, $c0
    !byte $01, $bd, $80
    !byte $00, $7e, $00
    !byte $00, $18, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 22: Explosion Frame 2 (Monochrome Hi-Res)
; ------------------------------------------------------------------------------
g_sprite_explosion_2:
    !byte $00, $18, $00
    !byte $08, $7e, $10
    !byte $04, $ff, $20
    !byte $31, $ff, $8c
    !byte $17, $ff, $e8
    !byte $0f, $ff, $f0
    !byte $3f, $ff, $fc
    !byte $77, $ff, $ee
    !byte $fc, $ff, $3f
    !byte $79, $ff, $9e
    !byte $fd, $ff, $bf
    !byte $79, $ff, $9e
    !byte $fc, $ff, $3f
    !byte $77, $ff, $ee
    !byte $3f, $ff, $fc
    !byte $0f, $ff, $f0
    !byte $17, $ff, $e8
    !byte $31, $ff, $8c
    !byte $04, $ff, $20
    !byte $08, $7e, $10
    !byte $00, $18, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 23: Explosion Frame 3 (Monochrome Hi-Res)
; ------------------------------------------------------------------------------
g_sprite_explosion_3:
    !byte $48, $18, $12
    !byte $30, $3c, $0c
    !byte $84, $c3, $21
    !byte $03, $00, $c0
    !byte $64, $00, $26
    !byte $38, $7e, $1c
    !byte $01, $c3, $80
    !byte $93, $00, $c9
    !byte $66, $00, $66
    !byte $0c, $00, $30
    !byte $f0, $00, $0f
    !byte $0c, $00, $30
    !byte $66, $00, $66
    !byte $93, $00, $c9
    !byte $01, $c3, $80
    !byte $38, $7e, $1c
    !byte $64, $00, $26
    !byte $03, $00, $c0
    !byte $84, $c3, $21
    !byte $30, $3c, $0c
    !byte $48, $18, $12
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 24: Big Skull Boss - Top-Left (Jaw/Left in TATE: X+0, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_skull_tl:
    !byte $00, $00, $00
    !byte $01, $00, $00
    !byte $05, $40, $00
    !byte $05, $40, $00
    !byte $05, $40, $00
    !byte $15, $c0, $00
    !byte $55, $c0, $00
    !byte $55, $40, $00
    !byte $55, $40, $00
    !byte $1d, $50, $01
    !byte $00, $5f, $0d
    !byte $00, $3d, $75
    !byte $00, $35, $75
    !byte $00, $15, $05
    !byte $00, $1c, $15
    !byte $00, $54, $55
    !byte $03, $5c, $15
    !byte $01, $54, $55
    !byte $01, $70, $d1
    !byte $01, $51, $50
    !byte $01, $70, $d5
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 25: Big Skull Boss - Top-Right (Cranium/Left in TATE: X+24, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_skull_tr:
    !byte $00, $04, $00
    !byte $00, $14, $00
    !byte $00, $15, $00
    !byte $00, $15, $40
    !byte $00, $35, $50
    !byte $00, $35, $50
    !byte $00, $15, $50
    !byte $00, $17, $40
    !byte $50, $f4, $00
    !byte $57, $fc, $00
    !byte $55, $5c, $00
    !byte $55, $57, $00
    !byte $51, $57, $00
    !byte $41, $55, $00
    !byte $21, $d5, $c0
    !byte $21, $75, $c0
    !byte $21, $5f, $40
    !byte $45, $55, $40
    !byte $55, $55, $40
    !byte $55, $57, $c0
    !byte $57, $5d, $40
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 26: Big Skull Boss - Bottom-Left (Jaw/Right in TATE: X+0, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_skull_bl:
    !byte $01, $51, $50
    !byte $01, $70, $d1
    !byte $01, $54, $55
    !byte $03, $5c, $15
    !byte $00, $54, $55
    !byte $00, $1c, $15
    !byte $00, $15, $05
    !byte $00, $35, $75
    !byte $00, $3d, $75
    !byte $00, $5f, $0d
    !byte $1d, $50, $01
    !byte $55, $40, $00
    !byte $55, $40, $00
    !byte $55, $c0, $00
    !byte $15, $c0, $00
    !byte $05, $40, $00
    !byte $05, $40, $00
    !byte $05, $40, $00
    !byte $01, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 27: Big Skull Boss - Bottom-Right (Cranium/Right in TATE: X+24, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_skull_br:
    !byte $55, $f5, $40
    !byte $55, $75, $c0
    !byte $45, $d7, $40
    !byte $21, $57, $40
    !byte $21, $5d, $40
    !byte $21, $5d, $c0
    !byte $41, $75, $c0
    !byte $51, $55, $00
    !byte $55, $57, $00
    !byte $55, $5f, $00
    !byte $57, $fc, $00
    !byte $50, $f4, $00
    !byte $00, $17, $40
    !byte $00, $15, $50
    !byte $00, $35, $50
    !byte $00, $35, $50
    !byte $00, $15, $40
    !byte $00, $15, $00
    !byte $00, $15, $00
    !byte $00, $04, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 28: Big Scorpion Boss - Top-Left (X+0, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_scorpion_tl:
    !byte $00, $00, $00
    !byte $00, $40, $00
    !byte $01, $50, $00
    !byte $05, $54, $40
    !byte $15, $54, $70
    !byte $d3, $d4, $10
    !byte $51, $d7, $10
    !byte $41, $0d, $10
    !byte $41, $05, $10
    !byte $c4, $03, $14
    !byte $00, $11, $04
    !byte $00, $5d, $14
    !byte $00, $47, $10
    !byte $01, $45, $70
    !byte $01, $07, $d1
    !byte $03, $0d, $57
    !byte $00, $35, $57
    !byte $00, $35, $97
    !byte $00, $d6, $97
    !byte $0d, $56, $5d
    !byte $00, $15, $75
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 29: Big Scorpion Boss - Top-Right (X+24, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_scorpion_tr:
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $c0, $00, $00
    !byte $40, $00, $00
    !byte $50, $00, $00
    !byte $10, $00, $00
    !byte $10, $00, $00
    !byte $50, $50, $00
    !byte $41, $5c, $00
    !byte $41, $57, $00
    !byte $01, $35, $00
    !byte $01, $07, $00
    !byte $43, $01, $c0
    !byte $40, $05, $40
    !byte $77, $5d, $40
    !byte $d5, $d7, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 30: Big Scorpion Boss - Bottom-Left (X+0, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_scorpion_bl:
    !byte $00, $15, $75
    !byte $0d, $56, $5d
    !byte $00, $d6, $97
    !byte $00, $35, $97
    !byte $00, $35, $57
    !byte $03, $0f, $57
    !byte $01, $05, $f1
    !byte $01, $47, $10
    !byte $00, $47, $10
    !byte $00, $5d, $14
    !byte $00, $11, $04
    !byte $c4, $01, $04
    !byte $41, $01, $14
    !byte $41, $07, $10
    !byte $51, $d5, $10
    !byte $d1, $d4, $30
    !byte $17, $54, $00
    !byte $05, $54, $00
    !byte $01, $50, $00
    !byte $00, $50, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 31: Big Scorpion Boss - Bottom-Right (X+24, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_big_scorpion_br:
    !byte $d5, $d5, $00
    !byte $77, $50, $00
    !byte $40, $00, $00
    !byte $40, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $40, $00, $00
    !byte $50, $00, $00
    !byte $10, $00, $00
    !byte $10, $00, $00
    !byte $50, $00, $00
    !byte $40, $00, $00
    !byte $c0, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 32: Dreadnought Boss - Top-Left (X+0, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_dreadnought_tl:
    !byte $00, $00, $01
    !byte $00, $00, $35
    !byte $00, $0f, $d5
    !byte $00, $55, $55
    !byte $00, $35, $55
    !byte $00, $00, $d7
    !byte $00, $00, $37
    !byte $00, $00, $35
    !byte $00, $00, $15
    !byte $00, $0f, $55
    !byte $03, $d5, $55
    !byte $35, $55, $55
    !byte $55, $55, $5f
    !byte $15, $55, $7d
    !byte $0f, $ff, $d5
    !byte $05, $55, $d5
    !byte $03, $55, $57
    !byte $00, $f5, $57
    !byte $00, $0f, $5c
    !byte $00, $00, $dc
    !byte $00, $35, $5f
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 33: Dreadnought Boss - Top-Right (X+24, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_dreadnought_tr:
    !byte $55, $40, $00
    !byte $55, $5c, $00
    !byte $55, $57, $00
    !byte $55, $55, $c0
    !byte $ff, $55, $c0
    !byte $00, $d7, $00
    !byte $00, $dc, $00
    !byte $ff, $5c, $00
    !byte $55, $5f, $70
    !byte $55, $55, $5c
    !byte $55, $55, $57
    !byte $55, $55, $57
    !byte $ff, $f5, $57
    !byte $55, $7f, $5c
    !byte $55, $57, $f0
    !byte $fd, $55, $5c
    !byte $03, $55, $57
    !byte $23, $d5, $57
    !byte $a8, $75, $d5
    !byte $a8, $75, $95
    !byte $ab, $75, $95
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 34: Dreadnought Boss - Bottom-Left (X+0, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_dreadnought_bl:
    !byte $00, $35, $5f
    !byte $00, $00, $dc
    !byte $00, $0f, $5c
    !byte $00, $f5, $57
    !byte $03, $55, $57
    !byte $05, $55, $d5
    !byte $0f, $ff, $d5
    !byte $15, $55, $7d
    !byte $55, $55, $5f
    !byte $35, $55, $55
    !byte $03, $d5, $55
    !byte $00, $0f, $55
    !byte $00, $00, $15
    !byte $00, $00, $35
    !byte $00, $00, $37
    !byte $00, $00, $d7
    !byte $00, $35, $55
    !byte $00, $55, $55
    !byte $00, $0f, $d5
    !byte $00, $00, $35
    !byte $00, $00, $01
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 35: Dreadnought Boss - Bottom-Right (X+24, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_dreadnought_br:
    !byte $ab, $75, $95
    !byte $a8, $75, $95
    !byte $a8, $75, $d5
    !byte $23, $d5, $57
    !byte $03, $55, $57
    !byte $fd, $55, $5c
    !byte $55, $57, $f0
    !byte $55, $7f, $5c
    !byte $ff, $f5, $57
    !byte $55, $55, $57
    !byte $55, $55, $57
    !byte $55, $55, $5c
    !byte $55, $5f, $70
    !byte $ff, $5c, $00
    !byte $00, $dc, $00
    !byte $00, $d7, $00
    !byte $ff, $55, $c0
    !byte $55, $55, $c0
    !byte $55, $57, $00
    !byte $55, $5c, $00
    !byte $55, $40, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 36: All-Seeing Eye Boss - Top-Left (X+0, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_all_seeing_eye_tl:
    !byte $c0, $00, $00
    !byte $f0, $00, $00
    !byte $5c, $00, $00
    !byte $5f, $00, $00
    !byte $5d, $40, $00
    !byte $5d, $70, $00
    !byte $fd, $74, $00
    !byte $5d, $75, $00
    !byte $5d, $75, $c0
    !byte $5f, $f5, $d0
    !byte $5d, $d5, $d4
    !byte $f5, $ff, $c7
    !byte $5d, $d5, $03
    !byte $5d, $d4, $10
    !byte $5f, $f4, $54
    !byte $5d, $70, $54
    !byte $fd, $71, $55
    !byte $5d, $71, $69
    !byte $5d, $41, $aa
    !byte $5d, $46, $aa
    !byte $5f, $c6, $82
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 37: All-Seeing Eye Boss - Top-Right (X+24, Y+0) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_all_seeing_eye_tr:
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $40, $00, $00
    !byte $50, $00, $00
    !byte $5c, $00, $00
    !byte $1d, $00, $00
    !byte $1d, $40, $00
    !byte $1d, $70, $00
    !byte $0f, $f4, $00
    !byte $8d, $75, $00
    !byte $85, $75, $c0
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 38: All-Seeing Eye Boss - Bottom-Left (X+0, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_all_seeing_eye_bl:
    !byte $fd, $46, $82
    !byte $57, $46, $81
    !byte $57, $46, $a5
    !byte $57, $c1, $a5
    !byte $57, $71, $69
    !byte $fd, $71, $55
    !byte $5d, $70, $54
    !byte $5d, $74, $10
    !byte $5f, $d5, $03
    !byte $5d, $75, $c7
    !byte $fd, $75, $d4
    !byte $5d, $7f, $d0
    !byte $5d, $75, $c0
    !byte $57, $f5, $00
    !byte $5d, $74, $00
    !byte $fd, $70, $00
    !byte $5d, $40, $00
    !byte $5d, $00, $00
    !byte $5c, $00, $00
    !byte $50, $00, $00
    !byte $c0, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 39: All-Seeing Eye Boss - Bottom-Right (X+24, Y+21) (Multicolor)
; ------------------------------------------------------------------------------
g_sprite_all_seeing_eye_br:
    !byte $85, $7f, $c0
    !byte $4d, $75, $00
    !byte $4f, $f4, $00
    !byte $0d, $70, $00
    !byte $1d, $40, $00
    !byte $1d, $00, $00
    !byte $1c, $00, $00
    !byte $50, $00, $00
    !byte $40, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 40: Saturn Gravitational Hazard (Multicolor)
; %01 = White (MC0), %10 = Individual cycling energy color (Ring), %11 = Medium Gray (MC1)
; ------------------------------------------------------------------------------
g_sprite_saturn:
    !byte $20, $00, $00
    !byte $a8, $00, $00
    !byte $a2, $00, $00
    !byte $a0, $80, $00
    !byte $20, $9f, $00
    !byte $23, $77, $c0
    !byte $09, $dd, $c0
    !byte $0b, $77, $70
    !byte $02, $55, $70
    !byte $0e, $75, $50
    !byte $0d, $9d, $50
    !byte $0f, $95, $d0
    !byte $0d, $65, $50
    !byte $0f, $59, $50
    !byte $01, $d6, $78
    !byte $03, $56, $c8
    !byte $00, $d5, $82
    !byte $00, $3f, $a2
    !byte $00, $00, $2a
    !byte $00, $00, $08
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 41: Space Invader Enemy (Monochrome Hi-Res, X-Expanded = TATE Vertical Scale)
; ------------------------------------------------------------------------------
g_sprite_space_invader:
    !byte $70, $00, $00
    !byte $18, $00, $00
    !byte $7d, $00, $00
    !byte $b6, $00, $00
    !byte $bc, $00, $00
    !byte $3c, $00, $00
    !byte $bc, $00, $00
    !byte $b6, $00, $00
    !byte $7d, $00, $00
    !byte $18, $00, $00
    !byte $70, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte

; ------------------------------------------------------------------------------
; Sprite 42: Space Invader Enemy - Frame 2 (Monochrome Hi-Res, 2x X & Y Expanded)
; ------------------------------------------------------------------------------
g_sprite_space_invader_2:
    !byte $1e, $00, $00
    !byte $b8, $00, $00
    !byte $7d, $00, $00
    !byte $36, $00, $00
    !byte $3c, $00, $00
    !byte $3c, $00, $00
    !byte $3c, $00, $00
    !byte $36, $00, $00
    !byte $7d, $00, $00
    !byte $b8, $00, $00
    !byte $1e, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00                  ; 64th padding byte
