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

end Files.File_System.Git_Marks;
