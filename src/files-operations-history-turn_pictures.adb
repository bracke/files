with Files.File_System.Picture_Turning;
separate (Files.Operations.History)
--  Turn each picture of Action as Side says, skipping those an earlier,
--  partly failed pass turned. Each is replaced, so its new identity is kept
--  with its marker, and both are written before the next is touched.
function Turn_Pictures
  (Action : in out Files.Undo.History.Undo_Entry;
   Model  : in out Files.Model.Window_Model;
   Side   : Files.Undo.History.History_Side)
   return Replay_Outcome
is
   use type Files.Undo.History.History_Side;
   Undoing : constant Boolean := Side = Files.Undo.History.Undo_Side;
   Done    : Path_Sets.Set := To_Set (if Undoing then Action.Reverse_Completed else Action.Forward_Completed);
   Outcome : Replay_Outcome := Replayed;
begin
   for Index in Action.Items.First_Index .. Action.Items.Last_Index loop
      if Files.Jobs.Context.Cancelled then
         return Stopped;
      end if;
      declare
         Path     : constant String := To_String (Action.Items (Index).From);
         Text     : constant String := To_String (if Undoing then Action.Items (Index).To
                                                  else Action.Items (Index).Forward);
         Expected : constant String := To_String (Action.Items (Index).Identity);
         Identity : Files.Types.UString;
      begin
         if Done.Contains (Path) then
            null;
         elsif Expected = ""
           or else not Files.Undo.Payloads.Is_Turn_Text (Text)
           or else not Files.File_System.Picture_Turning.Turn_Picture
                         (Path, Files.Undo.Payloads.Turns_In (Text), Expected, Identity).Success
         then
            Outcome := Item_Failed;
         else
            Done.Include (Path);
            Action.Items (Index).Identity := Identity;
            if Undoing then
               Action.Reverse_Completed.Append (Action.Items (Index).From);
            else
               Action.Forward_Completed.Append (Action.Items (Index).From);
            end if;
            Files.Undo.Journal.Checkpoint (Files.Model.History.State (Model), Action, Side);
         end if;
      end;
   end loop;
   return Outcome;
end Turn_Pictures;
