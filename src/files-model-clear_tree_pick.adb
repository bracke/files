separate (Files.Model)
procedure Clear_Tree_Pick
  (Model : in out Window_Model) is
begin
   Touch_Header (Model);
   Model.Tree_Pick := (others => <>);
   Files.Folder_Tree.Show_Searches (Model.Tree_Panel.Tree, Shown => True);
end Clear_Tree_Pick;
