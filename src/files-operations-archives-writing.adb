with Files.Diagnostics;
with Ada.IO_Exceptions;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Files.IO.Fs_Primitives;
with Files.Types;

package body Files.Operations.Archives.Writing is
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Zlib.Status_Code;

   package Archive_Name_Sets renames Files.Types.String_Sets;
   type Text_Array_Access is access Zlib.Text_Array;
   procedure Free_Text_Array is new Ada.Unchecked_Deallocation
     (Zlib.Text_Array, Text_Array_Access);

   --  A relative, '/'-separated name with no empty, "." or ".." component
   --  (Zlib.Safe_Entry_Path, the rule an extraction reads a name by) that
   --  Portable_Entry_Name accepts.
   function Safe_Archive_Name (Name : String) return Boolean is
     (Portable_Entry_Name (Name) and then Zlib.Safe_Entry_Path (Name));

   procedure ZIP_Files
     (Input_Paths : Zlib.Text_Array;
      Output_Path : String;
      Entry_Names : Zlib.Text_Array;
      Status : out Zlib.Status_Code)
   is
      File_Paths, File_Names, Directory_Names : Files.Types.String_Vectors.Vector;
      Names_Seen : Archive_Name_Sets.Set;
      Paths, Names, Directories : Text_Array_Access := null;

      procedure Free is
      begin
         Free_Text_Array (Paths);
         Free_Text_Array (Names);
         Free_Text_Array (Directories);
      end Free;

      --  A failed write leaves nothing behind for the caller to publish.
      procedure Remove_Partial_Output is
      begin
         --  Only an output that is gone for sure is skipped: one a refused
         --  lookup cannot see is still tried, and a failed delete is noted.
         if not Files.IO.Fs_Primitives.Entry_Is_Absent (Output_Path) then
            Files.IO.Fs_Primitives.Delete_File (Output_Path);
         end if;
      exception
         when Failed : Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
            Files.Diagnostics.Note (Failed, "Files.Operations.Archives.Writing");
      end Remove_Partial_Output;
   begin
      Status := Zlib.Unsupported_Method;
      if Input_Paths'Length = 0 or else Input_Paths'Length /= Entry_Names'Length
        or else Input_Paths'Length > 65_535
      then
         return;
      end if;
      for I in 0 .. Input_Paths'Length - 1 loop
         declare
            Path : constant String := To_String (Input_Paths (Input_Paths'First + I));
            Name : constant String := To_String (Entry_Names (Entry_Names'First + I));
         begin
            if not Safe_Archive_Name (Name) or else Name'Length >= 65_535 then
               return;
            end if;
            if Names_Seen.Contains (Name) then
               return;
            end if;
            Names_Seen.Insert (Name);
            Status := Zlib.Input_File_Error;
            if Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory then
               Directory_Names.Append (To_Unbounded_String (Name));
            else
               File_Paths.Append (To_Unbounded_String (Path));
               File_Names.Append (To_Unbounded_String (Name));
            end if;
         end;
      end loop;

      --  Zlib writes the files' members, then each directory as a
      --  zero-length member named with a trailing "/".
      Paths := new Zlib.Text_Array (1 .. Natural (File_Paths.Length));
      Names := new Zlib.Text_Array (1 .. Natural (File_Paths.Length));
      Directories := new Zlib.Text_Array (1 .. Natural (Directory_Names.Length));
      for I in Paths.all'Range loop
         Paths.all (I) := File_Paths (I);
         Names.all (I) := File_Names (I);
      end loop;
      for I in Directories.all'Range loop
         Directories.all (I) := Directory_Names (I);
      end loop;
      Zlib.ZIP_Files (Paths.all, Output_Path, Names.all, Directories.all, Status => Status);
      Free;
      if Status /= Zlib.Ok then
         Remove_Partial_Output;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Operations.Archives.Writing");
         Free;
         Remove_Partial_Output;
   end ZIP_Files;
end Files.Operations.Archives.Writing;
