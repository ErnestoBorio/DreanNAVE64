; ==============================================================================
; C64_HARDWARE.ASM - Commodore 64 Hardware Registers & Equates
; ==============================================================================
; Target: Commodore 64 (MOS 6510 CPU, VIC-II 6567/8562 NTSC, CIA 6526 x2, SID 6581/8580)
; Assembler: ACME 6502 Assembler
; ==============================================================================

; ------------------------------------------------------------------------------
; VIC-II Registers ($D000 - $D02E)
; ------------------------------------------------------------------------------
VIC_SPR0_X          = $d000     ; Sprite 0 X coordinate (bits 0-7)
VIC_SPR0_Y          = $d001     ; Sprite 0 Y coordinate (bits 0-7)
VIC_SPR1_X          = $d002     ; Sprite 1 X coordinate (bits 0-7)
VIC_SPR1_Y          = $d003     ; Sprite 1 Y coordinate (bits 0-7)
VIC_SPR2_X          = $d004     ; Sprite 2 X coordinate (bits 0-7)
VIC_SPR2_Y          = $d005     ; Sprite 2 Y coordinate (bits 0-7)
VIC_SPR3_X          = $d006     ; Sprite 3 X coordinate (bits 0-7)
VIC_SPR3_Y          = $d007     ; Sprite 3 Y coordinate (bits 0-7)
VIC_SPR4_X          = $d008     ; Sprite 4 X coordinate (bits 0-7)
VIC_SPR4_Y          = $d009     ; Sprite 4 Y coordinate (bits 0-7)
VIC_SPR5_X          = $d00a     ; Sprite 5 X coordinate (bits 0-7)
VIC_SPR5_Y          = $d00b     ; Sprite 5 Y coordinate (bits 0-7)
VIC_SPR6_X          = $d00c     ; Sprite 6 X coordinate (bits 0-7)
VIC_SPR6_Y          = $d00d     ; Sprite 6 Y coordinate (bits 0-7)
VIC_SPR7_X          = $d00e     ; Sprite 7 X coordinate (bits 0-7)
VIC_SPR7_Y          = $d00f     ; Sprite 7 Y coordinate (bits 0-7)
VIC_SPR_MSB         = $d010     ; Most Significant Bit (bit 8) for Sprite X coordinates (0-7)
VIC_CTRL1           = $d011     ; Control register 1 (Bit 7 = Raster Bit 8, Bit 4 = Screen Blank)
VIC_RASTER          = $d012     ; Current raster line counter (Bits 0-7)
VIC_SPR_ENABLE      = $d015     ; Sprite enable register (1 bit per sprite)
VIC_CTRL2           = $d016     ; Control register 2 (Bits 0-2 = X scroll, Bit 3 = 38/40 cols)
VIC_SPR_EXP_Y       = $d017     ; Sprite vertical expansion (1 = 2x height)
VIC_MEM_SETUP       = $d018     ; Memory setup (Bits 4-7 = Screen RAM, Bits 1-3 = Charset)
VIC_IRQ_FLAGS       = $d019     ; Interrupt flags register (Write 1 to clear)
VIC_IRQ_ENABLE      = $d01a     ; Interrupt mask register (Bit 0 = Raster IRQ)
VIC_SPR_PRIORITY    = $d01b     ; Sprite to background priority (0 = Foreground)
VIC_SPR_MULTICOLOR  = $d01c     ; Sprite multicolor mode enable (1 = Multicolor)
VIC_SPR_EXP_X       = $d01d     ; Sprite horizontal expansion (1 = 2x width)
VIC_SPR_COLL_SPR    = $d01e     ; Sprite-to-sprite collision latch
VIC_SPR_COLL_BG     = $d01f     ; Sprite-to-background collision latch
VIC_BORDER_COLOR    = $d020     ; Border color register (0-15)
VIC_BG_COLOR0       = $d021     ; Background color 0 register (0-15)
VIC_BG_COLOR1       = $d022     ; Background color 1
VIC_BG_COLOR2       = $d023     ; Background color 2
VIC_BG_COLOR3       = $d024     ; Background color 3
VIC_SPR_MC0         = $d025     ; Shared sprite multicolor 0
VIC_SPR_MC1         = $d026     ; Shared sprite multicolor 1
VIC_SPR0_COLOR      = $d027     ; Sprite 0 individual color
VIC_SPR1_COLOR      = $d028     ; Sprite 1 individual color
VIC_SPR2_COLOR      = $d029     ; Sprite 2 individual color
VIC_SPR3_COLOR      = $d02a     ; Sprite 3 individual color
VIC_SPR4_COLOR      = $d02b     ; Sprite 4 individual color
VIC_SPR5_COLOR      = $d02c     ; Sprite 5 individual color
VIC_SPR6_COLOR      = $d02d     ; Sprite 6 individual color
VIC_SPR7_COLOR      = $d02e     ; Sprite 7 individual color

; ------------------------------------------------------------------------------
; CIA 1 Registers ($DC00 - $DC0F) - Keyboard Matrix & Joystick Port 2
; ------------------------------------------------------------------------------
CIA1_DATA_A         = $dc00     ; Port A Data (Joystick 2 read / Keyboard column select)
CIA1_DATA_B         = $dc01     ; Port B Data (Joystick 1 read / Keyboard row read)
CIA1_DIR_A          = $dc02     ; Port A Data Direction Register (0 = Input, 1 = Output)
CIA1_DIR_B          = $dc03     ; Port B Data Direction Register
CIA1_ICR            = $dc0d     ; Interrupt Control Register (Read = Ack, Write = Mask)
CIA1_CRA            = $dc0e     ; Control Register A (Timer A control)
CIA1_CRB            = $dc0f     ; Control Register B (Timer B control)

; ------------------------------------------------------------------------------
; CIA 2 Registers ($DD00 - $DD0F) - VIC-II Bank & RS-232 / NMI
; ------------------------------------------------------------------------------
CIA2_DATA_A         = $dd00     ; Port A Data (Bits 0-1 = VIC-II Bank select)
CIA2_DIR_A          = $dd02     ; Port A Data Direction
CIA2_ICR            = $dd0d     ; Interrupt Control Register (NMI control)
CIA2_CRA            = $dd0e     ; Control Register A
CIA2_CRB            = $dd0f     ; Control Register B

; ------------------------------------------------------------------------------
; Standard Memory Pointers & System Vectors
; ------------------------------------------------------------------------------
SCREEN_RAM          = $0400     ; Screen text RAM (40 cols x 25 rows = 1000 bytes)
COLOR_RAM           = $d800     ; Color RAM (4-bit nibbles: $D800 - $DBE7)
SPRITE_PTRS         = $07f8     ; Sprite Data Pointers for Sprites 0-7 ($07F8 - $07FF)
IRQ_VECTOR          = $0314     ; Hardware Maskable Interrupt vector ($0314 - $0315)
NMI_VECTOR          = $0318     ; Hardware Non-Maskable Interrupt vector ($0318 - $0319)

; ------------------------------------------------------------------------------
; C64 Standard Color Palette (0 - 15)
; ------------------------------------------------------------------------------
COLOR_BLACK         = 0
COLOR_WHITE         = 1
COLOR_RED           = 2
COLOR_CYAN          = 3
COLOR_PURPLE        = 4
COLOR_GREEN         = 5
COLOR_BLUE          = 6
COLOR_YELLOW        = 7
COLOR_ORANGE        = 8
COLOR_BROWN         = 9
COLOR_LIGHT_RED     = 10
COLOR_DARK_GRAY     = 11
COLOR_MEDIUM_GRAY   = 12
COLOR_LIGHT_GREEN   = 13
COLOR_LIGHT_BLUE    = 14
COLOR_LIGHT_GRAY    = 15

; ------------------------------------------------------------------------------
; Screen & Playfield Coordinate Constants (NTSC C64)
; ------------------------------------------------------------------------------
SPRITE_MIN_X        = 24        ; Left visible border edge
SPRITE_MAX_X        = 320       ; Right visible border edge (16-bit: High=1, Low=64)
SPRITE_MIN_Y        = 50        ; Top visible border edge (sprites pass over Row 0 HUD)
SPRITE_MAX_Y        = 240       ; Bottom visible border edge

; ------------------------------------------------------------------------------
; KERNAL Jump Table & Operating System Variables
; ------------------------------------------------------------------------------
KERNAL_SCNKEY       = $ff9f     ; Scan keyboard matrix
KERNAL_READST       = $ffb7     ; Read I/O status word
KERNAL_SETLFS       = $ffba     ; Set logical file parameters
KERNAL_SETNAM       = $ffbd     ; Set filename parameters
KERNAL_OPEN         = $ffc0     ; Open logical file
KERNAL_CLOSE        = $ffc3     ; Close logical file
KERNAL_CHKIN        = $ffc6     ; Set input channel
KERNAL_CLRCHN       = $ffcc     ; Restore default I/O channels
KERNAL_CHRIN        = $ffcf     ; Read byte from input channel
KERNAL_LOAD         = $ffd5     ; Load RAM from device
KERNAL_SAVE         = $ffd8     ; Save RAM to device
KERNAL_GETIN        = $ffe4     ; Get character from keyboard buffer
KERNAL_MSGFLG       = $009d     ; KERNAL message control flag ($80 = suppress errors)
KERNAL_LAST_KEY     = $00c5     ; Matrix code of current pressed key ($40 = none)
KERNAL_KEY_BUF_LEN  = $00c6     ; Number of characters currently in keyboard buffer
KERNAL_SHIFT_FLAGS  = $028d     ; Shift/Ctrl/C= modifier flags (Bit 0 = Shift)


; ------------------------------------------------------------------------------
; KERNAL Keyboard Matrix Codes ($00C5)
; ------------------------------------------------------------------------------
KEY_CODE_NONE       = $40       ; 64: No key held
KEY_CODE_R          = $11       ; 17: 'R' key (Move Up)
KEY_CODE_D          = $12       ; 18: 'D' key (Move Left)
KEY_CODE_F          = $15       ; 21: 'F' key (Move Down)
KEY_CODE_G          = $1a       ; 26: 'G' key (Move Right)
KEY_CODE_H          = $1d       ; 29: 'H' key (TATE Up)
KEY_CODE_J          = $22       ; 34: 'J' key (TATE Left)
KEY_CODE_K          = $25       ; 37: 'K' key (TATE Down)
KEY_CODE_U          = $1e       ; 30: 'U' key (TATE Right)
KEY_CODE_SPACE      = $3c       ; 60: Spacebar (Fire)
KEY_CODE_LSHIFT     = $0f       ; 15: Left Shift (Fire)
KEY_CODE_RSHIFT     = $34       ; 52: Right Shift (Fire)

; ------------------------------------------------------------------------------
; Enemy & Virtual Sprite Limits
; ------------------------------------------------------------------------------
MAX_ENEMIES         = 12        ; 12 free-roaming enemy ships (0..11)
MAX_ENEMY_BULLETS   = 4         ; 4 free-flying aimed bullets (0..3)
MAX_VIRTUAL_SPRITES = 19        ; 12 enemies + 4 bullets + 1 bonus (Virtual 16) + 1 bonus spark (Virtual 17) + 1 player spark (Virtual 18)

!ifdef NTSC_BUILD {
POST_BOSS_BREAK_FRAMES = 180    ; 180 frames = 3.0 seconds at 60 Hz NTSC
BOMB_BREAK_FRAMES      = 120    ; 120 frames = 2.0 seconds at 60 Hz NTSC
} else {
POST_BOSS_BREAK_FRAMES = 150    ; 150 frames = 3.0 seconds at 50 Hz PAL
BOMB_BREAK_FRAMES      = 100    ; 100 frames = 2.0 seconds at 50 Hz PAL
}

; ------------------------------------------------------------------------------
; SID Sound Chip Registers ($D400 - $D41C)
; ------------------------------------------------------------------------------
SID_BASE            = $d400

; Voice 1 Registers ($D400 - $D406)
SID_V1_FREQ_LO      = $d400     ; Voice 1 Frequency Low
SID_V1_FREQ_HI      = $d401     ; Voice 1 Frequency High
SID_V1_PW_LO        = $d402     ; Voice 1 Pulse Width Low
SID_V1_PW_HI        = $d403     ; Voice 1 Pulse Width High
SID_V1_CTRL         = $d404     ; Voice 1 Control Register
SID_V1_AD           = $d405     ; Voice 1 Attack / Decay
SID_V1_SR           = $d406     ; Voice 1 Sustain / Release

; Voice 2 Registers ($D407 - $D40D)
SID_V2_FREQ_LO      = $d407     ; Voice 2 Frequency Low
SID_V2_FREQ_HI      = $d408     ; Voice 2 Frequency High
SID_V2_PW_LO        = $d409     ; Voice 2 Pulse Width Low
SID_V2_PW_HI        = $d40a     ; Voice 2 Pulse Width High
SID_V2_CTRL         = $d40b     ; Voice 2 Control Register
SID_V2_AD           = $d40c     ; Voice 2 Attack / Decay
SID_V2_SR           = $d40d     ; Voice 2 Sustain / Release

; Voice 3 Registers ($D40E - $D414)
SID_V3_FREQ_LO      = $d40e     ; Voice 3 Frequency Low
SID_V3_FREQ_HI      = $d40f     ; Voice 3 Frequency High
SID_V3_PW_LO        = $d410     ; Voice 3 Pulse Width Low
SID_V3_PW_HI        = $d411     ; Voice 3 Pulse Width High
SID_V3_CTRL         = $d412     ; Voice 3 Control Register
SID_V3_AD           = $d413     ; Voice 3 Attack / Decay
SID_V3_SR           = $d414     ; Voice 3 Sustain / Release

; Filter & Volume Registers ($D415 - $D418)
SID_FLT_CUT_LO      = $d415     ; Filter Cutoff Low
SID_FLT_CUT_HI      = $d416     ; Filter Cutoff High
SID_FLT_CTRL        = $d417     ; Filter Resonance & Voice Routing
SID_MODE_VOL        = $d418     ; Filter Mode & Master Volume (0-15)

; SID Control Register Bitflags
SID_GATE            = $01       ; Bit 0: 1 = Start Attack/Decay/Sustain, 0 = Release
SID_SYNC            = $02       ; Bit 1: Synchronize oscillator with predecessor
SID_RING            = $04       ; Bit 2: Ring modulation with predecessor
SID_TEST            = $08       ; Bit 3: Test bit (resets oscillator)
SID_TRIANGLE        = $10       ; Bit 4: Triangle waveform
SID_SAWTOOTH        = $20       ; Bit 5: Sawtooth waveform
SID_PULSE           = $40       ; Bit 6: Pulse / Square waveform
SID_NOISE           = $80       ; Bit 7: White Noise waveform


