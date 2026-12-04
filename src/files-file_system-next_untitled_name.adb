with Files.Leaf_Names;
separate (Files.File_System)
function Next_Untitled_Name
  (Directory_Path : String)
   return String is
begin
   --  "untitled.txt", then "untitled 2.txt" ... as a paste numbers a name.
   return First_Free_Leaf (Directory_Path, "untitled", "txt", Files.Leaf_Names.Spaced_Number'Access);
exception
   when Swallowed : others =>
      --  None free, or one that cannot be looked at: the plain name, which
      --  the create makes exclusively -- never one in use.
      Files.Diagnostics.Note (Swallowed, "Files.File_System");
      return "untitled.txt";
end Next_Untitled_Name;
