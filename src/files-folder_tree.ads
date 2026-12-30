with Ada.Containers.Vectors;

with Files.Types;

--  Pure lazy-loading folder-tree model for the collapsible tree sidebar.
--
--  The tree is a flat list of directory nodes, each remembering its parent, so
--  the structure can be built incrementally and flattened to an ordered list of
--  visible rows without any recursive container types. Nodes are seeded from
--  root locations, then children (subdirectories only) are attached each time
--  a node is expanded, through Replace_Children, which keeps the nodes of
--  children it already holds (matched by path) so a re-read neither grows the
--  tree nor loses an expanded subtree. This package performs no filesystem
--  access: Operations.Tree reads a node's subdirectories (Load_Tree_Children;
--  in the window the window layer reads them off the UI thread) and hands
--  them in (Apply_Tree_Children, through Model.Tree_Panel.Set_Children),
--  keeping the logic here headless and unit-testable.
package Files.Folder_Tree is
   subtype UString is Files.Types.UString;

   type Tree is private;

   --  A node identity supplied when seeding roots or attaching children.
   type Entry_Seed is record
      Path : UString;
      Name : UString;
   end record;

   package Entry_Seed_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Entry_Seed);

   --  One row in the flattened, currently visible projection of the tree.
   type Visible_Row is record
      Node_Index   : Positive := 1;
      Path         : UString;
      Name         : UString;
      Depth        : Natural := 0;
      Expanded     : Boolean := False;
      Loaded       : Boolean := False;
      Has_Children : Boolean := False;
      --  Its children are being read (Set_Loading): the panel says so.
      Loading      : Boolean := False;
      --  A favorite, whose icon has the star. The tree knows no favorites:
      --  the snapshot marks the rows it takes.
      Is_Favorite  : Boolean := False;
   end record;

   package Visible_Row_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Visible_Row);

   --  A saved search among the roots stands under a path no folder has.
   --
   --  @param Name The search's name.
   --  @return Its node's path.
   function Search_Node (Name : String) return String;

   --  @param Path A node's path.
   --  @return The name of the saved search the node is, "" for a folder.
   function Search_Name (Path : String) return String;

   --  Show the saved searches among the roots, or, while a folder is chosen
   --  in the tree, leave them out of its rows.
   --
   --  @param T Tree to update.
   --  @param Shown Whether they are shown, as they are at first.
   procedure Show_Searches (T : in out Tree; Shown : Boolean);

   --  Replace all nodes with a fresh set of root nodes at depth zero.
   --
   --  @param T Tree to seed.
   --  @param Roots Root locations shown at the top of the tree.
   procedure Seed
     (T     : in out Tree;
      Roots : Entry_Seed_Vectors.Vector);

   --  Put Roots in place of the tree's roots. One already there under the
   --  same path keeps its node, with its subtree and whether it is expanded.
   --
   --  @param T Tree to update.
   --  @param Roots Root locations shown at the top of the tree now.
   procedure Replace_Roots
     (T     : in out Tree;
      Roots : Entry_Seed_Vectors.Vector);

   --  Return whether the tree has been seeded with root nodes.
   --
   --  @param T Tree to inspect.
   --  @return True once Seed has run at least once.
   function Is_Seeded
     (T : Tree)
      return Boolean;

   --  Return the number of nodes currently held by the tree.
   --
   --  @param T Tree to inspect.
   --  @return Total node count including collapsed descendants.
   function Node_Count
     (T : Tree)
      return Natural;

   --  Return a node's absolute directory path.
   --
   --  @param T Tree to inspect.
   --  @param Index One-based node index.
   --  @return Node path, or an empty string when Index is out of range.
   function Node_Path
     (T     : Tree;
      Index : Positive)
      return String;

   --  Return whether a node is still in the tree: not one a read of its
   --  parent dropped (its slot kept only while its own read is pending).
   --
   --  @param T Tree to inspect.
   --  @param Index One-based node index.
   --  @return True when Index is in range and attached to the tree.
   function Node_Is_Attached
     (T     : Tree;
      Index : Positive)
      return Boolean;

   --  Return whether a node is currently expanded.
   --
   --  @param T Tree to inspect.
   --  @param Index One-based node index.
   --  @return True when the node shows its children.
   function Node_Is_Expanded
     (T     : Tree;
      Index : Positive)
      return Boolean;

   --  Attach Children to node Index in place of any it had: a node read
   --  again shows what its folder holds now. A child already attached under
   --  the same path keeps its node, its loaded subtree and its expanded state,
   --  so expanding a folder again does not grow the tree. Children that are
   --  gone are detached, not removed, so every node index stays what it was (a
   --  click keyed on one cannot land on another node).
   --
   --  @param T Tree to update.
   --  @param Index One-based node index.
   --  @param Children Its direct subdirectories now.
   procedure Replace_Children
     (T        : in out Tree;
      Index    : Positive;
      Children : Entry_Seed_Vectors.Vector);

   --  Whether the tree's roots are Roots, in order.
   --
   --  @param T Tree to inspect.
   --  @param Roots Root locations to compare with.
   --  @return True when the tree was seeded with exactly these.
   function Same_Roots
     (T     : Tree;
      Roots : Entry_Seed_Vectors.Vector)
      return Boolean;

   --  Set a node's expanded flag.
   --
   --  @param T Tree to update.
   --  @param Index One-based node index.
   --  @param Expanded New expanded state.
   procedure Set_Expanded
     (T        : in out Tree;
      Index    : Positive;
      Expanded : Boolean);

   --  Mark a node's children as being read, or no longer; Replace_Children
   --  ends it too.
   --
   --  @param T Tree to update.
   --  @param Index One-based node index.
   --  @param Loading Whether its children are being read.
   procedure Set_Loading
     (T       : in out Tree;
      Index   : Positive;
      Loading : Boolean);

   --  Flip a node's expanded flag.
   --
   --  @param T Tree to update.
   --  @param Index One-based node index.
   procedure Toggle_Expanded
     (T     : in out Tree;
      Index : Positive);

   --  Flatten the tree into its ordered list of currently visible rows.
   --
   --  Roots are visited in seed order; a node's children are visited, in the
   --  order they were attached, only when the node is expanded, so collapsing a
   --  node hides its whole subtree.
   --
   --  @param T Tree to project.
   --  @return Visible rows in top-to-bottom display order.
   function Visible_Rows
     (T : Tree)
      return Visible_Row_Vectors.Vector;

   --  Count the rows Visible_Rows would return, without building them.
   --
   --  @param T Tree to inspect.
   --  @return Number of currently visible rows.
   function Visible_Row_Count
     (T : Tree)
      return Natural;

   --  Moved by every change to what Visible_Rows returns (Seed,
   --  Replace_Roots, Replace_Children, an expand or collapse), so a reader can keep the rows
   --  it took while this stands. The rows are flattened once a change, not
   --  on every read: a snapshot, a scroll clamp and an arrow key all ask.
   --
   --  @param T Tree to inspect.
   --  @return The tree's structure revision.
   function Structure_Revision
     (T : Tree)
      return Natural;

private
   type Node is record
      Path         : UString;
      Name         : UString;
      Depth        : Natural := 0;
      Parent       : Natural := 0;
      Expanded     : Boolean := False;
      Loaded       : Boolean := False;
      Has_Children : Boolean := True;
      Loading      : Boolean := False;
      Rank         : Natural := 0;
      --  Position among its siblings: a child kept across a re-read keeps its
      --  node (and subtree) but takes the place the new listing gives it.
   end record;

   package Node_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Node);

   package Slot_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Positive);

   type Tree is record
      Nodes    : Node_Vectors.Vector;
      --  Slots of nodes a re-read dropped (with their subtrees), taken again
      --  before Nodes grows: a folder whose subfolders keep changing reuses
      --  its slots instead of growing the tree for the whole session.
      Free     : Slot_Vectors.Vector;
      Seeded   : Boolean := False;
      Searches_Left_Out : Boolean := False;
      --  Visible_Rows as of the last change, and that change's number.
      Rows     : Visible_Row_Vectors.Vector;
      Revision : Natural := 0;
   end record;

end Files.Folder_Tree;
