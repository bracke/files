with Files_Suite.Support.Timing;

separate (Files_Suite.Tree)
   --  Dropping children a re-read no longer lists used to find each dropped
   --  node's children by scanning every node: a subtree of S nodes in a tree
   --  of N cost S x N, and V vanished children V x N, on the window thread
   --  (a folder of 40,000 subfolders trashed and its parent read again froze
   --  the window for seconds). Each re-read now indexes the children once.
   procedure Test_Tree_Drops_Large_Subtrees (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      package Timing renames Files_Suite.Support.Timing;
      Count : constant := 40_000;

      function Seed_Of (Path, Name : String) return Files.Folder_Tree.Entry_Seed is
        (Files.Folder_Tree.Entry_Seed'(Path => To_Unbounded_String (Path), Name => To_Unbounded_String (Name)));

      function Seeds (Prefix : String; Number : Natural) return Files.Folder_Tree.Entry_Seed_Vectors.Vector is
         Result : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      begin
         for Index in 1 .. Number loop
            declare
               Name : constant String := Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Left);
            begin
               Result.Append (Seed_Of (Prefix & "/" & Name, Name));
            end;
         end loop;
         return Result;
      end Seeds;

      function Rows_Of (Of_Tree : Files.Folder_Tree.Tree) return String is
         Result : Unbounded_String;
      begin
         for R of Files.Folder_Tree.Visible_Rows (Of_Tree) loop
            Append (Result, R.Name & ";");
         end loop;
         return To_String (Result);
      end Rows_Of;

      Root : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
   begin
      Root.Append (Seed_Of ("/r", "r"));

      --  Many vanished children: r holds 40,000 subfolders, then none.
      declare
         Wide  : Files.Folder_Tree.Tree;
         Start : Timing.Instant;
      begin
         Files.Folder_Tree.Seed (Wide, Root);
         Files.Folder_Tree.Set_Expanded (Wide, 1, True);
         Files.Folder_Tree.Replace_Children (Wide, 1, Seeds ("/r", Count));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Wide), Count + 1, "every subfolder has its node");
         Start := Timing.Now;
         Files.Folder_Tree.Replace_Children (Wide, 1, Seeds ("/r", 0));
         Timing.Assert_Within (Start, Timing.Scaled (2.0), "dropping 40,000 vanished children");
         Files_Suite.Support.Assert_Equal (Rows_Of (Wide), "r;", "none of them is shown");
         for Index in 2 .. Count + 1 loop
            Assert (not Files.Folder_Tree.Node_Is_Attached (Wide, Index), "a vanished child is detached");
         end loop;
         Files.Folder_Tree.Replace_Children (Wide, 1, Seeds ("/r", 3));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Wide), Count + 1, "new children take the dropped nodes' slots");
         Files_Suite.Support.Assert_Equal (Rows_Of (Wide), "r;1;2;3;", "and show");
      end;

      --  One large subtree: r/big holds 40,000 subfolders, the first hundred
      --  read and holding one of their own; big then vanishes from r.
      declare
         Deep  : Files.Folder_Tree.Tree;
         Start : Timing.Instant;
         Keep  : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      begin
         Files.Folder_Tree.Seed (Deep, Root);
         Files.Folder_Tree.Set_Expanded (Deep, 1, True);
         Keep.Append (Seed_Of ("/r/big", "big"));
         Keep.Append (Seed_Of ("/r/small", "small"));
         Files.Folder_Tree.Replace_Children (Deep, 1, Keep);
         Files.Folder_Tree.Replace_Children (Deep, 2, Seeds ("/r/big", Count));
         for Index in 4 .. 103 loop
            Files.Folder_Tree.Replace_Children
              (Deep, Index, Seeds (Files.Folder_Tree.Node_Path (Deep, Index), 1));
         end loop;
         Files.Folder_Tree.Set_Expanded (Deep, 3, True);
         Files.Folder_Tree.Replace_Children (Deep, 3, Seeds ("/r/small", 2));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Deep), Count + 105, "the subtree has its nodes");
         Keep.Delete_First;
         Start := Timing.Now;
         Files.Folder_Tree.Replace_Children (Deep, 1, Keep);
         Timing.Assert_Within (Start, Timing.Scaled (2.0), "dropping a subtree of 40,100 nodes");
         Files_Suite.Support.Assert_Equal
           (Rows_Of (Deep), "r;small;1;2;", "the vanished subtree is gone, the kept one stays expanded");
         for Index in 2 .. Count + 103 loop
            if Index /= 3 then
               Assert (not Files.Folder_Tree.Node_Is_Attached (Deep, Index), "every node under big is detached");
            end if;
         end loop;
      end;
   end Test_Tree_Drops_Large_Subtrees;
