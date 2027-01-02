with Files.File_System.Entry_Times;
with Files.Items;
with Files.Jobs.Context;
with Hostkit.Metadata_Copy;
separate (Files.Operations.Metadata)
function Set_Modified_Time
  (Model    : in out Files.Model.Window_Model;
   Modified : Ada.Calendar.Time;
   Settings : Files.Settings.Settings_Model)
   return Operation_Result
is
   use type Files.Types.Item_Kind;
   Failed_Key : constant String := "error.date.failed";
   Refusal    : constant Operation_Result := Creation_Refusal (Model, Failed_Key);
   Items      : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);
   Changed    : Files.Undo.History.Undo_Item_Vectors.Vector;
   --  The first that kept its time, and why.
   Problem, Problem_Path : Files.Types.UString;
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   end if;
   for Item of Items loop
      exit when Files.Jobs.Context.Cancelled;
      if Item.Kind /= Files.Types.Symlink_Item then
         declare
            Before, After : Hostkit.Metadata_Copy.Entry_Times;
            Identity      : Files.Types.UString;
            Done          : constant Files.File_System.Mutation_Result :=
              Files.File_System.Entry_Times.Set_Modified
                (To_String (Item.Full_Path), Modified, Before, After, Identity);
         begin
            if Done.Success then
               Changed.Append
                 (Files.Undo.History.Undo_Item'
                    (From          => Item.Full_Path,
                     To            => To_Unbounded_String (Files.Undo.Payloads.Times_Text (Before)),
                     Forward       => To_Unbounded_String (Files.Undo.Payloads.Times_Text (After)),
                     Identity      => Identity,
                     Tree_Revision => Null_Unbounded_String));
            elsif Length (Problem) = 0 then
               Problem := Done.Error_Key;
               Problem_Path := Item.Full_Path;
            end if;
         end;
      end if;
   end loop;
   if Changed.Is_Empty then
      return
        Failed (Model, (if Length (Problem) > 0 then To_String (Problem) else Failed_Key), To_String (Problem_Path));
   end if;
   declare
      Notice : constant String :=
        Undo_Notice (Record_Undo (Model, Files.Undo.History.Undo_Set_Times, Published (Changed)));
   begin
      if Length (Problem) > 0 then
         Reload_With_Error (Model, Settings, To_String (Problem), Notice_Key => Notice);
         return Make_Result (Operation_Failed, To_String (Problem), To_String (Problem_Path));
      end if;
      declare
         Reloaded : constant Operation_Result := Reload_Saying (Model, Settings, Notice, Preserve_Selection => True);
      begin
         return
           (if Reloaded.Status = Operation_Success
            then Make_Result (Operation_Success, "", To_String (Changed.First_Element.From))
            else Reloaded);
      end;
   end;
end Set_Modified_Time;
