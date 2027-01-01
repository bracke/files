with Files.File_System_Types;
with Files.Types;
with Guikit.Text_Lines;

--  The text of a file that holds it packed: an e-book's chapters, an Office or
--  LibreOffice document's paragraphs, slides and tables. It is what Quick Look
--  shows of one, in lines of plain text: no fonts, pictures or columns.
package Files.File_System.Readable_Text is

   --  The kind an item is of, by its name and type alone.
   --
   --  @param Kind Filesystem item kind.
   --  @param Filetype Detected filetype identifier, which says so of a name
   --    without an extension.
   --  @param Name File name to inspect.
   --  @return Its kind; No_Text for anything but a regular file.
   function Kind_Of
     (Kind     : Files.Types.Item_Kind;
      Filetype : String;
      Name     : String)
      return Files.File_System_Types.Held_Text;

   --  What was read of a file.
   --  @field Lines The text, line by line; none when it holds none that can
   --    be read (it is encrypted, damaged, or something else).
   --  @field Truncated Whether there is more than was read.
   --  @field Entries An archive's: how many files and folders it holds.
   type Text_Read is record
      Lines     : Guikit.Text_Lines.List;
      Truncated : Boolean := False;
      Entries   : Natural := 0;
   end record;

   --  Read a book's or a document's text, up to some megabytes of it.
   --
   --  @param Path The file.
   --  @return Its text; none for a file of another kind.
   function Read (Path : String) return Text_Read;

end Files.File_System.Readable_Text;
