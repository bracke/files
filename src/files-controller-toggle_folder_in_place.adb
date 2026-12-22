with Files.Model.Expansion;
with Files.Operations.Tree;

separate (Files.Controller)
function Toggle_Folder_In_Place
  (Model         : in out Files.Model.Window_Model;
   Settings      : Files.Settings.Settings_Model;
   Visible_Index : Natural)
   return Controller_Result
is
   use type Files.Types.Item_Kind;
begin
   if not Files.Model.Expansion.Allowed (Model)
     or else Files.Model.Input_Owning_Overlay_Is_Open (Model)
     or else Visible_Index not in 1 .. Files.Model.Visible_Count (Model)
   then
      return Make_Result (Controller_Ignored);
   end if;
   declare
      Item : constant Files.Items.Directory_Item := Files.Model.Visible_Item (Model, Visible_Index);
      Path : constant String := Ada.Strings.Unbounded.To_String (Item.Full_Path);
   begin
      if Item.Kind /= Files.Types.Directory_Item then
         return Make_Result (Controller_Ignored);
      end if;
      if Files.Model.Expansion.Is_Expanded (Model, Path) then
         Files.Model.Expansion.Collapse (Model, Path);
      else
         Files.Operations.Tree.Open_In_Place (Model, Settings, Path);
      end if;
      return Make_Result (Controller_Command_Executed, Files.Commands.No_Command, Empty_Operation);
   end;
end Toggle_Folder_In_Place;
