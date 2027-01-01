with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Files.File_Identities;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Hostkit.Fs;
with Hostkit.Metadata_Copy;

package body Files.File_System.Picture_Turning is

   use Ada.Streams;
   use Ada.Strings.Unbounded;

   Failed_Key      : constant String := "error.rotate.failed";
   Unsupported_Key : constant String := "error.rotate.unsupported";

   --  The largest file that is read to be turned.
   Max_Picture_Bytes : constant := 512 * 1024 * 1024;

   type Bytes_Access is access Stream_Element_Array;
   procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Bytes_Access);

   --  The whole file at Path, which has Size bytes; null when it does not
   --  hold that many.
   function Read_Whole (Path : String; Size : Ada.Directories.File_Size) return Bytes_Access is
      File : Stream_IO.File_Type;
      Data : Bytes_Access := new Stream_Element_Array (1 .. Stream_Element_Offset (Size));
      Last : Stream_Element_Offset := 0;
   begin
      Hostkit.Fs.Open_Stream (File, Stream_IO.In_File, Path);
      while Last < Data'Last and then not Stream_IO.End_Of_File (File) loop
         Stream_IO.Read (File, Data (Last + 1 .. Data'Last), Last);
      end loop;
      Stream_IO.Close (File);
      if Last < Data'Last then
         Free (Data);
      end if;
      return Data;
   exception
      when others =>
         if Stream_IO.Is_Open (File) then
            Stream_IO.Close (File);
         end if;
         Free (Data);
         raise;
   end Read_Whole;

   --  Give Temporary all Target has beside its bytes and its time of change,
   --  and put it in Target's place.
   function Take_Place (Temporary, Target : String) return Boolean is
      Metadata : Hostkit.Metadata_Copy.Snapshot := Hostkit.Metadata_Copy.Capture (Target);
      Times    : Hostkit.Metadata_Copy.Entry_Times;
   begin
      if not Hostkit.Metadata_Copy.Is_Available (Metadata)
        or else not Hostkit.Metadata_Copy.Capture_Times (Temporary, Times)
      then
         return False;
      end if;
      Hostkit.Metadata_Copy.Set_Times (Metadata, Times);
      return Hostkit.Metadata_Copy.Apply (Metadata, Temporary, Preserve_Ownership => True)
        and then Files.IO.Durable_Writes.Published (Files.IO.Durable_Writes.Publish (Temporary, Target));
   end Take_Place;

   function Turn_Picture
     (Path     : String;
      Turns    : Files.Images.Turning.Quarter_Turns;
      Expected : String;
      Identity : out UString)
      return Mutation_Result
   is
      Target    : constant String := Files.IO.Fs_Primitives.Real_Name (Path);
      Data      : Bytes_Access;
      Turned    : Boolean := False;
      Temporary : UString;
      Written   : UString;

      procedure Write (Stream : not null access Root_Stream_Type'Class) is
         procedure Put (Bytes : Stream_Element_Array) is
         begin
            Stream.Write (Bytes);
         end Put;
      begin
         Turned := Files.Images.Turning.Turn (Data.all, Turns, Put'Access);
      end Write;

      --  Nothing was changed: what was written beside the picture goes.
      function Refused (Key : String) return Mutation_Result is
      begin
         Free (Data);
         if Length (Temporary) > 0 then
            Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Written));
         end if;
         return (Success => False, Error_Key => To_Unbounded_String (Key));
      end Refused;
   begin
      Identity := Null_Unbounded_String;
      if Target = ""
        or else not Hostkit.Fs.Is_Owner_Writable (Target)
        or else (Expected /= "" and then Files.File_Identities.Token (Path) /= Expected)
      then
         return Refused (Failed_Key);
      elsif Files.IO.Fs_Primitives.Size (Target) not in 1 .. Max_Picture_Bytes then
         return Refused (Unsupported_Key);
      end if;
      declare
         Before : constant String := Files.File_Identities.Revision (Target);
      begin
         Data := Read_Whole (Target, Files.IO.Fs_Primitives.Size (Target));
         if Before = "" or else Data = null then
            return Refused (Failed_Key);
         end if;
         Files.IO.Durable_Writes.Write_Private_Temporary (Target, Write'Access, Temporary, Written);
         if not Turned then
            return Refused (Unsupported_Key);
         elsif Files.File_Identities.Revision (Target) /= Before
           or else not Take_Place (To_String (Temporary), Target)
         then
            --  Changed by someone else meanwhile, or it may not be replaced.
            return Refused (Failed_Key);
         end if;
      end;
      Free (Data);
      Identity := To_Unbounded_String (Files.File_Identities.Token (Path));
      return (Success => True, others => <>);
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System.Picture_Turning");
         return Refused (Failed_Key);
   end Turn_Picture;

end Files.File_System.Picture_Turning;
