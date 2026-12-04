; ==============================================================================
; MAIN.ASM - Drean NAVE 64 Main Entry Point & Core Frame Loop
; ==============================================================================
; Target: Commodore 64 (PAL 50 Hz / NTSC 60 Hz)
; Assembler: ACME 6502 Assembler
; Output: bin/dnave64_pal.d64 or bin/dnave64_ntsc.d64
; ==============================================================================

!ifdef NTSC_BUILD {
FPS_RATE            = 60        ; 60 frames/sec (60 Hz NTSC)
} else {
FPS_RATE            = 50        ; 50 frames/sec (50 Hz PAL)
}

* = $0801

; ------------------------------------------------------------------------------
; Standard Commodore 64 BASIC Header Stub: 10 SYS 2064 ($0810)
; ------------------------------------------------------------------------------
    !byte $0b, $08, $0a, $00, $9e, $32, $30, $36, $34, $00, $00, $00

; ==============================================================================
; Main Entry Point ($0810 = 2064)
; ==============================================================================
* = $0810

start:
    ; 1. Disable 6502 Maskable Interrupts during all setup
    sei

    ; Ensure standard C64 Memory Configuration ($0001 = $37: KERNAL ROM + BASIC + I/O)
    lda #$37
    sta $0001

    ; 2. Stop CIA Timers
    lda #$00
    sta CIA1_CRA
    sta CIA1_CRB
    sta CIA2_CRA
    sta CIA2_CRB

    ; 3. Disable CIA1 IRQs and CIA2 NMIs
    lda #$7f
    sta CIA1_ICR
    sta CIA2_ICR
    bit CIA1_ICR                ; Acknowledge any pending CIA1 IRQs
    bit CIA2_ICR                ; Acknowledge any pending CIA2 NMIs

    ; 4. Disable all VIC-II hardware interrupts and acknowledge flags
    lda #$00
    sta VIC_IRQ_ENABLE          ; Disable raster, sprite-sprite, sprite-bg interrupts ($D01A = 0)
    lda #$ff
    sta VIC_IRQ_FLAGS           ; Acknowledge any pending VIC-II IRQ flags ($D019 = $FF)
    bit VIC_SPR_COLL_SPR        ; Clear Sprite-Sprite collision latch ($D01E)
    bit VIC_SPR_COLL_BG         ; Clear Sprite-Background collision latch ($D01F)

    ; 5. Point RAM IRQ ($0314) and NMI ($0318) vectors
    lda #<irq_line_45
    sta IRQ_VECTOR + 0
    lda #>irq_line_45
    sta IRQ_VECTOR + 1

    lda #<safe_nmi
    sta NMI_VECTOR + 0
    lda #>safe_nmi
    sta NMI_VECTOR + 1

    ; 6. Set screen border and background to high-contrast black
    lda #COLOR_BLACK
    sta VIC_BORDER_COLOR
    sta VIC_BG_COLOR0

    ; 6. Clear Screen RAM ($0400) with space ($20) and Color RAM ($D800) with White
    ldx #0
@clear_screen_loop:
    lda #$20                    ; Space character ($20 = blank)
    sta SCREEN_RAM + 0, x
    sta SCREEN_RAM + 256, x
    sta SCREEN_RAM + 512, x
    sta SCREEN_RAM + 744, x
    lda #COLOR_WHITE
    sta COLOR_RAM + 0, x
    sta COLOR_RAM + 256, x
    sta COLOR_RAM + 512, x
    sta COLOR_RAM + 744, x
    inx
    bne @clear_screen_loop

    ; 7. Initialize all game subsystems
    jsr sound_init
    jsr game_timer_init
    jsr input_init
    jsr starfield_init
    jsr player_init
    jsr weapons_init
    jsr enemies_init
    jsr collisions_init
    jsr powerups_init
    jsr hud_init
    jsr hiscore_init

    ; 1. At boot, first load and display the title screen
    jsr title_enter_bitmap

    ; 2. Before starting the music, try to load highscores; if it fails, create empty file
    jsr hiscore_boot_sync

    ; 3. Initialize game state machine (enters STATE_TITLE and starts attract music)
    jsr gamestate_init

    ; 8. Setup VIC-II Raster Interrupt for 3-lane enemy multiplexer
    sei                         ; Ensure interrupts are masked during setup

    ; Configure VIC-II Raster IRQ
    lda VIC_CTRL1
    and #$7f                    ; Clear raster compare line bit 8 (Line 45 < 256)
    sta VIC_CTRL1

    lda #45                     ; First raster trigger at scanline 45 (Top border)
    sta VIC_RASTER

    lda #$01
    sta VIC_IRQ_ENABLE          ; Enable VIC-II Raster IRQ ($D01A Bit 0 = 1)

    lda #$ff
    sta VIC_IRQ_FLAGS           ; Acknowledge any pending VIC-II IRQ flags

    cli                         ; Enable 6502 maskable interrupts

; ==============================================================================
; Main 60 Hz NTSC Game Loop (Hardware Vertical Blank Synchronization)
; ==============================================================================
main_loop:
    ; Synchronize to the start of Vertical Blank (Scanline 256 / Bottom Border)
    ; Step 1: Wait for any remaining VBLANK/bottom border lines (256..262) from previous frame to wrap
@wait_top:
    lda VIC_CTRL1
    bmi @wait_top       ; Loop while Bit 7 = 1 (lines 256..262)

    ; Step 2: Wait until raster reaches line 256 (Bit 7 becomes 1, bottom border start)
@wait_bottom:
    lda VIC_CTRL1
    bpl @wait_bottom    ; Loop while Bit 7 = 0 (lines 0..255)

    ; 2. Read & Update Input
    jsr input_update

    ; 3. Update Game Elapsed Time Counter (60 Hz NTSC)
    jsr game_timer_update

    ; 4. Update Current Game Flow State Machine
    jsr gamestate_update

    ; 5. Update SID Sound Engine (60 Hz NTSC)
    jsr sound_update

    jmp main_loop

; ==============================================================================
; Raster Interrupt Chain: Static HUD + Fine-Scrolled Playfield + Sprite Multiplexer
; ==============================================================================

; ------------------------------------------------------------------------------
; IRQ 1: Scanline 45 (Top Border)
; Ensures HUD Row 0 (Scanlines 50..57) displays in rock-solid 40-col standard mode.
; ------------------------------------------------------------------------------
irq_line_45:
    lda VIC_IRQ_FLAGS
    and #$01
    beq @not_vic_45
    sta VIC_IRQ_FLAGS

    ; Reset VIC_CTRL2 to standard 40-column unshifted mode ($C8) for HUD Row 0
    lda #$c8
    sta VIC_CTRL2

    ; Schedule next IRQ at scanline 59 (1 scanline after HUD Row 0 text ends at line 58)
    lda #59
    sta VIC_RASTER
    lda #<irq_line_59
    sta IRQ_VECTOR + 0
    lda #>irq_line_59
    sta IRQ_VECTOR + 1

@not_vic_45:
    pla
    tay
    pla
    tax
    pla
    rti

; ------------------------------------------------------------------------------
; IRQ 2: Scanline 59 (1 Scanline below HUD Row 0)
; Switches to 38-column fine-scrolled mode for playfield Rows 1..24, and arms
; the dynamic sprite multiplexer if more than 6 hardware sprites are active.
; ------------------------------------------------------------------------------
irq_line_59:
    lda VIC_IRQ_FLAGS
    and #$01
    beq @not_vic_59
    sta VIC_IRQ_FLAGS

    lda g_game_state
    cmp #STATE_PLAYING
    beq @do_playfield_split
    cmp #STATE_DYING
    beq @do_playfield_split

    ; Not in active gameplay: retain standard 40-col unshifted mode
    lda #$c8
    sta VIC_CTRL2
    jmp @back_to_45

@do_playfield_split:
    ; Apply 40-column mode + fine scroll for playfield rows 1..24
    lda #$c8
    ora g_starfield_fine_x
    sta VIC_CTRL2

    ; Check if mid-frame sprite multiplexer is active
    lda g_multiplexer_active
    beq @back_to_45

    ; Arm first multiplexer raster line (clamp to safe range [64..244])
    lda g_multiplexer_first_raster
    cmp #245
    bcs @back_to_45
    cmp #64
    bcs +
    lda #64
+   sta VIC_RASTER
    lda #<irq_multiplexer
    sta IRQ_VECTOR + 0
    lda #>irq_multiplexer
    sta IRQ_VECTOR + 1
    jmp @exit_59

@back_to_45:
    lda #45
    sta VIC_RASTER
    lda #<irq_line_45
    sta IRQ_VECTOR + 0
    lda #>irq_line_45
    sta IRQ_VECTOR + 1

@exit_59:
@not_vic_59:
    pla
    tay
    pla
    tax
    pla
    rti

; ------------------------------------------------------------------------------
; IRQ 3: Mid-Frame Dynamic Sprite Multiplexer Reload Steps
; Triggered dynamically at each virtual sprite boundary.
; ------------------------------------------------------------------------------
irq_multiplexer:
    lda VIC_IRQ_FLAGS
    and #$01
    beq @not_vic_mux
    sta VIC_IRQ_FLAGS

    jsr multiplexer_irq_step

    ; Check if multiplexer finished all virtual sprites this frame
    lda g_multiplexer_active
    bne @exit_mux

    ; Multiplexing complete: return to scanline 45 for next frame
    lda #45
    sta VIC_RASTER
    lda #<irq_line_45
    sta IRQ_VECTOR + 0
    lda #>irq_line_45
    sta IRQ_VECTOR + 1

@exit_mux:
@not_vic_mux:
    pla
    tay
    pla
    tax
    pla
    rti

; ==============================================================================
; Subroutine: irq_reset_to_top
; Purpose: Resets IRQ vector chain to scanline 45 and restores standard 40-col mode.
; ==============================================================================
irq_reset_to_top:
    sei
    lda #45
    sta VIC_RASTER
    lda #<irq_line_45
    sta IRQ_VECTOR + 0
    lda #>irq_line_45
    sta IRQ_VECTOR + 1
    lda #$c8
    sta VIC_CTRL2
    cli
    rts

; safe_nmi: Handled via RAM vector ($0318). Kernal $FE43 jumps directly to ($0318)
; without pushing registers. We acknowledge CIA2 ICR ($DD0D) and return via RTI.
safe_nmi:
    bit CIA2_ICR
    rti

; ==============================================================================
; Subroutine: game_timer_init
; Purpose: Resets frame counter and elapsed time registers at game start.
; ==============================================================================
game_timer_init:
    lda #0
    sta g_game_time_frames
    sta g_game_time_sec
    sta g_game_time_min
    sta g_game_time_total_sec + 0
    sta g_game_time_total_sec + 1
    rts

; ==============================================================================
; Subroutine: game_timer_update
; Purpose: Advances 60 Hz NTSC frame counter and updates elapsed MM:SS / total seconds.
; ==============================================================================
game_timer_update:
    inc g_game_time_frames
    lda g_game_time_frames
    cmp #FPS_RATE               ; Frames per second (50 in PAL, 60 in NTSC)
    bne @timer_done
    lda #0
    sta g_game_time_frames

    ; Only advance gameplay timeline & wave progression while playing
    lda g_game_state
    cmp #STATE_PLAYING
    bne @timer_done

    ; Increment 16-bit total elapsed seconds
    inc g_game_time_total_sec + 0
    bne +
    inc g_game_time_total_sec + 1

+   ; Increment seconds (0..59)
    inc g_game_time_sec
    lda g_game_time_sec
    cmp #60
    bne @timer_done
    lda #0
    sta g_game_time_sec

    ; Increment minutes (0..255)
    inc g_game_time_min

@timer_done:
    rts

; ------------------------------------------------------------------------------
; Game Elapsed Time State Variables (60 Hz NTSC)
; ------------------------------------------------------------------------------
g_game_time_frames:     !byte 0 ; Current second frame fraction (0..59)
g_game_time_sec:        !byte 0 ; Elapsed seconds of current minute (0..59)
g_game_time_min:        !byte 0 ; Elapsed minutes of current session (0..255)
g_game_time_total_sec:  !word 0 ; Total elapsed seconds (0..65535, ~18.2 hours)

; ------------------------------------------------------------------------------
; Game State Variables
; ------------------------------------------------------------------------------
g_game_over:            !byte 0 ; 1 = Game Over active, 0 = In game
g_game_over_timer:      !byte 0 ; Countdown timer after death (150 frames = 3.0s)

; ==============================================================================
; Include Subsystem Assembly Source Files
; ==============================================================================
!src "src/c64_hardware.asm"
!src "src/input.asm"
!src "src/player.asm"

; Assert that base code fits safely below Title SID Music ($1021)
!if * > $1021 {
    !error "Fatal: Base code exceeded $1021! SID Music collision."
}

; ------------------------------------------------------------------------------
; Title & Attract Mode SID Music: "Rhythm Is a Dancer" ($1021 - $1B81)
; Load = $1021, Init = $1048, Play = $1021 (skips $7E-byte PSID header + load word)
; ------------------------------------------------------------------------------
* = $1021
sid_music_data:
    !bin "assets/Rhythm_Is_a_Dancer.sid", , $7e

; ------------------------------------------------------------------------------
; Low Memory Code Section ($1B82 - $27FF)
; ------------------------------------------------------------------------------
!src "src/starfield.asm"
!src "src/collisions.asm"
!src "src/hud.asm"

; Assert that all executable code and variables fit safely below Charset RAM ($2800)
!if * > $2800 {
    !error "Fatal: Code exceeded $2800! Charset RAM collision."
}

; ------------------------------------------------------------------------------
; VIC-II Custom Starfield Charset Data (2,048 bytes: $2800 - $2FFF)
; ------------------------------------------------------------------------------
* = $2800
!src "src/charset_data.asm"

; Assert that charset data fits safely below Sprite RAM ($3000)
!if * > $3000 {
    !error "Fatal: Charset data exceeded $3000! Sprite RAM collision."
}

; ------------------------------------------------------------------------------
; VIC-II Hardware Sprite Data (41 blocks x 64 bytes = 2,624 bytes: $3000 - $3A3F)
; ------------------------------------------------------------------------------
* = $3000
!src "src/sprites_data.asm"

; Assert that all sprite data fits safely within $3A40
!if * > $3a40 {
    !error "Fatal: Sprite data exceeded $3A40! Sprite collision."
}

; ------------------------------------------------------------------------------
; Main Gameplay Code + Title Bitmap Section ($3A40 - $7FFF)
; ------------------------------------------------------------------------------
* = $3a40
!src "src/weapons.asm"
!src "src/enemies.asm"

title_bitmap_data:
    !bin "assets/title_bitmap.bin"

; Assert that code and bitmap fit safely below Title Screen RAM ($8000)
!if * > $8000 {
    !error "Fatal: Main code and title bitmap exceeded $8000!"
}

; ------------------------------------------------------------------------------
; Powerups, Game Flow, Title, SID Sound & High Score Subsystems ($8400 - $9FFF)
; ------------------------------------------------------------------------------
* = $8400
!src "src/gamestate.asm"
!src "src/powerups.asm"
!src "src/title.asm"
!src "src/sfx.asm"
!src "src/hiscore.asm"

; Assert that sound driver and hiscore fit safely below Title Bitmap Display RAM ($A000)
!if * > $a000 {
    !error "Fatal: Sound driver and hiscore exceeded $A000!"
}

; ------------------------------------------------------------------------------
; Extended Gameplay Subsystems ($C000 - $CFFF Pure C64 Work RAM)
; ------------------------------------------------------------------------------
* = $c000
!src "src/special_enemies.asm"

!if * > $d000 {
    !error "Fatal: Extended code exceeded $D000! I/O RAM collision."
}


