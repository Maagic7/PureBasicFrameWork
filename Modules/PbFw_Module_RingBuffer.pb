; ===========================================================================
;  FILE : PbFw_Module_RingBuffer.pb
;  NAME : Module RingBuffer [RBUF::]
;  DESC : A RingBuffer FrontEnd! Provides a all the Mothodes to
;  DESC : convert every Pointer fo a Memory Block into a RingBuffer
;  DESC : RingBuffer do not allocate it's memory. You have to provide
;  DESC : a Memory Block Pointer!
; ===========================================================================
;
; AUTHOR   :  Stefan Maag
; DATE     :  2026/10/18
; VERSION  :  0.5 untested Developer Version
; COMPILER :  I hope all versions!
; OS       :  all
; ===========================================================================
; ChangeLog:
;{
;}
;{ TODO:
;}
; ===========================================================================

XIncludeFile "PbFw_Module_PX.pb"          ; PX::      Purebasic Extention Module

DeclareModule RBUF
  
  EnableExplicit
  
  Structure _TRBinternal
    *BasePtr.PX::pAny   ; Memory Base Pointer
    *pWrt.PX::pAny      ; Dynamic write cursor position
  EndStructure
  
  Structure TRingBuffer
    _int._TRBinternal   ; Internal use Data! Don't touch it!
    *pBuf.PX::pAny      ; User AnyPointer. Modifiy this Pointer for your purpose
    ByteSize.i          ; Total capacity of the buffer
    
    ItemType.i          ; [#PB_Byte, #PB_WORD, #PB_LONG, ...] 
    ItemByteSize.i      ; Bytesize of the Items -> the Buffer Item Align
    ItemMaxIdx.i        ; The maxium Item Index at current ItemByteSize
    
    IsFull.i            ; #True if the buffer cycled at least once
  EndStructure
  
  ; Public Interface 
  Declare.i Init(*RBUF.TRingBuffer, *pMemory, ByteSize.i, ItemType=#PB_Integer)
  
  ;- Add a Single Value 
  Declare.i AddByte   (*RBUF.TRingBuffer, Value.b)    
  Declare.i AddAscii  (*RBUF.TRingBuffer, Value.a)    
  Declare.i AddChar   (*RBUF.TRingBuffer, Value.c)    
  Declare.i AddUnicode(*RBUF.TRingBuffer, Value.u)    
  Declare.i AddWord   (*RBUF.TRingBuffer, Value.w)    
  Declare.i AddLong   (*RBUF.TRingBuffer, Value.l)    
  Declare.i AddInt    (*RBUF.TRingBuffer, Value.i)    
  Declare.i AddQuad   (*RBUF.TRingBuffer, Value.q)    
  Declare.i AddFloat  (*RBUF.TRingBuffer, Value.f)    
  Declare.i AddDouble (*RBUF.TRingBuffer, Value.d)    

  ;- Multiple Add Values 
  Declare.i MultiAddLong   (*RBUF.TRingBuffer, Array Values.l(1), NoOfItems=#PB_All)
  Declare.i MultiAddInt    (*RBUF.TRingBuffer, Array Values.i(1), NoOfItems=#PB_All)
  Declare.i MultiAddQuad   (*RBUF.TRingBuffer, Array Values.q(1), NoOfItems=#PB_All)
  Declare.i MultiAddFloat  (*RBUF.TRingBuffer, Array Values.f(1), NoOfItems=#PB_All)
  Declare.i MultiAddDouble (*RBUF.TRingBuffer, Array Values.d(1), NoOfItems=#PB_All)

  ;- Multiple Read 
  Declare.i MultiReadLong   (*RBUF.TRingBuffer, Array Values.l(1), NoOfItems, OffsetOfItems=0)
  Declare.i MultiReadInt    (*RBUF.TRingBuffer, Array Values.i(1), NoOfItems, OffsetOfItems=0)
  Declare.i MultiReadQuad   (*RBUF.TRingBuffer, Array Values.q(1), NoOfItems, OffsetOfItems=0)
  Declare.i MultiReadFloat  (*RBUF.TRingBuffer, Array Values.f(1), NoOfItems, OffsetOfItems=0)
  Declare.i MultiReadDouble (*RBUF.TRingBuffer, Array Values.d(1), NoOfItems, OffsetOfItems=0)
  
  ;- Index calculation 
  Declare.i GetIndex(*RBUF.TRingBuffer)
  Declare.i GetNextIndex(*RBUF.TRingBuffer, NoOfItemsNext=1)
  Declare.i GetPrevIndex(*RBUF.TRingBuffer, NoOfItemsPrevious=1)
  

EndDeclareModule

Module RBUF
  
  EnableExplicit
  
  ; Macro to increment the RingBuffers WritePointer caluclating the BufferOverflow
  Macro _IncWritePtr(_RBUF, _Bytes)
    _RBUF\_int\pWrt + _Bytes
    If _RBUF\_int\pWrt >= _RBUF\_int\BasePtr + _RBUF\ByteSize
      _RBUF\_int\pWrt - _RBUF\ByteSize
      _RBUF\IsFull = #True
    EndIf
  EndMacro

  ; Macro to check if we reach BufferOverflow with a ByteOffset relative to WritePointer
  Macro _CheckBufferOverflow(_RBUF, _ByteOffset)
     Bool ((_RBUF\_int\pWrt + _ByteOffset) >= (_RBUF\_int\BasePtr + _RBUF\ByteSize))
  EndMacro
  
  ; Macro to check if we reach BufferUnderflow with a ByteOffset relative to WritePointer
  Macro _CheckBufferUnderflow(_RBUF, _ByteOffset)
     Bool ((_RBUF\_int\pWrt - _ByteOffset) < _RBUF\_int\BasePtr) 
  EndMacro
  
  ; ============================================================================
  ; NAME: Init
  ; DESC: Initializes a TRingBuffer instance on top of an existing memory block.
  ; VAR(*RBUF.TRingBuffer) : Pointer to the RingBuffer instance
  ; VAR(*pMemory) : Pointer to caller-allocated memory block
  ; VAR(NoOfItems.i) : Total capacity in items
  ; VAR(ItemType.i) : PureBasic type constant (#PB_Byte, #PB_Float, #PB_Double, ...)
  ; RET.i : #True on success, #False otherwise
  ; ============================================================================
  Procedure.i Init(*RBUF.TRingBuffer, *pMemory, NoOfItems.i, ItemType.i = #PB_Integer)
    If *RBUF And *pMemory And NoOfItems > 0
      With *RBUF
        \_int\BasePtr = *pMemory
        \_int\pWrt    = *pMemory
        \pBuf         = *pMemory
        \IsFull       = #False
        \ItemType     = ItemType

        Select ItemType
          Case #PB_Byte, #PB_Ascii   : \ItemByteSize = SizeOf(Byte)
          Case #PB_Character         : \ItemByteSize = SizeOf(Character)
          Case #PB_Unicode, #PB_Word : \ItemByteSize = SizeOf(Word)
          Case #PB_Long              : \ItemByteSize = SizeOf(Long)
          Case #PB_Quad              : \ItemByteSize = SizeOf(Quad)
          Case #PB_Float             : \ItemByteSize = SizeOf(Float)
          Case #PB_Double            : \ItemByteSize = SizeOf(Double)
          Default                    : \ItemByteSize = SizeOf(Integer) : \ItemType = #PB_Integer
        EndSelect

        \ByteSize   = \ItemByteSize * NoOfItems
        \ItemMaxIdx = NoOfItems - 1
      EndWith
      ProcedureReturn #True
    EndIf
    ProcedureReturn #False
  EndProcedure
 
  ;- ----------------------------------------------------------------------
  ;- Add a Single Value 
  ;- ----------------------------------------------------------------------
  
  Procedure.i AddByte(*RBUF.TRingBuffer, Value.b)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Byte))
      ProcedureReturn SizeOf(Byte)
    EndIf
    ProcedureReturn 0
  EndProcedure
  
  Procedure.i AddAscii(*RBUF.TRingBuffer, Value.a)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Ascii))
      ProcedureReturn SizeOf(Ascii)
    EndIf  
    ProcedureReturn 0
  EndProcedure
  
  Procedure.i AddChar(*RBUF.TRingBuffer, Value.c)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Character))
      ProcedureReturn SizeOf(Character)
    EndIf  
    ProcedureReturn 0
  EndProcedure
  
  Procedure.i AddUnicode(*RBUF.TRingBuffer, Value.u)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Unicode))
      ProcedureReturn SizeOf(Unicode)
    EndIf  
    ProcedureReturn 0
  EndProcedure
  
  Procedure.i AddWord(*RBUF.TRingBuffer, Value.w)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Word))
      ProcedureReturn SizeOf(Word)
    EndIf  
    ProcedureReturn 0
  EndProcedure

  Procedure.i AddLong(*RBUF.TRingBuffer, Value.l)    
    If *RBUF
      *RBUF\_int\pWrt\l = Value  
      _IncWritePtr(*RBUF, SizeOf(Long))
      ProcedureReturn SizeOf(Long)
    EndIf  
  EndProcedure
  
  Procedure.i AddInt(*RBUF.TRingBuffer, Value.i)    
    If *RBUF
      *RBUF\_int\pWrt\i = Value  
      _IncWritePtr(*RBUF, SizeOf(Integer))             
      ProcedureReturn SizeOf(Integer)
    EndIf  
    ProcedureReturn 0
  EndProcedure
  
  Procedure.i AddQuad(*RBUF.TRingBuffer, Value.q)    
    If *RBUF
      *RBUF\_int\pWrt\q = Value  
      _IncWritePtr(*RBUF, SizeOf(Quad))             
      ProcedureReturn SizeOf(Quad)
    EndIf  
    ProcedureReturn 0
  EndProcedure

  Procedure.i AddFloat(*RBUF.TRingBuffer, Value.f)    
    If *RBUF
      *RBUF\_int\pWrt\f = Value  
      _IncWritePtr(*RBUF, SizeOf(Float))              
      ProcedureReturn SizeOf(Float)
    EndIf  
    ProcedureReturn 0
  EndProcedure

  Procedure.i AddDouble(*RBUF.TRingBuffer, Value.d)    
    If *RBUF
      *RBUF\_int\pWrt\d = Value  
      _IncWritePtr(*RBUF, SizeOf(DoubLe))             
      ProcedureReturn SizeOf(DoubLe)
    EndIf 
    ProcedureReturn 0
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Multiple Add Values 
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: _MultiAdd
  ; DESC: Copies NoOfBytes into the ring buffer with split wrap-around handling.
  ; VAR(*RBUF.TRingBuffer) : Pointer to the RingBuffer instance
  ; VAR(*Source) : Pointer to source memory
  ; VAR(NoOfBytes.i) : Number of bytes to write
  ; RET.i : Number of bytes written
  ; ============================================================================
  Procedure.i _MultiAdd(*RBUF.TRingBuffer, *Source, NoOfBytes.i)
    Protected.i spaceToEnd, part2Bytes
    If NoOfBytes <= 0 : ProcedureReturn 0 : EndIf
    If NoOfBytes > *RBUF\ByteSize
      *Source + (NoOfBytes - *RBUF\ByteSize)
      NoOfBytes = *RBUF\ByteSize
    EndIf

    spaceToEnd = (*RBUF\_int\BasePtr + *RBUF\ByteSize) - *RBUF\_int\pWrt
    If NoOfBytes > spaceToEnd
      part2Bytes = NoOfBytes - spaceToEnd
      CopyMemory(*Source, *RBUF\_int\pWrt, spaceToEnd)
      CopyMemory(*Source + spaceToEnd, *RBUF\_int\BasePtr, part2Bytes)
    Else
      CopyMemory(*Source, *RBUF\_int\pWrt, NoOfBytes)
    EndIf

    _IncWritePtr(*RBUF, NoOfBytes)
    ProcedureReturn NoOfBytes
  EndProcedure
  
  Procedure.i MultiAddLong(*RBUF.TRingBuffer, Array Values.l(1), NoOfItems=#PB_All)
  ; ======================================================================
  ; NAME: MultiAddLong
  ; DESC: Add an Array of Long to the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to add
  ; VAR(NoOfItems): No of Items to add.
  ; RET.i : No of Bytes copied
  ; ======================================================================
           
    If *RBUF And Values()
      Protected Items = ArraySize(Values()) +1 
      
      If (NoOfItems = #PB_All) Or (Items < NoOfItems)
        NoOfItems = Items
      EndIf
      
      Protected.i ItemSize = SizeOf(Long)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesAdd
     
      BytesAdd = _MultiAdd(*RBUF, @Values(0), ByteSize)
      ProcedureReturn BytesAdd / ItemSize
    EndIf
    
    ProcedureReturn 0    
  EndProcedure

  Procedure.i MultiAddInt(*RBUF.TRingBuffer, Array Values.i(1), NoOfItems=#PB_All)
  ; ======================================================================
  ; NAME: MultiAddInt
  ; DESC: Add an Array of Integers to the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to add
  ; VAR(NoOfItems): No of Items to add.
  ; RET.i : No of Bytes copied
  ; ====================================================================== 
    
    If *RBUF And Values()
      Protected Items = ArraySize(Values()) +1 
      
      If (NoOfItems = #PB_All) Or (Items < NoOfItems)
        NoOfItems = Items
      EndIf
      
      Protected.i ItemSize = SizeOf(Integer)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesAdd
     
      BytesAdd = _MultiAdd(*RBUF, @Values(0), ByteSize)
      ProcedureReturn BytesAdd / ItemSize
    EndIf
    
    ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiAddQuad(*RBUF.TRingBuffer, Array Values.q(1), NoOfItems=#PB_All)
  ; ======================================================================
  ; NAME: MultiAddInt
  ; DESC: Add an Array of Quads to the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to add
  ; VAR(NoOfItems): No of Items to add.
  ; RET.i : No of Bytes copied
  ; ======================================================================
       
    If *RBUF And Values()
      Protected Items = ArraySize(Values()) +1
      
      If (NoOfItems = #PB_All) Or (Items < NoOfItems)
        NoOfItems = Items
      EndIf
      
      Protected.i ItemSize = SizeOf(Quad)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesAdd
      
      BytesAdd = _MultiAdd(*RBUF, @Values(0), ByteSize)
      ProcedureReturn BytesAdd / ItemSize
    EndIf
    
    ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiAddFloat(*RBUF.TRingBuffer, Array Values.f(1), NoOfItems=#PB_All)
  ; ======================================================================
  ; NAME: MultiAddFloat
  ; DESC: Add an Array of Single Floats to the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to add
  ; VAR(NoOfItems): No of Items to add.
  ; RET.i : No of Bytes copied
  ; ======================================================================
       
    If *RBUF And Values()
      Protected Items = ArraySize(Values()) +1
      
      If (NoOfItems = #PB_All) Or (Items < NoOfItems)
        NoOfItems = Items + 1
      EndIf
      
      Protected.i ItemSize = SizeOf(Float)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesAdd
      
      BytesAdd = _MultiAdd(*RBUF, @Values(0), ByteSize)
      ProcedureReturn BytesAdd / ItemSize
    EndIf
    
    ProcedureReturn 0    
  EndProcedure

  Procedure.i MultiAddDouble(*RBUF.TRingBuffer, Array Values.d(1), NoOfItems=#PB_All)
  ; ======================================================================
  ; NAME: MultiAddDouble
  ; DESC: Add an Array of Double Floats to the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to add
  ; VAR(NoOfItems): No of Items to add.
  ; RET.i : No of Bytes copied
  ; ======================================================================
       
    If *RBUF And Values()
      Protected Items = ArraySize(Values()) +1
      
      If (NoOfItems = #PB_All) Or (Items < NoOfItems)
        NoOfItems = Items + 1
      EndIf
      
      Protected.i ItemSize = SizeOf(Double)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesAdd
      
      BytesAdd = _MultiAdd(*RBUF, @Values(0), ByteSize)
      ProcedureReturn BytesAdd / ItemSize
    EndIf
    
    ProcedureReturn 0    
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Multiple Read 
  ;- ----------------------------------------------------------------------
  
  ; ============================================================================
  ; NAME: _MultiRead
  ; DESC: Reads NoOfBytes starting ByteOffset behind the current write cursor.
  ; VAR(*RBUF.TRingBuffer) : Pointer to the RingBuffer instance
  ; VAR(*Destination) : Pointer to destination memory
  ; VAR(NoOfBytes.i) : Number of bytes to read
  ; VAR(ByteOffset.i) : Byte distance back from current write cursor
  ; RET.i : Number of bytes read
  ; ============================================================================
  Procedure.i _MultiRead(*RBUF.TRingBuffer, *Destination, NoOfBytes.i, ByteOffset.i)
    Protected *pRead, spaceToEnd.i, part2Bytes.i
    If NoOfBytes <= 0 : ProcedureReturn 0 : EndIf
    If NoOfBytes > *RBUF\ByteSize : NoOfBytes = *RBUF\ByteSize : EndIf

    *pRead = *RBUF\_int\pWrt - ByteOffset
    While *pRead < *RBUF\_int\BasePtr : *pRead + *RBUF\ByteSize : Wend
    While *pRead >= *RBUF\_int\BasePtr + *RBUF\ByteSize : *pRead - *RBUF\ByteSize : Wend

    spaceToEnd = (*RBUF\_int\BasePtr + *RBUF\ByteSize) - *pRead
    If NoOfBytes > spaceToEnd
      part2Bytes = NoOfBytes - spaceToEnd
      CopyMemory(*pRead, *Destination, spaceToEnd)
      CopyMemory(*RBUF\_int\BasePtr, *Destination + spaceToEnd, part2Bytes)
    Else
      CopyMemory(*pRead, *Destination, NoOfBytes)
    EndIf

    ProcedureReturn NoOfBytes
  EndProcedure
  
  Procedure.i MultiReadLong(*RBUF.TRingBuffer, Array Values.l(1), NoOfItems, OffsetOfItems=0)
  ; ======================================================================
  ; NAME: MultiReadLong
  ; DESC: Read an Array of Long from the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to receive the Values from RingBuffer
  ; VAR(NoOfItems): No of Items to read. 
  ; RET.i : No of Bytes read
  ; ======================================================================
        
    If *RBUF And Values() And (NoOfItems > 0)
      Protected Items = ArraySize(Values()) +1 
      
      If Items < NoOfItems
        Dim Values(NoOfItems-1)
      EndIf
      
      Protected.i ItemSize = SizeOf(Long)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesRead
      
      BytesRead = _MultiRead(*RBUF, @Values(0), ByteSize, OffsetOfItems * ItemSize)
      ProcedureReturn BytesRead / ItemSize
    EndIf
    ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiReadInt(*RBUF.TRingBuffer, Array Values.i(1), NoOfItems, OffsetOfItems=0)
  ; ======================================================================
  ; NAME: MultiReadInt
  ; DESC: Read an Array of Integer from the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to receive the Values from RingBuffer
  ; VAR(NoOfItems): No of Items to read. 
  ; RET.i : No of Items read
  ; ======================================================================
    
    If *RBUF And Values() And (NoOfItems > 0)
      Protected Items = ArraySize(Values()) +1 
      
      If Items < NoOfItems
        Dim Values(NoOfItems-1)
      EndIf
      
      Protected.i ItemSize = SizeOf(Integer)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesRead
      
      OffsetOfItems +1    ; because ptrWrite is NextItemToWrite we have to go back 1 Item
      BytesRead = _MultiRead(*RBUF, @Values(0), ByteSize, OffsetOfItems * ItemSize)      
      ProcedureReturn BytesRead / ItemSize
   EndIf
   ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiReadQuad(*RBUF.TRingBuffer, Array Values.q(1), NoOfItems, OffsetOfItems=0)
  ; ======================================================================
  ; NAME: MultiReadQuad
  ; DESC: Read an Array of Quad from the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to receive the Values from RingBuffer
  ; VAR(NoOfItems): No of Items to read. 
  ; RET.i : No of Items read
  ; ======================================================================
    
    If *RBUF And Values() And (NoOfItems > 0)
      Protected Items = ArraySize(Values()) +1 
      
      If Items < NoOfItems
        Dim Values(NoOfItems-1)
      EndIf
      
      Protected.i ItemSize = SizeOf(Quad)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesRead
         
      OffsetOfItems +1    ; because ptrWrite is NextItemToWrite we have to go back 1 Item
      BytesRead = _MultiRead(*RBUF, @Values(0), ByteSize, OffsetOfItems * ItemSize)      
      ProcedureReturn BytesRead / ItemSize
    EndIf
    ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiReadFloat(*RBUF.TRingBuffer, Array Values.f(1), NoOfItems, OffsetOfItems=0)
  ; ======================================================================
  ; NAME: MultiReadFloat
  ; DESC: Read an Array of Single Floats from the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to receive the Values from RingBuffer
  ; VAR(NoOfItems): No of Items to read. 
  ; RET.i : No of Bytes read
  ; ======================================================================
        
    If *RBUF And Values() And (NoOfItems > 0)
      Protected Items = ArraySize(Values()) +1 
      
      If Items < NoOfItems
        Dim Values(NoOfItems-1)
      EndIf
      
      Protected.i ItemSize = SizeOf(Float)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesRead
      
      OffsetOfItems +1    ; because ptrWrite is NextItemToWrite we have to go back 1 Item
      BytesRead = _MultiRead(*RBUF, @Values(0), ByteSize, OffsetOfItems * ItemSize)      
      ProcedureReturn BytesRead / ItemSize
    EndIf
    ProcedureReturn 0    
  EndProcedure
  
  Procedure.i MultiReadDouble(*RBUF.TRingBuffer, Array Values.d(1), NoOfItems, OffsetOfItems=0)
  ; ======================================================================
  ; NAME: MultiReadDouble
  ; DESC: Read an Array of Double Floats from the RingBuffer
  ; VAR(*RBUF.TRingBuffer): Pointer to the RingBuffer instance Data
  ; VAR(Values(): Array of Values to receive the Values from RingBuffer
  ; VAR(NoOfItems): No of Items to read. 
  ; RET.i : No of Bytes read
  ; ======================================================================
            
    If *RBUF And Values() And (NoOfItems > 0)
      Protected Items = ArraySize(Values()) +1 
      
      If Items < NoOfItems
        Dim Values(NoOfItems-1)
      EndIf
      
      Protected.i ItemSize = SizeOf(Double)
      Protected.i ByteSize = ItemSize * NoOfItems
      Protected.i BytesRead
      
      OffsetOfItems +1    ; because ptrWrite is NextItemToWrite we have to go back 1 Item
      BytesRead = _MultiRead(*RBUF, @Values(0), ByteSize, OffsetOfItems * ItemSize)      
      ProcedureReturn BytesRead / ItemSize
    EndIf
    ProcedureReturn 0    
  EndProcedure
  
  ;- ----------------------------------------------------------------------
  ;- Index calculation 
  ;- ----------------------------------------------------------------------

  Procedure.i GetIndex(*RBUF.TRingBuffer)
    Protected res.i = 0
    If *RBUF And *RBUF\ItemByteSize > 0
      res = (*RBUF\_int\pWrt - *RBUF\_int\BasePtr) / *RBUF\ItemByteSize
      If (res * *RBUF\ItemByteSize) <> (*RBUF\_int\pWrt - *RBUF\_int\BasePtr)
        Debug "Warning: " + #PB_Compiler_Module + "::" + #PB_Compiler_Procedure + " WritePointer is not aligned!"
      EndIf
    EndIf
    ProcedureReturn res
  EndProcedure
  
  Procedure.i GetNextIndex(*RBUF.TRingBuffer, NoOfItemsNext=1)
    
    Protected idx = GetIndex(*RBUF) + NoOfItemsNext 
    
    If idx > *RBUF\ItemMaxIdx
      idx = idx - *RBUF\ItemMaxIdx - 1
    EndIf
    
    ProcedureReturn idx
  EndProcedure
  
  Procedure.i GetPrevIndex(*RBUF.TRingBuffer, NoOfItemsPrevious=1)
    
    Protected idx = GetIndex(*RBUF) - NoOfItemsPrevious
    
    If idx < 0 
      idx = idx + *RBUF\ItemMaxIdx +1
    EndIf
    
    ProcedureReturn idx
  EndProcedure

EndModule

; IDE Options = PureBasic 6.30 (Windows - x64)
; CursorPosition = 595
; FirstLine = 564
; Folding = ------
; DPIAware
; CPU = 5