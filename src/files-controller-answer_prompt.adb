with Ada.Strings.Unbounded;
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
         when Files.Model.No_Prompt =>
            return Make_Result (Controller_Ignored);
      end case;
   end Answer_Prompt;
