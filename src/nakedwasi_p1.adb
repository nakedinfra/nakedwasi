------------------------------------------------------------------------------
--  NakedWASI Preview 1 Body — Pure SPARK Adapter (zero POSIX / zero libc)  --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

package body NakedWASI_P1
  with SPARK_Mode => On
is
   procedure Write_LE32
     (Mem : in out Guest_Mem;
      Ptr : Natural;
      Val : Unsigned_32;
      OK  : out Boolean)
   with Global => null
   is
   begin
      if Ptr > Max_Mem_Bytes - 4 then
         OK := False;
         return;
      end if;
      Mem (Ptr)     := Unsigned_8 (Val and 16#FF#);
      Mem (Ptr + 1) := Unsigned_8 (Shift_Right (Val, 8) and 16#FF#);
      Mem (Ptr + 2) := Unsigned_8 (Shift_Right (Val, 16) and 16#FF#);
      Mem (Ptr + 3) := Unsigned_8 (Shift_Right (Val, 24) and 16#FF#);
      OK := True;
   end Write_LE32;

   procedure Write_LE64
     (Mem : in out Guest_Mem;
      Ptr : Natural;
      Val : Unsigned_64;
      OK  : out Boolean)
   with Global => null
   is
   begin
      if Ptr > Max_Mem_Bytes - 8 then
         OK := False;
         return;
      end if;
      for I in 0 .. 7 loop
         Mem (Ptr + I) := Unsigned_8 (Shift_Right (Val, I * 8) and 16#FF#);
      end loop;
      OK := True;
   end Write_LE64;

   procedure Init_Context
     (C    : in out WASI_Context;
      Caps : WASI_Caps;
      Err  : out Errno)
   is
   begin
      if (Caps and (not Cap_All)) /= 0 then
         C.Caps := Cap_None;
         Err    := EINVAL;
         return;
      end if;
      C.Initialized := True;
      C.Exited      := False;
      C.Exit_Code   := 0;
      C.Yield_Count := 0;
      C.Caps        := Caps;
      C.Stdout_Len  := 0;
      C.Arg_Count   := 0;
      C.Arg_Buf_Len := 0;
      C.Env_Count   := 0;
      C.Env_Buf_Len := 0;
      for I in FD_Index loop
         C.FDs (I) := (Open => False, Kind => Filetype_Unknown, Rights => 0);
      end loop;
      if (Caps and Cap_Stdio) /= 0 then
         C.FDs (0) := (Open => True, Kind => Filetype_Character_Device, Rights => Right_FD_Read or Right_FD_FDStat);
         C.FDs (1) := (Open => True, Kind => Filetype_Character_Device, Rights => Right_FD_Write or Right_FD_FDStat);
         C.FDs (2) := (Open => True, Kind => Filetype_Character_Device, Rights => Right_FD_Write or Right_FD_FDStat);
      end if;
      Err := ESUCCESS;
   end Init_Context;

   procedure Set_Args_Raw
     (C     : in out WASI_Context;
      Count : Natural;
      Data  : Byte_Array;
      Err   : out Errno)
   is
   begin
      if not C.Initialized then
         Err := EINVAL;
         return;
      end if;
      if Count > Max_Args_Count or else Data'Length > Max_Args_Bytes then
         Err := EOVERFLOW;
         return;
      end if;
      C.Arg_Count   := Count;
      C.Arg_Buf_Len := Data'Length;
      for I in 0 .. Data'Length - 1 loop
         C.Args_Raw (I) := Data (Data'First + I);
      end loop;
      Err := ESUCCESS;
   end Set_Args_Raw;

   procedure Set_Env_Raw
     (C     : in out WASI_Context;
      Count : Natural;
      Data  : Byte_Array;
      Err   : out Errno)
   is
   begin
      if not C.Initialized then
         Err := EINVAL;
         return;
      end if;
      if Count > Max_Env_Count or else Data'Length > Max_Env_Bytes then
         Err := EOVERFLOW;
         return;
      end if;
      C.Env_Count   := Count;
      C.Env_Buf_Len := Data'Length;
      for I in 0 .. Data'Length - 1 loop
         C.Env_Raw (I) := Data (Data'First + I);
      end loop;
      Err := ESUCCESS;
   end Set_Env_Raw;

   procedure Args_Sizes_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Argc_Ptr : Natural;
      Size_Ptr : Natural;
      Err      : out Errno)
   is
      OK1, OK2 : Boolean;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Args) = 0 then
         Err := EACCES;
         return;
      end if;
      Write_LE32 (Mem, Argc_Ptr, Unsigned_32 (C.Arg_Count), OK1);
      Write_LE32 (Mem, Size_Ptr, Unsigned_32 (C.Arg_Buf_Len), OK2);
      Err := (if OK1 and then OK2 then ESUCCESS else EFAULT);
   end Args_Sizes_Get;

   procedure Environ_Sizes_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Envc_Ptr : Natural;
      Size_Ptr : Natural;
      Err      : out Errno)
   is
      OK1, OK2 : Boolean;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Env) = 0 then
         Err := EACCES;
         return;
      end if;
      Write_LE32 (Mem, Envc_Ptr, Unsigned_32 (C.Env_Count), OK1);
      Write_LE32 (Mem, Size_Ptr, Unsigned_32 (C.Env_Buf_Len), OK2);
      Err := (if OK1 and then OK2 then ESUCCESS else EFAULT);
   end Environ_Sizes_Get;

   procedure FD_Write
     (C           : in out WASI_Context;
      Mem         : in out Guest_Mem;
      FD          : Unsigned_32;
      Buf_Ptr     : Natural;
      Buf_Len     : Natural;
      Written_Ptr : Natural;
      Err         : out Errno)
   is
      OK  : Boolean;
      Idx : FD_Index;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if FD >= Unsigned_32 (Max_FDs) then
         Err := EBADF;
         return;
      end if;
      Idx := FD_Index (FD);
      if not C.FDs (Idx).Open then
         Err := EBADF;
         return;
      end if;
      if (C.FDs (Idx).Rights and Right_FD_Write) = 0 then
         Err := EACCES;
         return;
      end if;
      if Buf_Len > Max_IO_Bytes or else Buf_Ptr > Max_Mem_Bytes - Buf_Len then
         Err := EFAULT;
         return;
      end if;
      if Buf_Len > Max_Log_Bytes - C.Stdout_Len then
         Err := EOVERFLOW;
         return;
      end if;
      for I in 0 .. Buf_Len - 1 loop
         C.Stdout_Data (C.Stdout_Len + I) := Mem (Buf_Ptr + I);
      end loop;
      C.Stdout_Len := C.Stdout_Len + Buf_Len;
      Write_LE32 (Mem, Written_Ptr, Unsigned_32 (Buf_Len), OK);
      Err := (if OK then ESUCCESS else EFAULT);
   end FD_Write;

   procedure FD_Read
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      FD       : Unsigned_32;
      Read_Ptr : Natural;
      Err      : out Errno)
   is
      OK  : Boolean;
      Idx : FD_Index;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if FD >= Unsigned_32 (Max_FDs) then
         Err := EBADF;
         return;
      end if;
      Idx := FD_Index (FD);
      if not C.FDs (Idx).Open then
         Err := EBADF;
         return;
      end if;
      if (C.FDs (Idx).Rights and Right_FD_Read) = 0 then
         Err := EACCES;
         return;
      end if;
      Write_LE32 (Mem, Read_Ptr, 0, OK); -- EOF
      Err := (if OK then ESUCCESS else EFAULT);
   end FD_Read;

   procedure FD_Close
     (C   : in out WASI_Context;
      FD  : Unsigned_32;
      Err : out Errno)
   is
      Idx : FD_Index;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if FD >= Unsigned_32 (Max_FDs) then
         Err := EBADF;
         return;
      end if;
      Idx := FD_Index (FD);
      if not C.FDs (Idx).Open then
         Err := EBADF;
         return;
      end if;
      C.FDs (Idx) := (Open => False, Kind => Filetype_Unknown, Rights => 0);
      Err := ESUCCESS;
   end FD_Close;

   procedure FD_FDStat_Get
     (C          : WASI_Context;
      Mem        : in out Guest_Mem;
      FD         : Unsigned_32;
      FDStat_Ptr : Natural;
      Err        : out Errno)
   is
      OK  : Boolean;
      Idx : FD_Index;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if FD >= Unsigned_32 (Max_FDs) then
         Err := EBADF;
         return;
      end if;
      Idx := FD_Index (FD);
      if not C.FDs (Idx).Open then
         Err := EBADF;
         return;
      end if;
      if (C.FDs (Idx).Rights and Right_FD_FDStat) = 0 then
         Err := EACCES;
         return;
      end if;
      if FDStat_Ptr > Max_Mem_Bytes - 24 then
         Err := EFAULT;
         return;
      end if;
      for I in 0 .. 23 loop
         Mem (FDStat_Ptr + I) := 0;
      end loop;
      Mem (FDStat_Ptr) := C.FDs (Idx).Kind;
      Write_LE64 (Mem, FDStat_Ptr + 8, C.FDs (Idx).Rights, OK);
      Err := (if OK then ESUCCESS else EFAULT);
   end FD_FDStat_Get;

   procedure Clock_Time_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Clock_ID : Unsigned_32;
      Time_Ptr : Natural;
      Err      : out Errno)
   is
      OK  : Boolean;
      Val : Unsigned_64;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Clock) = 0 then
         Err := EACCES;
         return;
      end if;
      if Clock_ID = Clock_Realtime then
         Val := C.Now_Real_Ns;
      elsif Clock_ID = Clock_Monotonic then
         Val := C.Now_Mono_Ns;
      else
         Err := EINVAL;
         return;
      end if;
      Write_LE64 (Mem, Time_Ptr, Val, OK);
      Err := (if OK then ESUCCESS else EFAULT);
   end Clock_Time_Get;

   procedure Clock_Res_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Clock_ID : Unsigned_32;
      Res_Ptr  : Natural;
      Err      : out Errno)
   is
      OK : Boolean;
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Clock) = 0 then
         Err := EACCES;
         return;
      end if;
      if Clock_ID /= Clock_Realtime and then Clock_ID /= Clock_Monotonic then
         Err := EINVAL;
         return;
      end if;
      Write_LE64 (Mem, Res_Ptr, 1_000, OK); -- 1 microsecond resolution
      Err := (if OK then ESUCCESS else EFAULT);
   end Clock_Res_Get;

   procedure Random_Get
     (C       : in out WASI_Context;
      Mem     : in out Guest_Mem;
      Buf_Ptr : Natural;
      Buf_Len : Natural;
      Err     : out Errno)
   is
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Random) = 0 then
         Err := EACCES;
         return;
      end if;
      if Buf_Len > Max_IO_Bytes or else Buf_Ptr > Max_Mem_Bytes - Buf_Len then
         Err := EFAULT;
         return;
      end if;
      --  Note: host/QEMU integration replaces PRNG_Seed stream with NakedCore RDRAND/RNDR.
      for I in 0 .. Buf_Len - 1 loop
         C.PRNG_Seed := C.PRNG_Seed xor Shift_Left (C.PRNG_Seed, 13);
         C.PRNG_Seed := C.PRNG_Seed xor Shift_Right (C.PRNG_Seed, 7);
         C.PRNG_Seed := C.PRNG_Seed xor Shift_Left (C.PRNG_Seed, 17);
         Mem (Buf_Ptr + I) := Unsigned_8 (C.PRNG_Seed and 16#FF#);
      end loop;
      Err := ESUCCESS;
   end Random_Get;

   procedure Proc_Exit
     (C    : in out WASI_Context;
      Code : Unsigned_32)
   is
   begin
      C.Exited    := True;
      C.Exit_Code := Code;
      for I in FD_Index loop
         C.FDs (I) := (Open => False, Kind => Filetype_Unknown, Rights => 0);
      end loop;
   end Proc_Exit;

   procedure Sched_Yield
     (C   : in out WASI_Context;
      Err : out Errno)
   is
   begin
      if not C.Initialized or else C.Exited then
         Err := EPERM;
         return;
      end if;
      if (C.Caps and Cap_Yield) = 0 then
         Err := EACCES;
         return;
      end if;
      if C.Yield_Count < Unsigned_64'Last then
         C.Yield_Count := C.Yield_Count + 1;
      end if;
      Err := ESUCCESS;
   end Sched_Yield;

   procedure Poll_Oneoff
     (C   : WASI_Context;
      Err : out Errno)
   is
      pragma Unreferenced (C);
   begin
      Err := ENOSYS;
   end Poll_Oneoff;

end NakedWASI_P1;
