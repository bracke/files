with Files.Diagnostics;
with Ada.IO_Exceptions;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Files.IO.Fs_Primitives;
with Files.Operations.Archives.Tars;

package body Files.Operations.Archives.Writing is
   use Ada.Strings.Unbounded;
   use type Ada.Directories.File_Kind;
   use type Zlib.Status_Code;

   type Text_Array_Access is access Zlib.Text_Array;
   procedure Free_Text_Array is new Ada.Unchecked_Deallocation
     (Zlib.Text_Array, Text_Array_Access);

   --  The most entries, and one past the longest name, a ZIP can hold.
   Max_Zip_Entries : constant := 65_535;

   --  A relative, '/'-separated name with no empty, "." or ".." component
   --  (Zlib.Safe_Entry_Path, the rule an extraction reads a name by) that
   --  Portable_Entry_Name accepts.
   function Safe_Archive_Name (Name : String) return Boolean is
     (Portable_Entry_Name (Name) and then Zlib.Safe_Entry_Path (Name));

   --  A new array holding Texts, in order.
   function Text_Array_Of (Texts : Files.Types.String_Vectors.Vector) return Text_Array_Access is
      Result : constant Text_Array_Access := new Zlib.Text_Array (1 .. Natural (Texts.Length));
   begin
      for I in Result.all'Range loop
         Result.all (I) := Texts (I);
      end loop;
      return Result;
   end Text_Array_Of;

   procedure Write
     (Format      : Archive_Format;
      Input_Paths : Files.Types.String_Vectors.Vector;
      Entry_Names : Files.Types.String_Vectors.Vector;
      Output_Path : String;
      Status      : out Zlib.Status_Code;
      Password    : String := "")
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
      if Input_Paths.Is_Empty or else Natural (Input_Paths.Length) /= Natural (Entry_Names.Length)
        or else (Format = Zip_Archive and then Natural (Input_Paths.Length) > Max_Zip_Entries)
      then
         return;
      end if;
      for I in Input_Paths.First_Index .. Input_Paths.Last_Index loop
         declare
            Path : constant String := To_String (Input_Paths (I));
            Name : constant String := To_String (Entry_Names (I));
         begin
            if not Safe_Archive_Name (Name)
              or else (Format = Zip_Archive and then Name'Length >= Max_Zip_Entries)
              or else Names_Seen.Contains (Name)
            then
               return;
            end if;
            Names_Seen.Insert (Name);
            Status := Zlib.Input_File_Error;
            --  A ZIP stores each directory as a zero-length member named
            --  with a trailing "/", after the files' members; the other
            --  writers read the directories among their inputs themselves.
            if Format = Zip_Archive and then Files.IO.Fs_Primitives.Kind (Path) = Ada.Directories.Directory then
               Directory_Names.Append (To_Unbounded_String (Name));
            else
               File_Paths.Append (To_Unbounded_String (Path));
               File_Names.Append (To_Unbounded_String (Name));
            end if;
         end;
      end loop;

      Paths := Text_Array_Of (File_Paths);
      Names := Text_Array_Of (File_Names);
      case Format is
         when Zip_Archive =>
            Directories := Text_Array_Of (Directory_Names);
            if Password = "" then
               Zlib.ZIP_Files (Paths.all, Output_Path, Names.all, Directories.all, Status => Status);
            else
               Zlib.ZIP_Files
                 (Paths.all, Output_Path, Names.all, Status,
                  Methods         => [1 .. Paths.all'Length => Zlib.ZIP_Deflate],
                  Directory_Names => Directories.all,
                  Password        => Password);
            end if;
         when Seven_Zip_Archive =>
            if Password = "" then
               Zlib.Seven_Zip_Deflate_Files (Paths.all, Output_Path, Names.all, Status => Status);
            else
               Zlib.Seven_Zip_LZMA2_Encrypted_Files (Paths.all, Output_Path, Names.all, Password, Status);
               if Zlib."=" (Status, Zlib.Ok) then
                  Zlib.Encrypt_Seven_Zip_File_Header (Output_Path, Password, Status);
               end if;
            end if;
         when Tar_Format =>
            Files.Operations.Archives.Tars.Write (Format, File_Paths, File_Names, Output_Path, Status);
      end case;
      Free;
      if Status /= Zlib.Ok then
         Remove_Partial_Output;
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Operations.Archives.Writing");
         if Status = Zlib.Ok then
            Status := Zlib.Input_File_Error;
         end if;
         Free;
         Remove_Partial_Output;
   end Write;
end Files.Operations.Archives.Writing;
