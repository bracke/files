with Files.Filter_Terms;
with Files.Folder_Tree;
with Files.Model.Filtering;
with Files.Settings.Saved_Searches;
separate (Files.Controller)
   function Change_Saved_Searches
     (Id            : Files.Commands.Settings_Command_Id;
      Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String)
      return Controller_Result
   is
      use type Files.Model.Prompt_Kind;
      use type Files.Filter_Terms.Search_Place;
      Asked   : constant Files.Model.Prompt_Kind := Files.Model.Command_Palette.Prompt_Of (Model);
      Updated : Files.Settings.Settings_Model := Settings;

      procedure Ask (Kind : Files.Model.Prompt_Kind; Suggested : String; Subject : String) is
         Taken : Files.Types.String_Vectors.Vector;
      begin
         for Name of Files.Settings.Saved_Searches.Names (Settings) loop
            if To_String (Name) /= Subject then
               Taken.Append (Name);
            end if;
         end loop;
         Files.Model.Command_Palette.Open_Search_Prompt (Model, Kind, Suggested, Subject, Taken);
         Files.Model.Set_Error (Model, "");
      end Ask;

      --  What the filter field and the search bar ask for now, sorted as
      --  the view is.
      function Asked_Search (Name : String) return Files.Settings.Saved_Search is
         Choice : constant Files.Filter_Terms.Choices := Files.Model.Filtering.Choices_Of (Model);
      begin
         return
           (Name      => To_Unbounded_String (Name),
            Folder    =>
              To_Unbounded_String
                (if Choice.Place = Files.Filter_Terms.Home_Folder and then Files.Model.Home_Path (Model) /= ""
                 then Files.Model.Home_Path (Model) else Files.Model.Current_Path (Model)),
            Words     => To_Unbounded_String (Files.Model.Filtering.Filter_Text (Model)),
            Choice    => Choice,
            Sorted    => True,
            Sort      => Files.Model.Sort_Field_Of (Model),
            Ascending => Files.Model.Sort_Is_Ascending (Model));
      end Asked_Search;
   begin
      if Id = Files.Commands.Save_Search_Command and then Asked /= Files.Model.Prompt_Save_Search then
         Ask (Files.Model.Prompt_Save_Search, Files.Model.Filtering.Filter_Text (Model), Subject => "");
         return Make_Result (Controller_Command_Executed, Id);
      elsif Id = Files.Commands.Rename_Saved_Search_Command and then Asked /= Files.Model.Prompt_Rename_Search then
         declare
            Name : constant String := Files.Model.Tree_Panel.Highlighted_Search (Model);
         begin
            if Files.Settings.Saved_Searches.Index_Of (Settings, Name) = 0 then
               return Make_Result (Controller_Ignored);
            end if;
            Ask (Files.Model.Prompt_Rename_Search, Name, Subject => Name);
            return Make_Result (Controller_Command_Executed, Id);
         end;
      elsif Id = Files.Commands.Remove_Saved_Search_Command then
         Files.Settings.Saved_Searches.Remove (Updated, Files.Model.Tree_Panel.Highlighted_Search (Model));
      elsif not Search_Name_Is_Chosen (Model) then
         return Make_Result (Controller_Ignored);
      else
         declare
            Name : constant String := Files.Model.Command_Palette.Typed_Name (Model);
         begin
            if Asked = Files.Model.Prompt_Save_Search then
               Files.Settings.Saved_Searches.Save (Updated, Asked_Search (Name));
            else
               Files.Settings.Saved_Searches.Rename
                 (Updated, Files.Model.Command_Palette.Prompt_Subject (Model), Name);
               Files.Model.Tree_Panel.Set_Cursor (Model, Files.Folder_Tree.Search_Node (Name));
            end if;
            Files.Model.Command_Palette.Close (Model);
         end;
      end if;
      return Apply_Settings_Change (Id, Model, Settings, Updated, Settings_Path);
   end Change_Saved_Searches;
