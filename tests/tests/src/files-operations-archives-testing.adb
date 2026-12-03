with Ada.Environment_Variables;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Files.Diagnostics;
with Files.Name_Parts;
with Files.Jobs.Context;

package body Files.Operations.Archives.Testing is

   --  The During_Archive_Work hook Pause_Archive_Until_Cancelled installs:
   --  the archive it holds, the file it writes, and whether it held yet.
   Held_Archive  : Ada.Strings.Unbounded.Unbounded_String;
   Held_Point    : Archive_Point := Archives.Working;
   Pause_Reached : Ada.Strings.Unbounded.Unbounded_String;
   Paused        : Boolean := False with Atomic;

   procedure Hold_Archive (Archive : String; Point : Archive_Point) is
      use type Ada.Real_Time.Time;
      Deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds (60);
      File     : Ada.Text_IO.File_Type;
   begin
      --  Every poll of every archive asks; only the named one, once, holds.
      if Paused or else Point /= Held_Point
        or else Files.Name_Parts.Leaf_Of (Archive) /= Ada.Strings.Unbounded.To_String (Held_Archive)
      then
         return;
      end if;
      Paused := True;
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Ada.Strings.Unbounded.To_String (Pause_Reached));
      Ada.Text_IO.Put (File, "held");
      Ada.Text_IO.Close (File);
      while not Files.Jobs.Context.Cancelled and then Ada.Real_Time.Clock < Deadline loop
         delay 0.01;
      end loop;
   exception
      when Failure : others =>
         Files.Diagnostics.Note (Failure, "Files.Operations.Archives.Testing");
   end Hold_Archive;

   procedure Pause_Archive_Until_Cancelled (Archive : String; Point : Hold_Point; Reached : String) is
   begin
      Held_Archive := Ada.Strings.Unbounded.To_Unbounded_String (Archive);
      Held_Point := Archive_Point'Val (Hold_Point'Pos (Point));
      Pause_Reached := Ada.Strings.Unbounded.To_Unbounded_String (Reached);
      Paused := False;
      During_Archive_Work := Hold_Archive'Access;
   end Pause_Archive_Until_Cancelled;

   procedure Stop_Pausing_Archive is
   begin
      During_Archive_Work := null;
   end Stop_Pausing_Archive;

   procedure Install_From_Environment is
      Reached : constant String := Ada.Environment_Variables.Value ("FILES_TEST_ARCHIVE_PAUSE", "");
      Archive : constant String := Ada.Environment_Variables.Value ("FILES_TEST_ARCHIVE_PAUSE_AT", "");
      Point   : constant String := Ada.Environment_Variables.Value ("FILES_TEST_ARCHIVE_PAUSE_POINT", "Working");
   begin
      if Reached /= "" and then Archive /= "" then
         Pause_Archive_Until_Cancelled (Archive, Hold_Point'Value (Point), Reached);
      end if;
   end Install_From_Environment;

end Files.Operations.Archives.Testing;
