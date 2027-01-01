with Ada.Strings.Unbounded;
with Files.Controller.Operation_Commands;
with Files.Items;
with Files.Jobs.Helper_Modes;
with Files.Model.Network;
with Files.Model.Rename;
with Files.Operations.Editing;
with Files.Prompts;
separate (Files.Controller)
   function Answer_Prompt
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
      return Controller_Result
   is
      use type Files.Model.Prompt_Kind;
      use type Files.Prompts.Rename_Problem;
      Query : constant String := Files.Model.Command_Palette.Query (Model);
   begin
      case Files.Model.Command_Palette.Prompt_Of (Model) is
         when Files.Model.Prompt_Select_Matching =>
            if Query = "" or else Files.Model.Selection.Matching_Count (Model, Query) = 0 then
               return Make_Result (Controller_Ignored);
            end if;
            Files.Model.Command_Palette.Close (Model);
            Files.Model.Selection.Select_Matching (Model, Query);
            return Make_Result (Controller_Command_Executed, Files.Commands.Select_Matching_Command);
         when Files.Model.Prompt_Rename_Many =>
            declare
               Problem : Files.Prompts.Rename_Problem;
               Names   : constant Files.Types.String_Vectors.Vector :=
                 Files.Prompts.Renamed
                   (Files.Model.Rename.Selected_Names (Model), Query, Files.Model.Rename.Folder_Names (Model), Problem);
            begin
               if Problem /= Files.Prompts.No_Problem then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               --  The usual rename of the selection, each field given its
               --  new name, committed at once: one undo, the same errors.
               if not Files.Model.Rename.Is_Active (Model) then
                  Files.Model.Rename.Toggle (Model);
               end if;
               Files.Model.Rename.Set_Texts (Model, Names);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Rename_Many_Command,
                  Files.Operations.Editing.Commit_Rename (Model, Settings));
            end;
         when Files.Model.Prompt_Connect_Server =>
            declare
               --  Row 1 is what was typed; row 1 + N the Nth server known.
               Known   : constant Files.Types.String_Vectors.Vector := Files.Model.Network.Known_Servers (Model);
               Id      : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
               Address : constant String :=
                 (if Id >= 2 and then Id - 1 <= Natural (Known.Length)
                  then Ada.Strings.Unbounded.To_String (Known (Id - 1))
                  else Files.Prompts.Server_Address (Query));
            begin
               if Address = "" then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               Files.Model.Network.Request_Connection (Model, Address);
               return Make_Result (Controller_Command_Executed, Files.Commands.Connect_To_Server_Command);
            end;
         when Files.Model.Prompt_Save_Search | Files.Model.Prompt_Rename_Search =>
            --  Carried out as the settings command it is, which reads the
            --  name from the prompt still open and closes it.
            if not Search_Name_Is_Chosen (Model) then
               return Make_Result (Controller_Ignored);
            end if;
            return Make_Result
              (Controller_Needs_Settings_Path,
               (if Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Save_Search
                then Files.Commands.Save_Search_Command else Files.Commands.Rename_Saved_Search_Command));
         when Files.Model.Prompt_Password =>
            if Query = "" or else Query'Length > Files.Jobs.Helper_Modes.Max_Secret then
               return Make_Result (Controller_Ignored);
            end if;
            declare
               Archives : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Protected_Archives (Model);
               Entry_Name : constant String := Files.Model.Command_Palette.Protected_Entry (Model);
            begin
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Extract_Archive_Command,
                  Operation_Commands.Extract_Archives (Model, Settings, Archives, Query, Entry_Name));
            end;
         when Files.Model.Prompt_Extract_Entry =>
            declare
               Archive : constant Files.Items.Item_Vectors.Vector := Files.Model.Command_Palette.Entry_Archive (Model);
               Id      : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
               Names   : constant Files.Types.String_Vectors.Vector :=
                 (if Id = 0 then Files.Types.String_Vectors.Empty_Vector
                  else Files.Model.Command_Palette.Matching_Entries (Model, Limit => Id));
            begin
               if Id = 0 or else Natural (Names.Length) < Id then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.Extract_Entry_Command,
                  Operation_Commands.Extract_Archives
                    (Model, Settings, Archive, Entry_Name => Ada.Strings.Unbounded.To_String (Names (Id))));
            end;
         when Files.Model.Prompt_Template =>
            declare
               Templates : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Templates (Model);
               Id        : constant Natural := Files.Model.Command_Palette.Selected_Id (Model);
            begin
               if Id not in 1 .. Templates.Last_Index then
                  return Make_Result (Controller_Ignored);
               end if;
               Files.Model.Command_Palette.Close (Model);
               return Make_Result
                 (Controller_Command_Executed, Files.Commands.New_From_Template_Command,
                  Operation_Commands.New_From_Template
                    (Model, Settings, Files.Items.Item_Vectors.To_Vector (Templates (Id), 1)));
            end;
         when Files.Model.No_Prompt =>
            return Make_Result (Controller_Ignored);
      end case;
   end Answer_Prompt;
