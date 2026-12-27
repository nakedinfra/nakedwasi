------------------------------------------------------------------------------
--  NakedWASI Extensions — Bounded Virtual Filesystem & Sockets Adapters    --
--  License: Apache-2.0 | 100% SPARK_Mode => On                             --
------------------------------------------------------------------------------
pragma SPARK_Mode (On);

with Interfaces; use Interfaces;
with NakedWASI;  use NakedWASI;

package NakedWASI_Ext
  with SPARK_Mode => On
is
   Cap_FS     : constant WASI_Caps := 16#0040#;
   Cap_Socket : constant WASI_Caps := 16#0080#;

   Max_Files      : constant := 4;
   Max_File_Bytes : constant := 1_024;
   Max_Sock_Bytes : constant := 1_514;

   subtype File_ID is Natural range 0 .. Max_Files - 1;
   subtype File_Buf is Byte_Array (0 .. Max_File_Bytes - 1);
   subtype Sock_Buf is Byte_Array (0 .. Max_Sock_Bytes - 1);

   type File_Slot is record
      Open     : Boolean := False;
      Writable : Boolean := False;
      Len      : Natural range 0 .. Max_File_Bytes := 0;
      Data     : File_Buf := [others => 0];
   end record;

   type File_Table is array (File_ID) of File_Slot;

   type Ext_State is record
      Caps        : WASI_Caps := Cap_None;
      Files       : File_Table := [others => (others => <>)];
      Sock_Queued : Boolean := False;
      Sock_Len    : Natural range 0 .. Max_Sock_Bytes := 0;
      Sock_Data   : Sock_Buf := [others => 0];
   end record;

   procedure Init_Ext
     (S    : in out Ext_State;
      Caps : WASI_Caps;
      Err  : out Errno)
   with Global => null;

   procedure FS_Open
     (S        : in out Ext_State;
      ID       : File_ID;
      Writable : Boolean;
      Err      : out Errno)
   with Global => null;

   procedure FS_Write
     (S    : in out Ext_State;
      ID   : File_ID;
      Data : Byte_Array;
      Err  : out Errno)
   with
     Global => null,
     Pre    => Data'Length <= Max_File_Bytes
               and then (if Data'Length > 0 then Data'Last < Natural'Last);

   procedure FS_Read
     (S       : Ext_State;
      ID      : File_ID;
      Out_Buf : out File_Buf;
      Out_Len : out Natural;
      Err     : out Errno)
   with Global => null;

   procedure Sock_Send
     (S    : in out Ext_State;
      Data : Byte_Array;
      Err  : out Errno)
   with
     Global => null,
     Pre    => Data'Length <= Max_Sock_Bytes
               and then (if Data'Length > 0 then Data'Last < Natural'Last);

   procedure Sock_Recv
     (S       : in out Ext_State;
      Out_Buf : out Sock_Buf;
      Out_Len : out Natural;
      Err     : out Errno)
   with Global => null;

end NakedWASI_Ext;
