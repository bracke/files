with Ada.Real_Time;
with GNAT.OS_Lib;
with Hostkit.Fs;
with Hostkit.Regular_Files;
with Files.Diagnostics;
with Files.Jobs.Context;
with Files.Protocol_Names;
with Files.Timing;
with Interfaces;

package body Files.Jobs.Progress is
   use type GNAT.OS_Lib.File_Descriptor;

   Write_Interval : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Milliseconds (200);

   Count_Bytes : constant := 8;

   --  The helper's count. The file stays open for as long as the helper runs,
   --  and each write goes over the last one in one piece.
   type Counter is record
      File    : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
      Refused : Boolean := False;
      Count   : aliased Interfaces.Unsigned_64 := 0;
      Written : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   Helper_Count : Counter;

   procedure Settle is
      use type Interfaces.Unsigned_64;
      Directory : constant String := Files.Jobs.Context.Directory;
   begin
      if Directory = "" or else Helper_Count.Refused or else Helper_Count.Count = 0 then
         return;
      end if;
      if Helper_Count.File = GNAT.OS_Lib.Invalid_FD then
         Helper_Count.File :=
           Hostkit.Regular_Files.Create_New (Hostkit.Fs.Join (Directory, Files.Protocol_Names.Copied_File), 8#600#);
      end if;
      if Helper_Count.File = GNAT.OS_Lib.Invalid_FD then
         Helper_Count.Refused := True;
      else
         GNAT.OS_Lib.Lseek (Helper_Count.File, 0, GNAT.OS_Lib.Seek_Set);
         Helper_Count.Refused :=
           GNAT.OS_Lib.Write (Helper_Count.File, Helper_Count.Count'Address, Count_Bytes) /= Count_Bytes;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Jobs.Progress");
         Helper_Count.Refused := True;
   end Settle;

   procedure Note_Copied (Bytes : Natural) is
      use type Interfaces.Unsigned_64;
      Now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
   begin
      Helper_Count.Count := Helper_Count.Count + Interfaces.Unsigned_64 (Bytes);
      if Files.Timing.Elapsed (Now, Helper_Count.Written, Write_Interval) then
         Helper_Count.Written := Now;
         Settle;
      end if;
   end Note_Copied;

   function Copied (Path : String) return Long_Long_Integer is
      Supported : Boolean;
      Count     : aliased Interfaces.Unsigned_64 := 0;
      File      : constant GNAT.OS_Lib.File_Descriptor :=
        Hostkit.Regular_Files.Open_Read (Path, Follow_Links => False, Supported => Supported);
      pragma Unreferenced (Supported);
      Read      : Integer;
   begin
      if File = GNAT.OS_Lib.Invalid_FD then
         return 0;
      end if;
      Read := GNAT.OS_Lib.Read (File, Count'Address, Count_Bytes);
      GNAT.OS_Lib.Close (File);
      return
        (if Read = Count_Bytes
         then Long_Long_Integer
                (Interfaces.Unsigned_64'Min (Count, Interfaces.Unsigned_64 (Long_Long_Integer'Last)))
         else 0);
   end Copied;

end Files.Jobs.Progress;
