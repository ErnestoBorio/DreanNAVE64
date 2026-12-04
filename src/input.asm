; ==============================================================================
; INPUT.ASM - CIA1 Joystick Port 2 & Keyboard Matrix Scanning Subsystem
; ==============================================================================
; Target: Commodore 64
; Assembler: ACME 6502 Assembler
; ==============================================================================
; INPUT MAPPINGS SUPPORTED:
; 1. Joystick Port 2 ($DC00): Configured for vertical TATE play:
;    - Up = Forward towards enemies (+X)
;    - Down = Backward away from enemies (-X)
;    - Left = TATE Left (-Y)
;    - Right = TATE Right (+Y)
;    - Fire button = Fire laser
; 2. Horizontal Mode Key Set (R-D-F-G):
;    - R = Move Up   (Column 2, Row PB1)
;    - D = Move Left (Column 2, Row PB2)
;    - F = Move Down (Column 2, Row PB5)
;    - G = Move Right (Column 3, Row PB2)
; 3. TATE Mode Key Set (U-H-J-K):
;    - H = Move Up   (Column 3, Row PB5)
;    - J = Move Left (Column 4, Row PB2)
;    - K = Move Down (Column 4, Row PB5)
;    - U = Move Right (Column 3, Row PB6)
; 4. Fire Keys (Left & Right Handed Controls):
;    - 'Z' (Column 1, Row PB4) - Left side (pairs naturally with right hand steering U-H-J-K)
;    - 'P' (Column 5, Row PB1) - Right side (pairs naturally with left hand steering R-D-F-G)
;
; SINGLE-SHOT (EDGE-DETECTION) FIRING LOGIC:
; - g_input_fire: Level-triggered (1 as long as fire key/button is held down)
; - g_input_fire_pressed: Edge-triggered (1 ONLY on initial keydown frame)
;   Evaluated as: g_input_fire_pressed = current_fire AND (NOT previous_fire)
; ==============================================================================

; ------------------------------------------------------------------------------
; Input State RAM Variables: Frame-cleared (0..8)
; ------------------------------------------------------------------------------
g_input_up:            !byte 0   ; 0:  1 = Move Up active, 0 = Inactive
g_input_down:          !byte 0   ; 1:  1 = Move Down active, 0 = Inactive
g_input_left:          !byte 0   ; 2:  1 = Move Left active, 0 = Inactive
g_input_right:         !byte 0   ; 3:  1 = Move Right active, 0 = Inactive
g_input_fire:          !byte 0   ; 4:  1 = Fire button held down (level-triggered)
g_input_fire_pressed:  !byte 0   ; 5:  1 = Fire button newly pressed (edge-triggered)
s_col2_active:         !byte 0   ; 6:  1 = Horizontal Column 2 active (R, D, F)
s_col4_active:         !byte 0   ; 7:  1 = TATE Column 4 active (J, K)
s_current_debug_key:   !byte 0   ; 8:  1 = Spawn Enemy 1..8, 9 = Clear

; Frame-preserved State Variables (9..13)
s_prev_fire:           !byte 0   ; 9:  Previous frame fire state (used for edge-detection)
s_prev_debug_key:      !byte 0   ; 10: Previous frame debug key (edge detector)
g_debug_border_timer:  !byte 0   ; 11: Countdown frames for border flash feedback
s_scan_portb:          !byte 0   ; 12: Saved Port B reading to prevent register clobbering
s_prev_f3_key:         !byte 0   ; 13: Previous frame Shift+F3 state (edge detector)
s_joy2_active:         !byte 0   ; 14: 1 if Joystick Port 2 is actively grounding PA0..PA4

; ==============================================================================
; Subroutine: input_init
; Purpose: Initializes CIA1 I/O port direction registers and resets state variables.
; ==============================================================================
input_init:
    lda #$00
    sta CIA1_DIR_A      ; Port A = Input mode
    sta CIA1_DIR_B      ; Port B = Input mode

    ldx #14
-   sta g_input_up, x
    dex
    bpl -
    rts

; ==============================================================================
; Subroutine: input_update
; Purpose: Scans keyboard matrix supporting simultaneous Horizontal (RDFG) and
;          TATE (UHJK) key sets with hardware matrix de-ghosting, isolates
;          Joystick Port 2 from crosstalk, and evaluates single-shot fire.
; ==============================================================================
input_update:
    ; Update debug border flash timer
    lda g_debug_border_timer
    beq +
    dec g_debug_border_timer
    bne +
    lda #COLOR_BLACK
    sta VIC_BORDER_COLOR
+
    ; 1. Reset frame input flags to 0 (inactive)
    lda #$00
    ldx #8
-   sta g_input_up, x
    dex
    bpl -

    ; --------------------------------------------------------------------------
    ; Step 0: Detect if Joystick Port 2 is actively grounding PA0..PA4.
    ; When Joy 2 is pressed, PA0..PA4 crosstalk can falsely pull PB4 low during
    ; keyboard column scans and trigger DEBUG_BUILD 'C' (clear) or 'B' (boss)!
    ; --------------------------------------------------------------------------
    lda #$00
    sta CIA1_DIR_A
    sta CIA1_DIR_B
    lda CIA1_DATA_A
    and #$1f
    eor #$1f                    ; 0 = idle, non-zero = Joy 2 grounding PA0..PA4
    sta s_joy2_active

    ; --------------------------------------------------------------------------
    ; Step 1: Scan Keyboard Matrix (Supports Full 8-Way Diagonals & De-Ghosting)
    ; --------------------------------------------------------------------------
    ; Configure Port A as outputs ($FF) to drive columns (Port B is already $00)
    lda #$ff
    sta CIA1_DIR_A

    ; --- Column 7 ($7F = %01111111): Shortcuts '1' (PB0), '2' (PB3) ---
    lda #$7f
    sta CIA1_DATA_A     ; Pull Column 7 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    sta s_scan_portb
!ifdef DEBUG_BUILD {
    lda #1
    jsr check_col_shortcuts
}

    ; --- Column 2 ($FB = %11111011): 'R' (PB1), 'D' (PB2), 'F' (PB5), '5' (PB0), '6' (PB3), 'C' (PB4) ---
    lda #$fb
    sta CIA1_DATA_A     ; Pull Column 2 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    sta s_scan_portb

    ; Check 'R' (PB1)
    and #$02            ; Bit 1: 'R' (Move Up: 0 = pressed)
    bne +
    inc g_input_up
    inc s_col2_active   ; Flag Column 2 active
+   lda s_scan_portb
    and #$04            ; Bit 2: 'D' (Move Left: 0 = pressed)
    bne +
    inc g_input_left
    inc s_col2_active   ; Flag Column 2 active
+   lda s_scan_portb
    and #$20            ; Bit 5: 'F' (Move Down: 0 = pressed)
    bne +
    inc g_input_down
    inc s_col2_active   ; Flag Column 2 active
+
!ifdef DEBUG_BUILD {
    lda s_scan_portb
    and #$10            ; Bit 4: 'C' (0 = pressed) -> Clear all enemies
    bne +
    lda #11
    sta s_current_debug_key
+   lda #5
    jsr check_col_shortcuts
}

    ; --- Column 4 ($EF = %11101111): TATE Keys 'J' (PB2), 'K' (PB5), Debug '9' (PB0) ---
    lda #$ef
    sta CIA1_DATA_A     ; Pull Column 4 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    sta s_scan_portb
    and #$04            ; Bit 2: 'J' (TATE Move Left: 0 = pressed)
    bne +
    inc g_input_left
    inc s_col4_active   ; Flag Column 4 active
+   lda s_scan_portb
    and #$20            ; Bit 5: 'K' (TATE Move Down: 0 = pressed)
    bne +
    inc g_input_down
    inc s_col4_active   ; Flag Column 4 active
+
!ifdef DEBUG_BUILD {
    lda s_scan_portb
    lsr                 ; Bit 0: '9' (0 = pressed) -> Spawn Saturn (Archetype 9)
    bcs +
    lda #9
    sta s_current_debug_key
+   lda s_scan_portb
    and #$08            ; Bit 3: '0' (0 = pressed) -> Spawn Space Invader (Archetype 10)
    bne +
    lda #12
    sta s_current_debug_key
+
}

    ; --- Column 3 ($F7 = %11110111): Shared 'G', 'H', 'U', '7' (PB0), '8' (PB3) ---
    ; De-ghosting:
    ; 1) 'G' (Horizontal Right) is suppressed if Column 4 (J, K) is active,
    ;    preventing H+J+K in TATE mode from ghosting G and freezing controls.
    ; 2) 'H' (TATE Up) and 'U' (TATE Right) are suppressed if Column 2 (R, D, F) is active,
    ;    preventing D+F+G in Horizontal mode from ghosting H and freezing controls.
    lda #$f7
    sta CIA1_DATA_A     ; Pull Column 3 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    sta s_scan_portb

    ; Check Key 'G': Move Right (Row PB2)
    and #$04            ; Bit 2: 'G' (0 = pressed)
    bne +
    lda s_col4_active   ; If TATE keys (J/K) active, suppress ghost 'G'
    bne +
    inc g_input_right
+   lda s_scan_portb
    ; Check Key 'H': TATE Move Up (Row PB5)
    and #$20            ; Bit 5: 'H' (0 = pressed)
    bne +
    lda s_col2_active   ; If Horizontal keys (R/D/F) active, suppress ghost 'H'
    bne +
    inc g_input_up
+   lda s_scan_portb
    ; Check Key 'U': TATE Move Right (Row PB6)
    and #$40            ; Bit 6: 'U' (0 = pressed)
    bne +
    lda s_col2_active   ; If Horizontal keys (R/D/F) active, suppress 'U'
    bne +
    inc g_input_right
+
!ifdef DEBUG_BUILD {
    lda s_scan_portb
    and #$10            ; Bit 4: 'B' (0 = pressed) -> Trigger Boss Duel
    bne +
    lda #10
    sta s_current_debug_key
+   lda #7
    jsr check_col_shortcuts
}

    ; --- Column 1 ($FD = %11111011): Fire 'Z' (PB4), '3' (PB0), '4' (PB3) ---
    lda #$fd
    sta CIA1_DATA_A     ; Pull Column 1 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    sta s_scan_portb
    and #$10            ; Bit 4: Key 'Z' (0 = pressed)
    bne +
    inc g_input_fire
+
!ifdef DEBUG_BUILD {
    lda #3
    jsr check_col_shortcuts
}

    ; --- Column 5 ($DF = %11011111): Fire Key 'P' (Row PB1) [Right Side Fire] ---
    lda #$df
    sta CIA1_DATA_A     ; Pull Column 5 low
    lda CIA1_DATA_B     ; Read Rows (Port B)
    and #$02            ; Bit 1: Key 'P' (0 = pressed)
    bne +
    inc g_input_fire
+

    ; --------------------------------------------------------------------------
    ; Check Shift + F3 Shortcut (Debug Invincibility Toggle)
    ; F3 is in Column 0 ($FE), Row PB5 (Bit 5 = 0 when pressed)
    ; Shift is either Left Shift (Col 1 $FD, Row PB7) or Right Shift (Col 6 $BF, Row PB4)
    ; --------------------------------------------------------------------------
    ; 1. Check if F3 is pressed (Col 0, PB5)
    lda #$fe
    sta CIA1_DATA_A
    lda CIA1_DATA_B
    and #$20            ; Bit 5: F3 (0 = pressed)
    bne @f3_not_pressed

    ; 2. F3 is pressed. Check if Shift is also held down:
    ; Check Left Shift (Col 1, PB7)
    lda #$fd
    sta CIA1_DATA_A
    lda CIA1_DATA_B
    bpl @shift_f3_held  ; Bit 7 = 0 -> Left Shift pressed!

    ; Check Right Shift (Col 6, PB4)
    lda #$bf
    sta CIA1_DATA_A
    lda CIA1_DATA_B
    and #$10            ; Bit 4 = 0 -> Right Shift pressed!
    beq @shift_f3_held

@f3_not_pressed:
    lda #0
    sta s_prev_f3_key   ; Release edge detector
    jmp @after_shift_f3

@shift_f3_held:
    ; Edge-triggered toggle check
    lda s_prev_f3_key
    bne @after_shift_f3 ; Already held down last frame: wait for release
    lda #1
    sta s_prev_f3_key

    ; Toggle g_player_invincible
    lda g_player_invincible
    eor #$01
    sta g_player_invincible
    beq @invuln_toggled_off

    ; Toggled ON: flash border White/Cyan and play SFX
    lda #COLOR_CYAN
    sta VIC_BORDER_COLOR
    lda #15             ; 15 frames feedback
    sta g_debug_border_timer
    lda #SFX_BONUS
    jsr sound_play_sfx
    jmp @after_shift_f3

@invuln_toggled_off:
    ; Toggled OFF: flash border Red and play SFX
    lda #COLOR_RED
    sta VIC_BORDER_COLOR
    lda #15             ; 15 frames feedback
    sta g_debug_border_timer
    lda #SFX_ENEMY_SHOT
    jsr sound_play_sfx

@after_shift_f3:
    ; Release all column drivers and restore Port A & B to all-inputs
    lda #$ff
    sta CIA1_DATA_A     ; Release driven lines high
    lda #$00
    sta CIA1_DIR_A      ; Port A = all inputs
    sta CIA1_DIR_B      ; Port B = all inputs

    ; --------------------------------------------------------------------------
    ; Step 2: Read Joystick Port 2 ($DC00) - Only if no keyboard keys are active
    ; Prevents keyboard switch closure crosstalk on shared CIA1 lines from
    ; injecting phantom joystick inputs that cancel out player movement.
    ; --------------------------------------------------------------------------
    lda g_input_up
    ora g_input_down
    ora g_input_left
    ora g_input_right
    ora g_input_fire
    bne @skip_joystick  ; If keyboard is in use, skip reading Joystick Port 2

    lda CIA1_DATA_A     ; Read Joystick Port 2 (Bits are 0 when pressed, 1 when unpressed)

    ; --------------------------------------------------------------------------
    ; TATE Vertical Joystick Mapping:
    ; Monitor/screen is rotated 90 degrees CCW (or player sits facing vertical display).
    ; - Physical JOY UP    -> Points towards enemy spawn (TATE Up / Horiz Right: +X)
    ; - Physical JOY DOWN  -> Points towards player bottom (TATE Down / Horiz Left: -X)
    ; - Physical JOY LEFT  -> Points towards TATE Left (Horiz Up: -Y)
    ; - Physical JOY RIGHT -> Points towards TATE Right (Horiz Down: +Y)
    ; --------------------------------------------------------------------------
@check_joy_up:
    lsr                 ; Shift Bit 0 (Physical Up) into Carry flag
    bcs @check_joy_down
    inc g_input_right   ; TATE Move Up (+X: towards enemy arrival)

@check_joy_down:
    lsr                 ; Shift Bit 1 (Physical Down) into Carry flag
    bcs @check_joy_left
    inc g_input_left    ; TATE Move Down (-X: back towards player retreat)

@check_joy_left:
    lsr                 ; Shift Bit 2 (Physical Left) into Carry flag
    bcs @check_joy_right
    inc g_input_up      ; TATE Move Left (-Y)

@check_joy_right:
    lsr                 ; Shift Bit 3 (Physical Right) into Carry flag
    bcs @check_joy_fire
    inc g_input_down    ; TATE Move Right (+Y)

@check_joy_fire:
    lsr                 ; Shift Bit 4 (Fire button) into Carry flag
    bcs @skip_joystick
    inc g_input_fire

@skip_joystick:
    ; --------------------------------------------------------------------------
    ; Step 3: Opposing Direction Cancellation
    ; Prevents simultaneous Up+Down or Left+Right from deadlocking movement.
    ; Diagonals (e.g. Up+Left, Up+Right, Down+Left, Down+Right) are fully preserved!
    ; --------------------------------------------------------------------------
    lda g_input_up
    beq +
    lda g_input_down
    beq +
    lda #0
    sta g_input_up
    sta g_input_down
+
    lda g_input_left
    beq +
    lda g_input_right
    beq +
    lda #0
    sta g_input_left
    sta g_input_right
+

    ; --------------------------------------------------------------------------
    ; Step 4: Compute Edge-Triggered Single-Shot Fire (fire_pressed)
    ; --------------------------------------------------------------------------
    lda g_input_fire
    beq @no_fire_pressed

    lda s_prev_fire
    bne @done_edge

    lda #$01
    sta g_input_fire_pressed
    jmp @done_edge

@no_fire_pressed:
    lda #$00
    sta g_input_fire_pressed

@done_edge:
    lda g_input_fire
    sta s_prev_fire

    ; --------------------------------------------------------------------------
    ; Step 5: Evaluate Edge-Triggered Spawn Shortcuts (Keys 1..8, C=Clear, B=Boss)
    ; --------------------------------------------------------------------------
!ifdef DEBUG_BUILD {
    lda s_current_debug_key
    beq @no_debug_key
    cmp s_prev_debug_key
    beq @debug_eval_done
    sta s_prev_debug_key

    ; Only trigger spawn/clear/boss during active gameplay!
    ldx g_game_state
    cpx #STATE_PLAYING
    bne @debug_eval_done

    cmp #11                     ; Key 'C': Clear all enemies (disabled during boss duel & Joy2 crosstalk)
    bne +
    lda s_joy2_active
    bne @debug_eval_done
    lda g_boss_duel_active
    bne @debug_eval_done
    jsr enemies_clear_all
    jmp @debug_eval_done

+   cmp #10                     ; Key 'B': Trigger Boss Duel (suppress on Joy2 crosstalk)
    bne +
    lda s_joy2_active
    bne @debug_eval_done
    lda #0
    sta g_boss_duel_active
    sta g_boss_meta_type
    sta g_boss_entering
    sta g_boss_warp_flags
    sta g_boss_hit_streak
    sta g_boss_break_timer
    jsr enemies_clear_minors_for_boss
    lda #80                     ; 80-frame boss warning flash & siren
    sta g_boss_warning_timer
    lda #SFX_SIREN
    jsr sound_play_sfx
    jmp @debug_eval_done

+   cmp #12                     ; Key '0': Spawn Space Invader (Archetype 10)
    bne +
    lda #ARCHETYPE_INVADER
+   ; Key 1..9 directly passes Archetype 1..9 (9 = Saturn, 10 = Space Invader)
    jsr enemies_spawn_archetype
    jmp @debug_eval_done

@no_debug_key:
    lda #0
    sta s_prev_debug_key

@debug_eval_done:
}
    rts

!ifdef DEBUG_BUILD {
; ==============================================================================
; Helper Subroutine: check_col_shortcuts
; Input: A = base shortcut number (1, 3, 5, 7)
; Uses: s_scan_portb (current Port B reading)
; Checks PB0 (digit A) and PB3 (digit A+1)
; ==============================================================================
check_col_shortcuts:
    pha
    lda s_scan_portb
    lsr                         ; Carry = Bit 0 (0 = pressed)
    bcs +
    pla
    sta s_current_debug_key
    rts
+   lda s_scan_portb
    and #$08                    ; Bit 3 (0 = pressed)
    bne +
    pla
    clc
    adc #1
    sta s_current_debug_key
    rts
+   pla
    rts
}
