; ===========================================================================
;  FILE: PbFw_Module_DSP.pb
;  NAME: Module Digital Signal Processing 
;  DESC: 
;  DESC: 
;  DESC: 
;  DESC: 
;  SOURCES:  
;     https://rosettacode.org/wiki/Fast_Fourier_transform#VBA
;     https://en.wikipedia.org/wiki/Cooley%E2%80%93Tukey_FFT_algorithm
;     A lot of web research, some books and old scripts from the univerity time.
;     Google Gemini AI:
;      - for all the mathematics without searching in books!
;      - fast PureBasic style inmplementation of the algorithms
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini (free version with Browser frontend)
; DATE     :  2025/04/21
; VERSION  :  0.53 untested Developer Version
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All
; LICENCE  :  MIT License see https://opensource.org/license/mit/
;             or \PbFramWork\MitLicence.txt
; ===========================================================================
;{ ChangeLog: 
; 2026/12/15 S.Maag : added: Hilpert Transformation; Spectral AI & Feature Extraction
; 2026/11/16 S.Maag : added: FFT 2D Signal Conversions
; 2026/10/18 S.Maag : Addes Continous Interpolation and LFO Lo Frequency OSC
;                     addes split version vor FFT and IFFT using 2 Arrays for
;                     Real and Imag part
; 2026/10/16 S.Maag : First public version for testers and developers
;}
;{ TODO: a lot!
;}
; ===========================================================================


; ===================================================================================
; THE VECTOR PHILOSOPHY: THINKING IN MAGNITUDE & PHASE
; ===================================================================================
; When working in the spectral domain (FFT/IFFT), developers must shift their mindset 
; from linear values to 2D geometric vectors. The Fourier Transform does not deal 
; with isolated independent arrays; it maps time into a complex coordinate plane.
;
; 1. The Core Components:
;    - Every frequency bin requires two parts to exist: Amplitude and Time-Shift.
;    - In Mathematics, these are represented as Real (re) and Imaginary (im) parts.
;    - In human perception, these map directly to Magnitude (Volume) and Phase (Time).
;
; 2. The Vector Matrix (Polar Form):
;    - Real and Imaginary paths are NOT separate channels. They form a 2D vector.
;    - MAGNITUDE is the LENGTH of the vector:  M = Sqr(Real^2 + Imag^2)
;    - PHASE is the ANGLE of the vector:      Phi = ATan2(Imag, Real)
;
; 3. The Euler Projection Rule (Synthesis):
;    - You cannot simply feed Magnitude into Real and Phase into Imaginary!
;    - To synthesize sound from distinct components (e.g., Music Magnitude mixed 
;      with Camera HUE Phase), you must project the polar vector back onto the 
;      split Cartesian grid using trigonometry:
;
;      RealPart(i) = Magnitude(i) * Cos(PhaseRadian)
;      ImagPart(i) = Magnitude(i) * Sin(PhaseRadian)
;
; Always visualize the FFT spectrum as a collection of spinning clock-hands 
; where Magnitude dictates the size of the hand, and Phase sets its exact angle.
; ===================================================================================

; XIncludeFile "PbFw_Module_DSP.pb"            ; DSP::        Digital Signal Processing

;- ----------------------------------------------------------------------
;- Include Files
;  ----------------------------------------------------------------------

XIncludeFile "..\PbFw_Module_PX.pb"            ; PX::        Purebasic Extention Module
XIncludeFile "..\PbFw_Module_PbFw.pb"          ; PbFw::      FrameWork control Module
XIncludeFile "..\PbFw_Module_Debug.pb"         ; DBG::       Debug Module
XIncludeFile "..\PbFw_Module_Bit.pb"           ; Bit::       Bit operations
XIncludeFile "..\Math\PbFw_Module_Complex.pb"  ; Complex::   Complex Math Module

; XIncludeFile ""

DeclareModule DSP
  
  EnableExplicit 
  
  ;- ----------------------------------------------------------------------
  ;- STRUCTURES and CONSTANTS
  ;  ----------------------------------------------------------------------
  
   Enumeration eFiltWinType
    #FiltWinType_None                  ; 0
    #FiltWinType_Bartlett              ; 1
    #FiltWinType_Bartlett_Hann         ; 2
    #FiltWinType_Blackman              ; 3
    #FiltWinType_Blackman_Harris       ; 4
    #FiltWinType_Blackman_Nuttal       ; 5
    #FiltWinType_Flat_Top              ; 6
    #FiltWinType_Gauss                 ; 7
    #FiltWinType_Hamming_Generalized   ; 8
    #FiltWinType_Hamming               ; 9
    #FiltWinType_Hanning               ; 10
    #FiltWinType_Kaiser                ; 11
    #FiltWinType_Lanczos               ; 12
    #FiltWinType_Nuttal                ; 13
    #FiltWinType_Rettangolare          ; 14
    #FiltWinType_Triangolare           ; 15
    #FiltWinType_Tukey                 ; 16
    #FiltWinType_Weber                 ; 17
    #FiltWinType_Welch                 ; 18
  EndEnumeration
  #_FiltWinType_MaxIndex = #PB_Compiler_EnumerationValue -1 
  
  Structure TFilterWindowData 
    Name.s      ; Name della "Window":
    PMin.d      ; Valore Min. del Parametro associato.
    PMax.d      ; Valore Max. del Parametro associato.
    PCor.d      ; Valore corrente del Parametro associato.
  EndStructure
  
  Structure TSTFTData
    Frames.i        ; Number of time frames (X-axis)
    Bins.i          ; Number of frequency bins per frame (= WindowSize / 2 + 1)
    WindowSize.i    ; FFT window size in samples (e.g., 1024)
    HopSize.i       ; Step size between frames in samples (e.g., 256)
    SampleRate.d    ; Audio sampling rate in Hz
    IsDB.i          ; #True = values stored in dBFS, #False = linear magnitudes
    Array Mag.d(0)  ; Contiguous 1D buffer [Frames * Bins], index = Frame * Bins + Bin
  EndStructure
  
  ; this is the macro to address the Value of a Frame and Bin
  Macro mac_STFT_Val(_STFTData, _Frame, _Bin)
    _STFTData\Mag((_Frame) * _STFTData\Bins + (_Bin))
  EndMacro

  Declare.i STFT_Data(Array InputSignal.d(1), SignalLength.i, WindowSize.i, HopSize.i, SampleRate.d, FiltWinType.i, WindowParam.d, *Out.TSTFTData, OutputDB.i = #True)

  ; https://de.wikipedia.org/wiki/Fensterfunktion
  ; https://en.wikipedia.org/wiki/Window_function
  
  ; Filter Window Types
  
  ; None/Rectangular: Passes the signal unmodified, offering maximum frequency resolution but high spectral leakage
  ;                   Best for transients and short pulses where edge damping would distort total signal energy
  
  ; Bartlett        : A simple triangular-shaped profile that linearly tapers the signal down To zero at the edges
  ;                   Used for basic smoothing when low computational complexity is preferred over sidelobe suppression
  
  ; Bartlett-Hann   : Combines the Bartlett And Hann formulas To achieve lower side-lobes without widening the main-lobe
  ;                   Applied in general spectral analysis where a narrower mainlobe than Blackman is required.
  
  ; Blackman        : Uses a three-term cosine sum To provide significantly higher side-lobe suppression than Hamming
  ;                   Ideal for general harmonic analysis where reducing spectral leakage is more critical than frequency resolution
  
  ; Blackman-Harris : A high-performance four-term window designed For excellent side-lobe attenuation in measurement instruments
  ;                   The industry standard for high-dynamic range measurements to detect small signals near strong carriers
  
  ; Blackman-Nuttall: Optimizes the Blackman-Harris coefficients To achieve the fastest possible side-lobe decay rate
  ;                   Perfect for high-resolution instrumentation requiring the fastest possible sidelobe decay rate.
  
  ; Flat Top        : A specialized window With a wide peak that ensures maximum amplitude measurement accuracy For sinusoids
  ;                   Mandatory for precision calibration systems where absolute voltage or current amplitude accuracy is required
  
  ; Gauss           : A bell-shaped curve based on the Gaussian distribution where the width is controlled by a parameter
  ;                   Excellent for time-frequency analysis (Gabor transform) due to its mathematically minimal time-bandwidth product
  
  ; Hamming Generalized: A flexible cosine-taper window where the alpha coefficient can be dynamically tuned via a parameter
  ;                      Used in adaptive filtering algorithms where the window shape needs To be tuned dynamically
  
  ; Hamming         : A classic all-rounder window optimized To cancel the first prominent side-lobe of a rectangular window
  ;                   Widely used in telecommunications and speech processing to optimize the separation of closely spaced frequencies
  
  ; Hanning/Hann    : A smooth, raised-cosine profile that drops strictly To zero at both edges To minimize leakage
  ;                   The standard choice for power grid harmonic distortion (THD) and audio spectrum analysis
  
  ; Kaiser          : An advanced window utilizing the modified Bessel function To flexibly trade main-lobe width For side-lobe attenuation
  ;                   Perfect For advanced FIR filter design And variable systems requiring on-the-fly tuning of sidelobe attenuation
  
  ; Lanczos         : Based on the central section of a Sinc function, commonly used To smoothly truncate infinite impulse responses
  ;                   Primarily used in digital image processing, resampling, and spatial reconstruction algorithms to minimize artifacts
  
  ; Nuttall         : A highly optimized four-term cosine window focused on achieving a very narrow main-lobe With deep dämpfung
  ;                   Chosen for high-resolution spectral monitoring where suppressing distant sidelobes is highly critica
  
  ; Triangular      : Similar To Bartlett but can be configured To maintain non-zero values at the very first And last sample
  ;                 Used in time-domain interpolation and statistical signal smoothing where boundary zeroing is optional
  
  ; Tukey           : A tapered cosine window that transitions dynamically from a flat rectangular center To smooth Hann edges
  ;                   Ideal for analyzing burst signals, machine vibrations, or radar pulses while tapering only the outermost edges
  
  ; Weber           : A specialized window designed To optimize energy concentration inside the main-lobe For specific filter designs
  ;                   Specialized for communications engineering to maximize energy efficiency within a strictly limited bandwidth
  
  ; Welch           : A simple parabolic curve that drops To zero at the boundaries, offering low computational complexity
  ;                   Excellent for real-time mobile DSP applications due to its extremely low mathematical and CPU complexity
  
  ; Normalizes a Double audio buffer so its peak amplitude matches TargetPeak (e.g. 0.95)
  Declare.d Normalize(Array Buffer.d(1), NumSamples.i, TargetPeak.d = 0.95)

  ; ----------------------------------------------------------------------
  ;- FFT Fast Fourier Transformation
  ; ----------------------------------------------------------------------

  ; --- Window Functions ---
  ; Applies the selected window function directly to the complex data array (In-Place).
  Declare.i ApplyFilterWindow(Array Z.Complex::TComplex(1), N.i, FiltWinType.i, Parameter.d = 0.0)

  ; Performs a forward Fast Fourier Transformation (In-Place, Radix-2 Cooley-Tukey).
  ; Using a Complex Value Array
  Declare.i FFT_Radix2_cmplx(Array Z.Complex::TComplex(1), N)
  ; Performs a forward Fast Fourier Transformation (In-Place, Radix-2 Cooley-Tukey).
  ; Using splited Arrays for Real and Imag Part
  Declare FFT_Radix2_Split(Array Real.d(1), Array Imag.d(1), N)

  ; Performs an inverse Fast Fourier Transformation (In-Place, Radix-2 Cooley-Tukey).
  ; Using a Complex Value Array
  Declare.i IFFT_Radix2_cmplx(Array Z.Complex::TComplex(1), N)
  ; Performs an inverse Fast Fourier Transformation (In-Place, Radix-2 Cooley-Tukey).
  ; Using splited Arrays for Real and Imag Part
  Declare IFFT_Radix2_Split(Array Real.d(1), Array Imag.d(1), N)
    
  Declare.i STFT_Data(Array InputSignal.d(1), SignalLength.i, WindowSize.i, HopSize.i, SampleRate.d, FiltWinType.i, WindowParam.d, *Out.TSTFTData, OutputDB.i = #True)

  ; Computes a flat 2D magnitude spectrum (dB scale) across a shifting time-domain signal.
  Declare.i STFT(Array InputSignal.d(1), SignalLength.i, WindowSize.i, HopSize.i, FiltWinType.i, WindowParam.d, Array OutputMag.d(1))
  
  ; Extracts the magnitude spectrum (Linear or Decibel) from the complex FFT array.
  Declare.i GetMagnitudeSpectrum(Array Z.Complex::TComplex(1), N.i, Array Mag.d(1), AsDecibels.i = #False, RefLevel.d = 1.0)
  
  ; Combines magnitude of SrcMag with phase of SrcPhase on 1D split FFT arrays
  Declare.i CombineMagPhase1D_Split(Array SrcMagRe.d(1), Array SrcMagIm.d(1), Array SrcPhaseRe.d(1), Array SrcPhaseIm.d(1), Array DstRe.d(1), Array DstIm.d(1), N.i, Blend.d = 1.0)

  ; ----------------------------------------------------------------------
  ;- 2D FFT for Images ...
  ; ----------------------------------------------------------------------
  ; Performs a 2D forward Fast Fourier Transformation (In-Place, Radix-2).
  ; Width and Height must be powers of 2.
  Declare.i FFT2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)

  ; Performs a 2D inverse Fast Fourier Transformation (In-Place, Radix-2).
  ; Width and Height must be powers of 2.
  Declare.i IFFT2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)

  ; Combines the magnitude of SourceMag with the phase of SourcePhase into Dest.
  Declare.i CombineMagPhase2D(Array SourceMag.Complex::TComplex(2), Array SourcePhase.Complex::TComplex(2), Array Dest.Complex::TComplex(2), Width.i, Height.i, Blend.d = 1.0)
  
    ; Performs a 2D forward Fast Fourier Transformation (In-Place, Radix-2).
  ; Using split 2D arrays for Real and Imag parts. Width and Height must be powers of 2.
  Declare.i FFT2D_Split(Array Real.d(2), Array Imag.d(2), Width.i, Height.i)

  ; Performs a 2D inverse Fast Fourier Transformation (In-Place, Radix-2).
  ; Using split 2D arrays for Real and Imag parts. Width and Height must be powers of 2.
  Declare.i IFFT2D_Split(Array Real.d(2), Array Imag.d(2), Width.i, Height.i)

  ; Combines the magnitude of SourceMag with the phase of SourcePhase using split 2D arrays.
  ; Blend controls the phase interpolation (0.0 = SourceMag phase, 1.0 = SourcePhase phase).
  Declare.i CombineMagPhase2D_Split(Array SrcMagRe.d(2), Array SrcMagIm.d(2), Array SrcPhaseRe.d(2), Array SrcPhaseIm.d(2), Array DstRe.d(2), Array DstIm.d(2), Width.i, Height.i, Blend.d = 1.0)
  
  ; ----------------------------------------------------------------------
  ;- Hilpert Transformation
  ; ----------------------------------------------------------------------
  
  ; Computes the Analytic Signal via Hilbert Transform (N must be a power of 2).
  ; OutReal() receives the original signal, OutImag() receives the 90-degree phase-shifted Hilbert signal.
  Declare.i Hilbert_Split(Array InputSignal.d(1), Array OutReal.d(1), Array OutImag.d(1), N.i)
  
  ; Computes the Analytic Signal via Hilbert Transform (In-Place, N must be a power of 2).
  ; Before calling, Z()\re holds the input signal and Z()\im should be 0.0.
  ; After calling, Z()\re holds the original signal and Z()\im holds the 90-degree phase-shifted signal.
  Declare.i Hilbert_cmplx(Array Z.Complex::TComplex(1), N.i)
  
  ; Computes the instantaneous amplitude (envelope) from an analytic signal (Split-Array version).
  Declare.i GetHilbertEnvelope_Split(Array InputSignal.d(1), Array OutEnvelope.d(1), N.i)
  
  ; Computes the instantaneous amplitude (envelope) from a complex analytic signal.
  Declare.i GetHilbertEnvelope_cmplx(Array Z.Complex::TComplex(1), Array OutEnvelope.d(1), N.i)

  ; ----------------------------------------------------------------------
  ;- Digital Filters
  ; ----------------------------------------------------------------------
  
  Structure TBiquadCoeffs       ; IIR Biquad Filters
    b0.d
    b1.d
    b2.d
    a1.d
    a2.d
  EndStructure
  
  ; Biquad Filter State (it's the Filters Static Data. Like a Filter_This)
  Structure TBiquadState        
    x1.d ; Input sample t-1
    x2.d ; Input sample t-2
    y1.d ; Output sample t-1
    y2.d ; Output sample t-2
  EndStructure
  
  ; --- IIR Biquad Filters --- 
  ; Setup helpers for various IIR Biquad filter types
  Declare.i IIR_SetupLowPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, Q.d = 0.7071)
  Declare.i IIR_SetupHighPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, Q.d = 0.7071)
  Declare.i IIR_SetupBandPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CenterHz.d, Q.d = 1.0)
  Declare.i IIR_SetupNotch(*Coeffs.TBiquadCoeffs, SampleRate.d, NotchHz.d, Q.d = 10.0)
  Declare.i IIR_SetupLowShelf(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, GainDB.d, Q.d = 0.7071)
  Declare.i IIR_SetupHighShelf(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, GainDB.d, Q.d = 0.7071)
  Declare.i IIR_SetupPeakingEQ(*Coeffs.TBiquadCoeffs, SampleRate.d, CenterHz.d, GainDB.d, Q.d = 1.0)
  ; Main processing loop for applying any pre-calculated Biquad filter coefficients (In-Place).
  Declare.i IIR_ProcessBlock(Array Signal.d(1), Length.i, *Coeffs.TBiquadCoeffs, *State.TBiquadState)
  
  ; ----------------------------------------------------------------------

  ; --- Allpass Filters (Phase modulation & Reverb design) ---
  Structure TAllpassConfig
    Gain.d
    DelaySamples.i
  EndStructure

  Structure TAllpassState
    Array Buffer.d(1)
    BufferSize.i
    WriteIdx.i
  EndStructure

  Declare.i Allpass_InitState(*State.TAllpassState, DelaySamples.i)
  Declare.i Allpass_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TAllpassConfig, *State.TAllpassState)
  
   ;-  Dynamics Processing 
  ; ----------------------------------------------------------------------

  ; --- Dynamics Processing (Compressor / Expander) ---
  Structure TDynamicsConfig
    ThresholdDB.d ; Threshold in dB (e.g., -20.0 dB)
    Ratio.d       ; Compression ratio (e.g., 4.0 for 4:1) or Expansion ratio (e.g., 0.5 for 1:2)
    KneeDB.d      ; Soft-knee width in dB (0.0 = hard knee)
    AttackMs.d    ; Attack time in milliseconds
    ReleaseMs.d   ; Release time in milliseconds
    IsExpander.i  ; #True for Expander mode, #False for Compressor mode
  EndStructure

  Structure TDynamicsState
    Envelope.d    ; Current persistent envelope detector level (linear)
  EndStructure
  
  ; Pre-calculates detector coefficients to avoid complex math in the audio loop
  ; AttackCoef / ReleaseCoef convert MS time into an exponential smoothing factor per sample
  Declare Dynamics_CalcCoefs(SampleRate.d, AttackMs.d, ReleaseMs.d, *AttCoef.Double, *RelCoef.Double)

  ; Applies dynamic range compression or expansion to an audio block (In-Place).
  Declare.i Dynamics_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDynamicsConfig, *State.TDynamicsState)
  
  ; ----------------------------------------------------------------------
  
  ; --- Brickwall Limiter ---
  Structure TLimiterConfig
    CeilingDB.d    ; Maximum output level in dB (e.g., -0.1 dB)
    ThresholdDB.d  ; Input threshold / drive in dB (lower values boost loudness)
    ReleaseMs.d    ; Release time in milliseconds (e.g., 50.0 ms)
    LookAheadMs.d  ; Look-ahead time in milliseconds (e.g., 2.0 ms)
  EndStructure

  Structure TLimiterState
    Array Buffer.d(1)  ; Ring buffer for look-ahead delay
    BufferSize.i       ; Allocated size of the buffer
    WriteIdx.i         ; Current write pointer position
    GainEnv.d          ; Persistent gain reduction envelope
  EndStructure
  
  ; High-speed Look-Ahead brickwall limiter for peak clipping prevention (In-Place).
  Declare.i Limiter_InitState(*State.TLimiterState, SampleRate.d, LookAheadMs.d)
  Declare.i Limiter_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TLimiterConfig, *State.TLimiterState)
  
  ; ----------------------------------------------------------------------
 
   ; --- Noise Gate ---
  Structure TGateConfig
    ThresholdDB.d ; Threshold in dB (signals below this will be muted)
    FloorDB.d     ; Range / Gain floor in dB (e.g., -80.0 dB for silence)
    AttackMs.d    ; Time taken to open the gate in milliseconds
    HoldMs.d      ; Time the gate stays open after signal drops below threshold
    ReleaseMs.d   ; Time taken to close the gate in milliseconds
  EndStructure

  Structure TGateState
    Envelope.d    ; Persistent signal level detector
    GainEnv.d     ; Persistent gain envelope (0.0 to 1.0)
    HoldSamples.i ; Dynamic countdown counter for the hold phase
  EndStructure
  
  ; Downward Noise Gate to mute or attenuate signal levels in quiet sections (In-Place).
  Declare.i Gate_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TGateConfig, *State.TGateState)

  ; ----------------------------------------------------------------------
  ;-  Delay and Modulation 
  ; ----------------------------------------------------------------------
  
  ; --- Delay & Echo ---
  Structure TDelayConfig
    DelayMs.d     ; Delay time in milliseconds (e.g., 300.0 ms)
    Feedback.d    ; Feedback factor (0.0 to 0.95)
    Mix.d         ; Wet/Dry Mix (0.0 = clean, 1.0 = wet only)
  EndStructure

  Structure TDelayState
    Array Buffer.d(1)  ; Ring buffer holding past audio samples
    BufferSize.i       ; Maximum allocated size of the buffer
    WriteIdx.i         ; Current write position
  EndStructure
  
  ; --- Time Domain & Modulation Effects ---
  ; Basic Ring-Buffer based Feedback Delay and Echo effect (In-Place).
  Declare.i Delay_InitState(*State.TDelayState, SampleRate.d, MaxDelayMs.d = 2000.0)
  Declare.i Delay_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDelayConfig, *State.TDelayState)
  
  ; ----------------------------------------------------------------------

  ; --- Modulation Effects (Chorus / Flanger) ---
  Structure TModulationConfig
    Type.i        ; 0 = Chorus, 1 = Flanger
    RateHz.d      ; LFO Modulation frequency in Hz
    DepthMs.d     ; Modulation intensity in milliseconds
    BaseDelayMs.d ; Static offset delay in milliseconds
    Feedback.d    ; Feedback factor (mainly for Flanger)
    Mix.d         ; Wet/Dry Mix (0.0 to 1.0)
  EndStructure

  Structure TModulationState
    Array Buffer.d(1)  ; Ring buffer for the delay line
    BufferSize.i       ; Maximum allocated size
    WriteIdx.i         ; Current write position
    LfoPhase.d         ; Persistent phase of the LFO oscillator (0.0 to 2*PI)
  EndStructure 
  
  ; Unfused LFO-driven Chorus and Flanger modulation processor (In-Place).
  Declare.i Mod_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TModulationConfig, *State.TModulationState)
  Declare.i Mod_InitState(*State.TModulationState, SampleRate.d)
  
  ; ----------------------------------------------------------------------

  ; --- Time-Domain Pitch Shifter ---
  Structure TPitchShifterConfig
    PitchFactor.d  ; Pitch shift factor (e.g., 2.0 = octave up, 0.5 = down)
    WindowSizeMs.d ; Size of the delay window in milliseconds (30.0 - 100.0)
  EndStructure

  Structure TPitchShifterState
    Array Buffer.d(1)  ; Ring buffer for the delay line
    BufferSize.i       ; Maximum allocated size
    WriteIdx.i         ; Current write position
    Phase0.d           ; Playback phase for pointer 0 (0.0 to 1.0)
  EndStructure

  ; Time-Domain Pitch Shifter using dual crossfaded linear-interpolated taps (In-Place).
  Declare.i Pitch_InitState(*State.TPitchShifterState, SampleRate.d, WindowSizeMs.d = 50.0)
  Declare.i Pitch_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TPitchShifterConfig, *State.TPitchShifterState)
      
  ; ----------------------------------------------------------------------
  ;- Signal Correction & Metering
  ; ----------------------------------------------------------------------

  ; --- DC Offset Removal ---
  Structure TDCOffsetConfig
    CutoffHz.d ; Cutoff frequency (typically 1.0 Hz to 5.0 Hz)
  EndStructure

  Structure TDCOffsetState
    x1.d ; Previous input sample
    y1.d ; Previous output sample
  EndStructure

  ; Ultra-fast 1-pole high-pass filter to remove DC offset / centering issues (In-Place).
  Declare.i DCOffset_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDCOffsetConfig, *State.TDCOffsetState)
  ; Phase inversion utility (flips signal polarity, In-Place).
  Declare.i Phase_Invert(Array Signal.d(1), Length.i)
  ; High-resolution TPDF dither and conversion into exportable 16-Bit Signed Integer arrays.
  Declare.i Dither_To16Bit(Array FloatSignal.d(1), Length.i, Array Int16Output.w(1))
  
   ; --- Level Metering ---
  Structure TLevelMeterResult
    PeakDB.d   ; Highest peak level in dBFS
    RmsDB.d    ; Root Mean Square energy level in dBFS
    PeakLin.d  ; Linear peak value (0.0 to 1.0)
    RmsLin.d   ; Linear RMS value (0.0 to 1.0)
  EndStructure
  
  ; Measures peak amplitude and Root Mean Square (RMS) energy levels transformed to dBFS.
  Declare.i Measure_Levels(Array Signal.d(1), Length.i, *Result.TLevelMeterResult)
  
  ; ----------------------------------------------------------------------
  ;- FIR Finite Impulse Response
  ; ----------------------------------------------------------------------
  
  Structure TFirConfig
    Array Taps.d(1)   ; Impulse response coefficients
    NumTaps.i         ; Number of taps
  EndStructure

  Structure TFirState
    Array History.d(1); Ring buffer for past input samples
    BufferSize.i      ; Must match NumTaps
    WriteIdx.i        ; Current write pointer position
  EndStructure
  
   ; Standard time-domain FIR convolution filter for short impulse responses (In-Place).
  Declare.i FIR_InitState(*State.TFirState, NumTaps.i)
  Declare.i FIR_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TFirConfig, *State.TFirState)
  
  ; Designs 3 linear-phase FIR filters (Low < LowHz, Mid LowHz..HighHz, High > HighHz) with identical group delay
  Declare.i FIR_Design3BandLinearPhase(SampleRate.d, LowHz.d, HighHz.d, NumTaps.i, *LowCfg.TFirConfig, *MidCfg.TFirConfig, *HighCfg.TFirConfig)
  
  ; ----------------------------------------------------------------------

  ; --- Fast Frequency-Domain Convolution ---
  Structure TFastConvConfig
    Array IrFFT.Complex::TComplex(1) ; Pre-computed FFT of the impulse response
    FFTSize.i                         ; Full FFT length (2 * BlockSize)
  EndStructure

  Structure TFastConvState
    Array OverlapBuffer.d(1)          ; Overlapping tail from previous block
    OverlapSize.i                     ; Size of the tail (equals BlockSize)
  EndStructure
  
  ; Fast frequency-domain overlap-add convolution reverb for long room acoustics (In-Place).
  Declare.i FastConv_PrepareIR(Array RawIR.d(1), IrLen.i, *Cfg.TFastConvConfig, BlockSize.i)
  Declare.i FastConv_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TFastConvConfig, *State.TFastConvState)
  
  ; ----------------------------------------------------------------------
  ;- Resampling
  ; ----------------------------------------------------------------------
  
  ; --- resampling  ---
  Enumeration eResampleType
    #Resample_Linear
    #Resample_Sinc 
  EndEnumeration
   
  ; Performs Resampling (Sample Rate Conversion) from an input buffer to an output buffer.
  Declare.i Resample_Block(Array InputSignal.d(1), InputLength.i, SourceRate.d, TargetRate.d, Method.i, Array OutputSignal.d(1))
  
  ; ----------------------------------------------------------------------
  ;- Stereo: Split & Merge
  ; ----------------------------------------------------------------------

  ; Splits an interleaved stereo buffer (L/R/L/R) into two separate mono buffers (Left and Right).
   Declare.i Stereo_Split(Array InterleavedInput.d(1), TotalStereoSamples.i, Array LeftOutput.d(1), Array RightOutput.d(1))
  
  ; Merges two separate mono buffers (Left and Right) back into a single interleaved stereo buffer (L/R/L/R).
  Declare.i Stereo_Merge(Array LeftInput.d(1), Array RightInput.d(1), MonoLength.i, Array InterleavedOutput.d(1))

  ; ----------------------------------------------------------------------
  ;- Extented Analysis
  ; ----------------------------------------------------------------------
  
  ; Measures the Crest Factor (dynamic density) either as a linear ratio or in decibels (dB).
  Declare.d Measure_CrestFactor(Array Signal.d(1), Length.i, AsDecibels.i = #True)
  ; Detects the fundamental pitch (fundamental frequency in Hz) of a monophonic signal.
  Declare.d Detect_Pitch_ACF(Array Signal.d(1), Length.i, SampleRate.d, MinFreqHz.d = 60.0, MaxFreqHz.d = 800.0, Threshold.d = 0.80) 
  
  ; ----------------------------------------------------------------------
  ;- Continuous Interpolation / Fractional Delay
  ; ----------------------------------------------------------------------
  
  Declare.d Interpolate_Nearest(Array Signal.d(1), Count.i, Index.d)
  Declare.d Interpolate_Linear(Array Signal.d(1), Count.i, Index.d)
  Declare.d Interpolate_Lagrange3(Array Signal.d(1), Count.i, Index.d)
  Declare.d Interpolate_Hermite(Array Signal.d(1), Count.i, Index.d)
  Declare.d Interpolate_Sinc(Array Signal.d(1), Count.i, Index.d)
 
  ; ----------------------------------------------------------------------
  ;- LFO Lo Frequency Oscillator
  ; ----------------------------------------------------------------------
  
  Structure TLfoState
    Phase.d       ; Current phase angle (0.0 to 1.0)
    PhaseIncr.d   ; Phase increment per sample step
  EndStructure
  
  Declare LFO_Init(*State.TLfoState, SampleRate.d, Frequency.d)
  Declare.d LFO_NextSine(*State.TLfoState)
  
  ; ----------------------------------------------------------------------
  ;- Synthesis & Formant Generation
  ; ----------------------------------------------------------------------

  Structure TFormantParams
    F1.d       ; 1st Formant center frequency in Hz (e.g., 550.0)
    F2.d       ; 2nd Formant center frequency in Hz (e.g., 1550.0)
    F3.d       ; 3rd Formant center frequency in Hz (e.g., 2500.0)
    BW1.d      ; 1st Formant bandwidth in Hz (default ~85.0)
    BW2.d      ; 2nd Formant bandwidth in Hz (default ~115.0)
    BW3.d      ; 3rd Formant bandwidth in Hz (default ~160.0)
    VowelMix.d ; Upper formant blend factor (0.0 = nasal/closed, 1.0 = open vowel)
  EndStructure

  ; Finds the dominant frequency in Hz within [MinHz..MaxHz] from a complex FFT array.
  ; Uses parabolic interpolation across adjacent FFT bins for sub-bin accuracy.
  Declare.d FindBandPeakHz(Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, MinHz.d, MaxHz.d)
  
  ; Synthesizes a single harmonic glottal sample shaped by a 3-formant Lorentzian filter bank.
  ; OscPhase() must be an array of at least MaxHarmonics + 1 elements for continuous phase tracking.
  Declare.d Synth_FormantHarmonics(BasePitchHz.d, SampleRate.d, *Formants.TFormantParams, Array OscPhase.d(1), MaxHarmonics.i = 24)
  
  ; ----------------------------------------------------------------------
  ;- Spectral AI & Feature Extraction
  ; ----------------------------------------------------------------------
  ; CEPSTRUM, DCT, MEL-FILTERBANK, MFCC
  
  ; Computes the real Power Cepstrum via IFFT(Log(|FFT(x)|^2 + eps)).
  ; Ideal for detecting periodic spectral structures, harmonics, and echoes.
  Declare.i PowerCepstrum_Split(Array InputSignal.d(1), Array OutCepstrum.d(1), N.i)
  
  ; Computes the Discrete Cosine Transform (DCT-II, orthogonalized) of a 1D array.
  Declare.i DCT_II(Array InputData.d(1), Array OutDCT.d(1), N.i)
  
  ; Computes Mel-Frequency Cepstral Coefficients (MFCC) from a magnitude spectrum.
  ; MagSpectrum() should contain N_FFT/2 + 1 linear magnitude bins (0 .. Nyquist).
  Declare.i ComputeMFCC(Array MagSpectrum.d(1), Array OutMFCC.d(1), N_FFT.i, SampleRate.d, NumMelBands.i = 26, NumCoeffs.i = 13, MinFreq.d = 0.0, MaxFreq.d = 0.0)
  
  ; Holds the core spectral shape descriptors extracted from a magnitude spectrum.
  Structure TSpectralDescriptors
    Centroid.d   ; Center of mass of the spectrum in Hz ("brightness")
    Bandwidth.d  ; Weighted standard deviation around the centroid in Hz ("spread")
    Rolloff.d    ; Frequency in Hz below which RolloffPercent (e.g. 85%) of total energy lies
    Flatness.d   ; Wiener entropy [0.0 .. 1.0] (0 = pure tone, 1 = white noise)
  EndStructure
  
  ; Computes Spectral Centroid, Bandwidth, Rolloff, and Flatness from a linear magnitude spectrum.
  ; MagSpectrum() must contain N_FFT/2 + 1 linear magnitude bins (0 .. Nyquist).
  Declare.i ComputeSpectralDescriptors(Array MagSpectrum.d(1), *OutDesc.TSpectralDescriptors, N_FFT.i, SampleRate.d, RolloffPercent.d = 0.85)
  
  ; Computes temporal derivatives (Delta features) across a 2D sequence of feature frames.
  ; Features() must be indexed as Features(FrameIndex, CoeffIndex).
  ; Call a second time on OutDelta() to obtain Delta-Delta (acceleration) features.
  Declare.i ComputeDeltaFeatures(Array Features.d(2), Array OutDelta.d(2), NumFrames.i, NumCoeffs.i, WindowWidth.i = 2)
  
  ; Applies Cepstral Mean and Variance Normalization (CMVN / Z-Score) in-place
  ; across the time axis for each feature coefficient independently.
  ; Features() must be indexed as Features(FrameIndex, CoeffIndex).
  Declare.i NormalizeFeatures_CMVN(Array Features.d(2), NumFrames.i, NumCoeffs.i, NormalizeVariance.i = #True)
  
  ; Processes an entire 1D audio buffer via overlapping STFT frames and extracts
  ; a 2D MFCC feature matrix [0..NumFrames-1, 0..NumCoeffs-1].
  ; Returns the number of extracted frames (> 0) on success, or 0 on error.
  Declare.i ExtractMFCCMatrix_STFT(Array AudioSignal.d(1), NumSamples.i, SampleRate.d, Array OutMFCCMatrix.d(2), WindowSize.i = 512, HopSize.i = 256, NumMelBands.i = 26, NumCoeffs.i = 13, ApplyHanning.i = #True)

EndDeclareModule

Module DSP
  
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)  ; Lists the Module in the ModuleList (for statistics)
  
  ; ----------------------------------------------------------------------
  ; STRUCTURES and CONSTANTS
  ; ----------------------------------------------------------------------  
  
  ; Returns #True if _n is a valid FFT block size (power of 2 and > 2), otherwise #False.
  Macro mac_IsPowerOf2(_n)
    Bool((_n) > 2 And ((_n) & ((_n) - 1)) = 0)
  EndMacro

  ; Zeroth-order modified Bessel function of the first kind I0(x)
  ; Uses a highly efficient Taylor series expansion for numerical stability.
  Procedure.d _BesselI0(x.d)
    Protected.d sum = 1.0, ds = 1.0, d
    Protected.i k = 1
    
    x = x * 0.5  ; x = x / 2.0
    While ds > 1e-12 And k < 100
      d = x / k
      ds = ds * d * d
      sum = sum + ds
      k + 1
    Wend
    
    ProcedureReturn sum
  EndProcedure
  
  ; ============================================================================
  ; NAME: Normalize
  ; DESC: Normalizes a 1D audio sample buffer in-place so that its maximum
  ; DESC: absolute amplitude scales to the specified TargetPeak level.
  ; VAR(Buffer.d(1)) : Input/output array of audio samples (In-Place)
  ; VAR(NumSamples.i) : Number of samples in the buffer to process
  ; VAR(TargetPeak.d) : Desired peak amplitude level (default: 0.95)
  ; RET.d : Applied gain/scaling factor (or 0.0 if buffer is silent/invalid)
  ; ============================================================================
  Procedure.d Normalize(Array Buffer.d(1), NumSamples.i, TargetPeak.d = 0.95)
    Protected i.i, maxVal.d = 0.0, absVal.d, scale.d
    If NumSamples <= 0 : ProcedureReturn 0.0 : EndIf

    For i = 0 To NumSamples - 1
      absVal = Abs(Buffer(i))
      If absVal > maxVal : maxVal = absVal : EndIf
    Next

    If maxVal > 1e-12
      scale = TargetPeak / maxVal
      For i = 0 To NumSamples - 1
        Buffer(i) * scale
      Next
    EndIf
    ProcedureReturn maxVal
  EndProcedure

  ; ============================================================================
  ; NAME: FilterWindowType
  ; DESC: Populates an array with metadata (IDs, names, descriptions) of all
  ; DESC: supported DSP windowing functions (e.g., Hanning, Hamming, Blackman).
  ; VAR(outWinType.TFilterWindowData(1)) : Output array resized and filled with window metadata
  ; RET.i : Number of available window types populated in outWinType()
  ; ============================================================================
  Procedure.i FilterWindowType(Array outWinType.TFilterWindowData(1))
    Protected.i I
    
    ; check Array Size
    If ArraySize(outWinType()) < #_FiltWinType_MaxIndex
      ReDim outWinType(#_FiltWinType_MaxIndex)
    EndIf
    
    ; Set Datasectopm Pointer
    Restore FilterWindowData
    
    ; Daten strukturiert einlesen
    For I = 0 To #_FiltWinType_MaxIndex
      Read.s outWinType(I)\Name
      Read.d outWinType(I)\PMin
      Read.d outWinType(I)\PMax
      Read.d outWinType(I)\PCor
    Next I
    
    ProcedureReturn #_FiltWinType_MaxIndex +1
    
  EndProcedure
  
  DataSection
    FilterWindowData:
    ; This are the Min/Max Datas for Filter functions. Use it for the GUI Filter Parameter Slider
    ;      Name / Parameter (PMin, PMax, PCor)
    Data.s "None"
    Data.d -1.0, -1.0, 0.0      
    
    Data.s "Bartlett"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Bartlett-Hann"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Blackman"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Blackman-Harris"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Blackman-Nuttal"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Flat top"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Gauss"
    Data.d 0.05, 0.5, 0.2
    
    Data.s "Hamming Generalized"
    Data.d 0.5, 1.0, 0.5
    
    Data.s "Hamming"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Hanning"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Kaiser"
    Data.d 0.5, 20.0, 10.0
    
    Data.s "Lanczos"
    Data.d 0.5, 3.5, 1.4
    
    Data.s "Nuttal"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Rettangolare"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Triangolare"
    Data.d -1.0, -1.0, 0.0
    
    Data.s "Tukey"
    Data.d 0.5, 1.0, 1.0
    
    Data.s "Weber"
    Data.d 0.5, 1.0, 1.0
    
    Data.s "Welch"
    Data.d 0.5, -1.0, -1.0
  EndDataSection
    
  ; ============================================================================
  ; NAME: ApplyFilterWindow
  ; DESC: Applies a DSP windowing function in-place to a complex signal block
  ; DESC: to reduce spectral leakage prior to FFT processing.
  ; VAR(Z.Complex::TComplex(1)) : Complex data array to be windowed (In-Place)
  ; VAR(N.i) : Number of active samples in the block
  ; VAR(FiltWinType.i) : Window function ID (#FilterWindow_Hanning, #FilterWindow_Kaiser, etc.)
  ; VAR(Parameter.d) : Optional shape parameter for parametric windows (e.g., Kaiser beta, default: 0.0)
  ; RET : None (Void)
  ; ============================================================================
   Procedure ApplyFilterWindow(Array Z.Complex::TComplex(1), N.i, FiltWinType.i, Parameter.d = 0.0)
    Protected.i I
    Protected.d term, alpha, beta, bessel_denom, k_term
    
    ; Windowing mathematisch erfordert mindestens 2 Elemente
    If N <= 1 : ProcedureReturn : EndIf
    
    ; Einmalige Vorausberechnung der zentralen Dimensionen als Double
    Protected.d dN    = N - 1
    Protected.d HalfN  = dN / 2.0
    Protected.d InvH   = 1.0 / HalfN
    
    ; Vorausberechnete Faktoren für die trigonometrischen Fenster, um Divisionen in der Schleife zu sparen
    Protected.d f2pi = (2.0 * #PI) / dN
    Protected.d f4pi = f2pi * 2.0
    Protected.d f6pi = f2pi * 3.0
    Protected.d f8pi = f2pi * 4.0
    
    Select FiltWinType
        
      Case #FiltWinType_Bartlett ; Triangular window with zero endpoints
        For I = 0 To N - 1
          term = 1.0 - Abs((I - HalfN) * InvH)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Hanning ; Classic Von-Hann raised cosine window
        For I = 0 To N - 1
          term = 0.5 * (1.0 - Cos(I * f2pi))
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Hamming ; Standard Hamming window
        For I = 0 To N - 1
          term = 0.54 - 0.46 * Cos(I * f2pi)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Hamming_Generalized ; Generalized Hamming window
        alpha = Parameter
        Protected.d one_minus_alpha = 1.0 - alpha
        
        For I = 0 To N - 1
          term = alpha - one_minus_alpha * Cos(I * f2pi)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Blackman ; Blackman window
        For I = 0 To N - 1
          term = 0.42 - 0.5 * Cos(I * f2pi) + 0.08 * Cos(I * f4pi)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Blackman_Harris ; 4-term Blackman-Harris window
        For I = 0 To N - 1
          term = 0.35875 - 0.48829 * Cos(I * f2pi) + 0.14128 * Cos(I * f4pi) - 0.01168 * Cos(I * f6pi)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Flat_Top ; High amplitude measurement accuracy
        For I = 0 To N - 1
          term = 0.21557895 - 0.41663158 * Cos(I * f2pi) + 0.27726315 * Cos(I * f4pi) - 0.08357894 * Cos(I * f6pi) + 0.00694736 * Cos(I * f8pi)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Gauss ; Gaussian window
        If Parameter <= 0.0 : Parameter = 0.2 : EndIf
        Protected.d inv_sigma_halfN = 1.0 / (Parameter * HalfN)
        For I = 0 To N - 1
          k_term = (I - HalfN) * inv_sigma_halfN
          term = Exp(-0.5 * k_term * k_term)
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Welch ; Parabolic window profile
        For I = 0 To N - 1
          k_term = (I - HalfN) * InvH
          term = 1.0 - k_term * k_term
          Z(I)\re * term
          Z(I)\im * term
        Next
        
      Case #FiltWinType_Tukey ; Tapered Cosine window
        alpha = Parameter
        If alpha <= 0.0
          ; Entspricht Rectangular (nichts tun, da w = 1.0)
          ProcedureReturn
        ElseIf alpha >= 1.0
          ; Entspricht exakt dem Hann-Fenster
          For I = 0 To N - 1
            term = 0.5 * (1.0 - Cos(I * f2pi))
            Z(I)\re * term
            Z(I)\im * term
          Next
        Else
          Protected.d tukey_edge = dN * alpha / 2.0
          Protected.d inv_tukey_edge = 1.0 / tukey_edge
          Protected.d tukey_factor = 2.0 * #PI * inv_tukey_edge
          For I = 0 To N - 1
            If I < tukey_edge
              term = 0.5 * (1.0 - Cos(I * tukey_factor))
            ElseIf I > dN - tukey_edge
              term = 0.5 * (1.0 - Cos((dN - I) * tukey_factor))
            Else
              term = 1.0
            EndIf
            Z(I)\re * term
            Z(I)\im * term
          Next
        EndIf
        
      Case #FiltWinType_Kaiser ; Kaiser window
        beta = Parameter
        If beta <= 0.0 : beta = 6.0 : EndIf 
        bessel_denom = _BesselI0(beta)
        
        If bessel_denom <> 0.0
          Protected.d inv_bessel_denom = 1.0 / bessel_denom
          For I = 0 To N - 1
            k_term = (I - HalfN) * InvH
            term = _BesselI0(beta * Sqr(1.0 - k_term * k_term)) * inv_bessel_denom
            Z(I)\re * term
            Z(I)\im * term
          Next
        EndIf
        
    EndSelect
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- FFT 1D (Audio)
  ;- ----------------------------------------------------------------------
 
  ; TIME-FREQUENCY ANALYSIS & SPECTRAL DOMAIN ENGINE
  ; ----------------------------------------------------------------------
  ; Provides Fast Fourier Transformation and Short-Time Fourier Analysis 
  ; for cross-domain modulation 
  ; (e.g. mapping camera pixel matrices To audio phase vectors).
  ;
  ; 1. FFT_Radix2()
  ;    - Computes the forward Fast Fourier Transform on a complex array.
  ;    - N must be a power of 2 (e.g., 512, 1024, 2048).
  ;
  ; 2. IFFT_Radix2()
  ;    - Computes the inverse Fast Fourier Transform to synthesize time-domain audio
  ;      from customized amplitude/phase spectrums.
  ;
  ; 3. STFT()
  ;    - Time-localized Fourier Analysis. Windows raw 1D double samples, performs FFT,
  ;      and outputs the pure magnitude spectrum (OutputMag) ready for phase hacks.
  ; ----------------------------------------------------------------------

  ; https://en.wikipedia.org/wiki/Cooley%E2%80%93Tukey_FFT_algorithm

  ; Radix-2-FFT: Cooley und Tukey : N = 2^n
  ; Core Concept: Divide And Conquer
  ; Radix 2 is a massive speed boost compared to recurive FFT (4x to 8x faster)
  ;
  ; The Iterative Radix-2 FFT delivers the exact same mathematical result As the recursive version, 
  ; but it is highly optimized for real-world hardware, making it the absolute standard for 
  ; DSP (Digital Signal Processing) and electrical engineering software.
  
  ; The algorithm speeds up the Discrete Fourier Transform (DFT) from \(\mathcal{O}(N^2)\)
  ; to \(\mathcal{O}(N \log_2 N)\) complexity by breaking down a large problem into smaller pieces. 
  ; It strictly requires \(N\) To be a power of 2 (\(N = 2^n\)).
  ; The input data array is reordered using Bit-Reversal Permutation.
  ; This separates the Data points based on their binary index parity (even/odd sorting down To single elements) 
  ; Purpose: Arranges the memory so the calculation can be performed completely In-Place without needing additional memory templates.
  ; Once all \(\log _{2}N\) structural stages are completed, the original time-domain Array contains the combined frequency spectrum.
  ; For physical systems (like Electrical Engineering), the array is finally scaled by \(1/N\) to normalize the actual 
  ; spectral amplitudes (e.g., in Volts Or Amperes) 
  
  ; Recursive FFT: 
  ;   Processing high-resolution electrical signals 
  ;   (e.g., N = 8192 samples Or higher) creates a deeply nested call tree. 
  ;   This easily triggers a Stack Overflow, crashing your application.
  
  ; Iterative FFT: 
  ;   The stack footprint is completely static. 
  ;   It will handle a million data points just as safely as eight data points.
     ; Applies the selected window function directly to the complex data array (In-Place).
  ; Z():         The input signal array (Time domain)
  ; N:           The number of samples (Must be a power of 2)
  ; FiltWinType:  The ID from eFiltWinType (#FiltWinType_Hamming, etc.)
  ; Parameter:   The active configuration value (PCor) for parametric windows

  ; ============================================================================
  ; NAME: FFT_Radix2_cmplx
  ; DESC: Computes the 1D Forward Fast Fourier Transform (Cooley-Tukey Radix-2,
  ; DESC: Decimation-In-Time) in-place on a complex array, scaled by 1/N.
  ; VAR(Z.Complex::TComplex(1)) : Complex time-domain input / frequency-domain output (In-Place)
  ; VAR(N) : Number of samples (must be > 2 and a power of 2)
  ; RET : None (Void)
  ; ============================================================================
   Procedure FFT_Radix2_cmplx(Array Z.Complex::TComplex(1), N)
    Protected.i I, J, k, bits, stepSize, halfStep
    Protected.d phi, t_re, t_im, c_re, c_im
    Protected.i idx1, idx2
    
    ; 1. Bit-Reversal-Permutation
    bits = Int(Round(Log(N) / Log(2), #PB_Round_Nearest))
    For I = 0 To N - 1
      J = (Bit::BitReverse32(I) >> (32 - bits)) & $FFFFFFFF
      If I < J
        ; Using PureBasic's highly optimized built-in Swap statement
        Swap Z(I)\re, Z(J)\re
        Swap Z(I)\im, Z(J)\im
      EndIf
    Next
    
    ; 2. Iterative Butterfly-Operation (Cooley-Tukey)
    stepSize = 2
    
    While stepSize <= N
      halfStep = stepSize / 2  
      
      ; Outer loop runs through the butterfly legs
      For I = 0 To halfStep - 1
        ; Twiddle factor calculated only ONCE per 'I'
        phi = (-2.0 * #PI * I) / stepSize
        t_re = Cos(phi)
        t_im = Sin(phi)
        
        ; Inner loop steps through the array using 'While' 
        ; because PureBasic does not support dynamic step sizes in 'For' loops
        k = 0
        While k < N
          idx1 = k + I
          idx2 = idx1 + halfStep
          
          ; Inlined Complex::CMul for maximum speed (avoids procedure call overhead)
          c_re = t_re * Z(idx2)\re - t_im * Z(idx2)\im
          c_im = t_im * Z(idx2)\re + t_re * Z(idx2)\im
          
          ; Butterfly operation directly inside the array
          Z(idx2)\re = Z(idx1)\re - c_re
          Z(idx2)\im = Z(idx1)\im - c_im
          
          Z(idx1)\re = Z(idx1)\re + c_re
          Z(idx1)\im = Z(idx1)\im + c_im
          
          k + stepSize ; Dynamic stepping via variable addition
        Wend
      Next
      
      stepSize * 2
    Wend
    
    ; 3. Amplitude scaling (1/N) via multiplication
    Protected.d invN = 1.0 / N
    For I = 0 To N - 1
      Z(I)\re * invN
      Z(I)\im * invN
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: FFT_Radix2_Split
  ; DESC: Computes the 1D Forward Fast Fourier Transform (Cooley-Tukey Radix-2)
  ; DESC: in-place using separate Real and Imaginary arrays to avoid AoS
  ; DESC: structure copying overhead, scaled by 1/N.
  ; VAR(Real.d(1)) : Real part array (time-domain input / frequency-domain output, In-Place)
  ; VAR(Imag.d(1)) : Imaginary part array (time-domain input / frequency-domain output, In-Place)
  ; VAR(N) : Number of samples (must be > 2 and a power of 2)
  ; RET : None (Void)
  ; ============================================================================
   Procedure FFT_Radix2_Split(Array Real.d(1), Array Imag.d(1), N)
    Protected.i I, J, k, bits, stepSize, halfStep
    Protected.d phi, t_re, t_im, c_re, c_im
    Protected.i idx1, idx2
    
    ; 1. Bit-Reversal-Permutation
    bits = Int(Round(Log(N) / Log(2), #PB_Round_Nearest))
    For I = 0 To N - 1
      J = (Bit::BitReverse32(I) >> (32 - bits)) & $FFFFFFFF
      If I < J
        ; Using PureBasic's highly optimized built-in Swap statement across separate arrays
        Swap Real(I), Real(J)
        Swap Imag(I), Imag(J)
      EndIf
    Next
    
    ; 2. Iterative Butterfly-Operation (Cooley-Tukey)
    stepSize = 2
    
    While stepSize <= N
      halfStep = stepSize / 2  
      
      ; Outer loop runs through the butterfly legs
      For I = 0 To halfStep - 1
        ; Twiddle factor calculated only ONCE per 'I'
        phi = (-2.0 * #PI * I) / stepSize
        t_re = Cos(phi)
        t_im = Sin(phi)
        
        ; Inner loop steps through the array using 'While' 
        ; because PureBasic does not support dynamic step sizes in 'For' loops
        k = 0
        While k < N
          idx1 = k + I
          idx2 = idx1 + halfStep
          
          ; Inlined Complex Multiplication for maximum speed using independent arrays
          c_re = t_re * Real(idx2) - t_im * Imag(idx2)
          c_im = t_im * Real(idx2) + t_re * Imag(idx2)
          
          ; Butterfly operation directly inside the separate arrays
          Real(idx2) = Real(idx1) - c_re
          Imag(idx2) = Imag(idx1) - c_im
          
          Real(idx1) = Real(idx1) + c_re
          Imag(idx1) = Imag(idx1) + c_im
          
          k + stepSize ; Dynamic stepping via variable addition
        Wend
      Next
      
      stepSize * 2
    Wend
    
    ; 3. Amplitude scaling (1/N) via multiplication
    Protected.d invN = 1.0 / N
    For I = 0 To N - 1
      Real(I) * invN
      Imag(I) * invN
    Next
  EndProcedure

  ; ----------------------------------------------------------------------
  ; Inverse FFT
  ; ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: IFFT_Radix2_cmplx
  ; DESC: Computes the 1D Inverse Fast Fourier Transform (Cooley-Tukey Radix-2)
  ; DESC: in-place on a complex array (unscaled, matching 1/N scaled forward FFT).
  ; VAR(Z.Complex::TComplex(1)) : Complex frequency-domain input / time-domain output (In-Place)
  ; VAR(N) : Number of samples (must be > 2 and a power of 2)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IFFT_Radix2_cmplx(Array Z.Complex::TComplex(1), N)
    Protected.i I, J, k, bits, stepSize, halfStep
    Protected.d phi, t_re, t_im, c_re, c_im
    Protected.i idx1, idx2
    
    ; 1. Bit-Reversal-Permutation (Identical to forward FFT)
    bits = Int(Round(Log(N) / Log(2), #PB_Round_Nearest))
    For I = 0 To N - 1
      J = (Bit::BitReverse32(I) >> (32 - bits)) & $FFFFFFFF
      If I < J
        ; Using PureBasic's highly optimized built-in Swap statement
        Swap Z(I)\re, Z(J)\re
        Swap Z(I)\im, Z(J)\im
      EndIf
    Next
    
    ; 2. Iterative Butterfly-Operation (Cooley-Tukey)
    stepSize = 2
    
    While stepSize <= N
      halfStep = stepSize / 2  
      
      ; Outer loop runs through the butterfly legs
      For I = 0 To halfStep - 1
        ; Twiddle factor: Angle is POSITIVE for the Inverse FFT (+2.0 * #PI)
        phi = (2.0 * #PI * I) / stepSize
        t_re = Cos(phi)
        t_im = Sin(phi)
        
        ; Inner loop steps through the array using 'While' 
        k = 0
        While k < N
          idx1 = k + I
          idx2 = idx1 + halfStep
          
          ; Inlined Complex::CMul for maximum speed
          c_re = t_re * Z(idx2)\re - t_im * Z(idx2)\im
          c_im = t_im * Z(idx2)\re + t_re * Z(idx2)\im
          
          ; Butterfly operation directly inside the array
          Z(idx2)\re = Z(idx1)\re - c_re
          Z(idx2)\im = Z(idx1)\im - c_im
          
          Z(idx1)\re = Z(idx1)\re + c_re
          Z(idx1)\im = Z(idx1)\im + c_im
          
          k + stepSize ; Dynamic stepping via variable addition
        Wend
      Next
      
      stepSize * 2
    Wend
    
    ; Note: No amplitude scaling (1/N) here, because the forward FFT 
    ; already took care of the 1/N scaling.
  EndProcedure
  
  ; ============================================================================
  ; NAME: IFFT_Radix2_Split
  ; DESC: Computes the 1D Inverse Fast Fourier Transform (Cooley-Tukey Radix-2)
  ; DESC: in-place using separate Real and Imaginary arrays. Unscaled, as
  ; DESC: the 1/N normalization is handled by the forward FFT_Radix2_Split.
  ; VAR(Real.d(1)) : Real part array (frequency-domain input / time-domain output, In-Place)
  ; VAR(Imag.d(1)) : Imaginary part array (frequency-domain input / time-domain output, In-Place)
  ; VAR(N) : Number of samples (must be > 2 and a power of 2)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IFFT_Radix2_Split(Array Real.d(1), Array Imag.d(1), N)
    Protected.i I, J, k, bits, stepSize, halfStep
    Protected.d phi, t_re, t_im, c_re, c_im
    Protected.i idx1, idx2
    
    ; 1. Bit-Reversal-Permutation (Identical to forward FFT)
    bits = Int(Round(Log(N) / Log(2), #PB_Round_Nearest))
    For I = 0 To N - 1
      J = (Bit::BitReverse32(I) >> (32 - bits)) & $FFFFFFFF
      If I < J
        ; Using PureBasic's highly optimized built-in Swap statement across separate arrays
        Swap Real(I), Real(J)
        Swap Imag(I), Imag(J)
      EndIf
    Next
    
    ; 2. Iterative Butterfly-Operation (Cooley-Tukey)
    stepSize = 2
    
    While stepSize <= N
      halfStep = stepSize / 2  
      
      ; Outer loop runs through the butterfly legs
      For I = 0 To halfStep - 1
        ; Twiddle factor: Angle is POSITIVE for the Inverse FFT (+2.0 * #PI)
        phi = (2.0 * #PI * I) / stepSize
        t_re = Cos(phi)
        t_im = Sin(phi)
        
        ; Inner loop steps through the array using 'While' 
        k = 0
        While k < N
          idx1 = k + I
          idx2 = idx1 + halfStep
          
          ; Inlined Complex Multiplication for maximum speed using independent arrays
          c_re = t_re * Real(idx2) - t_im * Imag(idx2)
          c_im = t_im * Real(idx2) + t_re * Imag(idx2)
          
          ; Butterfly operation directly inside the separate arrays
          Real(idx2) = Real(idx1) - c_re
          Imag(idx2) = Imag(idx1) - c_im
          
          Real(idx1) = Real(idx1) + c_re
          Imag(idx1) = Imag(idx1) + c_im
          
          k + stepSize ; Dynamic stepping via variable addition
        Wend
      Next
      
      stepSize * 2
    Wend
  EndProcedure

  ; ============================================================================
  ; NAME: STFT_Data
  ; DESC: Computes a Short-Time Fourier Transformation (STFT) on a 1D input
  ; DESC: signal and stores the flat magnitude matrix along with metadata.
  ; VAR(InputSignal.d(1)) : Raw input audio data (time domain, mono)
  ; VAR(SignalLength.i) : Total number of samples in InputSignal()
  ; VAR(WindowSize.i) : FFT window size (power of 2, e.g., 1024, 2048)
  ; VAR(HopSize.i) : Hop step size between consecutive frames in samples
  ; VAR(SampleRate.d) : Sampling frequency in Hz
  ; VAR(FiltWinType.i) : Window function ID for ApplyFilterWindow()
  ; VAR(WindowParam.d) : Optional parameter for parametric windows (Kaiser/Gauss)
  ; VAR(*Out.TSTFTData) : Pointer to destination TSTFTData structure
  ; VAR(OutputDB.i) : #True to output normalized dBFS values, #False for linear
  ; RET.i : Total number of generated frames (0 on error)
  ; ============================================================================
  Procedure.i STFT_Data(Array InputSignal.d(1), SignalLength.i, WindowSize.i, HopSize.i, SampleRate.d, FiltWinType.i, WindowParam.d, *Out.TSTFTData, OutputDB.i = #True)
    Protected i.i, sampleIdx.i, frameIdx.i, totalFrames.i
    Protected halfN.i = WindowSize / 2

    If *Out = 0 Or SignalLength < WindowSize Or WindowSize <= 2 Or HopSize <= 0
      ProcedureReturn 0
    EndIf

    totalFrames = 1 + Int((SignalLength - WindowSize) / HopSize)
    If totalFrames <= 0 : ProcedureReturn 0 : EndIf

    *Out\Frames     = totalFrames
    *Out\Bins       = halfN + 1
    *Out\WindowSize = WindowSize
    *Out\HopSize    = HopSize
    *Out\SampleRate = SampleRate
    *Out\IsDB       = OutputDB

    Dim *Out\Mag(totalFrames * (*Out\Bins) - 1)
    Dim WorkFrame.Complex::TComplex(WindowSize - 1)

    Protected invNorm.d      = 2.0 / WindowSize
    Protected log10Factor.d  = 20.0 / Log(10.0)
    Protected minThreshold.d = 1e-10
    Protected outputOffset.i, r.d, im.d, mag.d

    For frameIdx = 0 To totalFrames - 1
      sampleIdx = frameIdx * HopSize

      For i = 0 To WindowSize - 1
        WorkFrame(i)\re = InputSignal(sampleIdx + i)
        WorkFrame(i)\im = 0.0
      Next

      ApplyFilterWindow(WorkFrame(), WindowSize, FiltWinType, WindowParam)
      FFT_Radix2_cmplx(WorkFrame(), WindowSize)

      outputOffset = frameIdx * (*Out\Bins)
      For i = 0 To halfN
        r   = WorkFrame(i)\re
        im  = WorkFrame(i)\im
        mag = Sqr(r * r + im * im) * invNorm

        If OutputDB
          If mag < minThreshold : mag = minThreshold : EndIf
          *Out\Mag(outputOffset + i) = Log(mag) * log10Factor
        Else
          *Out\Mag(outputOffset + i) = mag
        EndIf
      Next
    Next frameIdx

    ProcedureReturn totalFrames
  EndProcedure
  
  ; ============================================================================
  ; NAME: STFT
  ; DESC: Performs a Short-Time Fourier Transform (STFT) on a 1D mono input
  ; DESC: signal using overlapping windowed FFT frames, outputting a flattened
  ; DESC: 2D magnitude spectrum [Frame 0 (halfN), Frame 1 (halfN), ...].
  ; VAR(InputSignal.d(1)) : Raw input audio data array (time domain, mono)
  ; VAR(SignalLength.i) : Total number of samples in the input signal
  ; VAR(WindowSize.i) : FFT window size in samples (must be > 2 and power of 2, e.g., 1024)
  ; VAR(HopSize.i) : Step size between consecutive frames in samples (e.g., WindowSize / 4)
  ; VAR(FiltWinType.i) : Window function ID passed to ApplyFilterWindow()
  ; VAR(WindowParam.d) : Optional shape parameter for parametric windows (e.g., Kaiser/Gauss)
  ; VAR(OutputMag.d(1)) : Output 1D array receiving flattened frame magnitudes
  ; RET.i : Total number of generated time frames (or 0 on invalid parameters)
  ; ============================================================================
  Procedure.i STFT(Array InputSignal.d(1), SignalLength.i, WindowSize.i, HopSize.i, FiltWinType.i, WindowParam.d, Array OutputMag.d(1))
    Protected.i I, sampleIdx, frameIdx, totalFrames
    Protected.i halfN = WindowSize / 2
    
    ; Safety checks
    If SignalLength < WindowSize Or WindowSize <= 2 Or HopSize <= 0 : ProcedureReturn 0 : EndIf
    
    ; Calculate how many frames will fit into the signal
    totalFrames = 1 + Int((SignalLength - WindowSize) / HopSize)
    If totalFrames <= 0 : ProcedureReturn 0 : EndIf
    
    ; Allocate the flat 2D output array for magnitudes (only storing the positive frequencies up to Nyquist)
    ; The size is totalFrames * (halfN + 1)
    Dim OutputMag(totalFrames * (halfN + 1) - 1)
    
    ; Allocate a temporary complex array for the active FFT frame
    Dim WorkFrame.Complex::TComplex(WindowSize - 1)
    
    ; Pre-calculate dB conversion factors to speed up the inner loop
    Protected.d log10_factor = 20.0 / Log(10.0)
    Protected.d min_threshold = 1e-7
    
    ; Process the signal frame by frame
    For frameIdx = 0 To totalFrames - 1
      sampleIdx = frameIdx * HopSize
      
      ; 1. Extract samples from input signal into complex workspace
      For I = 0 To WindowSize - 1
        WorkFrame(I)\re = InputSignal(sampleIdx + I)
        WorkFrame(I)\im = 0.0 ; Real input signal has no imaginary part initially
      Next
      
      ; 2. Apply the window function (in-place)
      ApplyFilterWindow(WorkFrame(), WindowSize, FiltWinType, WindowParam)
      
      ; 3. Execute the forward FFT (in-place)
      FFT_Radix2_cmplx(WorkFrame(), WindowSize)
      
      ; 4. Calculate magnitudes directly into the flat 2D output array
      Protected.i outputOffset = frameIdx * (halfN + 1)
      Protected.d r, im, mag
      
      For I = 0 To halfN
        r = WorkFrame(I)\re
        im = WorkFrame(I)\im
        mag = Sqr(r * r + im * im)
        
        ; Convert to dB scale for visual representation (Spectrogram)
        If mag < min_threshold
          mag = min_threshold
        EndIf
        
        OutputMag(outputOffset + I) = Log(mag) * log10_factor
      Next
    Next frameIdx
    
    ProcedureReturn totalFrames
  EndProcedure
  
  ; ============================================================================
  ; NAME: GetMagnitudeSpectrum
  ; DESC: Calculates the single-sided magnitude spectrum (0 to Nyquist, N/2 bins)
  ; DESC: from complex FFT frequency-domain data, optionally converting to
  ; DESC: decibels (dB). Automatically resizes the output array Mag().
  ; VAR(Z.Complex::TComplex(1)) : Complex frequency-domain array after FFT
  ; VAR(N.i) : Full FFT size (must match the size used in FFT)
  ; VAR(Mag.d(1)) : Output array automatically resized to N/2 receiving magnitude values
  ; VAR(AsDecibels.i) : #True to convert magnitudes to logarithmic dB scale (default: #False)
  ; VAR(RefLevel.d) : Reference amplitude level for 0 dB calculation (default: 1.0)
  ; RET : None (Void)
  ; ============================================================================
  Procedure GetMagnitudeSpectrum(Array Z.Complex::TComplex(1), N.i, Array Mag.d(1), AsDecibels.i = #False, RefLevel.d = 1.0)
    Protected.i I, halfN
    Protected.d real, imag, magnitude
    
    If N <= 2 : ProcedureReturn : EndIf
    
    ; For real input signals, the spectrum is symmetric.
    ; We only need the first half (from 0 to Nyquist frequency).
    halfN = N / 2
    Dim Mag(halfN)
    
    If AsDecibels
      ; Pre-calculate constant factor for dB translation: 20 * Log10(x)
      ; In PureBasic, Log(x) is the natural logarithm (ln). 
      ; To get Log10, we divide by Log(10).
      Protected.d log10_factor = 20.0 / Log(10.0)
      Protected.d inv_ref = 1.0 / RefLevel
      
      ; Avoid Log(0) errors by introducing a tiny threshold (-140 dB baseline)
      Protected.d min_threshold = 1e-7 
      
      For I = 0 To halfN
        real = Z(I)\re
        imag = Z(I)\im
        
        ; Calculate Euclidean distance (Magnitude = Sqr(Re^2 + Im^2))
        magnitude = Sqr(real * real + imag * imag)
        
        ; Apply reference and scale to Decibels (dBFS)
        magnitude * inv_ref
        If magnitude < min_threshold
          magnitude = min_threshold
        EndIf
        
        Mag(I) = Log(magnitude) * log10_factor
      Next
      
    Else
      ; Linear Magnitude scale
      For I = 0 To halfN
        real = Z(I)\re
        imag = Z(I)\im
        Mag(I) = Sqr(real * real + imag * imag)
      Next
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: CombineMagPhase1D_Split
  ; DESC: Combines the spectral magnitude from a primary 1D split-complex FFT
  ; DESC: spectrum with the phase from a secondary spectrum (cross-synthesis /
  ; DESC: vocoding), blended smoothly by the factor Blend.
  ; VAR(SrcMagRe.d(1)) : Real part of the magnitude-source spectrum
  ; VAR(SrcMagIm.d(1)) : Imaginary part of the magnitude-source spectrum
  ; VAR(SrcPhaseRe.d(1)) : Real part of the phase-source spectrum
  ; VAR(SrcPhaseIm.d(1)) : Imaginary part of the phase-source spectrum
  ; VAR(DstRe.d(1)) : Output array receiving the combined Real part
  ; VAR(DstIm.d(1)) : Output array receiving the combined Imaginary part
  ; VAR(N.i) : Number of frequency bins to process
  ; VAR(Blend.d) : Phase blend factor (0.0 = original SrcMag phase, 1.0 = full SrcPhase, default: 1.0)
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  Procedure.i CombineMagPhase1D_Split(Array SrcMagRe.d(1), Array SrcMagIm.d(1), Array SrcPhaseRe.d(1), Array SrcPhaseIm.d(1), Array DstRe.d(1), Array DstIm.d(1), N.i, Blend.d = 1.0)
    Protected i.i, magA.d, phaseA.d, phaseB.d, finalPhase.d
    If N <= 0 : ProcedureReturn #False : EndIf

    For i = 0 To N - 1
      magA   = Sqr(SrcMagRe(i) * SrcMagRe(i) + SrcMagIm(i) * SrcMagIm(i))
      phaseB = ATan2(SrcPhaseRe(i), SrcPhaseIm(i))

      If Blend >= 1.0
        finalPhase = phaseB
      ElseIf Blend <= 0.0
        finalPhase = ATan2(SrcMagRe(i), SrcMagIm(i))
      Else
        phaseA     = ATan2(SrcMagRe(i), SrcMagIm(i))
        finalPhase = phaseA * (1.0 - Blend) + phaseB * Blend
      EndIf

      DstRe(i) = magA * Cos(finalPhase)
      DstIm(i) = magA * Sin(finalPhase)
    Next
    ProcedureReturn #True
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- 2D FFT for Images ...
  ;- ----------------------------------------------------------------------
  
  ; ==========================================================================
  ; 2D FAST FOURIER TRANSFORMATION (2D-FFT) & PHASE/MAGNITUDE PROCESSING
  ; ==========================================================================
  ; CONCEPT:
  ; Any 2D data grid (images, heightmaps, audio spectrograms, or raw data) can
  ; be interpreted as a 2D signal composed of horizontal and vertical sine/cosine
  ; waves. FFT2D transforms spatial data (pixels/values) into the frequency
  ; domain, splitting the information into two fundamental components:
  ;
  ;   1. MAGNITUDE (Amplitude):
  ;      Represents the strength/contrast of frequencies (how much of each wave
  ;      is present). Low frequencies near the corners represent smooth gradients
  ;      and overall brightness; high frequencies represent fine details and noise.
  ;
  ;   2. PHASE (Wave Alignment):
  ;      Represents the exact spatial position and timing of all waves relative to
  ;      each other. Surprisingly, the Phase holds almost the entire structural
  ;      information (edges, shapes, contours, and layout) of an image or dataset!
  ;
  ; WHAT YOU CAN DO WITH THIS:
  ;   * Phase Swapping & Morphing (Demo Effects):
  ;     Combine the Magnitude of Image A with the Phase of Image B using
  ;     CombineMagPhase2D_Split(). The result will clearly show the shapes and
  ;     structures of Image B rendered with the contrast/colors of Image A.
  ;     Animating the 'Blend' parameter (0.0 -> 1.0) creates a wave-like morph.
  ;
  ;   * Frequency-Domain Filtering (Blur, Sharpen, Edge Detection):
  ;     Zeroing out high-frequency bins before calling IFFT2D produces a fast,
  ;     artifact-free low-pass blur. Zeroing out low frequencies acts as a
  ;     high-pass edge detector.
  ;
  ;   * Periodic Noise Removal & Texture Synthesis:
  ;     Remove regular scanlines or patterns by attenuating specific frequency
  ;     spikes, or randomize phases while keeping magnitudes to generate organic,
  ;     tileable textures (procedural clouds, noise, water surfaces).
  ;
  ; USAGE WORKFLOW (Split Arrays):
  ;   1. Convert image to 2D arrays via IMG::ImageToSignal2D() (Width/Height = 2^n)
  ;   2. Transform to frequency domain: DSP::FFT2D_Split(Re(), Im(), W, H)
  ;   3. Manipulate frequencies, magnitudes, or phases (e.g. CombineMagPhase2D_Split)
  ;   4. Transform back to spatial domain: DSP::IFFT2D_Split(Re(), Im(), W, H)
  ;   5. Write result back to image via IMG::Signal2DToImage()
  ; ==========================================================================

  ; ============================================================================
  ; NAME: Internal_FFT2D_cmplx
  ; DESC: Internal row-column helper routine for computing the 2D Forward
  ; DESC: (Direction = 1) and Inverse (Direction = -1) Fast Fourier Transform
  ; DESC: in-place on a 2D complex matrix.
  ; VAR(Z.Complex::TComplex(2)) : 2D complex matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; VAR(Direction.i) : Transform direction (1 = Forward FFT, -1 = Inverse IFFT)
  ; RET.i : #True on success, #False on invalid dimensions or direction
  ; ============================================================================
  Procedure.i Internal_FFT2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i, Direction.i)
    Protected x.i, y.i
    Protected Dim Row.Complex::TComplex(Width - 1)
    Protected Dim Col.Complex::TComplex(Height - 1)

    ; 1. Transform all rows (X-axis)
    For y = 0 To Height - 1
      For x = 0 To Width - 1
        Row(x) = Z(x, y)
      Next

      If Direction = 1
        FFT_Radix2_cmplx(Row(), Width)
      Else
        IFFT_Radix2_cmplx(Row(), Width)
      EndIf

      For x = 0 To Width - 1
        Z(x, y) = Row(x)
      Next
    Next

    ; 2. Transform all columns (Y-axis)
    For x = 0 To Width - 1
      For y = 0 To Height - 1
        Col(y) = Z(x, y)
      Next

      If Direction = 1
        FFT_Radix2_cmplx(Col(), Height)
      Else
        IFFT_Radix2_cmplx(Col(), Height)
      EndIf

      For y = 0 To Height - 1
        Z(x, y) = Col(y)
      Next
    Next

    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: FFT2D_cmplx
  ; DESC: Computes the 2D Forward Fast Fourier Transform (Radix-2) in-place on
  ; DESC: a 2D complex matrix (e.g., for frequency-domain image processing).
  ; VAR(Z.Complex::TComplex(2)) : 2D complex matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; RET.i : #True on success, #False on invalid dimensions
  ; ============================================================================
  Procedure.i FFT2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)
    ProcedureReturn Internal_FFT2D_cmplx(Z(), Width, Height, 1)
  EndProcedure

  ; Performs a 2D inverse Fast Fourier Transformation (In-Place, Radix-2).
  Procedure.i IFFT2D_cmplx(Array Z.Complex::TComplex(2), Width.i, Height.i)
    ProcedureReturn Internal_FFT2D_cmplx(Z(), Width, Height, -1)
  EndProcedure

  ; ============================================================================
  ; NAME: IFFT2D_cmplx
  ; DESC: Computes the 2D Inverse Fast Fourier Transform (Radix-2) in-place on
  ; DESC: a 2D complex matrix, reconstructing spatial-domain image data.
  ; VAR(Z.Complex::TComplex(2)) : 2D complex matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; RET.i : #True on success, #False on invalid dimensions
  ; ============================================================================
  Procedure.i CombineMagPhase2D(Array SourceMag.Complex::TComplex(2), Array SourcePhase.Complex::TComplex(2), Array Dest.Complex::TComplex(2), Width.i, Height.i, Blend.d = 1.0)
    Protected x.i, y.i
    Protected MagA.d, PhaseA.d, PhaseB.d, FinalPhase.d

    For y = 0 To Height - 1
      For x = 0 To Width - 1
        ; Extract magnitude from SourceMag
        MagA = Sqr(SourceMag(x, y)\re * SourceMag(x, y)\re + SourceMag(x, y)\im * SourceMag(x, y)\im)
        
        ; Extract phase angle from SourcePhase (Note: PureBasic uses ATan2(x, y) -> Real, Imag)
        PhaseB = ATan2(SourcePhase(x, y)\re, SourcePhase(x, y)\im)

        If Blend >= 1.0
          FinalPhase = PhaseB
        ElseIf Blend <= 0.0
          FinalPhase = ATan2(SourceMag(x, y)\re, SourceMag(x, y)\im)
        Else
          PhaseA = ATan2(SourceMag(x, y)\re, SourceMag(x, y)\im)
          FinalPhase = PhaseA * (1.0 - Blend) + PhaseB * Blend
        EndIf

        ; Reconstruct complex number from magnitude and phase
        Dest(x, y)\re = MagA * Cos(FinalPhase)
        Dest(x, y)\im = MagA * Sin(FinalPhase)
      Next
    Next

    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: Internal_FFT2D_Split
  ; DESC: Internal row-column helper routine for computing the 2D Forward
  ; DESC: (Direction = 1) and Inverse (Direction = -1) Fast Fourier Transform
  ; DESC: in-place using separate Real and Imaginary 2D matrices.
  ; VAR(Real.d(2)) : 2D real part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Imag.d(2)) : 2D imaginary part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; VAR(Direction.i) : Transform direction (1 = Forward FFT, -1 = Inverse IFFT)
  ; RET.i : #True on success, #False on invalid dimensions or direction
  ; ============================================================================
  Procedure.i Internal_FFT2D_Split(Array Real.d(2), Array Imag.d(2), Width.i, Height.i, Direction.i)
    Protected x.i, y.i
    Protected Dim RowRe.d(Width - 1)
    Protected Dim RowIm.d(Width - 1)
    Protected Dim ColRe.d(Height - 1)
    Protected Dim ColIm.d(Height - 1)

    ; 1. Transform all rows (X-axis)
    For y = 0 To Height - 1
      For x = 0 To Width - 1
        RowRe(x) = Real(x, y)
        RowIm(x) = Imag(x, y)
      Next

      If Direction = 1
        FFT_Radix2_Split(RowRe(), RowIm(), Width)
      Else
        IFFT_Radix2_Split(RowRe(), RowIm(), Width)
      EndIf

      For x = 0 To Width - 1
        Real(x, y) = RowRe(x)
        Imag(x, y) = RowIm(x)
      Next
    Next

    ; 2. Transform all columns (Y-axis)
    For x = 0 To Width - 1
      For y = 0 To Height - 1
        ColRe(y) = Real(x, y)
        ColIm(y) = Imag(x, y)
      Next

      If Direction = 1
        FFT_Radix2_Split(ColRe(), ColIm(), Height)
      Else
        IFFT_Radix2_Split(ColRe(), ColIm(), Height)
      EndIf

      For y = 0 To Height - 1
        Real(x, y) = ColRe(y)
        Imag(x, y) = ColIm(y)
      Next
    Next

    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: FFT2D_Split
  ; DESC: Computes the 2D Forward Fast Fourier Transform (Radix-2) in-place on
  ; DESC: separate Real and Imaginary 2D matrices (e.g., for frequency-domain
  ; DESC: image processing without AoS structure overhead).
  ; VAR(Real.d(2)) : 2D real part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Imag.d(2)) : 2D imaginary part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; RET.i : #True on success, #False on invalid dimensions
  ; ============================================================================
  Procedure.i FFT2D_Split(Array Real.d(2), Array Imag.d(2), Width.i, Height.i)
    ProcedureReturn Internal_FFT2D_Split(Real(), Imag(), Width, Height, 1)
  EndProcedure

  ; ============================================================================
  ; NAME: IFFT2D_Split
  ; DESC: Computes the 2D Inverse Fast Fourier Transform (Radix-2) in-place on
  ; DESC: separate Real and Imaginary 2D matrices, reconstructing spatial-domain
  ; DESC: image data without AoS structure overhead.
  ; VAR(Real.d(2)) : 2D real part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Imag.d(2)) : 2D imaginary part matrix [0..Width-1, 0..Height-1] (In-Place)
  ; VAR(Width.i) : Matrix width in elements (must be > 2 and a power of 2)
  ; VAR(Height.i) : Matrix height in elements (must be > 2 and a power of 2)
  ; RET.i : #True on success, #False on invalid dimensions
  ; ============================================================================
  Procedure.i IFFT2D_Split(Array Real.d(2), Array Imag.d(2), Width.i, Height.i)
    ProcedureReturn Internal_FFT2D_Split(Real(), Imag(), Width, Height, -1)
  EndProcedure

  ; ============================================================================
  ; NAME: CombineMagPhase2D_Split
  ; DESC: Combines the 2D spectral magnitude from a primary split-complex FFT
  ; DESC: spectrum with the 2D phase from a secondary spectrum (image cross-
  ; DESC: synthesis / phase-swapping), blended smoothly by the factor Blend.
  ; VAR(SrcMagRe.d(2)) : 2D Real part matrix of the magnitude-source spectrum
  ; VAR(SrcMagIm.d(2)) : 2D Imaginary part matrix of the magnitude-source spectrum
  ; VAR(SrcPhaseRe.d(2)) : 2D Real part matrix of the phase-source spectrum
  ; VAR(SrcPhaseIm.d(2)) : 2D Imaginary part matrix of the phase-source spectrum
  ; VAR(DstRe.d(2)) : Output 2D matrix receiving the combined Real part
  ; VAR(DstIm.d(2)) : Output 2D matrix receiving the combined Imaginary part
  ; VAR(Width.i) : Matrix width in frequency bins
  ; VAR(Height.i) : Matrix height in frequency bins
  ; VAR(Blend.d) : Phase blend factor (0.0 = original SrcMag phase, 1.0 = full SrcPhase, default: 1.0)
  ; RET.i : #True on success, #False on invalid dimensions
  ; ============================================================================
  Procedure.i CombineMagPhase2D_Split(Array SrcMagRe.d(2), Array SrcMagIm.d(2), Array SrcPhaseRe.d(2), Array SrcPhaseIm.d(2), Array DstRe.d(2), Array DstIm.d(2), Width.i, Height.i, Blend.d = 1.0)
    Protected x.i, y.i
    Protected MagA.d, PhaseA.d, PhaseB.d, FinalPhase.d

    For y = 0 To Height - 1
      For x = 0 To Width - 1
        ; Extract magnitude from SourceMag
        MagA = Sqr(SrcMagRe(x, y) * SrcMagRe(x, y) + SrcMagIm(x, y) * SrcMagIm(x, y))

        ; Extract phase angle from SourcePhase (Note: PureBasic uses ATan2(x, y) -> Real, Imag)
        PhaseB = ATan2(SrcPhaseRe(x, y), SrcPhaseIm(x, y))

        If Blend >= 1.0
          FinalPhase = PhaseB
        ElseIf Blend <= 0.0
          FinalPhase = ATan2(SrcMagRe(x, y), SrcMagIm(x, y))
        Else
          PhaseA = ATan2(SrcMagRe(x, y), SrcMagIm(x, y))
          FinalPhase = PhaseA * (1.0 - Blend) + PhaseB * Blend
        EndIf

        ; Reconstruct split real and imaginary parts from magnitude and phase
        DstRe(x, y) = MagA * Cos(FinalPhase)
        DstIm(x, y) = MagA * Sin(FinalPhase)
      Next
    Next

    ProcedureReturn #True
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Hilpert Transformation
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; HILBERT TRANSFORM & ANALYTIC SIGNAL
  ; ============================================================================
  ; What is the Hilbert Transform?
  ;   The Hilbert transform is a linear operator that shifts the phase of every
  ;   positive frequency component of a real-valued signal by -90 degrees (-pi/2)
  ;   and every negative frequency component by +90 degrees (+pi/2), without
  ;   changing the amplitudes.
  ;
  ;   Combining the original real signal x(t) as the real part and its Hilbert
  ;   transform H{x(t)} as the imaginary part forms the complex "Analytic Signal":
  ;     z(t) = x(t) + j * H{x(t)}
  ;
  ; Implementation Note:
  ;   In this module, the analytic signal is computed efficiently via FFT/IFFT
  ;   by zeroing out negative frequencies (bins N/2+1 .. N-1) and doubling the
  ;   positive frequencies (bins 1 .. N/2-1), leaving DC (0) and Nyquist (N/2)
  ;   unchanged.
  ;
  ; Common DSP Applications:
  ;   - Envelope Detection: Extracting the instantaneous amplitude (AM demodulation)
  ;     via A(t) = Sqr(Re(t)^2 + Im(t)^2).
  ;   - Instantaneous Phase & Frequency: Tracking rapid frequency changes (FM
  ;     demodulation, chirp analysis) from the phase angle ATan2(Re(t), Im(t)).
  ;   - Single-Sideband (SSB) Modulation: Shifting signal spectra without creating
  ;     mirrored image frequencies.
  ;   - Quadrature Signal Generation: Creating I/Q data pairs from real sensor
  ;     or audio streams.
  ; ============================================================================
  
  ; ============================================================================
  ; NAME: Hilbert_Split
  ; DESC: Computes the Analytic Signal via Hilbert Transform using split arrays.
  ; DESC: OutReal() receives the original signal, OutImag() receives the
  ; DESC: 90-degree phase-shifted Hilbert signal.
  ; VAR(InputSignal.d(1)) : Raw input signal array (time domain, real values)
  ; VAR(OutReal.d(1)) : Output array receiving the real part (original signal)
  ; VAR(OutImag.d(1)) : Output array receiving the imaginary part (90 deg shifted)
  ; VAR(N.i) : Number of samples (must be a power of 2, > 2)
  ; RET.i : #True on success, #False if N is invalid
  ; ============================================================================
  Procedure.i Hilbert_Split(Array InputSignal.d(1), Array OutReal.d(1), Array OutImag.d(1), N.i)
    Protected i.i, halfN.i
  
    ; Saftey Check: N > 2 And N = 2^x
    If Not mac_IsPowerOf2(N)
      ProcedureReturn #False
    EndIf
  
    halfN = N / 2
  
    ; Ziel-Arrays auf passende Größe bringen
    Dim OutReal(N - 1)
    Dim OutImag(N - 1)
  
    ; 1. Eingangssignal in Realteil kopieren, Imaginärteil mit 0 initialisieren
    For i = 0 To N - 1
      OutReal(i) = InputSignal(i)
      OutImag(i) = 0.0
    Next
  
    ; 2. Vorwärts-FFT ausführen (deine Modul-Funktion skaliert bereits automatisch mit 1/N)
    FFT_Radix2_Split(OutReal(), OutImag(), N)
  
    ; 3. Spektrum für das analytische Signal anpassen:
    ;    - Bin 0 (DC) und Bin N/2 (Nyquist) bleiben unverändert (Faktor 1)
    ;    - Positive Frequenzen (1 bis N/2 - 1) verdoppeln
    For i = 1 To halfN - 1
      OutReal(i) * 2.0
      OutImag(i) * 2.0
    Next
  
    ;    - Negative Frequenzen (N/2 + 1 bis N - 1) auf 0 setzen
    For i = halfN + 1 To N - 1
      OutReal(i) = 0.0
      OutImag(i) = 0.0
    Next
  
    ; 4. Rückwärts-FFT ausführen (ohne 1/N Skalierung, passt exakt zu deiner FFT_Radix2_Split)
    IFFT_Radix2_Split(OutReal(), OutImag(), N)
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: Hilbert_cmplx
  ; DESC: Computes the Analytic Signal via Hilbert Transform (In-Place) on a
  ; DESC: complex array. Input signal is expected in Z()\re (with Z()\im = 0).
  ; DESC: On return, Z()\re holds the original signal and Z()\im holds the
  ; DESC: 90-degree phase-shifted Hilbert signal.
  ; VAR(Z.Complex::TComplex(1)) : Complex data array (In-Place, size >= N)
  ; VAR(N.i) : Number of samples (must be a power of 2, > 2)
  ; RET.i : #True on success, #False if N is invalid
  ; ============================================================================
  Procedure.i Hilbert_cmplx(Array Z.Complex::TComplex(1), N.i)
    Protected i.i, halfN.i
  
   ; Saftey Check: N > 2 And N = 2^x
    If Not mac_IsPowerOf2(N)
      ProcedureReturn #False
    EndIf
  
    halfN = N / 2
  
    ; 1. Imaginärteil sicherheitshalber auf 0.0 setzen, falls noch alte Daten im Array stehen
    For i = 0 To N - 1
      Z(i)\im = 0.0
    Next
  
    ; 2. Vorwärts-FFT ausführen (deine Modul-Funktion skaliert bereits automatisch mit 1/N)
    FFT_Radix2_cmplx(Z(), N)
  
    ; 3. Spektrum für das analytische Signal anpassen:
    ;    - Bin 0 (DC) und Bin N/2 (Nyquist) bleiben unverändert (Faktor 1)
    ;    - Positive Frequenzen (1 bis N/2 - 1) verdoppeln
    For i = 1 To halfN - 1
      Z(i)\re * 2.0
      Z(i)\im * 2.0
    Next
  
    ;    - Negative Frequenzen (N/2 + 1 bis N - 1) auf 0 setzen
    For i = halfN + 1 To N - 1
      Z(i)\re = 0.0
      Z(i)\im = 0.0
    Next
  
    ; 4. Rückwärts-FFT ausführen (ohne 1/N Skalierung, passt exakt zu deiner FFT_Radix2_cmplx)
    IFFT_Radix2_cmplx(Z(), N)
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: GetHilbertEnvelope_Split
  ; DESC: Computes the instantaneous amplitude (envelope) of a real-valued
  ; DESC: time-domain signal via Hilbert Transform.
  ; VAR(InputSignal.d(1)) : Raw input signal array (time domain, real values)
  ; VAR(OutEnvelope.d(1)) : Output array receiving the amplitude envelope
  ; VAR(N.i) : Number of samples (must be a power of 2, > 2)
  ; RET.i : #True on success, #False if N is invalid
  ; ============================================================================
  Procedure.i GetHilbertEnvelope_Split(Array InputSignal.d(1), Array OutEnvelope.d(1), N.i)
    Protected i.i
    Protected Dim TempRe.d(0)
    Protected Dim TempIm.d(0)
  
    If Not Hilbert_Split(InputSignal(), TempRe(), TempIm(), N)
      ProcedureReturn #False
    EndIf
  
    Dim OutEnvelope(N - 1)
  
    For i = 0 To N - 1
      OutEnvelope(i) = Sqr(TempRe(i) * TempRe(i) + TempIm(i) * TempIm(i))
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: GetHilbertEnvelope_cmplx
  ; DESC: Computes the instantaneous amplitude (envelope) from an already
  ; DESC: computed complex analytic signal (e.g. from Hilbert_cmplx).
  ; VAR(Z.Complex::TComplex(1)) : Complex analytic signal array (size >= N)
  ; VAR(OutEnvelope.d(1)) : Output array receiving the amplitude envelope
  ; VAR(N.i) : Number of samples (must be > 0)
  ; RET.i : #True on success, #False if N <= 0
  ; ============================================================================
  Procedure.i GetHilbertEnvelope_cmplx(Array Z.Complex::TComplex(1), Array OutEnvelope.d(1), N.i)
    Protected i.i
  
    If N <= 0
      ProcedureReturn #False
    EndIf
  
    Dim OutEnvelope(N - 1)
  
    For i = 0 To N - 1
      OutEnvelope(i) = Sqr(Z(i)\re * Z(i)\re + Z(i)\im * Z(i)\im)
    Next
  
    ProcedureReturn #True
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Digital Filters
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: IIR_SetupLowPass
  ; DESC: Calculates the biquad filter coefficients for a standard 2nd-order
  ; DESC: Low-Pass Filter (LPF) using Audio EQ Cookbook formulas.
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CutoffHz.d) : Desired -3dB cutoff frequency in Hz
  ; VAR(Q.d) : Quality factor / resonance (default: 0.7071 for Butterworth flat response)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupLowPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, Q.d = 0.7071)
    Protected.d omega, sn, cs, alpha, a0
    
    ; Safety boundary to prevent division by zero or invalid frequencies
    If CutoffHz >= SampleRate / 2.0 : CutoffHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CutoffHz <= 0.0 : CutoffHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 0.7071 : EndIf
    
    omega = 2.0 * #PI * CutoffHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    alpha = sn / (2.0 * Q)
    
    ; a0 is the normalization factor
    a0 = 1.0 / (1.0 + alpha)
    
    ; Calculate and normalize the coefficients directly
    *Coeffs\b0 = ((1.0 - cs) / 2.0) * a0
    *Coeffs\b1 = (1.0 - cs) * a0
    *Coeffs\b2 = ((1.0 - cs) / 2.0) * a0
    *Coeffs\a1 = (-2.0 * cs) * a0
    *Coeffs\a2 = (1.0 - alpha) * a0
  EndProcedure
  
  ; ============================================================================
  ; NAME: IIR_SetupHighPass
  ; DESC: Calculates the biquad filter coefficients for a standard 2nd-order
  ; DESC: High-Pass Filter (HPF) using Audio EQ Cookbook formulas.
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CutoffHz.d) : Desired -3dB cutoff frequency in Hz
  ; VAR(Q.d) : Quality factor / resonance (default: 0.7071 for Butterworth flat response)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupHighPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, Q.d = 0.7071)
    Protected.d omega, sn, cs, alpha, a0
    
    If CutoffHz >= SampleRate / 2.0 : CutoffHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CutoffHz <= 0.0 : CutoffHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 0.7071 : EndIf
    
    omega = 2.0 * #PI * CutoffHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    alpha = sn / (2.0 * Q)
    
    a0 = 1.0 / (1.0 + alpha)
    
    *Coeffs\b0 = ((1.0 + cs) / 2.0) * a0
    *Coeffs\b1 = -(1.0 + cs) * a0
    *Coeffs\b2 = ((1.0 + cs) / 2.0) * a0
    *Coeffs\a1 = (-2.0 * cs) * a0
    *Coeffs\a2 = (1.0 - alpha) * a0
  EndProcedure
    
  ; ============================================================================
  ; NAME: IIR_SetupBandPass
  ; DESC: Calculates the biquad filter coefficients for a standard 2nd-order
  ; DESC: Band-Pass Filter (BPF) with constant 0 dB peak gain.
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CenterHz.d) : Center frequency of the passband in Hz
  ; VAR(Q.d) : Quality factor (default: 1.0; higher values produce a narrower band)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupBandPass(*Coeffs.TBiquadCoeffs, SampleRate.d, CenterHz.d, Q.d = 1.0)
    Protected.d omega, sn, cs, alpha, a0
    
    ; Safety boundaries
    If CenterHz >= SampleRate / 2.0 : CenterHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CenterHz <= 0.0 : CenterHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 1.0 : EndIf
    
    omega = 2.0 * #PI * CenterHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    alpha = sn / (2.0 * Q)
    
    ; Inverted normalization factor
    a0 = 1.0 / (1.0 + alpha)
    
    *Coeffs\b0 = alpha * a0
    *Coeffs\b1 = 0.0
    *Coeffs\b2 = -alpha * a0
    *Coeffs\a1 = (-2.0 * cs) * a0
    *Coeffs\a2 = (1.0 - alpha) * a0
  EndProcedure
  
  ; ============================================================================
  ; NAME: IIR_SetupNotch
  ; DESC: Calculates the biquad filter coefficients for a standard 2nd-order
  ; DESC: Notch (Band-Reject) Filter to eliminate specific unwanted frequencies
  ; DESC: (e.g., 50 Hz / 60 Hz mains hum).
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(NotchHz.d) : Center frequency to be attenuated/cut out in Hz
  ; VAR(Q.d) : Quality factor (default: 10.0; higher values produce a narrower, sharper cut)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupNotch(*Coeffs.TBiquadCoeffs, SampleRate.d, NotchHz.d, Q.d = 10.0)
    Protected.d omega, sn, cs, alpha, a0
    
    ; Safety boundaries
    If NotchHz >= SampleRate / 2.0 : NotchHz = (SampleRate / 2.0) - 1.0 : EndIf
    If NotchHz <= 0.0 : NotchHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 10.0 : EndIf
    
    omega = 2.0 * #PI * NotchHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    alpha = sn / (2.0 * Q)
    
    ; Inverted normalization factor
    a0 = 1.0 / (1.0 + alpha)
    
    *Coeffs\b0 = 1.0 * a0
    *Coeffs\b1 = (-2.0 * cs) * a0
    *Coeffs\b2 = 1.0 * a0
    *Coeffs\a1 = (-2.0 * cs) * a0
    *Coeffs\a2 = (1.0 - alpha) * a0
  EndProcedure
  
  ; ============================================================================
  ; NAME: IIR_SetupLowShelf
  ; DESC: Calculates the biquad filter coefficients for a 2nd-order Low-Shelf
  ; DESC: Filter (bass boost/cut control).
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CutoffHz.d) : Shelf turnover frequency in Hz
  ; VAR(GainDB.d) : Boost or cut amount in decibels (e.g., +6.0 for boost, -6.0 for cut)
  ; VAR(Q.d) : Quality factor controlling transition slope steepness (default: 0.7071)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupLowShelf(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, GainDB.d, Q.d = 0.7071)
    Protected.d omega, sn, cs, alpha, a0, A, beta
    
    ; Safety boundaries
    If CutoffHz >= SampleRate / 2.0 : CutoffHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CutoffHz <= 0.0 : CutoffHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 0.7071 : EndIf
    
    omega = 2.0 * #PI * CutoffHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    
    ; A represents the linear amplitude ratio derived from GainDB
    A     = Pow(10.0, GainDB / 40.0)
    beta  = Sqr(A) / Q
    alpha = sn / 2.0 * beta
    
    ; Inverted normalization factor
    a0 = 1.0 / ((A + 1.0) + (A - 1.0) * cs + 2.0 * Sqr(A) * alpha)
    
    *Coeffs\b0 = (A * ((A + 1.0) - (A - 1.0) * cs + 2.0 * Sqr(A) * alpha)) * a0
    *Coeffs\b1 = (2.0 * A * ((A - 1.0) - (A + 1.0) * cs)) * a0
    *Coeffs\b2 = (A * ((A + 1.0) - (A - 1.0) * cs - 2.0 * Sqr(A) * alpha)) * a0
    *Coeffs\a1 = (-2.0 * ((A - 1.0) + (A + 1.0) * cs)) * a0
    *Coeffs\a2 = ((A + 1.0) + (A - 1.0) * cs - 2.0 * Sqr(A) * alpha) * a0
  EndProcedure
  
  ; ============================================================================
  ; NAME: IIR_SetupHighShelf
  ; DESC: Calculates the biquad filter coefficients for a 2nd-order High-Shelf
  ; DESC: Filter (treble boost/cut control).
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CutoffHz.d) : Shelf turnover frequency in Hz
  ; VAR(GainDB.d) : Boost or cut amount in decibels (e.g., +6.0 for boost, -6.0 for cut)
  ; VAR(Q.d) : Quality factor controlling transition slope steepness (default: 0.7071)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupHighShelf(*Coeffs.TBiquadCoeffs, SampleRate.d, CutoffHz.d, GainDB.d, Q.d = 0.7071)
    Protected.d omega, sn, cs, alpha, a0, A, beta
    
    ; Safety boundaries
    If CutoffHz >= SampleRate / 2.0 : CutoffHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CutoffHz <= 0.0 : CutoffHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 0.7071 : EndIf
    
    omega = 2.0 * #PI * CutoffHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    
    A     = Pow(10.0, GainDB / 40.0)
    beta  = Sqr(A) / Q
    alpha = sn / 2.0 * beta
    
    ; Inverted normalization factor
    a0 = 1.0 / ((A + 1.0) - (A - 1.0) * cs + 2.0 * Sqr(A) * alpha)
    
    *Coeffs\b0 = (A * ((A + 1.0) + (A - 1.0) * cs + 2.0 * Sqr(A) * alpha)) * a0
    *Coeffs\b1 = (-2.0 * A * ((A - 1.0) + (A + 1.0) * cs)) * a0
    *Coeffs\b2 = (A * ((A + 1.0) + (A - 1.0) * cs - 2.0 * Sqr(A) * alpha)) * a0
    *Coeffs\a1 = (2.0 * ((A - 1.0) - (A + 1.0) * cs)) * a0
    *Coeffs\a2 = ((A + 1.0) - (A - 1.0) * cs - 2.0 * Sqr(A) * alpha) * a0
  EndProcedure
  
  ; ============================================================================
  ; NAME: IIR_SetupPeakingEQ
  ; DESC: Calculates the biquad filter coefficients for a 2nd-order Parametric
  ; DESC: Peaking Equalizer Filter.
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to structure receiving the computed coefficients
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(CenterHz.d) : Center frequency of the EQ band in Hz
  ; VAR(GainDB.d) : Boost or cut amount in decibels (e.g., +3.5 dB or -6.0 dB)
  ; VAR(Q.d) : Quality factor controlling bell curve width (default: 1.0; higher = narrower)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_SetupPeakingEQ(*Coeffs.TBiquadCoeffs, SampleRate.d, CenterHz.d, GainDB.d, Q.d = 1.0)
    Protected.d omega, sn, cs, alpha, a0, A
    
    ; Safety boundaries
    If CenterHz >= SampleRate / 2.0 : CenterHz = (SampleRate / 2.0) - 1.0 : EndIf
    If CenterHz <= 0.0 : CenterHz = 1.0 : EndIf
    If Q <= 0.0 : Q = 1.0 : EndIf
    
    omega = 2.0 * #PI * CenterHz / SampleRate
    sn    = Sin(omega)
    cs    = Cos(omega)
    alpha = sn / (2.0 * Q)
    
    ; A represents the linear amplitude ratio derived from GainDB
    A     = Pow(10.0, GainDB / 40.0)
    
    ; Inverted normalization factor (divided by alpha/A for matching boost/cut symmetry)
    a0 = 1.0 / (1.0 + alpha / A)
    
    *Coeffs\b0 = (1.0 + alpha * A) * a0
    *Coeffs\b1 = (-2.0 * cs) * a0
    *Coeffs\b2 = (1.0 - alpha * A) * a0
    *Coeffs\a1 = (-2.0 * cs) * a0
    *Coeffs\a2 = (1.0 - alpha / A) * a0
  EndProcedure
  ; Example 3-Band-EQ:
  ; IIR_ProcessBlock(Signal(), Length, @CoeffsBand1, @StateBand1)
  ; IIR_ProcessBlock(Signal(), Length, @CoeffsBand2, @StateBand2)
  ; IIR_ProcessBlock(Signal(), Length, @CoeffsBand3, @StateBand3)
  
  ; ============================================================================
  ; NAME: IIR_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place using a 2nd-order
  ; DESC: Biquad IIR filter.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(*Coeffs.TBiquadCoeffs) : Pointer to pre-calculated filter coefficients
  ; VAR(*State.TBiquadState) : Pointer to persistent filter state (clear before new stream)
  ; RET : None (Void)
  ; ============================================================================
  Procedure IIR_ProcessBlock(Array Signal.d(1), Length.i, *Coeffs.TBiquadCoeffs, *State.TBiquadState)
    Protected.i I
    Protected.d in, out
    
    ; Local caching of coefficients for speed (keeps them in CPU registers)
    Protected.d b0 = *Coeffs\b0
    Protected.d b1 = *Coeffs\b1
    Protected.d b2 = *Coeffs\b2
    Protected.d a1 = *Coeffs\a1
    Protected.d a2 = *Coeffs\a2
    
    ; Local caching of the historical states
    Protected.d x1 = *State\x1
    Protected.d x2 = *State\x2
    Protected.d y1 = *State\y1
    Protected.d y2 = *State\y2
    
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; Standard Direct Form I Biquad difference equation
      out = (b0 * in) + (b1 * x1) + (b2 * x2) - (a1 * y1) - (a2 * y2)
      
      ; Shift history
      x2 = x1
      x1 = in
      y2 = y1
      y1 = out
      
      ; Write output back to array
      Signal(I) = out
    Next
    
    ; Write local history cache back to the persistent state structure
    *State\x1 = x1
    *State\x2 = x2
    *State\y1 = y1
    *State\y2 = y2
  EndProcedure
  
  ; Ein Allpass-Filter ist ein faszinierendes mathematisches Werkzeug in der DSP. 
  ; Seine Besonderheit: Wenn man ein weißes Rauschen durchschickst, bleibt die Lautstärke über 
  ; den gesamten Frequenzbereich exakt gleich (daher der Name „All-Pass“). 
  ; Allerdings verschiebt der Filter die Phase der Frequenzen abhängig von der Frequenz.
  ; 
  ; Wozu?
  ; 
  ; 1. Phaser-Effekt: Wenn man Allpass-gefilterte Signal mit dem Originalsignal mischst,
  ; entstehen durch die Phasenverschiebungen Auslöschungen (Kammfilter). 
  ; Moduliert man nun die Allpässe, wandern diese Auslöschungen – der klassische „Phaser“-Sound entsteht.
  ; 
  ; 2. Künstlicher Hall (Schroeder-Reverb): 
  ; Ein einfaches Echo (Delay) klingt metallisch und flach. Schaltet man jedoch Allpass-Filter in Reihe,
  ; brechen diese die harten Echos auf und erzeugen eine extrem dichte, natürliche Echodichte,
  ; die für die Simulation von Raumhall unerlässlich ist.
  ; In der Praxis (besonders im Hall-Design) nutzt man meistens den Schroeder-Allpass im Zeitbereich.
  ; Dieser kombiniert eine kurze Verzögerungsleitung (Delay-Line) mit einer internen Vorwärts- und Rückwärtskopplung.
  

  ; ============================================================================
  ; NAME: Allpass_InitState
  ; DESC: Initializes and allocates the internal delay ring buffer for a
  ; DESC: Schroeder Allpass filter state.
  ; VAR(*State.TAllpassState) : Pointer to the Allpass filter state structure
  ; VAR(DelaySamples.i) : Delay length in samples (size of the ring buffer)
  ; RET : None (Void)
  ; ============================================================================
   Procedure Allpass_InitState(*State.TAllpassState, DelaySamples.i)
    If DelaySamples < 1 : DelaySamples = 1 : EndIf
    
    *State\BufferSize = DelaySamples
    Dim *State\Buffer(DelaySamples - 1)
    *State\WriteIdx = 0
  EndProcedure
  
  ; ============================================================================
  ; NAME: Allpass_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place through a Schroeder
  ; DESC: Allpass filter using a persistent delay ring buffer.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(*Cfg.TAllpassConfig) : Pointer to the Allpass filter configuration structure
  ; VAR(*State.TAllpassState) : Pointer to the persistent delay ring buffer state
  ; RET : None (Void)
  ; ============================================================================
  Procedure Allpass_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TAllpassConfig, *State.TAllpassState)
    Protected.i I, bufSize, writeIdx
    Protected.d in, out, bufOut, g
    
    ; Fetch configuration
    g = *Cfg\Gain
    Protected.i delaySamples = *Cfg\DelaySamples
    If delaySamples <= 0 : ProcedureReturn : EndIf
    
    ; Auto-init buffer if not allocated yet
    bufSize = *State\BufferSize
    If bufSize = 0
      Allpass_InitState(*State, delaySamples)
      bufSize = *State\BufferSize
    EndIf
    
    writeIdx = *State\WriteIdx
    
    ; Highly optimized core loop utilizing cached local registers
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; 1. Read delayed sample from the circular buffer
      bufOut = *State\Buffer(writeIdx)
      
      ; 2. Standard Schroeder Allpass difference equation:
      ; out = -g * in + bufOut
      out = (-g * in) + bufOut
      
      ; 3. Feed forward/backward back into the ring buffer:
      ; bufIn = in + g * bufOut
      *State\Buffer(writeIdx) = in + (g * bufOut)
      
      ; Write output back to the active signal block
      Signal(I) = out
      
      ; Advance circular write index
      writeIdx + 1
      If writeIdx >= bufSize : writeIdx = 0 : EndIf
    Next
    
    ; Save back the persistent state pointer
    *State\WriteIdx = writeIdx
  EndProcedure

  ;- ----------------------------------------------------------------------
  ;- Dynamic processors
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: Dynamics_CalcCoefs
  ; DESC: Pre-calculates exponential attack and release smoothing coefficients
  ; DESC: from millisecond time constants for sample-accurate envelope detection.
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(AttackMs.d) : Attack time constant in milliseconds
  ; VAR(ReleaseMs.d) : Release time constant in milliseconds
  ; VAR(*AttCoef.Double) : Pointer receiving the per-sample attack smoothing factor
  ; VAR(*RelCoef.Double) : Pointer receiving the per-sample release smoothing factor
  ; RET : None (Void)
  ; ============================================================================
  Procedure Dynamics_CalcCoefs(SampleRate.d, AttackMs.d, ReleaseMs.d, *AttCoef.Double, *RelCoef.Double)
    If AttackMs <= 0.0  : AttackMs = 0.1  : EndIf
    If ReleaseMs <= 0.0 : ReleaseMs = 1.0 : EndIf
    
    ; Exponential time constants
    *AttCoef\d = Exp(-1.0 / (SampleRate * (AttackMs / 1000.0)))
    *RelCoef\d = Exp(-1.0 / (SampleRate * (ReleaseMs / 1000.0)))
  EndProcedure
  
  ; ============================================================================
  ; NAME: Dynamics_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place with dynamic range
  ; DESC: compression or expansion using a persistent sidechain envelope detector.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TDynamicsConfig) : Pointer to the dynamics processor configuration structure
  ; VAR(*State.TDynamicsState) : Pointer to the persistent sidechain state
  ; RET : None (Void)
  ; ============================================================================
  Procedure Dynamics_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDynamicsConfig, *State.TDynamicsState)
    Protected.i I
    Protected.d in, abs_in, env, envDB, gainDB, gainLin
    Protected.d attCoef, relCoef
    
    ; Local caching of coefficients for speed
    Protected.d thresh = *Cfg\ThresholdDB
    Protected.d ratio  = *Cfg\Ratio
    Protected.d knee   = *Cfg\KneeDB
    Protected.i isExp  = *Cfg\IsExpander
    
    ; Get smoothed time constants
    Dynamics_CalcCoefs(SampleRate, *Cfg\AttackMs, *Cfg\ReleaseMs, @attCoef, @relCoef)
    
    ; Local caching of persistent envelope detector state
    Protected.d currentEnv = *State\Envelope
    
    ; Constants for DB conversion
    Protected.d log10_factor = 20.0 / Log(10.0)
    Protected.d inv_log10    = 1.0 / log10_factor
    Protected.d min_threshold = 1e-7
    
    For I = 0 To Length - 1
      in = Signal(I)
      abs_in = Abs(in)
      
      ; 1. Sidechain Envelope Detector (Ballistics)
      ; Peak detector with decoupled attack and release
      If abs_in > currentEnv
        currentEnv = attCoef * currentEnv + (1.0 - attCoef) * abs_in
      Else
        currentEnv = relCoef * currentEnv + (1.0 - relCoef) * abs_in
      EndIf
      
      ; Prevent Log(0)
      env = currentEnv
      If env < min_threshold : env = min_threshold : EndIf
      
      ; Convert envelope detector to decibels
      envDB = Log(env) * log10_factor
      
      ; 2. Gain Computer (Static Transfer Function)
      gainDB = 0.0
      
      If isExp = #False
        ; --- COMPRESSOR MODE ---
        If knee > 0.0 And envDB > (thresh - knee / 2.0) And envDB < (thresh + knee / 2.0)
          ; Soft Knee Compression region
          Protected.d knee_term = (envDB - thresh + knee / 2.0)
          gainDB = (1.0 / ratio - 1.0) * (knee_term * knee_term) / (2.0 * knee)
        ElseIf envDB > thresh
          ; Standard Hard Knee Compression
          gainDB = (envDB - thresh) * (1.0 / ratio - 1.0)
        EndIf
      Else
        ; --- EXPANDER MODE ---
        If knee > 0.0 And envDB > (thresh - knee / 2.0) And envDB < (thresh + knee / 2.0)
          ; Soft Knee Expansion region
          Protected.d knee_term_exp = (envDB - thresh - knee / 2.0)
          gainDB = (1.0 / ratio - 1.0) * (knee_term_exp * knee_term_exp) / (2.0 * knee)
        ElseIf envDB < thresh
          ; Standard Hard Knee Expansion (Attenuate signals below threshold)
          ; Note: ratio > 1.0 expansion slope (e.g. 1:2 means ratio = 2.0)
          gainDB = (envDB - thresh) * (ratio - 1.0)
        EndIf
      EndIf
      
      ; 3. Apply Gain Reduction
      ; Convert gain from dB back to linear factor
      gainLin = Exp(gainDB * inv_log10)
      
      ; Apply to the signal
      Signal(I) = in * gainLin
    Next
    
    ; Save back the persistent state
    *State\Envelope = currentEnv
  EndProcedure
    
  ; ============================================================================
  ; NAME: Limiter_InitState
  ; DESC: Initializes or resizes the look-ahead delay buffer for a peak limiter
  ; DESC: based on the configured look-ahead time in milliseconds.
  ; VAR(*State.TLimiterState) : Pointer to the limiter state structure
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(LookAheadMs.d) : Look-ahead window duration in milliseconds
  ; RET : None (Void)
  ; ============================================================================
  Procedure Limiter_InitState(*State.TLimiterState, SampleRate.d, LookAheadMs.d)
    If LookAheadMs <= 0.0 : LookAheadMs = 2.0 : EndIf ; Default 2ms look-ahead
    
    ; Calculate required buffer size in samples
    *State\BufferSize = Int(SampleRate * (LookAheadMs / 1000.0))
    If *State\BufferSize < 1 : *State\BufferSize = 1 : EndIf
    
    ; Allocate ring buffer and reset pointers
    Dim *State\Buffer(*State\BufferSize - 1)
    *State\WriteIdx = 0
    *State\GainEnv  = 1.0 ; Target gain starts at 1.0 (no reduction)
  EndProcedure
  
  ; ============================================================================
  ; NAME: Limiter_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place using a look-ahead
  ; DESC: brickwall/peak limiter to prevent signal clipping.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TLimiterConfig) : Pointer to the limiter configuration structure
  ; VAR(*State.TLimiterState) : Pointer to the persistent look-ahead state
  ; RET : None (Void)
  ; ============================================================================
  Procedure Limiter_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TLimiterConfig, *State.TLimiterState)
    Protected.i I, readIdx
    Protected.d in, delayedIn, abs_in, targetGain, ReleaseCoef
    
    ; Local caching of config values
    Protected.d ceilingLin = Pow(10.0, *Cfg\CeilingDB / 20.0)
    Protected.d driveLin   = Pow(10.0, -*Cfg\ThresholdDB / 20.0) ; Input gain drive
    
    ; Calculate exponential release coefficient
    Protected.d relMs = *Cfg\ReleaseMs
    If relMs <= 0.0 : relMs = 50.0 : EndIf
    ReleaseCoef = Exp(-1.0 / (SampleRate * (relMs / 1000.0)))
    
    ; Local caching of state and buffer metrics
    Protected.i bufSize  = *State\BufferSize
    Protected.i writeIdx = *State\WriteIdx
    Protected.d gainEnv  = *State\GainEnv
    
    ; If buffer wasn't initialized, do it now on the fly
    If bufSize = 0
      Limiter_InitState(*State, SampleRate, *Cfg\LookAheadMs)
      bufSize  = *State\BufferSize
      writeIdx = *State\WriteIdx
      gainEnv  = *State\GainEnv
    EndIf
    
    For I = 0 To Length - 1
      ; 1. Apply input drive (Threshold parameter drives the signal into the limiter)
      in = Signal(I) * driveLin
      
      ; 2. Push current signal into Look-Ahead Ring Buffer
      *State\Buffer(writeIdx) = in
      
      ; 3. Calculate Read Pointer (Delayed signal)
      readIdx = writeIdx + 1
      If readIdx >= bufSize : readIdx = 0 : EndIf
      delayedIn = *State\Buffer(readIdx)
      
      ; 4. Peak Detector on the NON-DELAYED input (Looking ahead!)
      abs_in = Abs(in)
      
      ; Determine ideal target gain to keep the signal below ceiling
      If abs_in > ceilingLin
        targetGain = ceilingLin / abs_in
      Else
        targetGain = 1.0
      EndIf
      
      ; 5. Gain Ballistics (Instant Attack, Exponential Release)
      ; Attack is immediate because we are looking ahead.
      If targetGain < gainEnv
        gainEnv = targetGain ; Instant attack to catch the peak
      Else
        ; Smooth recovery via release coefficient
        gainEnv = ReleaseCoef * gainEnv + (1.0 - ReleaseCoef) * targetGain
      EndIf
      
      ; 6. Apply the calculated Gain Envelope to the DELAYED signal
      Signal(I) = delayedIn * gainEnv
      
      ; Move write pointer forward
      writeIdx + 1
      If writeIdx >= bufSize : writeIdx = 0 : EndIf
    Next
    
    ; Save local register states back to persistent structures
    *State\WriteIdx = writeIdx
    *State\GainEnv  = gainEnv
  EndProcedure
    
  ; ============================================================================
  ; NAME: Gate_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place acting as a Noise
  ; DESC: Gate to attenuate signals falling below a configured threshold.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TGateConfig) : Pointer to the noise gate configuration structure
  ; VAR(*State.TGateState) : Pointer to the persistent envelope/hold state
  ; RET : None (Void)
  ; ============================================================================
  Procedure Gate_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TGateConfig, *State.TGateState)
    Protected.i I
    Protected.d in, abs_in, env, envDB, targetGain
    Protected.d attCoef, relCoef
    Protected.i holdSamplesMax
    
    ; Local caching of config values
    Protected.d threshDB = *Cfg\ThresholdDB
    Protected.d floorLin = Pow(10.0, *Cfg\FloorDB / 20.0) ; Convert floor attenuation to linear factor
    
    ; Calculate exponential time constants
    Protected.d attMs = *Cfg\AttackMs : If attMs <= 0.0 : attMs = 1.0 : EndIf
    Protected.d relMs = *Cfg\ReleaseMs : If relMs <= 0.0 : relMs = 50.0 : EndIf
    attCoef = Exp(-1.0 / (SampleRate * (attMs / 1000.0)))
    relCoef = Exp(-1.0 / (SampleRate * (relMs / 1000.0)))
    
    ; Calculate max hold samples
    holdSamplesMax = Int(SampleRate * (*Cfg\HoldMs / 1000.0))
    
    ; Local caching of persistent states
    Protected.d currentEnv  = *State\Envelope
    Protected.d currentGain = *State\GainEnv
    Protected.i holdCounter = *State\HoldSamples
    
    ; Constants for DB conversion
    Protected.d log10_factor  = 20.0 / Log(10.0)
    Protected.d min_threshold = 1e-7
    
    For I = 0 To Length - 1
      in = Signal(I)
      abs_in = Abs(in)
      
      ; 1. Signal Envelope Detector (Slight smoothing to avoid rapid chattering)
      If abs_in > currentEnv
        currentEnv = 0.1 * currentEnv + 0.9 * abs_in ; Ultra-fast tracking for gate input
      Else
        currentEnv = 0.95 * currentEnv + 0.05 * abs_in
      EndIf
      
      ; Prevent Log(0)
      env = currentEnv
      If env < min_threshold : env = min_threshold : EndIf
      envDB = Log(env) * log10_factor
      
      ; 2. Gate Logic & Hold Timer
      If envDB >= threshDB
        targetGain  = 1.0            ; Gate should be wide open
        holdCounter = holdSamplesMax ; Reset/Refresh the hold timer
      Else
        ; Signal is below threshold
        If holdCounter > 0
          targetGain = 1.0           ; Keep gate open during hold phase
          holdCounter - 1            ; Countdown
        Else
          targetGain = floorLin      ; Hold finished, target is the quiet floor
        EndIf
      EndIf
      
      ; 3. Gain Ballistics (Smoothing out the open/close actions)
      If targetGain > currentGain
        ; Opening the gate (Attack phase)
        currentGain = attCoef * currentGain + (1.0 - attCoef) * targetGain
      Else
        ; Closing the gate (Release phase)
        currentGain = relCoef * currentGain + (1.0 - relCoef) * targetGain
      EndIf
      
      ; 4. Apply Gain Envelope to the audio sample
      Signal(I) = in * currentGain
    Next
    
    ; Save back the persistent state
    *State\Envelope    = currentEnv
    *State\GainEnv     = currentGain
    *State\HoldSamples = holdCounter
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Delay and Modulation
  ;- ----------------------------------------------------------------------
    
  ; ============================================================================
  ; NAME: Delay_InitState
  ; DESC: Initializes or resizes the circular delay buffer to support the
  ; DESC: maximum required delay time in milliseconds.
  ; VAR(*State.TDelayState) : Pointer to the delay state structure
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(MaxDelayMs.d) : Maximum delay time capacity in milliseconds (default: 2000.0)
  ; RET : None (Void)
  ; ============================================================================
  Procedure Delay_InitState(*State.TDelayState, SampleRate.d, MaxDelayMs.d = 2000.0)
    If MaxDelayMs <= 0.0 : MaxDelayMs = 2000.0 : EndIf
    
    ; Calculate buffer size based on sample rate and max time
    *State\BufferSize = Int(SampleRate * (MaxDelayMs / 1000.0)) + 2 ; +2 safety margin for interpolation
    If *State\BufferSize < 4 : *State\BufferSize = 4 : EndIf
    
    ; Allocate array and reset write pointer
    Dim *State\Buffer(*State\BufferSize - 1)
    *State\WriteIdx = 0
  EndProcedure
  
  ; ============================================================================
  ; NAME: Delay_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place to create a
  ; DESC: configurable Delay / Echo effect with feedback and wet/dry mix.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TDelayConfig) : Pointer to the delay effect configuration structure
  ; VAR(*State.TDelayState) : Pointer to the persistent circular delay buffer state
  ; RET : None (Void)
  ; ============================================================================
   Procedure Delay_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDelayConfig, *State.TDelayState)
    Protected.i I, idxA, idxB
    Protected.d in, out, delayedSample, frac
    Protected.d readIdxF
    
    ; Local caching of config values
    Protected.d fb  = *Cfg\Feedback
    Protected.d mix = *Cfg\Mix
    
    ; Calculate exact delay length in fractional samples
    Protected.d delaySamples = SampleRate * (*Cfg\DelayMs / 1000.0)
    
    ; Local caching of state variables
    Protected.i bufSize  = *State\BufferSize
    Protected.i writeIdx = *State\WriteIdx
    
    ; Auto-init if state is unallocated
    If bufSize = 0
      Delay_InitState(*State, SampleRate, *Cfg\DelayMs)
      bufSize  = *State\BufferSize
      writeIdx = *State\WriteIdx
    EndIf
    
    ; Prevent invalid configurations from causing crashes
    If delaySamples < 0.0 : delaySamples = 0.0 : EndIf
    If delaySamples > bufSize - 2 : delaySamples = bufSize - 2 : EndIf
    
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; 1. Calculate continuous floating-point read index for sub-sample delay
      readIdxF = writeIdx - delaySamples
      If readIdxF < 0.0
        readIdxF + bufSize
      EndIf
      
      ; 2. Linear Interpolation between the two adjacent sample points
      idxA = Int(readIdxF)
      idxB = idxA + 1
      If idxB >= bufSize : idxB = 0 : EndIf
      
      frac = readIdxF - idxA
      
      ; Fetch and blend the samples: out = sampleA * (1 - frac) + sampleB * frac
      delayedSample = *State\Buffer(idxA) + frac * (*State\Buffer(idxB) - *State\Buffer(idxA))
      
      ; 3. Write back into the ring buffer (Input signal + Feedback loop)
      *State\Buffer(writeIdx) = in + (delayedSample * fb)
      
      ; 4. Standard Wet/Dry Mix linear crossfade
      out = (in * (1.0 - mix)) + (delayedSample * mix)
      Signal(I) = out
      
      ; Move write pointer forward
      writeIdx + 1
      If writeIdx >= bufSize : writeIdx = 0 : EndIf
    Next 
    
    ; Save back the persistent state pointer
    *State\WriteIdx = writeIdx
  EndProcedure
  
  ; ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: Mod_InitState
  ; DESC: Initializes and allocates the internal delay ring buffer for
  ; DESC: time-modulated effects (Chorus, Flanger, Vibrato) based on sample rate.
  ; VAR(*State.TModulationState) : Pointer to the modulation effect state structure
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; RET : None (Void)
  ; ============================================================================
   Procedure Mod_InitState(*State.TModulationState, SampleRate.d)
    ; Allocate enough space for max settings (e.g., 50ms is plenty for Chorus/Flanger)
    *State\BufferSize = Int(SampleRate * 0.050) + 4
    Dim *State\Buffer(*State\BufferSize - 1)
    *State\WriteIdx = 0
    *State\LfoPhase = 0.0
  EndProcedure
  
  ; ============================================================================
  ; NAME: Mod_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place executing an
  ; DESC: LFO-modulated Chorus, Flanger, or Vibrato effect.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TModulationConfig) : Pointer to the modulation effect configuration structure
  ; VAR(*State.TModulationState) : Pointer to the persistent modulation ring buffer state
  ; RET : None (Void)
  ; ============================================================================
   Procedure Mod_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TModulationConfig, *State.TModulationState)
    Protected.i I, idxA, idxB
    Protected.d in, out, delayedSample, frac, readIdxF
    Protected.d currentDelaySamples, modSamples, baseSamples
    
    ; Local caching of state and configuration
    Protected.i bufSize  = *State\BufferSize
    Protected.i writeIdx = *State\WriteIdx
    Protected.d lfoPhase = *State\LfoPhase
    
    Protected.d fb   = *Cfg\Feedback
    Protected.d mix  = *Cfg\Mix
    Protected.d rate = *Cfg\RateHz
    
    ; Auto-init if buffer is empty
    If bufSize = 0
      Mod_InitState(*State, SampleRate)
      bufSize  = *State\BufferSize
      writeIdx = *State\WriteIdx
      lfoPhase = *State\LfoPhase
    EndIf
    
    ; Pre-calculate LFO phase increment per sample step to avoid division inside the loop
    Protected.d lfoPhaseInc = (2.0 * #PI * rate) / SampleRate
    Protected.d twoPi       = 2.0 * #PI
    
    ; Convert milliseconds configuration to sample counts before entering the loop
    baseSamples = SampleRate * (*Cfg\BaseDelayMs / 1000.0)
    modSamples  = SampleRate * (*Cfg\DepthMs / 1000.0)
    
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; 1. Calculate the dynamically changing delay time using the Sinus LFO
      ; The LFO oscillates between -1.0 and +1.0, shifting the delay position
      currentDelaySamples = baseSamples + Sin(lfoPhase) * modSamples
      
      ; Safety clipping against buffer boundaries
      If currentDelaySamples < 0.0 : currentDelaySamples = 0.0 : EndIf
      If currentDelaySamples > bufSize - 2 : currentDelaySamples = bufSize - 2 : EndIf
      
      ; 2. Calculate fractional read pointer
      readIdxF = writeIdx - currentDelaySamples
      If readIdxF < 0.0
        readIdxF + bufSize
      EndIf
      
      ; 3. Perform Sub-Sample Linear Interpolation (crucial to prevent click artifacts during modulation)
      idxA = Int(readIdxF)
      idxB = idxA + 1
      If idxB >= bufSize : idxB = 0 : EndIf
      frac = readIdxF - idxA
      
      delayedSample = *State\Buffer(idxA) + frac * (*State\Buffer(idxB) - *State\Buffer(idxA))
      
      ; 4. Write input + filtered feedback back to the circular buffer
      *State\Buffer(writeIdx) = in + (delayedSample * fb)
      
      ; 5. Crossfade between dry input and wet modulated output
      out = (in * (1.0 - mix)) + (delayedSample * mix)
      Signal(I) = out
      
      ; 6. Advance LFO phase and keep it bounded within 0.0 to 2*PI
      lfoPhase + lfoPhaseInc
      If lfoPhase >= twoPi
        lfoPhase - twoPi
      EndIf
      
      ; Advance ring buffer write index
      writeIdx + 1
      If writeIdx >= bufSize : writeIdx = 0 : EndIf
    Next
    
    ; Store cached register values back into persistent memory
    *State\WriteIdx = writeIdx
    *State\LfoPhase = lfoPhase
  EndProcedure
  
  ; ----------------------------------------------------------------------

  ; ============================================================================
  ; NAME: Pitch_InitState
  ; DESC: Initializes and allocates the dual-tap circular delay buffer for a
  ; DESC: time-domain Pitch Shifter based on the configured crossfade window size.
  ; VAR(*State.TPitchShifterState) : Pointer to the pitch shifter state structure
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(WindowSizeMs.d) : Crossfade grain window duration in milliseconds (default: 50.0)
  ; RET : None (Void)
  ; ============================================================================
   Procedure Pitch_InitState(*State.TPitchShifterState, SampleRate.d, WindowSizeMs.d = 50.0)
    If WindowSizeMs <= 0.0 : WindowSizeMs = 50.0 : EndIf
    
    ; Allocate enough space for the delay window plus safety margin
    *State\BufferSize = Int(SampleRate * (WindowSizeMs / 1000.0)) * 2 + 10
    Dim *State\Buffer(*State\BufferSize - 1)
    *State\WriteIdx = 0
    *State\Phase0   = 0.0
  EndProcedure
  
  ; ============================================================================
  ; NAME: Pitch_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place, shifting the pitch
  ; DESC: in the time domain using a dual-tap crossfading delay line.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TPitchShifterConfig) : Pointer to the pitch shifter configuration structure
  ; VAR(*State.TPitchShifterState) : Pointer to the persistent dual-tap delay buffer state
  ; RET : None (Void)
  ; ============================================================================
   Procedure Pitch_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TPitchShifterConfig, *State.TPitchShifterState)
    Protected.i I, idx0A, idx0B, idx1A, idx1B
    Protected.i bufSize, writeIdx
    Protected.d in, out, phase0, phase1, phaseInc
    Protected.d windowSizeSamples, delay0, delay1
    Protected.d readIdx0F, readIdx1F, frac0, frac1
    Protected.d sample0, sample1, w0, w1
    
    ; Local caching of config values
    Protected.d pitch = *Cfg\PitchFactor
    If pitch <= 0.0 : pitch = 1.0 : EndIf
    
    ; Auto-init if buffer is empty
    bufSize = *State\BufferSize
    If bufSize = 0
      Pitch_InitState(*State, SampleRate, *Cfg\WindowSizeMs)
      bufSize = *State\BufferSize
    EndIf
    
    writeIdx = *State\WriteIdx
    phase0   = *State\Phase0
    
    ; Calculate the size of the modulation window in samples
    windowSizeSamples = SampleRate * (*Cfg\WindowSizeMs / 1000.0)
    If windowSizeSamples < 10.0 : windowSizeSamples = 10.0 : EndIf
    
    ; Phase increment matches the relative speed difference: (1.0 - pitch)
    ; Divided by windowSizeSamples so that the phase covers 0.0 to 1.0 in exactly one window length
    phaseInc = (1.0 - pitch) / windowSizeSamples
    
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; Write current sample to circular buffer
      *State\Buffer(writeIdx) = in
      
      ; Pointer 1 runs exactly 180 degrees (0.5 phase) out of phase to Pointer 0
      phase1 = phase0 + 0.5
      If phase1 >= 1.0 : phase1 - 1.0 : EndIf
      If phase1 < 0.0  : phase1 + 1.0 : EndIf
      
      ; 1. Calculate dynamic delay times for both reading pointers
      delay0 = phase0 * windowSizeSamples
      delay1 = phase1 * windowSizeSamples
      
      ; 2. Calculate fractional read pointers for Sub-Sample Interpolation
      readIdx0F = writeIdx - delay0
      If readIdx0F < 0.0 : readIdx0F + bufSize : EndIf
      
      readIdx1F = writeIdx - delay1
      If readIdx1F < 0.0 : readIdx1F + bufSize : EndIf
      
      ; 3. Interpolation for Pointer 0
      idx0A = Int(readIdx0F)
      idx0B = idx0A + 1
      If idx0B >= bufSize : idx0B = 0 : EndIf
      frac0 = readIdx0F - idx0A
      sample0 = *State\Buffer(idx0A) + frac0 * (*State\Buffer(idx0B) - *State\Buffer(idx0A))
      
      ; 4. Interpolation for Pointer 1
      idx1A = Int(readIdx1F)
      idx1B = idx1A + 1
      If idx1B >= bufSize : idx1B = 0 : EndIf
      frac1 = readIdx1F - idx1A
      sample1 = *State\Buffer(idx1A) + frac1 * (*State\Buffer(idx1B) - *State\Buffer(idx1A))
      
      ; 5. Crossfading Window generation (Triangle Window)
      ; Ensures that when a pointer hits the boundary (where clipping occurs), its volume is 0
      w0 = 1.0 - Abs((phase0 - 0.5) / 0.5)
      w1 = 1.0 - Abs((phase1 - 0.5) / 0.5)
      
      ; 6. Sum up the weighted crossfaded samples
      out = (sample0 * w0) + (sample1 * w1)
      Signal(I) = out
      
      ; 7. Update phase and wrap around boundaries
      phase0 + phaseInc
      If phase0 >= 1.0
        phase0 - 1.0
      ElseIf phase0 < 0.0
        phase0 + 1.0
      EndIf
      
      ; Advance ring buffer pointer
      writeIdx + 1
      If writeIdx >= bufSize : writeIdx = 0 : EndIf
    Next
    
    ; Save cached states back to persistent structures
    *State\WriteIdx = writeIdx
    *State\Phase0   = phase0
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Signal Correction & Metering
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: DCOffset_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place to remove any
  ; DESC: unwanted DC offset (0 Hz bias) using a first-order DC-blocking filter.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(*Cfg.TDCOffsetConfig) : Pointer to the DC-offset filter configuration structure
  ; VAR(*State.TDCOffsetState) : Pointer to the persistent filter state
  ; RET : None (Void)
  ; ============================================================================
  Procedure DCOffset_ProcessBlock(Array Signal.d(1), Length.i, SampleRate.d, *Cfg.TDCOffsetConfig, *State.TDCOffsetState)
    Protected.i I
    Protected.d in, out
    
    ; Calculate the pole/filter coefficient alpha based on the cutoff frequency
    ; Standard formula for a 1-pole high-pass filter: alpha = 1 / (1 + 2*PI * f / SR)
    ; For 1.0 Hz at 44.1 kHz, alpha will be extremely close to 1.0 (approx. 0.99985)
    Protected.d cutoff = *Cfg\CutoffHz
    If cutoff <= 0.0 : cutoff = 1.0 : EndIf
    
    Protected.d alpha = 1.0 / (1.0 + (2.0 * #PI * cutoff / SampleRate))
    
    ; Local caching of historical states for maximum CPU register speed
    Protected.d x1 = *State\x1
    Protected.d y1 = *State\y1
    
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; 1-pole High-Pass Filter difference equation:
      ; y(n) = alpha * (y(n-1) + x(n) - x(n-1))
      out = alpha * (y1 + in - x1)
      
      ; Update history
      x1 = in
      y1 = out
      
      ; Write cleaned sample back to array
      Signal(I) = out
    Next 
    
    ; Save back the persistent state
    *State\x1 = x1
    *State\y1 = y1
  EndProcedure
  
  ; ============================================================================
  ; NAME: Phase_Invert
  ; DESC: Performs an in-place 180-degree phase inversion (polarity flip)
  ; DESC: on a block of mono audio samples by negating each sample value.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples to process
  ; RET : None (Void)
  ; ============================================================================
  Procedure Phase_Invert(Array Signal.d(1), Length.i)
    Protected.i I
    
    ; Simply multiply every sample by -1.0 to flip the polarity
    For I = 0 To Length - 1
      Signal(I) * -1.0
    Next
  EndProcedure
    
  ; ============================================================================
  ; NAME: Measure_Levels
  ; DESC: Calculates the Root Mean Square (RMS) and absolute Peak levels
  ; DESC: of a mono audio sample block.
  ; VAR(Signal.d(1)) : Input array of mono audio samples
  ; VAR(Length.i) : Number of samples to analyze
  ; VAR(*Result.TLevelMeterResult) : Pointer to structure receiving the calculated RMS and Peak levels
  ; RET : None (Void)
  ; ============================================================================
   Procedure Measure_Levels(Array Signal.d(1), Length.i, *Result.TLevelMeterResult)
    Protected.i I
    Protected.d sample, abs_sample
    Protected.d max_peak = 0.0
    Protected.d sum_squares = 0.0
    
    ; Safety check for empty blocks
    If Length <= 0
      *Result\PeakDB  = -140.0 : *Result\RmsDB  = -140.0
      *Result\PeakLin = 0.0    : *Result\RmsLin = 0.0
      ProcedureReturn
    EndIf
    
    ; Constants for fast DB conversion
    Protected.d log10_factor  = 20.0 / Log(10.0)
    Protected.d min_threshold = 1e-7 ; Represents -140 dBFS baseline
    
    ; Core measurement loop
    For I = 0 To Length - 1
      sample = Signal(I)
      abs_sample = Abs(sample)
      
      ; 1. Track absolute peak
      If abs_sample > max_peak
        max_peak = abs_sample
      EndIf
      
      ; 2. Accumulate squared values for RMS calculation
      sum_squares + (sample * sample)
    Next
    
    ; Compute linear values
    *Result\PeakLin = max_peak
    *Result\RmsLin  = Sqr(sum_squares / Length)
    
    ; Convert linear values to Decibel scale (dBFS)
    ; Peak dB
    If *Result\PeakLin < min_threshold
      *Result\PeakDB = -140.0
    Else
      *Result\PeakDB = Log(*Result\PeakLin) * log10_factor
    EndIf
    
    ; RMS dB
    If *Result\RmsLin < min_threshold
      *Result\RmsDB = -140.0
    Else
      *Result\RmsDB = Log(*Result\RmsLin) * log10_factor
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: Dither_To16Bit
  ; DESC: Applies TPDF (Triangular Probability Density Function) dithering and
  ; DESC: quantizes a normalized floating-point audio signal into a 16-bit
  ; DESC: signed integer array (-32768 to 32767).
  ; VAR(FloatSignal.d(1)) : Input double-precision mono audio array (scaled -1.0 to +1.0)
  ; VAR(Length.i) : Number of samples to process
  ; VAR(Int16Output.w(1)) : Output array receiving dithered 16-bit signed integer samples
  ; RET : None (Void)
  ; ============================================================================
   Procedure Dither_To16Bit(Array FloatSignal.d(1), Length.i, Array Int16Output.w(1))
    Protected.i I
    Protected.d in, r1, r2, ditherNoise, ditheredSample
    Protected.i quantized
    
    ; Resize output array to match the signal length
    Dim Int16Output(Length - 1)
    
    ; 16-bit quantization scaling factor (Peak amplitude for signed 16-bit is 32768.0)
    Protected.d scale16 = 32768.0
    Protected.d invScale16 = 1.0 / scale16
    
    ; The amplitude of one Least Significant Bit (LSB) in the float domain
    Protected.d lsb = 1.0 / scale16
    
    ; PureBasic's Random() generates values from 0.0 to 1.0. 
    ; We want our random generators to output centered values.
    
    For I = 0 To Length - 1
      in = FloatSignal(I)
      
      #_fRandom = 100000
      Protected.d invRandom = 1.0 / #_fRandom ; Division pre-calculated for speed
      
      ; 1. Generate integer between 0 and 100000
      ; 2. Multiply by invRandom to get 0.0 to 1.0
      ; 3. Subtract 0.5 to shift the range exactly to -0.5 to +0.5
      r1 = Random(#_fRandom) * invRandom - 0.5
      r2 = Random(#_fRandom) * invRandom - 0.5      
      
      ; Combining them creates the triangular distribution (TPDF) spanning exactly -1.0 to +1.0 LSB
      ditherNoise = (r1 + r2) * lsb
      
      ; Add the noise floor to the high-resolution sample
      ditheredSample = in + ditherNoise
      
      ; Scale up to 16-bit integer range
      ditheredSample * scale16
      
      ; Round to the nearest integer
      quantized = Round(ditheredSample, #PB_Round_Nearest)
      
      ; Hard clipping to prevent illegal overflows if the signal was hitting exactly 1.0 or -1.0
      If quantized > 32767
        quantized = 32767
      ElseIf quantized < -32768
        quantized = -32768
      EndIf
      
      ; Write into the 16-bit Word array (.w)
      Int16Output(I) = quantized
    Next
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- FIR - Finite Impulse Response Filter
  ;- ----------------------------------------------------------------------
  
  ;- Convolution for linear filtering
    
  ; ============================================================================
  ; NAME: FIR_InitState
  ; DESC: Initializes and allocates the internal delay line (history buffer)
  ; DESC: for a Finite Impulse Response (FIR) filter based on the tap count.
  ; VAR(*State.TFirState) : Pointer to the FIR filter state structure
  ; VAR(NumTaps.i) : Number of filter taps (impulse response length)
  ; RET : None (Void)
  ; ============================================================================
   Procedure FIR_InitState(*State.TFirState, NumTaps.i)
    If NumTaps <= 0 : ProcedureReturn : EndIf
    
    *State\BufferSize = NumTaps
    Dim *State\History(NumTaps - 1)
    *State\WriteIdx = 0
  EndProcedure
  
  ; ============================================================================
  ; NAME: FIR_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place using time-domain
  ; DESC: Finite Impulse Response (FIR) convolution with a persistent history buffer.
  ; VAR(Signal.d(1)) : Input/output array of mono audio samples (In-Place)
  ; VAR(Length.i) : Number of samples in the active block to process
  ; VAR(*Cfg.TFirConfig) : Pointer to the FIR configuration structure containing filter taps
  ; VAR(*State.TFirState) : Pointer to the persistent delay line (history ring buffer)
  ; RET : None (Void)
  ; ============================================================================
  Procedure FIR_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TFirConfig, *State.TFirState)
    Protected.i I, J, readIdx
    Protected.d in, out
    
    ; Local caching of configuration metrics
    Protected.i numTaps = *Cfg\NumTaps
    If numTaps <= 0 : ProcedureReturn : EndIf
    
    ; Auto-init history state if not already done
    If *State\BufferSize = 0
      FIR_InitState(*State, numTaps)
    EndIf
    
    Protected.i bufSize  = *State\BufferSize
    Protected.i writeIdx = *State\WriteIdx
    
    ; Core block processing loop
    For I = 0 To Length - 1
      in = Signal(I)
      
      ; 1. Insert the newest sample into the history ring buffer
      *State\History(writeIdx) = in
      
      ; 2. Perform the Convolution (Dot product of history and FIR Taps)
      out = 0.0
      readIdx = writeIdx
      
      ; Loop through all filter coefficients
      For J = 0 To numTaps - 1
        ; Multiply tap with the corresponding past sample
        out + (*Cfg\Taps(J) * *State\History(readIdx))
        
        ; Move backward in history (circular wrap-around)
        readIdx - 1
        If readIdx < 0
          readIdx = bufSize - 1
        EndIf
      Next
      
      ; Write the filtered result back to the signal array
      Signal(I) = out
      
      ; Advance the write pointer forward for the next sample
      writeIdx + 1
      If writeIdx >= bufSize
        writeIdx = 0
      EndIf
    Next
    
    ; Save back the persistent write pointer position
    *State\WriteIdx = writeIdx
  EndProcedure
  
  ; ============================================================================
  ; NAME: FIR_Design3BandLinearPhase
  ; DESC: Designs a 3-band linear-phase FIR crossover network (Low, Mid, High)
  ; DESC: using windowed-sinc impulse responses with identical group delay.
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(LowHz.d) : Low-to-Mid crossover frequency in Hz
  ; VAR(HighHz.d) : Mid-to-High crossover frequency in Hz
  ; VAR(NumTaps.i) : Number of filter taps (typically odd for Type-I linear phase)
  ; VAR(*LowCfg.TFirConfig) : Pointer to configuration structure receiving Low-Pass taps
  ; VAR(*MidCfg.TFirConfig) : Pointer to configuration structure receiving Band-Pass taps
  ; VAR(*HighCfg.TFirConfig) : Pointer to configuration structure receiving High-Pass taps
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  Procedure.i FIR_Design3BandLinearPhase(SampleRate.d, LowHz.d, HighHz.d, NumTaps.i, *LowCfg.TFirConfig, *MidCfg.TFirConfig, *HighCfg.TFirConfig)
    Protected i.i, halfM.i, m.d, fcLow.d, fcHigh.d, win.d, hLow.d, hHigh.d, sumLow.d = 0.0, sumHigh.d = 0.0
    If NumTaps < 3 : NumTaps = 3 : EndIf
    If (NumTaps & 1) = 0 : NumTaps + 1 : EndIf ; Odd tap count guarantees exact integer group delay = (NumTaps - 1) / 2

    halfM  = (NumTaps - 1) / 2
    fcLow  = LowHz / SampleRate
    fcHigh = HighHz / SampleRate

    *LowCfg\NumTaps = NumTaps  : Dim *LowCfg\Taps(NumTaps - 1)
    *MidCfg\NumTaps = NumTaps  : Dim *MidCfg\Taps(NumTaps - 1)
    *HighCfg\NumTaps = NumTaps : Dim *HighCfg\Taps(NumTaps - 1)

    ; 1. Windowed-Sinc Linear-Phase Low-Pass prototypes (Blackman window)
    For i = 0 To NumTaps - 1
      m   = i - halfM
      win = 0.42 - 0.5 * Cos((2.0 * #PI * i) / (NumTaps - 1)) + 0.08 * Cos((4.0 * #PI * i) / (NumTaps - 1))
      If m = 0.0
        hLow  = 2.0 * fcLow
        hHigh = 2.0 * fcHigh
      Else
        hLow  = Sin(2.0 * #PI * fcLow * m) / (#PI * m)
        hHigh = Sin(2.0 * #PI * fcHigh * m) / (#PI * m)
      EndIf
      *LowCfg\Taps(i)  = hLow * win
      *HighCfg\Taps(i) = hHigh * win
      sumLow  + *LowCfg\Taps(i)
      sumHigh + *HighCfg\Taps(i)
    Next

    ; 2. Normalize DC gain to 1.0 and derive complementary Band-Pass & High-Pass with identical group delay!
    For i = 0 To NumTaps - 1
      *LowCfg\Taps(i) / sumLow
      hHigh = *HighCfg\Taps(i) / sumHigh
      *MidCfg\Taps(i)  = hHigh - *LowCfg\Taps(i)
      *HighCfg\Taps(i) = Bool(i = halfM) * 1.0 - hHigh
    Next
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: FastConv_PrepareIR
  ; DESC: Pre-computes and partitions the FFT spectrum of a time-domain impulse
  ; DESC: response (e.g., room impulse response) for block-based fast convolution.
  ; VAR(RawIR.d(1)) : Input array containing the time-domain impulse response
  ; VAR(IrLen.i) : Length of the impulse response in samples
  ; VAR(*Cfg.TFastConvConfig) : Pointer to configuration structure to initialize
  ; VAR(BlockSize.i) : Intended audio processing block size in samples (e.g., 512, 1024, 2048)
  ; RET : None (Void)
  ; ============================================================================
  Procedure FastConv_PrepareIR(Array RawIR.d(1), IrLen.i, *Cfg.TFastConvConfig, BlockSize.i)
    Protected.i I
    
    ; FFTSize must be exactly 2 * BlockSize to allow clean linear convolution without time-aliasing
    *Cfg\FFTSize = BlockSize * 2
    Dim *Cfg\IrFFT(*Cfg\FFTSize - 1)
    
    ; Copy the IR into the complex array and zero-pad the rest
    For I = 0 To *Cfg\FFTSize - 1
      If I < IrLen
        *Cfg\IrFFT(I)\re = RawIR(I)
      Else
        *Cfg\IrFFT(I)\re = 0.0
      EndIf
      *Cfg\IrFFT(I)\im = 0.0
    Next
    
    ; Process the IR into the frequency domain once (No scaling needed here)
    ; Note: Since our FFT routine scales by 1/N, we bypass it or multiply back later.
    ; To match your FFT_Radix2 scaling, we run it and then scale it up by FFTSize 
    ; so the forward transformation behaves as an unscaled reference.
    FFT_Radix2_cmplx(*Cfg\IrFFT(), *Cfg\FFTSize)
    
    Protected.d fftSizeD = *Cfg\FFTSize
    For I = 0 To *Cfg\FFTSize - 1
      *Cfg\IrFFT(I)\re * fftSizeD
      *Cfg\IrFFT(I)\im * fftSizeD
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: FastConv_ProcessBlock
  ; DESC: Processes a block of mono audio samples in-place using fast
  ; DESC: frequency-domain convolution (Overlap-Add / Overlap-Save).
  ; VAR(Signal.d(1)) : Active mono audio block (In-Place; size must match BlockSize)
  ; VAR(Length.i) : Number of samples in the block (must equal BlockSize from PrepareIR)
  ; VAR(*Cfg.TFastConvConfig) : Pointer to the pre-computed IR configuration structure
  ; VAR(*State.TFastConvState) : Pointer to the persistent overlap state buffer
  ; RET : None (Void)
  ; ============================================================================
  Procedure FastConv_ProcessBlock(Array Signal.d(1), Length.i, *Cfg.TFastConvConfig, *State.TFastConvState)
    Protected.i I, fftSize
    Protected.d c_re, c_im
    
    fftSize = *Cfg\FFTSize
    
    ; Auto-init overlap buffer if empty
    If *State\OverlapSize = 0
      *State\OverlapSize = Length
      Dim *State\OverlapBuffer(Length - 1)
    EndIf
    
    ; Allocate temporary complex workspace for the block
    Dim Work.Complex::TComplex(fftSize - 1)
    
    ; 1. Load active signal block and apply Zero-Padding to the second half
    For I = 0 To fftSize - 1
      If I < Length
        Work(I)\re = Signal(I)
      Else
        Work(I)\re = 0.0
      EndIf
      Work(I)\im = 0.0
    Next
    
    ; 2. Transform the active block into the frequency domain
    FFT_Radix2_cmplx(Work(), fftSize)
    
    ; 3. Complex point-by-point multiplication (Inlined Complex::CMul for speed)
    ; Work(I) = Work(I) * IrFFT(I)
    For I = 0 To fftSize - 1
      c_re = Work(I)\re * *Cfg\IrFFT(I)\re - Work(I)\im * *Cfg\IrFFT(I)\im
      c_im = Work(I)\im * *Cfg\IrFFT(I)\re + Work(I)\re * *Cfg\IrFFT(I)\im
      Work(I)\re = c_re
      Work(I)\im = c_im
    Next
    
    ; 4. Transform back into the time domain
    IFFT_Radix2_cmplx(Work(), fftSize)
    
    ; 5. Overlap-Add section
    For I = 0 To Length - 1
      ; Output = Current IFFT result + Overlap Tail from previous block
      Signal(I) = Work(I)\re + *State\OverlapBuffer(I)
      
      ; Store the new tail (second half of the IFFT result) into the persistent overlap buffer
      *State\OverlapBuffer(I) = Work(Length + I)\re
    Next
  EndProcedure
  
  
  ;- ----------------------------------------------------------------------
  ;- Resampling
  ;- ----------------------------------------------------------------------
   
  ; ============================================================================
  ; NAME: Resample_Block
  ; DESC: Performs sample rate conversion (resampling) from an input mono audio
  ; DESC: buffer to an automatically resized output buffer using Linear or
  ; DESC: Windowed-Sinc interpolation.
  ; VAR(InputSignal.d(1)) : Source array of mono audio samples
  ; VAR(InputLength.i) : Number of samples in the input array
  ; VAR(SourceRate.d) : Original sampling rate in Hz (e.g., 44100.0)
  ; VAR(TargetRate.d) : Desired target sampling rate in Hz (e.g., 48000.0)
  ; VAR(Method.i) : Interpolation method (#Resample_Linear or #Resample_Sinc)
  ; VAR(OutputSignal.d(1)) : Target array automatically resized to hold resampled output
  ; RET.i : Total number of samples generated in OutputSignal() (or 0 on error)
  ; ============================================================================
  Procedure.i Resample_Block(Array InputSignal.d(1), InputLength.i, SourceRate.d, TargetRate.d, Method.i, Array OutputSignal.d(1))
    Protected.i I, J, outLength, srcIdxInt
    Protected.d srcIdx, frac, outSample, sincArg, sincVal, window, weightSum, weight
    
    If InputLength <= 0 Or SourceRate <= 0.0 Or TargetRate <= 0.0 : ProcedureReturn 0 : EndIf
    
    ; Calculate the resampling ratio and the resulting output length
    Protected.d ratio = SourceRate / TargetRate
    outLength = Int(InputLength / ratio)
    If outLength <= 0 : ProcedureReturn 0 : EndIf
    
    ; Automatically resize the output buffer
    Dim OutputSignal(outLength - 1)
    
    Select Method
        
      Case #Resample_Linear
        ; High-speed Linear Interpolation
        For I = 0 To outLength - 1
          ; Map output index back to fractional source index
          srcIdx = I * ratio
          srcIdxInt = Int(srcIdx)
          frac = srcIdx - srcIdxInt
          
          ; Edge case handling at the end of the buffer
          If srcIdxInt >= InputLength - 1
            OutputSignal(I) = InputSignal(InputLength - 1)
          Else
            ; Fast linear blend: A + frac * (B - A)
            OutputSignal(I) = InputSignal(srcIdxInt) + frac * (InputSignal(srcIdxInt + 1) - InputSignal(srcIdxInt))
          EndIf
        Next
        
      Case #Resample_Sinc
        ; Professional Windowed Sinc Interpolation (Lanczos-style kernel)
        ; KernelSize defines the quality/width of the sinc filter. 
        ; 8 to 16 is a great balance between pristine audio quality and CPU speed.
        Protected.i kernelSize = 12 
        Protected.d piTerm = #PI
        
        For I = 0 To outLength - 1
          srcIdx = I * ratio
          srcIdxInt = Int(srcIdx)
          frac = srcIdx - srcIdxInt
          
          outSample = 0.0
          weightSum = 0.0
          
          ; Convolve the local neighborhood with the windowed sinc kernel
          For J = -kernelSize To kernelSize
            Protected.I tapIdx = srcIdxInt + J
            
            ; Keep indices strictly bounded within source data
            If tapIdx >= 0 And tapIdx < InputLength
              ; Calculate distance to the ideal continuous sample point
              Protected.d x = J - frac
              
              If x = 0.0
                sincVal = 1.0
                window  = 1.0
              Else
                ; Normalized Sinc: Sin(PI * x) / (PI * x)
                sincArg = piTerm * x
                sincVal = Sin(sincArg) / sincArg
                
                ; Hanning Window to smoothly taper the sinc kernel edges off to zero
                window = 0.5 * (1.0 + Cos(piTerm * x / kernelSize))
              EndIf
              
              weight = sincVal * window
              outSample + (InputSignal(tapIdx) * weight)
              weightSum + weight
            EndIf
          Next
          
          ; Normalize amplitude against the total filter weight sum to prevent volume shifts
          If weightSum <> 0.0
            OutputSignal(I) = outSample / weightSum
          Else
            OutputSignal(I) = 0.0
          EndIf
        Next
        
    EndSelect
    
    ProcedureReturn outLength
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Stereo: Split & Merge
  ;- ----------------------------------------------------------------------

  ; ============================================================================
  ; NAME: Stereo_Split
  ; DESC: Splits an interleaved stereo audio buffer (L/R/L/R) into two separate
  ; DESC: mono channel buffers (Left and Right), automatically resizing them.
  ; VAR(InterleavedInput.d(1)) : Source array containing interleaved stereo samples
  ; VAR(TotalStereoSamples.i) : Total number of elements in InterleavedInput() (2 * Frames)
  ; VAR(LeftOutput.d(1)) : Target mono array receiving Left channel samples (auto-resized)
  ; VAR(RightOutput.d(1)) : Target mono array receiving Right channel samples (auto-resized)
  ; RET.i : Number of audio frames per channel (TotalStereoSamples / 2)
  ; ============================================================================
  Procedure.i Stereo_Split(Array InterleavedInput.d(1), TotalStereoSamples.i, Array LeftOutput.d(1), Array RightOutput.d(1))
    Protected.i I, frames, srcIdx
    
    If TotalStereoSamples <= 1 : ProcedureReturn 0 : EndIf
    
    ; Number of audio frames is exactly half of the total interleaved elements
    frames = TotalStereoSamples / 2
    
    ; Automatically resize the mono target buffers
    Dim LeftOutput(frames - 1)
    Dim RightOutput(frames - 1)
    
    ; High-speed demultiplexing loop
    For I = 0 To frames - 1
      srcIdx = I * 2
      LeftOutput(I)  = InterleavedInput(srcIdx)
      RightOutput(I) = InterleavedInput(srcIdx + 1)
    Next
    
    ProcedureReturn frames
  EndProcedure
  
  ; ============================================================================
  ; NAME: Stereo_Merge
  ; DESC: Merges two separate mono channel buffers (Left and Right) back into
  ; DESC: a single interleaved stereo buffer (L/R/L/R), automatically resizing
  ; DESC: the target array.
  ; VAR(LeftInput.d(1)) : Source mono array for the Left channel
  ; VAR(RightInput.d(1)) : Source mono array for the Right channel
  ; VAR(MonoLength.i) : Number of samples inside each mono array (frames per channel)
  ; VAR(InterleavedOutput.d(1)) : Target array automatically resized to hold interleaved stereo data
  ; RET.i : Total number of interleaved stereo elements generated (2 * MonoLength)
  ; ============================================================================
   Procedure.i Stereo_Merge(Array LeftInput.d(1), Array RightInput.d(1), MonoLength.i, Array InterleavedOutput.d(1))
    Protected.i I, destIdx, totalElements
    
    If MonoLength <= 0 : ProcedureReturn 0 : EndIf
    
    totalElements = MonoLength * 2
    
    ; Automatically resize the interleaved target buffer
    Dim InterleavedOutput(totalElements - 1)
    
    ; High-speed multiplexing loop
    For I = 0 To MonoLength - 1
      destIdx = I * 2
      InterleavedOutput(destIdx)     = LeftInput(I)
      InterleavedOutput(destIdx + 1) = RightInput(I)
    Next
    
    ProcedureReturn totalElements
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Extented Analysis
  ;- ----------------------------------------------------------------------
  
  ; Der Crest-Faktor ist eine mathematische Kennzahl, die das Verhältnis zwischen dem Spitzenwert (Peak) 
  ;  und dem Effektivwert (RMS) eines Audiosignals beschreibt. Er zeigt dir präzise an, wie „dynamisch“ 
  ; oder wie stark „komprimiert“ ein Signal ist. Ein hoher Crest-Faktor steht für hohe Dynamik 
  ; (z. B. klassische Musik oder Live-Drums), während ein niedriger Crest-Faktor auf ein stark limitiertes
  ; oder komprimiertes Signal hindeutet (typisch für den modernen „Loudness War“).
  
  ; ============================================================================
  ; NAME: Measure_CrestFactor
  ; DESC: Calculates the Crest Factor (Peak-to-RMS ratio) of a mono audio block
  ; DESC: to evaluate its dynamic range and transient density.
  ; VAR(Signal.d(1)) : Input array of mono audio samples
  ; VAR(Length.i) : Number of samples to analyze
  ; VAR(AsDecibels.i) : #True to return value in dB (>= 0.0), #False for linear ratio (>= 1.0)
  ; RET.d : Crest Factor (linear Peak/RMS ratio or decibel value)
  ; ============================================================================
  Procedure.d Measure_CrestFactor(Array Signal.d(1), Length.i, AsDecibels.i = #True)
    Protected.i I
    Protected.d sample, abs_sample
    Protected.d max_peak = 0.0
    Protected.d sum_squares = 0.0
    Protected.d rms_lin, crest_lin
    
    ; Safety check for empty or invalid blocks
    If Length <= 0 : ProcedureReturn 0.0 : EndIf
    
    ; Core loop to fetch peak and energy accumulator in a single pass
    For I = 0 To Length - 1
      sample = Signal(I)
      abs_sample = Abs(sample)
      
      If abs_sample > max_peak
        max_peak = abs_sample
      EndIf
      
      sum_squares + (sample * sample)
    Next
    
    ; Compute linear RMS
    rms_lin = Sqr(sum_squares / Length)
    
    ; Avoid division by zero if the block contains absolute silence
    If rms_lin <= 0.0
      ProcedureReturn 0.0
    EndIf
    
    ; Linear Crest Factor is Peak divided by RMS
    crest_lin = max_peak / rms_lin
    
    If AsDecibels
      ; Convert the linear ratio to Decibels: 20 * Log10(Crest_Linear)
      Protected.d log10_factor = 20.0 / Log(10.0)
      
      ; Safety boundary for log calculation
      If crest_lin < 1.0 : crest_lin = 1.0 : EndIf
      
      ProcedureReturn Log(crest_lin) * log10_factor
    Else
      ProcedureReturn crest_lin
    EndIf
  EndProcedure
  
  ; Die Autokorrelation (YIN- oder klassische ACF-Methode) ist das bewährteste mathematische Werkzeug im Zeitbereich,
  ; um die Grundfrequenz (Pitch / Tonhöhe in Hz) eines monophonen Signals (wie Gesang, Gitarre oder Flöte) in Echtzeit zu bestimmen.
  ; Das Prinzip ist einfach: Das Audiosignal wird schrittweise im Speicher gegen sich selbst verschoben (Lag).
  ; Wenn die Verschiebung exakt der Periodendauer der Grundwelle entspricht, decken sich die Wellenformen perfekt,
  ; und das mathematische Ergebnis (das Skalarprodukt) schlägt maximal aus. Der Kehrwert dieser Periodendauer liefert die Frequenz in Hz.
  ; Um typische Fehler wie die "Oktavverwechslung" (Octave Doubling) zu vermeiden, sucht ein robuster Echtzeit-Algorithmus 
  ; nach dem ersten signifikanten lokalen Maximum nach dem Nullpunkt, das eine bestimmte Schwelle überschreitet.
  
  ; ============================================================================
  ; NAME: Detect_Pitch_ACF
  ; DESC: Detects the fundamental pitch frequency (in Hz) of a monophonic audio
  ; DESC: frame using normalized Autocorrelation Function (ACF) peak detection.
  ; VAR(Signal.d(1)) : Input array containing the mono audio frame (>= 1024 samples recommended)
  ; VAR(Length.i) : Number of samples inside the active block
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(MinFreqHz.d) : Lower frequency search boundary in Hz (default: 60.0)
  ; VAR(MaxFreqHz.d) : Upper frequency search boundary in Hz (default: 800.0)
  ; VAR(Threshold.d) : Confidence threshold for peak validation (default: 0.80; typically 0.70..0.90)
  ; RET.d : Detected fundamental frequency in Hz, or 0.0 if unpitched/silent
  ; ============================================================================
  Procedure.d Detect_Pitch_ACF(Array Signal.d(1), Length.i, SampleRate.d, MinFreqHz.d = 60.0, MaxFreqHz.d = 800.0, Threshold.d = 0.80)
    Protected.i I, lag, minLag, maxLag, bestLag
    Protected.d sumSquares = 0.0, rms, r_zero, r_lag, maxR
    
    ; 1. Safety check & Voice activity check (Ignore absolute silence)
    If Length <= 0 Or SampleRate <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    For I = 0 To Length - 1
      sumSquares + (Signal(I) * Signal(I))
    Next
    rms = Sqr(sumSquares / Length)
    If rms < 0.005 : ProcedureReturn 0.0 : EndIf ; Signal too quiet to track pitch reliably
    
    ; 2. Convert frequency boundaries to sample lag offsets
    ; Lower frequency limits mean larger lags (e.g., 44100 / 50 Hz = 882 samples lag)
    maxLag = Int(SampleRate / MinFreqHz)
    minLag = Int(SampleRate / MaxFreqHz)
    
    ; Safely bound lags against the provided block size
    If maxLag >= Length : maxLag = Length - 1 : EndIf
    If minLag < 1 : minLag = 1 : EndIf
    
    ; Allocate temporary buffer for the Autocorrelation Function (ACF) results
    Dim R.d(maxLag)
    
    ; 3. Calculate Autocorrelation for Lag 0 (The reference baseline energy)
    r_zero = 0.0
    For I = 0 To Length - maxLag - 1
      r_zero + (Signal(I) * Signal(I))
    Next
    If r_zero <= 0.0 : ProcedureReturn 0.0 : EndIf
    
    ; 4. Compute ACF coefficients across the searchable lag region
    bestLag = 0
    maxR = -1.0
    
    For lag = minLag To maxLag
      r_lag = 0.0
      ; Dot product shift loop
      For I = 0 To Length - maxLag - 1
        r_lag + (Signal(I) * Signal(I + lag))
      Next
      
      ; Normalize the correlation coefficient against the base energy
      R(lag) = r_lag / r_zero
    Next lag
    
    ; 5. Peak picking with peak-tracking logic
    ; Search for the first local maximum that crosses the threshold criteria
    For lag = minLag + 1 To maxLag - 1
      If R(lag) > Threshold
        ; Check if it's a true local peak (higher than its neighbors)
        If R(lag) > R(lag - 1) And R(lag) > R(lag + 1)
          If R(lag) > maxR
            maxR = R(lag)
            bestLag = lag
            ; Found a strong localized candidate, break out early to avoid octave sub-harmonics
            Break
          EndIf
        EndIf
      EndIf
    Next lag
    
    ; If no peak passed the threshold, fall back to the absolute global maximum in the zone
    If bestLag = 0
      maxR = -1.0
      For lag = minLag + 1 To maxLag - 1
        If R(lag) > R(lag - 1) And R(lag) > R(lag + 1)
          If R(lag) > maxR
            maxR = R(lag)
            bestLag = lag
          EndIf
        EndIf
      Next lag
    EndIf
    
    ; 6. Convert the winning sample period interval into Frequency (Hz)
    If bestLag > 0 And maxR > 0.35 ; Final check for weak unpitched noise
      ProcedureReturn SampleRate / bestLag
    Else
      ProcedureReturn 0.0 ; Signal is unpitched (e.g. sibilants like 's' or drum noise)
    EndIf
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Continuous Interpolation / Fractional Delay
  ;- ----------------------------------------------------------------------
  
  ; ===================================================================================
  ; FRACTIONAL INTERPOLATION REFERENCE GUIDE
  ; ===================================================================================
  ; Provides 1D continuous signal reconstruction via fractional lookups.
  ; Below is a quick technical reference regarding CPU load and visual/audio artifacts:
  ;
  ; 1. Interpolate_Nearest()
  ;    - Description:  Zero-order hold. Snaps directly to the closest integer index.
  ;    - CPU Load:     Extreme Low (Near-Zero / No multiplications).
  ;    - Audio:        Heavy aliasing, harsh 8-bit digital distortion, retro crunch.
  ;    - vScope/Gfx:   Stepped pixel-art appearance. Hard 90-degree stair-casing.
  ;    - Best For:     Deliberate retro/chiptune sound design and raw pixelation.
  ;
  ; 2. Interpolate_Linear()
  ;    - Description:  1st-order polynomial. Draws a straight line between 2 samples.
  ;    - CPU Load:     Very Low (1 multiplication, 2 additions).
  ;    - Audio:        High-frequency roll-off mixed with noticeable jagged noise.
  ;    - vScope/Gfx:   Sharp polygonal edges. Visible geometric "knuckles" at nodes.
  ;    - Best For:     High-performance fallbacks or sharp geometric vector paths.
  ;
  ; 3. Interpolate_Hermite()
  ;    - Description:  3rd-order Hermite spline. 4-point kernel with tangent matching.
  ;    - CPU Load:     Moderate (Fast optimized cubic polynomial solver).
  ;    - Audio:        Warm, dark, and musical analog sound. Softens high frequencies.
  ;    - vScope/Gfx:   Smooth curves, well-behaved boundaries, rarely overshoot pads.
  ;    - Best For:     Standard real-time audio samplers and wavetable synthesis.
  ;
  ; 4. Interpolate_Lagrange3()
  ;    - Description:  3rd-order Lagrange polynomial. 4-point exact fit solver.
  ;    - CPU Load:     Moderate (Calculates dynamic polynomial coefficients on-the-fly).
  ;    - Audio:        Bright and mathematically analytical. Keeps crisp transients.
  ;    - vScope/Gfx:   Butter-smooth bezier-like vector paths. Highly organic.
  ;    - Best For:     High-fidelity vector graphic paths and crisp spectrum filtering.
  ;
  ; 5. Interpolate_Sinc()
  ;    - Description:  Lanczos-2 windowed sinc function. 4-point ideal filter approximation.
  ;    - CPU Load:     High (Trigonometric functions: multiple Sin/Division calls per loop).
  ;    - Audio:        Pristine crystal-clear reconstruction. Absolute minimum aliasing.
  ;    - vScope/Gfx:   Perfect tracing, but prone to "ringing" artifacts at sharp cliffs.
  ;    - Best For:     Final audio exporting, offline resampling, or mastering quality.
  ;===================================================================================

  ; ============================================================================
  ; NAME: Interpolate_Nearest
  ; DESC: Interpolates a single sample value at a fractional read position using
  ; DESC: Nearest-Neighbor (zero-order hold) lookup. Produces maximum lo-fi
  ; DESC: aliasing, ideal for retro sound effect engines.
  ; VAR(Signal.d(1)) : Source 1D audio array containing double-precision samples
  ; VAR(Count.i) : Total number of samples available in the array
  ; VAR(Index.d) : Continuous floating-point read position (fractional index)
  ; RET.d : Interpolated sample value at the nearest integer index
  ; ============================================================================
  Procedure.d Interpolate_Nearest(Array Signal.d(1), Count.i, Index.d)
    ; Round to the nearest integer index
    Protected Idx.i = Round(Index, #PB_Round_Nearest)
    
    ; Boundary check
    If Idx >= 0 And Idx < Count
      ProcedureReturn Signal(Idx)
    Else
      ProcedureReturn 0.0
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: Interpolate_Linear
  ; DESC: Interpolates a single sample value at a fractional read position using
  ; DESC: fast 2-point linear interpolation (Lerp). Useful as a low-overhead
  ; DESC: fallback or for lo-fi audio processing.
  ; VAR(Signal.d(1)) : Source 1D audio array containing double-precision samples
  ; VAR(Count.i) : Total number of samples available in the array
  ; VAR(Index.d) : Continuous floating-point read position (fractional index)
  ; RET.d : Linearly interpolated sample value
  ; ============================================================================
  Procedure.d Interpolate_Linear(Array Signal.d(1), Count.i, Index.d)
    Protected Idx.i = Int(Index)      ; Integer part of the index
    Protected t.d   = Index - Idx     ; Fractional part [0..~1]
    
    ; Boundary check for the 2-point kernel window
    If Idx < 0 Or Idx >= Count - 1
      If Idx >= 0 And Idx < Count
        ProcedureReturn Signal(Idx)
      Else
        ProcedureReturn 0.0
      EndIf
    EndIf
    
    ; Fetch the 2 adjacent samples required for linear interpolation
    Protected p1.d = Signal(Idx)
    Protected p2.d = Signal(Idx + 1)
    
    ; Perform the classic Lerp equation: p1 + t * (p2 - p1)
    ProcedureReturn p1 + t * (p2 - p1)
  EndProcedure

  ; ============================================================================
  ; NAME: Interpolate_Lagrange3
  ; DESC: Interpolates a single sample value at a fractional read position using
  ; DESC: a 4-point (3rd-order) Lagrange polynomial for smooth continuous
  ; DESC: resampling, fractional delay lines, and waveform rendering.
  ; VAR(Signal.d(1)) : Source 1D audio array containing double-precision samples
  ; VAR(Count.i) : Total number of samples available in the array
  ; VAR(Index.d) : Continuous floating-point read position (fractional index)
  ; RET.d : 3rd-order Lagrange interpolated sample value
  ; ============================================================================
   Procedure.d Interpolate_Lagrange3(Array Signal.d(1), Count.i, Index.d)
    Protected Idx.i = Int(Index)      ; Integer part of the index
    Protected t.d   = Index - Idx     ; Fractional part [0..~1]
    
    ; Boundary check for the 4-point kernel window
    If Idx < 1 Or Idx >= Count - 2
      If Idx >= 0 And Idx < Count
        ProcedureReturn Signal(Idx)
      Else
        ProcedureReturn 0.0
      EndIf
    EndIf
    
    ; Fetch the 4 adjacent samples required for the polynomial kernel
    Protected p0.d = Signal(Idx - 1)
    Protected p1.d = Signal(Idx)
    Protected p2.d = Signal(Idx + 1)
    Protected p3.d = Signal(Idx + 2)
    
    ; Dynamic coefficient calculation (Lagrange 3rd Order)
    Protected c0.d = -t * (t - 1.0) * (t - 2.0) / 6.0
    Protected c1.d = (t + 1.0) * (t - 1.0) * (t - 2.0) / 2.0
    Protected c2.d = -(t + 1.0) * t * (t - 2.0) / 2.0
    Protected c3.d = (t + 1.0) * t * (t - 1.0) / 6.0
    
    ; Perform the convolution (dot product) for this exact fractional step t
    ProcedureReturn (c0 * p0) + (c1 * p1) + (c2 * p2) + (c3 * p3)
  EndProcedure
  
  ; ============================================================================
  ; NAME: Interpolate_Hermite
  ; DESC: Interpolates a single sample value at a fractional read position using
  ; DESC: a 4-point, 3rd-order Hermite spline. Standard for music samplers,
  ; DESC: providing smooth transitions with a warm, analog-like top-end roll-off.
  ; VAR(Signal.d(1)) : Source 1D audio array containing double-precision samples
  ; VAR(Count.i) : Total number of samples available in the array
  ; VAR(Index.d) : Continuous floating-point read position (fractional index)
  ; RET.d : 3rd-order Hermite spline interpolated sample value
  ; ============================================================================
   Procedure.d Interpolate_Hermite(Array Signal.d(1), Count.i, Index.d)
    Protected Idx.i = Int(Index)      ; Integer part of the index
    Protected t.d   = Index - Idx     ; Fractional part [0..~1]
    
    ; Boundary check for the 4-point kernel window
    If Idx < 1 Or Idx >= Count - 2
      If Idx >= 0 And Idx < Count
        ProcedureReturn Signal(Idx)
      Else
        ProcedureReturn 0.0
      EndIf
    EndIf
    
    ; Fetch the 4 adjacent samples
    Protected p0.d = Signal(Idx - 1)
    Protected p1.d = Signal(Idx)
    Protected p2.d = Signal(Idx + 1)
    Protected p3.d = Signal(Idx + 2)
    
    ; Pre-calculate squared and cubic terms for performance
    Protected t2.d = t * t
    Protected t3.d = t2 * t
    
    ; Hermite tension/bias matrix coefficients
    Protected c0.d = -0.5 * p0 + 1.5 * p1 - 1.5 * p2 + 0.5 * p3
    Protected c1.d = p0 - 2.5 * p1 + 2.0 * p2 - 0.5 * p3
    Protected c2.d = -0.5 * p0 + 0.5 * p2
    Protected c3.d = p1
    
    ProcedureReturn (c0 * t3) + (c1 * t2) + (c2 * t) + c3
  EndProcedure

  ; ============================================================================
  ; NAME: Interpolate_Sinc
  ; DESC: Interpolates a single sample value at a fractional read position using
  ; DESC: an 8-point Windowed-Sinc (Lanczos) kernel for high-precision audio
  ; DESC: reconstruction and maximum anti-aliasing.
  ; VAR(Signal.d(1)) : Source 1D audio array containing double-precision samples
  ; VAR(Count.i) : Total number of samples available in the array
  ; VAR(Index.d) : Continuous floating-point read position (fractional index)
  ; RET.d : Windowed-Sinc interpolated sample value
  ; ============================================================================
  Procedure.d Interpolate_Sinc(Array Signal.d(1), Count.i, Index.d)
    Protected Idx.i = Int(Index)
    Protected t.d   = Index - Idx
    
    ; Define a fixed 8-point kernel radius (Lanczos-4 window)
    Protected.i Radius = 4
    Protected.d Sum = 0.0
    Protected.d WeightSum = 0.0
    Protected.i i, CurrentIdx
    Protected.d x, Sinc, Window, Weight
    
    ; Loop through the 8-point neighborhood (-3 to +4)
    For i = -Radius + 1 To Radius
      CurrentIdx = Idx + i
      
      ; Boundary protection
      If CurrentIdx >= 0 And CurrentIdx < Count
        x = t - i
        
        If x = 0.0
          Weight = 1.0
        Else
          ; Calculate Sinc(x) * LanczosWindow(x)
          If Abs(x) < Radius
            Sinc = Sin(#PI * x) / (#PI * x)
            Window = Sin(#PI * x / Radius) / (#PI * x / Radius)
            Weight = Sinc * Window
          Else
            Weight = 0.0
          EndIf
        EndIf
        
        Sum + Signal(CurrentIdx) * Weight
        WeightSum + Weight
      EndIf
    Next
    
    ; Normalize result to prevent volume drops
    If WeightSum > 0.0
      ProcedureReturn Sum / WeightSum
    Else
      ProcedureReturn 0.0
    EndIf
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- LFO Lo Frequency Oscillator
  ;- ----------------------------------------------------------------------
    
  ; ============================================================================
  ; NAME: LFO_Init
  ; DESC: Initializes or updates the Low-Frequency Oscillator (LFO) phase
  ; DESC: increment based on the sampling rate and target modulation frequency.
  ; VAR(*State.TLfoState) : Pointer to the LFO state structure
  ; VAR(SampleRate.d) : Sampling rate of the audio signal in Hz (e.g., 44100.0)
  ; VAR(Frequency.d) : Modulation frequency in Hz (typically 0.1 Hz to 5.0 Hz)
  ; RET : None (Void)
  ; ============================================================================
  Procedure LFO_Init(*State.TLfoState, SampleRate.d, Frequency.d)
    If SampleRate > 0.0
      ; Calculate how much the phase advances with each single sample
      *State\PhaseIncr = Frequency / SampleRate
      *State\Phase     = 0.0
    EndIf
  EndProcedure
  
  ; ============================================================================
  ; NAME: LFO_NextSine
  ; DESC: Advances the Low-Frequency Oscillator (LFO) phase by one sample step
  ; DESC: and returns the next normalized sine wave value.
  ; VAR(*State.TLfoState) : Pointer to the LFO state structure
  ; RET.d : Current sine wave amplitude normalized between -1.0 and +1.0
  ; ============================================================================
  Procedure.d LFO_NextSine(*State.TLfoState)
    ; 1. Calculate the current sine output based on the 0.0-1.0 phase range
    Protected Value.d = Sin(*State\Phase * 2.0 * #PI)
    
    ; 2. Advance the phase for the NEXT sample
    *State\Phase + *State\PhaseIncr
    
    ; 3. Keep the phase strictly bounded between 0.0 and 1.0 to prevent floating-point drift
    If *State\Phase >= 1.0
      *State\Phase - 1.0
    EndIf
    
    ProcedureReturn Value
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Synthesis & Formant Generation
  ;- ----------------------------------------------------------------------
  
  ; ==========================================================================
  ; NAME: FindBandPeakHz
  ; DESC: Scans a complex FFT spectrum within a specified frequency band and
  ;       returns the exact dominant peak frequency using parabolic interpolation.
  ; VAR(Z): Complex FFT output array (size = FFTSize).
  ; VAR(FFTSize): Total number of FFT bins (must be power of 2).
  ; VAR(SampleRate): Audio sampling frequency in Hz.
  ; VAR(MinHz): Lower search boundary in Hz.
  ; VAR(MaxHz): Upper search boundary in Hz.
  ; RET: Dominant peak frequency in Hz (or band center if silent).
  ; ==========================================================================
  Procedure.d FindBandPeakHz(Array Z.Complex::TComplex(1), FFTSize.i, SampleRate.d, MinHz.d, MaxHz.d)
    Protected.i startBin, endBin, bin, bestBin
    Protected.d binRes, mag, maxMag = -1.0
    Protected.d mPrev, mCurr, mNext, denom, delta
    
    If FFTSize <= 2 Or SampleRate <= 0.0
      ProcedureReturn (MinHz + MaxHz) * 0.5
    EndIf
    
    binRes   = SampleRate / FFTSize
    startBin = Int(MinHz / binRes)
    endBin   = Int(MaxHz / binRes)
    
    ; Clamp search range to valid positive spectrum (1 to Nyquist - 2)
    If startBin < 1 : startBin = 1 : EndIf
    If endBin > (FFTSize / 2) - 2 : endBin = (FFTSize / 2) - 2 : EndIf
    If startBin > endBin : ProcedureReturn (MinHz + MaxHz) * 0.5 : EndIf
    
    bestBin = startBin
    
    ; 1. Locate integer bin with maximum squared magnitude (avoids Sqr in loop)
    For bin = startBin To endBin
      mag = Z(bin)\re * Z(bin)\re + Z(bin)\im * Z(bin)\im
      If mag > maxMag
        maxMag  = mag
        bestBin = bin
      EndIf
    Next
    
    If maxMag <= 1e-12
      ProcedureReturn (MinHz + MaxHz) * 0.5
    EndIf
    
    ; 2. Parabolic interpolation using true linear magnitudes around bestBin
    mPrev = Sqr(Z(bestBin - 1)\re * Z(bestBin - 1)\re + Z(bestBin - 1)\im * Z(bestBin - 1)\im)
    mCurr = Sqr(maxMag)
    mNext = Sqr(Z(bestBin + 1)\re * Z(bestBin + 1)\re + Z(bestBin + 1)\im * Z(bestBin + 1)\im)
    
    denom = (mPrev - 2.0 * mCurr + mNext)
    If Abs(denom) > 1e-12
      delta = 0.5 * (mPrev - mNext) / denom
      ; Clamp sub-bin offset to [-0.5 .. +0.5] for numerical safety
      If delta < -0.5 : delta = -0.5 : ElseIf delta > 0.5 : delta = 0.5 : EndIf
    Else
      delta = 0.0
    EndIf
    
    ProcedureReturn (bestBin + delta) * binRes
  EndProcedure

  ; ==========================================================================
  ; NAME: Synth_FormantHarmonics
  ; DESC: Generates one audio sample using a band-limited harmonic glottal
  ;       source filtered through three parallel Lorentzian formant resonators.
  ; VAR(BasePitchHz): Fundamental frequency f0 in Hz.
  ; VAR(SampleRate): Output audio sampling rate in Hz.
  ; VAR(*Formants): Pointer to TFormantParams defining F1..F3 and bandwidths.
  ; VAR(OscPhase): Persistent phase accumulator array (size >= MaxHarmonics + 1).
  ; VAR(MaxHarmonics): Maximum number of overtones to synthesize (default 24).
  ; RET: Synthesized raw audio sample (unnormalized).
  ; ==========================================================================
  Procedure.d Synth_FormantHarmonics(BasePitchHz.d, SampleRate.d, *Formants.TFormantParams, Array OscPhase.d(1), MaxHarmonics.i = 24)
    Protected.i h
    Protected.d freqH, nyquistLimit, sig = 0.0
    Protected.d g1, g2, g3, gainH, phaseInc, twoPi = 2.0 * #PI
    
    ; Cache formant parameters locally in CPU registers
    Protected.d f1  = *Formants\F1
    Protected.d f2  = *Formants\F2
    Protected.d f3  = *Formants\F3
    Protected.d invBW1 = 1.0 / *Formants\BW1
    Protected.d invBW2 = 1.0 / *Formants\BW2
    Protected.d invBW3 = 1.0 / *Formants\BW3
    Protected.d mix    = *Formants\VowelMix
    Protected.d d1, d2, d3
    
    nyquistLimit = SampleRate * 0.45 ; Safe anti-aliasing ceiling below Nyquist
    
    For h = 1 To MaxHarmonics
      freqH = h * BasePitchHz
      If freqH > nyquistLimit : Break : EndIf
      
      ; Lorentzian resonance curves: 1 / (1 + ((f - Fc) / BW)^2)
      d1 = (freqH - f1) * invBW1
      d2 = (freqH - f2) * invBW2
      d3 = (freqH - f3) * invBW3
      
      g1 = 1.00 / (1.0 + d1 * d1)
      g2 = 0.70 / (1.0 + d2 * d2)
      g3 = 0.35 / (1.0 + d3 * d3)
      
      ; Spectral tilt 1/Sqrt(h) mimics natural glottal pulse roll-off
      gainH = (g1 + mix * (g2 + g3)) / Sqr(h)
      
      ; Advance continuous phase accumulator (prevents clicks during pitch slides)
      phaseInc = (twoPi * freqH) / SampleRate
      OscPhase(h) + phaseInc
      If OscPhase(h) >= twoPi
        OscPhase(h) - twoPi
      EndIf
      
      sig + gainH * Sin(OscPhase(h))
    Next
    
    ProcedureReturn sig
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Spectral AI & Feature Extraction
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; SPECTRAL AI & FEATURE EXTRACTION
  ; ============================================================================
  ; Purpose:
  ;   This section provides domain-specific spectral transformations and compact
  ;   feature extractors designed for Machine Learning (ML), Neural Networks,
  ;   audio classification, and predictive maintenance (anomaly detection).
  ;
  ; Included Transforms & Features:
  ;   - Power Cepstrum (PowerCepstrum_Split):
  ;     Computes IFFT(Log(|FFT(x)|^2)), mapping the spectrum back into the
  ;     "quefrency" domain. Highlights periodic spectral structures such as
  ;     harmonic series, pitch, gear-mesh sidebands, and acoustic echoes as
  ;     distinct, sharp peaks.
  ;
  ;   - Discrete Cosine Transform (DCT_II):
  ;     Orthonormal Type-II DCT (matching SciPy/PyTorch standards). Compresses
  ;     and decorrelates spectral energy distributions into compact coefficients.
  ;
  ;   - Mel-Frequency Cepstral Coefficients (ComputeMFCC & ExtractMFCCMatrix_STFT):
  ;     Maps linear FFT magnitudes onto the perceptual Mel scale using triangular
  ;     filterbanks, applies logarithmic compression, and decorrelates via DCT-II.
  ;     ExtractMFCCMatrix_STFT slides an overlapping STFT window across an entire
  ;     1D audio buffer to output a ready-to-use 2D [Frame, Coeff] matrix.
  ;
  ;   - Spectral Shape Descriptors (ComputeSpectralDescriptors):
  ;     Extracts physical energy distribution metrics (Centroid, Bandwidth,
  ;     Rolloff, and Flatness / Wiener entropy) in a single pass.
  ;
  ;   - Temporal Derivatives & Normalization (ComputeDeltaFeatures, NormalizeFeatures_CMVN):
  ;     Computes frame-to-frame velocity (Delta) and acceleration (Delta-Delta)
  ;     via regression, and applies Z-Score / CMVN standardization to make
  ;     feature matrices invariant to volume and microphone bias.
  ; ============================================================================

  ; ============================================================================
  ; NAME: PowerCepstrum_Split
  ; DESC: Computes the real Power Cepstrum of a time-domain signal block.
  ; DESC: Formula: Re( IFFT( Log( |FFT(x)|^2 + 1e-12 ) ) )
  ; VAR(InputSignal.d(1)) : Raw input signal array (time domain, real values)
  ; VAR(OutCepstrum.d(1)) : Output array receiving the real cepstrum values
  ; VAR(N.i) : Number of samples (must be a power of 2, > 2)
  ; RET.i : #True on success, #False if N is invalid
  ; ============================================================================
  ; USE CASE (PowerCepstrum_Split):
  ;   Predictive Maintenance & Echo/Pitch Detection.
  ;   When analyzing vibration data from rotating machinery (e.g., gearboxes or
  ;   bearings), periodic spectral sidebands collapse into a single sharp peak
  ;   at the fault's quefrency. Also used to detect acoustic echoes or human pitch.
  ; ============================================================================
  Procedure.i PowerCepstrum_Split(Array InputSignal.d(1), Array OutCepstrum.d(1), N.i)
    Protected i.i, magSq.d
    Protected Dim TempIm.d(0)
  
    If N <= 2 Or (N & (N - 1)) <> 0
      ProcedureReturn #False
    EndIf
  
    Dim OutCepstrum(N - 1)
    Dim TempIm(N - 1)
  
    For i = 0 To N - 1
      OutCepstrum(i) = InputSignal(i)
      TempIm(i) = 0.0
    Next
  
    ; 1. Forward FFT
    FFT_Radix2_Split(OutCepstrum(), TempIm(), N)
  
    ; 2. Log of Power Spectrum (with small epsilon to prevent Log(0))
    For i = 0 To N - 1
      magSq = OutCepstrum(i) * OutCepstrum(i) + TempIm(i) * TempIm(i)
      OutCepstrum(i) = Log(magSq + 1e-12)
      TempIm(i) = 0.0
    Next
  
    ; 3. Inverse FFT back to Quefrency domain
    IFFT_Radix2_Split(OutCepstrum(), TempIm(), N)
  
    ; Scale by 1/N so amplitudes remain independent of block size
    For i = 0 To N - 1
      OutCepstrum(i) / N
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: DCT_II
  ; DESC: Computes the orthonormal Discrete Cosine Transform (Type-II).
  ; DESC: Matches SciPy/PyTorch ortho-normalized DCT-II for ML compatibility.
  ; VAR(InputData.d(1)) : Input array of length N
  ; VAR(OutDCT.d(1)) : Output array receiving the DCT coefficients
  ; VAR(N.i) : Number of elements (must be > 0)
  ; RET.i : #True on success, #False if N <= 0
  ; ============================================================================
  ; USE CASE (DCT_II):
  ;   Spectral Data Compression & Decorrelation.
  ;   Concentrates the main energy of a signal or Mel-band vector into the first
  ;   few coefficients while removing correlation between adjacent bands—ideal
  ;   for reducing input dimensionality before feeding small ML models.
  ; ============================================================================
  Procedure.i DCT_II(Array InputData.d(1), Array OutDCT.d(1), N.i)
    Protected k.i, I.i
    Protected sum.d, scale0.d, scaleK.d, factor.d
  
    If N <= 0
      ProcedureReturn #False
    EndIf
  
    Dim OutDCT(N - 1)
  
    scale0 = Sqr(1.0 / N)
    scaleK = Sqr(2.0 / N)
    factor = #PI / N
  
    For k = 0 To N - 1
      sum = 0.0
      For I = 0 To N - 1
        sum + InputData(I) * Cos(factor * (I + 0.5) * k)
      Next
  
      If k = 0
        OutDCT(k) = sum * scale0
      Else
        OutDCT(k) = sum * scaleK
      EndIf
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: ComputeMFCC
  ; DESC: Extracts Mel-Frequency Cepstral Coefficients (MFCC) from a linear
  ; DESC: magnitude spectrum (0 .. Nyquist, length N_FFT/2 + 1).
  ; VAR(MagSpectrum.d(1)) : Linear FFT magnitudes (bins 0 to N_FFT/2)
  ; VAR(OutMFCC.d(1)) : Output array receiving NumCoeffs MFCC values
  ; VAR(N_FFT.i) : Original FFT size (must be a power of 2, > 2)
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g. 16000.0 or 44100.0)
  ; VAR(NumMelBands.i) : Number of triangular Mel filter bands (default: 26)
  ; VAR(NumCoeffs.i) : Number of cepstral coefficients to keep (default: 13)
  ; VAR(MinFreq.d) : Lower frequency bound in Hz (default: 0.0)
  ; VAR(MaxFreq.d) : Upper frequency bound in Hz (0.0 = Nyquist)
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  ; USE CASE (ComputeMFCC):
  ;   Single-Frame Timbre & Voice Classification.
  ;   Extracts a compact vocal-tract / timbre fingerprint from a single FFT frame
  ;   (e.g., for real-time keyword spotting, speaker identification, or live
  ;   instrument recognition).
  ; ============================================================================
 Procedure.i ComputeMFCC(Array MagSpectrum.d(1), Array OutMFCC.d(1), N_FFT.i, SampleRate.d, NumMelBands.i = 26, NumCoeffs.i = 13, MinFreq.d = 0.0, MaxFreq.d = 0.0)
    Protected m.i, k.i, halfFFT.i
    Protected melMin.d, melMax.d, melStep.d, melCurrent.d, hzCurrent.d
    Protected binLeft.d, binCenter.d, binRight.d, weight.d, energy.d, powerSpec.d
  
    If N_FFT <= 2 Or (N_FFT & (N_FFT - 1)) <> 0 Or SampleRate <= 0.0
      ProcedureReturn #False
    EndIf
    If NumMelBands < 1 Or NumCoeffs < 1 Or NumCoeffs > NumMelBands
      ProcedureReturn #False
    EndIf
  
    If MaxFreq <= 0.0 Or MaxFreq > SampleRate * 0.5
      MaxFreq = SampleRate * 0.5
    EndIf
    If MinFreq < 0.0 Or MinFreq >= MaxFreq
      ProcedureReturn #False
    EndIf
  
    halfFFT = N_FFT / 2
  
    ; 1. Convert Hz bounds to Mel scale: Mel(f) = 2595 * Log10(1 + f / 700)
    melMin = 2595.0 * Log10(1.0 + MinFreq / 700.0)
    melMax = 2595.0 * Log10(1.0 + MaxFreq / 700.0)
    melStep = (melMax - melMin) / (NumMelBands + 1)
  
    ; Calculate FFT bin positions for the (NumMelBands + 2) Mel points
    Protected Dim MelBins.d(NumMelBands + 1)
    For m = 0 To NumMelBands + 1
      melCurrent = melMin + m * melStep
      hzCurrent  = 700.0 * (Pow(10.0, melCurrent / 2595.0) - 1.0)
      MelBins(m) = (N_FFT + 1) * hzCurrent / SampleRate
    Next
  
    ; 2. Apply triangular Mel filterbank to the Power Spectrum
    Protected Dim LogMelEnergies.d(NumMelBands - 1)
    For m = 1 To NumMelBands
      binLeft   = MelBins(m - 1)
      binCenter = MelBins(m)
      binRight  = MelBins(m + 1)
      energy    = 0.0
  
      For k = 0 To halfFFT
        If k >= binLeft And k <= binRight
          If k < binCenter
            weight = (k - binLeft) / (binCenter - binLeft)
          ElseIf k > binCenter
            weight = (binRight - k) / (binRight - binCenter)
          Else
            weight = 1.0
          EndIf
  
          powerSpec = MagSpectrum(k) * MagSpectrum(k)
          energy + powerSpec * weight
        EndIf
      Next
  
      ; Log compression (with floor to avoid Log(0))
      LogMelEnergies(m - 1) = Log(energy + 1e-12)
    Next
  
    ; 3. Apply DCT-II to decorrelate Mel energies into MFCCs
    Protected Dim AllDCT.d(0)
    If Not DCT_II(LogMelEnergies(), AllDCT(), NumMelBands)
      ProcedureReturn #False
    EndIf
  
    ; 4. Copy the first NumCoeffs coefficients to output
    Dim OutMFCC(NumCoeffs - 1)
    For k = 0 To NumCoeffs - 1
      OutMFCC(k) = AllDCT(k)
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: ComputeSpectralDescriptors
  ; DESC: Computes core spectral shape descriptors (Centroid, Bandwidth, Rolloff,
  ; DESC: and Flatness) from a linear FFT magnitude spectrum in a single pass.
  ; VAR(MagSpectrum.d(1)) : Linear FFT magnitudes (bins 0 to N_FFT/2)
  ; VAR(*OutDesc.TSpectralDescriptors) : Pointer to output structure
  ; VAR(N_FFT.i) : Original FFT size (must be > 2 and power of 2)
  ; VAR(SampleRate.d) : Sampling rate in Hz (e.g. 16000.0 or 44100.0)
  ; VAR(RolloffPercent.d) : Energy threshold for Spectral Rolloff (0.0 .. 1.0, default: 0.85)
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  ; USE CASE (ComputeSpectralDescriptors):
  ;   Anomaly Detection & Timbre Brightness Tracking.
  ;   Summarizes the physical energy shape of a spectrum in four numbers: e.g.,
  ;   detecting bearing wear via rising Centroid/Rolloff, or distinguishing tonal
  ;   alerts from broadband white noise via Spectral Flatness.
  ; ============================================================================
  Procedure.i ComputeSpectralDescriptors(Array MagSpectrum.d(1), *OutDesc.TSpectralDescriptors, N_FFT.i, SampleRate.d, RolloffPercent.d = 0.85)
    Protected k.i, halfFFT.i, numBins.i
    Protected freq.d, freqStep.d, mag.d, power.d
    Protected sumMag.d, sumWeightedFreq.d, sumPower.d, sumLogPower.d
    Protected varianceSum.d, diff.d
    Protected rolloffThreshold.d, cumulativePower.d, rolloffFound.i
    Protected geoMean.d, arithMean.d
  
    If Not mac_IsPowerOf2(N_FFT) Or *OutDesc = #Null Or SampleRate <= 0.0
      ProcedureReturn #False
    EndIf
    If RolloffPercent <= 0.0 Or RolloffPercent > 1.0
      ProcedureReturn #False
    EndIf
  
    halfFFT  = N_FFT / 2
    numBins  = halfFFT + 1
    freqStep = SampleRate / N_FFT
  
    ; 1. First pass: accumulate magnitude, power, weighted frequencies, and log-power
    For k = 0 To halfFFT
      freq  = k * freqStep
      mag   = MagSpectrum(k)
      power = mag * mag
  
      sumMag          + mag
      sumWeightedFreq + (freq * mag)
      sumPower        + power
      sumLogPower     + Log(power + 1e-12) ; Epsilon prevents Log(0) on silent bins
    Next
  
    ; Handle silent frames gracefully to avoid division by zero
    If sumMag <= 1e-12 Or sumPower <= 1e-12
      *OutDesc\Centroid  = 0.0
      *OutDesc\Bandwidth = 0.0
      *OutDesc\Rolloff   = 0.0
      *OutDesc\Flatness  = 0.0
      ProcedureReturn #True
    EndIf
  
    ; 2. Spectral Centroid (weighted mean frequency in Hz)
    *OutDesc\Centroid = sumWeightedFreq / sumMag
  
    ; 3. Spectral Flatness (ratio of geometric mean to arithmetic mean of power spectrum)
    geoMean   = Exp(sumLogPower / numBins)
    arithMean = sumPower / numBins
    *OutDesc\Flatness = geoMean / arithMean
  
    ; 4. Second pass: compute Spectral Bandwidth and Spectral Rolloff
    rolloffThreshold = sumPower * RolloffPercent
    cumulativePower  = 0.0
    rolloffFound     = #False
  
    For k = 0 To halfFFT
      freq  = k * freqStep
      mag   = MagSpectrum(k)
      power = mag * mag
  
      ; Accumulate variance around the centroid
      diff = freq - *OutDesc\Centroid
      varianceSum + (diff * diff * mag)
  
      ; Find frequency bin where cumulative energy reaches RolloffPercent
      If Not rolloffFound
        cumulativePower + power
        If cumulativePower >= rolloffThreshold
          *OutDesc\Rolloff = freq
          rolloffFound = #True
        EndIf
      EndIf
    Next
  
    *OutDesc\Bandwidth = Sqr(varianceSum / sumMag)
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: ComputeDeltaFeatures
  ; DESC: Computes temporal derivatives (Delta / velocity features) across a
  ; DESC: sequence of feature frames using standard regression over a symmetric
  ; DESC: context window. Edge frames are padded by repeating boundary values.
  ; VAR(Features.d(2)) : Input 2D feature matrix [0..NumFrames-1, 0..NumCoeffs-1]
  ; VAR(OutDelta.d(2)) : Output 2D matrix receiving the computed Delta features
  ; VAR(NumFrames.i) : Total number of time frames (must be >= 1)
  ; VAR(NumCoeffs.i) : Number of features per frame (e.g. 13 for MFCCs)
  ; VAR(WindowWidth.i) : Context half-window size N (default: 2 -> 5-frame span)
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  ; USE CASE (ComputeDeltaFeatures):
  ;   Capturing Temporal Dynamics (Speech & Transient Events).
  ;   Static MFCCs only describe a frozen snapshot. Computing Delta (velocity) and
  ;   Delta-Delta (acceleration) allows ML models to recognize spoken consonants,
  ;   musical note onsets, or sudden mechanical impacts over time.
  ; ============================================================================
  Procedure.i ComputeDeltaFeatures(Array Features.d(2), Array OutDelta.d(2), NumFrames.i, NumCoeffs.i, WindowWidth.i = 2)
    Protected t.i, c.i, n.i
    Protected idxPlus.i, idxMinus.i
    Protected denominator.d, numerator.d
  
    If NumFrames < 1 Or NumCoeffs < 1 Or WindowWidth < 1
      ProcedureReturn #False
    EndIf
  
    Dim OutDelta(NumFrames - 1, NumCoeffs - 1)
  
    ; 1. Compute regression denominator: 2 * Sum_{n=1..N}( n^2 )
    denominator = 0.0
    For n = 1 To WindowWidth
      denominator + (n * n)
    Next
    denominator * 2.0
  
    ; 2. Compute Delta for each frame t and each feature coefficient c
    For t = 0 To NumFrames - 1
      For c = 0 To NumCoeffs - 1
        numerator = 0.0
  
        For n = 1 To WindowWidth
          ; Clamp indices at sequence boundaries (replicate edge padding)
          idxPlus = t + n
          If idxPlus >= NumFrames
            idxPlus = NumFrames - 1
          EndIf
  
          idxMinus = t - n
          If idxMinus < 0
            idxMinus = 0
          EndIf
  
          numerator + n * (Features(idxPlus, c) - Features(idxMinus, c))
        Next
  
        OutDelta(t, c) = numerator / denominator
      Next
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: NormalizeFeatures_CMVN
  ; DESC: Applies Cepstral Mean and Variance Normalization (CMVN / Z-Score)
  ; DESC: in-place across time frames for each feature coefficient independently.
  ; DESC: Centers each feature channel to zero mean and unit variance (std = 1),
  ; DESC: making features invariant to volume, gain, and microphone transfer bias.
  ; VAR(Features.d(2)) : 2D feature matrix [0..NumFrames-1, 0..NumCoeffs-1] (In-Place)
  ; VAR(NumFrames.i) : Total number of time frames (must be >= 2 for variance)
  ; VAR(NumCoeffs.i) : Number of features per frame (e.g. 13 or 39)
  ; VAR(NormalizeVariance.i) : #True for Z-Score (mean + std), #False for mean-only (CMN)
  ; RET.i : #True on success, #False on invalid parameters
  ; ============================================================================
  Procedure.i NormalizeFeatures_CMVN(Array Features.d(2), NumFrames.i, NumCoeffs.i, NormalizeVariance.i = #True)
    Protected t.i, c.i
    Protected sum.d, mean.d, diff.d, sqDiffSum.d, stdDev.d
  
    If NumFrames < 1 Or NumCoeffs < 1
      ProcedureReturn #False
    EndIf
    If NormalizeVariance And NumFrames < 2
      ProcedureReturn #False
    EndIf
  
    For c = 0 To NumCoeffs - 1
      ; 1. Compute mean across all time frames for coefficient c
      sum = 0.0
      For t = 0 To NumFrames - 1
        sum + Features(t, c)
      Next
      mean = sum / NumFrames
  
      ; 2. Mean subtraction only (CMN)
      If Not NormalizeVariance
        For t = 0 To NumFrames - 1
          Features(t, c) - mean
        Next
        Continue
      EndIf
  
      ; 3. Compute standard deviation across all time frames
      sqDiffSum = 0.0
      For t = 0 To NumFrames - 1
        diff = Features(t, c) - mean
        sqDiffSum + (diff * diff)
      Next
      stdDev = Sqr(sqDiffSum / NumFrames)
  
      ; 4. Apply Z-Score standardization (guard against constant/silent channels)
      If stdDev > 1e-12
        For t = 0 To NumFrames - 1
          Features(t, c) = (Features(t, c) - mean) / stdDev
        Next
      Else
        For t = 0 To NumFrames - 1
          Features(t, c) = 0.0
        Next
      EndIf
    Next
  
    ProcedureReturn #True
  EndProcedure
  
  ; ============================================================================
  ; NAME: ExtractMFCCMatrix_STFT
  ; DESC: Slides an overlapping analysis window across a 1D audio buffer,
  ; DESC: computes the FFT magnitude spectrum per frame, and extracts MFCCs
  ; DESC: into a 2D matrix [FrameIndex, CoeffIndex] ready for ML/AI models.
  ; VAR(AudioSignal.d(1)) : Input 1D audio sample array
  ; VAR(NumSamples.i) : Total number of samples to process
  ; VAR(SampleRate.d) : Audio sampling rate in Hz (e.g. 16000.0 or 44100.0)
  ; VAR(OutMFCCMatrix.d(2)) : Output 2D matrix [0..NumFrames-1, 0..NumCoeffs-1]
  ; VAR(WindowSize.i) : FFT frame size (must be > 2 and power of 2, default: 512)
  ; VAR(HopSize.i) : Step size between frames in samples (default: 256)
  ; VAR(NumMelBands.i) : Number of Mel filter bands (default: 26)
  ; VAR(NumCoeffs.i) : Number of MFCC coefficients per frame (default: 13)
  ; VAR(ApplyHanning.i) : #True to apply a Hanning window per frame (default: #True)
  ; RET.i : Number of extracted frames (> 0) on success, or 0 on failure
  ; ============================================================================
  ; USE CASE (ExtractMFCCMatrix_STFT):
  ;   End-to-End Audio Buffer Preparation for Neural Networks (CNNs / RNNs).
  ;   Converts an entire raw audio recording (e.g., a 2-second voice command or
  ;   machine sound clip) into a 2D [Time x Feature] matrix ready for ML inference
  ;   or training dataset export.
  ; ============================================================================
  Procedure.i ExtractMFCCMatrix_STFT(Array AudioSignal.d(1), NumSamples.i, SampleRate.d, Array OutMFCCMatrix.d(2), WindowSize.i = 512, HopSize.i = 256, NumMelBands.i = 26, NumCoeffs.i = 13, ApplyHanning.i = #True)
    Protected numFrames.i, halfFFT.i, frame.i, i.i, c.i, startIdx.i
    Protected Dim Window.d(WindowSize - 1)
    Protected Dim FrameRe.d(WindowSize - 1)
    Protected Dim FrameIm.d(WindowSize - 1)
    Protected Dim MagSpec.d(WindowSize / 2)
    Protected Dim FrameMFCC.d(0)
  
    If Not mac_IsPowerOf2(WindowSize) Or HopSize < 1 Or NumSamples < WindowSize Or SampleRate <= 0.0
      ProcedureReturn 0
    EndIf
    If NumMelBands < 1 Or NumCoeffs < 1 Or NumCoeffs > NumMelBands
      ProcedureReturn 0
    EndIf
  
    numFrames = 1 + (NumSamples - WindowSize) / HopSize
    halfFFT   = WindowSize / 2
  
    ; Precompute Hanning window weights once for speed
    If ApplyHanning
      For i = 0 To WindowSize - 1
        Window(i) = 0.5 * (1.0 - Cos(2.0 * #PI * i / (WindowSize - 1)))
      Next
    Else
      For i = 0 To WindowSize - 1
        Window(i) = 1.0
      Next
    EndIf
  
    Dim OutMFCCMatrix(numFrames - 1, NumCoeffs - 1)
  
    ; Slide window across the audio buffer
    For frame = 0 To numFrames - 1
      startIdx = frame * HopSize
  
      For i = 0 To WindowSize - 1
        FrameRe(i) = AudioSignal(startIdx + i) * Window(i)
        FrameIm(i) = 0.0
      Next
  
      FFT_Radix2_Split(FrameRe(), FrameIm(), WindowSize)
  
      For i = 0 To halfFFT
        MagSpec(i) = Sqr(FrameRe(i) * FrameRe(i) + FrameIm(i) * FrameIm(i))
      Next
  
      If Not ComputeMFCC(MagSpec(), FrameMFCC(), WindowSize, SampleRate, NumMelBands, NumCoeffs)
        ProcedureReturn 0
      EndIf
  
      For c = 0 To NumCoeffs - 1
        OutMFCCMatrix(frame, c) = FrameMFCC(c)
      Next
    Next
  
    ProcedureReturn numFrames
  EndProcedure

EndModule


;- ----------------------------------------------------------------------
;- Unit Test Code
;  ----------------------------------------------------------------------

CompilerIf #PB_Compiler_IsMainFile
  EnableExplicit
  
  UseModule DSP
  
  Procedure show(r.i, txt.s, Array buf.Complex::TComplex(1))
    Protected i.i
    Debug txt
    For i = 0 To ArraySize(buf())
      Debug "[" + Str(i) + "] " + StrD(buf(i)\re, 4) + " | " + StrD(buf(i)\im, 4)
    Next
    Debug "---------------------------------------"
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 1. Test: Complex Radix-2 FFT
  ; ----------------------------------------------------------------------
  Procedure testFFT()
    Protected.i r, N
    
    Debug "=== TEST 1: FFT_Radix2_cmplx ==="
    N = 8
    Dim buf.Complex::TComplex(N - 1)
  
    ; Square pulse (4x 1.0, 4x 0.0)
    buf(0)\re = 1.0 
    buf(1)\re = 1.0 
    buf(2)\re = 1.0
    buf(3)\re = 1.0
  
    r = 0
    show(r, "--- INPUT (Time Domain: re, im) ---", buf())
    
    FFT_Radix2_cmplx(buf(), N)
    
    r + 1
    show(r, "--- OUTPUT (Frequency Domain scaled by 1/N) ---", buf())
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 2. Test: Hilbert Transform & Envelope (Split + Complex)
  ; ----------------------------------------------------------------------
  Procedure testHilbert()
    Protected N.i = 64
    Protected i.i
    Protected Dim Sig.d(N - 1)
    Protected Dim OutRe.d(0)
    Protected Dim OutIm.d(0)
    Protected Dim Env.d(0)
    Protected Dim CmplxSig.Complex::TComplex(N - 1)
    Protected Dim CmplxEnv.d(0)
    Protected expectedEnv.d
    
    Debug "=== TEST 2: Hilbert_Split, Hilbert_cmplx & Envelopes ==="
    ; Amplitude-modulated signal: Carrier = 8 cycles, Envelope = 1 cycle (1.0 .. 2.0)
    For i = 0 To N - 1
      expectedEnv = 1.5 + 0.5 * Cos(2.0 * #PI * 1.0 * i / N)
      Sig(i) = expectedEnv * Cos(2.0 * #PI * 8.0 * i / N)
      CmplxSig(i)\re = Sig(i)
    Next
    
    If Hilbert_Split(Sig(), OutRe(), OutIm(), N) And GetHilbertEnvelope_Split(Sig(), Env(), N)
      Debug "Index | Original(Re) | Hilbert(Im) | Calc. Env | Target Env"
      For i = 0 To 11 ; Print first 12 samples for verification
        expectedEnv = 1.5 + 0.5 * Cos(2.0 * #PI * 1.0 * i / N)
        Debug RSet(Str(i), 5) + " | " + 
              RSet(StrD(OutRe(i), 4), 12) + " | " + 
              RSet(StrD(OutIm(i), 4), 11) + " | " + 
              RSet(StrD(Env(i), 4), 9) + " | " + 
              StrD(expectedEnv, 4)
      Next
    Else
      Debug "ERROR in Hilbert_Split!"
    EndIf
    
    ; Verify Complex In-Place variant matches Split variant
    If Hilbert_cmplx(CmplxSig(), N) And GetHilbertEnvelope_cmplx(CmplxSig(), CmplxEnv(), N)
      Debug "Complex vs Split Envelope diff at: " + StrD(Abs(Env(5) - CmplxEnv(5)), 8)
    Else
      Debug "ERROR in Hilbert_cmplx!"
    EndIf
    Debug "---------------------------------------"
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 3. Test: Power Cepstrum (Echo Detection)
  ; ----------------------------------------------------------------------
  Procedure testCepstrum()
    Protected N.i = 128
    Protected echoDelay.i = 16
    Protected i.i
    Protected Dim Sig.d(N - 1)
    Protected Dim Cep.d(0)
    
    Debug "=== TEST 3: PowerCepstrum_Split (Echo at Delay = " + Str(echoDelay) + ") ==="
    ; Impulse + attenuated echo after 16 samples
    Sig(0) = 1.0
    Sig(echoDelay) = 0.6
    
    If PowerCepstrum_Split(Sig(), Cep(), N)
      Debug "Quefrency bins around expected echo (Index 14..18):"
      For i = 14 To 18
        Debug "Bin [" + Str(i) + "] = " + StrD(Cep(i), 5) + "  <-- Peak expected at [" + Str(echoDelay) + "]"
      Next
    Else
      Debug "ERROR in PowerCepstrum_Split!"
    EndIf
    Debug "---------------------------------------"
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 4. Test: DCT-II & MFCC Feature Extraction
  ; ----------------------------------------------------------------------
  Procedure testDCT_and_MFCC()
    Protected N_FFT.i = 512
    Protected SampleRate.d = 16000.0
    Protected i.i
    Protected Dim TestIn.d(3)
    Protected Dim TestDCT.d(0)
    Protected Dim Re.d(N_FFT - 1)
    Protected Dim Im.d(N_FFT - 1)
    Protected Dim MagSpec.d(N_FFT / 2)
    Protected Dim MFCC.d(0)
    
    Debug "=== TEST 4a: DCT_II (Orthonormality Check) ==="
    ; Constant input [1, 1, 1, 1] -> all energy must concentrate in Bin 0 (value = 2.0)
    For i = 0 To 3 : TestIn(i) = 1.0 : Next
    If DCT_II(TestIn(), TestDCT(), 4)
      For i = 0 To 3
        Debug "DCT[" + Str(i) + "] = " + StrD(TestDCT(i), 4)
      Next
    EndIf
    
    Debug "=== TEST 4b: ComputeMFCC (440 Hz Sine at 16 kHz) ==="
    For i = 0 To N_FFT - 1
      Re(i) = Sin(2.0 * #PI * 440.0 * i / SampleRate)
      Im(i) = 0.0
    Next
    
    FFT_Radix2_Split(Re(), Im(), N_FFT)
    For i = 0 To N_FFT / 2
      MagSpec(i) = Sqr(Re(i) * Re(i) + Im(i) * Im(i))
    Next
    
    If ComputeMFCC(MagSpec(), MFCC(), N_FFT, SampleRate, 26, 13)
      For i = 0 To ArraySize(MFCC())
        Debug "MFCC[" + RSet(Str(i), 2) + "] = " + StrD(MFCC(i), 4)
      Next
    Else
      Debug "ERROR in ComputeMFCC!"
    EndIf
    Debug "---------------------------------------"
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 5. Test: Spectral Descriptors (Tone vs. White Noise)
  ; ----------------------------------------------------------------------
  Procedure testSpectralDescriptors()
    Protected N_FFT.i = 512
    Protected SampleRate.d = 16000.0
    Protected i.i
    Protected Dim Re.d(N_FFT - 1)
    Protected Dim Im.d(N_FFT - 1)
    Protected Dim MagSpec.d(N_FFT / 2)
    Protected DescTone.TSpectralDescriptors
    Protected DescNoise.TSpectralDescriptors
    
    Debug "=== TEST 5: ComputeSpectralDescriptors ==="
    
    ; Case A: Pure 1000 Hz Sine Tone (Flatness should be ~0.0, Centroid ~1000 Hz)
    For i = 0 To N_FFT - 1
      Re(i) = Sin(2.0 * #PI * 1000.0 * i / SampleRate)
      Im(i) = 0.0
    Next
    FFT_Radix2_Split(Re(), Im(), N_FFT)
    For i = 0 To N_FFT / 2
      MagSpec(i) = Sqr(Re(i) * Re(i) + Im(i) * Im(i))
    Next
    
    If ComputeSpectralDescriptors(MagSpec(), @DescTone, N_FFT, SampleRate)
      Debug "[Pure 1000 Hz Tone]"
      Debug "  Centroid : " + StrD(DescTone\Centroid, 2) + " Hz (expected ~1000 Hz)"
      Debug "  Bandwidth: " + StrD(DescTone\Bandwidth, 2) + " Hz"
      Debug "  Rolloff  : " + StrD(DescTone\Rolloff, 2) + " Hz"
      Debug "  Flatness : " + StrD(DescTone\Flatness, 6) + " (expected ~0.0)"
    EndIf
    
    ; Case B: Flat White-Noise Spectrum (Flatness must be 1.0, Centroid ~4000 Hz)
    For i = 0 To N_FFT / 2
      MagSpec(i) = 1.0
    Next
    
    If ComputeSpectralDescriptors(MagSpec(), @DescNoise, N_FFT, SampleRate)
      Debug "[Flat White Noise Spectrum]"
      Debug "  Centroid : " + StrD(DescNoise\Centroid, 2) + " Hz (expected ~4000 Hz)"
      Debug "  Bandwidth: " + StrD(DescNoise\Bandwidth, 2) + " Hz"
      Debug "  Rolloff  : " + StrD(DescNoise\Rolloff, 2) + " Hz (expected ~6800 Hz)"
      Debug "  Flatness : " + StrD(DescNoise\Flatness, 6) + " (expected 1.0)"
    EndIf
    Debug "---------------------------------------"
  EndProcedure
  
  ; ----------------------------------------------------------------------
  ; 6. Test: Delta / Delta-Delta & CMVN Normalization
  ; ----------------------------------------------------------------------
  Procedure testDelta_and_CMVN()
    Protected NumFrames.i = 6
    Protected NumCoeffs.i = 2
    Protected t.i
    Protected Dim Feat.d(NumFrames - 1, NumCoeffs - 1)
    Protected Dim Delta1.d(0, 0)
    Protected Dim Delta2.d(0, 0)
    Protected sum.d, sqSum.d, mean.d, stdDev.d
    
    Debug "=== TEST 6a: ComputeDeltaFeatures (Velocity & Acceleration) ==="
    ; Channel 0: Linear ramp [0, 10, 20, 30, 40, 50] -> Constant slope (Delta = 10.0 in center)
    ; Channel 1: Quadratic ramp [0, 1, 4, 9, 16, 25] -> Constant acceleration (Delta2 = 2.0 in center)
    For t = 0 To NumFrames - 1
      Feat(t, 0) = t * 10.0
      Feat(t, 1) = t * t
    Next
    
    If ComputeDeltaFeatures(Feat(), Delta1(), NumFrames, NumCoeffs, 1) And
       ComputeDeltaFeatures(Delta1(), Delta2(), NumFrames, NumCoeffs, 1)
      Debug "Frame | Ch0(Linear) | Delta1 | Ch1(Quad) | Delta1 | Delta2"
      For t = 0 To NumFrames - 1
        Debug RSet(Str(t), 5) + " | " + 
              RSet(StrD(Feat(t, 0), 1), 11) + " | " + 
              RSet(StrD(Delta1(t, 0), 2), 6) + " | " + 
              RSet(StrD(Feat(t, 1), 1), 9) + " | " + 
              RSet(StrD(Delta1(t, 1), 2), 6) + " | " + 
              StrD(Delta2(t, 1), 2)
      Next
    Else
      Debug "ERROR in ComputeDeltaFeatures!"
    EndIf
    
    Debug "=== TEST 6b: NormalizeFeatures_CMVN (Z-Score Check) ==="
    If NormalizeFeatures_CMVN(Feat(), NumFrames, NumCoeffs, #True)
      ; Verify Channel 0 now has Mean = 0.0 and StdDev = 1.0
      sum = 0.0
      For t = 0 To NumFrames - 1 : sum + Feat(t, 0) : Next
      mean = sum / NumFrames
      
      sqSum = 0.0
      For t = 0 To NumFrames - 1 : sqSum + Pow(Feat(t, 0) - mean, 2) : Next
      stdDev = Sqr(sqSum / NumFrames)
      
      Debug "Channel 0 after CMVN -> Mean: " + StrD(mean, 6) + " (expected 0.0), StdDev: " + StrD(stdDev, 6) + " (expected 1.0)"
    Else
      Debug "ERROR in NormalizeFeatures_CMVN!"
    EndIf
    Debug "---------------------------------------"
  EndProcedure
  
    ; ----------------------------------------------------------------------
  ; 7. Test: End-to-End STFT -> MFCC Matrix (+ Delta & CMVN Pipeline)
  ; ----------------------------------------------------------------------
  Procedure testExtractMFCCMatrix_STFT()
    Protected SampleRate.d = 16000.0
    Protected NumSamples.i = 4096 ; 256 ms audio at 16 kHz
    Protected WindowSize.i = 512
    Protected HopSize.i    = 256
    Protected NumCoeffs.i  = 13
    Protected numFrames.i, i.i, f.i
    Protected freq.d
    Protected Dim Audio.d(NumSamples - 1)
    Protected Dim MFCCMatrix.d(0, 0)
    Protected Dim Delta1.d(0, 0)
    
    Debug "=== TEST 7: ExtractMFCCMatrix_STFT (Full Audio Buffer Pipeline) ==="
    
    ; Generate synthetic audio: 440 Hz in first half, 880 Hz in second half
    For i = 0 To NumSamples - 1
      If i < NumSamples / 2
        freq = 440.0
      Else
        freq = 880.0
      EndIf
      Audio(i) = 0.8 * Sin(2.0 * #PI * freq * i / SampleRate)
    Next
    
    numFrames = ExtractMFCCMatrix_STFT(Audio(), NumSamples, SampleRate, MFCCMatrix(), WindowSize, HopSize, 26, NumCoeffs, #True)
    
    ; Expected frames: 1 + (4096 - 512) / 256 = 15 frames
    Debug "Extracted Frames: " + Str(numFrames) + " (expected 15) x " + Str(ArraySize(MFCCMatrix(), 2) + 1) + " Coeffs"
    
    If numFrames > 0
      ; Compute Delta features across the extracted matrix
      ComputeDeltaFeatures(MFCCMatrix(), Delta1(), numFrames, NumCoeffs, 2)
      
      Debug "Frame | Tone   | MFCC[0] (Energy) | MFCC[1]  | MFCC[2]  | Delta1[1]"
      For f = 0 To numFrames - 1
        If f < numFrames / 2
          freq = 440.0
        Else
          freq = 880.0
        EndIf
        Debug RSet(Str(f), 5) + " | " + 
              RSet(Str(Int(freq)), 4) + "Hz | " + 
              RSet(StrD(MFCCMatrix(f, 0), 3), 16) + " | " + 
              RSet(StrD(MFCCMatrix(f, 1), 3), 8) + " | " + 
              RSet(StrD(MFCCMatrix(f, 2), 3), 8) + " | " + 
              StrD(Delta1(f, 1), 3)
      Next
      
      ; Apply CMVN normalization in-place as final ML preparation step
      If NormalizeFeatures_CMVN(MFCCMatrix(), numFrames, NumCoeffs, #True)
        Debug "CMVN Normalization applied successfully (Frame 0, Coeff 1 = " + StrD(MFCCMatrix(0, 1), 4) + ")"
      EndIf
    Else
      Debug "ERROR in ExtractMFCCMatrix_STFT!"
    EndIf
    Debug "---------------------------------------"
  EndProcedure

  
  ; ======================================================================
  ; Run Unit Tests (comment/uncomment individual suites as needed)
  ; ======================================================================
  testFFT()
  testHilbert()
  testCepstrum()
  testDCT_and_MFCC()
  testSpectralDescriptors()
  testDelta_and_CMVN()
  testExtractMFCCMatrix_STFT()
CompilerEndIf

; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 1351
; FirstLine = 1834
; Folding = ----------------
; Optimizer
; CPU = 5
; CompileSourceDirectory