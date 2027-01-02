with Files.Model.Jobs;
with Hostkit.Fs;
separate (Files.Operations.Paste)
function Bring_Up_To_Date
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Left     : String;
   Right    : String;
   Found    : Files.Folder_Differences.Comparison;
   Way      : Files.Folder_Differences.Direction)
   return Operation_Result
is
   use Files.Folder_Differences;
   Actions : Files.Paste.Resolved_Action_Vectors.Vector;
begin
   if Files.Model.Jobs.Foreground_Job_Is_Active (Model)
     or else Files.Model.Pasting.Conflict_Is_Active (Model)
     or else Copied_Count (Found, Way) = 0
   then
      return Make_Result (Operation_Disabled, Path => Right);
   end if;
   for Item of Found.Entries loop
      if Is_Copied (Item.Kind, Way) then
         declare
            In_Left  : constant String := Hostkit.Fs.Join (Left, To_String (Item.Path));
            In_Right : constant String := Hostkit.Fs.Join (Right, To_String (Item.Path));
            To_Right : constant Boolean := Item.Kind in Only_Left | Left_Newer;
         begin
            Actions.Append
              (Files.Paste.Resolved_Action'
                 (Source_Path => To_Unbounded_String (if To_Right then In_Left else In_Right),
                  Dest_Path   => To_Unbounded_String (if To_Right then In_Right else In_Left),
                  Skip        => False,
                  Replaced    => Item.Kind in Left_Newer | Right_Newer));
         end;
      end if;
   end loop;
   Begin_Paste_Execution (Model, Actions, Files.File_System_Types.Drop_Copy, Clear_Clipboard => False);
   return Advance_Paste_Execution (Model, Settings, Paste_Execution_First_Batch);
end Bring_Up_To_Date;
