; ===========================================================================
;  FILE : PbFw_Module_SFX.pb
;  NAME : Module SFX [SFX::]
;  DESC : Extended Retro Game Sound Effects Synthesis Engine.
;         Generates classic 8-bit / 16-bit arcade audio effects (Laser, Coin,
;         Explosion, Jump, Damage, Propeller, Doppler Flyby, Naval Cannon,
;         and Machine Gun) in Double-precision using DSP:: and DOSC::.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  0.8 Alpha Relese
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Windows, Linux, macOS)
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

; =====================================================================
; DSP RETRO GAME SOUND GENERATION TEMPLATE
; =====================================================================
; This template demonstrates how to orchestrate your custom 
; oscillator and biquad filter routines to create iconic 8-bit / 16-bit 
; sound effects (Laser Swoosh, Coin Collect, and Low-Pass Noise Explosion).
; =====================================================================

; =================================================================================
; CONCEPTUAL GUIDE: RETRO GAME AUDIO SYNTHESIS & SIGNAL DESIGN
; =================================================================================
; This documentation explains how classic 8-bit and 16-bit arcade/console systems
; (such as the Nintendo NES, Game Boy, Sega Mega Drive, and Commodore 64) 
; synthesized audio waveforms in real-time, and how to replicate those textures 
; using your custom PureBasic Double-precision DSP library.
;
; Since vintage sound chips lacked the memory to stream digital audio files (MP3/WAV),
; sound designers manipulated raw oscillator parameters and primitive filters 
; dynamically to evoke specific physical events.
; =================================================================================
;
; 1. THE CLASSIC LASER SOUND (The "Laser Swoosh" / Sci-Fi Zap)
;    -----------------------------------------------------------------------------
;    * Phenomenon: A bright, biting projectile acoustic effect.
;    * DSP Formula: An ultra-fast downward linear frequency sweep applied to a 
;      highly harmonic wave shape.
;    * Execution: 
;      - Waveform: #Oscillator_Sawtooth or a narrow #Oscillator_Rectangle (Pulse). 
;        These shapes are rich in odd and even harmonics, cutting through a mix.
;      - Parameters: Set StartFreq high (~1500 Hz to 2000 Hz) and plunge instantly 
;        down to a low EndFreq (~60 Hz to 100 Hz).
;      - Timing: Keep the entire block duration extremely tight (~0.10 to 0.18 seconds).
;    * Retro Vibe: Instant "Space Invaders" or "Galaga" style weapon fire.
;
; 2. THE COIN & POWER-UP SOUNDS (The "Arpeggio / Note-Hopping" Trick)
;    -----------------------------------------------------------------------------
;    * Phenomenon: A rewarding, bright acoustic feedback signal indicating a score.
;    * DSP Formula: Instantaneous step-wise pitch progression using precise pulse-width 
;      waveforms without any pitch interpolation or crossfading.
;    * Execution:
;      - Waveform: #Oscillator_Rectangle. 
;        Crucial Trick: Shrink the PulseWidth parameter away from a standard 0.5 
;        square down to ~0.12 or 0.15. This alters the duty cycle, creating a 
;        thin, nasal, metallic "chime" characteristic of the Nintendo Game Boy.
;      - Logic: Render a brief block at a fundamental note (e.g., C5 for 0.05 seconds), 
;        then immediately switch the frequency to a perfect interval harmonic 
;        (e.g., E6 or G6 for 0.20 seconds) without wrapping or phase resetting.
;    * Retro Vibe: Ikonische "Super Mario" coin-collect chimes.
;
; 3. EXPLOSIONS, TREMORS & IMPACTS (Filtered Noise Sweeps)
;    -----------------------------------------------------------------------------
;    * Phenomenon: Low-end destruction, rumble, or tactile impact soundscapes.
;    * DSP Formula: White Noise (random uniform signal data amplitude) processed 
;      by a dynamically closing Biquad Low-Pass Filter.
;    * Execution:
;      - Waveform: A raw white noise buffer (un-interpolated randomized float data).
;      - Logic: Raw noise sounds like high-pitched static or television snow. To turn 
;        it into an explosion, pass it through your IIR Biquad Low-Pass Filter. 
;        Divide your rendering loop into micro-chunks (e.g., 256 samples). For each 
;        chunk, recalculate your filter coefficients, actively sweeping the cutoff 
;        frequency downward from ~1200 Hz (bright crackle) to ~30 Hz (sub-bass rumble).
;      - Amplitude: Concurrently apply a linear or exponential volume envelope decay 
;        over the block duration (~0.5 to 1.0 seconds) so the rumble realistically fades out.
;    * Retro Vibe: Heavy arcade-style explosions, mortar impacts, and seismic thuds.
;
; 4. THE CHIPTUNE ESTHETIC RULES
;    -----------------------------------------------------------------------------
;    * Hard Transitions: Avoid smooth polynomial curves or windowed crossfades when 
;      changing pitches or triggering notes. Vintage hardware changed register values 
;      instantly, creating charming, jagged micro-clicks and raw note transitions.
;    * Digital Clipping & Normalization: Keep your DSP Double-to-Float buffers within 
;      the predictable safe amplitude zones before passing them to LAME to prevent 
;      unwanted harsh non-linear digital clipping, preserving the crisp 8-bit clarity.
; =================================================================================

XIncludeFile "PbFw_Module_DSP.pb"           ; DSP::       Digital Signal Processing
XIncludeFile "PbFw_Module_DOSC.pb"          ; DOSC::      Digital Oscillator

DeclareModule SFX
  EnableExplicit

  Declare.i GenerateCoin(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GenerateLaser(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GenerateExplosion(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
  Declare.i GenerateJump(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GenerateDamage(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GeneratePropeller(Array SoundBuffer.d(1), LengthSamples.i, SampleRate.d, EngineRPM.d)
  Declare.i GenerateFlyby(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, BaseFreq.d, CarSpeedKmh.d, ClosestDistanceMeters.d)
  Declare.i GenerateNavalCannon(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
  Declare.i GenerateMachineGun(Array SoundBuffer.d(1), SampleRate.d, ShotCount.i)
  
  Declare.i GeneratePowerUp(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GenerateSiren(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d)
  Declare.i GenerateTeleport(Array SoundBuffer.d(1), SampleRate.d)
  Declare.i GenerateRetroSnare(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
  
  Declare.i GenerateThunder(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
  Declare.i GenerateWind(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
  Declare.i GenerateUFO(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d)
  Declare.i GenerateGameOver(Array SoundBuffer.d(1), SampleRate.d)

EndDeclareModule

Module SFX
  EnableExplicit
  
  ; ============================================================================
  ; NAME: GenerateLaser
  ; DESC: Synthesizes a classic sci-fi "Laser Swoosh" using a lightning-fast
  ; DESC: downward linear frequency sweep on a sharp Sawtooth oscillator.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to blockSize
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateLaser(Array SoundBuffer.d(1), SampleRate.d)
    Protected SweepState.DOSC::TOscillatorSweepState
    Protected.d durationSecs = 0.15 ; Very short, punchy duration
    Protected.d startFreq    = 1600.0
    Protected.d endFreq      = 80.0
    Protected.i blockSize    = durationSecs * SampleRate
    If blockSize <= 0 : ProcedureReturn 0 : EndIf

    Dim SoundBuffer(blockSize - 1)

    ; Initialize the frequency sweep (Linear works best for that classic sci-fi zap)
    DOSC::Osc_InitSweep(@SweepState, startFreq, endFreq, durationSecs, SampleRate, #False)

    ; Process the block using a sharp Sawtooth wave
    DOSC::OscSweep_ProcessBlock(SoundBuffer(), blockSize, SampleRate, DOSC::#DOSC_Wave_SawTooth, 0.5, @SweepState)
    ProcedureReturn blockSize
  EndProcedure
  
  ; ============================================================================
  ; NAME: GenerateJump
  ; DESC: Synthesizes a classic 8-bit platformer jump sound using a rapid
  ; DESC: upward frequency sweep mimicking the physics of an upward leap.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateJump(Array SoundBuffer.d(1), SampleRate.d)
    Protected SweepState.DOSC::TOscillatorSweepState
    Protected.d durationSecs = 0.16 ; Short, responsive trigger
    Protected.d startFreq    = 140.0  ; Start low
    Protected.d endFreq      = 650.0  ; Sweep into high registers
    Protected.i totalSamples = durationSecs * SampleRate
    If totalSamples <= 0 : ProcedureReturn 0 : EndIf

    Dim SoundBuffer(totalSamples - 1)

    ; Prepare a linear upward sweep
    DOSC::Osc_InitSweep(@SweepState, startFreq, endFreq, durationSecs, SampleRate, #False)

    ; Using Triangle wave yields a softer, iconic 'Mario-like' fluid texture
    DOSC::OscSweep_ProcessBlock(SoundBuffer(), totalSamples, SampleRate, DOSC::#DOSC_Wave_Triangle, 0.5, @SweepState)
    ProcedureReturn totalSamples
  EndProcedure


  ; ============================================================================
  ; NAME: GenerateCoin
  ; DESC: Synthesizes a classic 8-bit coin/power-up chime using rapid step-wise
  ; DESC: pitch hopping (C5 -> E6) on a narrow pulse-width rectangle wave.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateCoin(Array SoundBuffer.d(1), SampleRate.d)
    Protected State.DOSC::TOscillatorState
    Protected.i sampleIndex = 0
    Protected.i I
    
    ; Total duration is 0.25 seconds split into two distinct pitch phases
    Protected.d totalDuration = 0.25
    Protected.i totalSamples  = totalDuration * SampleRate
    Dim SoundBuffer(totalSamples - 1)
    
    ; Part 1: Play a low note (e.g., C5 = 523.25 Hz) for the first 0.05 seconds
    Protected.i part1Samples = 0.05 * SampleRate
    Protected.i part1Length  = part1Samples
    Dim TempBuffer.d(0)
    
    State\Phase = 0.0 ; Reset oscillator phase
    DOSC::Osc_ProcessBlock(TempBuffer(), part1Length, SampleRate, DOSC::#DOSC_Wave_Rectangle, 523.25, 0.15, @State)
    
    ; Copy part 1 into main buffer
    For I = 0 To part1Length - 1
      SoundBuffer(sampleIndex) = TempBuffer(I)
      sampleIndex + 1
    Next
    
    ; Part 2: Play a high note (e.g., E6 = 1318.51 Hz) for the remaining 0.20 seconds
    ; The crisp pitch transition happens instantly without any smoothing/sweeping
    Protected.i part2Length = totalSamples - part1Length
    DOSC::Osc_ProcessBlock(TempBuffer(), part2Length, SampleRate, DOSC::#DOSC_Wave_Rectangle, 1318.51, 0.15, @State)
    
    ; Copy part 2 into main buffer
    For I = 0 To part2Length - 1
      SoundBuffer(sampleIndex) = TempBuffer(I)
      sampleIndex + 1
    Next
    
    ProcedureReturn totalSamples
  EndProcedure


  ; ============================================================================
  ; NAME: GenerateExplosion
  ; DESC: Synthesizes an 8-bit arcade explosion by passing white noise through
  ; DESC: a dynamically closing Biquad Low-Pass filter with linear decay.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(*FilterCoeffs.DSP::TBiquadCoeffs) : Pointer to DSP biquad coefficients
  ; VAR(*FilterState.DSP::TBiquadState) : Pointer to DSP biquad filter state
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateExplosion(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
    Protected.d durationSecs  = 0.6    ; Sustained impact tail
    Protected.d currentCutoff = 1200.0 ; Start with a slightly bright crunch
    Protected.d targetCutoff  = 30.0   ; Fade down to a sub-bass rumble
    Protected.d volumeFactor
    Protected.i totalSamples  = durationSecs * SampleRate
    Protected.i I, chunkIndex, chunkSize = 256, targetIndex
    Protected.d cutoffStep    = (targetCutoff - currentCutoff) / (totalSamples / chunkSize)
    Dim SoundBuffer(totalSamples - 1)
    Dim ChunkBuffer.d(chunkSize - 1)

    ; Outer loop: Process the overall audio stream in small micro-chunks
    For chunkIndex = 0 To (totalSamples / chunkSize) - 1
      ; 1. Generate Raw White Noise uniformly between -1.0 and +1.0
      For I = 0 To chunkSize - 1
        ChunkBuffer(I) = (Random(20000) / 10000.0) - 1.0
      Next

      ; 2. Dynamically recalculate Low-Pass filter coefficients for current cutoff
      DSP::IIR_SetupLowPass(*FilterCoeffs, SampleRate, currentCutoff, 0.707)

      ; 3. Process the noise chunk through the native DSP IIR filter
      DSP::IIR_ProcessBlock(ChunkBuffer(), chunkSize, *FilterCoeffs, *FilterState)

      ; 4. Apply linear volume envelope decay and write to master buffer
      volumeFactor = 1.0 - ((chunkIndex * chunkSize) / totalSamples)
      For I = 0 To chunkSize - 1
        targetIndex = (chunkIndex * chunkSize) + I
        If targetIndex < totalSamples : SoundBuffer(targetIndex) = ChunkBuffer(I) * volumeFactor : EndIf
      Next

      ; Sweep cutoff frequency downward for next chunk
      currentCutoff + cutoffStep
      If currentCutoff < 20.0 : currentCutoff = 20.0 : EndIf
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateDamage
  ; DESC: Synthesizes an 8-bit damage or life-lost sound using 5 stepped,
  ; DESC: descending sawtooth pitch drops with a linear volume fade-out.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateDamage(Array SoundBuffer.d(1), SampleRate.d)
    Protected State.DOSC::TOscillatorState
    Protected.i sampleIndex = 0
    Protected.i I, stepIndex
    
    ; We simulate 5 distinct descending pitch steps to create a retro 'stuttering' breakdown
    Protected.i totalSteps   = 5
    Protected.d stepDuration = 0.05 ; 50ms per pitch step
    Protected.i stepSamples  = stepDuration * SampleRate
    Protected.i totalSamples = totalSteps * stepSamples
    Dim SoundBuffer(totalSamples - 1)
    
    Dim TempBuffer.d(0)
    Protected.d baseFreq = 480.0
    
    For stepIndex = 0 To totalSteps - 1
      ; Progressively lower the pitch for each sequential step
      Protected.d currentFreq = baseFreq - (stepIndex * 90.0)
      If currentFreq < 40.0 : currentFreq = 40.0 : EndIf
      
      ; Reset local oscillator phase to make each pitch step bite hard (retro feel)
      State\Phase = 0.0
      DOSC::Osc_ProcessBlock(TempBuffer(), stepSamples, SampleRate, DOSC::#DOSC_Wave_SawTooth, currentFreq, 0.5, @State)
      
      ; Apply volume attenuation based on the total timeline (fading out)
      For I = 0 To stepSamples - 1
        Protected.d volumeEnvelope = 1.0 - ( (sampleIndex) / totalSamples )
        SoundBuffer(sampleIndex) = TempBuffer(I) * volumeEnvelope
        sampleIndex + 1
      Next
    Next
    
    ProcedureReturn totalSamples
  EndProcedure
  
  ; ============================================================================
  ; NAME: GeneratePropeller
  ; DESC: Synthesizes a continuous aircraft propeller rumble by modulating a
  ; DESC: low-frequency sawtooth engine tone with a 3-blade sine amplitude LFO.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to LengthSamples
  ; VAR(LengthSamples.i) : Desired buffer length in samples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(EngineRPM.d) : Propeller rotation speed in revolutions per minute
  ; RET.i : Total number of generated samples, or 0 on invalid parameters
  ; ============================================================================

  Procedure.i GeneratePropeller(Array SoundBuffer.d(1), LengthSamples.i, SampleRate.d, EngineRPM.d)
    Protected StateEngine.DOSC::TOscillatorState
    Protected StateLFO.DOSC::TOscillatorState
    Protected.i I
    
    If LengthSamples <= 0 Or SampleRate <= 0.0 : ProcedureReturn 0 : EndIf
    
    ; Resize the target array for this audio chunk
    Dim SoundBuffer(LengthSamples - 1)
    
    ; Calculate frequencies based on Engine RPM (Revolutions Per Minute)
    ; 1. The main engine rumble frequency (e.g., 2400 RPM / 60 = 40 Hz base tone)
    Protected.d baseEngineFreq = EngineRPM / 60.0
    
    ; 2. The air-chopping frequency (LFO). Propellers usually have 2-4 blades.
    ;    We multiply the base frequency to simulate multiple blades hitting the air per rotation.
    Protected.d bladeChoppingFreq = baseEngineFreq * 3.0 ; Simulating a 3-blade propeller
    
    ; Allocate temporary buffers for both oscillators
    Dim EngineChunk.d(0)
    Dim LfoChunk.d(0)
    
    ; Generate the raw low-end motor rumble (Sawtooth gives a great mechanical crunch)
    StateEngine\Phase = 0.0
    DOSC::Osc_ProcessBlock(EngineChunk(), LengthSamples, SampleRate, DOSC::#DOSC_Wave_SawTooth, baseEngineFreq, 0.5, @StateEngine)
    
    ; Generate the volume modulation wave (Sine wave mapped to positive values works best)
    StateLFO\Phase = 0.0
    DOSC::Osc_ProcessBlock(LfoChunk(), LengthSamples, SampleRate, DOSC::#DOSC_Wave_Sine, bladeChoppingFreq, 0.5, @StateLFO)
    
    ; Combine the signals directly inside your PureBasic DSP loop
    For I = 0 To LengthSamples - 1
      ; Un-bias the sine LFO from [-1.0, +1.0] to a safe volume multiplier range [0.1, 1.0]
      Protected.d volumeModulator = ((LfoChunk(I) + 1.0) * 0.45) + 0.1
      
      ; Apply the rapid volume chopping onto the low-end engine hum
      SoundBuffer(I) = EngineChunk(I) * volumeModulator
    Next
    
    ProcedureReturn LengthSamples
  EndProcedure
  
  ; ============================================================================
  ; NAME: GenerateFlyby
  ; DESC: Simulates a high-speed racing car passing a stationary listener with
  ; DESC: physical Doppler pitch shifting and inverse-distance volume attenuation.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(DurationSecs.d) : Total flyby duration in seconds
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(BaseFreq.d) : Stationary engine base frequency in Hz (e.g., 80.0)
  ; VAR(CarSpeedKmh.d) : Vehicle speed in kilometers per hour (e.g., 200.0)
  ; VAR(ClosestDistanceMeters.d) : Minimum distance to observer at apex in meters
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateFlyby(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, BaseFreq.d, CarSpeedKmh.d, ClosestDistanceMeters.d)
    Protected StateEngine.DOSC::TOscillatorState
    Protected.i I
    Protected.i totalSamples = DurationSecs * SampleRate
    Dim SoundBuffer(totalSamples - 1)
    
    #SPEED_OF_SOUND = 343.0 ; Speed of sound in meters per second
    Protected.d v_car = (CarSpeedKmh / 3.6) ; Convert km/h to meters per second
    
    ; We simulate the car moving along a straight line from left to right.
    ; At t = 0, the car starts far away. At t = midpoint, it is at the closest distance.
    Protected.d halfDuration = DurationSecs / 2.0
    Protected.d timeStep, t, x, distance, speedVector, volume, currentFreq, phaseInc
    
    ; Local state caching
    Protected.d currentPhase = 0.0
    
    For I = 0 To totalSamples - 1
      ; 1. Calculate the current time 't' relative to the passing apex (t=0 is the exact moment of passing)
      t = (I / SampleRate) - halfDuration
      
      ; 2. Calculate the car's linear position along the track (x)
      x = v_car * t
      
      ; 3. Calculate absolute line-of-sight distance to the observer via Pythagoras
      distance = Sqr((x * x) + (ClosestDistanceMeters * ClosestDistanceMeters))
      
      ; 4. Calculate the speed component directly towards or away from the observer
      ;    This is the dot product projection of the velocity vector
      speedVector = v_car * (x / distance)
      
      ; 5. THE DOPPLER SHIFT FORMULA
      ;    F_observed = F_source * (SpeedOfSound / (SpeedOfSound + SpeedVector))
      currentFreq = BaseFreq * (#SPEED_OF_SOUND / (#SPEED_OF_SOUND + speedVector))
      
      ; 6. DISTANCE ATTENUATION (Inverse Square Law approximation for volume)
      ;    We add 1.0 to prevent division by zero at closest approach
      volume = 1.0 / (1.0 + (distance * 0.1)) 
      
      ; 7. Generate the audio sample (Sawtooth wave gives that perfect aggressive engine buzz)
      phaseInc = currentFreq / SampleRate
      
      ; Replicating your basic Sawtooth formula but applying the dynamic volume envelope
      SoundBuffer(I) = (2.0 * currentPhase - 1.0) * volume
      
      ; Phase wrapping update
      currentPhase + phaseInc
      If currentPhase >= 1.0 : currentPhase - 1.0 : EndIf
    Next
    
    ProcedureReturn totalSamples
  EndProcedure
  
  ; ============================================================================
  ; NAME: GenerateNavalCannon
  ; DESC: Synthesizes a heavy artillery naval cannon blast blending a collapsing
  ; DESC: low-end sine pressure shockwave with filtered gunpowder smoke noise.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(*FilterCoeffs.DSP::TBiquadCoeffs) : Pointer to DSP biquad coefficients
  ; VAR(*FilterState.DSP::TBiquadState) : Pointer to DSP biquad filter state
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateNavalCannon(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
    Protected.d durationSecs  = 1.2    ; Long low-end rumble tail
    Protected.d currentCutoff = 2500.0 ; Piercing muzzle blast bite
    Protected.d targetCutoff  = 25.0   ; Sub-bass sea rumble
    Protected.i totalSamples  = durationSecs * SampleRate
    Protected.i I, chunkIndex, chunkSize = 256, currentTimelineSample, targetIndex
    Protected.d cutoffStep    = (targetCutoff - currentCutoff) / (totalSamples / chunkSize)
    Protected.d sinePhase = 0.0, sineFreq = 180.0, noise, sineComponent, progress, volumeEnvelope
    Dim SoundBuffer(totalSamples - 1)
    Dim ChunkBuffer.d(chunkSize - 1)

    For chunkIndex = 0 To (totalSamples / chunkSize) - 1
      currentTimelineSample = chunkIndex * chunkSize

      ; 1. Combine transient sine pressure punch (first 60 ms) with white noise
      For I = 0 To chunkSize - 1
        noise = (Random(20000) / 10000.0) - 1.0
        sineComponent = 0.0
        If currentTimelineSample < (0.06 * SampleRate)
          sineFreq - 1.5 ; Swift pitch drop for shockwave body
          If sineFreq < 40.0 : sineFreq = 40.0 : EndIf
          sineComponent = Sin(sinePhase * 2.0 * #PI)
          sinePhase + (sineFreq / SampleRate)
          If sinePhase >= 1.0 : sinePhase - 1.0 : EndIf
        EndIf
        ChunkBuffer(I) = (sineComponent * 0.6) + (noise * 0.4)
      Next

      ; 2. Sweep Low-Pass filter cutoff and filter the blast chunk
      DSP::IIR_SetupLowPass(*FilterCoeffs, SampleRate, currentCutoff, 0.8)
      DSP::IIR_ProcessBlock(ChunkBuffer(), chunkSize, *FilterCoeffs, *FilterState)

      ; 3. Apply cubic exponential decay curve for sudden blast falloff
      progress = currentTimelineSample / totalSamples
      volumeEnvelope = Pow(1.0 - progress, 3.0)
      For I = 0 To chunkSize - 1
        targetIndex = currentTimelineSample + I
        If targetIndex < totalSamples : SoundBuffer(targetIndex) = ChunkBuffer(I) * volumeEnvelope : EndIf
      Next

      currentCutoff + cutoffStep
      If currentCutoff < 20.0 : currentCutoff = 20.0 : EndIf
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateMachineGun
  ; DESC: Synthesizes a rhythmic burst of gunfire combining snappy sawtooth
  ; DESC: mechanical bolt clicks with exponentially decaying gunpowder noise.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(ShotCount.i) : Number of sequential rounds fired in the burst
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateMachineGun(Array SoundBuffer.d(1), SampleRate.d, ShotCount.i)
    Protected StateOsc.DOSC::TOscillatorState
    Protected.i I, shot, sampleIndex = 0
    
    Protected.d shotDuration = 0.09  ; Time window for one single bullet report (90ms = rapid fire)
    Protected.i shotSamples  = shotDuration * SampleRate
    Protected.i totalSamples = ShotCount * shotSamples
    Dim SoundBuffer(totalSamples - 1)
    
    Dim SingleShotBuffer.d(shotSamples - 1)
    
    ; Render loop for every sequential bullet fired
    For shot = 0 To ShotCount - 1
      StateOsc\Phase = 0.0 ; Lock phase at zero for every shot to guarantee uniform snappy mechanical crackle
      
      ; Render a very fast cracking engine utilizing your raw Sawtooth or Rectangle algorithm
      ; This simulates the high-velocity metal bolt action snapping forward
      DOSC::Osc_ProcessBlock(SingleShotBuffer(), shotSamples, SampleRate, DOSC::#DOSC_Wave_SawTooth, 320.0, 0.5, @StateOsc)
      
      For I = 0 To shotSamples - 1
        ; Generate a layer of randomized gas expansion powder noise
        Protected.d powderNoise = (Random(20000) / 10000.0) - 1.0
        
        ; Combine raw mechanical sawtooth punch with structural white noise gun-powder gas
        Protected.d mixedSignal = (SingleShotBuffer(I) * 0.5) + (powderNoise * 0.5)
        
        ; Apply a hyper-fast volume decay envelope specific to this single bullet discharge
        Protected.d shotProgress = I / shotSamples
        Protected.d shotEnvelope = Pow(1.0 - shotProgress, 4.0) ; Dropping incredibly sharp
        
        ; Write directly to master stream index
        SoundBuffer(sampleIndex) = mixedSignal * shotEnvelope
        sampleIndex + 1
      Next
    Next
    
    ProcedureReturn totalSamples
  EndProcedure
  
  ; ============================================================================
  ; NAME: GeneratePowerUp
  ; DESC: Synthesizes a classic 6-note rising major arpeggio fanfare using a
  ; DESC: narrow 25% duty-cycle pulse wave with crisp register transitions.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GeneratePowerUp(Array SoundBuffer.d(1), SampleRate.d)
    Protected State.DOSC::TOscillatorState
    Protected Dim notes.d(5)
    notes(0) = 523.25 : notes(1) = 659.25 : notes(2) = 783.99  ; C5, E5, G5
    notes(3) = 1046.50 : notes(4) = 1318.51 : notes(5) = 1567.98 ; C6, E6, G6

    Protected.i stepSamples = 0.055 * SampleRate, totalSamples = stepSamples * 6
    Protected.i s, i, writePos = 0
    Dim SoundBuffer(totalSamples - 1)
    Dim TempBuf.d(0)

    For s = 0 To 5
      DOSC::Osc_ProcessBlock(TempBuf(), stepSamples, SampleRate, DOSC::#DOSC_Wave_Rectangle, notes(s), 0.25, @State)
      For i = 0 To stepSamples - 1
        SoundBuffer(writePos) = TempBuf(i) * (1.0 - (writePos / (totalSamples * 1.4)))
        writePos + 1
      Next
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateSiren
  ; DESC: Synthesizes a sci-fi or police alarm siren by modulating a triangle
  ; DESC: carrier frequency continuously with a smooth sine LFO.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(DurationSecs.d) : Total siren duration in seconds
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateSiren(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d)
    Protected.i totalSamples = DurationSecs * SampleRate, i
    Protected.d phase = 0.0, lfoVal, freq, triSample
    Dim SoundBuffer(totalSamples - 1)

    For i = 0 To totalSamples - 1
      lfoVal = Sin(2.0 * #PI * 2.2 * (i / SampleRate))
      freq   = 780.0 + 220.0 * lfoVal
      triSample = 4.0 * phase - 1.0
      If phase >= 0.5 : triSample = 3.0 - 4.0 * phase : EndIf
      SoundBuffer(i) = triSample * 0.85
      phase + (freq / SampleRate)
      If phase >= 1.0 : phase - 1.0 : EndIf
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateTeleport
  ; DESC: Synthesizes a shimmering sci-fi beam/teleport effect by combining a
  ; DESC: rising frequency sweep with metallic ring-modulation sidebands.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateTeleport(Array SoundBuffer.d(1), SampleRate.d)
    Protected.d durationSecs = 0.65
    Protected.i totalSamples = durationSecs * SampleRate, i
    Protected.d pMain = 0.0, pMod = 0.0, progress, fMain, env
    Dim SoundBuffer(totalSamples - 1)

    For i = 0 To totalSamples - 1
      progress = i / totalSamples
      fMain    = 140.0 + 1350.0 * progress + 90.0 * Sin(2.0 * #PI * 18.0 * (i / SampleRate))
      env      = Sin(#PI * progress)
      SoundBuffer(i) = Sin(2.0 * #PI * pMain) * Sin(2.0 * #PI * pMod) * env
      pMain + (fMain / SampleRate)       : If pMain >= 1.0 : pMain - 1.0 : EndIf
      pMod  + ((fMain * 0.37) / SampleRate) : If pMod >= 1.0 : pMod - 1.0 : EndIf
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateRetroSnare
  ; DESC: Synthesizes an 8-bit arcade snare drum blending a fast-dropping
  ; DESC: triangle drum-body punch with high-pass filtered white noise.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(*FilterCoeffs.DSP::TBiquadCoeffs) : Pointer to DSP biquad coefficients
  ; VAR(*FilterState.DSP::TBiquadState) : Pointer to DSP biquad filter state
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateRetroSnare(Array SoundBuffer.d(1), SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
    Protected.i totalSamples = 0.18 * SampleRate, i
    Protected.d phase = 0.0, bodyFreq = 210.0, bodySig, env
    Dim SoundBuffer(totalSamples - 1)
    Dim NoiseBuf.d(totalSamples - 1)

    For i = 0 To totalSamples - 1
      NoiseBuf(i) = (Random(20000) / 10000.0) - 1.0
    Next
    DSP::IIR_SetupHighPass(*FilterCoeffs, SampleRate, 1100.0, 0.707)
    DSP::IIR_ProcessBlock(NoiseBuf(), totalSamples, *FilterCoeffs, *FilterState)

    For i = 0 To totalSamples - 1
      env      = Pow(1.0 - (i / totalSamples), 2.5)
      bodySig  = Sin(2.0 * #PI * phase) * Pow(1.0 - (i / totalSamples), 5.0)
      SoundBuffer(i) = (bodySig * 0.6 + NoiseBuf(i) * 0.5) * env
      phase + (bodyFreq / SampleRate) : If phase >= 1.0 : phase - 1.0 : EndIf
      bodyFreq * 0.9992
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateThunder
  ; DESC: Synthesizes rolling thunder / earthquake rumble by passing Voss-McCartney
  ; DESC: Pink Noise through a dynamically sweeping Biquad Low-Pass filter.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(DurationSecs.d) : Thunder rumble duration in seconds (e.g., 1.8)
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(*FilterCoeffs.DSP::TBiquadCoeffs) : Pointer to DSP biquad coefficients
  ; VAR(*FilterState.DSP::TBiquadState) : Pointer to DSP biquad filter state
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateThunder(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
    Protected.i totalSamples = DurationSecs * SampleRate, chunkSize = 256, chunkIdx, i, pos
    Protected.d cutHz, env, crackle
    Protected NoiseState.DOSC::TNoiseState
    If totalSamples <= 0 : ProcedureReturn 0 : EndIf

    DOSC::Noise_ProcessBlock(SoundBuffer(), totalSamples, DOSC::#DOSC_Noise_Pink, @NoiseState)
    Protected Dim chunkBuf.d(chunkSize - 1)

    For chunkIdx = 0 To (totalSamples / chunkSize) - 1
      pos = chunkIdx * chunkSize
      ; Initial sharp lightning crackle followed by deep rolling rumble
      If pos < 0.08 * SampleRate
        cutHz = 1800.0
      Else
        cutHz = 260.0 + 180.0 * Sin(2.0 * #PI * 3.5 * (pos / SampleRate))
      EndIf

      For i = 0 To chunkSize - 1
        If pos + i < totalSamples : chunkBuf(i) = SoundBuffer(pos + i) : Else : chunkBuf(i) = 0.0 : EndIf
      Next

      DSP::IIR_SetupLowPass(*FilterCoeffs, SampleRate, cutHz, 1.1)
      DSP::IIR_ProcessBlock(chunkBuf(), chunkSize, *FilterCoeffs, *FilterState)

      For i = 0 To chunkSize - 1
        If pos + i < totalSamples
          env = Pow(1.0 - ((pos + i) / totalSamples), 1.4)
          crackle = 1.0 : If (pos + i) < 0.05 * SampleRate : crackle = 1.6 : EndIf
          SoundBuffer(pos + i) = chunkBuf(i) * env * crackle
        EndIf
      Next
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateWind
  ; DESC: Synthesizes howling retro desert/arctic wind by sweeping a resonant
  ; DESC: Band-Pass filter across Voss-McCartney Pink Noise with a slow LFO.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(DurationSecs.d) : Wind duration in seconds (e.g., 2.0)
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; VAR(*FilterCoeffs.DSP::TBiquadCoeffs) : Pointer to DSP biquad coefficients
  ; VAR(*FilterState.DSP::TBiquadState) : Pointer to DSP biquad filter state
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateWind(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d, *FilterCoeffs.DSP::TBiquadCoeffs, *FilterState.DSP::TBiquadState)
    Protected.i totalSamples = DurationSecs * SampleRate, chunkSize = 256, chunkIdx, i, pos
    Protected.d centerHz, env
    Protected NoiseState.DOSC::TNoiseState
    If totalSamples <= 0 : ProcedureReturn 0 : EndIf

    DOSC::Noise_ProcessBlock(SoundBuffer(), totalSamples, DOSC::#DOSC_Noise_Pink, @NoiseState)
    Protected Dim chunkBuf.d(chunkSize - 1)

    For chunkIdx = 0 To (totalSamples / chunkSize) - 1
      pos      = chunkIdx * chunkSize
      centerHz = 560.0 + 310.0 * Sin(2.0 * #PI * 0.65 * (pos / SampleRate))

      For i = 0 To chunkSize - 1
        If pos + i < totalSamples : chunkBuf(i) = SoundBuffer(pos + i) : Else : chunkBuf(i) = 0.0 : EndIf
      Next

      DSP::IIR_SetupBandPass(*FilterCoeffs, SampleRate, centerHz, 6.5)
      DSP::IIR_ProcessBlock(chunkBuf(), chunkSize, *FilterCoeffs, *FilterState)

      For i = 0 To chunkSize - 1
        If pos + i < totalSamples
          env = Sin(#PI * ((pos + i) / totalSamples))
          SoundBuffer(pos + i) = chunkBuf(i) * env * 2.2
        EndIf
      Next
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateUFO
  ; DESC: Synthesizes a classic sci-fi flying saucer hover/flyover using a
  ; DESC: rising triangle carrier modulated by a fast 11 Hz vibrato LFO.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(DurationSecs.d) : UFO pass duration in seconds (e.g., 1.2)
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateUFO(Array SoundBuffer.d(1), DurationSecs.d, SampleRate.d)
    Protected.i totalSamples = DurationSecs * SampleRate, i
    Protected.d phase = 0.0, progress, baseF, vibF, triVal, env
    If totalSamples <= 0 : ProcedureReturn 0 : EndIf
    Dim SoundBuffer(totalSamples - 1)

    For i = 0 To totalSamples - 1
      progress = i / totalSamples
      baseF    = 480.0 + 320.0 * Sin(#PI * progress)
      vibF     = baseF + 55.0 * Sin(2.0 * #PI * 11.5 * (i / SampleRate))
      env      = Sin(#PI * progress)
      triVal   = 4.0 * phase - 1.0 : If phase >= 0.5 : triVal = 3.0 - 4.0 * phase : EndIf
      SoundBuffer(i) = triVal * env * 0.75
      phase + (vibF / SampleRate) : If phase >= 1.0 : phase - 1.0 : EndIf
    Next
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: GenerateGameOver
  ; DESC: Synthesizes a classic 4-note descending 8-bit "Game Over" jingle
  ; DESC: (C5 -> B4 -> Bb4 -> A4) using a 25% PolyBLEP square wave with vibrato.
  ; VAR(SoundBuffer.d(1)) : 1D output audio buffer resized to totalSamples
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g., 44100.0)
  ; RET.i : Total number of generated samples
  ; ============================================================================
  Procedure.i GenerateGameOver(Array SoundBuffer.d(1), SampleRate.d)
    Protected Dim notes.d(3)
    notes(0) = 523.25 : notes(1) = 493.88 : notes(2) = 466.16 : notes(3) = 440.00 ; C5, B4, Bb4, A4
    Protected.i shortLen = 0.16 * SampleRate, longLen = 0.48 * SampleRate
    Protected.i totalSamples = shortLen * 3 + longLen, n, i, writePos = 0, segLen
    Protected.d phase = 0.0, freq, env, sqVal
    Dim SoundBuffer(totalSamples - 1)

    For n = 0 To 3
      If n < 3 : segLen = shortLen : Else : segLen = longLen : EndIf
      For i = 0 To segLen - 1
        freq = notes(n)
        If n = 3
          freq + 14.0 * Sin(2.0 * #PI * 6.5 * (i / SampleRate)) - 25.0 * (i / segLen)
        EndIf
        env = 1.0 - (i / segLen) * 0.75
        If phase < 0.25 : sqVal = 0.8 : Else : sqVal = -0.8 : EndIf
        SoundBuffer(writePos) = sqVal * env
        phase + (freq / SampleRate) : If phase >= 1.0 : phase - 1.0 : EndIf
        writePos + 1
      Next
    Next
    ProcedureReturn totalSamples
  EndProcedure
EndModule

; ===========================================================================
;-  SELF-TEST / DEMO FOR : PbFw_Module_SFX.pb
;  DESC : Interactive Retro Sound Effects Audition & DSPlot Analyzer
; ===========================================================================

CompilerIf #PB_Compiler_IsMainFile

  XIncludeFile "PbFw_Module_DSPlot.pb"
  XIncludeFile "..\AVCodecs\PbFw_Module_WAV.pb"

  EnableExplicit

  Enumeration ESFXGadgets
    #GAD_SFX_CANVAS_WAVE = 1
    #GAD_SFX_CANVAS_SPEC
    #GAD_SFX_BTN_COIN
    #GAD_SFX_BTN_LASER
    #GAD_SFX_BTN_JUMP
    #GAD_SFX_BTN_DAMAGE
    #GAD_SFX_BTN_EXPLOSION
    #GAD_SFX_BTN_CANNON
    #GAD_SFX_BTN_MGUN
    #GAD_SFX_BTN_PROPELLER
    #GAD_SFX_BTN_FLYBY
    #GAD_SFX_BTN_POWERUP
    #GAD_SFX_BTN_SIREN
    #GAD_SFX_BTN_TELEPORT
    #GAD_SFX_BTN_SNARE
    #GAD_SFX_BTN_THUNDER
    #GAD_SFX_BTN_WIND
    #GAD_SFX_BTN_UFO
    #GAD_SFX_BTN_GAMEOVER

  EndEnumeration

  #SFX_SR       = 44100.0
  #SFX_FFT_SIZE = 2048

  Global gSfxTheme.DSPlot::TDSPlotTheme
  Global gSfxCtxWave.DSPlot::TDSPlot
  Global gSfxCtxSpec.DSPlot::TDSPlot
  Global gSfxSoundId.i = -1

  Procedure _PlayAndPlotSFX(Array Buffer.d(1), NumSamples.i, Title.s)
    If NumSamples <= 1 : ProcedureReturn : EndIf

    ; 1. Render Waveform via DSPlot
    DSPlot::DrawWaveform(@gSfxCtxWave, Buffer(), #SFX_SR, @gSfxTheme, Title + " (" + Str(NumSamples) + " samples | Wheel=Zoom)")

    ; 2. FFT Magnitude Spectrum (Peak-Hold across active audio frames)
    If NumSamples >= #SFX_FFT_SIZE
      Protected Dim fftBuf.Complex::TComplex(#SFX_FFT_SIZE - 1)
      Protected Dim peakFFT.Complex::TComplex(#SFX_FFT_SIZE - 1)
      Protected Dim noMarkers.d(0)
      Protected i.i, frameStart.i
      Protected mag.d, maxMag.d

      For frameStart = 0 To NumSamples - #SFX_FFT_SIZE Step 1024
        For i = 0 To #SFX_FFT_SIZE - 1
          fftBuf(i)\re = Buffer(frameStart + i) : fftBuf(i)\im = 0.0
        Next
        DSP::ApplyFilterWindow(fftBuf(), #SFX_FFT_SIZE, DSP::#FiltWinType_Hanning)
        DSP::FFT_Radix2_cmplx(fftBuf(), #SFX_FFT_SIZE)

        For i = 0 To (#SFX_FFT_SIZE / 2) - 1
          mag    = fftBuf(i)\re * fftBuf(i)\re + fftBuf(i)\im * fftBuf(i)\im
          maxMag = peakFFT(i)\re * peakFFT(i)\re + peakFFT(i)\im * peakFFT(i)\im
          If mag > maxMag
            peakFFT(i)\re = fftBuf(i)\re
            peakFFT(i)\im = fftBuf(i)\im
          EndIf
        Next
      Next

      DSPlot::DrawSpectrum(@gSfxCtxSpec, peakFFT(), #SFX_FFT_SIZE, #SFX_SR, @gSfxTheme, noMarkers(), "Peak-Hold Spectral Profile (dBFS)", DSPlot::#SCALE_LOGARITHMIC, -85.0, 0.0)
    EndIf

;     ; 3. Dither to 16-Bit PCM & Play via CatchSound
;     Protected dataBytes.i = NumSamples * 2
;     Protected *mem = AllocateMemory(44 + dataBytes)
;     If *mem
;       If gSfxSoundId <> -1 And IsSound(gSfxSoundId) : StopSound(gSfxSoundId) : FreeSound(gSfxSoundId) : EndIf
;       Protected Dim pcm16.w(NumSamples - 1)
;       DSP::Dither_To16Bit(Buffer(), NumSamples, pcm16())
;       PokeS(*mem, "RIFF", 4, #PB_Ascii) : PokeL(*mem + 4, 36 + dataBytes) : PokeS(*mem + 8, "WAVE", 4, #PB_Ascii)
;       PokeS(*mem + 12, "fmt ", 4, #PB_Ascii) : PokeL(*mem + 16, 16) : PokeW(*mem + 20, 1) : PokeW(*mem + 22, 1)
;       PokeL(*mem + 24, Int(#SFX_SR)) : PokeL(*mem + 28, Int(#SFX_SR) * 2) : PokeW(*mem + 32, 2) : PokeW(*mem + 34, 16)
;       PokeS(*mem + 36, "data", 4, #PB_Ascii) : PokeL(*mem + 40, dataBytes)
;       CopyMemory(@pcm16(0), *mem + 44, dataBytes)
;       gSfxSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
;       FreeMemory(*mem)
;       If gSfxSoundId <> -1 : PlaySound(gSfxSoundId) : EndIf
;     EndIf
    
    ; 3. Dither to 16-Bit PCM & Play via Module WAV
    ; now with the new Wave Module 
    WAV::PlayBuffer16(Buffer(), NumSamples, Int(#SFX_SR))

  EndProcedure

  If InitSound() And OpenWindow(0, 100, 100, 920, 640, "PbFw::SFX - Retro 8-Bit / 16-Bit Sound Generator (17 Effects)", #PB_Window_SystemMenu | #PB_Window_ScreenCentered)
    ButtonGadget(#GAD_SFX_BTN_COIN,      15, 12, 165, 28, "1. Coin Collect")
    ButtonGadget(#GAD_SFX_BTN_LASER,     190, 12, 165, 28, "2. Sci-Fi Laser")
    ButtonGadget(#GAD_SFX_BTN_JUMP,      365, 12, 165, 28, "3. Platform Jump")
    ButtonGadget(#GAD_SFX_BTN_DAMAGE,    540, 12, 165, 28, "4. Damage / Hit")
    ButtonGadget(#GAD_SFX_BTN_EXPLOSION, 715, 12, 190, 28, "5. 8-Bit Explosion")

    ButtonGadget(#GAD_SFX_BTN_CANNON,    15, 48, 210, 28, "6. Naval Cannon Blast")
    ButtonGadget(#GAD_SFX_BTN_MGUN,      235, 48, 210, 28, "7. Machine Gun (6 Shots)")
    ButtonGadget(#GAD_SFX_BTN_PROPELLER, 455, 48, 215, 28, "8. Propeller Engine (2400 RPM)")
    ButtonGadget(#GAD_SFX_BTN_FLYBY,     680, 48, 225, 28, "9. Racing Car Flyby (220 km/h)")

    ButtonGadget(#GAD_SFX_BTN_POWERUP,   15, 84, 210, 28, "10. Level-Up / Power-Up")
    ButtonGadget(#GAD_SFX_BTN_SIREN,     235, 84, 210, 28, "11. Sci-Fi Alarm Siren")
    ButtonGadget(#GAD_SFX_BTN_TELEPORT,  455, 84, 215, 28, "12. Teleport / Beam Warp")
    ButtonGadget(#GAD_SFX_BTN_SNARE,     680, 84, 225, 28, "13. 8-Bit Arcade Snare")

    ButtonGadget(#GAD_SFX_BTN_THUNDER,   15, 120, 210, 28, "14. Rolling Thunder (Pink)")
    ButtonGadget(#GAD_SFX_BTN_WIND,      235, 120, 210, 28, "15. Arctic Wind (Pink LFO)")
    ButtonGadget(#GAD_SFX_BTN_UFO,       455, 120, 215, 28, "16. Sci-Fi UFO Vibrato")
    ButtonGadget(#GAD_SFX_BTN_GAMEOVER,  680, 120, 225, 28, "17. 8-Bit Game Over Jingle")

    CanvasGadget(#GAD_SFX_CANVAS_WAVE, 15, 162, 890, 230)
    CanvasGadget(#GAD_SFX_CANVAS_SPEC, 15, 405, 890, 220)

    DSPlot::InitTheme(@gSfxTheme, DSPlot::#THEME_SCOPE_GREEN)
    DSPlot::InitContext(@gSfxCtxWave, #GAD_SFX_CANVAS_WAVE, #True, #True)
    DSPlot::InitContext(@gSfxCtxSpec, #GAD_SFX_CANVAS_SPEC, #True, #True)

    Define Dim sfxBuf.d(0), count.i
    Define fCoeffs.DSP::TBiquadCoeffs, fState.DSP::TBiquadState

    count = SFX::GenerateCoin(sfxBuf(), #SFX_SR)
    _PlayAndPlotSFX(sfxBuf(), count, "Coin Collect")

    Define ev.i, gad.i, evType.i
    Repeat
      ev = WaitWindowEvent()
      If ev = #PB_Event_Gadget
        gad = EventGadget() : evType = EventType()
        Select gad
          Case #GAD_SFX_BTN_COIN      : count = SFX::GenerateCoin(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Coin Collect")
          Case #GAD_SFX_BTN_LASER     : count = SFX::GenerateLaser(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Sci-Fi Laser")
          Case #GAD_SFX_BTN_JUMP      : count = SFX::GenerateJump(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Platform Jump")
          Case #GAD_SFX_BTN_DAMAGE    : count = SFX::GenerateDamage(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Damage / Power-Down")
          Case #GAD_SFX_BTN_EXPLOSION : ClearStructure(@fState, DSP::TBiquadState) : count = SFX::GenerateExplosion(sfxBuf(), #SFX_SR, @fCoeffs, @fState) : _PlayAndPlotSFX(sfxBuf(), count, "8-Bit Explosion")
          Case #GAD_SFX_BTN_CANNON    : ClearStructure(@fState, DSP::TBiquadState) : count = SFX::GenerateNavalCannon(sfxBuf(), #SFX_SR, @fCoeffs, @fState) : _PlayAndPlotSFX(sfxBuf(), count, "Naval Cannon Blast")
          Case #GAD_SFX_BTN_MGUN      : count = SFX::GenerateMachineGun(sfxBuf(), #SFX_SR, 6) : _PlayAndPlotSFX(sfxBuf(), count, "Machine Gun Burst")
          Case #GAD_SFX_BTN_PROPELLER : count = SFX::GeneratePropeller(sfxBuf(), Int(#SFX_SR * 1.2), #SFX_SR, 2400.0) : _PlayAndPlotSFX(sfxBuf(), count, "Propeller Engine")
          Case #GAD_SFX_BTN_FLYBY     : count = SFX::GenerateFlyby(sfxBuf(), 2.2, #SFX_SR, 95.0, 220.0, 4.0) : _PlayAndPlotSFX(sfxBuf(), count, "Racing Car Doppler Flyby")
          Case #GAD_SFX_CANVAS_WAVE   : DSPlot::HandleEvent(@gSfxCtxWave, evType, @gSfxTheme)
          Case #GAD_SFX_CANVAS_SPEC   : DSPlot::HandleEvent(@gSfxCtxSpec, evType, @gSfxTheme)
          Case #GAD_SFX_BTN_POWERUP   : count = SFX::GeneratePowerUp(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Level-Up Power-Up")
          Case #GAD_SFX_BTN_SIREN     : count = SFX::GenerateSiren(sfxBuf(), 1.2, #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Sci-Fi Alarm Siren")
          Case #GAD_SFX_BTN_TELEPORT  : count = SFX::GenerateTeleport(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Teleport / Beam Warp")
          Case #GAD_SFX_BTN_SNARE     : ClearStructure(@fState, DSP::TBiquadState) : count = SFX::GenerateRetroSnare(sfxBuf(), #SFX_SR, @fCoeffs, @fState) : _PlayAndPlotSFX(sfxBuf(), count, "8-Bit Arcade Snare")
          Case #GAD_SFX_BTN_THUNDER  : ClearStructure(@fState, DSP::TBiquadState) : count = SFX::GenerateThunder(sfxBuf(), 1.8, #SFX_SR, @fCoeffs, @fState) : _PlayAndPlotSFX(sfxBuf(), count, "Rolling Thunder Rumble")
          Case #GAD_SFX_BTN_WIND     : ClearStructure(@fState, DSP::TBiquadState) : count = SFX::GenerateWind(sfxBuf(), 2.0, #SFX_SR, @fCoeffs, @fState) : _PlayAndPlotSFX(sfxBuf(), count, "Howling Arctic Wind")
          Case #GAD_SFX_BTN_UFO      : count = SFX::GenerateUFO(sfxBuf(), 1.2, #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "Sci-Fi UFO Flyover")
          Case #GAD_SFX_BTN_GAMEOVER : count = SFX::GenerateGameOver(sfxBuf(), #SFX_SR) : _PlayAndPlotSFX(sfxBuf(), count, "8-Bit Game Over Fanfare")

        EndSelect
      EndIf
    Until ev = #PB_Event_CloseWindow

    DSPlot::FreeContext(@gSfxCtxWave) : DSPlot::FreeContext(@gSfxCtxSpec)
  EndIf

CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 925
; FirstLine = 922
; Folding = ----
; DPIAware
; CPU = 5