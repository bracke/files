with Files.Documents;

--  The documents (PDFs) kept open while a window shows one or has one
--  selected, so a page drawn again, larger or after another, does not read the
--  file and its pictures again. Two at most, whatever the number of windows:
--  one longer unused is read again. One nobody shows or selects any more is
--  closed at once, and what is being drawn of it given up.
package Files.Application.Kept_Documents is

   --  Why a window wants a document.
   --
   --  @enum Shown Its preview shows it.
   --  @enum Selected It is selected, and got ready for a preview.
   type Purpose is (Shown, Selected);

   --  A page as it is asked for: as large as a box holds.
   --
   --  @field Page The page; 0 for none.
   --  @field Width The box's width in pixels.
   --  @field Height The box's height in pixels.
   type Page_In_Box is record
      Page   : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  A document kept, for the one task that has taken it.
   --
   --  @field Document The open document.
   --  @field Ready A page of it drawn before it was asked for.
   --  @field Ready_As Which page, and for which box.
   type Kept_Document is limited record
      Document : Files.Documents.Open_Document;
      Ready    : Files.Documents.Page_Image;
      Ready_As : Page_In_Box;
   end record;

   type Kept_Access is access Kept_Document;

   --  Owner wants the document at Path for Why, and no other for that.
   --
   --  @param Owner The window.
   --  @param Why What for.
   --  @param Path The file.
   --  @param Stamp The file's revision.
   procedure Want (Owner : Window_Key; Why : Purpose; Path : String; Stamp : String);

   --  Owner wants no document for Why.
   --
   --  @param Owner The window.
   --  @param Why What for.
   procedure Unwant (Owner : Window_Key; Why : Purpose);

   --  Whether some window wants the document for Why.
   --
   --  @param Why What for.
   --  @param Path The file.
   --  @param Stamp The file's revision.
   --  @return Whether one does.
   function Is_Wanted (Why : Purpose; Path : String; Stamp : String) return Boolean;

   --  Take the document kept for Path, or room for it, for the calling task
   --  alone; waits while another task has it. Not from a window's thread.
   --
   --  @param Path The file.
   --  @param Stamp The file's revision.
   --  @return The document, to be given back.
   function Take (Path : String; Stamp : String) return not null Kept_Access;

   --  Give back what Take gave: kept while a window wants it.
   --
   --  @param Item The document.
   procedure Give (Item : not null Kept_Access);

   --  Note the box a preview opened with, which the next one likely has too.
   --
   --  @param Width The box's width in pixels.
   --  @param Height The box's height in pixels.
   procedure Note_Box (Width : Natural; Height : Natural);

   --  The first page of a preview opened now, as large as it is likely shown.
   --
   --  @param Page The page.
   --  @return The page in the last preview's box.
   function Likely_Shown (Page : Positive) return Page_In_Box;

private

   --  How many documents are kept, for the suite.
   function Kept_Count return Natural;

end Files.Application.Kept_Documents;
