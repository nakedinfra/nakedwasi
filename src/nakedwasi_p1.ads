------------------------------------------------------------------------------
--  NakedWASI Preview 1 — Formally Verifiable Host Adapter                  --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with NakedWASI;  use NakedWASI;

package NakedWASI_P1
  with SPARK_Mode => On
is
   type FD_Entry is record
      Open     : Boolean    := False;
      Kind     : Unsigned_8 := Filetype_Unknown;
      Rights   : Rights_T   := 0;
   end record;

   type FD_Table is array (FD_Index) of FD_Entry;

   type WASI_Context is record
      Initialized : Boolean     := False;
      Exited      : Boolean     := False;
      Exit_Code   : Unsigned_32 := 0;
      Yield_Count : Unsigned_64 := 0;
      Caps        : WASI_Caps   := Cap_None;
      Now_Mono_Ns : Unsigned_64 := 0;
      Now_Real_Ns : Unsigned_64 := 0;
      PRNG_Seed   : Unsigned_64 := 16#9E37_79B9_7F4A_7C15#;
      FDs         : FD_Table    := [others => (others => <>)];
      Stdout_Len  : Natural range 0 .. Max_Log_Bytes := 0;
      Stdout_Data : Log_Buf     := [others => 0];
      Arg_Count   : Natural range 0 .. Max_Args_Count := 0;
      Arg_Buf_Len : Natural range 0 .. Max_Args_Bytes := 0;
      Args_Raw    : Arg_Buf     := [others => 0];
      Env_Count   : Natural range 0 .. Max_Env_Count := 0;
      Env_Buf_Len : Natural range 0 .. Max_Env_Bytes := 0;
      Env_Raw     : Env_Buf     := [others => 0];
   end record;

   function Context_OK (C : WASI_Context) return Boolean is
     (C.Stdout_Len <= Max_Log_Bytes
      and then C.Arg_Count <= Max_Args_Count
      and then C.Arg_Buf_Len <= Max_Args_Bytes
      and then C.Env_Count <= Max_Env_Count
      and then C.Env_Buf_Len <= Max_Env_Bytes
      and then (C.Caps and (not Cap_All)) = 0);

   procedure Init_Context
     (C    : in out WASI_Context;
      Caps : WASI_Caps;
      Err  : out Errno)
   with
     Global => null,
     Post   => Context_OK (C)
               and then (if (Caps and (not Cap_All)) = 0 then
                            Err = ESUCCESS and then C.Initialized and then C.Caps = Caps
                         else
                            Err = EINVAL);

   procedure Set_Args_Raw
     (C     : in out WASI_Context;
      Count : Natural;
      Data  : Byte_Array;
      Err   : out Errno)
   with
     Global => null,
     Pre    => Context_OK (C) and then Data'Length <= Max_Args_Bytes
               and then (if Data'Length > 0 then Data'Last < Natural'Last),
     Post   => Context_OK (C);

   procedure Set_Env_Raw
     (C     : in out WASI_Context;
      Count : Natural;
      Data  : Byte_Array;
      Err   : out Errno)
   with
     Global => null,
     Pre    => Context_OK (C) and then Data'Length <= Max_Env_Bytes
               and then (if Data'Length > 0 then Data'Last < Natural'Last),
     Post   => Context_OK (C);

   --  wasi_snapshot_preview1: args_sizes_get
   procedure Args_Sizes_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Argc_Ptr : Natural;
      Size_Ptr : Natural;
      Err      : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: environ_sizes_get
   procedure Environ_Sizes_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Envc_Ptr : Natural;
      Size_Ptr : Natural;
      Err      : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: fd_write (single validated iovec -> stdout/stderr ring)
   procedure FD_Write
     (C           : in out WASI_Context;
      Mem         : in out Guest_Mem;
      FD          : Unsigned_32;
      Buf_Ptr     : Natural;
      Buf_Len     : Natural;
      Written_Ptr : Natural;
      Err         : out Errno)
   with Global => null, Pre => Context_OK (C), Post => Context_OK (C);

   --  wasi_snapshot_preview1: fd_read (returns 0 bytes EOF for stdin)
   procedure FD_Read
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      FD       : Unsigned_32;
      Read_Ptr : Natural;
      Err      : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: fd_close
   procedure FD_Close
     (C   : in out WASI_Context;
      FD  : Unsigned_32;
      Err : out Errno)
   with Global => null, Pre => Context_OK (C), Post => Context_OK (C);

   --  wasi_snapshot_preview1: fd_fdstat_get (writes 24-byte fdstat struct)
   procedure FD_FDStat_Get
     (C          : WASI_Context;
      Mem        : in out Guest_Mem;
      FD         : Unsigned_32;
      FDStat_Ptr : Natural;
      Err        : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: clock_time_get
   procedure Clock_Time_Get
     (C        : WASI_Context;
      Mem      : in out Guest_Mem;
      Clock_ID : Unsigned_32;
      Time_Ptr : Natural;
      Err      : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: clock_res_get
   procedure Clock_Res_Get
     (C       : WASI_Context;
      Mem     : in out Guest_Mem;
      Clock_ID : Unsigned_32;
      Res_Ptr : Natural;
      Err     : out Errno)
   with Global => null, Pre => Context_OK (C);

   --  wasi_snapshot_preview1: random_get (requires Cap_Random; writes guest mem)
   procedure Random_Get
     (C       : in out WASI_Context;
      Mem     : in out Guest_Mem;
      Buf_Ptr : Natural;
      Buf_Len : Natural;
      Err     : out Errno)
   with Global => null, Pre => Context_OK (C), Post => Context_OK (C);

   --  wasi_snapshot_preview1: proc_exit (terminates & closes all open FDs)
   procedure Proc_Exit
     (C    : in out WASI_Context;
      Code : Unsigned_32)
   with Global => null, Pre => Context_OK (C), Post => Context_OK (C) and then C.Exited;

   --  wasi_snapshot_preview1: sched_yield
   procedure Sched_Yield
     (C   : in out WASI_Context;
      Err : out Errno)
   with Global => null, Pre => Context_OK (C), Post => Context_OK (C);

   --  wasi_snapshot_preview1: poll_oneoff (honestly returns ENOSYS until event loop wired)
   procedure Poll_Oneoff
     (C   : WASI_Context;
      Err : out Errno)
   with Global => null, Pre => Context_OK (C), Post => Err = ENOSYS;

end NakedWASI_P1;
