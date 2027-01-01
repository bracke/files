separate (Files.File_System.Embedded_Pictures)
function Archived_Picture
  (Path     : String;
   Within   : Holder;
   Max_Size : Natural;
   Unpacked : Boolean := False)
   return Files.Images.Decoded_Image
is
   --  Larger is no picture of a page or a cover, nor a book's package.
   Max_Picture_Bytes : constant := 32 * 1024 * 1024;
   Max_Text_Bytes    : constant := 2 * 1024 * 1024;

   --  The thumbnail's size and less are served by a drawing's small preview.
   Small : constant Boolean := Max_Size in 1 .. Files.File_System.Thumbnails.Thumbnail_Size;

   --  An entry of a 7z archive, which this is not, takes all that was packed
   --  with it (Solid_Page).
   Archive : constant Zip_Packages.Zip_Package := Zip_Packages.Opened (Path);

   Result : Files.Images.Decoded_Image;

   procedure Decode_Copy (Copy : String) is
   begin
      Result := Files.Images.Decode_Image_To_Pixels (Copy, Max_Size);
   end Decode_Copy;

   --  Decode the entry Name, unless one before it did.
   procedure Try (Name : String) is
   begin
      if not Result.Available and then Zip_Packages.Holds (Archive, Name, Max_Picture_Bytes) then
         Zip_Packages.With_Entry (Archive, Name, Decode_Copy'Access);
      end if;
   end Try;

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
      Name : constant String := Zip_Packages.Packed_Book (Archive);

      procedure Read_Book (Copy : String) is
      begin
         Result := Archived_Picture (Copy, Book, Max_Size, Unpacked => True);
      end Read_Book;
   begin
      if Name /= "" then
         Zip_Packages.With_Entry (Archive, Name, Read_Book'Access);
      end if;
   end Try_Packed_Book;
begin
   if not Archive.Readable then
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
         Try (First_Page (Archive.Entries));
      when No_Holder | Music | Raw_Photo | Layered | Scene =>
         null;
   end case;
   return Result;
end Archived_Picture;
