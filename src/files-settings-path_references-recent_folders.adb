with Ada.Directories;

with Files.Diagnostics;
with Files.IO.Fs_Primitives;

separate (Files.Settings.Path_References)
function Recent_Folders
  (Settings : Settings_Model;
   Count    : Natural)
   return String_Vectors.Vector
is
   use type Ada.Directories.File_Kind;
   Result : String_Vectors.Vector;
begin
   for Path of Settings.Paths.Recent loop
      exit when Natural (Result.Length) >= Count;
      declare
         Text   : constant String := Ada.Strings.Unbounded.To_String (Path);
         Folder : constant String :=
           (if Files.IO.Fs_Primitives.Entry_Is_Absent (Text) then ""
            elsif Files.IO.Fs_Primitives.Kind (Text) = Ada.Directories.Directory then Text
            else Files.IO.Fs_Primitives.Parent_Directory (Text));
      begin
         if Folder /= ""
           and then not Result.Contains (Ada.Strings.Unbounded.To_Unbounded_String (Folder))
         then
            Result.Append (Ada.Strings.Unbounded.To_Unbounded_String (Folder));
         end if;
      end;
   end loop;
   return Result;
exception
   when Failure : others =>
      --  A path the disk will not say anything about: the ones found so far.
      Files.Diagnostics.Note (Failure, "Files.Settings.Path_References");
      return Result;
end Recent_Folders;
