with Ada.Calendar;
with Ada.Containers.Vectors;

with Guikit.Regexp_Builder;
with Files.Types;

--  What a filter or a search asks for. Its words, all of which must match in
--  any order ("an exact phrase", -word for one that must not, *.pdf for the
--  whole name), and its terms: size>10M, size<500k, modified<7d (changed in
--  the last seven days), modified>1y, modified:2026-12,
--  modified:2026-12-01..2026-12-24, type:image, in:folder, label:red,
--  note:word (written in an item's note), is:duplicate (files whose content
--  another one has too), is:empty (folders that hold nothing), is:broken
--  (links that lead nowhere); or
--  regex: and a regular expression, which takes the rest of the text. Text
--  alone; the model's filter and the searches apply them.
package Files.Filter_Terms is

   --  What type:word asks for.
   type Item_Type is (Any_Type, Folder_Type, File_Type, Image_Type, Audio_Type, Video_Type, Document_Type,
                      Archive_Type);

   --  What is:empty and is:broken ask for: folders that hold nothing, and
   --  links whose target is not there.
   type Leftover_Kind is (No_Leftover, Empty_Folder, Broken_Link);

   --  One word or phrase looked for.
   --
   --  @field Text Folded (Files.Text_Case.Fold_Case).
   --  @field Glob Text holds * or ?, and stands for the whole name.
   --  @field Excluded What holds it does not match.
   type Word is record
      Text     : Files.Types.UString;
      Glob     : Boolean := False;
      Excluded : Boolean := False;
   end record;

   --  A filter's words, in the order typed.
   package Word_Vectors is new Ada.Containers.Vectors (Positive, Word);

   --  What a filter asks for: its words or its expression, and the rest.
   type Terms is record
      Words       : Word_Vectors.Vector;
      --  regex:'s expression, empty when none was typed; Bad_Pattern when
      --  one was that does not read, which matches nothing.
      Pattern     : Guikit.Regexp_Builder.Expression_Holders.Holder;
      Bad_Pattern : Boolean := False;
      --  Bounds in bytes, -1 for none: Min_Size < size < Max_Size.
      Min_Size    : Long_Long_Integer := -1;
      Max_Size    : Long_Long_Integer := -1;
      --  Bounds on the age in seconds, -1 for none: Newer_Than is the
      --  oldest an item may be, Older_Than the newest.
      Newer_Than  : Long_Long_Integer := -1;
      Older_Than  : Long_Long_Integer := -1;
      --  The days an item may have been changed on, Files.Types.Unknown_Time
      --  for no bound: not before From_Time, and before Until_Time.
      From_Time   : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Until_Time  : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Of_Type     : Item_Type := Any_Type;
      --  in: with a whole path: the folder searched in place of the one
      --  shown; "." searches that one without its subfolders.
      Root        : Files.Types.UString;
      --  in: with a name: a folder the item lies in, folded.
      Within      : Files.Types.UString;
      --  label:'s word, as typed.
      Label       : Files.Types.UString;
      --  note:'s text, folded: what an item's note must hold.
      Note        : Files.Types.UString;
      --  is:duplicate: only files another one holds the same bytes as.
      Duplicates  : Boolean := False;
      --  is:empty or is:broken: only what is left over so.
      Leftover    : Leftover_Kind := No_Leftover;
   end record;

   --  The term that asks for duplicates, as typed.
   Duplicates_Term : constant String := "is:duplicate";
   --  And those that ask for empty folders and broken links.
   Empty_Term      : constant String := "is:empty";
   Broken_Term     : constant String := "is:broken";

   --  Where the search bar searches.
   type Search_Place is (This_Folder, Subfolders, Home_Folder);

   --  How long ago the search bar lets an item have been changed.
   type Age_Choice is (Any_Time, Today, Last_7_Days, Last_30_Days, Last_Year);

   --  How large the search bar asks an item to be.
   type Size_Choice is (Any_Size, Over_1_MB, Over_10_MB, Over_100_MB, Over_1_GB);

   --  What is chosen in the search bar.
   --
   --  @field Place Where to search.
   --  @field In_Contents In the files' contents rather than their names.
   --  @field Kind The items' type.
   --  @field Age When they were changed.
   --  @field Size How large they are.
   --  @field Pattern What is typed is a regular expression.
   type Choices is record
      Place       : Search_Place := This_Folder;
      In_Contents : Boolean := False;
      Kind        : Item_Type := Any_Type;
      Age         : Age_Choice := Any_Time;
      Size        : Size_Choice := Any_Size;
      Pattern     : Boolean := False;
   end record;

   --  The query the search bar's choices and what is typed make together,
   --  as text for Parse: the choices as terms, then Typed, with a ~ after
   --  in: as Home. A choice about what Typed says itself is left out.
   --
   --  @param Choice What is chosen.
   --  @param Typed What is typed in the field.
   --  @param Home The home folder.
   --  @return The query.
   function Composed (Choice : Choices; Typed : String; Home : String) return String;

   --  Text's terms. A word such as size>10M, modified<7d or type:image is
   --  a term (sizes in k, M, G or T, 1024 apiece; ages in h, d, w, m or y);
   --  any other word, and anything in quotes, is looked for.
   --
   --  @param Text What was typed.
   --  @return Its terms.
   function Parse (Text : String) return Terms;

   --  @param Filter A filter's terms.
   --  @return True when it asks for a type, a size, a time, a folder or a
   --    label, besides any words.
   function Has_Terms (Filter : Terms) return Boolean;

   --  @param Filter A filter's terms.
   --  @return True when it asks for nothing an item could fail: neither
   --    words, an expression nor a term. Where to search alone is nothing.
   function Is_Empty (Filter : Terms) return Boolean;

   --  Whether a name has every word looked for and none excluded, or
   --  matches the expression.
   --
   --  @param Filter The terms.
   --  @param Name An item's name.
   --  @param Folded Files.Text_Case.Fold_Case of it, or the name itself when
   --    it is ASCII (a caller asking often folds the others once).
   --  @return True when it matches; also when there are no words.
   function Matches_Name (Filter : Terms; Name : String; Folded : String) return Boolean;

   --  @param Filter The terms.
   --  @param Name An item's name.
   --  @return Matches_Name, Name folded here.
   function Matches_Name (Filter : Terms; Name : String) return Boolean;

   --  What a search in contents asks of a file's name: its words with * or
   --  ? alone ("*.adb procedure" looks for the word in the .adb files).
   --
   --  @param Filter The terms.
   --  @param Name A file's name.
   --  @return True when the name passes.
   function Name_Allows_Contents (Filter : Terms; Name : String) return Boolean;

   --  @param Filter The terms.
   --  @return True when a search in contents has to read the files.
   function Asks_Contents (Filter : Terms) return Boolean;

   --  @param Filter The terms.
   --  @param Path An item's full path.
   --  @param Below_Root True when it is known to lie below the folder in:
   --    names, as what a search of that folder found does: the folder may be
   --    named by another path (a link, a "..") than its items.
   --  @return True when it lies where in: asks.
   function Passes_Place (Filter : Terms; Path : String; Below_Root : Boolean := False) return Boolean;

   --  Whether an item passes the terms on its type, size and time.
   --
   --  @param Filter The terms.
   --  @param Kind The item's type (Files.File_Types.Filter_Type_Of).
   --  @param Size_Known Whether its size is known.
   --  @param Size Its size in bytes.
   --  @param Modified_Known Whether its modification time is known.
   --  @param Modified When it was last changed.
   --  @param Now The time ages are taken at.
   --  @return True when it passes; an unknown size or time passes no bound
   --    on it.
   function Passes
     (Filter         : Terms;
      Kind           : Item_Type;
      Size_Known     : Boolean;
      Size           : Long_Long_Integer;
      Modified_Known : Boolean;
      Modified       : Ada.Calendar.Time;
      Now            : Ada.Calendar.Time)
      return Boolean;

end Files.Filter_Terms;
