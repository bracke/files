with Ada.Streams;
with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.File_System.Thumbnails;
with Files.File_Types;
with Files.IO.Durable_Writes;
with Files.IO.Fs_Primitives;
with Files.IO.Private_Directories;
with Files.Text_Basics;
with Files.Text_Encoding;
with Hostkit.Fs;
with Interfaces;

package body Files.File_System.Zip_Packages is
   use Ada.Strings.Fixed;
   use Ada.Strings.Unbounded;
   use type Zlib.Status_Code;

   function Volume (Path : String) return Zlib.Text_Array is ([1 => To_Unbounded_String (Path)]);

   function Opened (Path : String) return Zip_Package is
      Status  : Zlib.Status_Code;
      Entries : constant Zlib.Archive_Entry_Array := Zlib.List_ZIP_File_Entries (Volume (Path), Status);
   begin
      if Status /= Zlib.Ok then
         return (Count => 0, Path => To_Unbounded_String (Path), Readable => False, Entries => [1 .. 0 => <>]);
      end if;
      return
        (Count    => Entries'Length,
         Path     => To_Unbounded_String (Path),
         Readable => True,
         Entries  => Entries);
   end Opened;

   function Workplace (Path : String) return String is
      Folder : constant String :=
        Files.File_System.Thumbnails.Default_Thumbnail_Cache_Directory (Files.IO.Fs_Primitives.Parent_Text (Path));
   begin
      Files.IO.Fs_Primitives.Create_Path (Files.IO.Fs_Primitives.Parent_Directory (Folder));
      Files.IO.Private_Directories.Ensure (Folder);
      return Folder;
   end Workplace;

   function Holds (Item : Zip_Package; Name : String; Max_Bytes : Positive) return Boolean is
     (for some Each of Item.Entries =>
        To_String (Each.Name) = Name and then Each.Uncompressed_Size in 1 .. Interfaces.Unsigned_64 (Max_Bytes));

   procedure With_Entry
     (Item : Zip_Package;
      Name : String;
      Read : not null access procedure (Copy : String))
   is
      Reserved  : Unbounded_String;
      Identity  : Unbounded_String;
      Extracted : Zlib.Status_Code;

      procedure Write_Nothing (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is null;

      procedure Remove is
         Copy : constant String := To_String (Reserved) & ".part";
      begin
         if not Files.IO.Fs_Primitives.Entry_Is_Absent (Copy) and then not Hostkit.Fs.Delete_File (Copy) then
            Files.Diagnostics.Trace ("Files.File_System.Zip_Packages", Copy);
         end if;
         Files.IO.Durable_Writes.Remove_Owned (To_String (Reserved), To_String (Identity));
      end Remove;
   begin
      Files.IO.Durable_Writes.Write_Private_Temporary
        (Hostkit.Fs.Join (Workplace (To_String (Item.Path)), "embedded"), Write_Nothing'Access, Reserved, Identity);
      Zlib.Extract_ZIP_File_Entry_To_File
        (Volume (To_String (Item.Path)), Name, To_String (Reserved) & ".part", Extracted);
      if Extracted = Zlib.Ok then
         Read (To_String (Reserved) & ".part");
      end if;
      Remove;
   exception
      when others =>
         if Length (Reserved) > 0 then
            Remove;
         end if;
         raise;
   end With_Entry;

   function Text_Of (Item : Zip_Package; Name : String; Max_Bytes : Positive) return String is
      Text : Unbounded_String;

      procedure Read_Copy (Copy : String) is
         Success : Boolean;
         Raw     : constant String := Read_Preview_Text (Copy, Max_Bytes, Success);
      begin
         if Success then
            Text := To_Unbounded_String (Files.Text_Encoding.Searchable_Text (Raw, Complete => True));
         end if;
      end Read_Copy;
   begin
      if Holds (Item, Name, Max_Bytes) then
         With_Entry (Item, Name, Read_Copy'Access);
      end if;
      return To_String (Text);
   end Text_Of;

   function Attribute (Tag, Name : String) return String is
      From : Natural := Tag'First;
   begin
      loop
         From := Index (Tag, Name & "=", From);
         if From = 0 then
            return "";
         elsif From > Tag'First and then Tag (From - 1) in ' ' | ASCII.HT | ASCII.LF | ASCII.CR
           and then From + Name'Length + 1 <= Tag'Last
           and then Tag (From + Name'Length + 1) in '"' | '''
         then
            declare
               Start : constant Positive := From + Name'Length + 2;
               Stop  : constant Natural := Index (Tag, [1 => Tag (Start - 1)], Start);
            begin
               return (if Stop = 0 then "" else Tag (Start .. Stop - 1));
            end;
         end if;
         From := From + 1;
      end loop;
   end Attribute;

   function Found (Text, Element, Key, Value, Wanted : String) return String is
      From : Natural := Text'First;
      Stop : Natural;
   begin
      while From <= Text'Last loop
         From := Index (Text, "<", From);
         exit when From = 0;
         Stop := Index (Text, ">", From);
         exit when Stop = 0;
         declare
            Tag   : constant String := Text (From .. Stop);
            Space : constant Natural := Index (Tag, Ada.Strings.Maps.To_Set (" " & ASCII.HT & ASCII.LF & ASCII.CR));
            Named : constant String := (if Space = 0 then "" else Tag (Tag'First + 1 .. Space - 1));
         begin
            if (Named = Element or else Tail (Named, Element'Length + 1) = ":" & Element)
              and then (Key = "" or else Index (" " & Attribute (Tag, Key) & " ", " " & Value & " ") > 0)
              and then Attribute (Tag, Wanted) /= ""
            then
               return Attribute (Tag, Wanted);
            end if;
         end;
         From := Stop + 1;
      end loop;
      return "";
   end Found;

   function Unescaped (Reference : String) return String is
      Result : Unbounded_String;
      At_Pos : Positive := Reference'First;
   begin
      while At_Pos <= Reference'Last loop
         if Reference (At_Pos) = '%' and then At_Pos + 2 <= Reference'Last
           and then (for all C of Reference (At_Pos + 1 .. At_Pos + 2) => C in '0' .. '9' | 'a' .. 'f' | 'A' .. 'F')
         then
            Append (Result, Character'Val (Natural'Value ("16#" & Reference (At_Pos + 1 .. At_Pos + 2) & "#")));
            At_Pos := At_Pos + 3;
         else
            Append (Result, Reference (At_Pos));
            At_Pos := At_Pos + 1;
         end if;
      end loop;
      return To_String (Result);
   end Unescaped;

   function Entry_Of (Base, Reference : String) return String is
      Folder : Natural := Index (Base, "/", Ada.Strings.Backward);
      Start  : Positive := Reference'First;
   begin
      while Files.Text_Basics.Starts_With (Reference (Start .. Reference'Last), "../") loop
         Start := Start + 3;
         Folder := (if Folder <= Base'First then 0
                    else Index (Base (Base'First .. Folder - 1), "/", Ada.Strings.Backward));
      end loop;
      return (if Folder = 0 then "" else Base (Base'First .. Folder)) & Reference (Start .. Reference'Last);
   end Entry_Of;

   Container : constant String := "META-INF/container.xml";

   function Book_Root (Item : Zip_Package) return String is
      Result : Unbounded_String;
   begin
      if Holds (Item, Container, Max_Package_Bytes) then
         return "";
      end if;
      for Each of Item.Entries loop
         declare
            Name  : constant String := To_String (Each.Name);
            First : constant Natural := Index (Name, "/");
         begin
            if First > Name'First and then Name (First + 1 .. Name'Last) = Container
              --  What macOS adds beside the files.
              and then Name (Name'First .. First - 1) /= "__MACOSX"
            then
               if Length (Result) > 0 then
                  return "";
               end if;
               Result := To_Unbounded_String (Name (Name'First .. First));
            end if;
         end;
      end loop;
      return To_String (Result);
   end Book_Root;

   function Book_Package (Item : Zip_Package; Root : String) return String is
      Named : constant String :=
        Found (Text_Of (Item, Root & Container, Max_Package_Bytes), "rootfile", "", "", "full-path");
   begin
      return (if Named = "" then "" else Root & Unescaped (Named));
   end Book_Package;

   function Packed_Book (Item : Zip_Package) return String is
      Result : Unbounded_String;
   begin
      for Each of Item.Entries loop
         declare
            Name : constant String := To_String (Each.Name);
         begin
            if Files.File_Types.Normalized_Extension_Of (Name) = "epub"
              and then not Files.Text_Basics.Starts_With (Name, "__MACOSX/")
              and then Holds (Item, Name, Max_Book_Bytes)
            then
               if Length (Result) > 0 then
                  return "";
               end if;
               Result := Each.Name;
            end if;
         end;
      end loop;
      return To_String (Result);
   end Packed_Book;

end Files.File_System.Zip_Packages;
