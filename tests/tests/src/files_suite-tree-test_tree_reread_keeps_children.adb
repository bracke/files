separate (Files_Suite.Tree)
   --  Expanding a folder again re-reads it, and every re-read used to append
   --  a fresh node per child: a tree browsed for a while grew without bound
   --  and every expanded subfolder collapsed. A child still there keeps its
   --  node, its subtree and its expanded state, and takes its new place.
   procedure Test_Tree_Reread_Keeps_Children (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Ada.Strings.Unbounded;
      Tree : Files.Folder_Tree.Tree;

      function Seeds (Names : String) return Files.Folder_Tree.Entry_Seed_Vectors.Vector is
         Result : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      begin
         for Name of Names loop
            Result.Append
              (Files.Folder_Tree.Entry_Seed'
                 (Path => To_Unbounded_String ("/r/" & Name), Name => To_Unbounded_String ([Name])));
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

      function Rows return String is (Rows_Of (Tree));

      Root : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
   begin
      Root.Append
        (Files.Folder_Tree.Entry_Seed'(Path => To_Unbounded_String ("/r"), Name => To_Unbounded_String ("r")));
      Files.Folder_Tree.Seed (Tree, Root);
      Files.Folder_Tree.Replace_Children (Tree, 1, Seeds ("ab"));
      Files.Folder_Tree.Set_Expanded (Tree, 1, True);
      Files.Folder_Tree.Replace_Children (Tree, 2, Seeds ("x"));
      Files.Folder_Tree.Set_Expanded (Tree, 2, True);
      Files_Suite.Support.Assert_Equal (Rows, "r;a;x;b;", "the first reads attach the children");

      for Round in 1 .. 20 loop
         Files.Folder_Tree.Replace_Children (Tree, 1, Seeds ("ab"));
      end loop;
      Files_Suite.Support.Assert_Equal
        (Files.Folder_Tree.Node_Count (Tree), 4, "re-reading the same folder adds no nodes");
      Files_Suite.Support.Assert_Equal (Rows, "r;a;x;b;", "and an expanded subfolder stays expanded");

      Files.Folder_Tree.Replace_Children (Tree, 1, Seeds ("bac"));
      Files_Suite.Support.Assert_Equal
        (Rows, "r;b;a;x;c;", "kept children take the new listing's order, a new one is added");
      Files_Suite.Support.Assert_Equal (Files.Folder_Tree.Node_Count (Tree), 5, "only the new child is a new node");

      Files.Folder_Tree.Replace_Children (Tree, 1, Seeds ("a"));
      Files_Suite.Support.Assert_Equal (Rows, "r;a;x;", "a child that is gone is no longer shown");

      --  x read while empty loses its expander; once its parent is read again
      --  it offers one, so a subfolder made since can be reached.
      Files.Folder_Tree.Replace_Children (Tree, 4, Seeds (""));
      Assert (not Files.Folder_Tree.Visible_Rows (Tree).Element (3).Has_Children, "an empty folder has no expander");
      Files.Folder_Tree.Replace_Children (Tree, 2, Seeds ("x"));
      Assert
        (Files.Folder_Tree.Visible_Rows (Tree).Element (3).Has_Children,
         "re-reading its parent gives a once-empty folder its expander back");

      --  Subfolders that keep changing (build output, temporary folders)
      --  reuse the slots of the ones gone, with their subtrees: re-reading
      --  them for a whole session keeps the tree its listed size.
      declare
         Churn : Files.Folder_Tree.Tree;
      begin
         Files.Folder_Tree.Seed (Churn, Root);
         Files.Folder_Tree.Set_Expanded (Churn, 1, True);
         for Round in 1 .. 200 loop
            declare
               Name : constant Character := Character'Val (Character'Pos ('l') + Round mod 14);
            begin
               Files.Folder_Tree.Replace_Children (Churn, 1, Seeds ("k" & Name));
               --  The new one is read, expanded and shows a child of its own.
               for Index in 1 .. Files.Folder_Tree.Node_Count (Churn) loop
                  if Files.Folder_Tree.Node_Path (Churn, Index) = "/r/" & Name then
                     Files.Folder_Tree.Replace_Children (Churn, Index, Seeds ("z"));
                     Files.Folder_Tree.Set_Expanded (Churn, Index, True);
                  end if;
               end loop;
               declare
                  Shown : Unbounded_String;
               begin
                  for R of Files.Folder_Tree.Visible_Rows (Churn) loop
                     Append (Shown, R.Name & ";");
                  end loop;
                  Files_Suite.Support.Assert_Equal
                    (To_String (Shown), "r;k;" & Name & ";z;", "a churned folder shows just what it now holds");
               end;
            end;
         end loop;
         Assert
           (Files.Folder_Tree.Node_Count (Churn) <= 6,
            "two hundred churning re-reads reuse the dropped nodes' slots:"
            & Files.Folder_Tree.Node_Count (Churn)'Image);
      end;

      --  A child dropped while its own read is pending keeps its slot until
      --  that read lands, so the read never fills another folder's node.
      declare
         Pend : Files.Folder_Tree.Tree;
      begin
         Files.Folder_Tree.Seed (Pend, Root);
         Files.Folder_Tree.Set_Expanded (Pend, 1, True);
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("p"));
         Files.Folder_Tree.Set_Loading (Pend, 2, True);
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("q"));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Path (Pend, 3), "/r/q", "the new child does not take a slot whose read is pending");
         Files.Folder_Tree.Replace_Children (Pend, 2, Seeds ("s"));
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("t"));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Pend), 3, "once its read lands the dropped slot is taken again");
         Files_Suite.Support.Assert_Equal (Rows_Of (Pend), "r;t;", "and the landed read shows nothing");
      end;

      --  A child dropped while its read is pending, whose read then fails:
      --  its slot is let go then, and the next children take it.
      declare
         Pend : Files.Folder_Tree.Tree;
      begin
         Files.Folder_Tree.Seed (Pend, Root);
         Files.Folder_Tree.Set_Expanded (Pend, 1, True);
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("p"));
         Files.Folder_Tree.Set_Loading (Pend, 2, True);
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("q"));
         Assert (not Files.Folder_Tree.Node_Is_Attached (Pend, 2), "the dropped child is no longer in the tree");
         Files.Folder_Tree.Set_Loading (Pend, 2, False);
         Files.Folder_Tree.Replace_Children (Pend, 1, Seeds ("t"));
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Path (Pend, 2), "/r/t", "a failed read's dropped slot is taken again");
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Pend), 3, "and the tree does not grow past it");
         Files_Suite.Support.Assert_Equal (Rows_Of (Pend), "r;t;", "and the new child shows");
      end;

      --  At scale: a folder of 1,000 subfolders expanded 50 times.
      declare
         Big      : Files.Folder_Tree.Tree;
         Children : Files.Folder_Tree.Entry_Seed_Vectors.Vector;
      begin
         Files.Folder_Tree.Seed (Big, Root);
         for Index in 1 .. 1_000 loop
            Children.Append
              (Files.Folder_Tree.Entry_Seed'
                 (Path => To_Unbounded_String ("/r/" & Index'Image), Name => To_Unbounded_String (Index'Image)));
         end loop;
         for Round in 1 .. 50 loop
            Files.Folder_Tree.Replace_Children (Big, 1, Children);
         end loop;
         Files_Suite.Support.Assert_Equal
           (Files.Folder_Tree.Node_Count (Big), 1_001, "fifty re-reads of 1,000 subfolders keep 1,001 nodes");
      end;
   end Test_Tree_Reread_Keeps_Children;
