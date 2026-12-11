; ===========================================================================
;  FILE : PbFw_Module_Voice.pb
;  NAME : Module Voice [Voice::]
;  DESC : Neural Source-Filter Formant Vocoder & Voice Analysis Module.
;         Uses 4D IQC Wavelet Networks to learn vocal tract formant
;         trajectories and synthesizes speech via DSP harmonic resonators.
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; COAUTHOR :  Google Gemini
; DATE     :  2026/11/26
; VERSION  :  0.1 Developer Version
; COMPILER :  PureBasic 6.0 and higher
; OS       :  All (Live mic capture via AudioIO on Windows)
; LICENCE  :  MIT License see https://opensource.org
;             or \PbFramWork\MitLicence.txt
; ===========================================================================

;- --------------------------------------------------------------------------
;- Include Files
;  --------------------------------------------------------------------------


XIncludeFile "..\PbFw_Module_PbFw.pb"
XIncludeFile "PbFw_Module_DSP.pb"
XIncludeFile "PbFw_Module_AudioIO.pb"

XIncludeFile "..\AI\PbFw_Module_AICore.pb"
XIncludeFile "..\AI\PbFw_Module_IQC.pb"

DeclareModule Voice
  EnableExplicit

  ;- ------------------------------------------------------------------------
  ;- CONSTANTS & STRUCTURES
  ;- ------------------------------------------------------------------------

  #SAMPLE_RATE    = 16000
  #SYL_DURATION   = 0.28
  #NUM_FRAMES     = 36    ; 36 smooth control frames per syllable (~7.7 ms step)
  #NUM_PARAMS     = 4     ; 0=F1 (norm), 1=F2 (norm), 2=F3 (norm), 3=Nasal/Vowel Blend
  #NUM_SYLLABLES  = 5     ; 0=ma, 1=me, 2=mi, 3=mo, 4=mu
  #MAX_HARMONICS  = 24

  ; Optional progress callback during IQC training
  Prototype protoTrainProgress(CurrentCycle.i, TotalCycles.i, CurrentMSE.f)

  Structure TVoiceConfig
    BasePitchHz.d      ; Fundamental pitch f0 in Hz (e.g., 125.0 Male, 210.0 Female)
    FormantShift.d     ; Vocal tract scaling (1.0 = normal, >1.0 = shorter tract/child)
    Coarticulation.d   ; Smoothing strength across syllable boundaries (0.0 .. 1.0)
    SyllableStepSec.d  ; Duration per syllable token in phrases (default 0.22 s)
  EndStructure

  Structure TVoiceState
    Net.IQC::TIQCNet4D
    TrainData.AICore::TDataND
    Array UserFormants.d(#NUM_SYLLABLES - 1, #NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Array UserPitch.d(#NUM_SYLLABLES - 1)
    Array OscPhase.d(#MAX_HARMONICS)
    UseRecordedVoice.i
    IsInitialized.i
  EndStructure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC FUNCTIONS
  ;- ------------------------------------------------------------------------

  ; Initializes default voice configuration parameters
  Declare   InitConfig(*Cfg.TVoiceConfig)

  ; Initializes or resets the 4D IQC neural network and internal buffers
  Declare.i Init(*State.TVoiceState, NumWavelets.i = 64)
  
  Declare.i Release(*State.TVoiceState)

  ; Trains the 4D IQC network on synthetic or user-recorded formant trajectories
  Declare.d Train(*State.TVoiceState, Cycles.i = 80, LearnRate.d = 0.025, *ProgressCallback.protoTrainProgress = 0)

  ; Evaluates a single syllable or morphed vowel position [0.0 .. 4.0] into OutCurves(Param, Frame)
  Declare.i PredictTrajectories(*State.TVoiceState, MorphVal.d, Array OutCurves.d(2), Array OutRef.d(2))

  ; Extracts personal pitch f0 and F1..F3 trajectories from a mono float buffer (16kHz)
  Declare.i AnalyzeAudioBuffer(*State.TVoiceState, Array Audio.d(1), SampleCount.i, SyllableIdx.i)

  ; Captures live microphone audio via AudioIO and analyzes it for the given syllable index
  Declare.i CaptureAndAnalyzeSyllable(*State.TVoiceState, SyllableIdx.i, DurationMs.i = 450)

  ; Synthesizes a single syllable/morph into a normalized mono Double buffer [-1.0 .. +1.0]
  Declare.i SynthesizeSyllable(*State.TVoiceState, *Cfg.TVoiceConfig, MorphVal.d, Array OutBuffer.d(1))

  ; Synthesizes a multi-syllable phrase (e.g., "ma-ma, mi-mo-mu?") into a mono Double buffer
  Declare.i SynthesizePhrase(*State.TVoiceState, *Cfg.TVoiceConfig, Phrase.s, Array OutBuffer.d(1))

  ; Plays a mono Double buffer directly using PureBasic's sound system (via DSP::Dither_To16Bit)
  ; Declare.i PlayBuffer(Array Buffer.d(1), SampleRate.i = #SAMPLE_RATE)

  ; Releases allocated memory and neural network resources
  ;Declare   Release(*State.TVoiceState)
  
  Declare.i PredictTrajectories2D(*State.TVoiceState, vOpen.d, vFront.d, Array OutCurves.d(2), Array OutRef.d(2))
  Declare.i SynthesizeVowel2D(*State.TVoiceState, *Cfg.TVoiceConfig, vOpen.d, vFront.d, Array OutBuffer.d(1))

EndDeclareModule

Module Voice
  EnableExplicit
  PbFw::ListModule(#PB_Compiler_Module)

  ;- ------------------------------------------------------------------------
  ;- PRIVATE 
  ;- ------------------------------------------------------------------------

  Global Dim _RecBuffer.d(0)
  Global _RecWritePos.i = 0
  Global _RecMaxSamples.i = 0
  Global _RecActive.i = #False

  ; ============================================================================
  ; NAME: _RecordCallback
  ; DESC: Low-latency AudioIO capture callback converting incoming 16-bit PCM
  ; DESC: samples directly into the internal Double recording buffer.
  ; VAR(*Buffer) : Pointer to the raw 16-bit mono PCM audio buffer from Windows
  ; VAR(Length) : Total size of the recorded buffer in bytes
  ; RET : None (Void C-Callback)
  ; ============================================================================
  ProcedureC _RecordCallback(*Buffer, Length)
    Protected.i i, count
    Protected *SamplePtr.Word = *Buffer

    If _RecActive = #False Or *Buffer = 0 : ProcedureReturn : EndIf

    count = Length / 2 ; 16-bit Mono = 2 bytes per sample
    For i = 0 To count - 1
      If _RecWritePos < _RecMaxSamples
        _RecBuffer(_RecWritePos) = *SamplePtr\w / 32768.0
        _RecWritePos + 1
        *SamplePtr + 2
      Else
        _RecActive = #False
        Break
      EndIf
    Next
  EndProcedure
  
  ; ============================================================================
  ; NAME: _GetSyllableCoords
  ; DESC: Maps a discrete syllable index (0..4) or continuous morph value [0..4]
  ; DESC: onto 2D vocal tract articulation coordinates (Openness & Frontness).
  ; VAR(MorphVal.d) : Continuous morph position between ma(0), me(1), mi(2), mo(3), mu(4)
  ; VAR(*vOpen.Double) : Pointer receiving the interpolated jaw openness [-1.0 .. +1.0]
  ; VAR(*vFront.Double) : Pointer receiving the interpolated tongue frontness [-1.0 .. +1.0]
  ; RET : None
  ; ============================================================================
  Procedure _GetSyllableCoords(MorphVal.d, *vOpen.Double, *vFront.Double)
    Protected idx.i = Int(MorphVal)
    Protected frac.d = MorphVal - idx
    Protected Dim openTbl.d(4)
    Protected Dim frontTbl.d(4)

    openTbl(0)  =  0.95 : frontTbl(0) =  0.00 ; ma
    openTbl(1)  =  0.10 : frontTbl(1) =  0.85 ; me
    openTbl(2)  = -0.85 : frontTbl(2) =  0.95 ; mi
    openTbl(3)  =  0.05 : frontTbl(3) = -0.85 ; mo
    openTbl(4)  = -0.85 : frontTbl(4) = -0.95 ; mu

    If idx < 0 : idx = 0 : frac = 0.0 : EndIf
    If idx >= 4 : idx = 3 : frac = 1.0 : EndIf

    *vOpen\d  = openTbl(idx)  * (1.0 - frac) + openTbl(idx + 1)  * frac
    *vFront\d = frontTbl(idx) * (1.0 - frac) + frontTbl(idx + 1) * frac
  EndProcedure

  ; ============================================================================
  ; NAME: _EvalTargetFormantParam
  ; DESC: Computes normalized physical vocal tract target trajectories [-1.0 .. +1.0]
  ; DESC: including the smooth consonant 'm' to vowel transition at ~70 ms.
  ; VAR(tSec.d) : Time offset within the syllable in seconds
  ; VAR(vOpen.d) : Jaw openness coordinate [-1.0 .. +1.0]
  ; VAR(vFront.d) : Tongue front/back coordinate [-1.0 .. +1.0]
  ; VAR(paramIdx.i) : Parameter selector (0=F1, 1=F2, 2=F3, 3=Nasal/Vowel blend)
  ; RET.d : Normalized target parameter value [-1.0 .. +1.0]
  ; ============================================================================
  Procedure.d _EvalTargetFormantParam(tSec.d, vOpen.d, vFront.d, paramIdx.i)
    Protected f1.d = 520.0 + 280.0 * vOpen
    Protected f2.d = 1550.0 + 750.0 * vFront - 200.0 * vOpen
    Protected f3.d = 2500.0 + 300.0 * vFront

    Select paramIdx
      Case 0 : ProcedureReturn (f1 - 550.0) / 350.0
      Case 1 : ProcedureReturn (f2 - 1550.0) / 900.0
      Case 2 : ProcedureReturn (f3 - 2500.0) / 400.0
      Case 3 : ProcedureReturn 1.0
    EndSelect
    ProcedureReturn 0.0
  EndProcedure
    
  ; ============================================================================
  ; NAME: _InitDefaultUserFormants
  ; DESC: Pre-fills UserFormants and UserPitch with synthetic fallback curves
  ; DESC: so partially recorded syllable sets still train smoothly.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; RET : None
  ; ============================================================================
  Procedure _InitDefaultUserFormants(*State.TVoiceState)
    Protected s.i, f.i, p.i, tSec.d, vOpen.d, vFront.d
    For s = 0 To #NUM_SYLLABLES - 1
      _GetSyllableCoords(s, @vOpen, @vFront)
      *State\UserPitch(s) = 125.0
      For f = 0 To #NUM_FRAMES - 1
        tSec = (f / (#NUM_FRAMES - 1.0)) * #SYL_DURATION
        For p = 0 To #NUM_PARAMS - 1
          *State\UserFormants(s, p, f) = _EvalTargetFormantParam(tSec, vOpen, vFront, p)
        Next
      Next
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: _BuildFormantDataset
  ; DESC: Constructs the interleaved 4D training dataset (time, vOpen, vFront, param)
  ; DESC: using recorded voice formants if available or physical fallback curves.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; RET : None
  ; ============================================================================
  Procedure _BuildFormantDataset(*State.TVoiceState)
    Protected f.i, s.i, p.i, row.i = 0
    Protected tSec.d, tNorm.d, vOpen.d, vFront.d, pNorm.d
    Protected totalRows.i = #NUM_SYLLABLES * #NUM_FRAMES * #NUM_PARAMS

    AICore::GenerateDatasetND(@*State\TrainData, 4, totalRows)

    For f = 0 To #NUM_FRAMES - 1
      tSec  = (f / (#NUM_FRAMES - 1.0)) * #SYL_DURATION
      tNorm = (f / (#NUM_FRAMES - 1.0)) * 2.0 - 1.0
      For s = 0 To #NUM_SYLLABLES - 1
        _GetSyllableCoords(s, @vOpen, @vFront)
        For p = 0 To #NUM_PARAMS - 1
          pNorm = (p / (#NUM_PARAMS - 1.0)) * 2.0 - 1.0
          *State\TrainData\X(row * 4 + 0) = tNorm
          *State\TrainData\X(row * 4 + 1) = vOpen
          *State\TrainData\X(row * 4 + 2) = vFront
          *State\TrainData\X(row * 4 + 3) = pNorm

          If *State\UseRecordedVoice
            *State\TrainData\Target(row) = *State\UserFormants(s, p, f)
          Else
            *State\TrainData\Target(row) = _EvalTargetFormantParam(tSec, vOpen, vFront, p)
          EndIf
          row + 1
        Next
      Next
    Next
  EndProcedure

  ;- ------------------------------------------------------------------------
  ;- PUBLIC MODULE IMPLEMENTATION
  ;- ------------------------------------------------------------------------

  ; ============================================================================
  ; NAME: InitConfig
  ; DESC: Initializes a TVoiceConfig structure with default male vocal tract
  ; DESC: parameters (125 Hz pitch, 1.0 formant shift, 0.5 coarticulation).
  ; VAR(*Cfg.TVoiceConfig) : Pointer to the voice configuration structure to initialize
  ; RET : None
  ; ============================================================================
  Procedure InitConfig(*Cfg.TVoiceConfig)
    If *Cfg = 0 : ProcedureReturn : EndIf
    *Cfg\BasePitchHz     = 125.0
    *Cfg\FormantShift    = 1.0
    *Cfg\Coarticulation  = 0.5
    *Cfg\SyllableStepSec = 0.25
  EndProcedure

  ; ============================================================================
  ; NAME: Init
  ; DESC: Initializes or resets the 4D IQC wavelet network, distributes Gabor
  ; DESC: centers across the 4D input space, and prepares internal audio buffers.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(NumWavelets.i) : Number of 4D Gabor wavelets in the IQC network (default 64)
  ; RET.i : #True if initialization succeeded, #False otherwise
  ; ============================================================================
  Procedure.i Init(*State.TVoiceState, NumWavelets.i = 64)
    Protected j.i
    If *State = 0 : ProcedureReturn #False : EndIf

    Dim *State\UserFormants(#NUM_SYLLABLES - 1, #NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Dim *State\UserPitch(#NUM_SYLLABLES - 1)
    Dim *State\OscPhase(#MAX_HARMONICS)

    *State\UseRecordedVoice = #False
    _InitDefaultUserFormants(*State)
    _BuildFormantDataset(*State)

    ; Low frequency ceiling (0.5 .. 6.0 Hz) matches smooth vocal tract trajectories
    IQC::Init_4D(@*State\Net, NumWavelets, IQC::#MODE_GABOR, 0.5, 9.0, 4)

    ; Distribute 4D Gabor wavelet centers across [-0.95 .. +0.95]
    For j = 0 To *State\Net\numNeurons - 1
      *State\Net\neurons(j)\center\x = (Random(1900) - 950) / 1000.0
      *State\Net\neurons(j)\center\y = (Random(1900) - 950) / 1000.0
      *State\Net\neurons(j)\center\z = (Random(1900) - 950) / 1000.0
      *State\Net\neurons(j)\center\w = (Random(1900) - 950) / 1000.0
      *State\Net\neurons(j)\invS2    = 1.2 + Mod(j, 4) * 0.8
    Next

    *State\IsInitialized = #True
    ProcedureReturn #True
  EndProcedure
  
  Procedure.i Release(*State.TVoiceState)
    If *State
      ClearStructure(*State, TVoiceState)
      ProcedureReturn #True
    EndIf   
    ProcedureReturn #False
  EndProcedure
  
  ; ============================================================================
  ; NAME: Train
  ; DESC: Trains the 4D IQC neural network on the active formant trajectory dataset
  ; DESC: and optionally reports cycle progress via callback.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(Cycles.i) : Number of training epochs/cycles to execute (default 80)
  ; VAR(*ProgressCallback.protoTrainProgress) : Optional callback pointer for UI updates
  ; RET.d : Final Mean Squared Error (MSE) after training, or -1.0 on error
  ; ============================================================================
  Procedure.d Train(*State.TVoiceState, Cycles.i = 80, LearnRate.d = 0.025, *ProgressCallback.protoTrainProgress = 0)
    Protected ep.i, mse.f
    #TRAIN_STEP = 5
    If *State = 0 Or *State\IsInitialized = #False : ProcedureReturn -1.0 : EndIf
  
    For ep = 1 To Cycles Step #TRAIN_STEP
      IQC::Train_4D(@*State\Net, @*State\TrainData, #TRAIN_STEP, LearnRate, #True, 0.005)
      mse = IQC::EvaluateMSE_4D(@*State\Net, @*State\TrainData)
      If *ProgressCallback
        *ProgressCallback(ep, Cycles, mse)
      EndIf
    Next
  
    ProcedureReturn IQC::EvaluateMSE_4D(@*State\Net, @*State\TrainData)
  EndProcedure
  
  ; ============================================================================
  ; NAME: PredictTrajectories
  ; DESC: Evaluates the trained 4D IQC network for a given syllable or morphed
  ; DESC: vowel position and outputs both predicted and reference curves.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(MorphVal.d) : Syllable index or continuous morph position [0.0 .. 4.0]
  ; VAR(OutCurves.d(2)) : 2D output array receiving predicted curves [Param, Frame]
  ; VAR(OutRef.d(2)) : 2D output array receiving physical reference curves [Param, Frame]
  ; RET.i : #True if evaluation succeeded, #False otherwise
  ; ============================================================================
  Procedure.i PredictTrajectories(*State.TVoiceState, MorphVal.d, Array OutCurves.d(2), Array OutRef.d(2))
    Protected f.i, p.i, tSec.d, vOpen.d, vFront.d
    Protected xIn.IQC::TVecIQC, zOut.IQC::TComplex

    If *State = 0 Or *State\IsInitialized = #False : ProcedureReturn #False : EndIf

    Dim OutCurves(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Dim OutRef(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    _GetSyllableCoords(MorphVal, @vOpen, @vFront)

    For f = 0 To #NUM_FRAMES - 1
      tSec  = (f / (#NUM_FRAMES - 1.0)) * #SYL_DURATION
      xIn\x = (f / (#NUM_FRAMES - 1.0)) * 2.0 - 1.0
      xIn\y = vOpen
      xIn\z = vFront
      For p = 0 To #NUM_PARAMS - 1
        xIn\w = (p / (#NUM_PARAMS - 1.0)) * 2.0 - 1.0
        OutRef(p, f) = _EvalTargetFormantParam(tSec, vOpen, vFront, p)
        IQC::ForwardComplex_4D(@*State\Net, @xIn, @zOut)
        OutCurves(p, f) = zOut\re
      Next
    Next

    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: AnalyzeAudioBuffer
  ; DESC: Extracts personal pitch f0 via DSP autocorrelation and F1..F3 formant
  ; DESC: trajectories via Radix-2 FFT peak detection from a 16kHz mono buffer.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(Audio.d(1)) : 1D mono audio buffer normalized to [-1.0 .. +1.0]
  ; VAR(SampleCount.i) : Total number of valid samples in Audio()
  ; VAR(SyllableIdx.i) : Target syllable slot index (0=ma, 1=me, 2=mi, 3=mo, 4=mu)
  ; RET.i : #True if voice sample was valid and analyzed, #False if too quiet/short
  ; ============================================================================
  Procedure.i AnalyzeAudioBuffer(*State.TVoiceState, Array Audio.d(1), SampleCount.i, SyllableIdx.i)
    Protected i.i, k.i, f.i, center.i, startIdx.i = 0, endIdx.i = SampleCount - 1
    Protected fftSize.i = 512 ; Power of 2 (512 samples @ 16kHz = 32ms frame)
    Protected Dim fftBuf.Complex::TComplex(fftSize - 1)
    Protected Dim pitchFrame.d(1023)
    Protected detectedPitch.d, rms.d, envVal.d, peakF1.d, peakF2.d, peakF3.d

    If *State = 0 Or SyllableIdx < 0 Or SyllableIdx >= #NUM_SYLLABLES : ProcedureReturn #False : EndIf
    If SampleCount < 1024 : ProcedureReturn #False : EndIf

    ; 1. Auto-trim leading & trailing silence (threshold 0.04)
    For i = 0 To SampleCount - 1
      If Abs(Audio(i)) > 0.04 : startIdx = i : Break : EndIf
    Next
    For i = SampleCount - 1 To startIdx Step -1
      If Abs(Audio(i)) > 0.04 : endIdx = i : Break : EndIf
    Next
    If endIdx - startIdx < 800 : ProcedureReturn #False : EndIf

    ; 2. Estimate fundamental pitch f0 using DSP Autocorrelation in center vowel
    Protected midStart.i = ((startIdx + endIdx) / 2) - 512
    If midStart < 0 : midStart = 0 : EndIf
    For k = 0 To 1023
      If midStart + k < SampleCount : pitchFrame(k) = Audio(midStart + k) : EndIf
    Next
    detectedPitch = DSP::Detect_Pitch_ACF(pitchFrame(), 1024, #SAMPLE_RATE, 75.0, 350.0, 0.75)
    If detectedPitch > 0.0
      *State\UserPitch(SyllableIdx) = detectedPitch
    EndIf

    ; 3. Extract F1, F2, F3 peaks & amplitude envelope via Radix-2 FFT
    For f = 0 To #NUM_FRAMES - 1
      center = startIdx + ((f * (endIdx - startIdx)) / (#NUM_FRAMES - 1)) - (fftSize / 2)
      If center < 0 : center = 0 : EndIf
      rms = 0.0

      For k = 0 To fftSize - 1
        If center + k < SampleCount
          fftBuf(k)\re = Audio(center + k)
          rms + Audio(center + k) * Audio(center + k)
        Else
          fftBuf(k)\re = 0.0
        EndIf
        fftBuf(k)\im = 0.0
      Next
      rms = Sqr(rms / fftSize)

      DSP::ApplyFilterWindow(fftBuf(), fftSize, DSP::#FiltWinType_Hamming)
      DSP::FFT_Radix2_cmplx(fftBuf(), fftSize)

      peakF1 = DSP::FindBandPeakHz(fftBuf(), fftSize, #SAMPLE_RATE, 220.0, 880.0)
      peakF2 = DSP::FindBandPeakHz(fftBuf(), fftSize, #SAMPLE_RATE, 880.0, 2350.0)
      peakF3 = DSP::FindBandPeakHz(fftBuf(), fftSize, #SAMPLE_RATE, 2350.0, 3400.0)

      *State\UserFormants(SyllableIdx, 0, f) = (peakF1 - 550.0) / 350.0
      *State\UserFormants(SyllableIdx, 1, f) = (peakF2 - 1550.0) / 900.0
      *State\UserFormants(SyllableIdx, 2, f) = (peakF3 - 2500.0) / 400.0

      envVal = rms * 6.0
      If envVal > 1.0 : envVal = 1.0 : EndIf
      *State\UserFormants(SyllableIdx, 3, f) = envVal * 2.0 - 1.0
    Next

    *State\UseRecordedVoice = #True
    _BuildFormantDataset(*State)
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: CaptureAndAnalyzeSyllable
  ; DESC: Records live microphone audio via AudioIO for the specified duration
  ; DESC: and automatically extracts personal pitch and formant curves.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(SyllableIdx.i) : Target syllable slot index (0=ma, 1=me, 2=mi, 3=mo, 4=mu)
  ; VAR(DurationMs.i) : Recording capture duration in milliseconds (default 450)
  ; RET.i : #True if capture and formant extraction succeeded, #False otherwise
  ; ============================================================================
  Procedure.i CaptureAndAnalyzeSyllable(*State.TVoiceState, SyllableIdx.i, DurationMs.i = 450)
    Protected reqSamples.i = Int(#SAMPLE_RATE * (DurationMs / 1000.0))
    If reqSamples < 1024 : reqSamples = 1024 : EndIf

    Dim _RecBuffer(reqSamples - 1)
    _RecMaxSamples = reqSamples
    _RecWritePos   = 0
    _RecActive     = #True

    If AudioIO::Init(#SAMPLE_RATE, 1, 16) = #False
      _RecActive = #False
      ProcedureReturn #False
    EndIf

    If AudioIO::StartRecord(@_RecordCallback())
      While _RecActive And _RecWritePos < reqSamples
        Delay(10)
      Wend
      AudioIO::StopRecord()
      AudioIO::Release()
      ProcedureReturn AnalyzeAudioBuffer(*State, _RecBuffer(), _RecWritePos, SyllableIdx)
    EndIf

    _RecActive = #False
    ProcedureReturn #False
  EndProcedure
  

  Global _CurrentSoundId.i = -1

  ; ==========================================================================
  ; NAME: _NormalizeBuffer
  ; DESC: Normalizes a mono Double buffer to a safe peak ceiling (0.90).
  ; ==========================================================================
  Procedure _NormalizeBuffer(Array Buffer.d(1), Count.i, TargetPeak.d = 0.90)
    Protected i.i, maxAmp.d = 0.00001, scale.d
    For i = 0 To Count - 1
      If Abs(Buffer(i)) > maxAmp : maxAmp = Abs(Buffer(i)) : EndIf
    Next
    scale = TargetPeak / maxAmp
    For i = 0 To Count - 1
      Buffer(i) * scale
    Next
  EndProcedure

  ; ============================================================================
  ; NAME: SynthesizeSyllable
  ; DESC: Synthesizes a single syllable with crisp bilabial nasal 'm' closure
  ; DESC: (255 Hz nasal murmur) followed by rapid 12ms labial release into vowel.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(*Cfg.TVoiceConfig) : Pointer to voice pitch and formant shift configuration
  ; VAR(MorphVal.d) : Syllable index or continuous morph position [0.0 .. 4.0]
  ; VAR(OutBuffer.d(1)) : 1D output array resized and filled with synthesized audio
  ; RET.i : Total number of generated audio samples, or 0 on error
  ; ============================================================================
  Procedure.i SynthesizeSyllable(*State.TVoiceState, *Cfg.TVoiceConfig, MorphVal.d, Array OutBuffer.d(1))
    Protected i.i, fIdx.i, fNext.i, totalSamples.i
    Protected tSec.d, pos.d, frac.d, f0.d, env.d, mOpen.d, lipPull.d, nasalSig.d, vowelSig.d
    Protected Dim curves.d(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Protected Dim dummyRef.d(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Protected Dim nasalPhase.d(#MAX_HARMONICS)
    Protected fmt.DSP::TFormantParams, nasalFmt.DSP::TFormantParams

    If *State = 0 Or *Cfg = 0 Or *State\IsInitialized = #False : ProcedureReturn 0 : EndIf

    totalSamples = Int(#SAMPLE_RATE * #SYL_DURATION)
    Dim OutBuffer(totalSamples - 1)
    PredictTrajectories(*State, MorphVal, curves(), dummyRef())

    fmt\BW1 = 80.0 : fmt\BW2 = 110.0 : fmt\BW3 = 150.0 : fmt\VowelMix = 1.0
    nasalFmt\F1 = 255.0 : nasalFmt\F2 = 255.0 : nasalFmt\F3 = 255.0
    nasalFmt\BW1 = 55.0 : nasalFmt\BW2 = 55.0  : nasalFmt\BW3 = 55.0 : nasalFmt\VowelMix = 0.0

    For i = 0 To totalSamples - 1
      tSec  = i / #SAMPLE_RATE
      pos   = (tSec / #SYL_DURATION) * (#NUM_FRAMES - 1.0)
      fIdx  = Int(pos) : frac = pos - fIdx : fNext = fIdx + 1
      If fNext >= #NUM_FRAMES : fNext = #NUM_FRAMES - 1 : EndIf

      mOpen   = 1.0 / (1.0 + Exp(-(tSec - 0.072) * 380.0))
      lipPull = 1.0 / (1.0 + Exp((tSec - 0.085) * 140.0))

      fmt\F1 = (550.0  + 350.0 * (curves(0, fIdx) * (1.0 - frac) + curves(0, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.28 * lipPull)
      fmt\F2 = (1550.0 + 900.0 * (curves(1, fIdx) * (1.0 - frac) + curves(1, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.22 * lipPull)
      fmt\F3 = (2500.0 + 400.0 * (curves(2, fIdx) * (1.0 - frac) + curves(2, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.14 * lipPull)

      f0  = *Cfg\BasePitchHz * (1.02 - 0.12 * (tSec / #SYL_DURATION))
      env = (1.0 - Exp(-tSec * 90.0)) * (1.0 - Exp(-(#SYL_DURATION - tSec) * 45.0))

      nasalSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @nasalFmt, nasalPhase(), 8) * 0.35
      vowelSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @fmt, *State\OscPhase(), #MAX_HARMONICS)
      OutBuffer(i) = (nasalSig * (1.0 - mOpen) + vowelSig * mOpen) * env
    Next

    _NormalizeBuffer(OutBuffer(), totalSamples)
    ProcedureReturn totalSamples
  EndProcedure

  ; ============================================================================
  ; NAME: SynthesizePhrase
  ; DESC: Parses a multi-syllable text phrase, applies coarticulation smoothing
  ; DESC: and sentence prosody (. vs ?), and renders continuous mono audio.
  ; VAR(*State.TVoiceState) : Pointer to the voice engine state structure
  ; VAR(*Cfg.TVoiceConfig) : Pointer to voice pitch, timing, and coarticulation config
  ; VAR(Phrase.s) : Input text containing syllables (ma, me, mi, mo, mu) and punctuation
  ; VAR(OutBuffer.d(1)) : 1D output array resized and filled with synthesized speech
  ; RET.i : Total number of generated audio samples, or 0 if no valid tokens found
  ; ============================================================================
  Procedure.i SynthesizePhrase(*State.TVoiceState, *Cfg.TVoiceConfig, Phrase.s, Array OutBuffer.d(1))
    Protected clean.s = LCase(Trim(Phrase))
    Protected isQuestion.i = Bool(Right(clean, 1) = "?")
    Protected len.i = Len(clean), posChar.i = 1, ch.s, nextCh.s
    Protected Dim tokens.i(128), numTokens.i = 0

    If *State = 0 Or *Cfg = 0 Or *State\IsInitialized = #False : ProcedureReturn 0 : EndIf

    While posChar <= len And numTokens < 128
      ch = Mid(clean, posChar, 1) : nextCh = Mid(clean, posChar + 1, 1)
      If ch = "m"
        Select nextCh
          Case "a" : tokens(numTokens) = 0 : numTokens + 1 : posChar + 1
          Case "e" : tokens(numTokens) = 1 : numTokens + 1 : posChar + 1
          Case "i" : tokens(numTokens) = 2 : numTokens + 1 : posChar + 1
          Case "o" : tokens(numTokens) = 3 : numTokens + 1 : posChar + 1
          Case "u" : tokens(numTokens) = 4 : numTokens + 1 : posChar + 1
        EndSelect
      ElseIf ch = " " Or ch = "-"
        If numTokens > 0 And tokens(numTokens - 1) >= 0 : tokens(numTokens) = -1 : numTokens + 1 : EndIf
      ElseIf ch = ","
        tokens(numTokens) = -2 : numTokens + 1
      EndIf
      posChar + 1
    Wend
    If numTokens = 0 : ProcedureReturn 0 : EndIf

    Protected totalFrames.i = numTokens * #NUM_FRAMES
    Protected Dim seqCurves.d(#NUM_PARAMS - 1, totalFrames - 1)
    Protected Dim seqEnv.d(totalFrames - 1), Dim seqMOpen.d(totalFrames - 1), Dim seqLipPull.d(totalFrames - 1)
    Protected t.i, f.i, p.i, tok.i, gFrame.i, tLocal.d
    Protected vOpen.d, vFront.d, xIn.IQC::TVecIQC, zOut.IQC::TComplex

    For t = 0 To numTokens - 1
      tok = tokens(t)
      If tok >= 0
        _GetSyllableCoords(tok, @vOpen, @vFront)
        For f = 0 To #NUM_FRAMES - 1
          gFrame = t * #NUM_FRAMES + f
          tLocal = (f / (#NUM_FRAMES - 1.0)) * #SYL_DURATION
          xIn\x = (f / (#NUM_FRAMES - 1.0)) * 2.0 - 1.0 : xIn\y = vOpen : xIn\z = vFront
          For p = 0 To #NUM_PARAMS - 1
            xIn\w = (p / (#NUM_PARAMS - 1.0)) * 2.0 - 1.0
            IQC::ForwardComplex_4D(@*State\Net, @xIn, @zOut)
            seqCurves(p, gFrame) = zOut\re
          Next
          seqEnv(gFrame)     = (1.0 - Exp(-f * 0.65)) * (1.0 - Exp(-(#NUM_FRAMES - 1 - f) * 0.45))
          seqMOpen(gFrame)   = 1.0 / (1.0 + Exp(-(tLocal - 0.068) * 380.0))
          seqLipPull(gFrame) = 1.0 / (1.0 + Exp((tLocal - 0.082) * 140.0))
        Next
      Else
        For f = 0 To #NUM_FRAMES - 1
          gFrame = t * #NUM_FRAMES + f
          For p = 0 To #NUM_PARAMS - 1
            If gFrame > 0 : seqCurves(p, gFrame) = seqCurves(p, gFrame - 1) : EndIf
          Next
          seqEnv(gFrame) = 0.0 : seqMOpen(gFrame) = 0.0 : seqLipPull(gFrame) = 1.0
        Next
      EndIf
    Next

    Protected sylStepSamples.i = Int(#SAMPLE_RATE * *Cfg\SyllableStepSec)
    Protected totalSamples.i   = numTokens * sylStepSamples
    Dim OutBuffer(totalSamples - 1)
    Protected Dim nasalPhase.d(#MAX_HARMONICS)

    Protected i.i, fIdx.i, fNext.i, pos.d, frac.d, progress.d, pitchMod.d, f0.d, env.d, mOpen.d, lipPull.d, nasalSig.d, vowelSig.d
    Protected fmt.DSP::TFormantParams, nasalFmt.DSP::TFormantParams
    fmt\BW1 = 80.0 : fmt\BW2 = 110.0 : fmt\BW3 = 150.0 : fmt\VowelMix = 1.0
    nasalFmt\F1 = 255.0 : nasalFmt\F2 = 255.0 : nasalFmt\F3 = 255.0
    nasalFmt\BW1 = 55.0 : nasalFmt\BW2 = 55.0  : nasalFmt\BW3 = 55.0 : nasalFmt\VowelMix = 0.0

    For i = 0 To totalSamples - 1
      progress = i / (totalSamples - 1.0) : pos = progress * (totalFrames - 1.0)
      fIdx = Int(pos) : frac = pos - fIdx : fNext = fIdx + 1
      If fNext >= totalFrames : fNext = totalFrames - 1 : EndIf

      mOpen   = seqMOpen(fIdx)   * (1.0 - frac) + seqMOpen(fNext)   * frac
      lipPull = seqLipPull(fIdx) * (1.0 - frac) + seqLipPull(fNext) * frac
      env     = seqEnv(fIdx)     * (1.0 - frac) + seqEnv(fNext)     * frac

      fmt\F1 = (550.0  + 350.0 * (seqCurves(0, fIdx) * (1.0 - frac) + seqCurves(0, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.28 * lipPull)
      fmt\F2 = (1550.0 + 900.0 * (seqCurves(1, fIdx) * (1.0 - frac) + seqCurves(1, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.22 * lipPull)
      fmt\F3 = (2500.0 + 400.0 * (seqCurves(2, fIdx) * (1.0 - frac) + seqCurves(2, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.14 * lipPull)

      If isQuestion : pitchMod = 0.96 + 0.30 * Pow(progress, 2.5)
      Else          : pitchMod = 1.06 - 0.22 * progress + 0.05 * Sin(#PI * 3.0 * progress) : EndIf
      f0 = *Cfg\BasePitchHz * pitchMod

      nasalSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @nasalFmt, nasalPhase(), 8) * 0.35
      vowelSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @fmt, *State\OscPhase(), #MAX_HARMONICS)
      OutBuffer(i) = (nasalSig * (1.0 - mOpen) + vowelSig * mOpen) * env
    Next

    _NormalizeBuffer(OutBuffer(), totalSamples)
    ProcedureReturn totalSamples
  EndProcedure
  
  ; ============================================================================
  ; NAME: PlayBuffer
  ; DESC: Converts a mono Double audio buffer to 16-bit PCM using TPDF dithering
  ; DESC: and plays it back via PureBasic's CatchSound engine.
  ; VAR(Buffer.d(1)) : 1D mono audio buffer normalized to [-1.0 .. +1.0]
  ; VAR(SampleRate.i) : Playback sampling frequency in Hz (default #SAMPLE_RATE)
  ; RET.i : #True if sound creation and playback succeeded, #False otherwise
  ; ============================================================================
  Procedure.i PlayBuffer(Array Buffer.d(1), SampleRate.i = #SAMPLE_RATE)
    Protected numSamples.i = ArraySize(Buffer()) + 1
    If numSamples <= 1 : ProcedureReturn #False : EndIf

    Protected dataBytes.i = numSamples * 2
    Protected *mem = AllocateMemory(44 + dataBytes)
    If *mem = 0 : ProcedureReturn #False : EndIf

    If _CurrentSoundId <> -1 And IsSound(_CurrentSoundId)
      StopSound(_CurrentSoundId)
      FreeSound(_CurrentSoundId)
      _CurrentSoundId = -1
    EndIf

    Protected Dim pcm16.w(numSamples - 1)
    DSP::Dither_To16Bit(Buffer(), numSamples, pcm16())

    ; Write standard 16-bit Mono RIFF/WAVE header
    PokeS(*mem + 0,  "RIFF", 4, #PB_Ascii)
    PokeL(*mem + 4,  36 + dataBytes)
    PokeS(*mem + 8,  "WAVE", 4, #PB_Ascii)
    PokeS(*mem + 12, "fmt ", 4, #PB_Ascii)
    PokeL(*mem + 16, 16)
    PokeW(*mem + 20, 1)
    PokeW(*mem + 22, 1)
    PokeL(*mem + 24, SampleRate)
    PokeL(*mem + 28, SampleRate * 2)
    PokeW(*mem + 32, 2)
    PokeW(*mem + 34, 16)
    PokeS(*mem + 36, "data", 4, #PB_Ascii)
    PokeL(*mem + 40, dataBytes)

    CopyMemory(@pcm16(0), *mem + 44, dataBytes)

    _CurrentSoundId = CatchSound(#PB_Any, *mem, 44 + dataBytes)
    FreeMemory(*mem)

    If _CurrentSoundId <> -1
      PlaySound(_CurrentSoundId)
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure
  
  ; ============================================================================
  ; NAME: PredictTrajectories2D
  ; DESC: Evaluates the 4D IQC network at arbitrary 2D vocal tract coordinates
  ; DESC: (vOpen, vFront) in [-1.0 .. +1.0] and outputs predicted & ref curves.
  ; VAR(*State.TVoiceState) : Pointer to initialized voice engine state
  ; VAR(vOpen.d) : Jaw openness [-1.0 = closed .. +1.0 = open]
  ; VAR(vFront.d) : Tongue frontness [-1.0 = back .. +1.0 = front]
  ; VAR(OutCurves.d(2)) : 2D output array receiving predicted curves [Param, Frame]
  ; VAR(OutRef.d(2)) : 2D output array receiving physical reference curves [Param, Frame]
  ; RET.i : #True if evaluation succeeded, #False otherwise
  ; ============================================================================
  Procedure.i PredictTrajectories2D(*State.TVoiceState, vOpen.d, vFront.d, Array OutCurves.d(2), Array OutRef.d(2))
    Protected f.i, p.i, tSec.d, xIn.IQC::TVecIQC, zOut.IQC::TComplex
    If *State = 0 Or *State\IsInitialized = #False : ProcedureReturn #False : EndIf

    Dim OutCurves(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Dim OutRef(#NUM_PARAMS - 1, #NUM_FRAMES - 1)

    For f = 0 To #NUM_FRAMES - 1
      tSec  = (f / (#NUM_FRAMES - 1.0)) * #SYL_DURATION
      xIn\x = (f / (#NUM_FRAMES - 1.0)) * 2.0 - 1.0
      xIn\y = vOpen
      xIn\z = vFront
      For p = 0 To #NUM_PARAMS - 1
        xIn\w = (p / (#NUM_PARAMS - 1.0)) * 2.0 - 1.0
        OutRef(p, f) = _EvalTargetFormantParam(tSec, vOpen, vFront, p)
        IQC::ForwardComplex_4D(@*State\Net, @xIn, @zOut)
        OutCurves(p, f) = zOut\re
      Next
    Next
    ProcedureReturn #True
  EndProcedure

  ; ============================================================================
  ; NAME: SynthesizeVowel2D
  ; DESC: Synthesizes a syllable at arbitrary 2D vocal tract coordinates
  ; DESC: (vOpen, vFront) into a normalized mono Double buffer.
  ; VAR(*State.TVoiceState) : Pointer to initialized voice engine state
  ; VAR(*Cfg.TVoiceConfig) : Pointer to voice pitch and formant shift configuration
  ; VAR(vOpen.d) : Jaw openness [-1.0 = closed .. +1.0 = open]
  ; VAR(vFront.d) : Tongue frontness [-1.0 = back .. +1.0 = front]
  ; VAR(OutBuffer.d(1)) : 1D output array resized and filled with synthesized audio
  ; RET.i : Total number of generated audio samples, or 0 on error
  ; ============================================================================
    Procedure.i SynthesizeVowel2D(*State.TVoiceState, *Cfg.TVoiceConfig, vOpen.d, vFront.d, Array OutBuffer.d(1))
    Protected i.i, fIdx.i, fNext.i, totalSamples.i = Int(#SAMPLE_RATE * #SYL_DURATION)
    Protected tSec.d, pos.d, frac.d, f0.d, env.d, mOpen.d, lipPull.d, nasalSig.d, vowelSig.d
    Protected Dim curves.d(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Protected Dim dummyRef.d(#NUM_PARAMS - 1, #NUM_FRAMES - 1)
    Protected Dim nasalPhase.d(#MAX_HARMONICS)
    Protected fmt.DSP::TFormantParams, nasalFmt.DSP::TFormantParams

    If *State = 0 Or *Cfg = 0 Or *State\IsInitialized = #False Or totalSamples <= 0 : ProcedureReturn 0 : EndIf
    Dim OutBuffer(totalSamples - 1)
    PredictTrajectories2D(*State, vOpen, vFront, curves(), dummyRef())

    fmt\BW1 = 80.0 : fmt\BW2 = 110.0 : fmt\BW3 = 150.0 : fmt\VowelMix = 1.0
    nasalFmt\F1 = 255.0 : nasalFmt\F2 = 255.0 : nasalFmt\F3 = 255.0
    nasalFmt\BW1 = 55.0 : nasalFmt\BW2 = 55.0  : nasalFmt\BW3 = 55.0 : nasalFmt\VowelMix = 0.0

    For i = 0 To totalSamples - 1
      tSec = i / #SAMPLE_RATE : pos = (tSec / #SYL_DURATION) * (#NUM_FRAMES - 1.0)
      fIdx = Int(pos) : frac = pos - fIdx : fNext = fIdx + 1
      If fNext >= #NUM_FRAMES : fNext = #NUM_FRAMES - 1 : EndIf

      mOpen   = 1.0 / (1.0 + Exp(-(tSec - 0.072) * 380.0))
      lipPull = 1.0 / (1.0 + Exp((tSec - 0.085) * 140.0))

      fmt\F1 = (550.0  + 350.0 * (curves(0, fIdx) * (1.0 - frac) + curves(0, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.22 * lipPull)
      fmt\F2 = (1550.0 + 900.0 * (curves(1, fIdx) * (1.0 - frac) + curves(1, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.08 * lipPull)
      fmt\F3 = (2500.0 + 400.0 * (curves(2, fIdx) * (1.0 - frac) + curves(2, fNext) * frac)) * *Cfg\FormantShift * (1.0 - 0.06 * lipPull)

      f0  = *Cfg\BasePitchHz * (1.02 - 0.12 * (tSec / #SYL_DURATION))
      env = (1.0 - Exp(-tSec * 90.0)) * (1.0 - Exp(-(#SYL_DURATION - tSec) * 45.0))

      nasalSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @nasalFmt, nasalPhase(), 8) * 0.35
      vowelSig = DSP::Synth_FormantHarmonics(f0, #SAMPLE_RATE, @fmt, *State\OscPhase(), #MAX_HARMONICS)
      OutBuffer(i) = (nasalSig * (1.0 - mOpen) + vowelSig * mOpen) * env
    Next

    _NormalizeBuffer(OutBuffer(), totalSamples)
    ProcedureReturn totalSamples
  EndProcedure

EndModule


; IDE Options = PureBasic 6.50 (Windows - x64)
; CursorPosition = 312
; FirstLine = 308
; Folding = ----
; EnableXP
; DPIAware
; CPU = 5