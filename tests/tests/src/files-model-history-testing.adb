with Files.Model.Support;

package body Files.Model.History.Testing is

   procedure Clear_Undo (Model : in out Window_Model) is
   begin
      Files.Model.Support.Touch_Header (Model);
      for Action of Model.History.Undo_Stack loop
         Model.History.Retired_Discards.Append (Files.Undo.History.Replaced_Trash (Action));
      end loop;
      for Action of Model.History.Redo_Stack loop
         Model.History.Retired_Discards.Append (Files.Undo.History.Replaced_Trash (Action));
      end loop;
      Model.History.Undo_Stack.Clear;
      Model.History.Redo_Stack.Clear;
      Model.History.Journal_Dirty := True;
   end Clear_Undo;

end Files.Model.History.Testing;
