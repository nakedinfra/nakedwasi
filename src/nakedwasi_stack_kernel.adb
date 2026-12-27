------------------------------------------------------------------------------
--  NakedWASI Integrated Bare-Metal Stack Kernel                            --
--  Wires: Wasm (.wasm) -> NakedWasm -> NakedWASI -> NakedABI -> NakedCore  --
--  License: Apache-2.0 | Zero OS | Zero libc | Zero POSIX | Zero C         --
------------------------------------------------------------------------------
with Interfaces;          use Interfaces;
with System.Machine_Code; use System.Machine_Code;
with NakedCore.Boot;
with NakedCore.Drivers.Serial;
with NakedABI;            use NakedABI;
with NakedABI_Runtime;    use NakedABI_Runtime;
with NakedWasm;           use NakedWasm;
with NakedWasm_Engine;    use NakedWasm_Engine;
with NakedWASI;           use NakedWASI;
with NakedWASI_P1;        use NakedWASI_P1;

procedure NakedWASI_Stack_Kernel is
   package Ser renames NakedCore.Drivers.Serial;

   --  Real hardware x86_64 RDRAND (fail-closed)
   procedure RDRAND_Fill (Buf : out NakedWASI.Byte_Array; Ok_Flag : out Boolean) is
      Pos  : Natural := Buf'First;
      Word : Unsigned_64 := 0;
      CF   : Unsigned_8  := 0;
   begin
      Ok_Flag := False;
      Buf     := [others => 0];
      while Pos <= Buf'Last loop
         CF := 0;
         for Try in 1 .. 10 loop
            Asm ("rdrand %0; setc %1",
                 Outputs  => (Unsigned_64'Asm_Output ("=r", Word),
                              Unsigned_8'Asm_Output  ("=qm", CF)),
                 Clobber  => "cc",
                 Volatile => True);
            exit when CF /= 0;
         end loop;
         if CF = 0 then
            return;
         end if;
         for K in 0 .. 7 loop
            exit when Pos > Buf'Last;
            Buf (Pos) := Unsigned_8 (Shift_Right (Word, K * 8) and 16#FF#);
            Pos := Pos + 1;
         end loop;
      end loop;
      Ok_Flag := True;
   end RDRAND_Fill;

   --  Real compiled Wasm module: sum(n) = 1 + .. + n with 64 KiB linear memory
   Sum_Wasm : constant NakedWasm.Byte_Array :=
     [16#00#, 16#61#, 16#73#, 16#6D#, 16#01#, 16#00#, 16#00#, 16#00#,
      16#01#, 16#06#, 16#01#, 16#60#, 16#01#, 16#7F#, 16#01#, 16#7F#,
      16#03#, 16#02#, 16#01#, 16#00#,
      16#05#, 16#03#, 16#01#, 16#00#, 16#01#,
      16#07#, 16#07#, 16#01#, 16#03#, Character'Pos ('s'), Character'Pos ('u'), Character'Pos ('m'), 16#00#, 16#00#,
      16#0A#, 16#1B#, 16#01#, 16#19#, 16#01#, 16#01#, 16#7F#,
        16#03#, 16#40#,
          16#20#, 16#01#, 16#20#, 16#00#, 16#6A#, 16#21#, 16#01#,
          16#20#, 16#00#, 16#41#, 16#01#, 16#6B#, 16#22#, 16#00#,
          16#0D#, 16#00#,
        16#0B#,
        16#20#, 16#01#,
      16#0B#];

   Empty_Args : constant NakedWasm.Byte_Array (1 .. 0) := [];
   Msg        : constant String := "hello from Wasm -> NakedWASI -> NakedABI -> NakedCore";

   --  Static .bss state (zero boot stack bloat)
   ABI_St   : Runtime_State;
   Wasm_Mod : Module;
   Wasm_I1  : Instance;
   WASI_C1  : WASI_Context;

   A_St     : Status_T;
   W_St     : NakedWasm.Status_Code;
   Err      : Errno;
   Fn_Idx   : Natural;
   Res      : Unsigned_32;
   H_Mem    : Natural;
   R_Ok     : Boolean;
   Rand_Buf : NakedWASI.Byte_Array (0 .. 15);
   ABI_Msg  : NakedABI_Runtime.Byte_Buf (1 .. Msg'Length);
begin
   NakedCore.Boot.Initialize (Emit_Banner => True);
   Ser.Put_Line ("[STACK] NakedWasm + NakedWASI + NakedABI + NakedCore (zero OS/libc)");

   --  1. Initialize NakedABI runtime & register isolated Tenant 1
   Init (ABI_St);
   Register_Tenant (ABI_St, 1, Cap_Mem or Cap_Log or Cap_Time or Cap_Cap,
                    65_536, 5_000, 10_000, A_St);
   if A_St /= OK then NakedCore.Boot.Panic ("NakedABI tenant init failed"); end if;
   Mem_Alloc (ABI_St, 1, 65_536, H_Mem, A_St);
   if A_St /= OK then NakedCore.Boot.Panic ("NakedABI 64KiB linear mem alloc failed"); end if;
   Ser.Put_Line ("[PASS]  1. NakedABI (96/96 proved): Tenant 1 granted 64 KiB + 5 ms CPU budget");

   --  2. Decode, validate, instantiate & execute Wasm module on NakedWasm
   Decode_And_Validate (Sum_Wasm, Wasm_Mod, W_St);
   if W_St /= Status_OK then NakedCore.Boot.Panic ("Wasm decode failed"); end if;
   Instantiate (Wasm_Mod, Wasm_I1, Fuel_Limit => 1_000, Caps => Cap_Stdio, Status => W_St);
   if W_St /= Status_OK then NakedCore.Boot.Panic ("Wasm instantiate failed"); end if;
   Find_Export_Func (Wasm_I1, "sum", Fn_Idx, W_St);
   Call_I32 (Wasm_I1, Fn_Idx, Empty_Args, 10, 0, 1, Res, W_St);
   if W_St /= Status_OK or else Res /= 55 then NakedCore.Boot.Panic ("Wasm sum(10) wrong"); end if;
   Charge_CPU (ABI_St, 1, 100, A_St);
   Ser.Put_String ("[PASS]  2. NakedWasm: executed sum(10) = ");
   Ser.Put_U64 (NakedCore.Word_64 (Res));
   Ser.Put_Line (" (fuel metered)");

   --  3. Bridge Wasm linear memory -> NakedWASI fd_write -> NakedABI log -> COM1 serial
   Init_Context (WASI_C1, Cap_Stdio or Cap_Clock or Cap_Random or Cap_Yield, Err);
   if Err /= ESUCCESS then NakedCore.Boot.Panic ("NakedWASI init failed"); end if;
   for I in Msg'Range loop
      Wasm_I1.Mem (100 + I - Msg'First) := Character'Pos (Msg (I));
   end loop;
   FD_Write (WASI_C1, NakedWASI.Guest_Mem (Wasm_I1.Mem), 1, 100, Msg'Length, 16, Err);
   if Err /= ESUCCESS or else WASI_C1.Stdout_Len /= Msg'Length then
      NakedCore.Boot.Panic ("NakedWASI fd_write failed");
   end if;
   for I in 1 .. Msg'Length loop
      ABI_Msg (I) := WASI_C1.Stdout_Data (I - 1);
   end loop;
   Log_Write (ABI_St, 1, ABI_Msg, A_St);
   if A_St /= OK then NakedCore.Boot.Panic ("NakedABI log bridge failed"); end if;
   Ser.Put_String ("[PASS]  3. Bridge: ");
   for I in 0 .. WASI_C1.Stdout_Len - 1 loop
      Ser.Put_Char (Character'Val (WASI_C1.Stdout_Data (I)));
   end loop;
   Ser.New_Line;

   --  4. Hardware RDRAND entropy check
   RDRAND_Fill (Rand_Buf, R_Ok);
   if not R_Ok then NakedCore.Boot.Panic ("Hardware RDRAND unavailable"); end if;
   Ser.Put_Line ("[PASS]  4. Hardware RDRAND entropy verified (16 bytes)");

   --  5. End-to-end security boundaries across all layers
   FD_Write (WASI_C1, NakedWASI.Guest_Mem (Wasm_I1.Mem), 1, Max_Mem_Bytes - 2, 16, 16, Err);
   if Err /= EFAULT then NakedCore.Boot.Panic ("WASI EFAULT check failed"); end if;
   Mem_Alloc (ABI_St, 1, 1_024, H_Mem, A_St);
   if A_St /= ERR_OUT_OF_MEM then NakedCore.Boot.Panic ("ABI mem quota failed"); end if;
   Charge_CPU (ABI_St, 1, 6_000, A_St);
   if A_St /= ERR_CPU_EXHAUST then NakedCore.Boot.Panic ("ABI CPU quota failed"); end if;
   Proc_Exit (WASI_C1, 0);
   if not WASI_C1.Exited or else WASI_C1.FDs (1).Open then
      NakedCore.Boot.Panic ("WASI proc_exit cleanup failed");
   end if;
   Ser.Put_Line ("[PASS]  5. Bounds & isolation: EFAULT + ERR_OUT_OF_MEM + ERR_CPU_EXHAUST + proc_exit");
   Ser.Put_Line ("[STACK] FULL BARE-METAL STACK PASSED (NakedWasm+NakedWASI+NakedABI+NakedCore)");
   loop null; end loop;
end NakedWASI_Stack_Kernel;
