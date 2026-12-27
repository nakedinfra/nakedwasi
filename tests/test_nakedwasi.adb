------------------------------------------------------------------------------
--  test_nakedwasi — WASI Preview 1 Capability, Bounds & Lifecycle Tests    --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
with Ada.Text_IO;  use Ada.Text_IO;
with Interfaces;   use Interfaces;
with NakedWASI;    use NakedWASI;
with NakedWASI_P1; use NakedWASI_P1;

procedure Test_NakedWASI is
   C1, C2 : WASI_Context;
   M1     : Guest_Mem := [others => 0];
   Err    : Errno;
   Hi     : constant String := "hello WASI";
   Arg_B  : constant Byte_Array (0 .. 4) :=
     [Character'Pos ('a'), Character'Pos ('p'), Character'Pos ('p'), 0, Character'Pos ('x')];
   Env_B  : constant Byte_Array (0 .. 4) :=
     [Character'Pos ('K'), Character'Pos ('='), Character'Pos ('V'), 0, 0];
begin
   --  1. Capability-gated init + invalid cap reject
   Init_Context (C1, 16#8000#, Err);
   pragma Assert (Err = EINVAL);
   Init_Context (C1, Cap_Stdio or Cap_Clock or Cap_Random or Cap_Args or Cap_Env or Cap_Yield, Err);
   pragma Assert (Err = ESUCCESS);
   Init_Context (C2, Cap_Stdio, Err); -- no clock, no random, no args
   pragma Assert (Err = ESUCCESS);
   Put_Line ("[PASS] Capability-scoped WASI context init + forged cap reject");

   --  2. args_sizes_get & environ_sizes_get
   Set_Args_Raw (C1, 2, Arg_B, Err);
   pragma Assert (Err = ESUCCESS);
   Set_Env_Raw (C1, 1, Env_B, Err);
   pragma Assert (Err = ESUCCESS);
   Args_Sizes_Get (C1, M1, 0, 4, Err);
   pragma Assert (Err = ESUCCESS and then M1 (0) = 2 and then M1 (4) = 5);
   Args_Sizes_Get (C2, M1, 0, 4, Err);
   pragma Assert (Err = EACCES); -- C2 lacks Cap_Args
   Environ_Sizes_Get (C1, M1, 8, 12, Err);
   pragma Assert (Err = ESUCCESS and then M1 (8) = 1 and then M1 (12) = 5);
   Put_Line ("[PASS] args_sizes_get / environ_sizes_get + capability denial");

   --  3. fd_write, fd_read (EOF), fd_fdstat_get, fd_close, EBADF, EFAULT
   for I in Hi'Range loop
      M1 (100 + I - Hi'First) := Character'Pos (Hi (I));
   end loop;
   FD_Write (C1, M1, 1, 100, Hi'Length, 16, Err);
   pragma Assert (Err = ESUCCESS and then C1.Stdout_Len = Hi'Length and then M1 (16) = Hi'Length);
   FD_Write (C1, M1, 1, Max_Mem_Bytes - 2, 10, 16, Err);
   pragma Assert (Err = EFAULT); -- out of bounds guest buffer
   FD_Write (C1, M1, 9, 100, 1, 16, Err);
   pragma Assert (Err = EBADF);
   FD_Read (C1, M1, 0, 20, Err);
   pragma Assert (Err = ESUCCESS and then M1 (20) = 0);
   FD_FDStat_Get (C1, M1, 1, 200, Err);
   pragma Assert (Err = ESUCCESS and then M1 (200) = Filetype_Character_Device);
   FD_Close (C1, 2, Err);
   pragma Assert (Err = ESUCCESS);
   FD_Write (C1, M1, 2, 100, 1, 16, Err);
   pragma Assert (Err = EBADF); -- closed FD
   Put_Line ("[PASS] fd_write / fd_read / fd_fdstat_get / fd_close + EFAULT/EBADF");

   --  4. Clocks & Random (capability-gated)
   C1.Now_Mono_Ns := 123_456;
   Clock_Time_Get (C1, M1, Clock_Monotonic, 32, Err);
   pragma Assert (Err = ESUCCESS);
   Clock_Time_Get (C2, M1, Clock_Monotonic, 32, Err);
   pragma Assert (Err = EACCES);
   Clock_Res_Get (C1, M1, Clock_Realtime, 40, Err);
   pragma Assert (Err = ESUCCESS);
   Random_Get (C1, M1, 300, 16, Err);
   pragma Assert (Err = ESUCCESS);
   Random_Get (C2, M1, 300, 16, Err);
   pragma Assert (Err = EACCES);
   Put_Line ("[PASS] clock_time_get / clock_res_get / random_get + auth gating");

   --  5. sched_yield, poll_oneoff (explicit ENOSYS), proc_exit cleanup
   Sched_Yield (C1, Err);
   pragma Assert (Err = ESUCCESS and then C1.Yield_Count = 1);
   Poll_Oneoff (C1, Err);
   pragma Assert (Err = ENOSYS);
   Proc_Exit (C1, 0);
   pragma Assert (C1.Exited and then not C1.FDs (1).Open);
   FD_Write (C1, M1, 1, 100, 1, 16, Err);
   pragma Assert (Err = EPERM);
   Put_Line ("[PASS] sched_yield / poll_oneoff (ENOSYS) / proc_exit cleanup");

   Put_Line ("ALL NAKEDWASI TESTS PASSED");
end Test_NakedWASI;
