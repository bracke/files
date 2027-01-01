with Ada.Containers.Vectors;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.File_Types;
with Files.Name_Parts;
with Files.Operations.Archives.Tars;
with Interfaces;
with Zlib;

package body Files.Operations.Archives.Listing is
   use Ada.Strings.Fixed;
   use Ada.Strings.Unbounded;
   use type Interfaces.Unsigned_64;
   use type Zlib.Status_Code;

   --  How long a tar is read for its names.
   Longest_Read : constant Duration := 10.0;
   --  More are not listed.
   Most_Lines   : constant := 20_000;
   --  The widest size, "1000 kB", and the space after it.
   Size_Cells   : constant := 7;
   --  Deeper folders are shown no further in.
   Deepest      : constant := 20;

   --  A size in whole units, which reads the same in every language: "980 B",
   --  "12 kB", "3 GB".
   function Short_Size (Bytes : Long_Long_Integer) return String is
      --  What stands before the "B" for each thousandfold.
      Prefixes : constant String := "kMGT";
      Left     : Long_Long_Integer := Long_Long_Integer'Max (Bytes, 0);
      Unit     : Natural := 0;
   begin
      while Left >= 1_000 and then Unit < Prefixes'Last loop
         --  Rounded, but never to nothing.
         Left := (Left + 500) / 1_000;
         Unit := Unit + 1;
      end loop;
      return
        Ada.Strings.Fixed.Trim (Left'Image, Ada.Strings.Both) & " " & Prefixes (Integer'Max (1, Unit) .. Unit) & "B";
   end Short_Size;

   function Catalogue (Path : String; Status : out Zlib.Status_Code) return Zlib.Archive_Entry_Array is
      Name      : constant String := Files.Name_Parts.Leaf_Of (Path);
      Extension : constant String := Files.File_Types.Normalized_Extension_Of (Name);
   begin
      if Files.Operations.Archives.Tars.Is_Compressed_Or_Tar (Name) then
         return Files.Operations.Archives.Tars.List (Path, Status, For_Time => Longest_Read);
      elsif Extension = "rar" then
         return Zlib.List_Rar_File_Entries (Path, Status);
      elsif Extension = "iso" then
         return Zlib.List_Iso_File_Entries (Path, Status);
      elsif Extension = "cpio" then
         return Zlib.List_Cpio_File_Entries (Path, Status);
      end if;
      return Zlib.List_Archive_File_Entries (Path, "", Status);
   end Catalogue;

   type Listed_Entry is record
      Name : Unbounded_String;
      Size : Long_Long_Integer := 0;
   end record;

   function "<" (Left, Right : Listed_Entry) return Boolean is (Left.Name < Right.Name);

   package Entry_Vectors is new Ada.Containers.Vectors (Positive, Listed_Entry);
   package Sorting is new Entry_Vectors.Generic_Sorting;
   package Name_Sorting is new Files.Types.String_Vectors.Generic_Sorting;

   --  A name as one line: what would end it, or steer a terminal, left out.
   function One_Line (Name : String) return String is
      Result : String := Name;
   begin
      for C of Result loop
         if C in ASCII.NUL .. ASCII.US | ASCII.DEL then
            C := '?';
         end if;
      end loop;
      return Result;
   end One_Line;

   function Read (Path : String) return Files.File_System.Readable_Text.Text_Read is
      Status : Zlib.Status_Code;
      Result : Files.File_System.Readable_Text.Text_Read;
      Found  : Entry_Vectors.Vector;

      --  The entry added last, whose folders stand there already.
      Last   : Unbounded_String;

      --  Add a line, as far in as its folder is deep.
      procedure Add_Line (Size, Name : String; Depth : Natural) is
      begin
         Result.Lines.Append
           (To_Unbounded_String
              (Ada.Strings.Fixed.Tail (Size, Size_Cells) & "  " & Natural'Min (Depth, Deepest) * "  " & Name));
      end Add_Line;

      --  Add an entry below its folders, each of which is named once, whether
      --  the archive has an entry for it or not.
      procedure Add (Item : Listed_Entry) is
         Name   : constant String := To_String (Item.Name);
         Before : constant String := To_String (Last);
         --  Where the part of the path begins that is looked at, and whether
         --  all before it is the last entry's too.
         First  : Positive := Name'First;
         Depth  : Natural := 0;
         Shared : Boolean := True;
      begin
         for Index in Name'Range loop
            Shared := Shared and then Index <= Before'Last and then Before (Index) = Name (Index);
            if Name (Index) = '/' then
               if not Shared then
                  Add_Line ("", Name (First .. Index), Depth);
               end if;
               First := Index + 1;
               Depth := Depth + 1;
            end if;
         end loop;
         if First <= Name'Last then
            Add_Line (Short_Size (Item.Size), Name (First .. Name'Last), Depth);
         end if;
         Last := Item.Name;
      end Add;
   begin
      declare
         Entries : constant Zlib.Archive_Entry_Array := Catalogue (Path, Status);
      begin
         if Status not in Zlib.Ok | Zlib.Cancelled then
            Files.Diagnostics.Trace ("Files.Operations.Archives.Listing", "list_status=" & Status'Image);
            return Result;
         end if;
         for Item of Entries loop
            declare
               Stored : constant String := Zlib.Entry_Path_Name (To_String (Item.Name));
               Folder : constant Boolean :=
                 Item.Is_Directory or else (Stored /= "" and then Stored (Stored'Last) = '/');
               Name   : constant String := One_Line (Stored);
            begin
               --  The names a package keeps for its own use are no files.
               if Ada.Strings.Fixed.Index (To_String (Item.Metadata), "ar.record=1") = 0 and then Name /= "" then
                  Found.Append
                    (Listed_Entry'
                       (Name => To_Unbounded_String
                          (if Folder and then Name (Name'Last) /= '/' then Name & "/" else Name),
                        Size => Long_Long_Integer
                          (Interfaces.Unsigned_64'Min
                             (Item.Uncompressed_Size, Interfaces.Unsigned_64 (Long_Long_Integer'Last)))));
               end if;
            end;
         end loop;
      end;
      Sorting.Sort (Found);
      Result.Entries := Natural (Found.Length);
      Result.Truncated := Status = Zlib.Cancelled;
      for Item of Found loop
         if Result.Lines.Length >= Most_Lines then
            Result.Truncated := True;
            exit;
         end if;
         Add (Item);
      end loop;
      return Result;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Operations.Archives.Listing");
         return (others => <>);
   end Read;

   function Names_In (Path : String) return Entry_Names is
      Status : Zlib.Status_Code;
      Found  : Files.Types.String_Sets.Set;
      Result : Entry_Names;
   begin
      declare
         Entries : constant Zlib.Archive_Entry_Array := Catalogue (Path, Status);
      begin
         if Status not in Zlib.Ok | Zlib.Cancelled then
            return Result;
         end if;
         for Item of Entries loop
            declare
               Stored : constant String := Zlib.Entry_Path_Name (To_String (Item.Name));
               Folder : constant Boolean :=
                 Item.Is_Directory or else (Stored /= "" and then Stored (Stored'Last) = '/');
               Name   : constant String :=
                 (if Folder and then Stored /= "" and then Stored (Stored'Last) /= '/' then Stored & "/" else Stored);
            begin
               --  Only what an extraction takes too.
               if Zlib.Safe_Entry_Path (if Folder and then Name /= "" then Name (Name'First .. Name'Last - 1) else Name)
               then
                  Found.Include (Name);
                  for Index in Name'First .. Name'Last - 1 loop
                     if Name (Index) = '/' then
                        Found.Include (Name (Name'First .. Index));
                     end if;
                  end loop;
               end if;
            end;
         end loop;
      end;
      Result.Read := True;
      for Name of Found loop
         Result.Names.Append (To_Unbounded_String (Name));
      end loop;
      Name_Sorting.Sort (Result.Names);
      return Result;
   exception
      when Error : others =>
         Files.Diagnostics.Note (Error, "Files.Operations.Archives.Listing");
         return (others => <>);
   end Names_In;

end Files.Operations.Archives.Listing;
