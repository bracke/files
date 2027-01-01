separate (Files.File_System.Embedded_Pictures)
function Archived_Picture
  (Path     : String;
   Within   : Holder;
   Max_Size : Natural;
   Unpacked : Boolean := False)
   return Files.Images.Decoded_Image
is
   use type Zlib.Status_Code;

   --  Larger is no picture of a page or a cover, nor a book's package.
   Max_Picture_Bytes : constant := 32 * 1024 * 1024;
   Max_Text_Bytes    : constant := 2 * 1024 * 1024;
   --  Nor is this a book in another archive.
   Max_Book_Bytes    : constant := 256 * 1024 * 1024;

   --  The thumbnail's size and less are served by a drawing's small preview.
   Small : constant Boolean := Max_Size in 1 .. Files.File_System.Thumbnails.Thumbnail_Size;

   --  Read as a ZIP archive alone, whatever else the file may be: an entry of
   --  one is unpacked by itself, and to no more than it says. An entry of a 7z
   --  archive takes all that was packed with it (Solid_Page).
   Volume  : constant Zlib.Text_Array := [To_Unbounded_String (Path)];
   Status  : Zlib.Status_Code;
   Entries : constant Zlib.Archive_Entry_Array := Zlib.List_ZIP_File_Entries (Volume, Status);

   --  The private folder beside the thumbnails to unpack into.
   function Workplace return String is
      Folder : constant String :=
        Files.File_System.Thumbnails.Default_Thumbnail_Cache_Directory (Files.IO.Fs_Primitives.Parent_Text (Path));
   begin
      Files.IO.Fs_Primitives.Create_Path (Files.IO.Fs_Primitives.Parent_Directory (Folder));
      Files.IO.Private_Directories.Ensure (Folder);
      return Folder;
   end Workplace;

   function Holds (Name : String; Max_Bytes : Positive) return Boolean is
     (for some Item of Entries =>
        To_String (Item.Name) = Name and then Item.Uncompressed_Size in 1 .. Interfaces.Unsigned_64 (Max_Bytes));

   --  Unpack the entry Name beside the thumbnails, where only the user may
   --  read, hand its path to Read, and remove it again.
   procedure With_Entry (Name : String; Read : not null access procedure (Copy : String)) is
      Reserved  : Unbounded_String;
      Identity  : Unbounded_String;
      Extracted : Zlib.Status_Code;

      procedure Write_Nothing (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is null;

      procedure Remove is
         Copy : constant String := To_String (Reserved) & ".part";
      begin
         if not Files.IO.Fs_Primitives.Entry_Is_Absent (Copy) and then not Hostkit.Fs.Delete_File (Copy) then
            Files.Diagnostics.Trace ("Files.File_System.Embedded_Pictures", Copy);
         end if;
         Files.IO.Durable_Writes.Remove_Owned (To_String (Reserved), To_String (Identity));
      end Remove;
   begin
      Files.IO.Durable_Writes.Write_Private_Temporary
        (Hostkit.Fs.Join (Workplace, "embedded"), Write_Nothing'Access, Reserved, Identity);
      Zlib.Extract_ZIP_File_Entry_To_File (Volume, Name, To_String (Reserved) & ".part", Extracted);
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

   Result : Files.Images.Decoded_Image;

   procedure Decode_Copy (Copy : String) is
   begin
      Result := Files.Images.Decode_Image_To_Pixels (Copy, Max_Size);
   end Decode_Copy;

   --  Decode the entry Name, unless one before it did.
   procedure Try (Name : String) is
   begin
      if not Result.Available and then Holds (Name, Max_Picture_Bytes) then
         With_Entry (Name, Decode_Copy'Access);
      end if;
   end Try;

   --  The text an entry holds; "" when there is none.
   function Text_Of (Name : String) return String is
      Text : Unbounded_String;

      procedure Read_Copy (Copy : String) is
         Success : Boolean;
         Raw     : constant String := Read_Preview_Text (Copy, Max_Text_Bytes, Success);
      begin
         if Success then
            Text := To_Unbounded_String (Raw);
         end if;
      end Read_Copy;
   begin
      if Holds (Name, Max_Text_Bytes) then
         With_Entry (Name, Read_Copy'Access);
      end if;
      return To_String (Text);
   end Text_Of;

   --  The first picture of a comic book, its pages being in their names' order.
   function First_Page (Entries : Zlib.Archive_Entry_Array) return String is
      Result : Unbounded_String;
   begin
      for Item of Entries loop
         if Files.File_Types.Normalized_Extension_Of (To_String (Item.Name)) in "jpg" | "jpeg" | "png" | "webp" | "gif"
           --  What macOS adds beside each page.
           and then not Files.Text_Basics.Starts_With (To_String (Item.Name), "__MACOSX/")
           and then (Length (Result) = 0 or else Item.Name < Result)
         then
            Result := Item.Name;
         end if;
      end loop;
      return To_String (Result);
   end First_Page;

   --  The first page of a comic book packed as 7z, by unpacking the book.
   procedure Try_Solid_Page is separate;

   --  The cover a book's package names, or the picture on the page it names as one.
   procedure Try_Book_Cover is separate;

   --  The cover of a book that was packed once more, as the one book in the
   --  archive; a book in that one is not looked for.
   procedure Try_Packed_Book is
      Name : Unbounded_String;

      procedure Read_Book (Copy : String) is
      begin
         Result := Archived_Picture (Copy, Book, Max_Size, Unpacked => True);
      end Read_Book;
   begin
      for Item of Entries loop
         if Files.File_Types.Normalized_Extension_Of (To_String (Item.Name)) = "epub"
           and then not Files.Text_Basics.Starts_With (To_String (Item.Name), "__MACOSX/")
           and then Holds (To_String (Item.Name), Max_Book_Bytes)
         then
            if Length (Name) > 0 then
               return;
            end if;
            Name := Item.Name;
         end if;
      end loop;
      if Length (Name) > 0 then
         With_Entry (To_String (Name), Read_Book'Access);
      end if;
   end Try_Packed_Book;
begin
   if Status /= Zlib.Ok then
      if Within = Comic_Book then
         Try_Solid_Page;
      end if;
      return Result;
   end if;
   case Within is
      when Open_Document =>
         Try ("Thumbnails/thumbnail.png");
      when Drawing =>
         if Small then
            Try ("preview.png");
            Try ("Thumbnails/thumbnail.png");
         end if;
         Try ("mergedimage.png");
         Try ("preview.png");
         Try ("Thumbnails/thumbnail.png");
      when Cad_Model =>
         Try ("thumbnails/Thumbnail.png");
      when Print_Model =>
         Try ("Metadata/thumbnail.png");
         Try ("Metadata/plate_1.png");
         Try ("Metadata/thumbnail.jpeg");
         Try ("Thumbnails/thumbnail.png");
      when Book =>
         Try_Book_Cover;
         if not Result.Available and then not Unpacked then
            Try_Packed_Book;
         end if;
      when Office_Document =>
         Try ("docProps/thumbnail.jpeg");
         Try ("docProps/thumbnail.jpg");
         Try ("docProps/thumbnail.png");
      when Apple_Document =>
         if not Small then
            Try ("preview.jpg");
         end if;
         Try ("preview-web.jpg");
         Try ("QuickLook/Thumbnail.jpg");
         Try ("preview.jpg");
      when Comic_Book =>
         Try (First_Page (Entries));
      when No_Holder | Music | Raw_Photo | Layered | Scene =>
         null;
   end case;
   return Result;
end Archived_Picture;
