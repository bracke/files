package body Files.Paste.Testing is

   function Next_Unresolved_Conflict
     (Items      : Work_Item_Vectors.Vector;
      Policy     : Conflict_Policy;
      Overrides  : Item_Decision_Vectors.Vector;
      Existing   : Files.Types.String_Vectors.Vector;
      After      : Natural := 0;
      Fold_Names : Boolean := False)
      return Natural renames Files.Paste.Next_Unresolved_Conflict;

   function Resolve
     (Items      : Work_Item_Vectors.Vector;
      Policy     : Conflict_Policy;
      Overrides  : Item_Decision_Vectors.Vector;
      Existing   : Files.Types.String_Vectors.Vector;
      Fold_Names : Boolean := False;
      Name_Limit : Hostkit.Fs.Leaf_Name_Limit := Files.Leaf_Names.Default_Limit)
      return Resolved_Action_Vectors.Vector renames Files.Paste.Resolve;

end Files.Paste.Testing;
