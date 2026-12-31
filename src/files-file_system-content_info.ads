with Files.Extra_Info;
with Files.Types;

--  What an item's content says about it, sniffed from the item itself for
--  the info pane: a folder's entry count, a text file's lines and encoding,
--  an image's dimensions, a PDF's pages, an archive's entries, an
--  executable's format, a link's target. Every read is bounded. The parent
--  answers Extra_Info_Of through this child. A private child.
private package Files.File_System.Content_Info is

   --  As Files.File_System.Extra_Info_Of.
   --
   --  @param Path Full path of the item.
   --  @param Kind Item kind.
   --  @param Filetype Detected filetype (MIME-style) of the item.
   --  @param Show_Hidden Whether a folder's count includes hidden entries.
   --  @return The extra info, or No_Info when there is none for the item.
   function Extra_Info_Of
     (Path        : String;
      Kind        : Files.Types.Item_Kind;
      Filetype    : String;
      Show_Hidden : Boolean := True)
      return Files.Extra_Info.Info;

   --  As Files.File_System.Line_Count_Of.
   --
   --  @param Path Full path of the file.
   --  @return A Text_Lines info; a count of 0 when the file could not be read.
   function Line_Count_Of (Path : String) return Files.Extra_Info.Info;

   --  The filetype a file's first bytes say it has, for a file whose name says
   --  nothing (Files.File_Types.Is_Presumed_Text).
   --
   --  @param Path File to read.
   --  @param Runnable Whether the host would run it, so that a program is told
   --  from other files its permissions allow to be run.
   --  @return Its filetype: application/x-executable for a program or script
   --  if Runnable, text/plain for a text or an empty file,
   --  application/octet-stream for other bytes nothing is known of, and ""
   --  when it cannot be read.
   function Content_Filetype (Path : String; Runnable : Boolean := False) return String;

end Files.File_System.Content_Info;
