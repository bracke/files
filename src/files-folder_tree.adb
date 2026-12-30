with Ada.Containers.Generic_Array_Sort;
with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Files.Text_Basics;

package body Files.Folder_Tree is
   use Ada.Strings.Unbounded;

   procedure Changed (T : in out Tree);

   --  Revisions are drawn process-wide, so two trees (another window's, a
   --  tree seeded again) never share one: a revision names one set of rows.
   protected Revisions is
      procedure Next (Revision : out Positive);
   private
      Last : Natural := 0;
   end Revisions;

   protected body Revisions is
      procedure Next (Revision : out Positive) is
      begin
         Last := (if Last = Natural'Last then 1 else Last + 1);
         Revision := Last;
      end Next;
   end Revisions;

   Search_Prefix : constant String := "search:";

   function Search_Node (Name : String) return String is (Search_Prefix & Name);

   function Search_Name (Path : String) return String is
     (if Files.Text_Basics.Starts_With (Path, Search_Prefix)
      then Path (Path'First + Search_Prefix'Length .. Path'Last) else "");

   procedure Show_Searches (T : in out Tree; Shown : Boolean) is
   begin
      if T.Searches_Left_Out = Shown then
         T.Searches_Left_Out := not Shown;
         Changed (T);
      end if;
   end Show_Searches;

   procedure Seed
     (T     : in out Tree;
      Roots : Entry_Seed_Vectors.Vector) is
   begin
      T.Nodes.Clear;
      T.Free.Clear;
      Replace_Roots (T, Roots);
   end Seed;

   function Is_Seeded
     (T : Tree)
      return Boolean is
   begin
      return T.Seeded;
   end Is_Seeded;

   function Node_Count
     (T : Tree)
      return Natural is
   begin
      return Natural (T.Nodes.Length);
   end Node_Count;

   function In_Range
     (T     : Tree;
      Index : Positive)
      return Boolean is
   begin
      return not T.Nodes.Is_Empty and then Index <= T.Nodes.Last_Index;
   end In_Range;

   function Node_Path
     (T     : Tree;
      Index : Positive)
      return String is
   begin
      if not In_Range (T, Index) then
         return "";
      end if;
      return To_String (T.Nodes.Element (Index).Path);
   end Node_Path;

   function Node_Is_Expanded
     (T     : Tree;
      Index : Positive)
      return Boolean is
   begin
      return In_Range (T, Index) and then T.Nodes.Element (Index).Expanded;
   end Node_Is_Expanded;

   --  A dropped node's parent: no node, and not a root (0). Its slot is on
   --  the free list, or -- dropped while its own read was pending -- kept
   --  out of it, so a read still in flight never lands on another folder.
   Detached : constant Natural := Natural'Last;

   function Node_Is_Attached
     (T     : Tree;
      Index : Positive)
      return Boolean is
     (In_Range (T, Index) and then T.Nodes (Index).Parent /= Detached);

   --  Free a dropped node's slot for Place to take again.
   procedure Release
     (T    : in out Tree;
      Slot : Positive) is
   begin
      T.Nodes (Slot) := (Parent => Detached, Has_Children => False, others => <>);
      T.Free.Append (Slot);
   end Release;

   --  Store New_Node in a free slot, or at the end when none is free.
   procedure Place
     (T        : in out Tree;
      New_Node : Node) is
   begin
      if T.Free.Is_Empty then
         T.Nodes.Append (New_Node);
      else
         T.Nodes (T.Free.Last_Element) := New_Node;
         T.Free.Delete_Last;
      end if;
   end Place;

   --  Drop every node in Roots and every node under them, freeing their
   --  slots. The children are indexed once (each node's first child and next
   --  sibling, as Flatten does), so dropping a subtree of S nodes, or V
   --  vanished children, costs one pass of the nodes rather than one per
   --  dropped node. A slot may be reused by a node of a lower index than its
   --  parent, so children are found by their parent, not by position.
   procedure Drop_All
     (T     : in out Tree;
      Roots : Slot_Vectors.Vector)
   is
      package Link_Vectors is new Ada.Containers.Vectors
        (Index_Type   => Positive,
         Element_Type => Natural);

      Last         : constant Natural := T.Nodes.Last_Index;
      First_Child  : Link_Vectors.Vector := Link_Vectors.To_Vector (0, Ada.Containers.Count_Type (Last));
      Next_Sibling : Link_Vectors.Vector := Link_Vectors.To_Vector (0, Ada.Containers.Count_Type (Last));
      Dropped      : Slot_Vectors.Vector := Roots;
      Next         : Positive := 1;
   begin
      if Roots.Is_Empty then
         return;
      end if;
      for Child in 1 .. Last loop
         declare
            Parent : constant Natural := T.Nodes (Child).Parent;
         begin
            if Parent in 1 .. Last then
               Next_Sibling (Child) := First_Child (Parent);
               First_Child (Parent) := Child;
            end if;
         end;
      end loop;
      while Next <= Dropped.Last_Index loop
         declare
            Child : Natural := First_Child (Dropped (Next));
         begin
            while Child /= 0 loop
               Dropped.Append (Child);
               Child := Next_Sibling (Child);
            end loop;
         end;
         Next := Next + 1;
      end loop;
      for Slot of Dropped loop
         if T.Nodes (Slot).Loading then
            --  Its read is still pending: detached only, freed when the read
            --  lands or fails (Release), so it never lands on another folder.
            T.Nodes (Slot).Parent := Detached;
         else
            Release (T, Slot);
         end if;
      end loop;
   end Drop_All;

   --  Put Entries in place of Parent's children, or of the roots when Parent
   --  is 0. One already there under the same path keeps its node, with its
   --  subtree and whether it is expanded; the ones gone are dropped.
   procedure Attach
     (T       : in out Tree;
      Parent  : Natural;
      Entries : Entry_Seed_Vectors.Vector)
   is
      package Index_Maps is new Ada.Containers.Indefinite_Hashed_Maps
        (Key_Type        => String,
         Element_Type    => Positive,
         Hash            => Ada.Strings.Hash,
         Equivalent_Keys => "=");
      Attached : Index_Maps.Map;
      Kept     : Index_Maps.Map;
      Vanished : Slot_Vectors.Vector;
      Depth    : constant Natural := (if Parent = 0 then 0 else T.Nodes (Parent).Depth + 1);
      Rank     : Natural := 0;
   begin
      for Slot in T.Nodes.First_Index .. T.Nodes.Last_Index loop
         if T.Nodes (Slot).Parent = Parent then
            declare
               Path : constant String := To_String (T.Nodes (Slot).Path);
            begin
               --  A path listed twice has its first node kept.
               if Attached.Contains (Path) then
                  Vanished.Append (Slot);
               else
                  Attached.Insert (Path, Slot);
               end if;
            end;
         end if;
      end loop;
      for Item of Entries loop
         Rank := Rank + 1;
         declare
            Path      : constant String := To_String (Item.Path);
            Found     : constant Index_Maps.Cursor := Attached.Find (Path);
            Is_Folder : constant Boolean := Search_Name (Path) = "";
         begin
            if Index_Maps.Has_Element (Found) and then not Kept.Contains (Path) then
               declare
                  Same : Node renames T.Nodes (Index_Maps.Element (Found));
               begin
                  Same.Name := Item.Name;
                  Same.Rank := Rank;
                  --  A folder that was empty when read may not be now: like a
                  --  child never read, it offers its expander again.
                  if Is_Folder and then Same.Loaded and then not Same.Has_Children then
                     Same.Loaded := False;
                     Same.Has_Children := True;
                  end if;
               end;
               Kept.Insert (Path, Index_Maps.Element (Found));
            else
               Place
                 (T,
                  Node'
                    (Path         => Item.Path,
                     Name         => Item.Name,
                     Depth        => Depth,
                     Parent       => Parent,
                     Expanded     => False,
                     Loaded       => False,
                     Has_Children => Is_Folder,
                     Loading      => False,
                     Rank         => Rank));
            end if;
         end;
      end loop;
      for Position in Attached.Iterate loop
         if not Kept.Contains (Index_Maps.Key (Position)) then
            Vanished.Append (Index_Maps.Element (Position));
         end if;
      end loop;
      Drop_All (T, Vanished);
   end Attach;

   procedure Replace_Roots
     (T     : in out Tree;
      Roots : Entry_Seed_Vectors.Vector) is
   begin
      Attach (T, 0, Roots);
      T.Seeded := True;
      Changed (T);
   end Replace_Roots;

   procedure Replace_Children
     (T        : in out Tree;
      Index    : Positive;
      Children : Entry_Seed_Vectors.Vector) is
   begin
      if not In_Range (T, Index) then
         return;
      end if;
      if T.Nodes (Index).Parent = Detached then
         --  The read of a node dropped while it was pending: nothing to show.
         if T.Nodes (Index).Loading then
            Release (T, Index);
         end if;
         return;
      end if;
      Attach (T, Index, Children);
      T.Nodes (Index).Loaded := True;
      T.Nodes (Index).Loading := False;
      T.Nodes (Index).Has_Children := not Children.Is_Empty;
      Changed (T);
   end Replace_Children;

   function Same_Roots
     (T     : Tree;
      Roots : Entry_Seed_Vectors.Vector)
      return Boolean
   is
      Count : Natural := 0;
   begin
      for N of T.Nodes loop
         if N.Parent = 0 then
            Count := Count + 1;
            if N.Rank not in 1 .. Natural (Roots.Length)
              or else N.Path /= Roots (N.Rank).Path
              or else N.Name /= Roots (N.Rank).Name
            then
               return False;
            end if;
         end if;
      end loop;
      return Count = Natural (Roots.Length);
   end Same_Roots;

   procedure Set_Expanded
     (T        : in out Tree;
      Index    : Positive;
      Expanded : Boolean) is
   begin
      if not In_Range (T, Index) then
         return;
      end if;
      declare
         Target : Node := T.Nodes.Element (Index);
      begin
         Target.Expanded := Expanded;
         T.Nodes.Replace_Element (Index, Target);
      end;
      Changed (T);
   end Set_Expanded;

   procedure Set_Loading
     (T       : in out Tree;
      Index   : Positive;
      Loading : Boolean) is
   begin
      if In_Range (T, Index) and then T.Nodes (Index).Parent = Detached then
         --  A node dropped while its read was pending: its read failed.
         if T.Nodes (Index).Loading and then not Loading then
            Release (T, Index);
         end if;
         return;
      end if;
      if In_Range (T, Index) and then T.Nodes (Index).Loading /= Loading then
         T.Nodes (Index).Loading := Loading;
         --  Only the node's row changes: patched in place, not flattened
         --  again (a large expanded tree took tens of milliseconds).
         for Row of T.Rows loop
            if Row.Node_Index = Index then
               Row.Loading := Loading;
               exit;
            end if;
         end loop;
         declare
            Revision : Positive;
         begin
            Revisions.Next (Revision);
            T.Revision := Revision;
         end;
      end if;
   end Set_Loading;

   procedure Toggle_Expanded
     (T     : in out Tree;
      Index : Positive) is
   begin
      if not In_Range (T, Index) then
         return;
      end if;
      Set_Expanded (T, Index, not T.Nodes.Element (Index).Expanded);
   end Toggle_Expanded;

   --  The visible rows, flattened from the nodes.
   --
   --  @param T Tree to project.
   --  @return Visible rows in top-to-bottom display order.
   function Flatten
     (T : Tree)
      return Visible_Row_Vectors.Vector
   is
      Result : Visible_Row_Vectors.Vector;
   begin
      if T.Nodes.Is_Empty then
         return Result;
      end if;

      declare
         subtype Node_Range is Positive range T.Nodes.First_Index .. T.Nodes.Last_Index;
         type Link_Array is array (Node_Range) of Natural;
         type Link_Array_Access is access Link_Array;
         procedure Free is new Ada.Unchecked_Deallocation (Link_Array, Link_Array_Access);
         --  Children of each node as a linked list in attach order, built in
         --  one pass. Scanning every node per expanded node made a deeply
         --  expanded tree quadratic on every snapshot. On the heap: sized by
         --  the node count, three of them overflow a 1 MiB stack (Windows'
         --  main thread) at under 90,000 nodes.
         First_Child : Link_Array_Access := new Link_Array'[others => 0];
         Last_Child  : Link_Array_Access := new Link_Array'[others => 0];
         Next_Child  : Link_Array_Access := new Link_Array'[others => 0];

         First_Root  : Natural := 0;
         Last_Root   : Natural := 0;

         procedure Visit (Index : Positive);

         --  Visit First and the siblings linked after it in listing order,
         --  which a re-read can change for the ones it kept.
         procedure Visit_Siblings (First : Natural) is
            type Child_Array is array (Positive range <>) of Positive;
            function Before (Left, Right : Positive) return Boolean is
              (T.Nodes (Left).Rank < T.Nodes (Right).Rank);
            procedure Sort is new Ada.Containers.Generic_Array_Sort
              (Index_Type   => Positive,
               Element_Type => Positive,
               Array_Type   => Child_Array,
               "<"          => Before);
            --  On the heap: a folder can hold more subfolders than a small
            --  stack has room for.
            type Child_Array_Access is access Child_Array;
            procedure Free is new Ada.Unchecked_Deallocation (Child_Array, Child_Array_Access);
            Count   : Natural := 0;
            Child   : Natural := First;
            Ordered : Child_Array_Access;
         begin
            while Child /= 0 loop
               Count := Count + 1;
               Child := Next_Child (Child);
            end loop;
            Ordered := new Child_Array (1 .. Count);
            Child := First;
            for Slot of Ordered.all loop
               Slot := Child;
               Child := Next_Child (Child);
            end loop;
            Sort (Ordered.all);
            for Item of Ordered.all loop
               Visit (Item);
            end loop;
            Free (Ordered);
         exception
            when others =>
               Free (Ordered);
               raise;
         end Visit_Siblings;

         procedure Visit (Index : Positive) is
            N : Node renames T.Nodes (Index);
         begin
            if T.Searches_Left_Out and then Search_Name (To_String (N.Path)) /= "" then
               return;
            end if;
            Result.Append
              (Visible_Row'
                 (Node_Index   => Index,
                  Path         => N.Path,
                  Name         => N.Name,
                  Depth        => N.Depth,
                  Expanded     => N.Expanded,
                  Loaded       => N.Loaded,
                  Has_Children => N.Has_Children,
                  Loading      => N.Loading,
                  Is_Favorite  => False));
            if N.Expanded then
               Visit_Siblings (First_Child (Index));
            end if;
         end Visit;
      begin
         for Index in Node_Range loop
            declare
               Parent : constant Natural := T.Nodes (Index).Parent;
            begin
               if Parent in Node_Range then
                  if First_Child (Parent) = 0 then
                     First_Child (Parent) := Index;
                  else
                     Next_Child (Last_Child (Parent)) := Index;
                  end if;
                  Last_Child (Parent) := Index;
               elsif Parent = 0 then
                  if First_Root = 0 then
                     First_Root := Index;
                  else
                     Next_Child (Last_Root) := Index;
                  end if;
                  Last_Root := Index;
               end if;
            end;
         end loop;
         Visit_Siblings (First_Root);
         Free (First_Child);
         Free (Last_Child);
         Free (Next_Child);
      exception
         when others =>
            Free (First_Child);
            Free (Last_Child);
            Free (Next_Child);
            raise;
      end;
      return Result;
   end Flatten;

   --  After a change to the nodes: the rows flattened again, the revision
   --  moved.
   --
   --  @param T Tree just changed.

   procedure Changed (T : in out Tree) is
      Revision : Positive;
   begin
      T.Rows := Flatten (T);
      Revisions.Next (Revision);
      T.Revision := Revision;
   end Changed;

   function Visible_Rows
     (T : Tree)
      return Visible_Row_Vectors.Vector is (T.Rows);

   function Structure_Revision
     (T : Tree)
      return Natural is (T.Revision);

   function Visible_Row_Count
     (T : Tree)
      return Natural is (Natural (T.Rows.Length));

end Files.Folder_Tree;
