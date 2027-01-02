with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

--  What two folders compared with each other (Files.File_System.Folder_Comparison)
--  differ in, and what bringing one up to date with the other copies.
package Files.Folder_Differences is

   --  How an entry differs: it is in one of the folders alone, or in both
   --  and not alike, the left or the right one changed last.
   --  @enum Only_Left In the left folder alone.
   --  @enum Only_Right In the right folder alone.
   --  @enum Left_Newer In both, and the left one changed last.
   --  @enum Right_Newer In both, and the right one changed last.
   --  @enum Unclear Not alike, with nothing to say which is to be kept:
   --    changed at the same time, a file here and a folder there, or unread.
   type Difference is (Only_Left, Only_Right, Left_Newer, Right_Newer, Unclear);

   --  One entry: its path below both folders, with the host's separator. A
   --  folder that is in one alone stands for all in it.
   type Entry_Difference is record
      Path : Ada.Strings.Unbounded.Unbounded_String;
      Kind : Difference := Unclear;
   end record;

   package Entry_Vectors is new Ada.Containers.Vectors (Positive, Entry_Difference);

   --  What a comparison found. Read is False when a folder could not be read
   --  at all; Is_Whole when everything was compared.
   type Comparison is record
      Read     : Boolean := False;
      Is_Whole : Boolean := False;
      Entries  : Entry_Vectors.Vector;
   end record;

   --  Which folder is brought up to date: the right from the left, the left
   --  from the right, or each from the other. Nothing is ever deleted, and
   --  no newer file is replaced by an older one.
   type Direction is (To_Right, To_Left, Both_Ways);

   --  @param Kind How an entry differs.
   --  @param Way Which folder is brought up to date.
   --  @return Whether the entry is copied.
   function Is_Copied (Kind : Difference; Way : Direction) return Boolean is
     (case Kind is
         when Only_Left | Left_Newer   => Way in To_Right | Both_Ways,
         when Only_Right | Right_Newer => Way in To_Left | Both_Ways,
         when Unclear                  => False);

   --  @param Found What was found.
   --  @param Way Which folder is brought up to date.
   --  @return How many entries that copies.
   function Copied_Count (Found : Comparison; Way : Direction) return Natural;

   --  @param Found What was found.
   --  @param Kind A way to differ.
   --  @return How many entries differ so.
   function Count_Of (Found : Comparison; Kind : Difference) return Natural;

end Files.Folder_Differences;
