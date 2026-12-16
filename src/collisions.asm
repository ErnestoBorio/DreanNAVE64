; ==============================================================================
; COLLISIONS.ASM - Collision Detection Subsystem (Phase 6)
; ==============================================================================
; Target: Commodore 64 (60 Hz NTSC)
; Assembler: ACME 6502 Assembler
;
; Manages:
; - Player missile vs Enemy ship bounding box sweep collision (50 px/frame sweep)
; - Multi-hit HP damage and white damage flash feedback
; - 3-frame multicolor explosion sequencing on destruction
; - Enemy slot recycling
; ==============================================================================

s_coll_diff_lo:     !byte 0
s_coll_diff_hi:     !byte 0
s_coll_temp:        !byte 0

; ==============================================================================
; Subroutine: collisions_init
; Purpose: Resets collision subsystem state variables.
; ==============================================================================
collisions_init:
    lda #0
    sta s_coll_diff_lo
    sta s_coll_diff_hi
    rts

; ==============================================================================
; Subroutine: collisions_check
; Purpose: Tests active player missile against all 9 enemy slots using continuous
;          horizontal swept-box intersection to prevent high-speed tunneling.
; Called every frame in main game loop directly after enemies_update.
; ==============================================================================
collisions_check:
    ; Quick exit if no player missile is currently in flight
    lda g_missile_active
    cmp #1                      ; 1 = Missile in flight
    beq +
    rts
+
    ; Check if missile hits active bonus item (cycles B -> E -> P -> B)
    jsr powerups_check_shot

    ldx #0
@check_enemy_loop:
    ; 1. Check if enemy slot is active, not exploding, and not warp-intangible
    lda g_enemy_active, x
    beq @skip_enemy
    lda g_enemy_exploding, x
    bne @skip_enemy
    cpx #0
    bne @enemy_is_valid
    lda g_boss_warp_flags
    and #$02
    bne @skip_enemy
    jmp @enemy_is_valid

@skip_enemy:
    jmp @next_enemy

@enemy_is_valid:
    ; 2. Vertical Range Check across all 5 shot types:
    ; Normal enemy (24x21): diff_y = (enemy_y + 21) - missile_y < shot_v_threshold[phase]
    ; Big Skull (48x42):    diff_y = (enemy_y + 41) - missile_y < shot_v_threshold[phase] + 20
    ldy g_player_phase
    dey                         ; 1..5 -> 0..4
    lda shot_v_threshold_table, y
    sta s_coll_temp
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_SATURN
    beq @large_shot_v
    cpx #0
    bne @normal_shot_v
    lda g_boss_meta_type
    beq @normal_shot_v
@large_shot_v:
    lda s_coll_temp
    clc
    adc #20
    sta s_coll_temp
    lda #41
    bne @do_shot_v_check
@normal_shot_v:
    lda #21
@do_shot_v_check:
    clc
    adc g_enemy_y, x
    sec
    sbc g_missile_y
    bcc @skip_enemy             ; enemy bottom < missile_y (enemy is above missile)
    beq @skip_enemy
    cmp s_coll_temp
    bcs @skip_enemy             ; diff_y >= threshold (enemy is below missile)

    ; 3. Horizontal Swept Check (PLAYER_SHOT_SPEED px/frame sweep + shot_w vs enemy width):
    ; T = missile_x + shot_sweep_table[phase]
    ; diff_x = T - enemy_x
    ; Overlap if 0 < diff_x < shot_h_thresh_table[phase] (+20 for 44px-tall Big Skull)
    lda g_missile_x + 0
    clc
    adc shot_sweep_table, y
    sta s_coll_diff_lo
    lda g_missile_x + 1
    adc #0
    sta s_coll_diff_hi

    lda s_coll_diff_lo
    sec
    sbc g_enemy_x_lo, x
    sta s_coll_diff_lo
    lda s_coll_diff_hi
    sbc g_enemy_x_hi, x
    bne @skip_enemy             ; Out of horizontal range (diff < 0 or diff >= 256)

    lda shot_h_thresh_table, y
    ldy g_enemy_archetype, x
    cpy #ARCHETYPE_SATURN
    beq @large_shot_h
    cpx #0
    bne @do_shot_h_check
    ldy g_boss_meta_type
    beq @do_shot_h_check
@large_shot_h:
    clc
    adc #20                     ; 48x42 boss / 2x-scaled Saturn visual height (+20 over 24px)
@do_shot_h_check:
    sta s_coll_temp
    lda s_coll_diff_lo
    beq @skip_enemy_far
    cmp s_coll_temp
    bcc @shot_hit_confirmed
@skip_enemy_far:
    jmp @next_enemy
@shot_hit_confirmed:

    ; --------------------------------------------------------------------------
    ; Direct Hit Confirmed! (All player ship phases deal 1 HP damage)
    ; --------------------------------------------------------------------------
    ; Saturn (Archetype 9) has infinite HP: show hit spark only, no damage/knockback/flash!
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_SATURN
    beq @trigger_hit_spark

    dec g_enemy_hp, x
    bne @enemy_damaged
    jmp @enemy_destroyed

@enemy_damaged:
    ; Space Invader (Archetype 10) is immune to shot knockback!
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_INVADER
    beq @skip_knockback

    ; Meta-bosses (Slot 0) are massive and immune to shot knockback!
    cpx #0
    bne @apply_knockback
    lda g_boss_meta_type
    beq @apply_knockback

    ; Dreadnought (3): reactive warp every 3 hits; All-Seeing Eye (4): reactive ram every 2 hits
    cmp #3
    bcc @skip_knockback
    jsr boss_check_reactive_warp
    jmp @skip_knockback

@apply_knockback:
    ; Push standard enemy backwards by 10 pixels (+10 in X direction, toward top of TATE screen)
    lda g_enemy_x_lo, x
    clc
    adc #10
    sta g_enemy_x_lo, x
    lda g_enemy_x_hi, x
    adc #0
    sta g_enemy_x_hi, x

@skip_knockback:

    ; Enemy damaged but alive (HP > 0):
    ; Space Invader blinks RED (5 frames); other enemies flash WHITE (3 frames)
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_INVADER
    bne @normal_hit_flash
    lda #5
    sta g_enemy_flash, x
    lda #COLOR_RED
    sta g_enemy_color, x
    bne @trigger_hit_spark
@normal_hit_flash:
    lda #3
    sta g_enemy_flash, x
    lda #COLOR_WHITE
    sta g_enemy_color, x

@trigger_hit_spark:
    ; Trigger hit spark on Sprite 1 (4 frames)
    lda #4
    sta g_missile_active

    ; Position spark in front of enemy nose (enemy faces left at g_enemy_x)
    lda g_enemy_x_lo, x
    sec
    sbc #8
    sta g_missile_x + 0
    lda g_enemy_x_hi, x
    sbc #0
    sta g_missile_x + 1

    lda g_enemy_y, x
    ldy g_enemy_archetype, x
    cpy #ARCHETYPE_SATURN
    beq @center_large_spark
    cpx #0
    bne +
    ldy g_boss_meta_type
    beq +
@center_large_spark:
    clc
    adc #10                     ; Center 21px hit spark on 42px-wide boss or 2x-scaled Saturn
+   sta g_missile_y

    ; Pick a random energy color for the hit spark
    jsr starfield_rand
    and #$07
    tay
    lda g_energy_colors, y
    sta g_spark_color
    rts

@enemy_destroyed:
    ; Enemy destroyed (HP == 0): Deactivate missile and trigger 12-frame explosion
    lda #0
    sta g_missile_active
    jsr collisions_kill_enemy
    rts

@next_enemy:
    inx
    cpx #MAX_ENEMIES
    beq @all_enemies_checked
    jmp @check_enemy_loop
@all_enemies_checked:
    rts

; ==============================================================================
; Subroutine: collisions_kill_enemy
; Purpose: Instantly destroys enemy slot X, triggers explosion and awards score.
; ==============================================================================
collisions_kill_enemy:
    ; Check if destroying the 4-sprite Big Skull boss (Slot 0)
    cpx #0
    bne @kill_standard_enemy
    lda g_boss_meta_type
    beq @kill_standard_enemy

    ; Meta-boss defeated: turn each of the 4 sprites (Slots 0..3) into explosions!
    lda #0
    sta g_boss_meta_type
    sta g_boss_entering
    sta g_boss_warp_flags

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

    ; Slot 0 (TL): (X, Y) - already in g_enemy_x/y + 0
    ; Slot 1 (TR): (X+24, Y)
    lda s_boss_x2_lo
    sta g_enemy_x_lo + 1
    sta g_enemy_x_lo + 3
    lda s_boss_x2_hi
    sta g_enemy_x_hi + 1
    sta g_enemy_x_hi + 3

    ; Slot 2 (BL): (X, Y+21)
    lda g_enemy_x_lo + 0
    sta g_enemy_x_lo + 2
    lda g_enemy_x_hi + 0
    sta g_enemy_x_hi + 2

    lda g_enemy_y + 0
    sta g_enemy_y + 1
    lda s_boss_y2
    sta g_enemy_y + 2
    sta g_enemy_y + 3

    ; Arm all 4 slots (0..3) as 12-frame monochrome explosions
    ldy #3
-   lda #1
    sta g_enemy_active, y
    lda #12
    sta g_enemy_exploding, y
    lda #0
    sta g_enemy_flash, y
    lda #SPRITE_PTR_EXPLOSION_1
    sta g_enemy_type, y
    lda #COLOR_WHITE
    sta g_enemy_color, y
    dey
    bpl -
    jmp @play_kill_sfx

@kill_standard_enemy:
    lda #12
    sta g_enemy_exploding, x
    lda #SPRITE_PTR_EXPLOSION_1
    sta g_enemy_type, x

    ; Adjust enemy coordinates so explosion animation is centered where the enemy was.
    ; Enemy sprites vary in visual dimensions/centering inside the 24x21 block
    ; (e.g., Scout/Enemy 1 is 20x11, centered at row 5, col 10), whereas the
    ; explosion occupies 24x21 (centered at row 10, col 12).
    ldy g_enemy_archetype, x
    cpy #9
    bcc +
    ldy #0
+   lda g_enemy_x_lo, x
    sec
    sbc enemy_exp_adj_x, y
    sta g_enemy_x_lo, x
    lda g_enemy_x_hi, x
    sbc #0
    sta g_enemy_x_hi, x

    lda g_enemy_y, x
    sec
    sbc enemy_exp_adj_y, y
    sta g_enemy_y, x

@play_kill_sfx:
    ; Trigger enemy explosion sound effect
    lda #SFX_EXPLOSION_ENEMY
    jsr sound_play_sfx

    ; Check if this was the boss during a boss duel
    lda g_boss_duel_active
    beq @normal_kill
    cpx #0                      ; Boss is always in slot 0
    bne @normal_kill

    ; Boss defeated!
    lda #0
    sta g_boss_duel_active

    ; Clear any lingering enemy bullets for a calm breather
    ldy #MAX_ENEMY_BULLETS - 1
-   sta g_bullet_active, y
    dey
    bpl -

    ; Wait 3 seconds before spawning new enemies (180 frames NTSC / 150 frames PAL)
    lda #POST_BOSS_BREAK_FRAMES
    sta g_boss_break_timer
    lda #1
    sta g_wave_spawn_timer

    ; Award 50 bonus points (50 * 100 = 5,000 pts)
    lda #50
    jsr hud_add_score
    ; Trigger victory sound
    lda #SFX_START
    jsr sound_play_sfx

@normal_kill:
    ; Award score points based on enemy archetype (0..7)
    ldy g_enemy_archetype, x
    lda enemy_score_table, y
    jmp hud_add_score

; ==============================================================================
; Subroutine: collisions_check_player
; Purpose: Tests active enemy ships and enemy bullets against player ship bounding
;          box. Applies phase demotion, HP loss, and invulnerability blinking.
; ==============================================================================
collisions_check_player:
    ; Exit if player is already destroyed
    lda g_player_alive
    bne +
    rts
+
    ; If player is currently invulnerable/blinking after a hit:
    ; skip normal damage, but still let Saturn knock the player back (no HP loss)!
    lda g_player_invuln_timer
    beq +
    jmp saturn_check_invuln_knockback
+
    ; --------------------------------------------------------------------------
    ; 1. Check Player vs Active Enemy Ships (MAX_ENEMIES = 12)
    ; --------------------------------------------------------------------------
    ldx #0
@check_enemy_loop:
    lda g_enemy_active, x
    beq @skip_player_enemy
    lda g_enemy_exploding, x
    bne @skip_player_enemy
    cpx #0
    bne @player_enemy_valid
    lda g_boss_warp_flags
    and #$02
    beq @player_enemy_valid
@skip_player_enemy:
    jmp @next_enemy_ship
@player_enemy_valid:

    ; Vertical range check with tier-specific inset hitbox:
    ; Big Skull (42px tall, 2px inset top/bottom): lead += 19, thresh += 17
    ldy g_player_phase
    dey
    cpy #5
    bcc +
    ldy #0
+   lda player_enemy_v_thresh, y
    sta s_coll_temp
    lda player_enemy_v_lead, y
    ldy g_enemy_archetype, x
    cpy #ARCHETYPE_SATURN
    beq @large_player_v
    cpx #0
    bne @restore_y_v_check
    ldy g_boss_meta_type
    beq @restore_y_v_check
@large_player_v:
    clc
    adc #19
    pha
    lda s_coll_temp
    clc
    adc #17
    sta s_coll_temp
    pla
@restore_y_v_check:
    ldy g_player_phase
    dey
    cpy #5
    bcc @do_player_v_check
    ldy #0
@do_player_v_check:
    clc
    adc g_enemy_y, x
    sec
    sbc g_player_y
    bcc @next_enemy_ship
    beq @next_enemy_ship
    cmp s_coll_temp
    bcs @next_enemy_ship

    ; Horizontal range check with tier-specific inset hitbox:
    ; 48x42 boss / 2x-scaled Saturn: lead += 20, thresh += 18
    lda player_enemy_h_thresh, y
    sta s_coll_temp
    lda player_enemy_h_lead, y
    ldy g_enemy_archetype, x
    cpy #ARCHETYPE_SATURN
    beq @large_player_h
    cpx #0
    bne @do_player_h_check
    ldy g_boss_meta_type
    beq @do_player_h_check
@large_player_h:
    clc
    adc #20
    pha
    lda s_coll_temp
    clc
    adc #18
    sta s_coll_temp
    pla
@do_player_h_check:
    clc
    adc g_enemy_x_lo, x
    sta s_coll_diff_lo
    lda g_enemy_x_hi, x
    adc #0
    sta s_coll_diff_hi

    lda s_coll_diff_lo
    sec
    sbc g_player_x + 0
    sta s_coll_diff_lo
    lda s_coll_diff_hi
    sbc g_player_x + 1
    bne @next_enemy_ship        ; Out of horizontal range (diff < 0 or diff >= 256)

    lda s_coll_diff_lo
    beq @next_enemy_ship
    cmp s_coll_temp
    bcs @next_enemy_ship
    jmp @player_hit_by_ship

@next_enemy_ship:
    inx
    cpx #MAX_ENEMIES
    beq +
    jmp @check_enemy_loop
+

    ; --------------------------------------------------------------------------
    ; 2. Check Player vs Active Enemy Bullets (MAX_ENEMY_BULLETS = 4)
    ; --------------------------------------------------------------------------
    ldx #0
@check_bullet_loop:
    lda g_bullet_active, x
    beq @next_bullet

    ; Vertical range check (bullet height = 8 px) with tier-specific inset hitbox:
    ldy g_player_phase
    dey
    cpy #5
    bcc +
    ldy #0
+   lda g_bullet_y, x
    clc
    adc player_bullet_v_lead, y
    sec
    sbc g_player_y
    bcc @next_bullet
    beq @next_bullet
    cmp player_bullet_v_thresh, y
    bcs @next_bullet

    ; Horizontal range check (bullet width = 8 px; +10 px swept band for fast Space Invader shots):
    lda player_bullet_h_lead, y
    sta s_coll_temp
    lda g_bullet_vel_x, x
    bpl @b_no_sweep
    cmp #$f8                    ; Signed vel_x < -8 (e.g. -10 Space Invader stream)?
    bcs @b_no_sweep
    lda s_coll_temp
    clc
    adc #10
    sta s_coll_temp
    lda player_bullet_h_thresh, y
    clc
    adc #10
    pha
    jmp @b_do_h_check
@b_no_sweep:
    lda player_bullet_h_thresh, y
    pha
@b_do_h_check:
    lda g_bullet_x_lo, x
    clc
    adc s_coll_temp
    sta s_coll_diff_lo
    lda g_bullet_x_hi, x
    adc #0
    sta s_coll_diff_hi

    lda s_coll_diff_lo
    sec
    sbc g_player_x + 0
    sta s_coll_diff_lo
    lda s_coll_diff_hi
    sbc g_player_x + 1
    bne @b_pop_next

    pla
    sta s_coll_temp
    lda s_coll_diff_lo
    beq @next_bullet
    cmp s_coll_temp
    bcc @player_hit_by_bullet
    bcs @next_bullet

@b_pop_next:
    pla
@next_bullet:
    inx
    cpx #MAX_ENEMY_BULLETS
    beq +
    jmp @check_bullet_loop
+   rts

@player_hit_by_bullet:
    ; Consume bullet on impact
    lda #0
    sta g_bullet_active, x

    ; Trigger hit spark on Virtual Slot 18 (6 frames) centered on bullet impact
    lda #6
    sta g_player_spark_timer
    lda g_bullet_x_lo, x
    sec
    sbc #8
    sta g_player_spark_x_lo
    lda g_bullet_x_hi, x
    sbc #0
    bpl +
    lda #0
    sta g_player_spark_x_lo
    lda #0
+   sta g_player_spark_x_hi

    lda g_bullet_y, x
    sec
    sbc #6
    bcs +
    lda #0
+   sta g_player_spark_y

    jmp @player_take_hit

@player_hit_by_ship:
    ; Trigger hit spark on Virtual Slot 18 (6 frames) at collision impact
    lda #6
    sta g_player_spark_timer
    lda g_enemy_x_lo, x
    sta g_player_spark_x_lo
    lda g_enemy_x_hi, x
    sta g_player_spark_x_hi
    lda g_enemy_y, x
    sta g_player_spark_y

    ; Saturn (Archetype 9) is indestructible: sparks at player, bounces player back, damages player without dying
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_SATURN
    bne @check_boss_collision
    lda g_player_x + 0
    sta g_player_spark_x_lo
    lda g_player_x + 1
    sta g_player_spark_x_hi
    lda g_player_y
    sta g_player_spark_y
    jsr saturn_knockback_player
    jmp @player_take_hit

@check_boss_collision:

    ; Colliding with an active boss (Slot 0 during g_boss_duel_active) deals only 1 HP
    cpx #0
    bne @kill_collided_enemy
    lda g_boss_duel_active
    beq @kill_collided_enemy

    ; Center spark on player impact point
    lda g_player_x + 0
    sta g_player_spark_x_lo
    lda g_player_x + 1
    sta g_player_spark_x_hi
    lda g_player_y
    sta g_player_spark_y

    dec g_enemy_hp + 0
    beq @kill_collided_enemy

    ; Boss survived collision: flash white and check Dreadnought/All-Seeing Eye reactive trigger
    lda #3
    sta g_enemy_flash + 0
    lda #COLOR_WHITE
    sta g_enemy_color + 0
    lda g_boss_meta_type
    cmp #3
    bcc +
    jsr boss_check_reactive_warp
+   jmp @player_take_hit

@kill_collided_enemy:
    ; Instantly kill the enemy ship collided with, regardless of its HP
    jsr collisions_kill_enemy

@player_take_hit:
    ; 1. White border flash for damage feedback
    lda #COLOR_WHITE
    sta VIC_BORDER_COLOR
    lda #6
    sta g_debug_border_timer

    ; 2. 70-frame invulnerability window (~1.17 seconds at 60 Hz NTSC)
    lda #70
    sta g_player_invuln_timer

!ifdef DEBUG_BUILD {
    ; If debug God Mode (F1) is active, skip HP loss and phase demotion
    lda g_debug_god_mode
    beq +
    rts
+
}

    ; 3. Phase demotion & HP damage
    lda g_player_phase
    cmp #1
    beq @take_hp_damage

    ; Drop down one phase (5 -> 4 -> 3 -> 2 -> 1)
    dec g_player_phase
    rts

@take_hp_damage:
    ; When in Phase 1, each hit decrements 1 of 5 HP
    dec g_player_hp
    beq @player_destroyed

    ; Check if HP dropped to 1: trigger 10-second clutch relief
    lda g_player_hp
    cmp #1
    bne +
!ifdef NTSC_BUILD {
    lda #<600                   ; 600 frames = 10.0s @ 60 Hz NTSC
    sta g_clutch_timer_lo
    lda #>600
    sta g_clutch_timer_hi
} else {
    lda #<500                   ; 500 frames = 10.0s @ 50 Hz PAL
    sta g_clutch_timer_lo
    lda #>500
    sta g_clutch_timer_hi
}
+   rts

@player_destroyed:
    ; Reached 0 HP: player is dead, ship motion stops, trigger explosion
    lda #0
    sta g_player_alive
    sta g_player_invuln_timer
    lda #24                     ; 24 frames (~0.48 sec) explosion animation
    sta g_player_exploding
    lda #12                     ; Extended 12-frame white border flash on death blow
    sta g_debug_border_timer
    lda #150                    ; 150 frames = 3.0 seconds delay before Game Over
    sta g_game_over_timer

    ; Center player death explosion if in Phase 1 (Stage 1 ship: 12x9 vs 24x21)
    lda g_player_phase
    cmp #1
    bne +
    lda g_player_x + 0
    sec
    sbc #6
    sta g_player_x + 0
    lda g_player_x + 1
    sbc #0
    sta g_player_x + 1
    lda g_player_y
    sec
    sbc #6
    sta g_player_y
+

    ; Trigger dramatic player destruction sound effect
    lda #SFX_PLAYER_DEATH
    jsr sound_play_sfx
    rts

; ==============================================================================
; Helper: boss_check_reactive_warp
; Purpose: Tracks hits landed during Phase 0 and triggers immediate boss reaction:
;          - Boss #3 (Dreadnought):    warps every 3 hits
;          - Boss #4 (All-Seeing Eye): aligns & rams every 2 hits
; Preserves: X register
; ==============================================================================
boss_check_reactive_warp:
    lda g_boss_entering         ; Ignore reactive triggers while boss is still entering from top
    bne @rw_done
    lda g_enemy_phase + 0       ; Only trigger reactive move during Phase 0 (Hover / Roam)
    bne @rw_done
    inc g_boss_hit_streak
    lda g_boss_meta_type
    cmp #4
    beq @rw_eye_thresh
    ; Dreadnought: 3 hits
    lda g_boss_hit_streak
    cmp #3
    bcc @rw_done
    bcs @rw_trigger
@rw_eye_thresh:
    ; All-Seeing Eye: 2 hits
    lda g_boss_hit_streak
    cmp #2
    bcc @rw_done
@rw_trigger:
    lda #1                      ; Forces Phase 0 tick to trigger warp / align-ram next frame!
    sta g_enemy_roam_timer + 0
@rw_done:
    rts

; ------------------------------------------------------------------------------
; Player Shot Collision Geometry Tables (Phases 1..5)
; ------------------------------------------------------------------------------
; Vertical thresholds: 21 (enemy height) + visual laser height
; Phase 1: Single laser (~5 px)   -> 26
; Phase 2: Dual laser (~14 px)    -> 35
; Phase 3: Triple laser (~21 px)  -> 42
; Phase 4: Scaled Dual (42 px)    -> 63
; Phase 5: Scaled Triple (42 px)  -> 63
shot_v_threshold_table:
    !byte 26, 35, 42, 63, 63

; Horizontal swept advance lead: shot_w + PLAYER_SHOT_SPEED
; Unscaled (Phases 1..3): 24 + 45 = 69
; Scaled   (Phases 4..5): 48 + 45 = 93
shot_sweep_table:
    !byte (24 + PLAYER_SHOT_SPEED), (24 + PLAYER_SHOT_SPEED), (24 + PLAYER_SHOT_SPEED)
    !byte (48 + PLAYER_SHOT_SPEED), (48 + PLAYER_SHOT_SPEED)

; Horizontal overlap threshold: shot_w + PLAYER_SHOT_SPEED + 24 (enemy width)
; Unscaled (Phases 1..3): 69 + 24 = 93
; Scaled   (Phases 4..5): 93 + 24 = 117
shot_h_thresh_table:
    !byte (24 + PLAYER_SHOT_SPEED + 24), (24 + PLAYER_SHOT_SPEED + 24), (24 + PLAYER_SHOT_SPEED + 24)
    !byte (48 + PLAYER_SHOT_SPEED + 24), (48 + PLAYER_SHOT_SPEED + 24)

; ------------------------------------------------------------------------------
; Enemy Point Values Table (Archetypes 1..8, index 0 is dummy)
; Points added to 16-bit score (displayed with two bulk zeroes: * 100)
; ------------------------------------------------------------------------------
enemy_score_table:
    !byte 0, 1, 2, 3, 4, 5, 7, 10, 15, 0, 10 ; Archetypes 1..10 (Saturn=0, Space Invader=1000 pts)

; ------------------------------------------------------------------------------
; Enemy Explosion Centering Adjustments (Archetypes 1..10, index 0 is dummy)
; Subtracted from enemy (X, Y) on destruction so that the 24x21 explosion
; (centered at col 12, row 10) aligns with each enemy's visual center:
;   Archetype 1 (Scout):       20x11, center=(10, 5)  -> adj_x = 2, adj_y = 5
;   Archetype 2 (Fighter):     24x19, center=(12, 9)  -> adj_x = 0, adj_y = 1
;   Archetype 3 (Interceptor): 24x21, center=(12, 10) -> adj_x = 0, adj_y = 0
;   Archetype 4 (Scorpion):    24x21, center=(12, 10) -> adj_x = 0, adj_y = 0
;   Archetype 5 (Batplane):    24x21, center=(12, 10) -> adj_x = 0, adj_y = 0
;   Archetype 6 (Spider):      23x19, center=(11, 10) -> adj_x = 1, adj_y = 0
;   Archetype 7 (The Eye):     24x20, center=(12, 10) -> adj_x = 0, adj_y = 0
;   Archetype 8 (Death):       22x19, center=(11, 9)  -> adj_x = 1, adj_y = 1
;   Archetype 9 (Saturn):      indestructible         -> adj_x = 0, adj_y = 0
;   Archetype 10 (Invader):    16x22, center=(8, 11)  -> adj_x = 4, adj_y = 0
; ------------------------------------------------------------------------------
enemy_exp_adj_x:
    !byte 0, 2, 0, 0, 0, 0, 1, 0, 1, 0, 4

enemy_exp_adj_y:
    !byte 0, 5, 1, 0, 0, 0, 0, 0, 1, 0, 0

; ------------------------------------------------------------------------------
; Player Ship vs Enemy Ships Hitbox Geometry Tables (Phases 1..5)
; Inset hitboxes make dodging fair, especially as ship tiers get larger.
; ------------------------------------------------------------------------------
player_enemy_v_lead:
    !byte 20, 18, 18, 14, 14    ; 21 - pad_y

player_enemy_v_thresh:
    !byte 28, 36, 36, 47, 47    ; 21 + hit_h

player_enemy_h_lead:
    !byte 23, 21, 21, 17, 17    ; 24 - pad_x

player_enemy_h_thresh:
    !byte 33, 42, 42, 56, 56    ; 24 + hit_w

; ------------------------------------------------------------------------------
; Player Ship vs Enemy Bullets Hitbox Geometry Tables (Phases 1..5)
; Bullets: 8x8. Tighter hitboxes focused on ship core/fuselage.
; ------------------------------------------------------------------------------
player_bullet_v_lead:
    !byte 7, 5, 5, 1, 1         ; 8 - pad_y

player_bullet_v_thresh:
    !byte 15, 23, 23, 34, 34    ; 8 + hit_h

player_bullet_h_lead:
    !byte 7, 5, 5, 1, 1         ; 8 - pad_x

player_bullet_h_thresh:
    !byte 17, 26, 26, 40, 40    ; 8 + hit_w
