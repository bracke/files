with Ada.Calendar;
with Ada.Containers.Ordered_Maps;
with Files.File_Identities;
with Files.File_System.Checksums;
with Files.Name_Parts;
with Hostkit.Metadata;

separate (Files.File_System.Search)
function Search_Duplicates
  (Root_Path : String;
   Filter    : Files.Filter_Terms.Terms;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Labelled  : access function (Path : String) return Boolean := null;
   Report    : access procedure (Found : Item_Vectors.Vector) := null)
   return Recursive_Search_Result
is
   package Size_Maps is new Ada.Containers.Ordered_Maps
     (Key_Type     => Long_Long_Integer,
      Element_Type => Files.Types.String_Vectors.Vector,
      "="          => Files.Types.String_Vectors."=");
   package Digest_Maps is new Ada.Containers.Ordered_Maps
     (Key_Type     => UString,
      Element_Type => Files.Types.String_Vectors.Vector,
      "="          => Files.Types.String_Vectors."=");

   --  Files of one size whose starts differ are told apart by this much.
   Start_Bytes : constant := 16 * 1024;

   Now     : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   By_Size : Size_Maps.Map;
   Groups  : Natural := 0;
   Result  : Recursive_Search_Result;

   function Wanted (Name : String; Kind : Files.Types.Item_Kind) return Boolean is
     (Kind in Files.Types.File_Content_Kind and then Files.Filter_Terms.Matches_Name (Filter, Name));

   --  Keep each file by its size; none is a result of the walk itself.
   function Judge
     (Item  : Directory_Item;
      Pulse : not null access procedure;
      Place : out Files.Types.Text_Place) return Search_Verdict
   is
      pragma Unreferenced (Pulse);

      procedure Add (Size : Long_Long_Integer; Paths : in out Files.Types.String_Vectors.Vector) is
         pragma Unreferenced (Size);
      begin
         Paths.Append (Item.Full_Path);
      end Add;

      Position : Size_Maps.Cursor;
      Inserted : Boolean;
   begin
      Place := (others => <>);
      if Item.Kind not in Files.Types.File_Content_Kind or else not Passes_Terms (Filter, Item, Now, Labelled) then
         return Passed;
      elsif not Item.Size_Available then
         return Undecided;
      elsif Item.Size > 0 then
         By_Size.Insert (Item.Size, Files.Types.String_Vectors.Empty_Vector, Position, Inserted);
         By_Size.Update_Element (Position, Add'Access);
      end if;
      return Passed;
   end Judge;

   function Given_Up return Boolean is (Files.Jobs.Context.Cancelled);

   --  Paths by the digest of their content, or of its first Up_To bytes. One
   --  that cannot be read is left out, and the answer incomplete.
   function By_Digest (Paths : Files.Types.String_Vectors.Vector; Up_To : Natural) return Digest_Maps.Map is
      Sorted : Digest_Maps.Map;
   begin
      for Path of Paths loop
         exit when Files.Jobs.Context.Cancelled;
         declare
            Sum : constant Files.File_System.Checksums.Checksum :=
              Files.File_System.Checksums.SHA256_Of (To_String (Path), Up_To, Given_Up'Access);

            procedure Add (Hex : UString; Same : in out Files.Types.String_Vectors.Vector) is
               pragma Unreferenced (Hex);
            begin
               Same.Append (Path);
            end Add;

            Position : Digest_Maps.Cursor;
            Inserted : Boolean;
         begin
            if Sum.Read then
               Sorted.Insert (Sum.Hex, Files.Types.String_Vectors.Empty_Vector, Position, Inserted);
               Sorted.Update_Element (Position, Add'Access);
            elsif not Files.Jobs.Context.Cancelled then
               Result.Incomplete := True;
            end if;
         end;
         if Report /= null then
            Report (Result.Items);
         end if;
      end loop;
      return Sorted;
   end By_Digest;

   --  Paths without those that are another name of a file before them: hard
   --  links take no room of their own.
   function Files_Of (Paths : Files.Types.String_Vectors.Vector) return Files.Types.String_Vectors.Vector is
      Seen : Files.Types.String_Sets.Set;
      Kept : Files.Types.String_Vectors.Vector;
   begin
      for Path of Paths loop
         declare
            Identity : constant Hostkit.Metadata.Entry_Identity :=
              Hostkit.Metadata.Entry_Identity_Of (To_String (Path));
            Image    : constant String :=
              (if Identity.Available then Files.File_Identities.Image (Identity) else To_String (Path));
         begin
            if not Seen.Contains (Image) then
               Seen.Insert (Image);
               Kept.Append (Path);
            end if;
         end;
      end loop;
      return Kept;
   end Files_Of;

   --  Whether Path lies in a hidden folder below the one searched, as a
   --  search with hidden files hidden would not reach it.
   function In_Hidden_Folder (Path : String) return Boolean is
      Root   : constant String :=
        (if Length (Filter.Root) = 0 or else To_String (Filter.Root) = "." then Root_Path
         else To_String (Filter.Root));
      Folder : UString := To_Unbounded_String (Files.IO.Fs_Primitives.Parent_Directory (Path));
   begin
      while Length (Folder) > Root'Length loop
         if Entry_Is_Hidden (Files.Name_Parts.Leaf_Of (To_String (Folder)), To_String (Folder)) then
            return True;
         end if;
         Folder := To_Unbounded_String (Files.IO.Fs_Primitives.Parent_Directory (To_String (Folder)));
      end loop;
      return False;
   end In_Hidden_Folder;

   --  Files with the same bytes, shown as one group; a group is never cut in
   --  two by the cap.
   procedure Add_Group (Paths : Files.Types.String_Vectors.Vector) is
      Items : Item_Vectors.Vector;
   begin
      if Natural (Result.Items.Length) + Natural (Paths.Length) > Max_Search_Results then
         Result.Truncated := True;
         return;
      end if;
      for Path of Paths loop
         declare
            Loaded : constant Item_Load_Result := Load_Item (To_String (Path), Classes);
         begin
            if Loaded.Success then
               Items.Append (Loaded.Item);
            end if;
         end;
      end loop;
      if Natural (Items.Length) > 1 then
         Groups := Groups + 1;
         for Item of Items loop
            Item.Found := (Copies => Natural (Items.Length), Group => Groups, others => <>);
            Item.Hidden := Item.Hidden or else In_Hidden_Folder (To_String (Item.Full_Path));
            Result.Items.Append (Item);
         end loop;
      end if;
   end Add_Group;
begin
   Result := Search_Tree
     (Root_Path, Filter, Classes, Options, Wanted'Access, Judge'Access, Max_Search_Results, Report);
   if not Result.Success then
      return Result;
   end if;
   --  The largest first: they are what removing one frees most with.
   for Position in reverse By_Size.Iterate loop
      exit when Files.Jobs.Context.Cancelled or else Result.Truncated;
      if Natural (Size_Maps.Element (Position).Length) > 1 then
         declare
            Alike : constant Files.Types.String_Vectors.Vector := Files_Of (Size_Maps.Element (Position));
            Small : constant Boolean := Size_Maps.Key (Position) <= Start_Bytes;
         begin
            if Natural (Alike.Length) > 1 then
               for Started of By_Digest (Alike, (if Small then 0 else Start_Bytes)) loop
                  if Natural (Started.Length) > 1 then
                     if Small then
                        Add_Group (Started);
                     else
                        for Same of By_Digest (Started, 0) loop
                           if Natural (Same.Length) > 1 then
                              Add_Group (Same);
                           end if;
                        end loop;
                     end if;
                  end if;
               end loop;
            end if;
         end;
      end if;
   end loop;
   return Result;
end Search_Duplicates;
