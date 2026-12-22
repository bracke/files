with Files.Model.Expansion;
with Files.Operations.Tree;

separate (Files.Controller)
function Step_In_Tree
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Right    : Boolean)
   return Controller_Result
is
   use type Files.Types.Item_Kind;
   Index : constant Natural := Files.Model.Selection.Selected_Index (Model);
begin
   if Index not in 1 .. Files.Model.Visible_Count (Model) then
      return Make_Result (Controller_Ignored);
   end if;
   declare
      Item   : constant Files.Items.Directory_Item := Files.Model.Visible_Item (Model, Index);
      Path   : constant String := Ada.Strings.Unbounded.To_String (Item.Full_Path);
      Folder : constant Boolean := Item.Kind = Files.Types.Directory_Item;
      Open   : constant Boolean := Folder and then Files.Model.Expansion.Is_Expanded (Model, Path);
   begin
      if Right then
         if Folder and then not Open then
            Files.Operations.Tree.Open_In_Place (Model, Settings, Path);
            return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Empty_Operation);
         elsif Open
           and then Index < Files.Model.Visible_Count (Model)
           and then Files.Model.Visible_Item (Model, Index + 1).Depth > Item.Depth
         then
            --  Into its first item; an open folder with none keeps the
            --  selection rather than handing it to the next one.
            Files.Model.Selection.Select_Visible (Model, Index + 1);
            return Make_Result (Controller_Selection_Moved);
         end if;
      elsif Open then
         Files.Model.Expansion.Collapse (Model, Path);
         return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Empty_Operation);
      elsif Item.Depth > 0 then
         --  To the folder it is in: the nearest row above it a level up.
         for Above in reverse 1 .. Index - 1 loop
            if Files.Model.Visible_Item (Model, Above).Depth < Item.Depth then
               Files.Model.Selection.Select_Visible (Model, Above);
               return Make_Result (Controller_Selection_Moved);
            end if;
         end loop;
      end if;
      return Make_Result (Controller_Ignored);
   end;
end Step_In_Tree;
