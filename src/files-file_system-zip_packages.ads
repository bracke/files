with Zlib;

--  A document packed as a ZIP archive of texts and pictures -- an e-book, a
--  LibreOffice or Office document -- read entry by entry, each within bounds:
--  what the picture it holds (Embedded_Pictures) and the text it holds
--  (Readable_Text) are both found through.
private package Files.File_System.Zip_Packages is

   --  An archive's catalogue, read once.
   --  @field Count How many entries it has.
   --  @field Path The archive.
   --  @field Readable Whether it is a ZIP archive that could be read.
   --  @field Entries Its entries, in stored order.
   type Zip_Package (Count : Natural) is record
      Path     : Files.Types.UString;
      Readable : Boolean := False;
      Entries  : Zlib.Archive_Entry_Array (1 .. Count);
   end record;

   --  Read an archive's catalogue, as a ZIP archive alone, whatever else the
   --  file may be: an entry of one is unpacked by itself, and to no more than
   --  it says.
   --
   --  @param Path The file.
   --  @return Its catalogue; not Readable, without entries, for any other file.
   function Opened (Path : String) return Zip_Package;

   --  @param Item The archive.
   --  @param Name An entry's whole name.
   --  @param Max_Bytes The most it may hold.
   --  @return Whether there is such an entry, not empty and no larger.
   function Holds (Item : Zip_Package; Name : String; Max_Bytes : Positive) return Boolean;

   --  The private folder beside the thumbnails to unpack into, made where it
   --  is missing.
   --
   --  @param Path The archive.
   --  @return The folder.
   function Workplace (Path : String) return String;

   --  Unpack an entry beside the thumbnails, where only the user may read,
   --  hand its path to Read, and remove it again.
   --
   --  @param Item The archive.
   --  @param Name The entry.
   --  @param Read Called with the copy's path, when it was unpacked.
   procedure With_Entry
     (Item : Zip_Package;
      Name : String;
      Read : not null access procedure (Copy : String));

   --  @param Item The archive.
   --  @param Name The entry.
   --  @param Max_Bytes The most it may hold.
   --  @return The text it holds, in UTF-8; "" when there is none.
   function Text_Of (Item : Zip_Package; Name : String; Max_Bytes : Positive) return String;

   --  The value of an XML tag's attribute.
   --
   --  @param Tag The tag, from its "<".
   --  @param Name The attribute, with its prefix.
   --  @return What it says, its entities as they stand; "" when it has none.
   function Attribute (Tag, Name : String) return String;

   --  The attribute Wanted of the first element Element, whatever its
   --  namespace prefix, whose attribute Key holds the word Value.
   --
   --  @param Text The XML.
   --  @param Element The element's name without its prefix.
   --  @param Key The attribute to know it by; "" for any.
   --  @param Value The word that attribute holds.
   --  @param Wanted The attribute asked for.
   --  @return What that says; "" when there is no such element.
   function Found (Text, Element, Key, Value, Wanted : String) return String;

   --  @param Reference A reference between entries.
   --  @return It with its percent escapes undone.
   function Unescaped (Reference : String) return String;

   --  A reference as an entry's name.
   --
   --  @param Base The entry it stands in.
   --  @param Reference A path from that entry's folder, unescaped.
   --  @return The entry it names.
   function Entry_Of (Base, Reference : String) return String;

   --  The folder an e-book is packed in, with its "/".
   --
   --  @param Item The archive.
   --  @return "" for one packed as the format says, its container at the top;
   --    else the one folder at the top that holds a container, as some
   --    programs pack the whole unpacked book.
   function Book_Root (Item : Zip_Package) return String;

   --  @param Item The archive.
   --  @param Root Its Book_Root.
   --  @return The entry of the book's package, which lists what it is made
   --    of; "" when it names none.
   function Book_Package (Item : Zip_Package; Root : String) return String;

   --  @param Item The archive.
   --  @return The entry of the one e-book in it, as a book is that was packed
   --    once more; "" for none, for several, and for one too large to unpack.
   function Packed_Book (Item : Zip_Package) return String;

private

   --  Larger is no book's package, nor a page of one that is read.
   Max_Package_Bytes : constant := 2 * 1024 * 1024;

   --  Larger is no book in another archive.
   Max_Book_Bytes    : constant := 256 * 1024 * 1024;

end Files.File_System.Zip_Packages;
