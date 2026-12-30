separate (Files.File_System.Search)
function Search_Tree
  (Root_Path : String;
   Filter    : Files.Filter_Terms.Terms;
   Classes   : Files.File_Types.Classification;
   Options   : Files.Types.Listing_Options;
   Wanted    : not null access function (Name : String; Kind : Files.Types.Item_Kind) return Boolean;
   Judge     : not null access function
     (Item  : Directory_Item;
      Pulse : not null access procedure;
      Place : out Files.Types.Text_Place) return Search_Verdict;
   Max_Items : Natural;
   Report    : access procedure (Found : Item_Vectors.Vector))
   return Recursive_Search_Result
is
   Result  : Recursive_Search_Result;
   Place   : Files.Types.Text_Place;

   --  Where the query's in: says to search, else where the caller does.
   Here  : constant Boolean := To_String (Filter.Root) = ".";
   Start : constant String :=
     (if Here or else Length (Filter.Root) = 0 then Root_Path else To_String (Filter.Root));

   --  Bound the walk independently of how many entries match: a query that
   --  matched little or nothing once walked the entire subtree. Every listed
   --  entry counts, built into an item or not.
   Max_Entries_Scanned : constant := 100_000;
   Scanned             : Natural := 0;
   --  A limit was reached: nothing more is listed or judged.
   Stopped             : Boolean := False;

   procedure Pulse is
   begin
      if Report /= null then
         Report (Result.Items);
      end if;
   end Pulse;

   procedure Stop is
   begin
      Result.Truncated := True;
      Stopped := True;
   end Stop;

   function Include (Name : String; Kind : Files.Types.Item_Kind) return Boolean is
   begin
      Scanned := Scanned + 1;
      return Kind = Files.Types.Directory_Item or else Wanted (Name, Kind);
   end Include;

   --  @param Within_Hidden Whether Directory_Path is, or lies inside, a
   --    hidden folder below the root: what it holds is hidden among the
   --    results, as a search with hidden files hidden would never reach it.
   procedure Visit (Directory_Path : String; Depth : Natural; Within_Hidden : Boolean) is
   begin
      if Files.Jobs.Context.Cancelled or else Stopped then
         return;
      end if;
      --  Too deep: this folder goes unsearched, its siblings do not.
      if Depth > Max_Search_Depth then
         Result.Truncated := True;
         return;
      end if;
      --  Checked before the folder is listed: listing it in full only to
      --  return was most of a stopped search's cost. Only the walk's own
      --  bound is: a search holding as many matches as it may still walks on,
      --  as a folder left (an empty one, say) may hold no further match.
      if Scanned >= Max_Entries_Scanned then
         Stop;
         return;
      end if;
      declare
         Load : constant Directory_Load_Result :=
           Load_Directory_Filtered (Directory_Path, Classes, Options, Include'Access);
      begin
         if not Load.Success then
            if Depth = 0 then
               Result.Error_Key := To_Unbounded_String (Files.IO.Errors.Directory_Load_Key);
               Stopped := True;
            else
               Result.Incomplete := True;
            end if;
            return;
         end if;
         for Item of Load.Items loop
            exit when Files.Jobs.Context.Cancelled;
            Pulse;
            case Judge (Item, Pulse'Access, Place) is
               when Found =>
                  --  The answer is cut short only by a match the cap turns
                  --  away: exactly Max_Items matches is a complete answer.
                  if Natural (Result.Items.Length) >= Max_Items then
                     Stop;
                     return;
                  end if;
                  Result.Items.Append (Item);
                  Result.Items (Result.Items.Last_Index).Found := Place;
                  if Within_Hidden then
                     Result.Items (Result.Items.Last_Index).Hidden := True;
                  end if;
               when Passed =>
                  null;
               when Undecided =>
                  Result.Incomplete := True;
               when Exhausted =>
                  Stop;
                  return;
            end case;
         end loop;
         --  Real folders only: a linked folder arrives as a link item.
         for Item of Load.Items loop
            exit when Here or else Files.Jobs.Context.Cancelled or else Stopped;
            if Item.Kind = Files.Types.Directory_Item then
               Visit (To_String (Item.Full_Path), Depth + 1, Within_Hidden or else Item.Hidden);
            end if;
         end loop;
      end;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.File_System");
         if Depth = 0 then
            Result.Error_Key := To_Unbounded_String (Files.IO.Errors.Directory_Load_Key);
            Stopped := True;
         else
            Result.Incomplete := True;
         end if;
   end Visit;
begin
   if not Files.IO.Fs_Primitives.Directory_Exists (Start) then
      Result.Error_Key := To_Unbounded_String (Files.IO.Errors.Directory_Load_Key);
      return Result;
   end if;
   Visit (Start, 0, Within_Hidden => False);
   Result.Success := Length (Result.Error_Key) = 0;
   return Result;
exception
   when Swallowed : others =>
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      Result.Success := False;
      Result.Error_Key := To_Unbounded_String ("error.search.failed");
      return Result;
end Search_Tree;
