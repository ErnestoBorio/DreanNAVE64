; ==============================================================================
; SPECIAL_ENEMIES.ASM - Extended Enemy Subsystems ($C000 - $CFFF Pure C64 RAM)
; ==============================================================================
; Target: Commodore 64 (PAL 50 Hz / NTSC 60 Hz, TATE Rotated Screen)
; Assembler: ACME 6502 Assembler
;
; Contains:
; - Archetype 9  (Saturn): Gravitational anomaly physics pulling player ship,
;   active bonuses, and regular enemies into its circular gravity well.
; - Archetype 10 (Space Invader): Hi-Res X-expanded classic Space Invaders
;   march, 0.5s Red/White lock-on telegraph, and rapid downward bullet stream.
; ==============================================================================

; ------------------------------------------------------------------------------
; Saturn Gravitational Anomaly Scratch Variables
; ------------------------------------------------------------------------------
s_grav_sat_slot:    !byte 0
s_grav_sx_lo:       !byte 0
s_grav_sx_hi:       !byte 0
s_grav_sy:          !byte 0
s_grav_tx_lo:       !byte 0
s_grav_tx_hi:       !byte 0
s_grav_ty:          !byte 0
s_grav_adx:         !byte 0
s_grav_ady:         !byte 0
s_grav_dx_step:     !byte 0     ; 0, +1, or $FF (-1)
s_grav_dy_step:     !byte 0     ; 0, +1, or $FF (-1)
s_grav_pull_steps:  !byte 1     ; 1 or 2 pixel steps this frame
s_grav_acc:         !byte 0     ; Persistent 8-bit Bresenham accumulator for straight-line pull
g_player_knockback: !byte 0     ; Countdown frames remaining in Saturn 8-way bounce (0 = inactive)
g_kb_vx:            !byte 0     ; Signed per-frame X bounce velocity
g_kb_vy:            !byte 0     ; Signed per-frame Y bounce velocity
s_inv_anim_cnt:     !byte 0     ; Uniform march animation frame counter for Space Invader

!ifdef NTSC_BUILD {
SATURN_KB_AXIAL    = 6          ; 6 px/frame @ 60 Hz NTSC (3x normal player speed)
SATURN_KB_DIAG     = 4          ; 4,4 px/frame diagonal (~5.7 px/f)
SATURN_KB_FRAMES   = 17         ; ~102 px smooth bounce in 0.28s
} else {
SATURN_KB_AXIAL    = 7          ; 7 px/frame @ 50 Hz PAL (2.3x normal player speed)
SATURN_KB_DIAG     = 5          ; 5,5 px/frame diagonal (~7.1 px/f)
SATURN_KB_FRAMES   = 15         ; ~105 px smooth bounce in 0.30s
}

; ------------------------------------------------------------------------------
; Helper: saturn_calc_pull
; Computes circular distance between Saturn (sx,sy) and target (tx,ty).
; Returns Carry Clear if target should be pulled this frame (deltas in
; s_grav_dx_step, s_grav_dy_step), or Carry Set if out of range / skipped.
; Preserves X and Y.
; ------------------------------------------------------------------------------
saturn_calc_pull:
    ; 1. Signed 16-bit dx = sat_x - target_x
    lda s_grav_sx_lo
    sec
    sbc s_grav_tx_lo
    sta s_grav_adx
    lda s_grav_sx_hi
    sbc s_grav_tx_hi
    beq @grav_dx_pos
    cmp #$ff
    bne @grav_no_pull_top
    ; Negative dx: |dx| = -lo(dx)
    lda s_grav_adx
    eor #$ff
    clc
    adc #1
    beq @grav_no_pull_top       ; dx == -256 -> out of range
    sta s_grav_adx
    cmp #221
    bcs @grav_no_pull_top
    cmp #2
    bcc @grav_dx_zero
    lda #$ff
    bne @grav_store_dx
@grav_no_pull_top:
    sec
    rts
@grav_dx_pos:
    lda s_grav_adx
    cmp #221
    bcs @grav_no_pull_top
    cmp #2
    bcc @grav_dx_zero
    lda #1
    bne @grav_store_dx
@grav_dx_zero:
    lda #0
@grav_store_dx:
    sta s_grav_dx_step

    ; 2. Signed 8-bit dy = sat_y - target_y
    lda s_grav_sy
    sec
    sbc s_grav_ty
    bcs @grav_dy_pos
    eor #$ff
    clc
    adc #1
    sta s_grav_ady
    cmp #221
    bcs @grav_no_pull
    cmp #2
    bcc @grav_dy_zero
    lda #$ff
    bne @grav_store_dy
@grav_dy_pos:
    sta s_grav_ady
    cmp #221
    bcs @grav_no_pull
    cmp #2
    bcc @grav_dy_zero
    lda #1
    bne @grav_store_dy
@grav_dy_zero:
    lda #0
@grav_store_dy:
    sta s_grav_dy_step

    ; If already centered (both steps == 0), skip
    ora s_grav_dx_step
    beq @grav_no_pull

    ; 3. Circular octagonal distance: dist = max(adx, ady) + (min(adx, ady) >> 1)
    lda s_grav_adx
    cmp s_grav_ady
    bcs @grav_adx_max
    lsr
    clc
    adc s_grav_ady
    bcc @grav_tiers
    lda #255
    bne @grav_tiers
@grav_adx_max:
    lda s_grav_ady
    lsr
    clc
    adc s_grav_adx
    bcc @grav_tiers
    lda #255

@grav_tiers:
    ; Huge, powerful cosmic gravity well (220 px radius, tuned to PAL/NTSC player speed):
    ;   PAL  (3 px/f): <=64 px -> 2.0 px/f, 65..136 px -> 1.5 px/f, 137..220 px -> 1.0 px/f
    ;   NTSC (2 px/f): <=64 px -> 1.5 px/f, 65..136 px -> 1.25 px/f, 137..220 px -> 1.0 px/f
    cmp #221
    bcs @grav_no_pull
    cmp #65
    bcc @grav_inner_core
    cmp #137
    bcc @grav_mid_well
    ; Far outer well (137..220 px): steady 1 px EVERY frame!
    lda #1
    sta s_grav_pull_steps
    clc
    rts
@grav_mid_well:
    lda #1
    sta s_grav_pull_steps
!ifdef NTSC_BUILD {
    lda g_game_time_frames
    and #$03                    ; +1 extra px every 4th frame (1.25 px/f)
    bne @grav_yes_pull
} else {
    lda g_game_time_frames
    and #$01                    ; +1 extra px every 2nd frame (1.5 px/f)
    bne @grav_yes_pull
}
    inc s_grav_pull_steps
    clc
    rts
@grav_inner_core:
!ifdef NTSC_BUILD {
    lda #1
    sta s_grav_pull_steps
    lda g_game_time_frames
    and #$01                    ; 2 px even / 1 px odd (1.5 px/f vs 2 px/f ship)
    bne @grav_yes_pull
    inc s_grav_pull_steps
} else {
    lda #2                      ; Full 2 px EVERY frame (2.0 px/f vs 3 px/f ship!)
    sta s_grav_pull_steps
}
@grav_yes_pull:
    clc
    rts
@grav_no_pull:
    sec
    rts

; ------------------------------------------------------------------------------
; Helper: saturn_apply_steps
; Runs saturn_step_tx_ty s_grav_pull_steps times (1 or 2 px). Preserves X and Y.
; ------------------------------------------------------------------------------
saturn_apply_steps:
    jsr saturn_step_tx_ty
    lda s_grav_pull_steps
    cmp #2
    bcc +
    jsr saturn_step_tx_ty
+   rts

; ------------------------------------------------------------------------------
; Helpers: saturn_step_x / saturn_step_y / saturn_step_tx_ty
; Advances target 1 true Bresenham step along the exact straight line toward
; Saturn (proportional dx:dy ratio at any angle), clamped to screen bounds.
; Preserves X and Y.
; ------------------------------------------------------------------------------
saturn_step_tx_ty:
    lda s_grav_adx
    cmp s_grav_ady
    bcc @bs_y_major

@bs_x_major:
    ; X is major axis (|dx| >= |dy|): always step X once, step Y proportionally
    jsr saturn_step_x
    lda s_grav_ady
    beq @bs_done
    lda s_grav_acc
    cmp s_grav_adx
    bcc +
    lda #0
+   clc
    adc s_grav_ady
    bcs @bs_x_take_y
    cmp s_grav_adx
    bcc @bs_x_save_acc
@bs_x_take_y:
    sec
    sbc s_grav_adx
    sta s_grav_acc
    jmp saturn_step_y
@bs_x_save_acc:
    sta s_grav_acc
@bs_done:
    rts

@bs_y_major:
    ; Y is major axis (|dy| > |dx|): always step Y once, step X proportionally
    jsr saturn_step_y
    lda s_grav_adx
    beq @bs_done
    lda s_grav_acc
    cmp s_grav_ady
    bcc +
    lda #0
+   clc
    adc s_grav_adx
    bcs @bs_y_take_x
    cmp s_grav_ady
    bcc @bs_y_save_acc
@bs_y_take_x:
    sec
    sbc s_grav_ady
    sta s_grav_acc
    jmp saturn_step_x
@bs_y_save_acc:
    sta s_grav_acc
    rts

saturn_step_x:
    lda s_grav_dx_step
    beq @step_x_done
    bmi @step_x_dec
    inc s_grav_tx_lo
    bne +
    inc s_grav_tx_hi
+   ; Clamp X <= 316 ($013C)
    lda s_grav_tx_hi
    beq @step_x_done
    lda s_grav_tx_lo
    cmp #60
    bcc @step_x_done
    lda #60
    sta s_grav_tx_lo
    rts
@step_x_dec:
    lda s_grav_tx_lo
    bne +
    dec s_grav_tx_hi
+   dec s_grav_tx_lo
    ; Clamp X >= 24
    lda s_grav_tx_hi
    bne @step_x_done
    lda s_grav_tx_lo
    cmp #SPRITE_MIN_X
    bcs @step_x_done
    lda #SPRITE_MIN_X
    sta s_grav_tx_lo
@step_x_done:
    rts

saturn_step_y:
    lda s_grav_dy_step
    beq @step_y_done
    bmi @step_y_dec
    inc s_grav_ty
    lda s_grav_ty
    cmp #233
    bcc @step_y_done
    lda #232
    sta s_grav_ty
    rts
@step_y_dec:
    dec s_grav_ty
    lda s_grav_ty
    cmp #SPRITE_MIN_Y
    bcs @step_y_done
    lda #SPRITE_MIN_Y
    sta s_grav_ty
@step_y_done:
    rts

; ==============================================================================
; Subroutine: saturn_apply_gravity
; Input: X = Saturn's enemy slot (preserved on return)
; Pulls ONLY the player ship toward Saturn when within its circular gravity well.
; ==============================================================================
saturn_apply_gravity:
    stx s_grav_sat_slot

    ; Pull as soon as Saturn is entering/on screen (X <= 344, 24 <= Y <= 250)
    lda g_enemy_x_hi, x
    beq +
    lda g_enemy_x_lo, x
    cmp #89                     ; 256 + 88 = 344
    bcs @grav_early_exit
+   lda g_enemy_y, x
    cmp #24
    bcc @grav_early_exit
    cmp #251
    bcc @grav_in_bounds
@grav_early_exit:
    rts
@grav_in_bounds:
    sta s_grav_sy
    lda g_enemy_x_lo, x
    sta s_grav_sx_lo
    lda g_enemy_x_hi, x
    sta s_grav_sx_hi

    ; Pull Player Ship only (pause gravity while player is sliding back from Saturn crash)
    lda g_player_alive
    beq @grav_done
    lda g_player_knockback
    bne @grav_done

    ; Saturn is 2x-scaled (48x42): offset its center by +12 X, +10 Y vs Phase 1-3 (24x21) player
    lda g_player_phase
    cmp #4
    bcs @grav_center_ready
    lda s_grav_sx_lo
    clc
    adc #12
    sta s_grav_sx_lo
    bcc +
    inc s_grav_sx_hi
+   lda s_grav_sy
    clc
    adc #10
    bcc +
    lda #255
+   sta s_grav_sy

@grav_center_ready:
    lda g_player_x + 0
    sta s_grav_tx_lo
    lda g_player_x + 1
    sta s_grav_tx_hi
    lda g_player_y
    sta s_grav_ty
    jsr saturn_calc_pull
    bcs @grav_done
    jsr saturn_apply_steps
    ; Enforce player phase-specific max X / max Y bounds
    ldy g_player_phase
    dey
    lda s_grav_tx_hi
    beq @grav_store_px
    lda s_grav_tx_lo
    cmp player_max_x_lo_table, y
    bcc @grav_store_px
    lda player_max_x_lo_table, y
    sta s_grav_tx_lo
@grav_store_px:
    lda s_grav_tx_lo
    sta g_player_x + 0
    lda s_grav_tx_hi
    sta g_player_x + 1
    lda s_grav_ty
    cmp player_max_y_table, y
    bcc +
    lda player_max_y_table, y
+   sta g_player_y

@grav_done:
    ldx s_grav_sat_slot
    rts

; ==============================================================================
; Subroutine: saturn_knockback_player
; Input: X = Saturn's enemy slot (preserved)
; Compares relative center positions (player - saturn) and initiates a smooth,
; fast 8-direction bounce (~100 px over ~0.3s) away from Saturn.
; ==============================================================================
saturn_knockback_player:
    stx s_grav_sat_slot

    ; Saturn is 2x-scaled (48x42): compute center-to-center (player_c - sat_c).
    ; For Phase 4-5 (48x42), both sprites have identical centers (+0, +0).
    ; For Phase 1-3 (24x21), Saturn's center is at (+12 X, +10 Y) relative to player's origin.
    lda g_enemy_x_lo, x
    sta s_grav_sx_lo
    lda g_enemy_x_hi, x
    sta s_grav_sx_hi
    lda g_enemy_y, x
    sta s_grav_sy
    lda g_player_phase
    cmp #4
    bcs @kb_center_ok
    lda s_grav_sx_lo
    clc
    adc #12
    sta s_grav_sx_lo
    bcc +
    inc s_grav_sx_hi
+   lda s_grav_sy
    clc
    adc #10
    bcc +
    lda #255
+   sta s_grav_sy

@kb_center_ok:
    ; 1. Relative X: dx = player_x - sat_cx -> adx = |dx|, dx_step = +1 (above) / $FF (below)
    lda g_player_x + 0
    sec
    sbc s_grav_sx_lo
    sta s_grav_adx
    lda g_player_x + 1
    sbc s_grav_sx_hi
    bpl @kb_dx_pos
    lda s_grav_adx
    eor #$ff
    clc
    adc #1
    sta s_grav_adx
    lda #$ff
    sta s_grav_dx_step
    bne @kb_calc_dy
@kb_dx_pos:
    beq +
    lda #255
    sta s_grav_adx
+   lda s_grav_adx
    beq @kb_dx_tie
    lda #1
    bne @kb_store_dx
@kb_dx_tie:
    lda #$ff                    ; Exact center tie-breaker: bounce downward (-X)
@kb_store_dx:
    sta s_grav_dx_step

@kb_calc_dy:
    ; 2. Relative Y: dy = player_y - sat_cy -> ady = |dy|, dy_step = +1 (right) / $FF (left)
    lda g_player_y
    sec
    sbc s_grav_sy
    bcs @kb_dy_pos
    eor #$ff
    clc
    adc #1
    sta s_grav_ady
    lda #$ff
    sta s_grav_dy_step
    bne @kb_pick_dir
@kb_dy_pos:
    sta s_grav_ady
    lda #1
    sta s_grav_dy_step

@kb_pick_dir:
    ; 3. Choose 1 of 8 bounce directions:
    ;    - |dx| >= 2*|dy| -> pure vertical   (±AXIAL, 0)
    ;    - |dy| >= 2*|dx| -> pure horizontal (0, ±AXIAL)
    ;    - otherwise      -> 45-deg diagonal (±DIAG, ±DIAG)
    lda s_grav_ady
    asl
    bcs @kb_chk_y_dom
    cmp s_grav_adx
    bcc @kb_pure_x
    beq @kb_pure_x
@kb_chk_y_dom:
    lda s_grav_adx
    asl
    bcs @kb_diagonal
    cmp s_grav_ady
    bcc @kb_pure_y
    beq @kb_pure_y

@kb_diagonal:
    lda #SATURN_KB_DIAG
    sta s_grav_adx
    sta s_grav_ady
    bne @kb_build_vel

@kb_pure_x:
    lda #SATURN_KB_AXIAL
    sta s_grav_adx
    lda #0
    sta s_grav_ady
    beq @kb_build_vel

@kb_pure_y:
    lda #0
    sta s_grav_adx
    lda #SATURN_KB_AXIAL
    sta s_grav_ady

@kb_build_vel:
    ; Signed g_kb_vx
    lda s_grav_adx
    beq @kb_set_vx
    ldy s_grav_dx_step
    bpl @kb_set_vx
    eor #$ff
    clc
    adc #1
@kb_set_vx:
    sta g_kb_vx

    ; Signed g_kb_vy
    lda s_grav_ady
    beq @kb_set_vy
    ldy s_grav_dy_step
    bpl @kb_set_vy
    eor #$ff
    clc
    adc #1
@kb_set_vy:
    sta g_kb_vy

    lda #SATURN_KB_FRAMES
    sta g_player_knockback
    ldx s_grav_sat_slot
    rts

; ==============================================================================
; Subroutine: saturn_update_knockback
; Called from player_update while g_player_knockback > 0.
; Smoothly propels the player ship along (g_kb_vx, g_kb_vy) with strict
; screen-boundary clamping until the bounce timer finishes.
; ==============================================================================
saturn_update_knockback:
    dec g_player_knockback

    ; 1. Apply signed 8-bit g_kb_vx to 16-bit g_player_x
    lda g_kb_vx
    beq @kbu_apply_y
    bmi @kbu_x_neg

    ; Positive X (+vx, toward top of TATE screen)
    clc
    adc g_player_x + 0
    sta g_player_x + 0
    bcc +
    inc g_player_x + 1
+   lda g_player_x + 1
    beq @kbu_apply_y
    ldy g_player_phase
    dey
    lda g_player_x + 0
    cmp player_max_x_lo_table, y
    bcc @kbu_apply_y
    lda player_max_x_lo_table, y
    sta g_player_x + 0
    lda #1
    sta g_player_x + 1
    bne @kbu_apply_y

@kbu_x_neg:
    ; Negative X (-|vx|, toward bottom of TATE screen)
    clc
    adc g_player_x + 0
    sta g_player_x + 0
    bcs +
    dec g_player_x + 1
+   lda g_player_x + 1
    bmi @kbu_clamp_xmin
    bne @kbu_apply_y
    lda g_player_x + 0
    cmp #SPRITE_MIN_X
    bcs @kbu_apply_y
@kbu_clamp_xmin:
    lda #SPRITE_MIN_X
    sta g_player_x + 0
    lda #0
    sta g_player_x + 1

@kbu_apply_y:
    ; 2. Apply signed 8-bit g_kb_vy to 8-bit g_player_y
    lda g_kb_vy
    beq @kbu_done
    bmi @kbu_y_neg

    ; Positive Y (+vy, toward right of TATE screen)
    clc
    adc g_player_y
    bcs @kbu_clamp_ymax
    ldy g_player_phase
    dey
    cmp player_max_y_table, y
    bcc @kbu_store_y
@kbu_clamp_ymax:
    ldy g_player_phase
    dey
    lda player_max_y_table, y
    bne @kbu_store_y

@kbu_y_neg:
    ; Negative Y (-|vy|, toward left of TATE screen)
    clc
    adc g_player_y
    bcc @kbu_clamp_ymin
    cmp #SPRITE_MIN_Y
    bcs @kbu_store_y
@kbu_clamp_ymin:
    lda #SPRITE_MIN_Y
@kbu_store_y:
    sta g_player_y

@kbu_done:
    rts

; ==============================================================================
; Subroutine: saturn_check_invuln_knockback
; Called from collisions_check_player when player is immune/flashing.
; Still knocks the player back to the bottom on Saturn contact without HP loss!
; ==============================================================================
saturn_check_invuln_knockback:
    lda g_player_knockback
    beq +
    rts                         ; Already bouncing away from Saturn
+

    ldy g_player_phase
    dey
    cpy #5
    bcc +
    ldy #0
+   ldx #0
@inv_kb_loop:
    lda g_enemy_active, x
    beq @inv_kb_next
    lda g_enemy_archetype, x
    cmp #ARCHETYPE_SATURN
    bne @inv_kb_next

    ; Vertical (Y) AABB check for 2x-scaled (48x42) Saturn (lead + 19, thresh + 17)
    lda player_enemy_v_thresh, y
    clc
    adc #17
    sta s_coll_temp
    lda player_enemy_v_lead, y
    clc
    adc #19
    clc
    adc g_enemy_y, x
    sec
    sbc g_player_y
    bcc @inv_kb_next
    beq @inv_kb_next
    cmp s_coll_temp
    bcs @inv_kb_next

    ; Horizontal (16-bit X) AABB check for 2x-scaled (48x42) Saturn (lead + 20, thresh + 18)
    lda player_enemy_h_thresh, y
    clc
    adc #18
    sta s_coll_temp
    lda player_enemy_h_lead, y
    clc
    adc #20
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
    bne @inv_kb_next

    lda s_coll_diff_lo
    beq @inv_kb_next
    cmp s_coll_temp
    bcs @inv_kb_next

    ; Contact while immune/flashing: spark at player + 8-way bounce, ZERO HP loss!
    lda #6
    sta g_player_spark_timer
    lda g_player_x + 0
    sta g_player_spark_x_lo
    lda g_player_x + 1
    sta g_player_spark_x_hi
    lda g_player_y
    sta g_player_spark_y
    jmp saturn_knockback_player

@inv_kb_next:
    inx
    cpx #MAX_ENEMIES
    beq @inv_kb_exit
    jmp @inv_kb_loop
@inv_kb_exit:
    rts

; ==============================================================================
; Space Invader AI Subsystem (Archetype 10 - Hi-Res Monochrome, X-Expanded)
; ==============================================================================
invader_setup:
    ; Classic Space Invaders entry: top-left (X = 286, Y = 54), marching Left -> Right
    lda #0
    sta g_enemy_entry_dir, y
    sta g_enemy_curve_timer, y
    sta g_enemy_dir_x, y        ; 0 = march Right (+Y), 1 = march Left (-Y)
    sta g_enemy_phase, y        ; 0 = March, 1 = 0.5s Red/White Stop, 2 = Bullet Stream
    sta g_enemy_pattern, y      ; Bullets remaining in stream
    lda #30
    sta g_enemy_x_lo, y
    lda #1
    sta g_enemy_x_hi, y         ; X = 286 (top row)
    lda #54
    sta g_enemy_y, y
    sta g_enemy_base_y, y
    lda #12
    sta g_enemy_roam_timer, y   ; Brief initial march grace before first lock-on
    rts

; Input: X = enemy slot (preserved)
invader_update:
    ; Only animate while marching (Phase 0); freeze current frame while stopping & shooting!
    lda g_enemy_phase, x
    bne @inv_skip_anim
    inc s_inv_anim_cnt
    lda s_inv_anim_cnt
    and #$10                    ; Slower, uniform 16-frame march beat (~0.3s per frame)
    beq @inv_anim_f1
    lda #SPRITE_PTR_SPACE_INVADER_2
    bne @inv_anim_store
@inv_anim_f1:
    lda #SPRITE_PTR_SPACE_INVADER
@inv_anim_store:
    sta g_enemy_type, x
@inv_skip_anim:

    lda g_enemy_phase, x
    beq @inv_phase_march
    cmp #1
    bne +
    jmp @inv_phase_stop
+   jmp @inv_phase_stream

@inv_phase_march:
    lda g_enemy_roam_timer, x
    beq @inv_chk_align
    dec g_enemy_roam_timer, x
    jmp @inv_do_march

@inv_chk_align:
    ; Trigger 0.5s stop if player alive, invader above player, and |enemy_y - player_y| <= 16
    lda g_player_alive
    beq @inv_do_march
    lda g_enemy_x_lo, x
    sec
    sbc g_player_x + 0
    lda g_enemy_x_hi, x
    sbc g_player_x + 1
    bcc @inv_chk_random         ; Below player -> skip alignment check, still allow random shots
    lda g_enemy_y, x
    sec
    sbc g_player_y
    bcs +
    eor #$ff
    clc
    adc #1
+   cmp #17
    bcc @inv_start_stop

@inv_chk_random:
    ; Also stop & shoot at random intervals even when not aligned (only while X >= 60)
    lda g_enemy_x_hi, x
    bne +
    lda g_enemy_x_lo, x
    cmp #60
    bcc @inv_do_march
+   jsr starfield_rand
    and #$3f                    ; 1-in-64 per frame (~1.1-1.3s avg after cooldown)
    bne @inv_do_march

@inv_start_stop:
    ; Stop for 0.5 seconds while blinking Red & White, then fire downward stream
    lda #1
    sta g_enemy_phase, x
!ifdef NTSC_BUILD {
    lda #30                     ; 0.5s @ 60 Hz NTSC
} else {
    lda #25                     ; 0.5s @ 50 Hz PAL
}
    sta g_enemy_roam_timer, x
    rts

@inv_do_march:
    lda g_enemy_dir_x, x
    bne @inv_march_left
    ; March Left -> Right (+Y)
    lda g_enemy_y, x
    clc
    adc g_enemy_speed, x
    cmp #220
    bcc @inv_store_y
    lda #220
    sta g_enemy_y, x
    lda #1
    sta g_enemy_dir_x, x
    bne @inv_drop_row
@inv_march_left:
    ; March Right -> Left (-Y)
    lda g_enemy_y, x
    sec
    sbc g_enemy_speed, x
    cmp #53
    bcs @inv_store_y
    lda #52
    sta g_enemy_y, x
    lda #0
    sta g_enemy_dir_x, x
    beq @inv_drop_row
@inv_store_y:
    sta g_enemy_y, x
    rts

@inv_drop_row:
    lda g_enemy_x_lo, x
    sec
    sbc #22
    sta g_enemy_x_lo, x
    bcs +
    dec g_enemy_x_hi, x
+   ; When reaching the bottom of the screen (X < 28 or underflow), wrap back to top row (X = 286)
    lda g_enemy_x_hi, x
    bmi @inv_wrap_top
    bne @inv_rts
    lda g_enemy_x_lo, x
    cmp #28
    bcs @inv_rts
@inv_wrap_top:
    lda #30
    sta g_enemy_x_lo, x
    lda #1
    sta g_enemy_x_hi, x         ; Wrap smoothly to X = 286 (top row)
@inv_rts:
    rts

@inv_phase_stop:
    dec g_enemy_roam_timer, x
    bne @inv_rts
    lda #2
    sta g_enemy_phase, x
    lda #4
    sta g_enemy_pattern, x
    lda #1
    sta g_enemy_roam_timer, x
    rts

@inv_phase_stream:
    dec g_enemy_roam_timer, x
    bne @inv_rts
    ; Hold still through post-shot delay before resuming march (never shoots while moving!)
    lda g_enemy_pattern, x
    beq @inv_stream_done
    jsr invader_fire_bullet
    dec g_enemy_pattern, x
    ; Slower, rhythmic stream cadence (~4.5 shots/sec) + brief hold after final bullet
!ifdef NTSC_BUILD {
    lda #13
} else {
    lda #11
}
    sta g_enemy_roam_timer, x
    rts

@inv_stream_done:
    lda #0
    sta g_enemy_phase, x
!ifdef NTSC_BUILD {
    lda #54
} else {
    lda #45
}
    sta g_enemy_roam_timer, x
    rts

invader_fire_bullet:
    stx s_enemy_slot_temp
    ldy #0
-   lda g_bullet_active, y
    beq @inv_slot_found
    iny
    cpy #MAX_ENEMY_BULLETS
    bne -
    rts
@inv_slot_found:
    lda #1
    sta g_bullet_active, y
    lda g_enemy_x_lo, x
    sec
    sbc #4
    sta g_bullet_x_lo, y
    lda g_enemy_x_hi, x
    sbc #0
    sta g_bullet_x_hi, y
    lda g_enemy_y, x
    clc
    adc #7                      ; Centered on 22px-wide (2x Y-expanded) Space Invader
    sta g_bullet_y, y
    lda #SPRITE_PTR_ENEMY_SHOT_1
    sta g_bullet_type, y
    lda #INVADER_SHOT_VEL_X     ; -22 px/frame (half of PLAYER_SHOT_SPEED = 45)
    sta g_bullet_vel_x, y
    lda #0
    sta g_bullet_vel_y, y
    ldx g_energy_cycle_idx
    lda g_energy_colors, x
    sta g_bullet_color, y
    lda #SFX_ENEMY_SHOT
    jsr sound_play_sfx
    ldx s_enemy_slot_temp
    rts
