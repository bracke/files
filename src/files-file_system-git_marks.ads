with Files.Items;

--  Each item's state in the git repository whose work tree holds its
--  folder, as a file manager marks it: changed, added, new (untracked),
--  ignored or in conflict. The repository is read with versionlib
--  (Version.Status), not the git program.
package Files.File_System.Git_Marks is

   --  Set the Git field of each of Items, the entries of Folder, from the
   --  status of the work tree that holds Folder: a file's own state; a
   --  folder's, the strongest of what it holds (ignored only when the folder
   --  itself is). Outside any work tree, or when the repository cannot be
   --  read, the items are left unmarked.
   --
   --  @param Items The folder's entries; their names are matched.
   --  @param Folder The folder's full path.
   procedure Mark (Items : in out Files.Items.Item_Vectors.Vector; Folder : String);

   --  What tells whether the repository Folder lies in moved on (a commit,
   --  an add, a checkout), which marks its files anew though none changed:
   --  its index, its HEAD and HEAD's log, as last written. A look at a few
   --  file names, not a read of the repository.
   --
   --  @param Folder A folder's full path.
   --  @return The state, compared for equality alone; "" outside any work
   --    tree, or when it cannot be told.
   function State_Of (Folder : String) return String;

end Files.File_System.Git_Marks;
