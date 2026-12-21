with Ada.Calendar;

with Files.Types;

--  The terms a filter or a search may hold besides a name: size>10M,
--  size<500k, modified<7d (changed in the last seven days), modified>1y,
--  type:image. Text alone; the model's filter and the searches apply them.
package Files.Filter_Terms is

   --  What type:word asks for.
   type Item_Type is (Any_Type, Folder_Type, File_Type, Image_Type, Audio_Type, Video_Type, Document_Type,
                      Archive_Type);

   --  A filter's terms: the name it matches, and the rest.
   type Terms is record
      --  The words that are not terms, apart by single spaces.
      Name       : Files.Types.UString;
      --  Bounds in bytes, -1 for none: Min_Size < size < Max_Size.
      Min_Size   : Long_Long_Integer := -1;
      Max_Size   : Long_Long_Integer := -1;
      --  Bounds on the age in seconds, -1 for none: Newer_Than is the
      --  oldest an item may be, Older_Than the newest.
      Newer_Than : Long_Long_Integer := -1;
      Older_Than : Long_Long_Integer := -1;
      Of_Type    : Item_Type := Any_Type;
   end record;

   --  Text's terms. A word such as size>10M, modified<7d or type:image is
   --  a term (sizes in k, M, G or T, 1024 apiece; ages in h, d, w, m or y);
   --  any other word is part of the name.
   --
   --  @param Text What was typed.
   --  @return Its terms.
   function Parse (Text : String) return Terms;

   --  @param Filter A filter's terms.
   --  @return True when it holds any term besides a name.
   function Has_Terms (Filter : Terms) return Boolean;

   --  Whether an item passes the terms besides the name.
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
