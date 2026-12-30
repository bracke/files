with Zlib;

separate (Files.File_System.Thumbnails)
function Try_Write_Document_Picture
  (Source_Path : String;
   Size        : Positive;
   Target_Path : String)
   return Boolean
is
   use type Zlib.Status_Code;

   Entry_Name : constant String := "Thumbnails/thumbnail.png";
   --  Larger is no small picture of a page.
   Max_Bytes  : constant := 4 * 1024 * 1024;
   --  The picture as the document holds it, beside the private temporary
   --  the thumbnail is written to, and gone again before this returns.
   Picture    : constant String := Target_Path & ".png";

   Status : Zlib.Status_Code;

   function Has_Picture return Boolean is
      Entries : constant Zlib.Archive_Entry_Array := Zlib.List_Archive_File_Entries (Source_Path, "", Status);
   begin
      return Status = Zlib.Ok
        and then (for some Item of Entries =>
                    To_String (Item.Name) = Entry_Name and then Item.Uncompressed_Size in 1 .. Max_Bytes);
   end Has_Picture;

   Written : Boolean := False;
begin
   if not Has_Picture then
      return False;
   end if;
   Zlib.Extract_Archive_File_Entry_To_File (Source_Path, Entry_Name, Picture, "", Status);
   if Status /= Zlib.Ok then
      return False;
   end if;
   Written := Try_Write_Decoded_Thumbnail (Picture, Size, Target_Path);
   if not Hostkit.Fs.Delete_File (Picture) then
      --  Left behind: the trace names it.
      Files.Diagnostics.Trace ("Files.File_System.Thumbnails", Picture);
   end if;
   return Written;
end Try_Write_Document_Picture;
