with Files.Types;

--  Test seam of Files.Paste: the conflict search and the resolution with
--  the naming rules given one by one, as the suite builds its cases.
package Files.Paste.Testing is

   --  The private Next_Unresolved_Conflict, rules given one by one.
   --
   --  @param Items Work-list.
   --  @param Policy Batch-wide policy.
   --  @param Overrides Per-item overrides (may be empty).
   --  @param Existing Full destination paths known to exist.
   --  @param After Only items with index greater than After are considered.
   --  @param Fold_Names Whether the destination folds case.
   --  @return One-based index of the next unresolved conflict, or 0 when none.
   function Next_Unresolved_Conflict
     (Items      : Work_Item_Vectors.Vector;
      Policy     : Conflict_Policy;
      Overrides  : Item_Decision_Vectors.Vector;
      Existing   : Files.Types.String_Vectors.Vector;
      After      : Natural := 0;
      Fold_Names : Boolean := False)
      return Natural;

   --  The private Resolve, rules given one by one.
   --
   --  @param Items Work-list.
   --  @param Policy Batch-wide policy.
   --  @param Overrides Per-item overrides (may be empty).
   --  @param Existing Full destination paths known to exist.
   --  @param Fold_Names Whether the destination folds case.
   --  @param Name_Limit How long a name the destination stores.
   --  @return One resolved action per work item, in order.
   function Resolve
     (Items      : Work_Item_Vectors.Vector;
      Policy     : Conflict_Policy;
      Overrides  : Item_Decision_Vectors.Vector;
      Existing   : Files.Types.String_Vectors.Vector;
      Fold_Names : Boolean := False;
      Name_Limit : Hostkit.Fs.Leaf_Name_Limit := Files.Leaf_Names.Default_Limit)
      return Resolved_Action_Vectors.Vector;

end Files.Paste.Testing;
