with Ada.Strings.Unbounded;
with Files.Types;

private with Files.Text_Extraction;

--  Extracting the text of files, of any type, into one text that is shown in
--  a window of its own (the palette's Extract Text).
--
--  Every file is read from its first byte to its last, whatever its name and
--  type say, and through what in it is compressed
--  (Files.Text_Extraction.Unpacking); a PDF's text is read from its pages as
--  well. This takes as long as the files are large, so a run of this program
--  of its own does it (Run_If_Requested) in a folder of its own, where it
--  writes the text time and again as it grows: the window shows that file and
--  follows it as it does any other. Discarding the folder ends the run.
package Files.Extracting is

   --  A file to read: where it is, and the type it is listed with.
   type Source is record
      Path     : Files.Types.UString;
      Filetype : Files.Types.UString;
   end record;

   type Source_List is array (Positive range <>) of Source;

   --  Begin to extract the text of files.
   --
   --  @param Sources The files, in the order their texts are to have.
   --  @return The work's folder, for Text_Folder and Discard; "" when it
   --    could not be begun.
   function Start (Sources : Source_List) return String;

   --  Hold a text that is there already, to be shown as an extracted one is.
   --
   --  @param Text The text, in Markdown.
   --  @return The work's folder, for Text_Folder and Discard; "" when it
   --    could not be made.
   function Holding (Text : Ada.Strings.Unbounded.Unbounded_String) return String;

   --  @param Work The work's folder.
   --  @return The message key of what its window is called.
   function Title_Key (Work : String) return String;

   --  The folder that holds the text, alone.
   --
   --  @param Work The work's folder.
   --  @return The folder.
   function Text_Folder (Work : String) return String;

   --  End the work, if it still goes on, and remove the text.
   --
   --  @param Work The work's folder, as Start gave it.
   procedure Discard (Work : String);

   --  Extract the text, if this run of the program was started to.
   --
   --  @return True when it was, and is done.
   function Run_If_Requested return Boolean;

private

   --  The text's first line.
   Title : constant String := "# Extracted text";

   --  Extract the text here: what the run started does.
   --
   --  @param Work The work's folder, with what Start put there.
   --  @param Tables The character tables.
   procedure Extract (Work : String; Tables : Files.Text_Extraction.Character_Tables);

   --  Make the work's folder and what Extract reads there, starting nothing.
   --
   --  @param Sources The files.
   --  @return The work's folder; "" when it could not be made.
   function Prepared (Sources : Source_List) return String;

end Files.Extracting;
