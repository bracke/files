separate (Files.Controller)
   function Reveal_Selected_Item
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      Items : constant Files.Items.Item_Vectors.Vector :=
        Files.Model.Selection.Selected_Items (Model, Limit => 2);
   begin
      if Natural (Items.Length) /= 1 then
         return Make_Result (Controller_Ignored, Files.Commands.Open_Containing_Folder_Command);
      end if;

      declare
         Path   : constant String := To_String (Items.First_Element.Full_Path);
         Parent : constant String := Files.IO.Fs_Primitives.Parent_Directory (Path);
      begin
         if Parent = ""
           or else (Parent = Files.Model.Current_Path (Model)
                    and then not Files.Model.Filtering.Search_Results_Are_Active (Model)
                    and then not Files.Model.Recent.In_Recent_View (Model))
         then
            --  Already listing the containing folder (or no parent): nothing
            --  to do. Search results rooted there, or the Recent view, are
            --  not that listing: the folder is opened with the item selected.
            return Make_Result (Controller_Command_Executed, Files.Commands.Open_Containing_Folder_Command);
         end if;
         return Make_Result
           (Controller_Command_Executed,
            Files.Commands.Open_Containing_Folder_Command,
            Files.Operations.Navigation.Navigate_And_Select (Model, Settings, Path));
      end;
   end Reveal_Selected_Item;
