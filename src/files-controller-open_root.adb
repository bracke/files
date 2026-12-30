separate (Files.Controller)
   function Open_Root
     (Model      : in out Files.Model.Window_Model;
      Settings   : Files.Settings.Settings_Model;
      Root_Index : Positive)
      return Controller_Result is
   begin
      Files.Model.Root_Selector.Set_Selected_Index (Model, Root_Index);
      declare
         Path : constant String := Files.Model.Root_Selector.Path (Model, Root_Index);
         Kind : constant Files.File_System_Types.Root_Kind :=
           Files.Model.Root_Selector.Kind (Model, Root_Index);
      begin
         if Kind = Files.File_System_Types.Root_Search then
            return Open_Saved_Search
              (Model, Settings, To_String (Files.Model.Root_Selector.Entry_At (Model, Root_Index).Name));
         end if;
         --  A favorite may target a file or a stale path; ordinary roots are
         --  always directories and take the direct navigation path.
         if Kind = Files.File_System_Types.Root_Favorite then
            case Files.Operations.Tree.Classify_Favorite (Path) is
               when Files.Operations.Tree.Favorite_Stale =>
                  --  Broken favorite: skip the click without raising so a stale
                  --  entry can never crash the selector.
                  return Make_Result (Controller_Ignored);
               when Files.Operations.Tree.Favorite_File =>
                  --  The folder opens with the file selected.
                  declare
                     Operation : constant Files.Operation_Results.Operation_Result :=
                       Files.Operations.Navigation.Navigate_And_Select (Model, Settings, Path);
                  begin
                     return Make_Result
                       ((if Operation.Status = Files.Operation_Results.Operation_Disabled
                         then Controller_Ignored
                         else Controller_Command_Executed),
                        Files.Commands.Open_Selected_Root_Command,
                        Operation);
                  end;
               when Files.Operations.Tree.Favorite_Folder =>
                  null;
            end case;
         end if;

         declare
            Operation : constant Files.Operation_Results.Operation_Result :=
              Files.Operations.Navigation.Select_Root (Model, Settings, Path);
         begin
            return Make_Result (Controller_Command_Executed, Files.Commands.Open_Selected_Root_Command, Operation);
         end;
      end;
   end Open_Root;
