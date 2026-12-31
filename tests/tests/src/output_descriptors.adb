with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Hostkit.Fs;

--  Count inherited descriptors that point to the printing test's output pipe.
procedure Output_Descriptors is
   Output : Unbounded_String;
   Count  : Natural := 0;

   procedure Inspect (Item : Ada.Directories.Directory_Entry_Type) is
      Target : Unbounded_String;
   begin
      if Hostkit.Fs.Read_Link_Target (Ada.Directories.Full_Name (Item), Target) and then Target = Output then
         Count := Count + 1;
      end if;
   end Inspect;
begin
   if Hostkit.Fs.Read_Link_Target ("/proc/self/fd/1", Output) then
      Ada.Directories.Search ("/proc/self/fd", "*", Process => Inspect'Access);
      Ada.Text_IO.Put_Line (Ada.Strings.Fixed.Trim (Count'Image, Ada.Strings.Left));
      Ada.Command_Line.Set_Exit_Status (3);
   else
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Output_Descriptors;
