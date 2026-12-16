; ==============================================================================
; ENEMIES.ASM - Dynamic Y-Sorted Sprite Multiplexer & Free-Roaming AI (Phase 6)
; ==============================================================================
; Target: Commodore 64 (60 Hz NTSC)
; Assembler: ACME 6502 Assembler
;
; Features:
; - Dynamic Y-Sorted Multiplexer supporting up to 16 virtual sprites:
;     12 Free-Roaming Enemy Ships (0..11)
;     4 Free-Flying Aimed Bullets (12..15)
; - Glitch-free round-robin interrupt chain across Hardware Sprites 2..7.
; - Total Lane Abolishment: Entities roam and shoot across full screen (Y = 50..235).
; - Player-targeted ballistic aiming: Bullets track player position in real time.
; - Organic turnaround depths, multi-hit HP damage flash, and 3-frame explosion sequencing.
; ==============================================================================

; Trajectory Pattern Equates

PATTERN_STRAIGHT    = 0         ; Linear horizontal patrol
PATTERN_SINE        = 1         ; Wide sinusoidal wave oscillation (±25 px)
PATTERN_TRACKING    = 2         ; Dynamic vertical hunting & altitude tracking

; ------------------------------------------------------------------------------
; Virtual Sprite Export Table (16 Virtual Sprites: 0..11 Enemies, 12..15 Bullets)
; ------------------------------------------------------------------------------
v_spr_active:       !fill MAX_VIRTUAL_SPRITES, 0
v_spr_x_lo:         !fill MAX_VIRTUAL_SPRITES, 0
v_spr_x_hi:         !fill MAX_VIRTUAL_SPRITES, 0
v_spr_y:            !fill MAX_VIRTUAL_SPRITES, 0
v_spr_ptr:          !fill MAX_VIRTUAL_SPRITES, 0
v_spr_color:        !fill MAX_VIRTUAL_SPRITES, 0
v_spr_mc:           !fill MAX_VIRTUAL_SPRITES, 0 ; 1 = Multicolor (enemies), 0 = Hi-res (bullets/invader)
v_spr_exp_x:        !fill MAX_VIRTUAL_SPRITES, 0 ; 1 = VIC-II X-expanded (TATE vertical 2x scale)

; ------------------------------------------------------------------------------
; Dynamic Multiplexer State & Hardware Lookup Tables
; ------------------------------------------------------------------------------
g_sort_order:       !byte 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18
g_sort_count:       !byte 0
g_multiplexer_active:       !byte 0
g_multiplexer_first_raster: !byte 0
g_irq_curr_virt:    !byte 0
g_irq_next_virt:    !byte 0
g_irq_phys_slot:    !byte 0

; Physical Hardware Sprites 2..7 (slots 0..5) register offsets and masks
s_phys_x_reg:       !byte $04, $06, $08, $0a, $0c, $0e ; Offsets from $D000 (VIC_SPR2_X .. SPR7_X)
s_phys_y_reg:       !byte $05, $07, $09, $0b, $0d, $0f ; Offsets from $D000 (VIC_SPR2_Y .. SPR7_Y)
s_phys_col_reg:     !byte $29, $2a, $2b, $2c, $2d, $2e ; Offsets from $D000 (VIC_SPR2_COLOR .. SPR7_COLOR)
s_phys_ptr_offset:  !byte $fa, $fb, $fc, $fd, $fe, $ff ; Offsets from $0700 (SPRITE_PTRS + 2 .. + 7)
s_phys_mask:        !byte $04, $08, $10, $20, $40, $80 ; Bit masks for MSB, Enable, Multicolor

; ------------------------------------------------------------------------------
; Enemy Ship State Variables (12 slots: 0..11)
; ------------------------------------------------------------------------------
g_enemy_active:     !fill MAX_ENEMIES, 0
g_enemy_x_lo:       !fill MAX_ENEMIES, 0
g_enemy_x_hi:       !fill MAX_ENEMIES, 0
g_enemy_y:          !fill MAX_ENEMIES, 0
g_enemy_base_y:     !fill MAX_ENEMIES, 0
g_enemy_type:       !fill MAX_ENEMIES, 0
g_enemy_color:      !fill MAX_ENEMIES, 0
!ifdef NTSC_BUILD {
s_enemy_color_timer: !byte 30   ; Half-second timer (30 frames @ 60 Hz NTSC)
} else {
s_enemy_color_timer: !byte 25   ; Half-second timer (25 frames @ 50 Hz PAL)
}
s_enemy_color_idx:   !byte 0    ; Current index in enemy energy sequence (0..5)
enemy_energy_colors:
    !byte COLOR_CYAN, COLOR_ORANGE, COLOR_LIGHT_BLUE, COLOR_LIGHT_GREEN
    !byte COLOR_GREEN, COLOR_PURPLE
    !byte COLOR_CYAN, COLOR_ORANGE, COLOR_LIGHT_BLUE, COLOR_LIGHT_GREEN
    !byte COLOR_GREEN, COLOR_PURPLE
    !byte COLOR_CYAN, COLOR_ORANGE, COLOR_LIGHT_BLUE, COLOR_LIGHT_GREEN
    !byte COLOR_GREEN, COLOR_PURPLE

g_enemy_pattern:    !fill MAX_ENEMIES, 0
g_enemy_phase:      !fill MAX_ENEMIES, 0
g_enemy_roam_timer: !fill MAX_ENEMIES, 0 ; 0 = Entering screen, >0 = Countdown to roam decision
g_enemy_speed:      !fill MAX_ENEMIES, 0
g_enemy_hp:         !fill MAX_ENEMIES, 0
g_enemy_archetype:  !fill MAX_ENEMIES, 0
g_enemy_dir_x:      !fill MAX_ENEMIES, 0 ; 0 = Moving Left, 1 = Moving Right
g_enemy_entry_dir:  !fill MAX_ENEMIES, 0 ; 0 = Top, 1 = Left side, 2 = Right side
g_enemy_curve_timer: !fill MAX_ENEMIES, 0 ; Side-entry curve countdown timer (24..0)
g_enemy_exploding:  !fill MAX_ENEMIES, 0 ; Explosion timer (12..0)
g_enemy_flash:      !fill MAX_ENEMIES, 0 ; Damage flash timer (3..0)
g_enemy_reload_timer: !fill MAX_ENEMIES, 60

; Free-roaming wave spawn timer
g_wave_spawn_timer: !byte 20

; ------------------------------------------------------------------------------
; Dynamic Difficulty, Squadron & Boss Milestone State
; ------------------------------------------------------------------------------
g_squadron_remaining:   !byte 0     ; Remaining members in current squadron (0..3)
g_squadron_burst_timer: !byte 0     ; Countdown frames until next squad member spawns
g_squadron_type:        !byte 0     ; 1 = Convoy, 2 = Pincer, 3 = Sine Flotilla
g_squadron_y:           !byte 0     ; Shared spawn coordinate for convoy

g_clutch_timer_lo:      !byte 0     ; 1 HP Clutch Relief Timer (60 Hz NTSC: 600 frames = 10.0s)
g_clutch_timer_hi:      !byte 0

g_boss_milestone_sec_lo:!byte <180  ; First boss at 180s (3:00)
g_boss_milestone_sec_hi:!byte >180
g_boss_warning_timer:   !byte 0     ; Border flash & siren countdown (80 frames = 1.6s)
BOSS_BASE_HP            = 15        ; First boss starts at 15 HP (+2 HP per subsequent boss)
BOSS_HP_STEP            = 2         ; Each boss has +2 HP more than its predecessor
BOSS_HP_CAP             = 40        ; Maximum boss HP cap

g_boss_duel_active:     !byte 0     ; 1 = Solo boss duel active, 0 = Normal wave flow
g_boss_duel_count:      !byte 0     ; Boss rotation counter (0=Skull, 1=Scorpion, 2=Dreadnought, 3=All-Seeing Eye)
g_boss_meta_type:       !byte 0     ; 0 = None, 1 = Big Skull, 2 = Big Scorpion, 3 = Dreadnought, 4 = All-Seeing Eye
g_boss_current_max_hp:  !byte BOSS_BASE_HP ; Escalating HP for next boss (15, 17, 19, ..., 40)
g_boss_enrage_thresh:   !byte (BOSS_BASE_HP / 2) + 1 ; Dynamic enrage threshold (enraged when HP < thresh)
g_boss_entering:        !byte 0     ; 1 = Boss descending from off-screen top (X=344 -> X=260)
g_boss_warp_flags:      !byte 0     ; Bit 0 = hidden (warp flicker/subspace), Bit 1 = intangible
g_boss_hit_streak:      !byte 0     ; Hits taken by Dreadnought since last warp (triggers reactive warp)
g_boss_break_timer:     !byte 0     ; 3-second post-boss breather countdown before new enemy waves
g_bomb_break_timer:     !byte 0     ; 2-second post-bomb breather countdown before new enemy waves
s_boss_x2_lo:           !byte 0     ; Scratch: Meta-boss right column X lo (X + 24)
s_boss_x2_hi:           !byte 0     ; Scratch: Meta-boss right column X hi
s_boss_y2:              !byte 0     ; Scratch: Meta-boss bottom row Y (Y + 21)

boss_meta_ptr_table:
    !byte 0
    !byte SPRITE_PTR_BIG_SKULL_TL
    !byte SPRITE_PTR_BIG_SCORPION_TL
    !byte SPRITE_PTR_DREADNOUGHT_TL
    !byte SPRITE_PTR_ALL_SEEING_EYE_TL

; ------------------------------------------------------------------------------
; Enemy Bullet State Variables (4 slots: 0..3)
; ------------------------------------------------------------------------------
g_bullet_active:    !fill MAX_ENEMY_BULLETS, 0
g_bullet_x_lo:      !fill MAX_ENEMY_BULLETS, 0
g_bullet_x_hi:      !fill MAX_ENEMY_BULLETS, 0
g_bullet_y:         !fill MAX_ENEMY_BULLETS, 0
g_bullet_vel_x:     !fill MAX_ENEMY_BULLETS, 0
g_bullet_vel_y:     !fill MAX_ENEMY_BULLETS, 0 ; Signed byte (-2, -1, 0, 1, 2)
g_bullet_type:      !fill MAX_ENEMY_BULLETS, 0
g_bullet_color:     !fill MAX_ENEMY_BULLETS, 0

; ------------------------------------------------------------------------------
; Player Hit Spark State Variables (Virtual Slot 18)
; ------------------------------------------------------------------------------
g_player_spark_timer:   !byte 0     ; Frames remaining for player hit spark (0 = inactive)
g_player_spark_x_lo:    !byte 0     ; Hit spark X low byte
g_player_spark_x_hi:    !byte 0     ; Hit spark X high byte (MSB)
g_player_spark_y:       !byte 0     ; Hit spark Y (scanline 50..235)

; Temporary calculation variables
s_sort_i:           !byte 0
s_sort_j:           !byte 0
s_sort_key_idx:     !byte 0
s_sort_key_y:       !byte 0
s_batch_size:       !byte 0
s_msb_mask:         !byte 0
s_enable_mask:      !byte 0
s_mc_mask:          !byte 0
s_exp_x_mask:       !byte 0
s_reload_temp:      !byte 0
s_tier_offset_temp: !byte 0
s_scorp_step_temp:  !byte 0
s_prime_reg_temp:   !byte 0
s_prime_virt_temp:  !byte 0
s_irq_reg_temp:     !byte 0
s_irq_virt_temp:    !byte 0
s_irq_mask_temp:    !byte 0
s_active_count:     !byte 0
s_spawn_y_temp:     !byte 0
s_shot_slot_temp:   !byte 0
s_enemy_slot_temp:  !byte 0
s_patrol_limit:     !byte 0
s_curve_dy_temp:    !byte 0
s_curve_dx_temp:    !byte 0

s_spider_child_slot:!byte 0
s_shot_speed_temp:  !byte 0
s_aim_dx_lo:        !byte 0
s_aim_dx_hi:        !byte 0
s_aim_adx:          !byte 0
s_aim_ady:          !byte 0
s_aim_sign_x:       !byte 0
s_aim_sign_y:       !byte 0
s_aim_vx_mag:       !byte 0
s_aim_vy_mag:       !byte 0
s_prox_dx_lo:       !byte 0
s_prox_dx_hi:       !byte 0
s_prox_temp:        !byte 0

; ------------------------------------------------------------------------------
; Enemy Archetype Data Tables (10 Archetypes: Index 1 to 10, Index 0 is dummy)
; ------------------------------------------------------------------------------
ARCHETYPE_SATURN        = 9     ; Indestructible gravitational hazard (wanders, never shoots)
ARCHETYPE_INVADER       = 10    ; Space Invader (Hi-res X/Y-expanded, 15 HP, bullet stream)
INVADER_SHOT_VEL_X      = $f6   ; -10 px/frame (fast, readable downward laser stream)
PATTERN_MODE_SINE_MIX   = 0     ; Sometimes straight, sometimes sine
PATTERN_MODE_HUNT_MIX   = 1     ; Sometimes sine, sometimes tracking
PATTERN_MODE_HUNT_ONLY  = 2     ; Dynamic unpredictable vertical tracking

enemy_table_sprite:
    !byte 0                     ; Index 0 dummy
    !byte SPRITE_PTR_ENEMY_1    ; Archetype 1: Sprite 4: Enemy 1 (Scout)
    !byte SPRITE_PTR_ENEMY_2    ; Archetype 2: Sprite 5: Enemy 2 (Light Fighter)
    !byte SPRITE_PTR_ENEMY_3    ; Archetype 3: Sprite 6: Enemy 3 (Interceptor)
    !byte SPRITE_PTR_ENEMY_4    ; Archetype 4: Sprite 7: Enemy 4 (Scorpion)
    !byte SPRITE_PTR_ENEMY_5    ; Archetype 5: Sprite 8: Enemy 5 (Batplane)
    !byte SPRITE_PTR_ENEMY_6    ; Archetype 6: Sprite 9: Enemy 6 (Spider)
    !byte SPRITE_PTR_ENEMY_7    ; Archetype 7: Sprite 10: Enemy 7 (The Eye)
    !byte SPRITE_PTR_ENEMY_8    ; Archetype 8: Sprite 11: Enemy 8 (Death)
    !byte SPRITE_PTR_SATURN     ; Archetype 9: Sprite 40: Saturn (Gravitational Hazard)
    !byte SPRITE_PTR_SPACE_INVADER ; Archetype 10: Sprite 41: Space Invader (Hi-Res X-Exp)

enemy_table_hp:
    !byte 0, 1, 1, 1, 2, 2, 3, 3, 3, 255, 15


!ifdef NTSC_BUILD {
enemy_table_speed:
    !byte 0, 1, 1, 2, 2, 2, 2, 2, 1, 1, 3

enemy_table_reload:
    !byte 0, 102, 90, 78, 66, 60, 54, 50, 45, 255, 255

enemy_table_shot_speed:
    !byte 0, 2, 2, 2, 3, 3, 3, 3, 3, 0, 0
} else {
enemy_table_speed:
    !byte 0, 1, 2, 2, 2, 2, 2, 2, 1, 1, 3

enemy_table_reload:
    !byte 0, 85, 75, 65, 55, 50, 45, 42, 38, 255, 255

enemy_table_shot_speed:
    !byte 0, 3, 3, 3, 3, 3, 4, 4, 4, 0, 0
}

enemy_table_shot_type:
    !byte 0
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 1
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 2
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 3
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 4
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 5
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 6
    !byte SPRITE_PTR_ENEMY_SHOT_2   ; Enemy 7 (The Eye - Spread)
    !byte SPRITE_PTR_ENEMY_SHOT_2   ; Enemy 8 (Death - Spread)
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 9 (Saturn - never shoots)
    !byte SPRITE_PTR_ENEMY_SHOT_1   ; Enemy 10 (Space Invader - single bullet stream)

; Unlock thresholds in total elapsed seconds (16-bit)
; Spaced out late-game progression: Spider @ 200s (3:20), Eye @ 280s (4:40), Death @ 360s (6:00)
enemy_table_unlock_sec_lo:
    !byte <0, <20, <45, <75, <115, <200, <280, <360

enemy_table_unlock_sec_hi:
    !byte >0, >20, >45, >75, >115, >200, >280, >360

; ------------------------------------------------------------------------------
; 16-Entry Weighted Tier Spawn Table (8 Tiers x 16 bytes = 128 bytes total)
; Offset = tier * 16 (0, 16, 32, 48, 64, 80, 96, 112)
; ------------------------------------------------------------------------------
tier_spawn_table:
    ; Tier 0 (0..19s): 100% Enemy 1 (16 entries)
    !byte 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1

    ; Tier 1 (20..44s): 69% E1 (11), 31% E2 (5)
    !byte 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2

    ; Tier 2 (45..74s): Scarcer basic E1/E2; E3 + Saturn/Space Invader enter
    !byte 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 3, 9, 9, 10, 10

    ; Tier 3 (75..114s): E1 (2), E2 (2), E3 (4), E4 (4), Saturn (2), Space Invader (2)
    !byte 1, 1, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 9, 9, 10, 10

    ; Tier 4 (115..199s): E1 (1), E2 (2), E3 (3), E4 (3), E5 (3), Saturn (2), Space Invader (2)
    !byte 1, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 9, 9, 10, 10

    ; Tier 5 (200..279s): E1 (1), E2 (1), E3 (2), E4 (3), E5 (3), E6 (2), Saturn (2), Invader (2)
    !byte 1, 2, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 9, 9, 10, 10

    ; Tier 6 (280..359s): E1 (1), E2 (1), E3 (2), E4 (2), E5 (3), E6 (2), E7 (2), Saturn (1), Invader (2)
    !byte 1, 2, 3, 3, 4, 4, 5, 5, 5, 6, 6, 7, 7, 9, 10, 10

    ; Tier 7 (360s+ / 6:00+): Rare basics, heavy & elite focus
    !byte 1, 2, 3, 4, 4, 5, 5, 5, 6, 6, 7, 7, 8, 8, 9, 10


; ------------------------------------------------------------------------------
; 32-Entry Signed Sine Wave Lookup Table (Amplitude ±25 pixels, 1 full cycle)
; ------------------------------------------------------------------------------
g_enemy_sine_table:
    !byte   0,   5,  10,  14,  18,  22,  24,  25
    !byte  25,  25,  24,  22,  18,  14,  10,   5
    !byte   0,  -5, -10, -14, -18, -22, -24, -25
    !byte -25, -25, -24, -22, -18, -14, -10,  -5

; ------------------------------------------------------------------------------
; 8-Direction Movement Delta Tables (4 Straight: 0..3, 4 Diagonal: 4..7)
; ------------------------------------------------------------------------------
scorp_dx_tab:
    !byte -1,  1,  0,  0, -1, -1,  1,  1
scorp_dy_tab:
    !byte  0,  0, -1,  1, -1,  1, -1,  1

; ------------------------------------------------------------------------------
; Death Random Velocity Components (-2, -1, 1, 2) & Enraged Boss (-2, -2, 2, 2)
; ------------------------------------------------------------------------------
death_vel_tab:
    !byte -2, -1,  1,  2
death_enrage_vel_tab:
    !byte -2, -2,  2,  2

; ------------------------------------------------------------------------------
; Soft Curved Swoop Delta Tables for Side Entry (24-frame curve: 6 segments x 4 frames)
; Index = countdown timer >> 2 (values 5..0)
; ------------------------------------------------------------------------------
curve_dy_tab:
    !byte 0, 1, 2, 2, 3, 3      ; dy: 3 at entry -> 0 at exit (horizontal -> vertical)
curve_dx_tab:
    !byte 3, 3, 3, 2, 1, 0      ; dx: 0 at entry -> 3 at exit (horizontal -> vertical)

; ------------------------------------------------------------------------------
; Smooth & Predictable Semicircle Table for Scorpion (Archetype 4)
; 32 steps (1 step per frame), Amplitude = 32 px (span = 64 px)
; ------------------------------------------------------------------------------
scorp_curve_dy_tab:
    !byte  0,  3,  6, 10, 13, 16, 18, 21, 23, 25, 27, 29, 30, 31, 32, 32
    !byte 32, 32, 31, 30, 29, 27, 25, 23, 21, 18, 16, 13, 10,  6,  3,  0




; ==============================================================================
; Subroutine: enemies_clear_all
; Purpose: Despawns all active enemies and bullets immediately.
; ==============================================================================
enemies_clear_all:
    lda #0
    ldx #MAX_VIRTUAL_SPRITES - 1
-   sta v_spr_active, x
    dex
    bpl -

    ldx #MAX_ENEMIES - 1
-   sta g_enemy_active, x
    sta g_enemy_entry_dir, x
    sta g_enemy_curve_timer, x
    sta g_enemy_exploding, x
    sta g_enemy_flash, x
    dex
    bpl -

    ldx #MAX_ENEMY_BULLETS - 1
-   sta g_bullet_active, x
    dex
    bpl -

    sta g_squadron_remaining
    sta g_squadron_burst_timer
    sta g_boss_warning_timer
    sta g_boss_duel_active
    sta g_boss_meta_type
    sta g_boss_entering
    sta g_boss_warp_flags
    sta g_boss_hit_streak
    sta g_boss_break_timer
    sta g_bomb_break_timer
    sta g_player_spark_timer
    rts

; ==============================================================================
; Subroutine: enemies_init
; Purpose: Resets all enemy and bullet slots and configures initial sprite state.
; ==============================================================================
enemies_init:
    ldx #0
-   lda #0
    sta g_enemy_active, x
    sta g_enemy_entry_dir, x
    sta g_enemy_curve_timer, x
    sta g_enemy_x_lo, x
    sta g_enemy_x_hi, x
    sta g_enemy_y, x
    sta g_enemy_base_y, x
    sta g_enemy_pattern, x
    sta g_enemy_phase, x
    sta g_enemy_roam_timer, x
    sta g_enemy_archetype, x
    sta g_enemy_hp, x
    sta g_enemy_dir_x, x
    sta g_enemy_exploding, x
    sta g_enemy_flash, x
    lda #60
    sta g_enemy_reload_timer, x
    inx
    cpx #MAX_ENEMIES
    bne -

    lda #0
    ldx #MAX_ENEMY_BULLETS - 1
-   sta g_bullet_active, x
    sta g_bullet_x_lo, x
    sta g_bullet_x_hi, x
    sta g_bullet_y, x
    sta g_bullet_vel_x, x
    sta g_bullet_vel_y, x
    sta g_bullet_type, x
    sta g_bullet_color, x
    dex
    bpl -

    lda #0
    sta g_multiplexer_active
    sta g_sort_count
    sta g_squadron_remaining
    sta g_squadron_burst_timer
    sta g_clutch_timer_lo
    sta g_clutch_timer_hi
    sta g_boss_warning_timer
    sta g_boss_duel_active
    sta g_boss_duel_count
    sta g_boss_meta_type
    sta g_boss_entering
    sta g_boss_warp_flags
    sta g_boss_hit_streak
    sta g_boss_break_timer
    sta g_bomb_break_timer
    sta g_player_spark_timer
    lda #BOSS_BASE_HP
    sta g_boss_current_max_hp
    lda #(BOSS_BASE_HP / 2) + 1
    sta g_boss_enrage_thresh
    lda #<180
    sta g_boss_milestone_sec_lo
    lda #>180
    sta g_boss_milestone_sec_hi
    lda #40
    sta g_wave_spawn_timer

    ; Disable physical Sprites 2..7 initially ($D015 Bits 2..7 = 0)
    lda VIC_SPR_ENABLE
    and #$03
    sta VIC_SPR_ENABLE

    ; Ensure X/Y Expansion disabled for Sprites 2..7
    lda VIC_SPR_EXP_X
    and #$03
    sta VIC_SPR_EXP_X
    lda VIC_SPR_EXP_Y
    and #$03
    sta VIC_SPR_EXP_Y

    ; Priority: Sprites in front of background
    lda VIC_SPR_PRIORITY
    and #$03
    sta VIC_SPR_PRIORITY
    rts

!ifdef DEBUG_BUILD {
; ==============================================================================
; Subroutine: enemies_spawn_archetype
; Purpose: Spawns an enemy of specified archetype (1..10) in a free slot.
; Input: A = archetype (1..10)
; ==============================================================================
enemies_spawn_archetype:
    pha                         ; Save archetype on stack

    ; Find free slot (reserve slots 0..3 when a 4-sprite meta-boss is active)
    ldx #0
    lda g_boss_duel_active
    beq @find_arch_slot
    ldx #4
@find_arch_slot:
    lda g_enemy_active, x
    beq @archetype_slot_found
    inx
    cpx #MAX_ENEMIES
    bne @find_arch_slot

    ; All slots full: steal slot 4 if boss active, else slot 0
    ldx #0
    lda g_boss_duel_active
    beq @archetype_slot_found
    ldx #4

@archetype_slot_found:
    txa
    tay                         ; Y = enemy slot (0..11)
    lda #1
    sta g_enemy_active, y

    ; Spawn X off-screen right (X = 344: X_lo = 88, X_hi = 1)
    lda #88
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y

    ; Spawn Y: random altitude (52..220)
    jsr enemies_get_random_spawn_y
    sta g_enemy_y, y
    sta g_enemy_base_y, y


    ; Reset enemy state flags
    lda #0
    sta g_enemy_dir_x, y
    sta g_enemy_entry_dir, y    ; Debug forced spawns use top spawn
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    sta g_enemy_roam_timer, y
    sta g_enemy_phase, y
    sta g_enemy_pattern, y

    pla                         ; Restore archetype (1..10)
    jmp enemy_setup_archetype_slot
}

; ==============================================================================
; Helper Subroutine: enemies_get_random_spawn_y
; Returns: A = random Y coordinate (52..220)
; ==============================================================================
enemies_get_random_spawn_y:
    jsr starfield_rand
    and #$7f
    clc
    adc #52
    sta s_spawn_y_temp
    jsr starfield_rand
    and #$1f
    clc
    adc s_spawn_y_temp
    cmp #221
    bcc +
    lda #220
+   rts

; ==============================================================================
; Helper Subroutine: enemies_get_random_spawn_x
; Returns: A = random X low byte, X = random X high byte (X coordinate = 140..267)
; ==============================================================================
enemies_get_random_spawn_x:
    jsr starfield_rand
    and #$7f                    ; 0..127
    clc
    adc #140                    ; 140..267 (safely in upper screen altitude)
    sta s_spawn_y_temp
    lda #0
    adc #0                      ; High byte (0 or 1 if >= 256)
    tax                         ; X = high byte
    lda s_spawn_y_temp          ; A = low byte
    rts

; ==============================================================================
; Subroutine: enemies_spawn
; Purpose: Spawns a new enemy at a randomized full-screen altitude (Y = 52..220).
; ==============================================================================
enemies_spawn:
    ; Count currently active enemies
    lda #0
    sta s_active_count
    ldx #0
-   lda g_enemy_active, x
    beq +
    inc s_active_count
+   inx
    cpx #MAX_ENEMIES
    bne -

    ; Max allowed active enemies (driven by elapsed game timeline):
    ; Tighter density cap (max 4 simultaneous enemies) keeps screen clean with heavier foes
    lda g_game_time_total_sec + 1
    bne @density_late           ; T >= 256s -> max 4

    lda g_game_time_total_sec + 0
    cmp #40
    bcs +
    ldy #2                      ; 0..39s: max 2
    jmp @check_density_limit

+   cmp #120
    bcs +
    ldy #3                      ; 40..119s: max 3
    jmp @check_density_limit

+   ldy #4                      ; 120s+: max 4
    jmp @check_density_limit

@density_late:
    ldy #4                      ; Deep game cap: max 4 enemies

@check_density_limit:
    cpy s_active_count
    beq @spawn_exit
    bcc @spawn_exit

@find_free_slot:
    ldx #0
-   lda g_enemy_active, x
    beq @slot_found
    inx
    cpx #MAX_ENEMIES
    bne -
@spawn_exit:
    rts

@slot_found:
    ; X = free enemy slot index (0..11)
    txa
    tay
    lda #1
    sta g_enemy_active, y

    ; Random entry selector: 50% Top, 25% Left side, 25% Right side
    jsr starfield_rand
    and #$03                    ; 0..3
    cmp #2
    bcs @spawn_from_top         ; 2, 3 -> Top spawn (50%)
    cmp #1
    beq @spawn_from_right       ; 1 -> Right side spawn (25%)

@spawn_from_left:
    ; Spawn on Left side (Y = 48, entering along soft curve into screen)
    lda #1
    sta g_enemy_entry_dir, y
    lda #48
    sta g_enemy_y, y
    lda #0
    sta g_enemy_dir_x, y        ; Start flank Left (dir_x = 0)
    beq @spawn_side_common

@spawn_from_right:
    ; Spawn on Right side (Y = 224, entering along soft curve into screen)
    lda #2
    sta g_enemy_entry_dir, y
    lda #224
    sta g_enemy_y, y
    lda #1
    sta g_enemy_dir_x, y        ; Start flank Right (dir_x = 1)

@spawn_side_common:
    lda #24
    sta g_enemy_curve_timer, y  ; 24-frame soft curve countdown (24..0)
    ; Random altitude/height along vertical screen: X = 140..267
    jsr enemies_get_random_spawn_x
    sta g_enemy_x_lo, y
    txa
    sta g_enemy_x_hi, y
    jmp @finish_spawn_pos


@spawn_from_top:
    ; Spawn from Top (X = 344, off-screen top in TATE)
    lda #0
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y  ; 0 = No curve entry
    sta g_enemy_dir_x, y        ; Move down
    lda #88
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y
    ; Random horizontal position (52..220)
    jsr enemies_get_random_spawn_y
    sta g_enemy_y, y
    sta g_enemy_base_y, y

@finish_spawn_pos:
    ; State cleanup
    lda #0
    sta g_enemy_exploding, y
    sta g_enemy_flash, y

    ; Select archetype via progression timeline
@use_timeline:
    ldx #7
-   lda g_game_time_total_sec + 1
    cmp enemy_table_unlock_sec_hi, x
    bcc +
    bne @tier_found
    lda g_game_time_total_sec + 0
    cmp enemy_table_unlock_sec_lo, x
    bcs @tier_found
+   dex
    bne -

@tier_found:
    txa
    asl
    asl
    asl
    asl                         ; A = tier * 16 (0, 16, 32, 48, 64, 80, 96, 112)
    sta s_tier_offset_temp
    jsr starfield_rand
    and #$0f                    ; 16 entries per tier (0..15)
    clc
    adc s_tier_offset_temp
    tax
    lda tier_spawn_table, x     ; A = selected archetype (1..8)


    ; Elite Presence Guard for Spider (6), The Eye (7), and Death (8):
    ; - Never allow more than 1 of the same elite archetype on screen at once
    ; - Limit total simultaneous elite enemies (6/7/8) to 1 before 420s (7:00), 2 after
    cmp #6
    bcc @setup_archetype

    sta s_tier_offset_temp      ; Save rolled elite archetype (6, 7, or 8)
    lda #0
    sta s_reload_temp           ; Count of active elite enemies (archetype >= 6)
    ldx #0
-   lda g_enemy_active, x
    beq @next_elite_check
    lda g_enemy_archetype, x
    cmp s_tier_offset_temp
    beq @downgrade_elite        ; Same elite archetype already active -> downgrade!
    cmp #6
    bcc @next_elite_check
    inc s_reload_temp           ; Another elite archetype is active
@next_elite_check:
    inx
    cpx #MAX_ENEMIES
    bne -

    ; Check total active elites cap: max 1 before 420s ($01A4), max 2 at 420s+
    lda s_reload_temp
    beq @allow_elite            ; 0 elites currently active -> always allow
    cmp #2
    bcs @downgrade_elite        ; >= 2 elites already active -> downgrade!

    ; Exactly 1 other elite is active: allow a 2nd only after 420s (7:00)
    lda g_game_time_total_sec + 1
    cmp #>420
    bcc @downgrade_elite
    bne @allow_elite
    lda g_game_time_total_sec + 0
    cmp #<420
    bcc @downgrade_elite

@allow_elite:
    lda s_tier_offset_temp
    jmp @setup_archetype

@downgrade_elite:
    lda #5                      ; Downgrade to Enemy 5 (Batplane)

@setup_archetype:
enemy_setup_archetype_slot:
    sta g_enemy_archetype, y
    tax                         ; X = archetype index (1..8)

    ; Set sprite pointer & HP
    lda enemy_table_sprite, x
    sta g_enemy_type, y
    lda enemy_table_hp, x
    sta g_enemy_hp, y

    ; Set reload timer
    jsr starfield_rand
    and #$1f
    clc
    adc enemy_table_reload, x
    sta g_enemy_reload_timer, y

    ; Set speed
    lda enemy_table_speed, x
    sta g_enemy_speed, y

    ; Archetype-specific setup (1..8):
    cpx #1
    bne +
    jmp @setup_scout
+   cpx #2
    bne +
    jmp @setup_enemy2
+   cpx #3
    bne +
    jmp @setup_enemy3
+   cpx #4
    bne +
    jmp @setup_eye              ; Archetype 4: Scorpion (half circles towards bottom)
+   cpx #5
    bne +
    jmp @setup_batplane
+   cpx #6
    bne +
    jmp @setup_spider
+   cpx #7
    bne +
    jmp @setup_scorpion         ; Archetype 7: The Eye (8-direction random bounce)
+   cpx #8
    bne +
    jmp @setup_death
+   cpx #ARCHETYPE_SATURN
    bne +
    jmp @setup_saturn
+   cpx #ARCHETYPE_INVADER
    bne +
    jmp invader_setup
+   rts

@setup_scout:
    lda #0
    sta g_enemy_dir_x, y
    rts

@setup_enemy2:
    lda #0
    sta g_enemy_pattern, y
    jsr starfield_rand
    and #$0f
    clc
    adc #15
    sta g_enemy_roam_timer, y
    rts

@setup_enemy3:
    lda #0
    sta g_enemy_phase, y
    sta g_enemy_dir_x, y
    lda g_enemy_entry_dir, y
    bne +                       ; Side spawn preserves position
    lda #56
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    jsr starfield_rand
    lsr
    bcc +
    lda #216
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    lda #1
    sta g_enemy_dir_x, y
+   rts

@setup_scorpion:
    lda g_enemy_entry_dir, y
    bne +
    ; Archetype 7 (The Eye): Start at X = 280, random 8-direction bounce
    lda #24
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y         ; Start at X = 280
+   jsr starfield_rand
    and #$07
    sta g_enemy_pattern, y
    jsr starfield_rand
    and #$1f
    clc
    adc #24
    sta g_enemy_roam_timer, y
    rts

@setup_batplane:
    lda #0
    sta g_enemy_phase, y
    sta g_enemy_pattern, y
    lda g_enemy_entry_dir, y
    bne +                       ; Side spawn already has target depth in base_y
    lda g_enemy_y, y
    sta g_enemy_base_y, y
+   jsr starfield_rand
    and #$1f
    clc
    adc #40
    sta g_enemy_roam_timer, y
    rts

@setup_spider:
    lda #0
    sta g_enemy_phase, y        ; Entering mode (flying to center)
    sta g_enemy_dir_x, y        ; Clockwise (0)
    lda #170
    sta g_enemy_pattern, y      ; Initial X_center = 170
    lda #136
    sta g_enemy_base_y, y       ; Initial Y_center = 136
    lda #8
    sta g_enemy_roam_timer, y
    ; Spider Scout Spawn timer: start with initial delay
!ifdef NTSC_BUILD {
    lda #120                    ; 120 frames = 2.0s at 60 Hz NTSC
} else {
    lda #100                    ; 100 frames = 2.0s at 50 Hz PAL
}
    sta g_enemy_curve_timer, y
    rts

@setup_eye:
    lda g_enemy_entry_dir, y
    bne @setup_eye_side
    ; Archetype 4 (Scorpion): Start at top of screen (X = 280), ready to make half circles down
    lda #24
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y         ; Start at X = 280
    jsr starfield_rand
    and #$3f
    clc
    adc #104                    ; Y_c = 104..167 (nicely centered)
    sta g_enemy_base_y, y
    sta g_enemy_y, y
    cmp #136
    lda #0                      ; Swing right if Y <= 136
    bcc +
    lda #$40                    ; Swing left if Y > 136
+   sta g_enemy_phase, y        ; Descend mode (0), step = 0, swing = 0 or $40
    rts

@setup_eye_side:
    ; Side spawn: initialize center Y and start in descend mode
    jsr starfield_rand
    and #$1f
    clc
    adc #120                    ; Y_c = 120..151 (screen center)
    sta g_enemy_base_y, y
    lda #0
    sta g_enemy_phase, y        ; Descend mode (0), step = 0, swing right (0)
    rts


@setup_death:
    lda g_enemy_entry_dir, y
    bne +
    ; Death starts at X = 260, random Vx and Vy in any direction
    lda #4
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y         ; Start at X = 260
+   jsr starfield_rand
    and #$03
    tax
    lda death_vel_tab, x
    sta g_enemy_dir_x, y        ; Vx (-2, -1, 1, 2)
    jsr starfield_rand
    and #$03
    tax
    lda death_vel_tab, x
    sta g_enemy_pattern, y      ; Vy (-2, -1, 1, 2)
    jsr starfield_rand
    and #$1f
    clc
    adc #30
    sta g_enemy_roam_timer, y
    rts

@setup_saturn:
    ; Always enter smoothly from off-screen top (X = 344) in a straight or slightly-tilted line
    lda #0
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y
    sta g_enemy_phase, y        ; Fractional tilt tick counter
    lda #88
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y         ; X = 344 (off-screen top)

    ; Random horizontal position Y in [58..185] (fits 42px-wide 2x-scaled Saturn cleanly)
    jsr starfield_rand
    and #$7f
    clc
    adc #58
    sta g_enemy_y, y
    sta g_enemy_base_y, y

    ; Choose trajectory tilt in g_enemy_dir_x:
    ;   0 = straight vertical (50%: rolls 0..3)
    ;   1 = slight left (-1 Y / 3 frames), 2 = slight right (+1 Y / 3 frames)
    ;   3 = mild left (-1 Y / 2 frames),   4 = mild right (+1 Y / 2 frames)
    jsr starfield_rand
    and #$07
    cmp #4
    bcc @saturn_straight
    sec
    sbc #3                      ; 4..7 -> 1..4
    sta s_spawn_y_temp
    lda g_enemy_y, y
    cmp #100
    bcs @saturn_chk_right
    lda s_spawn_y_temp
    and #$01
    beq @saturn_set_tilt
    inc s_spawn_y_temp
    bne @saturn_set_tilt
@saturn_chk_right:
    cmp #172
    bcc @saturn_set_tilt
    lda s_spawn_y_temp
    and #$01
    bne @saturn_set_tilt
    dec s_spawn_y_temp
@saturn_set_tilt:
    lda s_spawn_y_temp
    sta g_enemy_dir_x, y
    rts
@saturn_straight:
    lda #0
    sta g_enemy_dir_x, y
    rts

; ==============================================================================
; Subroutine: enemies_start_squadron
; Purpose: Initiates a choreographed formation burst (Convoy, Pincer, Sine Flotilla).
; ==============================================================================
enemies_start_squadron:
    jsr starfield_rand
    and #$03                    ; 0, 1, 2, 3
    cmp #2
    bcc @squad_convoy           ; 0, 1 -> Convoy (50%)
    cmp #2
    beq @squad_pincer           ; 2 -> Pincer (25%)

@squad_flotilla:
    ; Type 3: Sine Flotilla (2 Sine Interceptors from Top)
    lda #3
    sta g_squadron_type
    lda #2
    sta g_squadron_remaining
    lda #1
    sta g_squadron_burst_timer
    rts

@squad_pincer:
    ; Type 2: Pincer (2 Flankers from Left & Right)
    lda #2
    sta g_squadron_type
    sta g_squadron_remaining
    lda #1
    sta g_squadron_burst_timer
    rts

@squad_convoy:
    ; Type 1: Convoy (2 Scouts along same Y corridor)
    lda #1
    sta g_squadron_type
    lda #2
    sta g_squadron_remaining
    jsr enemies_get_random_spawn_y
    sta g_squadron_y
    lda #1
    sta g_squadron_burst_timer
    rts

; ==============================================================================
; Subroutine: enemies_spawn_squadron_member
; Purpose: Spawns one member of the currently active squadron formation.
; ==============================================================================
enemies_spawn_squadron_member:
    ; Count active enemies to respect tight squadron density limit (max 3 enemies)
    lda #0
    sta s_active_count
    ldx #0
-   lda g_enemy_active, x
    beq +
    inc s_active_count
+   inx
    cpx #MAX_ENEMIES
    bne -

    lda s_active_count
    cmp #3
    bcs @squad_member_skip

    ; Find free slot
    ldx #0
-   lda g_enemy_active, x
    beq @squad_slot_found
    inx
    cpx #MAX_ENEMIES
    bne -
@squad_member_skip:
    rts

@squad_slot_found:
    txa
    tay                         ; Y = free enemy slot (0..11)

    lda g_squadron_type
    cmp #1
    bne +
    jmp @spawn_convoy_member
+   cmp #2
    bne +
    jmp @spawn_pincer_member
+   cmp #3
    bne +
    jmp @spawn_flotilla_member
+   rts

@spawn_convoy_member:
    ; Convoy: All members follow the same Y corridor from Top (X=344)
    lda #1
    sta g_enemy_active, y
    lda #0
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y
    sta g_enemy_dir_x, y
    lda #88
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y
    lda g_squadron_y
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    lda #1                      ; Archetype 1: Scout
    jmp enemy_setup_archetype_slot

@spawn_pincer_member:
    ; Pincer: 2 members from Left (Y=48) and Right (Y=224)
    lda #1
    sta g_enemy_active, y
    lda #0
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    lda g_squadron_remaining
    cmp #2
    beq @pincer_left

@pincer_right:
    lda #2
    sta g_enemy_entry_dir, y
    lda #224
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    lda #1
    sta g_enemy_dir_x, y
    bne @pincer_common

@pincer_left:
    lda #1
    sta g_enemy_entry_dir, y
    lda #48
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    lda #0
    sta g_enemy_dir_x, y

@pincer_common:
    lda #24
    sta g_enemy_curve_timer, y
    ; Pincers swoop in at upper/mid altitude: X = 170..233
    jsr starfield_rand
    and #$3f
    clc
    adc #170
    sta g_enemy_x_lo, y
    lda #0
    sta g_enemy_x_hi, y
    lda #2                      ; Archetype 2: Light Fighter
    jmp enemy_setup_archetype_slot

@spawn_flotilla_member:
    ; Sine Flotilla: Sine Interceptors from Top, staggered Y
    lda #1
    sta g_enemy_active, y
    lda #0
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y
    sta g_enemy_dir_x, y
    lda #88
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y

    ; Stagger Y: remaining=3 -> 88, remaining=2 -> 136, remaining=1 -> 184
    lda g_squadron_remaining
    cmp #3
    beq @flot_1
    cmp #2
    beq @flot_2
@flot_3:
    lda #184
    bne @flot_store_y
@flot_2:
    lda #136
    bne @flot_store_y
@flot_1:
    lda #88
@flot_store_y:
    sta s_spawn_y_temp
    lda #3                      ; Archetype 3: Interceptor
    jsr enemy_setup_archetype_slot
    ; Enforce desired staggered Y altitude for flotilla member
    lda s_spawn_y_temp
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    rts

; ==============================================================================
; Subroutine: enemies_clear_minors_for_boss
; Purpose: Gracefully explodes active minor enemies and clears bullets for Boss Duel.
; ==============================================================================
enemies_clear_minors_for_boss:
    ; Explode any active enemies in slots 0..11
    ldx #0
-   lda g_enemy_active, x
    beq +
    lda g_enemy_exploding, x
    bne +
    lda #10
    sta g_enemy_exploding, x
    lda #SPRITE_PTR_EXPLOSION_1
    sta g_enemy_type, x
+   inx
    cpx #MAX_ENEMIES
    bne -

    ; Clear all 4 bullets instantly
    lda #0
    ldx #MAX_ENEMY_BULLETS - 1
-   sta g_bullet_active, x
    dex
    bpl -

    ; Reset squadron state
    sta g_squadron_remaining
    sta g_squadron_burst_timer
    rts

; ==============================================================================
; Subroutine: enemies_spawn_boss_duel
; Purpose: Spawns the solo boss encounter into slot 0.
;          Alternates between Big Skull Boss (Archetype 8, 4 sprites) and
;          Boss The Eye (Archetype 7).
; ==============================================================================
enemies_spawn_boss_duel:
    ; Ensure slots 1..3 are completely inactive (reserved for 4-sprite Big Skull & explosions)
    lda #0
    ldx #3
-   sta g_enemy_active, x
    sta g_enemy_exploding, x
    sta g_enemy_flash, x
    dex
    bne -

    ldy #0                      ; Slot 0
    lda #1
    sta g_enemy_active, y
    sta g_boss_duel_active

    ; Clear state flags
    lda #0
    sta g_boss_warp_flags
    sta g_boss_hit_streak
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    sta g_enemy_roam_timer, y
    sta g_enemy_phase, y
    sta g_enemy_pattern, y
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y

    ; Start Boss at top-center of screen
    lda #24                     ; X = 280 (256 + 24)
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y
    lda #125                    ; Y = screen center for 42px meta-boss (125 + 21 = 146)
    sta g_enemy_y, y
    sta g_enemy_base_y, y

    ; Rotate through 4 meta-sprite bosses:
    ; 0 -> Big Skull (Death movement & 3-shot)
    ; 1 -> Big Scorpion (8-dir bounce & 3-shot)
    ; 2 -> Space Dreadnought (Hover, teleport warp & 3-shot)
    ; 3 -> The All-Seeing Eye (Top-third roam, align, 1s lock-on & ram plummet)
    lda g_boss_duel_count
    tax
    inc g_boss_duel_count
    lda g_boss_duel_count
    cmp #4
    bcc +
    lda #0
    sta g_boss_duel_count
+   cpx #0
    beq @boss_death
    cpx #1
    beq @boss_scorpion
    cpx #2
    beq @boss_dreadnought
    jmp @boss_all_seeing_eye

@boss_death:
    lda #1
    sta g_boss_meta_type        ; 1 = 4-sprite Big Skull boss
    lda #8                      ; Archetype 8: Death movement & 3-shot spread
    jsr enemy_setup_archetype_slot
    lda #125
    sta g_enemy_y + 0
    sta g_enemy_base_y + 0
    lda #COLOR_LIGHT_RED
    sta g_enemy_color + 0
    lda #30                     ; First volley quickly after spawn
    sta g_enemy_reload_timer + 0
    jmp @boss_assign_hp

@boss_scorpion:
    lda #2
    sta g_boss_meta_type        ; 2 = 4-sprite Big Scorpion boss
    lda #7                      ; Archetype 7: 8-direction bounce movement & 3-shot spread
    jsr enemy_setup_archetype_slot
    lda #125
    sta g_enemy_y + 0
    sta g_enemy_base_y + 0
    lda #COLOR_LIGHT_RED
    sta g_enemy_color + 0
    lda #30
    sta g_enemy_reload_timer + 0
    jmp @boss_assign_hp

@boss_dreadnought:
    lda #3
    sta g_boss_meta_type        ; 3 = 4-sprite Space Dreadnought boss (teleporter)
    lda #8                      ; Archetype 8: 3-shot spread & boss score value
    jsr enemy_setup_archetype_slot
    lda #4                      ; Start at X = 260 (256 + 4)
    sta g_enemy_x_lo + 0
    lda #1
    sta g_enemy_x_hi + 0
    lda #125
    sta g_enemy_y + 0
    sta g_enemy_base_y + 0
    lda #0
    sta g_enemy_phase + 0       ; Warp Phase 0: Hover & Fire
    jsr starfield_rand
    and #$01
    sta g_enemy_dir_x + 0       ; Initial horizontal strafe direction (0=left, 1=right)
!ifdef NTSC_BUILD {
    lda #90                     ; ~1.5s hover before first warp @ 60 Hz NTSC
} else {
    lda #75                     ; ~1.5s hover before first warp @ 50 Hz PAL
}
    sta g_enemy_roam_timer + 0
    lda #18                     ; First 3-shot volley quickly after arrival
    sta g_enemy_reload_timer + 0
    lda #COLOR_LIGHT_RED
    sta g_enemy_color + 0
    jmp @boss_assign_hp

@boss_all_seeing_eye:
    lda #4
    sta g_boss_meta_type        ; 4 = 4-sprite All-Seeing Eye boss (top roam & ram plummet)
    lda #8                      ; Archetype 8: 3-shot spread & boss score value
    jsr enemy_setup_archetype_slot
    lda #4                      ; Cruise in top third: X = 260 (256 + 4)
    sta g_enemy_x_lo + 0
    lda #1
    sta g_enemy_x_hi + 0
    lda #125
    sta g_enemy_y + 0
    sta g_enemy_base_y + 0
    lda #0
    sta g_enemy_phase + 0       ; Phase 0: Chaotic wander in top third
    lda #16                     ; Frequent chaotic direction shifts (~0.3s)
    sta g_enemy_curve_timer + 0
!ifdef NTSC_BUILD {
    lda #114                    ; ~1.9s initial wander before first lock-on @ 60 Hz NTSC
} else {
    lda #95                     ; ~1.9s initial wander before first lock-on @ 50 Hz PAL
}
    sta g_enemy_roam_timer + 0
    lda #22                     ; First 3-shot volley shortly after spawn
    sta g_enemy_reload_timer + 0
    lda #COLOR_LIGHT_RED
    sta g_enemy_color + 0

@boss_assign_hp:
    ; Spawn every boss off-screen at the top (X = 344) at a random horizontal Y (56..196)
    lda #88                     ; X = 344 (256 + 88: right border / TATE top off-screen)
    sta g_enemy_x_lo + 0
    lda #1
    sta g_enemy_x_hi + 0
    sta g_boss_entering         ; Rapid top-down descent to X = 260 before combat AI begins

    jsr starfield_rand
    and #$7f                    ; 0..127
    clc
    adc #56                     ; 56..183
    sta s_spawn_y_temp
    jsr starfield_rand
    and #$0f                    ; +0..15 -> 56..198
    clc
    adc s_spawn_y_temp
    cmp #196
    bcc +
    lda #196
+   sta g_enemy_y + 0
    sta g_enemy_base_y + 0

    lda #12                     ; Fire quickly while descending into the arena
    sta g_enemy_reload_timer + 0

    ; Assign escalating boss HP (15, 17, 19, ..., capped at 40) and dynamic 50% enrage threshold
    lda g_boss_current_max_hp
    sta g_enemy_hp + 0
    lsr                         ; max_hp / 2
    clc
    adc #1                      ; Enraged when HP < (max_hp / 2) + 1  (i.e. HP <= max_hp / 2)
    sta g_boss_enrage_thresh
    ; Advance HP by +2 for the next boss encounter (capped at BOSS_HP_CAP = 40)
    lda g_boss_current_max_hp
    clc
    adc #BOSS_HP_STEP
    cmp #BOSS_HP_CAP + 1
    bcc +
    lda #BOSS_HP_CAP
+   sta g_boss_current_max_hp
    rts

; ==============================================================================
; Subroutine: enemies_update
; Purpose: Updates wave timers, enemies, and free-flying aimed bullets.
; ==============================================================================
enemies_update:
    ; 0a. Countdown player hit spark timer if active
    lda g_player_spark_timer
    beq +
    dec g_player_spark_timer
+
    ; 0b. 1 HP Clutch Relief Timer countdown (600 frames = 10.0s @ 60 Hz NTSC)
    lda g_clutch_timer_lo
    ora g_clutch_timer_hi
    beq @clutch_done
    lda g_clutch_timer_lo
    sec
    sbc #1
    sta g_clutch_timer_lo
    lda g_clutch_timer_hi
    sbc #0
    sta g_clutch_timer_hi
@clutch_done:

    ; 1. Enemy color cycling timer (30 frames = 0.5s in 60 Hz NTSC)
    dec s_enemy_color_timer
    bne +
    lda #30
    sta s_enemy_color_timer
    dec s_enemy_color_idx
    bpl +
    lda #5
    sta s_enemy_color_idx
+
    ; 2. Boss Warning Timer & Milestone Check
    lda g_boss_warning_timer
    beq @check_boss_milestone

    dec g_boss_warning_timer
    lda g_boss_warning_timer
    beq @boss_warning_ended

    ; Clear debug border timer so it does not interfere with boss alarm
    lda #0
    sta g_debug_border_timer

    ; Alternate border color every 4 frames (red vs black)
    lda g_boss_warning_timer
    and #$04
    beq +
    lda #COLOR_RED
    bne ++
+   lda #COLOR_BLACK
++  sta VIC_BORDER_COLOR
    jmp @update_entities

@boss_warning_ended:
    lda #COLOR_BLACK
    sta VIC_BORDER_COLOR
    jsr enemies_spawn_boss_duel
    jmp @update_entities

@check_boss_milestone:
    lda g_boss_duel_active
    beq +
    jmp @update_entities        ; While boss duel is active: suppress wave spawns
+
    ; Post-boss break: wait 3 seconds before spawning new enemies
    lda g_boss_break_timer
    beq +
    dec g_boss_break_timer
    jmp @update_entities        ; During post-boss break: suppress wave spawns
+
    ; Post-bomb break: wait 2 seconds before spawning new enemies
    lda g_bomb_break_timer
    beq +
    dec g_bomb_break_timer
    jmp @update_entities        ; During post-bomb break: suppress wave spawns
+

    ; Compare total game elapsed seconds against milestone
    lda g_game_time_total_sec + 1
    cmp g_boss_milestone_sec_hi
    bcc @check_breather
    bne @boss_milestone_triggered
    lda g_game_time_total_sec + 0
    cmp g_boss_milestone_sec_lo
    bcc @check_breather

@boss_milestone_triggered:
    ; Set next boss milestone: +150 seconds (2:30)
    lda g_boss_milestone_sec_lo
    clc
    adc #<150
    sta g_boss_milestone_sec_lo
    lda g_boss_milestone_sec_hi
    adc #>150
    sta g_boss_milestone_sec_hi

    ; Start 80-frame border flash & siren
    lda #80
    sta g_boss_warning_timer
    lda #SFX_SIREN
    jsr sound_play_sfx

    ; Clear screen for boss arena
    jsr enemies_clear_minors_for_boss
    jmp @update_entities

@check_breather:
    ; Check 30s micro-wave cycle: seconds 26..29 are calm breather
    lda g_game_time_sec
    cmp #30
    bcc +
    sec
    sbc #30
+   ; A is 0..29
    cmp #26
    bcc @active_combat_phase

    ; In Breather (seconds 26..29):
    ; If frame 0 of second 26 and no active powerup, guarantee powerup drop!
    cmp #26
    bne @in_breather
    lda g_game_time_frames
    bne @in_breather
    lda g_powerup_active
    bne @in_breather
    lda #1
    sta g_powerup_timer_lo
    lda #0
    sta g_powerup_timer_hi

@in_breather:
    ; Suppress wave spawns and squadrons during breather
    jmp @update_entities

@active_combat_phase:
    ; Active combat!
    ; 1. Check if squadron burst is in progress
    lda g_squadron_remaining
    beq @check_wave_timer

    dec g_squadron_burst_timer
    beq +
    jmp @update_entities
+

    ; Spawn next squadron member
    jsr enemies_spawn_squadron_member
    dec g_squadron_remaining
!ifdef NTSC_BUILD {
    lda #15                     ; 15 frames (~0.25s at 60 Hz NTSC) until next member
} else {
    lda #12                     ; 12 frames (~0.24s at 50 Hz PAL) until next member
}
    sta g_squadron_burst_timer
    jmp @update_entities

@check_wave_timer:
    dec g_wave_spawn_timer
    beq +
    jmp @update_entities
+

    ; Timer fired: roll for squadron (25%) vs normal spawn (75%)
    ; Only allow squadrons after 15s of play
    lda g_game_time_total_sec + 1
    bne @try_squadron
    lda g_game_time_total_sec + 0
    cmp #15
    bcc @do_normal_spawn

@try_squadron:
    jsr starfield_rand
    and #$07                    ; 0..7 -> 12.5% squadron chance (scarcer basic bursts)
    bne @do_normal_spawn

    ; 0 -> Start Choreographed Squadron (12.5%)
    jsr enemies_start_squadron
    jmp @reset_spawn_timer

@do_normal_spawn:
    jsr enemies_spawn

@reset_spawn_timer:
    ; Reset timer based on elapsed time (slower cadence so basic enemies don't pile up):
    lda g_game_time_total_sec + 1
    bne @late_spawn             ; T >= 256s

    lda g_game_time_total_sec + 0
    cmp #45
    bcs @after_45s

    ; Phase 1 (0..44s)
    jsr starfield_rand
    and #$0f
    clc
!ifdef NTSC_BUILD {
    adc #90                     ; 90..105 frames (~1.5..1.75s per spawn at 60 Hz NTSC)
} else {
    adc #75                     ; 75..90 frames (~1.5..1.8s per spawn at 50 Hz PAL)
}
    sta g_wave_spawn_timer
    jmp @update_entities

@after_45s:
    cmp #90
    bcs @after_90s

    ; Phase 2 (45..89s)
    jsr starfield_rand
    and #$0f
    clc
!ifdef NTSC_BUILD {
    adc #78                     ; 78..93 frames (~1.3..1.55s per spawn at 60 Hz NTSC)
} else {
    adc #65                     ; 65..80 frames (~1.3..1.6s per spawn at 50 Hz PAL)
}
    sta g_wave_spawn_timer
    jmp @update_entities

@after_90s:
    cmp #150
    bcs @late_spawn

    ; Phase 3 (90..149s)
    jsr starfield_rand
    and #$0f
    clc
!ifdef NTSC_BUILD {
    adc #66                     ; 66..81 frames (~1.1..1.35s per spawn at 60 Hz NTSC)
} else {
    adc #55                     ; 55..70 frames (~1.1..1.4s per spawn at 50 Hz PAL)
}
    sta g_wave_spawn_timer
    jmp @update_entities

@late_spawn:
    ; Phase 4 (150s+)
    jsr starfield_rand
    and #$0f
    clc
!ifdef NTSC_BUILD {
    adc #56                     ; 56..71 frames (~0.93..1.18s per spawn at 60 Hz NTSC)
} else {
    adc #46                     ; 46..61 frames (~0.92..1.22s per spawn at 50 Hz PAL)
}
    sta g_wave_spawn_timer

@update_entities:
    ; 3. Move & Update All 12 Enemies
    ldx #0
@enemy_loop:
    lda g_enemy_active, x
    bne @enemy_active
    jmp @next_enemy_upd

@enemy_active:
    ; Flash timer: Space Invader blinks RED when shot; other enemies flash WHITE
    lda g_enemy_flash, x
    beq +
    dec g_enemy_flash, x
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_INVADER
    bne @flash_white_col
    lda #COLOR_RED
    bne @flash_store_col
@flash_white_col:
    lda #COLOR_WHITE
@flash_store_col:
    sta g_enemy_color, x
    jmp @skip_color

+   ; Meta-boss (Slot 0) uses Light Red ($0A), or electric Cyan/White shimmer while warping
    cpx #0
    bne @check_spider_color
    lda g_boss_meta_type
    beq @check_spider_color
    lda g_boss_warp_flags
    and #$02
    beq @boss_solid_color
    lda g_game_time_frames
    and #$02
    beq +
    lda #COLOR_CYAN
    bne @store_color
+   lda #COLOR_WHITE
    bne @store_color
@boss_solid_color:
    ; All-Seeing Eye Phase 2 (1-second lock-on telegraph): pulse bright White/Yellow!
    lda g_boss_meta_type
    cmp #4
    bne @boss_check_enrage_col
    lda g_enemy_phase + 0
    cmp #2
    bne @boss_check_enrage_col
    lda g_game_time_frames
    and #$02
    beq +
    lda #COLOR_WHITE
    bne @store_color
+   lda #COLOR_YELLOW
    bne @store_color

@boss_check_enrage_col:
    ; Enraged boss (<= 50% HP): pulse rapidly between Light Red and Yellow!
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcs +
    lda g_game_time_frames
    and #$04
    beq +
    lda #COLOR_YELLOW
    bne @store_color
+   lda #COLOR_LIGHT_RED
    bne @store_color

@check_spider_color:
    ; Spider (Archetype 6) = Light Gray; Space Invader (Archetype 10) = Light Green
    ; (or blinking Red & White during its 0.5s telegraph pause, phase == 1)
    ldy g_enemy_archetype, x
    cpy #6
    bne @check_invader_color
    lda #COLOR_LIGHT_GRAY
    bne @store_color

@check_invader_color:
    cpy #ARCHETYPE_INVADER
    bne @cycle_color
    lda g_enemy_phase, x
    cmp #1
    bne @invader_green_col
    lda g_game_time_frames
    and #$02
    beq +
    lda #COLOR_CYAN
    bne @store_color
+   lda #COLOR_WHITE
    bne @store_color
@invader_green_col:
    lda #COLOR_LIGHT_GREEN
    bne @store_color

@cycle_color:
    txa
    clc
    adc s_enemy_color_idx
    tay
    lda enemy_energy_colors, y

@store_color:
    sta g_enemy_color, x
@skip_color:
    ; Explosion timer
    lda g_enemy_exploding, x
    beq @not_exploding
    dec g_enemy_exploding, x
    beq @exp_done

    ; Cycle energy color one per frame during explosion
    ldy g_energy_cycle_idx
    lda g_energy_colors, y
    sta g_enemy_color, x

    lda #SPRITE_PTR_EXPLOSION_1
    ldy g_enemy_exploding, x
    cpy #8
    bcs +
    lda #SPRITE_PTR_EXPLOSION_2
    cpy #4
    bcs +
    lda #SPRITE_PTR_EXPLOSION_3
+   sta g_enemy_type, x
    jmp @next_enemy_upd
@exp_done:
    lda #0
    sta g_enemy_active, x
    jmp @next_enemy_upd

@not_exploding:
    lda g_enemy_entry_dir, x
    beq @normal_archetype_movement
    jmp @move_side_entry

@normal_archetype_movement:
    cpx #0
    bne @dispatch_std_archetype
    lda g_boss_meta_type
    beq @dispatch_std_archetype
    ; Boss top-down entrance: descend swiftly from off-screen top (X = 344) down to X = 260 while firing
    lda g_boss_entering
    beq @dispatch_boss_ai
    lda g_enemy_x_lo + 0
    sec
    sbc #4                      ; 4 px/frame rapid entrance (~0.42s descent)
    sta g_enemy_x_lo + 0
    bcs +
    dec g_enemy_x_hi + 0
+   lda g_enemy_x_hi + 0
    beq @boss_entry_arrived     ; Reached X < 256 -> clamp to 260
    lda g_enemy_x_lo + 0
    cmp #5                      ; Reached X <= 260 (256 + 4)?
    bcs @boss_entry_still_moving
@boss_entry_arrived:
    lda #4                      ; Lock cleanly at X = 260 (256 + 4)
    sta g_enemy_x_lo + 0
    lda #1
    sta g_enemy_x_hi + 0
    lda #0
    sta g_boss_entering         ; Entrance complete: unleash boss AI!
@boss_entry_still_moving:
    jmp @check_shooting

@dispatch_boss_ai:
    lda g_boss_meta_type
    cmp #3
    bne @check_boss4_dispatch
    jmp @move_dreadnought       ; Boss #3: Space Dreadnought (Hover & Warp)
@check_boss4_dispatch:
    cmp #4
    bne @dispatch_std_archetype
    jmp @move_all_seeing_eye    ; Boss #4: All-Seeing Eye (Top Roam, Align, 0.5s Lock-On & Plummet)
@dispatch_std_archetype:
    lda g_enemy_archetype, x
    cmp #1
    bne +
    jmp @move_scout             ; Archetype 1: Scout
+   cmp #2
    bne +
    jmp @move_enemy2            ; Archetype 2: Light Fighter
+   cmp #3
    bne +
    jmp @move_enemy3            ; Archetype 3: Interceptor
+   cmp #4
    bne +
    jmp @move_eye               ; Archetype 4: Scorpion (half circles towards bottom)
+   cmp #5
    bne +
    jmp @move_batplane          ; Archetype 5: Batplane
+   cmp #6
    bne +
    jmp @move_spider            ; Archetype 6: Spider
+   cmp #7
    bne +
    jmp @move_scorpion          ; Archetype 7: The Eye (8-direction random bounce)
+   cmp #8
    bne +
    jmp @move_death             ; Archetype 8: Death
+   cmp #ARCHETYPE_SATURN
    bne +
    jmp @move_saturn            ; Archetype 9: Saturn (Straight/Tilted Drift + Gravity Well)
+   cmp #ARCHETYPE_INVADER
    bne +
    jmp @move_invader           ; Archetype 10: Space Invader (March, 0.5s Stop, Bullet Stream)
+   jmp @next_enemy_upd

@move_side_entry:
    ; 1. Look up curve velocity deltas from dedicated countdown timer (24..0)
    lda g_enemy_curve_timer, x
    beq @side_entry_done
    sec
    sbc #1
    sta g_enemy_curve_timer, x
    lsr
    lsr                         ; (23..0) >> 2 -> Segment 5..0
    cmp #6
    bcc +
    lda #5                      ; Safety clamp to table bounds (0..5)
+   tay
    lda curve_dy_tab, y
    sta s_curve_dy_temp
    lda curve_dx_tab, y
    sta s_curve_dx_temp

    ; 2. Apply horizontal movement (Y)
    lda g_enemy_entry_dir, x
    cmp #1
    bne @side_curve_from_right

@side_curve_from_left:
    ; Left entry: Y increases into screen
    lda g_enemy_y, x
    clc
    adc s_curve_dy_temp
    sta g_enemy_y, x
    jmp @side_curve_apply_x

@side_curve_from_right:
    ; Right entry: Y decreases into screen
    lda g_enemy_y, x
    sec
    sbc s_curve_dy_temp
    sta g_enemy_y, x

@side_curve_apply_x:
    ; 3. Apply vertical movement (swoop down towards player)
    lda g_enemy_x_lo, x
    sec
    sbc s_curve_dx_temp
    sta g_enemy_x_lo, x
    bcs @side_curve_advance
    dec g_enemy_x_hi, x

@side_curve_advance:
    ; 4. Check if curve completed this frame
    lda g_enemy_curve_timer, x
    bne @side_curve_shoot

@side_entry_done:
    ; Timer expired: soft curve is complete!
    ; Clear entry flag to transition into archetype flight:
    lda #0
    sta g_enemy_entry_dir, x
    ; For Archetype 4 (Scorpion), initialize descent seamlessly from current position
    lda g_enemy_archetype, x
    cmp #4
    bne @side_curve_shoot
    lda g_enemy_y, x
    cmp #110
    bcs +
    lda #110
+   cmp #161
    bcc +
    lda #160
+   sta g_enemy_base_y, x
    lda g_enemy_y, x
    cmp #136
    lda #0                      ; Swing right if Y <= 136
    bcc +
    lda #$40                    ; Swing left if Y > 136
+   sta g_enemy_phase, x        ; Descend mode (0), step = 0


@side_curve_shoot:
    ; Check if within screen boundaries (50 <= Y <= 222) to allow shooting
    lda g_enemy_y, x
    cmp #50
    bcc +
    cmp #223
    bcs +
    jmp @check_shooting
+   jmp @next_enemy_upd

@move_scout:
    lda #80

@move_patrol:
    sta s_patrol_limit
    lda g_enemy_dir_x, x
    bne @patrol_move_up

@patrol_move_down:
    lda g_enemy_x_lo, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   lda g_enemy_x_hi, x
    bne @patrol_shoot
    lda g_enemy_x_lo, x
    cmp s_patrol_limit
    bcs @patrol_shoot
    lda s_patrol_limit
    sta g_enemy_x_lo, x
    lda #1
    sta g_enemy_dir_x, x
    bne @patrol_shoot

@patrol_move_up:
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   lda g_enemy_x_hi, x
    beq @patrol_shoot
    lda g_enemy_x_lo, x
    cmp #49                     ; 256 + 49 = 305
    bcc @patrol_shoot
    lda #49
    sta g_enemy_x_lo, x
    lda #0
    sta g_enemy_dir_x, x

@patrol_shoot:
    jmp @check_shooting

@move_enemy2:
    ; "Enemy 2 will erratically go straight or in diagonals, randomly."
    ; "don't make any enemy escape the screen, let them hang out until destroyed"
    lda g_enemy_dir_x, x
    bne @e2_move_up

@e2_move_down:
    lda g_enemy_x_lo, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Check bottom bounce at X <= 60
    lda g_enemy_x_hi, x
    bne @e2_timer
    lda g_enemy_x_lo, x
    cmp #60
    bcs @e2_timer
    lda #60
    sta g_enemy_x_lo, x
    lda #1
    sta g_enemy_dir_x, x        ; Bounce: now moving up!
    jmp @e2_timer

@e2_move_up:
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Check top bounce at X >= 280 ($0118)
    lda g_enemy_x_hi, x
    beq @e2_timer
    lda g_enemy_x_lo, x
    cmp #49                     ; 256 + 49 = 305
    bcc @e2_timer
    lda #49
    sta g_enemy_x_lo, x
    lda #0
    sta g_enemy_dir_x, x        ; Bounce: now moving down!

@e2_timer:
    ; 2. Erratic timer countdown
    dec g_enemy_roam_timer, x
    bne @e2_lateral
    ; Timer expired: pick new random direction
    jsr starfield_rand
    and #$03                    ; 0..3
    cmp #3
    bne +
    lda #0                      ; 0 or 3 = straight (dy = 0)
+   sta g_enemy_pattern, x
    ; Reset timer to 16..39 frames
    jsr starfield_rand
    and #$17
    clc
    adc #16
    sta g_enemy_roam_timer, x

@e2_lateral:
    ; 3. Lateral motion: 0 = straight, 1 = diagonal left, 2 = diagonal right
    lda g_enemy_pattern, x
    beq @e2_shoot               ; dy = 0
    cmp #1
    beq @e2_diag_left

@e2_diag_right:
    ; Move right (increasing Y)
    lda g_enemy_y, x
    clc
    adc g_enemy_speed, x
    cmp #220
    bcc @e2_store_y
    lda #1                      ; Hit right wall: bounce to diagonal left
    sta g_enemy_pattern, x
    lda #220
    bne @e2_store_y

@e2_diag_left:
    ; Move left (decreasing Y)
    lda g_enemy_y, x
    sec
    sbc g_enemy_speed, x
    cmp #52
    bcs @e2_store_y
    lda #2                      ; Hit left wall: bounce to diagonal right
    sta g_enemy_pattern, x
    lda #52

@e2_store_y:
    sta g_enemy_y, x
@e2_shoot:
    jmp @check_shooting

@move_enemy3:
    ; "Enemy 3 will spawn in either side, go straight down, sweep throught the bottom and go back up on the other side."
    ; "namely enemy 3 should do its round and repeat it indefinitely"
    lda g_enemy_phase, x
    bne +
    jmp @e3_phase0
+   cmp #1
    bne +
    jmp @e3_phase1
+   cmp #2
    bne +
    jmp @e3_phase2
+   jmp @e3_phase3

@e3_phase0:
    ; Phase 0: Go down (decreasing X)
    lda g_enemy_x_lo, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Soft curve into bottom sweep when approaching bottom (X <= 90)
    lda g_enemy_x_hi, x
    bne @e3_p0_done             ; X >= 256
    lda g_enemy_x_lo, x
    cmp #90
    bcs @e3_p0_done             ; X > 90 -> purely vertical
    ; In curve zone: also advance Y towards destination flank!
    lda g_enemy_dir_x, x
    bne @e3_p0_curve_left
@e3_p0_curve_right:
    inc g_enemy_y, x
    jmp @e3_p0_check_bottom
@e3_p0_curve_left:
    dec g_enemy_y, x
@e3_p0_check_bottom:
    lda g_enemy_x_lo, x
    cmp #70
    bcs @e3_p0_done
    lda #70
    sta g_enemy_x_lo, x
    lda #0
    sta g_enemy_x_hi, x
    lda #1
    sta g_enemy_phase, x        ; Bottom reached: enter Phase 1 (horizontal sweep)
@e3_p0_done:
    jmp @check_shooting

@e3_phase1:
    ; Phase 1: Sweep through bottom
    lda g_enemy_dir_x, x
    bne @e3_p1_sweep_left

@e3_p1_sweep_right:
    lda g_enemy_y, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_y, x
    ; Soft curve upwards when approaching right flank (Y >= 196)
    cmp #196
    bcc @e3_p1_done
    ; 16-bit X increment
    lda g_enemy_x_lo, x
    clc
    adc #1
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   lda g_enemy_y, x
    cmp #216
    bcc @e3_p1_done
    lda #216
    sta g_enemy_y, x
    lda #2
    sta g_enemy_phase, x        ; Reached right flank: enter Phase 2 (go up)
    jmp @e3_p1_done

@e3_p1_sweep_left:
    lda g_enemy_y, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_y, x
    ; Soft curve upwards when approaching left flank (Y <= 76)
    cmp #77
    bcs @e3_p1_done
    ; 16-bit X increment
    lda g_enemy_x_lo, x
    clc
    adc #1
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   lda g_enemy_y, x
    cmp #56
    bcs @e3_p1_done
    lda #56
    sta g_enemy_y, x
    lda #2
    sta g_enemy_phase, x        ; Reached left flank: enter Phase 2 (go up)

@e3_p1_done:
    jmp @check_shooting

@e3_phase2:
    ; Phase 2: Go back up on the other side (increasing X)
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Soft curve into top sweep when approaching top (X >= 260: X_hi=1 and X_lo >= 4)
    lda g_enemy_x_hi, x
    beq @e3_p2_done             ; X < 256
    lda g_enemy_x_lo, x
    cmp #4
    bcc @e3_p2_done             ; X < 260
    ; In curve zone: also advance Y towards return flank!
    lda g_enemy_dir_x, x
    bne @e3_p2_curve_right
@e3_p2_curve_left:
    dec g_enemy_y, x
    jmp @e3_p2_check_top
@e3_p2_curve_right:
    inc g_enemy_y, x
@e3_p2_check_top:
    lda g_enemy_x_lo, x
    cmp #49                     ; 256 + 49 = 305
    bcc @e3_p2_done
    lda #49
    sta g_enemy_x_lo, x
    lda #1
    sta g_enemy_x_hi, x
    lda #3
    sta g_enemy_phase, x        ; Top reached: enter Phase 3 (sweep top)

@e3_p2_done:
    jmp @check_shooting

@e3_phase3:
    ; Phase 3: Sweep through the top back to starting flank
    lda g_enemy_dir_x, x
    bne @e3_p3_sweep_right

@e3_p3_sweep_left:
    lda g_enemy_y, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_y, x
    ; Soft curve downwards when approaching starting flank (Y <= 76)
    cmp #77
    bcs @e3_p3_done
    ; 16-bit X decrement
    lda g_enemy_x_lo, x
    sec
    sbc #1
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   lda g_enemy_y, x
    cmp #56
    bcs @e3_p3_done
    lda #56
    sta g_enemy_y, x
    lda #0
    sta g_enemy_phase, x        ; Reached starting flank: enter Phase 0 (dive down)!
    jmp @e3_p3_done

@e3_p3_sweep_right:
    lda g_enemy_y, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_y, x
    ; Soft curve downwards when approaching starting flank (Y >= 196)
    cmp #196
    bcc @e3_p3_done
    ; 16-bit X decrement
    lda g_enemy_x_lo, x
    sec
    sbc #1
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   lda g_enemy_y, x
    cmp #216
    bcc @e3_p3_done
    lda #216
    sta g_enemy_y, x
    lda #0
    sta g_enemy_phase, x        ; Reached starting flank: enter Phase 0 (dive down)!

@e3_p3_done:
    jmp @check_shooting

; ==============================================================================
; Archetype 7: The Eye (and Batplane Straight Mode)
; "the eye will randomly move in diagonal or in 4 straight directions"
; "don't make any enemy escape the screen, let them hang out until destroyed"
; Directions (0..7):
; 0: Down (-X), 1: Up (+X), 2: Left (-Y), 3: Right (+Y)
; 4: Down-Left (-X,-Y), 5: Down-Right (-X,+Y), 6: Up-Left (+X,-Y), 7: Up-Right (+X,+Y)
; ==============================================================================
@move_scorpion:
    dec g_enemy_roam_timer, x
    bne @scorp_move
    ; Roam timer expired: pick new random direction (0..7)
    jsr starfield_rand
    and #$07
    sta g_enemy_pattern, x
    ; Reset timer: 22..37 frames if enraged Big Scorpion, else 24..55 frames
    cpx #0
    bne @scorp_norm_timer
    lda g_boss_meta_type
    cmp #2
    bne @scorp_norm_timer
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcs @scorp_norm_timer
    jsr starfield_rand
    and #$0f
    clc
    adc #22
    sta g_enemy_roam_timer, x
    jmp @scorp_move

@scorp_norm_timer:
    jsr starfield_rand
    and #$1f
    clc
    adc #24
    sta g_enemy_roam_timer, x

@scorp_move:
    ; 1. Process X movement component
    ldy g_enemy_pattern, x
    lda scorp_dx_tab, y
    bne +
    jmp @scorp_check_y
+   bmi @scorp_down

@scorp_up:
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Check top bounce: X >= 305 (normal Eye) or X >= 281 (48px-wide Big Scorpion boss)
    lda g_enemy_x_hi, x
    beq @scorp_check_y
    lda #49                     ; 256 + 49 = 305
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #25                     ; 256 + 25 = 281 (right sprite at 305)
+   sta s_patrol_limit
    lda g_enemy_x_lo, x
    cmp s_patrol_limit
    bcc @scorp_check_y
    lda s_patrol_limit
    sta g_enemy_x_lo, x
    ; Bounce X: reverse vertical component
    lda g_enemy_pattern, x
    cmp #4
    bcs +
    eor #1                      ; 1 (Up) -> 0 (Down)
    sta g_enemy_pattern, x
    jmp @scorp_check_y
+   eor #2                      ; 6,7 (Up-L/R) -> 4,5 (Down-L/R)
    sta g_enemy_pattern, x
    jmp @scorp_check_y

@scorp_down:
    lda g_enemy_x_lo, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Check bottom bounce: X <= 60 (normal Eye) or X <= 130 (Big Scorpion stays farther from player)
    lda g_enemy_x_hi, x
    bne @scorp_check_y
    lda #60
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #130                    ; Keep Big Scorpion in upper/mid arena away from player
+   sta s_patrol_limit
    lda g_enemy_x_lo, x
    cmp s_patrol_limit
    bcs @scorp_check_y
    lda s_patrol_limit
    sta g_enemy_x_lo, x
    ; Bounce X: reverse vertical component
    lda g_enemy_pattern, x
    cmp #4
    bcs +
    eor #1                      ; 0 (Down) -> 1 (Up)
    sta g_enemy_pattern, x
    jmp @scorp_check_y
+   eor #2                      ; 4,5 (Down-L/R) -> 6,7 (Up-L/R)
    sta g_enemy_pattern, x

@scorp_check_y:
    ; 2. Process Y movement component
    ldy g_enemy_pattern, x
    lda scorp_dy_tab, y
    beq @scorp_shoot
    bmi @scorp_left

@scorp_right:
    lda #220                    ; Normal 21px sprite right limit
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #199                    ; 42px-tall Big Scorpion right limit (bottom sprite at 220)
+   sta s_patrol_limit
    lda g_enemy_y, x
    clc
    adc g_enemy_speed, x
    cmp s_patrol_limit
    bcc @scorp_store_y
    lda s_patrol_limit
    sta g_enemy_y, x
    ; Bounce Y: reverse horizontal component (always EOR #1)
    lda g_enemy_pattern, x
    eor #1
    sta g_enemy_pattern, x
    jmp @scorp_shoot

@scorp_left:
    lda g_enemy_y, x
    sec
    sbc g_enemy_speed, x
    cmp #52
    bcs @scorp_store_y
    lda #52
    sta g_enemy_y, x
    ; Bounce Y: reverse horizontal component (always EOR #1)
    lda g_enemy_pattern, x
    eor #1
    sta g_enemy_pattern, x
    jmp @scorp_shoot

@scorp_store_y:
    sta g_enemy_y, x

@scorp_shoot:
    jmp @check_shooting

; ==============================================================================
; Archetype 4: The Batplane
; "the batplane will switch between 4 straight directions and a sinus."
; "don't make any enemy escape the screen, let them hang out until destroyed"
; State:
; g_enemy_phase: Bit 7 = 0: 4 straight directions mode
;                Bit 7 = 1: Sinus mode (Bits 0..4 = phase angle 0..31)
; g_enemy_pattern: In straight: direction (0=Down, 1=Up, 2=Left, 3=Right)
;                  In sinus: primary X direction (0=Down, 1=Up)
; g_enemy_base_y: Baseline Y altitude for sinus oscillation
; ==============================================================================


@move_batplane:
    dec g_enemy_roam_timer, x
    bne @bat_execute

    ; Timer expired: switch modes!
    lda g_enemy_phase, x
    bmi @bat_switch_to_straight

@bat_switch_to_sinus:
    ; Currently straight -> switch to sinus!
    lda #$80                    ; Bit 7 = 1 (sinus mode), phase angle = 0
    sta g_enemy_phase, x
    lda g_enemy_y, x
    sta g_enemy_base_y, x
    ; Pick X direction: if X >= 160 move Down (0), else move Up (1)
    lda g_enemy_x_hi, x
    bne +
    lda g_enemy_x_lo, x
    cmp #160
+   bcs @bat_sin_down
    lda #1                      ; Move Up
    bne @bat_sin_dir_set
@bat_sin_down:
    lda #0                      ; Move Down
@bat_sin_dir_set:
    sta g_enemy_pattern, x
    ; Sinus duration
    jsr starfield_rand
    and #$1f
    clc
!ifdef NTSC_BUILD {
    adc #60                     ; 60..91 frames (~1.0..1.5s at 60 Hz NTSC)
} else {
    adc #50                     ; 50..81 frames (~1.0..1.6s at 50 Hz PAL)
}
    sta g_enemy_roam_timer, x
    bne @bat_execute

@bat_switch_to_straight:
    ; Currently sinus -> switch to 4 straight directions!
    lda #0
    sta g_enemy_phase, x
    jsr starfield_rand
    and #$03                    ; 0..3: Down, Up, Left, Right
    sta g_enemy_pattern, x
    ; Straight duration
    jsr starfield_rand
    and #$1f
    clc
!ifdef NTSC_BUILD {
    adc #48                     ; 48..79 frames (~0.8..1.3s at 60 Hz NTSC)
} else {
    adc #40                     ; 40..71 frames (~0.8..1.4s at 50 Hz PAL)
}
    sta g_enemy_roam_timer, x

@bat_execute:
    lda g_enemy_phase, x
    bpl @bat_straight_move

@bat_sinus_move:
    ; 1. Primary X motion (0 = Down, 1 = Up)
    lda g_enemy_pattern, x
    bne @bat_sin_up

@bat_sin_down_mv:
    lda g_enemy_x_lo, x
    sec
    sbc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Check bottom turnaround at X <= 60
    lda g_enemy_x_hi, x
    bne @bat_sin_y
    lda g_enemy_x_lo, x
    cmp #60
    bcs @bat_sin_y
    lda #60
    sta g_enemy_x_lo, x
    lda #1
    sta g_enemy_pattern, x      ; Turn around: move Up
    bne @bat_sin_y

@bat_sin_up:
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_speed, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Check top turnaround at X >= 280
    lda g_enemy_x_hi, x
    beq @bat_sin_y
    lda g_enemy_x_lo, x
    cmp #49                     ; 256 + 49 = 305
    bcc @bat_sin_y
    lda #49
    sta g_enemy_x_lo, x
    lda #0
    sta g_enemy_pattern, x      ; Turn around: move Down

@bat_sin_y:
    ; 2. Advance sinus phase angle and apply oscillation
    inc g_enemy_phase, x
    lda g_enemy_phase, x
    and #$1f
    tay
    lda g_enemy_sine_table, y
    clc
    adc g_enemy_base_y, x
    cmp #52
    bcs +
    lda #52
+   cmp #221
    bcc +
    lda #220
+   sta g_enemy_y, x
    jmp @check_shooting

@bat_straight_move:
    ; Batplane in 4 straight directions (0=Down, 1=Up, 2=Left, 3=Right)
    ; Directly executes @scorp_move with directions 0..3!
    jmp @scorp_move

; ==============================================================================
; Archetype 6: The Spider
; "the spider will roam in circles roughly around the center, randomly"
; "don't make any enemy escape the screen, let them hang out until destroyed"
; State:
; g_enemy_phase: Bit 7 = 0: Entering screen (smoothly steering to (195, 136))
;                Bit 7 = 1: Circling mode (Bits 0..4 = phase angle 0..31)
; g_enemy_dir_x: 0 = Clockwise (+phase), 1 = Counter-clockwise (-phase)
; g_enemy_pattern: Current center X coordinate (155..185)
; g_enemy_base_y:  Current center Y coordinate (120..152)
; ==============================================================================
@move_spider:
    lda g_enemy_phase, x
    bmi @spider_circling

@spider_entering:
    ; 1. Steer Y smoothly towards 136 (1 px/frame)
    lda g_enemy_y, x
    cmp #136
    beq @spider_enter_x
    bcc +
    dec g_enemy_y, x
    jmp @spider_enter_x
+   inc g_enemy_y, x

@spider_enter_x:
    ; 2. Steer X towards 195
    lda g_enemy_x_hi, x
    bne @spider_enter_x_hi_dec  ; X >= 256
    lda g_enemy_x_lo, x
    cmp #195
    beq @spider_enter_check_done
    bcc @spider_enter_x_inc
    ; X > 195: decrease by 2 towards 195
    sec
    sbc #2
    cmp #195
    bcs +
    lda #195
+   sta g_enemy_x_lo, x
    jmp @spider_shoot

@spider_enter_x_hi_dec:
    lda g_enemy_x_lo, x
    sec
    sbc #2
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   jmp @spider_shoot

@spider_enter_x_inc:
    clc
    adc #1
    sta g_enemy_x_lo, x
    jmp @spider_shoot

@spider_enter_check_done:
    ; X == 195. Has Y also reached 136?
    lda g_enemy_y, x
    cmp #136
    beq @spider_enter_transition
    jmp @spider_shoot           ; Not yet, hold X=195 while Y finishes arriving

@spider_enter_transition:
    ; Both arrived at (195, 136)! Activate circling mode with zero jump
    lda #$80
    sta g_enemy_phase, x        ; Bit 7 = 1 (circling), angle = 0
    lda #170
    sta g_enemy_pattern, x      ; X_center = 170
    lda #136
    sta g_enemy_base_y, x       ; Y_center = 136
    lda #8
    sta g_enemy_roam_timer, x
    jmp @spider_shoot


@spider_circling:
    ; 1. Roam timer: every 8 frames, drift center by at most 1 pixel (gentle Brownian motion)
    dec g_enemy_roam_timer, x
    bne @spider_step_circle
    lda #8
    sta g_enemy_roam_timer, x

    ; Random drift for X_center (g_enemy_pattern, 155..185):
    jsr starfield_rand
    and #$07
    cmp #0
    bne +
    lda g_enemy_pattern, x
    cmp #156
    bcc @drift_y
    dec g_enemy_pattern, x
    jmp @drift_y
+   cmp #1
    bne @drift_y
    lda g_enemy_pattern, x
    cmp #184
    bcs @drift_y
    inc g_enemy_pattern, x

@drift_y:
    ; Random drift for Y_center (g_enemy_base_y, 120..152):
    jsr starfield_rand
    and #$07
    cmp #0
    bne +
    lda g_enemy_base_y, x
    cmp #121
    bcc @drift_dir
    dec g_enemy_base_y, x
    jmp @drift_dir
+   cmp #1
    bne @drift_dir
    lda g_enemy_base_y, x
    cmp #151
    bcs @drift_dir
    inc g_enemy_base_y, x

@drift_dir:
    ; Rare chance (1 in 32 every 8 frames) to reverse rotation direction
    jsr starfield_rand
    and #$1f
    bne @spider_step_circle
    lda g_enemy_dir_x, x
    eor #1
    sta g_enemy_dir_x, x

@spider_step_circle:
    ; 2. Advance phase angle (Clockwise = +1, Counter-clockwise = -1)
    lda g_enemy_phase, x
    and #$1f
    ldy g_enemy_dir_x, x
    bne @spider_step_ccw
@spider_step_cw:
    clc
    adc #1
    jmp @spider_phase_wrapped
@spider_step_ccw:
    sec
    sbc #1
@spider_phase_wrapped:
    and #$1f
    ora #$80                    ; Preserve Bit 7 (circling active)
    sta g_enemy_phase, x

    ; 3. Calculate Y = Y_center + sin(phase)
    and #$1f
    tay
    lda g_enemy_sine_table, y   ; Signed offset (-25..+25)
    clc
    adc g_enemy_base_y, x       ; + Y_center (120..152)
    sta g_enemy_y, x

    ; 4. Calculate X = X_center + cos(phase) = X_center + sin(phase + 8)
    lda g_enemy_phase, x
    clc
    adc #8
    and #$1f
    tay
    lda g_enemy_sine_table, y   ; Signed offset (-25..+25)
    clc
    adc g_enemy_pattern, x      ; + X_center (155..185)
    sta g_enemy_x_lo, x
    lda #0
    sta g_enemy_x_hi, x

@spider_shoot:
    ; --------------------------------------------------------------------------
    ; Spider Scout Birth Mechanic:
    ; Spawns a Scout (Enemy 1) directly over or under the mother spider.
    ; Uses g_enemy_curve_timer, x as spawn countdown.
    ; --------------------------------------------------------------------------
    dec g_enemy_curve_timer, x
    beq +
    jmp @spider_check_fire
+

    ; Reset timer
    jsr starfield_rand
    and #$7f
    clc
!ifdef NTSC_BUILD {
    adc #180                    ; 180..307 frames (~3 to 5.1s at 60 Hz NTSC)
} else {
    adc #150                    ; 150..277 frames (~3 to 5.5s at 50 Hz PAL)
}
    sta g_enemy_curve_timer, x

    ; Find free enemy slot (0..11)
    ldy #0
-   lda g_enemy_active, y
    beq @spider_found_slot
    iny
    cpy #MAX_ENEMIES
    bne -
    jmp @spider_check_fire      ; No free enemy slots available

@spider_found_slot:
    sty s_spider_child_slot

    ; Activate new child entity
    lda #1
    sta g_enemy_active, y

    ; Setup child as Archetype 1 (Scout)
    lda #1
    sta g_enemy_archetype, y
    tax                         ; X = 1
    lda enemy_table_sprite, x
    sta g_enemy_type, y
    lda enemy_table_hp, x
    sta g_enemy_hp, y
    lda enemy_table_speed, x
    sta g_enemy_speed, y

    ; Child reload timer
    jsr starfield_rand
    and #$1f
    clc
    adc enemy_table_reload, x
    sta g_enemy_reload_timer, y

    ; Scout parameters: normal patrol limit
    lda #0
    sta g_enemy_exploding, y
    sta g_enemy_flash, y
    sta g_enemy_phase, y
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y

    ; Mother spider slot is in s_enemy_slot_temp
    ldx s_enemy_slot_temp

    ; Position scout exactly at mother spider's position
    ; Horizontal Y: matches mother spider exactly
    lda g_enemy_y, x
    sta g_enemy_y, y
    sta g_enemy_base_y, y

    ; Vertical X: exactly at mother spider's X
    lda g_enemy_x_lo, x
    sta g_enemy_x_lo, y
    lda g_enemy_x_hi, x
    sta g_enemy_x_hi, y

    ; Determine drift direction (over or under):
    ; 50% chance to drift up (X increases) or drift down (X decreases)
    jsr starfield_rand
    and #$01
    sta g_enemy_dir_x, y        ; 0 = drift down towards player, 1 = drift up towards top

    ; Give born scout its initial color
    lda s_enemy_color_idx
    tay
    lda enemy_energy_colors, y
    ldy s_spider_child_slot
    sta g_enemy_color, y

    ; Play enemy spawn/action chirp sound effect
    lda #SFX_ENEMY_SHOT
    jsr sound_play_sfx

    ; Restore mother spider's slot in X register
    ldx s_enemy_slot_temp

@spider_check_fire:
    jmp @check_shooting

; ==============================================================================
; Archetype 4: The Scorpion
; Moves in smooth, predictable half-circles (32 steps, 1 px/frame descent/ascent).
; g_enemy_phase:
;   Bit 7: Vertical direction (0 = Descending down towards player, 1 = Ascending back up)
;   Bit 6: Lateral swing (0 = Swing right +dy, 1 = Swing left -dy)
;   Bits 0..4: Step index k (0..31, 32 frames per semicircle)
; g_enemy_base_y: Center Y coordinate (Y_c)
; ==============================================================================
@move_eye:
    ; 1. Vertical Movement in X (1 px/frame, steady and predictable)
    lda g_enemy_phase, x
    bmi @sc4_move_up

@sc4_move_down:
    ; Descending towards player
    lda g_enemy_x_lo, x
    sec
    sbc #1
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Check if reached bottom turn-around limit (X <= 75)
    lda g_enemy_x_hi, x
    bne @sc4_lateral            ; X >= 256
    lda g_enemy_x_lo, x
    cmp #75
    bcs @sc4_lateral
    ; Reached bottom: smoothly reverse vertical direction to ascend (Bit 7 = 1)
    lda g_enemy_phase, x
    ora #$80
    sta g_enemy_phase, x
    bne @sc4_lateral

@sc4_move_up:
    ; Ascending back up towards top of screen
    lda g_enemy_x_lo, x
    clc
    adc #1
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Check if reached top turn-around limit (X >= 275 -> 256 + 19)
    lda g_enemy_x_hi, x
    beq @sc4_lateral            ; X < 256
    lda g_enemy_x_lo, x
    cmp #19
    bcc @sc4_lateral
    ; Reached top: smoothly reverse vertical direction to descend (Bit 7 = 0)
    lda g_enemy_phase, x
    and #$7f
    sta g_enemy_phase, x

@sc4_lateral:
    ; 2. Advance half-circle step index k (0..31)
    lda g_enemy_phase, x
    and #$1f                    ; Current step k (0..31)
    clc
    adc #1
    cmp #32
    bcc @sc4_same_semi

    ; Semicircle completed! Reset step to 0 and toggle swing direction (Bit 6)
    lda g_enemy_phase, x
    eor #$40                    ; Toggle swing direction (0 <-> $40)
    and #$c0                    ; Keep Bits 7 & 6, clear step bits to 0
    sta g_enemy_phase, x
    ldy #0                      ; Step 0
    jmp @sc4_calc_y

@sc4_same_semi:
    ; Store incremented step into Bits 0..4, preserving Bits 7 & 6
    tay                         ; Y = new step k (1..31)
    lda g_enemy_phase, x
    and #$c0
    sty s_scorp_step_temp
    ora s_scorp_step_temp
    sta g_enemy_phase, x

@sc4_calc_y:
    ; Y contains step k (0..31)
    lda scorp_curve_dy_tab, y
    sta s_spawn_y_temp

    lda g_enemy_phase, x
    and #$40                    ; Bit 6 = 1: swing left, 0: swing right
    bne @sc4_swing_left

@sc4_swing_right:
    lda g_enemy_base_y, x
    clc
    adc s_spawn_y_temp
    jmp @sc4_clamp_y

@sc4_swing_left:
    lda g_enemy_base_y, x
    sec
    sbc s_spawn_y_temp

@sc4_clamp_y:
    cmp #52
    bcs +
    lda #52
+   cmp #221
    bcc +
    lda #220
+   sta g_enemy_y, x

@sc4_shoot:
    jmp @check_shooting

; ==============================================================================
; Archetype 8: Death
; "Death should move completely random only in any direction"
; "don't make any enemy escape the screen, let them hang out until destroyed"
; ==============================================================================
@move_death:
    dec g_enemy_roam_timer, x
    bne @death_move

@death_pick_dir:
    ; Enraged Big Skull boss (<= 50% HP): faster velocities (-3,-2,2,3) & tighter direction shifts
    cpx #0
    bne @death_pick_norm
    lda g_boss_meta_type
    cmp #1
    bne @death_pick_norm
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcs @death_pick_norm

    jsr starfield_rand
    and #$03
    tay
    lda death_enrage_vel_tab, y
    sta g_enemy_dir_x, x        ; Enraged Vx (-2, -2, 2, 2)
    jsr starfield_rand
    and #$03
    tay
    lda death_enrage_vel_tab, y
    sta g_enemy_pattern, x      ; Enraged Vy (-2, -2, 2, 2)
    jsr starfield_rand
    and #$0f
    clc
    adc #24
    sta g_enemy_roam_timer, x
    jmp @death_move

@death_pick_norm:
    jsr starfield_rand
    and #$03
    tay
    lda death_vel_tab, y
    sta g_enemy_dir_x, x        ; Vx (-2, -1, 1, 2)
    jsr starfield_rand
    and #$03
    tay
    lda death_vel_tab, y
    sta g_enemy_pattern, x      ; Vy (-2, -1, 1, 2)
    jsr starfield_rand
    and #$1f
    clc
    adc #30
    sta g_enemy_roam_timer, x

@death_move:
    ; 1. Move X by Vx
    lda g_enemy_dir_x, x
    bne +
    jmp @death_move_y
+   bpl @death_x_pos

@death_x_neg:
    ; Vx is negative: move down (towards bottom, decreasing X)
    lda g_enemy_dir_x, x
    eor #$ff
    clc
    adc #1
    sta s_spawn_y_temp          ; |Vx|
    lda g_enemy_x_lo, x
    sec
    sbc s_spawn_y_temp
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Check bottom screen limit: X <= 60 (normal Death) or X <= 130 (Big Skull boss)
    lda g_enemy_x_hi, x
    bne @death_move_y
    lda #60
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #130                    ; Keep Big Skull in upper/mid arena away from bottom
+   sta s_patrol_limit
    lda g_enemy_x_lo, x
    cmp s_patrol_limit
    bcs @death_move_y
    ; Hit bottom: clamp and bounce (reverse Vx)
    lda s_patrol_limit
    sta g_enemy_x_lo, x
    lda g_enemy_dir_x, x
    eor #$ff
    clc
    adc #1
    sta g_enemy_dir_x, x
    jmp @death_move_y

@death_x_pos:
    ; Vx is positive: move up (towards top, increasing X)
    lda g_enemy_x_lo, x
    clc
    adc g_enemy_dir_x, x
    sta g_enemy_x_lo, x
    bcc +
    inc g_enemy_x_hi, x
+   ; Check top screen limit: X >= 305 (normal Death) or X >= 281 (48px-wide Big Skull)
    lda g_enemy_x_hi, x
    beq @death_move_y
    lda #49                     ; 256 + 49 = 305
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #25                     ; 256 + 25 = 281 (right sprite at 305)
+   sta s_patrol_limit
    lda g_enemy_x_lo, x
    cmp s_patrol_limit
    bcc @death_move_y
    ; Hit top: clamp and bounce (reverse Vx)
    lda s_patrol_limit
    sta g_enemy_x_lo, x
    lda g_enemy_dir_x, x
    eor #$ff
    clc
    adc #1
    sta g_enemy_dir_x, x

@death_move_y:
    ; 2. Move Y by Vy
    lda g_enemy_pattern, x
    beq @death_shoot
    bpl @death_y_pos

@death_y_neg:
    ; Vy is negative: move left (decreasing Y)
    lda g_enemy_pattern, x
    eor #$ff
    clc
    adc #1
    sta s_spawn_y_temp          ; |Vy|
    lda g_enemy_y, x
    sec
    sbc s_spawn_y_temp
    cmp #52
    bcs @death_store_y
    ; Hit left wall: clamp and bounce (reverse Vy)
    lda #52
    sta g_enemy_y, x
    lda g_enemy_pattern, x
    eor #$ff
    clc
    adc #1
    sta g_enemy_pattern, x
    jmp @death_shoot

@death_y_pos:
    ; Vy is positive: move right (increasing Y)
    lda #220                    ; Normal 21px sprite right limit
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    lda #199                    ; 42px-tall Big Skull right limit (bottom sprite at 220)
+   sta s_patrol_limit
    lda g_enemy_y, x
    clc
    adc g_enemy_pattern, x
    cmp s_patrol_limit
    bcc @death_store_y
    ; Hit right wall: clamp and bounce (reverse Vy)
    lda s_patrol_limit
    sta g_enemy_y, x
    lda g_enemy_pattern, x
    eor #$ff
    clc
    adc #1
    sta g_enemy_pattern, x
    jmp @death_shoot

@death_store_y:
    sta g_enemy_y, x

@death_shoot:
    jmp @check_shooting

; ==============================================================================
; Boss #3: Space Dreadnought (4-Sprite Teleporting Capital Battleship)
; Warp State Machine (g_enemy_phase + 0):
;   0 = Hover & Fire (slow heavy horizontal strafe, fires aimed 3-shots)
;   1 = Warp-Out Telegraph (20 frames rapid flicker, intangible, SFX_WARP)
;   2 = Subspace / Vanished (25 frames hidden, picks safe destination away from player)
;   3 = Warp-In Telegraph (22 frames rapid flicker at new spot, intangible, SFX_WARP)
; ==============================================================================
@move_dreadnought:
    lda g_enemy_phase + 0
    beq @dread_hover
    cmp #1
    bne +
    jmp @dread_warp_out
+   cmp #2
    bne +
    jmp @dread_subspace
+   jmp @dread_warp_in

@dread_hover:
    lda #0
    sta g_boss_warp_flags

    ; Active horizontal strafe: 1 px/frame normal, 2 px/frame enraged (Y = 56..196)
    lda #1
    ldy g_enemy_hp + 0
    cpy g_boss_enrage_thresh
    bcs +
    lda #2
+   sta s_spawn_y_temp
    lda g_enemy_dir_x + 0
    bne @dread_drift_right
    ; Strafe left (decreasing Y)
    lda g_enemy_y + 0
    sec
    sbc s_spawn_y_temp
    cmp #56
    bcs @dread_store_y
    lda #56
    sta g_enemy_y + 0
    lda #1
    sta g_enemy_dir_x + 0
    bne @dread_hover_tick

@dread_drift_right:
    ; Strafe right (increasing Y)
    lda g_enemy_y + 0
    clc
    adc s_spawn_y_temp
    cmp #196
    bcc @dread_store_y
    lda #196
    sta g_enemy_y + 0
    lda #0
    sta g_enemy_dir_x + 0
    beq @dread_hover_tick

@dread_store_y:
    sta g_enemy_y + 0

@dread_hover_tick:
    dec g_enemy_roam_timer + 0
    beq @dread_start_warp_out
    jmp @check_shooting

@dread_start_warp_out:
    ; Guaranteed parting aimed 3-shot right before teleporting out!
    jsr enemies_check_player_proximity
    bcs +
    jsr enemies_fire_aimed_bullet
+   lda #0
    sta g_boss_hit_streak       ; Reset reactive warp hit counter
    lda #1
    sta g_enemy_phase + 0       ; Enter Phase 1: Warp-Out Telegraph
    lda #12                     ; Snappy 12-frame warp-out flicker
    sta g_enemy_roam_timer + 0
    lda #$02                    ; Intangible while warping out
    sta g_boss_warp_flags
    lda #SFX_WARP
    jsr sound_play_sfx
    jmp @next_enemy_upd

@dread_warp_out:
    ; Flicker visible/hidden every 2 frames while intangible
    lda g_enemy_roam_timer + 0
    and #$02
    beq +
    lda #$03                    ; Hidden + Intangible
    bne ++
+   lda #$02                    ; Visible + Intangible
++  sta g_boss_warp_flags

    dec g_enemy_roam_timer + 0
    beq @dread_enter_subspace
    jmp @next_enemy_upd

@dread_enter_subspace:
    lda #2
    sta g_enemy_phase + 0       ; Enter Phase 2: Subspace (Vanished)
    lda #12                     ; Snappy 12-frame subspace jump
    sta g_enemy_roam_timer + 0
    lda #$03                    ; Hidden + Intangible
    sta g_boss_warp_flags
    jmp @next_enemy_upd

@dread_subspace:
    lda #$03
    sta g_boss_warp_flags
    dec g_enemy_roam_timer + 0
    beq @dread_pick_warp_dest
    jmp @next_enemy_upd

@dread_pick_warp_dest:
    ; Pick bold upper/mid-screen altitude X in [135..277]
    jsr starfield_rand
    and #$7f                    ; 0..127
    clc
    adc #135                    ; 135..262
    sta g_enemy_x_lo + 0
    lda #0
    adc #0
    sta g_enemy_x_hi + 0
    jsr starfield_rand
    and #$0f                    ; +0..15 -> 135..277 (right sprites <= 301 < 344)
    clc
    adc g_enemy_x_lo + 0
    sta g_enemy_x_lo + 0
    bcc +
    inc g_enemy_x_hi + 0
+

    ; Pick horizontal position Y in [56..196]
    jsr starfield_rand
    and #$7f                    ; 0..127
    clc
    adc #56                     ; 56..183
    sta s_spawn_y_temp
    jsr starfield_rand
    and #$0f                    ; +0..15 -> 56..198
    clc
    adc s_spawn_y_temp
    cmp #196
    bcc +
    lda #196
+   sta s_spawn_y_temp

    ; Anti-telefrag guard: if |new_Y - g_player_y| < 48, shift to opposite flank
    sec
    sbc g_player_y
    bpl +
    eor #$ff
    clc
    adc #1
+   cmp #48
    bcs @dread_y_ok
    lda s_spawn_y_temp
    cmp #126
    bcc +
    sec
    sbc #68                     ; 126..196 -> 58..128
    bcs @dread_y_store
+   clc
    adc #68                     ; 56..125 -> 124..193
@dread_y_store:
    sta s_spawn_y_temp
@dread_y_ok:
    lda s_spawn_y_temp
    sta g_enemy_y + 0
    sta g_enemy_base_y + 0

    ; Pick random post-warp strafe direction
    jsr starfield_rand
    and #$01
    sta g_enemy_dir_x + 0

    ; Enter Phase 3: Warp-In Telegraph at new destination
    lda #3
    sta g_enemy_phase + 0
    lda #12                     ; Snappy 12-frame warp-in telegraph
    sta g_enemy_roam_timer + 0
    lda #$02
    sta g_boss_warp_flags
    lda #SFX_WARP
    jsr sound_play_sfx
    jmp @next_enemy_upd

@dread_warp_in:
    ; Flicker visible/hidden every 2 frames while intangible
    lda g_enemy_roam_timer + 0
    and #$02
    beq +
    lda #$03                    ; Hidden + Intangible
    bne ++
+   lda #$02                    ; Visible + Intangible
++  sta g_boss_warp_flags

    dec g_enemy_roam_timer + 0
    beq @dread_finish_warp_in
    jmp @next_enemy_upd

@dread_finish_warp_in:
    ; Lock in solid and IMMEDIATELY fire an aimed 3-shot upon materializing!
    lda #0
    sta g_enemy_phase + 0
    sta g_boss_warp_flags
    sta g_boss_hit_streak
    jsr enemies_check_player_proximity
    bcs +
    jsr enemies_fire_aimed_bullet
+   lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcc @dread_enrage_hover
!ifdef NTSC_BUILD {
    lda #90                     ; ~1.5s hover before next warp @ 60 Hz NTSC
    sta g_enemy_roam_timer + 0
    lda #40                     ; Normal follow-up shot cadence @ 60 Hz NTSC
} else {
    lda #75                     ; ~1.5s hover before next warp @ 50 Hz PAL
    sta g_enemy_roam_timer + 0
    lda #34                     ; Normal follow-up shot cadence @ 50 Hz PAL
}
    sta g_enemy_reload_timer + 0
    jmp @next_enemy_upd
@dread_enrage_hover:
!ifdef NTSC_BUILD {
    lda #78                     ; ~1.3s enraged hover @ 60 Hz NTSC
    sta g_enemy_roam_timer + 0
    lda #26                     ; Enraged follow-up volley (~0.43s) @ 60 Hz NTSC
} else {
    lda #65                     ; ~1.3s enraged hover @ 50 Hz PAL
    sta g_enemy_roam_timer + 0
    lda #22                     ; Enraged follow-up volley (~0.44s) @ 50 Hz PAL
}
    sta g_enemy_reload_timer + 0
    jmp @next_enemy_upd

; ==============================================================================
; Boss #4: The All-Seeing Eye (4-Sprite Pyramid Boss)
; 5-Phase Dive-Ram State Machine (g_enemy_phase + 0):
;   0 = Top-Third Horizontal Roam (X = 260, Y = 52..199, fires 3-shots)
;   1 = Align Vertically with Player Ship (tracks player Y at 3 px/frame)
;   2 = 1-Second Lock-On Hold (50 PAL / 60 NTSC frames, flashing telegraph)
;   3 = Plummet Down to Very Bottom (X -> 24 at 6-7 px/frame, tries to ram player)
;   4 = Bottom Impact Pause & Ascend Back to Top Third (X -> 260 at 3 px/frame)
; ==============================================================================
@move_all_seeing_eye:
    lda g_enemy_phase + 0
    beq @ase_roam
    cmp #1
    bne +
    jmp @ase_align
+   cmp #2
    bne +
    jmp @ase_lockon
+   cmp #3
    bne +
    jmp @ase_plummet
+   jmp @ase_rise

@ase_roam:
    ; Chaotic top-third wandering (X = 228..278, Y = 52..199)
    ; Frequently picks new random signed (Vx, Vy) vectors via g_enemy_curve_timer + 0
    dec g_enemy_curve_timer + 0
    bne @ase_wander_move

    ; Pick new random Vx (-2, -1, 1, 2) for vertical bob inside top third
    jsr starfield_rand
    and #$03
    tay
    lda death_vel_tab, y
    sta g_enemy_dir_x + 0

    ; Pick new random Vy (-2, -1, 1, 2; or -2, -2, 2, 2 when enraged)
    jsr starfield_rand
    and #$03
    tay
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcc @ase_pick_vy_enrage
    lda death_vel_tab, y
    jmp @ase_store_vy
@ase_pick_vy_enrage:
    lda death_enrage_vel_tab, y
@ase_store_vy:
    sta g_enemy_pattern + 0

    ; Short chaotic shift interval: 14..29 frames (~0.3..0.6s)
    jsr starfield_rand
    and #$0f
    clc
    adc #14
    sta g_enemy_curve_timer + 0

@ase_wander_move:
    ; 1. Apply signed Vx within top third (X = 228..278)
    lda g_enemy_dir_x + 0
    beq @ase_wander_y
    bpl @ase_wander_x_pos

@ase_wander_x_neg:
    eor #$ff
    clc
    adc #1
    sta s_spawn_y_temp          ; |Vx|
    lda g_enemy_x_lo + 0
    sec
    sbc s_spawn_y_temp
    sta g_enemy_x_lo + 0
    bcs +
    dec g_enemy_x_hi + 0
+   lda g_enemy_x_hi + 0
    bne @ase_wander_y           ; X >= 256 -> safely above 228
    lda g_enemy_x_lo + 0
    cmp #228
    bcs @ase_wander_y
    lda #228                    ; Bottom of top-third zone: clamp & bounce
    sta g_enemy_x_lo + 0
    lda g_enemy_dir_x + 0
    eor #$ff
    clc
    adc #1
    sta g_enemy_dir_x + 0
    jmp @ase_wander_y

@ase_wander_x_pos:
    lda g_enemy_x_lo + 0
    clc
    adc g_enemy_dir_x + 0
    sta g_enemy_x_lo + 0
    bcc +
    inc g_enemy_x_hi + 0
+   lda g_enemy_x_hi + 0
    beq @ase_wander_y           ; X < 256 -> safely below 278
    lda g_enemy_x_lo + 0
    cmp #22                     ; 256 + 22 = 278 (top edge of playfield)
    bcc @ase_wander_y
    lda #22
    sta g_enemy_x_lo + 0
    lda g_enemy_dir_x + 0
    eor #$ff
    clc
    adc #1
    sta g_enemy_dir_x + 0

@ase_wander_y:
    ; 2. Apply signed Vy within horizontal bounds (Y = 52..199)
    lda g_enemy_pattern + 0
    beq @ase_roam_tick
    bpl @ase_wander_y_pos

@ase_wander_y_neg:
    eor #$ff
    clc
    adc #1
    sta s_spawn_y_temp          ; |Vy|
    lda g_enemy_y + 0
    sec
    sbc s_spawn_y_temp
    cmp #52
    bcs @ase_roam_store_y
    lda #52
    sta g_enemy_y + 0
    lda g_enemy_pattern + 0
    eor #$ff
    clc
    adc #1
    sta g_enemy_pattern + 0
    jmp @ase_roam_tick

@ase_wander_y_pos:
    lda g_enemy_y + 0
    clc
    adc g_enemy_pattern + 0
    cmp #199
    bcc @ase_roam_store_y
    lda #199
    sta g_enemy_y + 0
    lda g_enemy_pattern + 0
    eor #$ff
    clc
    adc #1
    sta g_enemy_pattern + 0
    jmp @ase_roam_tick

@ase_roam_store_y:
    sta g_enemy_y + 0

@ase_roam_tick:
    dec g_enemy_roam_timer + 0
    beq @ase_start_align
    jmp @check_shooting

@ase_start_align:
    lda #0
    sta g_boss_hit_streak       ; Reset reactive ram hit counter
    lda #1
    sta g_enemy_phase + 0       ; Enter Phase 1: Align with player
    lda #65                     ; Safety timeout (~1.3s) in case player sprints nonstop
    sta g_enemy_roam_timer + 0
    jmp @next_enemy_upd

@ase_align:
    ; Compute target Y that centers the 42px-wide Eye directly over the player ship
    lda g_player_y
    ldy g_player_phase
    cpy #4
    bcs @ase_clamp_target       ; Phase 4/5 ship is 42px wide -> same Y aligns centers
    sec
    sbc #10                     ; Phase 1..3 ship is 21px wide -> Y - 10 aligns centers
@ase_clamp_target:
    cmp #52
    bcs +
    lda #52
+   cmp #199
    bcc +
    lda #199
+   sta s_patrol_limit          ; s_patrol_limit = target Y (52..199)

    ; Steer g_enemy_y + 0 toward s_patrol_limit at 4 px/frame
    lda g_enemy_y + 0
    cmp s_patrol_limit
    beq @ase_enter_lockon
    bcs @ase_align_left

@ase_align_right:
    ; Current Y < target Y: advance right (+4), snap if reached
    clc
    adc #4
    cmp s_patrol_limit
    bcc @ase_align_store_y
    lda s_patrol_limit
    sta g_enemy_y + 0
    jmp @ase_enter_lockon

@ase_align_left:
    ; Current Y > target Y: advance left (-4), snap if reached
    sec
    sbc #4
    cmp s_patrol_limit
    beq @ase_align_snap_left
    bcs @ase_align_store_y
@ase_align_snap_left:
    lda s_patrol_limit
    sta g_enemy_y + 0
    jmp @ase_enter_lockon

@ase_align_store_y:
    sta g_enemy_y + 0
    dec g_enemy_roam_timer + 0
    beq @ase_enter_lockon
    jmp @next_enemy_upd

@ase_enter_lockon:
    ; Aligned with player! Hold position for exactly 0.5 seconds before plummeting
    lda #2
    sta g_enemy_phase + 0       ; Enter Phase 2: 0.5-second Lock-On Hold
!ifdef NTSC_BUILD {
    lda #30                     ; 30 frames = 0.5s @ 60 Hz NTSC
} else {
    lda #25                     ; 25 frames = 0.5s @ 50 Hz PAL
}
    sta g_enemy_roam_timer + 0
    lda #SFX_LOW_ENERGY
    jsr sound_play_sfx
    jmp @next_enemy_upd

@ase_lockon:
    ; Stay completely still for 0.5 seconds, pulsing a final chirp right before the drop
    dec g_enemy_roam_timer + 0
    beq @ase_enter_plummet
    lda g_enemy_roam_timer + 0
    cmp #10
    bne @ase_lock_wait
    lda #SFX_LOW_ENERGY
    jsr sound_play_sfx
@ase_lock_wait:
    jmp @next_enemy_upd

@ase_enter_plummet:
    lda #3
    sta g_enemy_phase + 0       ; Enter Phase 3: High-Speed Ram Plummet!
    ; Fire an aimed 3-shot from the top as it launches the plummet!
    jsr enemies_check_player_proximity
    bcs @ase_plummet_sfx_only
    jsr enemies_fire_aimed_bullet
    jmp @next_enemy_upd
@ase_plummet_sfx_only:
    lda #SFX_ENEMY_SHOT
    jsr sound_play_sfx
    jmp @next_enemy_upd

@ase_plummet:
    ; Dive straight down (-X) to the very bottom of the screen (X = 24)
    lda #9                      ; 9 px/frame high-speed plummet (~0.52s top-to-bottom)
    ldy g_enemy_hp + 0
    cpy g_boss_enrage_thresh
    bcs +
    lda #11                     ; 11 px/frame when enraged (~0.42s top-to-bottom!)
+   sta s_spawn_y_temp
    lda g_enemy_x_lo + 0
    sec
    sbc s_spawn_y_temp
    sta g_enemy_x_lo + 0
    bcs +
    dec g_enemy_x_hi + 0
+   lda g_enemy_x_hi + 0
    bmi @ase_hit_bottom         ; Safety clamp on negative underflow
    bne @ase_plummet_cont       ; Still X >= 256
    lda g_enemy_x_lo + 0
    cmp #SPRITE_MIN_X + 1       ; Reached very bottom (X <= 24)?
    bcs @ase_plummet_cont

@ase_hit_bottom:
    lda #SPRITE_MIN_X           ; Clamp flush to very bottom edge (X = 24)
    sta g_enemy_x_lo + 0
    lda #0
    sta g_enemy_x_hi + 0
    lda #4
    sta g_enemy_phase + 0       ; Enter Phase 4: Brief bottom pause & Fast Retreating Rise
    lda #4                      ; Crisp 4-frame bottom impact pause
    sta g_enemy_roam_timer + 0
    lda #16                     ; Fire a retreating aimed 3-shot mid-ascent!
    sta g_enemy_reload_timer + 0
@ase_plummet_cont:
    jmp @next_enemy_upd

@ase_rise:
    ; Brief bottom impact pause before rising back to top third
    lda g_enemy_roam_timer + 0
    beq @ase_do_rise
    dec g_enemy_roam_timer + 0
    jmp @next_enemy_upd

@ase_do_rise:
    ; Ascend swiftly (+5 px/frame) back to top third (X = 260 = 256 + 4) while shooting!
    lda g_enemy_x_lo + 0
    clc
    adc #5
    sta g_enemy_x_lo + 0
    bcc +
    inc g_enemy_x_hi + 0
+   lda g_enemy_x_hi + 0
    beq @ase_rise_shoot         ; Still X < 256 -> shoot while retreating!
    lda g_enemy_x_lo + 0
    cmp #4                      ; Reached X >= 260?
    bcc @ase_rise_shoot

    ; Back in top third! Resume chaotic wandering with fresh dive interval
    lda #4
    sta g_enemy_x_lo + 0
    lda #1
    sta g_enemy_x_hi + 0
    lda #0
    sta g_enemy_phase + 0
    sta g_boss_hit_streak       ; Fresh 2-hit reactive ram counter for next roam cycle
    lda #1
    sta g_enemy_curve_timer + 0 ; Immediately roll fresh random (Vx, Vy) next frame!
    ; Arm next interval before align & plummet (much tighter when enraged!)
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcc @ase_enrage_roam_tmr
    jsr starfield_rand
    and #$1f                    ; +0..31 frames jitter
    clc
!ifdef NTSC_BUILD {
    adc #114                    ; 114..145 frames (~1.9..2.4s @ 60 Hz NTSC)
} else {
    adc #95                     ; 95..126 frames (~1.9..2.5s @ 50 Hz PAL)
}
    bne @ase_set_roam_tmr
@ase_enrage_roam_tmr:
    jsr starfield_rand
    and #$1f                    ; +0..31 frames jitter
    clc
!ifdef NTSC_BUILD {
    adc #60                     ; 60..91 frames (~1.0..1.5s enraged @ 60 Hz NTSC)
} else {
    adc #50                     ; 50..81 frames (~1.0..1.6s enraged @ 50 Hz PAL)
}
@ase_set_roam_tmr:
    sta g_enemy_roam_timer + 0
    lda #22                     ; Resume aimed 3-shots shortly after reaching top
    sta g_enemy_reload_timer + 0
    jmp @next_enemy_upd

@ase_rise_shoot:
    jmp @check_shooting

; ------------------------------------------------------------------------------
; Archetype 9: Saturn (Gravitational Anomaly Hazard)
; Wanders in a straight vertical or slightly tilted trajectory, never shoots,
; cycles energy colors, and pulls player, enemies, and bonuses toward itself.
; ------------------------------------------------------------------------------
@move_saturn:
    ; 1. Steady top-to-bottom drift (-1 X per frame)
    lda g_enemy_x_lo, x
    sec
    sbc #1
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; Despawn cleanly once Saturn exits bottom edge (X < 4)
    lda g_enemy_x_hi, x
    bne @saturn_tilt
    lda g_enemy_x_lo, x
    cmp #4
    bcs @saturn_tilt
    lda #0
    sta g_enemy_active, x
    jmp @next_enemy_upd

@saturn_tilt:
    ; 2. Optional slight horizontal tilt (g_enemy_dir_x: 0=vertical, 1/2=1px/3f, 3/4=1px/2f)
    lda g_enemy_dir_x, x
    beq @saturn_do_gravity
    inc g_enemy_phase, x
    cmp #3
    bcs @saturn_tilt_fast
    ; Slow tilt (1=left, 2=right): step every 3 frames
    lda g_enemy_phase, x
    cmp #3
    bcc @saturn_do_gravity
    lda #0
    sta g_enemy_phase, x
    lda g_enemy_dir_x, x
    cmp #1
    beq @saturn_step_left
    bne @saturn_step_right
@saturn_tilt_fast:
    ; Mild tilt (3=left, 4=right): step every 2 frames
    lda g_enemy_phase, x
    and #$01
    bne @saturn_do_gravity
    lda g_enemy_dir_x, x
    cmp #3
    beq @saturn_step_left
@saturn_step_right:
    inc g_enemy_y, x
    lda g_enemy_y, x
    cmp #250
    bcc @saturn_do_gravity
    lda #0
    sta g_enemy_active, x
    jmp @next_enemy_upd
@saturn_step_left:
    dec g_enemy_y, x
    lda g_enemy_y, x
    cmp #10                     ; Allow 42px-wide Saturn to glide cleanly off left edge
    bcs @saturn_do_gravity
    lda #0
    sta g_enemy_active, x
    jmp @next_enemy_upd

@saturn_do_gravity:
    ; 3. Pull player ship, other regular enemies, and active bonuses toward Saturn!
    jsr saturn_apply_gravity
    ; Saturn NEVER shoots — skip @check_shooting
    jmp @next_enemy_upd

@move_invader:
    jsr invader_update
    jmp @next_enemy_upd

@check_shooting:
    ; Anti-Corner-Camping detection:
    ; If player is camping in either top corner, accelerate enemy reload
    lda g_player_x + 1
    beq @normal_shooting_range
    lda g_player_x + 0
    cmp #4                      ; player_x >= 260
    bcc @normal_shooting_range
    lda g_player_y
    cmp #76                     ; top-left corner?
    bcc @corner_camper
    cmp #210                    ; top-right corner?
    bcs @corner_camper
    jmp @normal_shooting_range

@corner_camper:
    ; Camper detected in top corner! Accelerate reload countdown
    lda g_enemy_reload_timer, x
    cmp #8
    bcc @normal_shooting_range
    dec g_enemy_reload_timer, x ; Extra countdown tick

@normal_shooting_range:
    ; Check if enemy is within firing range: 50 <= X <= 325
    lda g_enemy_x_hi, x
    beq @check_left_x
    lda g_enemy_x_lo, x
    cmp #69                     ; 256 + 69 = 325
    bcs @skip_fire_next
    jmp @can_fire
@check_left_x:
    lda g_enemy_x_lo, x
    cmp #50
    bcc @skip_fire_next

@can_fire:
    dec g_enemy_reload_timer, x
    beq @check_clutch_fire
@skip_fire_next:
    jmp @next_enemy_upd

@check_clutch_fire:

    ; 1 HP Clutch Relief: dial back bullet frequency when player is in clutch state
    lda g_clutch_timer_lo
    ora g_clutch_timer_hi
    beq @rearm_and_fire

    ; Clutch active:
    ; 1. If any enemy bullet is already flying, suppress fire (max 1 bullet on screen)
    lda g_bullet_active + 0
    ora g_bullet_active + 1
    ora g_bullet_active + 2
    ora g_bullet_active + 3
    bne @clutch_suppress_shot

    ; 2. 75% random skip even if no bullets are active
    jsr starfield_rand
    and #$03
    bne @clutch_suppress_shot
    jmp @rearm_and_fire

@clutch_suppress_shot:
    lda #30
    sta g_enemy_reload_timer, x
    jmp @next_enemy_upd

@rearm_and_fire:
    ; Dedicated faster reload cadence for 4-sprite meta-bosses (accelerates when enraged <= 50% HP)
    cpx #0
    bne @rearm_standard
    lda g_boss_meta_type
    beq @rearm_standard
    txa
    pha
    jsr starfield_rand
    and #$0f                    ; 0..15 frames jitter
    sta s_reload_temp
    lda g_enemy_hp + 0
    cmp g_boss_enrage_thresh
    bcc @boss_enrage_reload
!ifdef NTSC_BUILD {
    lda #38                     ; 38..53 frames (~0.63..0.88s @ 60 Hz NTSC)
} else {
    lda #32                     ; 32..47 frames (~0.64..0.94s @ 50 Hz PAL)
}
    bne @boss_store_reload
@boss_enrage_reload:
!ifdef NTSC_BUILD {
    lda #31                     ; 31..46 frames (~0.52..0.77s enraged @ 60 Hz NTSC)
} else {
    lda #26                     ; 26..41 frames (~0.52..0.82s enraged @ 50 Hz PAL)
}
@boss_store_reload:
    clc
    adc s_reload_temp
    sta s_reload_temp
    jmp @rearm_done

@rearm_standard:
    ; Reload timer reached 0: re-arm
    ldy g_enemy_archetype, x
    txa
    pha
    jsr starfield_rand
    and #$1f
    clc
    adc enemy_table_reload, y
    sta s_reload_temp

    ; Post-Death cadence acceleration (T >= 345s / 5:45)
    lda g_game_time_total_sec + 1
    cmp #>345
    bne ++
    lda g_game_time_total_sec + 0
    cmp #<345
++  bcc @rearm_done
    lda s_reload_temp
    sec
    sbc #6
    cmp #28
    bcs +++
    lda #28
+++ sta s_reload_temp

@rearm_done:
    pla
    tax
    lda s_reload_temp
    sta g_enemy_reload_timer, x

    ; Proximity check: don't shoot if within 60px of player
    jsr enemies_check_player_proximity
    bcs @next_enemy_upd

    ; Fire aimed ballistic bullet
    jsr enemies_fire_aimed_bullet

@next_enemy_upd:
    inx
    cpx #MAX_ENEMIES
    beq +
    jmp @enemy_loop
+

    ; 4. Move & Update All 4 Free-Flying Bullets
    ldx #0
@bullet_loop:
    lda g_bullet_active, x
    bne @bullet_active
    jmp @next_bullet

@bullet_active:
    ; Cycle energy color one per frame (with per-slot offset for shimmering effect)
    txa
    clc
    adc g_energy_cycle_idx
    and #$07
    tay
    lda g_energy_colors, y
    sta g_bullet_color, x

    ; Move X with signed 8-bit velocity (g_bullet_vel_x)
    lda g_bullet_vel_x, x
    bmi @bullet_move_x_neg
@bullet_move_x_pos:
    clc
    adc g_bullet_x_lo, x
    sta g_bullet_x_lo, x
    bcc +
    inc g_bullet_x_hi, x
+   jmp @check_x_bounds

@bullet_move_x_neg:
    ; A is negative (2's complement). Add directly to lo byte.
    clc
    adc g_bullet_x_lo, x
    sta g_bullet_x_lo, x
    bcs @check_x_bounds
    dec g_bullet_x_hi, x

@check_x_bounds:
    ; Despawn check: X < 16 or X >= 344 ($0158) or negative underflow
    lda g_bullet_x_hi, x
    bmi @despawn_b              ; Negative X -> despawn
    beq @check_x_lo_min         ; If X_hi == 0, check X < 16
    cmp #1
    bne @despawn_b              ; If X_hi > 1, despawn (> 511)
    ; X_hi == 1: check if X >= 344 (1 * 256 + 88 = 344)
    lda g_bullet_x_lo, x
    cmp #88
    bcs @despawn_b
    jmp @bullet_move_y

@check_x_lo_min:
    lda g_bullet_x_lo, x
    cmp #16
    bcc @despawn_b

@bullet_move_y:
    ; Move Y horizontally/scanline axis (signed velocity)
    lda g_bullet_y, x
    clc
    adc g_bullet_vel_y, x
    sta g_bullet_y, x

    ; Despawn check: Y < 48 or Y > 246
    cmp #48
    bcc @despawn_b
    cmp #247
    bcc @next_bullet
@despawn_b:
    lda #0
    sta g_bullet_active, x

@next_bullet:
    inx
    cpx #MAX_ENEMY_BULLETS
    bne @bullet_loop
    rts

; ==============================================================================
; Subroutine: enemies_check_player_proximity
; Purpose: Determines if enemy slot X is too close to the player to shoot.
; Returns: Carry = 1 if too close (<= ENEMY_SHOOT_MIN_DIST = 60px) -> do not shoot
;          Carry = 0 if far enough (> ENEMY_SHOOT_MIN_DIST) -> can shoot
; Preserves: X register
; ==============================================================================
ENEMY_SHOOT_MIN_DIST = 60       ; Minimum distance in pixels required to fire

enemies_check_player_proximity:
    ; Check if player is alive; if dead, suppress fire
    lda g_player_alive
    beq @too_close

    ; 1. Calculate 16-bit Delta X = |enemy_x - player_x|
    lda g_enemy_x_lo, x
    sec
    sbc g_player_x + 0
    sta s_prox_dx_lo
    lda g_enemy_x_hi, x
    sbc g_player_x + 1
    sta s_prox_dx_hi
    bpl +

    ; Negative difference: invert to get absolute value
    lda #0
    sec
    sbc s_prox_dx_lo
    sta s_prox_dx_lo
    lda #0
    sbc s_prox_dx_hi
    sta s_prox_dx_hi
+
    ; If high byte > 0, Delta X >= 256 > 60 -> far enough
    lda s_prox_dx_hi
    bne @far_enough

    ; If Delta X > ENEMY_SHOOT_MIN_DIST, far enough
    lda s_prox_dx_lo
    cmp #ENEMY_SHOOT_MIN_DIST + 1
    bcs @far_enough

    ; 2. Calculate 8-bit Delta Y = |enemy_y - player_y|
    lda g_enemy_y, x
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    clc
    adc #10                     ; Center of 42px-tall Big Skull relative to 21px sprite
+   sec
    sbc g_player_y
    bpl +
    eor #$ff
    clc
    adc #1
+
    ; If Delta Y > ENEMY_SHOOT_MIN_DIST, far enough
    cmp #ENEMY_SHOOT_MIN_DIST + 1
    bcs @far_enough

    ; 3. Octagonal distance = max(dx, dy) + min(dx, dy) / 2
    cmp s_prox_dx_lo
    bcs @dy_larger

    ; Delta X is larger
    lsr                         ; dy / 2
    clc
    adc s_prox_dx_lo            ; dx + dy / 2
    jmp @check_dist

@dy_larger:
    ; Delta Y is larger
    sta s_prox_temp             ; save dy
    lda s_prox_dx_lo            ; dx
    lsr                         ; dx / 2
    clc
    adc s_prox_temp             ; dy + dx / 2

@check_dist:
    cmp #ENEMY_SHOOT_MIN_DIST + 1
    bcs @far_enough

@too_close:
    sec                         ; Carry = 1 (too close, <= 60px)
    rts

@far_enough:
    clc                         ; Carry = 0 (far enough, > 60px)
    rts

; ==============================================================================
; Subroutine: enemies_fire_aimed_bullet
; Purpose: Spawns an aimed bullet from enemy slot X directed at player position.
; ==============================================================================
enemies_fire_aimed_bullet:
    stx s_enemy_slot_temp

    ; Meta-bosses use 4 hardware sprites: allow up to 2 simultaneous active 3-shots
    ; (Player 0 + Player Shot 1 + 4 Boss + 2 Boss Shots = 8 hardware sprites!)
    cpx #0
    bne @find_bullet_slot
    lda g_boss_meta_type
    beq @find_bullet_slot
    lda #0
    ldy #MAX_ENEMY_BULLETS - 1
-   ldx g_bullet_active, y
    beq +
    clc
    adc #1
+   dey
    bpl -
    ldx s_enemy_slot_temp       ; Restore X = 0
    cmp #2
    bcc @find_bullet_slot
    rts

@find_bullet_slot:
    ; Find free bullet slot (0..3)
    ldy #0
-   lda g_bullet_active, y
    beq @bullet_slot_found
    iny
    cpy #MAX_ENEMY_BULLETS
    bne -
    ldx s_enemy_slot_temp
    rts                         ; All 4 slots busy

@bullet_slot_found:
    lda #1
    sta g_bullet_active, y

    ; Spawn position: nose of enemy ship
    lda g_enemy_x_lo, x
    sec
    sbc #6
    sta g_bullet_x_lo, y
    lda g_enemy_x_hi, x
    sbc #0
    sta g_bullet_x_hi, y

    sty s_shot_slot_temp
    lda g_enemy_y, x
    clc
    adc #8                      ; Centered vertically on 21px sprite
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
    clc
    adc #2                      ; +10 total: centers 21px 3-shot on 42px Big Skull mouth
+   ldy s_shot_slot_temp
    sta g_bullet_y, y

    ; Speed & Type from archetype tables
    ; Save shot speed & type
    ldy g_enemy_archetype, x
    lda enemy_table_shot_type, y
    tax                         ; X = shot type
    lda enemy_table_shot_speed, y
    sta s_shot_speed_temp       ; Shot speed S (3 or 4)
    ldy s_shot_slot_temp        ; Y = bullet slot
    txa
    sta g_bullet_type, y

    ; Cycling energy color
    ldx g_energy_cycle_idx
    lda g_energy_colors, x
    sta g_bullet_color, y

    ; --------------------------------------------------------------------------
    ; Full 2D Aim Vector Calculation: Delta X & Delta Y towards Player
    ; --------------------------------------------------------------------------
    ; 1. Calculate 16-bit Delta X = g_player_x - g_bullet_x
    lda g_player_x + 0
    sec
    sbc g_bullet_x_lo, y
    sta s_aim_dx_lo
    lda g_player_x + 1
    sbc g_bullet_x_hi, y
    sta s_aim_dx_hi

    ; Determine sign of Delta X: 1 = positive (player at higher X), 0 = negative
    lda s_aim_dx_hi
    bmi @aim_x_neg
    lda #1
    sta s_aim_sign_x
    ; Absolute value of Delta X: clamp to 255
    lda s_aim_dx_hi
    bne @aim_x_clamp_pos
    lda s_aim_dx_lo
    sta s_aim_adx
    jmp @aim_calc_dy
@aim_x_clamp_pos:
    lda #255
    sta s_aim_adx
    jmp @aim_calc_dy

@aim_x_neg:
    lda #0
    sta s_aim_sign_x
    ; Invert 16-bit negative delta to get absolute value
    lda #0
    sec
    sbc s_aim_dx_lo
    sta s_aim_dx_lo
    lda #0
    sbc s_aim_dx_hi
    sta s_aim_dx_hi
    bne @aim_x_clamp_neg
    lda s_aim_dx_lo
    sta s_aim_adx
    jmp @aim_calc_dy
@aim_x_clamp_neg:
    lda #255
    sta s_aim_adx

@aim_calc_dy:
    ; 2. Calculate 8-bit Delta Y = g_player_y - g_bullet_y
    lda g_player_y
    sec
    sbc g_bullet_y, y
    bpl @aim_y_pos
    ; Negative: player is towards lower Y
    eor #$ff
    clc
    adc #1
    sta s_aim_ady
    lda #0
    sta s_aim_sign_y
    jmp @aim_determine_ratio

@aim_y_pos:
    sta s_aim_ady
    lda #1
    sta s_aim_sign_y

@aim_determine_ratio:
    ; Compare |Delta X| (adx) vs |Delta Y| (ady)
    ; Ratio threshold: ady * 2
    lda s_aim_ady
    asl                         ; ady * 2
    bcs @aim_y_dominant         ; Overflow -> ady is definitely dominant
    cmp s_aim_adx
    bcc @aim_x_dominant         ; adx > 2 * ady -> primary X axis
    ; Check if ady > 2 * adx
    lda s_aim_adx
    asl                         ; adx * 2
    bcs @aim_diagonal           ; If adx overflows, adx is large -> diagonal
    cmp s_aim_ady
    bcc @aim_y_dominant         ; ady > 2 * adx -> primary Y axis

@aim_diagonal:
    ; Mostly 45-degree diagonal: S=2 -> (1, 1), S=3 -> (2, 2), S=4 -> (3, 3)
    lda s_shot_speed_temp
    cmp #4
    bcs @diag_speed4
    cmp #3
    bcs @diag_speed3
    ; S <= 2
    lda #1
    sta s_aim_vx_mag
    sta s_aim_vy_mag
    jmp @apply_signs
@diag_speed3:
    lda #2
    sta s_aim_vx_mag
    sta s_aim_vy_mag
    jmp @apply_signs
@diag_speed4:
    lda #3
    sta s_aim_vx_mag
    sta s_aim_vy_mag
    jmp @apply_signs

@aim_x_dominant:
    ; Delta X dominates: S=3 -> (3, 1), S=4 -> (4, 1)
    lda s_shot_speed_temp
    sta s_aim_vx_mag
    lda s_aim_ady
    cmp #12
    bcc +
    lda #1
    sta s_aim_vy_mag
    jmp @apply_signs
+   lda #0
    sta s_aim_vy_mag
    jmp @apply_signs

@aim_y_dominant:
    ; Delta Y dominates: S=3 -> (1, 3), S=4 -> (1, 4)
    lda s_shot_speed_temp
    sta s_aim_vy_mag
    lda s_aim_adx
    cmp #12
    bcc +
    lda #1
    sta s_aim_vx_mag
    jmp @apply_signs
+   lda #0
    sta s_aim_vx_mag

@apply_signs:
    ldy s_shot_slot_temp
    ; Apply sign to Vx
    lda s_aim_vx_mag
    ldx s_aim_sign_x
    bne +
    ; Negative Vx: invert
    eor #$ff
    clc
    adc #1
+   sta g_bullet_vel_x, y

    ; Apply sign to Vy
    lda s_aim_vy_mag
    ldx s_aim_sign_y
    bne +
    ; Negative Vy: invert
    eor #$ff
    clc
    adc #1
+   sta g_bullet_vel_y, y

    ; Trigger enemy shot sound effect
    lda #SFX_ENEMY_SHOT
    jsr sound_play_sfx

    ldx s_enemy_slot_temp
    rts

; ==============================================================================
; Subroutine: enemies_render
; Purpose: Exports active entities to virtual sprites, sorts them by Y,
;          loads the first batch into Hardware Sprites 2..7, and primes IRQs.
; Called every frame during VBLANK before scanline 50.
; ==============================================================================
enemies_render:
    jsr multiplexer_export
    jsr multiplexer_sort
    jsr multiplexer_prime
    rts

; ==============================================================================
; Subroutine: multiplexer_export
; Purpose: Packages active enemies (0..11) and bullets (0..3) into v_spr_* (0..15).
; ==============================================================================
multiplexer_export:
    ; 1. Export 12 Enemy Ships (Virtual 0..11)
    ldx #0
@export_enemies:
    lda g_enemy_active, x
    sta v_spr_active, x
    beq @next_enemy_exp

    lda g_enemy_x_lo, x
    sta v_spr_x_lo, x
    lda g_enemy_x_hi, x
    sta v_spr_x_hi, x
    lda g_enemy_y, x
    sta v_spr_y, x
    lda g_enemy_type, x
    sta v_spr_ptr, x
    lda g_enemy_color, x
    sta v_spr_color, x
    lda #0
    sta v_spr_exp_x, x
    ldy g_enemy_exploding, x
    bne @exp_enemy_hires        ; Explosion -> Hi-res monochrome, unscaled
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_SATURN
    bne @exp_chk_invader
    ; Saturn: Multicolor + 2x X & Y expanded (48x42 cosmic planet!)
    lda #1
    sta v_spr_exp_x, x
    bne @exp_enemy_store_mc
@exp_chk_invader:
    cmp #ARCHETYPE_INVADER
    bne @exp_enemy_mc
    ; Space Invader: Hi-res monochrome + 2x X & Y expanded
    lda #1
    sta v_spr_exp_x, x
@exp_enemy_hires:
    lda #0
    beq @exp_enemy_store_mc
@exp_enemy_mc:
    lda #1
@exp_enemy_store_mc:
    sta v_spr_mc, x

@next_enemy_exp:
    inx
    cpx #MAX_ENEMIES
    bne @export_enemies

    ; 1b. If a 4-sprite meta-boss is active and alive in Slot 0, expand to 4 sprites (v_spr 0..3)
    lda g_boss_meta_type
    beq @skip_big_skull_exp
    lda g_enemy_active + 0
    beq @skip_big_skull_exp
    lda g_enemy_exploding + 0
    beq @check_boss_warp_vis
@skip_big_skull_exp:
    jmp @export_bullets_start

@check_boss_warp_vis:
    ; If Dreadnought is hidden during warp flicker or subspace, suppress all 4 sprites
    lda g_boss_warp_flags
    and #$01
    beq @do_big_skull_exp
    lda #0
    sta v_spr_active + 0
    sta v_spr_active + 1
    sta v_spr_active + 2
    sta v_spr_active + 3
    jmp @export_bullets_start

@do_big_skull_exp:

    ; Compute right column X2 = X + 24 and bottom row Y2 = Y + 21
    lda g_enemy_x_lo + 0
    clc
    adc #24
    sta s_boss_x2_lo
    lda g_enemy_x_hi + 0
    adc #0
    sta s_boss_x2_hi

    lda g_enemy_y + 0
    clc
    adc #21
    sta s_boss_y2

    ; Enable & set multicolor (unexpanded) for all 4 boss quadrants (v_spr 0..3)
    lda #0
    sta v_spr_exp_x + 0
    sta v_spr_exp_x + 1
    sta v_spr_exp_x + 2
    sta v_spr_exp_x + 3
    lda #1
    sta v_spr_active + 0
    sta v_spr_active + 1
    sta v_spr_active + 2
    sta v_spr_active + 3
    sta v_spr_mc + 0
    sta v_spr_mc + 1
    sta v_spr_mc + 2
    sta v_spr_mc + 3

    lda g_enemy_color + 0
    sta v_spr_color + 0
    sta v_spr_color + 1
    sta v_spr_color + 2
    sta v_spr_color + 3

    ; Left column X (TL=0, BL=2)
    lda g_enemy_x_lo + 0
    sta v_spr_x_lo + 0
    sta v_spr_x_lo + 2
    lda g_enemy_x_hi + 0
    sta v_spr_x_hi + 0
    sta v_spr_x_hi + 2

    ; Right column X+24 (TR=1, BR=3)
    lda s_boss_x2_lo
    sta v_spr_x_lo + 1
    sta v_spr_x_lo + 3
    lda s_boss_x2_hi
    sta v_spr_x_hi + 1
    sta v_spr_x_hi + 3

    ; Top row Y (TL=0, TR=1) & Bottom row Y+21 (BL=2, BR=3)
    lda g_enemy_y + 0
    sta v_spr_y + 0
    sta v_spr_y + 1
    lda s_boss_y2
    sta v_spr_y + 2
    sta v_spr_y + 3

    ; Assign the 4 meta-sprite block pointers (TL, TR, BL, BR are contiguous)
    ldy g_boss_meta_type
    lda boss_meta_ptr_table, y
    sta v_spr_ptr + 0
    clc
    adc #1
    sta v_spr_ptr + 1
    adc #1
    sta v_spr_ptr + 2
    adc #1
    sta v_spr_ptr + 3

@export_bullets_start:
    ; 2. Export 4 Enemy Bullets (Virtual 12..15)
    ldx #0
@export_bullets:
    txa
    clc
    adc #MAX_ENEMIES            ; Virtual index 12..15
    tay

    lda g_bullet_active, x
    sta v_spr_active, y
    beq @next_bullet_exp

    lda g_bullet_x_lo, x
    sta v_spr_x_lo, y
    lda g_bullet_x_hi, x
    sta v_spr_x_hi, y
    lda g_bullet_y, x
    sta v_spr_y, y
    lda g_bullet_type, x
    sta v_spr_ptr, y
    lda g_bullet_color, x
    sta v_spr_color, y
    lda #0                      ; Hi-res monochrome
    sta v_spr_mc, y

@next_bullet_exp:
    inx
    cpx #MAX_ENEMY_BULLETS
    bne @export_bullets

    ; 3. Export Active Bonus / Powerup (Virtual Slot 16)
    lda g_powerup_active
    beq @no_bonus
    lda g_powerup_visible
    sta v_spr_active + 16
    beq @check_bonus_spark

    lda g_powerup_x_lo
    sta v_spr_x_lo + 16
    lda g_powerup_x_hi
    sta v_spr_x_hi + 16
    lda g_powerup_y
    sta v_spr_y + 16
    lda g_powerup_exploding
    beq @normal_powerup_sprite

    ; Bonus exploding: animate regular explosion reusing Virtual Slot 16
    lda #SPRITE_PTR_EXPLOSION_1
    ldy g_powerup_exploding
    cpy #8
    bcs +
    lda #SPRITE_PTR_EXPLOSION_2
    cpy #4
    bcs +
    lda #SPRITE_PTR_EXPLOSION_3
+   sta v_spr_ptr + 16
    ldy g_energy_cycle_idx
    lda g_energy_colors, y
    sta v_spr_color + 16
    lda #0                      ; Monochrome Hi-Res for explosion
    sta v_spr_mc + 16
    jmp @check_bonus_spark

@normal_powerup_sprite:
    ldx g_powerup_type          ; 0=P, 1=B, 2=E
    lda powerup_sprite_table, x
    sta v_spr_ptr + 16
    lda s_powerup_current_color
    sta v_spr_color + 16
    lda #1                      ; Multicolor
    sta v_spr_mc + 16
    jmp @check_bonus_spark

@no_bonus:
    sta v_spr_active + 16

@check_bonus_spark:
    ; 4. Export Bonus Hit Spark (Virtual Slot 17)
    lda g_bonus_spark_timer
    beq @no_spark
    lda #1
    sta v_spr_active + 17
    lda g_bonus_spark_x_lo
    sta v_spr_x_lo + 17
    lda g_bonus_spark_x_hi
    sta v_spr_x_hi + 17
    lda g_bonus_spark_y
    sta v_spr_y + 17
    lda #SPRITE_PTR_HIT_SPARK
    sta v_spr_ptr + 17
    lda #COLOR_WHITE
    sta v_spr_color + 17
    lda #0                      ; Monochrome Hi-Res
    sta v_spr_mc + 17
    jmp @check_player_spark

@no_spark:
    lda #0
    sta v_spr_active + 17

@check_player_spark:
    ; 5. Export Player Hit Spark (Virtual Slot 18)
    lda g_player_spark_timer
    beq @no_player_spark
    lda #1
    sta v_spr_active + 18
    lda g_player_spark_x_lo
    sta v_spr_x_lo + 18
    lda g_player_spark_x_hi
    sta v_spr_x_hi + 18
    lda g_player_spark_y
    sta v_spr_y + 18
    lda #SPRITE_PTR_HIT_SPARK
    sta v_spr_ptr + 18
    lda #COLOR_WHITE
    sta v_spr_color + 18
    lda #0                      ; Monochrome Hi-Res
    sta v_spr_mc + 18
    rts

@no_player_spark:
    lda #0
    sta v_spr_active + 18
    rts

; ==============================================================================
; Subroutine: multiplexer_sort
; Purpose: Filters active virtual sprites into g_sort_order and insertion-sorts
;          them ascending by Y coordinate.
; ==============================================================================
multiplexer_sort:
    ; Filter active sprites into g_sort_order
    lda #0
    sta g_sort_count
    ldx #0
@filter_active:
    lda v_spr_active, x
    beq +
    ldy g_sort_count
    txa
    sta g_sort_order, y
    inc g_sort_count
+   inx
    cpx #MAX_VIRTUAL_SPRITES
    bne @filter_active

    ; Insertion sort if g_sort_count >= 2
    lda g_sort_count
    cmp #2
    bcs +
    rts
+
    ldx #1
@sort_outer:
    stx s_sort_i
    lda g_sort_order, x
    sta s_sort_key_idx
    tay
    lda v_spr_y, y
    sta s_sort_key_y

    stx s_sort_j
@sort_inner:
    ldx s_sort_j
    beq @insert_key
    dex
    lda g_sort_order, x
    tay
    lda v_spr_y, y
    cmp s_sort_key_y
    bcc @insert_key
    beq @insert_key

    ; Shift right
    lda g_sort_order, x
    ldx s_sort_j
    sta g_sort_order, x
    dec s_sort_j
    jmp @sort_inner

@insert_key:
    ldx s_sort_j
    lda s_sort_key_idx
    sta g_sort_order, x

    inc s_sort_i
    ldx s_sort_i
    cpx g_sort_count
    bcc @sort_outer

    ; Boss Priority Guarantee:
    ; When a 4-sprite meta-boss is visible and > 6 sprites are active, ensure all
    ; 4 boss quadrants (virtual indices 0..3) sit inside the primary hardware batch
    ; g_sort_order[0..5] so a boss quadrant can NEVER be dropped by a late mux IRQ.
    lda g_sort_count
    cmp #7
    bcc @sort_early_rts
    lda g_boss_meta_type
    beq @sort_early_rts
    lda v_spr_active + 0
    bne @boss_prio_start
@sort_early_rts:
    rts

@boss_prio_start:
    ; Scan overflow entries [6..g_sort_count-1] for any boss quadrant (< 4)
    lda #0
    sta s_active_count          ; Flag: 1 if any swap occurred (needs quick re-sort)
    ldx #6
@boss_prio_scan:
    lda g_sort_order, x
    cmp #4
    bcs @boss_prio_next
    ; Found boss quadrant at overflow index X: swap with highest-index non-boss in [0..5]
    sta s_sort_key_idx
    ldy #5
@boss_find_victim:
    lda g_sort_order, y
    cmp #4
    bcs @boss_do_swap
    dey
    bpl @boss_find_victim
    bmi @boss_prio_next
@boss_do_swap:
    sta g_sort_order, x         ; Move non-boss sprite to overflow index X
    lda s_sort_key_idx
    sta g_sort_order, y         ; Move boss quadrant into primary hardware slot Y
    lda #1
    sta s_active_count
@boss_prio_next:
    inx
    cpx g_sort_count
    bcc @boss_prio_scan

    lda s_active_count
    beq @sort_early_rts

    ; Re-sort primary batch g_sort_order[0..5] ascending by Y
    ldx #1
@resort_p_outer:
    stx s_sort_i
    lda g_sort_order, x
    sta s_sort_key_idx
    tay
    lda v_spr_y, y
    sta s_sort_key_y
    stx s_sort_j
@resort_p_inner:
    ldx s_sort_j
    beq @resort_p_ins
    dex
    lda g_sort_order, x
    tay
    lda v_spr_y, y
    cmp s_sort_key_y
    bcc @resort_p_ins
    beq @resort_p_ins
    lda g_sort_order, x
    ldx s_sort_j
    sta g_sort_order, x
    dec s_sort_j
    jmp @resort_p_inner
@resort_p_ins:
    ldx s_sort_j
    lda s_sort_key_idx
    sta g_sort_order, x
    inc s_sort_i
    ldx s_sort_i
    cpx #6
    bcc @resort_p_outer

    ; Re-sort overflow tail g_sort_order[6..g_sort_count-1] if >= 8 sprites
    lda g_sort_count
    cmp #8
    bcc @sort_done
    ldx #7
@resort_o_outer:
    stx s_sort_i
    lda g_sort_order, x
    sta s_sort_key_idx
    tay
    lda v_spr_y, y
    sta s_sort_key_y
    stx s_sort_j
@resort_o_inner:
    ldx s_sort_j
    cpx #6
    beq @resort_o_ins
    dex
    lda g_sort_order, x
    tay
    lda v_spr_y, y
    cmp s_sort_key_y
    bcc @resort_o_ins
    beq @resort_o_ins
    lda g_sort_order, x
    ldx s_sort_j
    sta g_sort_order, x
    dec s_sort_j
    jmp @resort_o_inner
@resort_o_ins:
    ldx s_sort_j
    lda s_sort_key_idx
    sta g_sort_order, x
    inc s_sort_i
    ldx s_sort_i
    cpx g_sort_count
    bcc @resort_o_outer

@sort_done:
    rts

; ==============================================================================
; Subroutine: multiplexer_prime
; Purpose: Loads first batch (up to 6) into Hardware Sprites 2..7 and primes IRQ.
; ==============================================================================
multiplexer_prime:
    sei                         ; Atomic VIC-II sprite & multiplexer IRQ handoff
    lda g_sort_count
    bne @have_sprites

    ; No active sprites: disable physical Sprites 2..7
    lda VIC_SPR_ENABLE
    and #$03                    ; Preserve Sprites 0 & 1
    sta VIC_SPR_ENABLE
    lda #0
    sta g_multiplexer_active
    cli
    rts

@have_sprites:
    lda g_sort_count
    cmp #6
    bcc +
    lda #6
+   sta s_batch_size

    ; Initialize composite masks (preserving Sprites 0 & 1)
    lda VIC_SPR_MSB
    and #$03
    sta s_msb_mask
    lda VIC_SPR_ENABLE
    and #$03
    sta s_enable_mask
    lda VIC_SPR_MULTICOLOR
    and #$03
    sta s_mc_mask
    lda VIC_SPR_EXP_X
    and #$03
    sta s_exp_x_mask

    ; Load first batch into physical slots 0..batch_size-1
    ldx #0
@load_batch_loop:
    cpx s_batch_size
    bne +
    jmp @disable_remaining
+

    lda g_sort_order, x
    tay
    sty s_prime_virt_temp

    ; Write X lo
    lda s_phys_x_reg, x
    sta s_prime_reg_temp
    ldy s_prime_virt_temp
    lda v_spr_x_lo, y
    ldy s_prime_reg_temp
    sta $d000, y

    ; Write Y
    lda s_phys_y_reg, x
    sta s_prime_reg_temp
    ldy s_prime_virt_temp
    lda v_spr_y, y
    ldy s_prime_reg_temp
    sta $d000, y

    ; Write Pointer
    lda s_phys_ptr_offset, x
    sta s_prime_reg_temp
    ldy s_prime_virt_temp
    lda v_spr_ptr, y
    ldy s_prime_reg_temp
    sta $0700, y

    ; Write Color
    lda s_phys_col_reg, x
    sta s_prime_reg_temp
    ldy s_prime_virt_temp
    lda v_spr_color, y
    ldy s_prime_reg_temp
    sta $d000, y

    ; Update Enable mask
    lda s_phys_mask, x
    ora s_enable_mask
    sta s_enable_mask

    ; Update MSB mask
    ldy s_prime_virt_temp
    lda v_spr_x_hi, y
    beq +
    lda s_phys_mask, x
    ora s_msb_mask
    sta s_msb_mask
+
    ; Update Multicolor mask
    ldy s_prime_virt_temp
    lda v_spr_mc, y
    beq +
    lda s_phys_mask, x
    ora s_mc_mask
    sta s_mc_mask
+
    ; Update X-Expansion mask (TATE vertical scale)
    ldy s_prime_virt_temp
    lda v_spr_exp_x, y
    beq +
    lda s_phys_mask, x
    ora s_exp_x_mask
    sta s_exp_x_mask
+
    inx
    jmp @load_batch_loop

@disable_remaining:
    cpx #6
    beq @write_masks
    lda s_phys_y_reg, x
    tay
    lda #0
    sta $d000, y
    inx
    jmp @disable_remaining

@write_masks:
    lda s_msb_mask
    sta VIC_SPR_MSB
    lda s_mc_mask
    sta VIC_SPR_MULTICOLOR
    lda s_exp_x_mask
    sta VIC_SPR_EXP_X
    ; Mirror multiplexed sprite expansion (bits 2..7) onto VIC_SPR_EXP_Y (preserving Sprites 0..1)
    and #$fc
    sta s_prime_reg_temp
    lda VIC_SPR_EXP_Y
    and #$03
    ora s_prime_reg_temp
    sta VIC_SPR_EXP_Y
    lda s_enable_mask
    sta VIC_SPR_ENABLE

    ; Check if mid-frame multiplexing is required (> 6 active sprites)
    lda g_sort_count
    cmp #7
    bcc @no_multiplex

    ; First trigger line = v_spr_y[g_sort_order[0]] + (42 if 2x Y-expanded Saturn, else 21)
    ldy g_sort_order + 0
    lda #21
    ldx v_spr_exp_x, y
    beq +
    ldx v_spr_mc, y
    beq +
    lda #42
+   clc
    adc v_spr_y, y
    bcs @no_multiplex
    cmp #245
    bcs @no_multiplex
    cmp #64
    bcs +
    lda #64
+   sta g_multiplexer_first_raster

    lda #0
    sta g_irq_curr_virt         ; Virtual 0 finishes first
    sta g_irq_phys_slot         ; Physical slot 0 (Sprite 2) will be reloaded
    lda #6
    sta g_irq_next_virt         ; Virtual 6 waiting to load
    lda #1
    sta g_multiplexer_active
    cli
    rts

@no_multiplex:
    lda #0
    sta g_multiplexer_active
    cli
    rts

; ==============================================================================
; Subroutine: multiplexer_irq_step
; Purpose: Reloads physical slot (g_irq_phys_slot) with virtual sprite
;          V = g_sort_order[g_irq_next_virt] and schedules the next IRQ trigger.
; Called from raster_irq in main.asm.
; ==============================================================================
multiplexer_irq_step:
    lda g_multiplexer_active
    bne +
    rts
+
    ldx g_irq_phys_slot         ; Physical slot 0..5 (Sprites 2..7)
    ldy g_irq_next_virt         ; Next virtual sprite index in sort list
    lda g_sort_order, y
    tay
    sty s_irq_virt_temp

    ; Write X lo
    lda s_phys_x_reg, x
    sta s_irq_reg_temp
    ldy s_irq_virt_temp
    lda v_spr_x_lo, y
    ldy s_irq_reg_temp
    sta $d000, y

    ; Write Y
    lda s_phys_y_reg, x
    sta s_irq_reg_temp
    ldy s_irq_virt_temp
    lda v_spr_y, y
    ldy s_irq_reg_temp
    sta $d000, y

    ; Write Pointer
    lda s_phys_ptr_offset, x
    sta s_irq_reg_temp
    ldy s_irq_virt_temp
    lda v_spr_ptr, y
    ldy s_irq_reg_temp
    sta $0700, y

    ; Write Color
    lda s_phys_col_reg, x
    sta s_irq_reg_temp
    ldy s_irq_virt_temp
    lda v_spr_color, y
    ldy s_irq_reg_temp
    sta $d000, y

    ; Update MSB bit for this physical slot
    lda s_phys_mask, x
    eor #$ff
    and VIC_SPR_MSB
    sta s_irq_mask_temp
    ldy s_irq_virt_temp
    lda v_spr_x_hi, y
    beq +
    lda s_irq_mask_temp
    ora s_phys_mask, x
    sta s_irq_mask_temp
+   lda s_irq_mask_temp
    sta VIC_SPR_MSB

    ; Update Multicolor bit for this physical slot
    lda s_phys_mask, x
    eor #$ff
    and VIC_SPR_MULTICOLOR
    sta s_irq_mask_temp
    ldy s_irq_virt_temp
    lda v_spr_mc, y
    beq +
    lda s_irq_mask_temp
    ora s_phys_mask, x
    sta s_irq_mask_temp
+   lda s_irq_mask_temp
    sta VIC_SPR_MULTICOLOR

    ; Update X & Y Expansion bits for this physical slot (both TATE vertical & horizontal 2x scale)
    lda s_phys_mask, x
    eor #$ff
    and VIC_SPR_EXP_X
    sta s_irq_mask_temp
    ldy s_irq_virt_temp
    lda v_spr_exp_x, y
    beq +
    lda s_irq_mask_temp
    ora s_phys_mask, x
    sta s_irq_mask_temp
+   lda s_irq_mask_temp
    sta VIC_SPR_EXP_X

    lda s_phys_mask, x
    eor #$ff
    and VIC_SPR_EXP_Y
    sta s_irq_mask_temp
    ldy s_irq_virt_temp
    lda v_spr_exp_x, y
    beq +
    lda s_irq_mask_temp
    ora s_phys_mask, x
    sta s_irq_mask_temp
+   lda s_irq_mask_temp
    sta VIC_SPR_EXP_Y

    ; Ensure this physical slot remains enabled
    lda VIC_SPR_ENABLE
    ora s_phys_mask, x
    sta VIC_SPR_ENABLE

    ; Advance indices
    inc g_irq_next_virt
    inc g_irq_curr_virt

    inc g_irq_phys_slot
    lda g_irq_phys_slot
    cmp #6
    bcc +
    lda #0
    sta g_irq_phys_slot
+
    ; Check if more virtual sprites remain in this frame
    lda g_irq_next_virt
    cmp g_sort_count
    bcs @multiplex_done

    ; Next trigger line is bottom of virtual sprite g_irq_curr_virt (+42 for 2x Y-expanded Saturn)
    ldy g_irq_curr_virt
    lda g_sort_order, y
    tay
    lda #21
    ldx v_spr_exp_x, y
    beq +
    ldx v_spr_mc, y
    beq +
    lda #42
+   clc
    adc v_spr_y, y
    bcs @multiplex_done
    cmp #244
    bcs @multiplex_done
    cmp VIC_RASTER
    bcc @clamp_raster
    beq @clamp_raster
    sta VIC_RASTER
    rts

@clamp_raster:
    lda VIC_RASTER
    cmp #242
    bcs @multiplex_done
    clc
    adc #2
    cmp #244
    bcs @multiplex_done
    sta VIC_RASTER
    rts

@multiplex_done:
    lda #0
    sta g_multiplexer_active
    rts
