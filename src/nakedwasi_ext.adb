------------------------------------------------------------------------------
--  NakedWASI Extensions Body (100% SPARK_Mode => On)                       --
--  License: Apache-2.0                                                     --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

package body NakedWASI_Ext
  with SPARK_Mode => On
is
   procedure Init_Ext
     (S    : in out Ext_State;
      Caps : WASI_Caps;
      Err  : out Errno)
   is
   begin
      S.Caps        := Caps;
      S.Sock_Queued := False;
      S.Sock_Len    := 0;
      for I in File_ID loop
         S.Files (I).Open     := False;
         S.Files (I).Writable := False;
         S.Files (I).Len      := 0;
      end loop;
      Err := ESUCCESS;
   end Init_Ext;

   procedure FS_Open
     (S        : in out Ext_State;
      ID       : File_ID;
      Writable : Boolean;
      Err      : out Errno)
   is
   begin
      if (S.Caps and Cap_FS) = 0 then
         Err := EACCES;
         return;
      end if;
      S.Files (ID).Open     := True;
      S.Files (ID).Writable := Writable;
      S.Files (ID).Len      := 0;
      Err := ESUCCESS;
   end FS_Open;

   procedure FS_Write
     (S    : in out Ext_State;
      ID   : File_ID;
      Data : Byte_Array;
      Err  : out Errno)
   is
   begin
      if (S.Caps and Cap_FS) = 0 then
         Err := EACCES;
         return;
      end if;
      if not S.Files (ID).Open then
         Err := EBADF;
         return;
      end if;
      if not S.Files (ID).Writable then
         Err := EACCES;
         return;
      end if;
      if Data'Length > Max_File_Bytes - S.Files (ID).Len then
         Err := EOVERFLOW;
         return;
      end if;
      for I in 0 .. Data'Length - 1 loop
         S.Files (ID).Data (S.Files (ID).Len + I) := Data (Data'First + I);
      end loop;
      S.Files (ID).Len := S.Files (ID).Len + Data'Length;
      Err := ESUCCESS;
   end FS_Write;

   procedure FS_Read
     (S       : Ext_State;
      ID      : File_ID;
      Out_Buf : out File_Buf;
      Out_Len : out Natural;
      Err     : out Errno)
   is
   begin
      Out_Buf := [others => 0];
      Out_Len := 0;
      if (S.Caps and Cap_FS) = 0 then
         Err := EACCES;
         return;
      end if;
      if not S.Files (ID).Open then
         Err := EBADF;
         return;
      end if;
      Out_Len := S.Files (ID).Len;
      for I in 0 .. Out_Len - 1 loop
         Out_Buf (I) := S.Files (ID).Data (I);
      end loop;
      Err := ESUCCESS;
   end FS_Read;

   procedure Sock_Send
     (S    : in out Ext_State;
      Data : Byte_Array;
      Err  : out Errno)
   is
   begin
      if (S.Caps and Cap_Socket) = 0 then
         Err := EACCES;
         return;
      end if;
      if S.Sock_Queued then
         Err := EOVERFLOW;
         return;
      end if;
      S.Sock_Len := Data'Length;
      for I in 0 .. Data'Length - 1 loop
         S.Sock_Data (I) := Data (Data'First + I);
      end loop;
      S.Sock_Queued := True;
      Err := ESUCCESS;
   end Sock_Send;

   procedure Sock_Recv
     (S       : in out Ext_State;
      Out_Buf : out Sock_Buf;
      Out_Len : out Natural;
      Err     : out Errno)
   is
   begin
      Out_Buf := [others => 0];
      Out_Len := 0;
      if (S.Caps and Cap_Socket) = 0 then
         Err := EACCES;
         return;
      end if;
      if not S.Sock_Queued then
         Err := EBADF;
         return;
      end if;
      Out_Len := S.Sock_Len;
      for I in 0 .. Out_Len - 1 loop
         Out_Buf (I) := S.Sock_Data (I);
      end loop;
      S.Sock_Queued := False;
      S.Sock_Len    := 0;
      Err := ESUCCESS;
   end Sock_Recv;

end NakedWASI_Ext;
