; ============================================================================
; Module_OpenCL.pb - Kompaktes GPU-Modul für PureBasic (x64, ohne .lib-Abhängigkeit)
; ============================================================================
DeclareModule OpenCL
  #CL_SUCCESS              = 0
  #CL_DEVICE_TYPE_GPU      = (1 << 2)
  #CL_DEVICE_NAME          = $102B
  #CL_MEM_READ_WRITE       = (1 << 0)
  #CL_MEM_WRITE_ONLY       = (1 << 1)
  #CL_MEM_READ_ONLY        = (1 << 2)
  #CL_MEM_COPY_HOST_PTR    = (1 << 5)
  #CL_TRUE                 = 1
  #CL_FALSE                = 0
  #CL_PROGRAM_BUILD_LOG    = $1183

  PrototypeC.l clGetPlatformIDs(num_entries.l, *platforms, *num_platforms)
  PrototypeC.l clGetDeviceIDs(*platform, device_type.q, num_entries.l, *devices, *num_devices)
  PrototypeC.l clGetDeviceInfo(*device, param_name.l, param_value_size.i, *param_value, *param_value_size_ret)
  PrototypeC.i clCreateContext(*properties, num_devices.l, *devices, *pfn_notify, *user_data, *errcode_ret)
  PrototypeC.i clCreateCommandQueue(*context, *device, properties.q, *errcode_ret)
  PrototypeC.i clCreateProgramWithSource(*context, count.l, *strings, *lengths, *errcode_ret)
  PrototypeC.l clBuildProgram(*program, num_devices.l, *device_list, options.p-ascii, *pfn_notify, *user_data)
  PrototypeC.l clGetProgramBuildInfo(*program, *device, param_name.l, param_value_size.i, *param_value, *param_value_size_ret)
  PrototypeC.i clCreateKernel(*program, kernel_name.p-ascii, *errcode_ret)
  PrototypeC.i clCreateBuffer(*context, flags.q, size.i, *host_ptr, *errcode_ret)
  PrototypeC.l clSetKernelArg(*kernel, arg_index.l, arg_size.i, *arg_value)
  PrototypeC.l clEnqueueNDRangeKernel(*command_queue, *kernel, work_dim.l, *global_work_offset, *global_work_size, *local_work_size, num_events.l, *event_list, *event)
  PrototypeC.l clEnqueueReadBuffer(*command_queue, *buffer, blocking_read.l, offset.i, size.i, *ptr, num_events.l, *event_list, *event)
  PrototypeC.l clEnqueueWriteBuffer(*command_queue, *buffer, blocking_write.l, offset.i, size.i, *ptr, num_events.l, *event_list, *event)
  PrototypeC.l clFinish(*command_queue)
  PrototypeC.l clReleaseMemObject(*memobj)

  Global GetPlatformIDs.clGetPlatformIDs
  Global GetDeviceIDs.clGetDeviceIDs
  Global GetDeviceInfo.clGetDeviceInfo
  Global CreateContext.clCreateContext
  Global CreateCommandQueue.clCreateCommandQueue
  Global CreateProgramWithSource.clCreateProgramWithSource
  Global BuildProgram.clBuildProgram
  Global GetProgramBuildInfo.clGetProgramBuildInfo
  Global CreateKernel.clCreateKernel
  Global CreateBuffer.clCreateBuffer
  Global SetKernelArg.clSetKernelArg
  Global EnqueueNDRangeKernel.clEnqueueNDRangeKernel
  Global EnqueueReadBuffer.clEnqueueReadBuffer
  Global EnqueueWriteBuffer.clEnqueueWriteBuffer
  Global Finish.clFinish
  Global ReleaseMemObject.clReleaseMemObject

  Declare.i Init()
  Declare.s GetDeviceName(*device)
  Declare.s GetBuildLog(*program, *device)
EndDeclareModule

Module OpenCL
  Global libID.i

  Procedure.i Init()
    libID = OpenLibrary(#PB_Any, "OpenCL.dll")
    If libID = 0 : ProcedureReturn #False : EndIf

    GetPlatformIDs          = GetFunction(libID, "clGetPlatformIDs")
    GetDeviceIDs            = GetFunction(libID, "clGetDeviceIDs")
    GetDeviceInfo           = GetFunction(libID, "clGetDeviceInfo")
    CreateContext           = GetFunction(libID, "clCreateContext")
    CreateCommandQueue      = GetFunction(libID, "clCreateCommandQueue")
    CreateProgramWithSource = GetFunction(libID, "clCreateProgramWithSource")
    BuildProgram            = GetFunction(libID, "clBuildProgram")
    GetProgramBuildInfo     = GetFunction(libID, "clGetProgramBuildInfo")
    CreateKernel            = GetFunction(libID, "clCreateKernel")
    CreateBuffer            = GetFunction(libID, "clCreateBuffer")
    SetKernelArg            = GetFunction(libID, "clSetKernelArg")
    EnqueueNDRangeKernel    = GetFunction(libID, "clEnqueueNDRangeKernel")
    EnqueueReadBuffer       = GetFunction(libID, "clEnqueueReadBuffer")
    EnqueueWriteBuffer      = GetFunction(libID, "clEnqueueWriteBuffer")
    Finish                  = GetFunction(libID, "clFinish")
    ReleaseMemObject        = GetFunction(libID, "clReleaseMemObject")

    If GetPlatformIDs And CreateContext And CreateKernel
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure

  Procedure.s GetDeviceName(*device)
    Protected *buf = AllocateMemory(256)
    GetDeviceInfo(*device, #CL_DEVICE_NAME, 256, *buf, #Null)
    Protected name.s = PeekS(*buf, -1, #PB_Ascii)
    FreeMemory(*buf)
    ProcedureReturn Trim(name)
  EndProcedure

  Procedure.s GetBuildLog(*program, *device)
    Protected logSize.i
    GetProgramBuildInfo(*program, *device, #CL_PROGRAM_BUILD_LOG, 0, #Null, @logSize)
    If logSize > 1
      Protected *buf = AllocateMemory(logSize)
      GetProgramBuildInfo(*program, *device, #CL_PROGRAM_BUILD_LOG, logSize, *buf, #Null)
      Protected res.s = PeekS(*buf, logSize, #PB_Ascii)
      FreeMemory(*buf)
      ProcedureReturn res
    EndIf
    ProcedureReturn ""
  EndProcedure
EndModule

; ============================================================================
; Selbsttest bei direkter Ausführung (F5)
; ============================================================================
CompilerIf #PB_Compiler_IsMainFile
  EnableExplicit

  If Not OpenCL::Init()
    Debug "Fehler: OpenCL.dll konnte nicht geladen werden!"
    End
  EndIf

  Define platform.i, device.i, err.l
  OpenCL::GetPlatformIDs(1, @platform, #Null)
  If OpenCL::GetDeviceIDs(platform, OpenCL::#CL_DEVICE_TYPE_GPU, 1, @device, #Null) <> OpenCL::#CL_SUCCESS
    Debug "Keine OpenCL-fähige GPU gefunden!"
    End
  EndIf

  Debug "Erkannte GPU: " + OpenCL::GetDeviceName(device)

  Define context.i = OpenCL::CreateContext(#Null, 1, @device, #Null, #Null, @err)
  Define queue.i   = OpenCL::CreateCommandQueue(context, device, 0, @err)

  ; Kleiner Drift-Testkernel (berechnet Re & Im für N Kanäle parallel)
  Define KernelSrc.s = ""
  KernelSrc + "__kernel void TestIQDrift(" + #LF$
  KernelSrc + "    __global const float* f0," + #LF$
  KernelSrc + "    __global const float* fd," + #LF$
  KernelSrc + "    __global const float* wRe," + #LF$
  KernelSrc + "    __global const float* wIm," + #LF$
  KernelSrc + "    __global float* outRe," + #LF$
  KernelSrc + "    __global float* outIm," + #LF$
  KernelSrc + "    const float x)" + #LF$
  KernelSrc + "{" + #LF$
  KernelSrc + "    int j = get_global_id(0);" + #LF$
  KernelSrc + "    float alpha = (f0[j] + fd[j] * x) * x;" + #LF$
  KernelSrc + "    float s;" + #LF$
  KernelSrc + "    float c = sincos(alpha, &s);" + #LF$
  KernelSrc + "    outRe[j] = wRe[j] * c - wIm[j] * s;" + #LF$
  KernelSrc + "    outIm[j] = wRe[j] * s + wIm[j] * c;" + #LF$
  KernelSrc + "}" + #LF$

  Define *srcAscii = Ascii(KernelSrc)
  Define program.i = OpenCL::CreateProgramWithSource(context, 1, @*srcAscii, #Null, @err)
  FreeMemory(*srcAscii)

  If OpenCL::BuildProgram(program, 1, @device, "", #Null, #Null) <> OpenCL::#CL_SUCCESS
    Debug "Kernel-Compilerfehler:"
    Debug OpenCL::GetBuildLog(program, device)
    End
  EndIf

  Define kernel.i = OpenCL::CreateKernel(program, "TestIQDrift", @err)

  ; Testdaten im SoA-Layout anlegen
  Define N.i = 8
  Dim f0.f(N - 1)    : Dim fd.f(N - 1)
  Dim wRe.f(N - 1)   : Dim wIm.f(N - 1)
  Dim resRe.f(N - 1) : Dim resIm.f(N - 1)

  Define i.i
  For i = 0 To N - 1
    f0(i)  = (i + 1) * 1.0
    fd(i)  = 0.25
    wRe(i) = 1.0
    wIm(i) = 0.5
  Next

  ; GPU-Puffer erstellen & Daten kopieren
  Define bytes.i  = N * SizeOf(Float)
  Define bufF0.i  = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_READ_ONLY | OpenCL::#CL_MEM_COPY_HOST_PTR, bytes, @f0(0), @err)
  Define bufFd.i  = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_READ_ONLY | OpenCL::#CL_MEM_COPY_HOST_PTR, bytes, @fd(0), @err)
  Define bufWRe.i = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_READ_ONLY | OpenCL::#CL_MEM_COPY_HOST_PTR, bytes, @wRe(0), @err)
  Define bufWIm.i = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_READ_ONLY | OpenCL::#CL_MEM_COPY_HOST_PTR, bytes, @wIm(0), @err)
  Define bufORe.i = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_WRITE_ONLY, bytes, #Null, @err)
  Define bufOIm.i = OpenCL::CreateBuffer(context, OpenCL::#CL_MEM_WRITE_ONLY, bytes, #Null, @err)

  Define xVal.f = 0.5
  OpenCL::SetKernelArg(kernel, 0, SizeOf(Integer), @bufF0)
  OpenCL::SetKernelArg(kernel, 1, SizeOf(Integer), @bufFd)
  OpenCL::SetKernelArg(kernel, 2, SizeOf(Integer), @bufWRe)
  OpenCL::SetKernelArg(kernel, 3, SizeOf(Integer), @bufWIm)
  OpenCL::SetKernelArg(kernel, 4, SizeOf(Integer), @bufORe)
  OpenCL::SetKernelArg(kernel, 5, SizeOf(Integer), @bufOIm)
  OpenCL::SetKernelArg(kernel, 6, SizeOf(Float),   @xVal)

  ; Kernel für alle N Kanäle parallel auf der GPU starten
  OpenCL::EnqueueNDRangeKernel(queue, kernel, 1, #Null, @N, #Null, 0, #Null, #Null)

  ; Ergebnisse aus dem GPU-Speicher auslesen
  OpenCL::EnqueueReadBuffer(queue, bufORe, OpenCL::#CL_TRUE, 0, bytes, @resRe(0), 0, #Null, #Null)
  OpenCL::EnqueueReadBuffer(queue, bufOIm, OpenCL::#CL_TRUE, 0, bytes, @resIm(0), 0, #Null, #Null)

  For i = 0 To N - 1
    Debug "Kanal " + Str(i) + " -> Re: " + StrF(resRe(i), 4) + " | Im: " + StrF(resIm(i), 4)
  Next
CompilerEndIf

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 1
; Folding = --
; EnableXP
; DPIAware