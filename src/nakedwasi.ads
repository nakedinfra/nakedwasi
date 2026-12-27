------------------------------------------------------------------------------
--  NakedWASI — Capability-Based WASI Preview 1 Adapter for NakedInfra      --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
--                                                                          --
--  Translates standard wasi_snapshot_preview1 calls into NakedWasm,        --
--  NakedABI, and NakedCore services. Zero POSIX, zero libc, zero host OS.  --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;

package NakedWASI
  with Pure, SPARK_Mode => On
is
   --  Standard WASI Preview 1 errno values
   subtype Errno is Unsigned_16;

   ESUCCESS  : constant Errno := 0;
   EACCES    : constant Errno := 2;
   EBADF     : constant Errno := 8;
   EFAULT    : constant Errno := 21;
   EINVAL    : constant Errno := 28;
   ENOSYS    : constant Errno := 52;
   EOVERFLOW : constant Errno := 61;
   EPERM     : constant Errno := 63;

   --  Standard WASI Preview 1 clock IDs
   Clock_Realtime  : constant Unsigned_32 := 0;
   Clock_Monotonic : constant Unsigned_32 := 1;

   --  Standard WASI Preview 1 filetypes
   Filetype_Unknown          : constant Unsigned_8 := 0;
   Filetype_Character_Device : constant Unsigned_8 := 2;
   Filetype_Directory        : constant Unsigned_8 := 3;
   Filetype_Regular_File     : constant Unsigned_8 := 4;

   --  Standard WASI Preview 1 rights (subset)
   subtype Rights_T is Unsigned_64;
   Right_FD_Read      : constant Rights_T := 16#0002#;
   Right_FD_Write     : constant Rights_T := 16#0040#;
   Right_FD_FDStat    : constant Rights_T := 16#0008#;

   --  Explicit NakedWASI capability bitmask (no ambient authority)
   subtype WASI_Caps is Unsigned_64;
   Cap_None   : constant WASI_Caps := 16#0000#;
   Cap_Stdio  : constant WASI_Caps := 16#0001#;
   Cap_Clock  : constant WASI_Caps := 16#0002#;
   Cap_Random : constant WASI_Caps := 16#0004#;
   Cap_Args   : constant WASI_Caps := 16#0008#;
   Cap_Env    : constant WASI_Caps := 16#0010#;
   Cap_Yield  : constant WASI_Caps := 16#0020#;
   Cap_All    : constant WASI_Caps := 16#003F#;

   --  Bounded per-instance limits
   Max_FDs        : constant := 8;
   Max_Mem_Bytes  : constant := 65_536;
   Max_IO_Bytes   : constant := 4_096;
   Max_Log_Bytes  : constant := 2_048;
   Max_Args_Count : constant := 8;
   Max_Args_Bytes : constant := 256;
   Max_Env_Count  : constant := 8;
   Max_Env_Bytes  : constant := 256;

   subtype FD_Index is Natural range 0 .. Max_FDs - 1;
   type Byte_Array is array (Natural range <>) of Unsigned_8;
   subtype Guest_Mem is Byte_Array (0 .. Max_Mem_Bytes - 1);
   subtype Log_Buf   is Byte_Array (0 .. Max_Log_Bytes - 1);
   subtype Arg_Buf   is Byte_Array (0 .. Max_Args_Bytes - 1);
   subtype Env_Buf   is Byte_Array (0 .. Max_Env_Bytes - 1);

end NakedWASI;
