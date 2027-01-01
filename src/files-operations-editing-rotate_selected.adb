with Files.File_Types;
with Files.File_System.Picture_Turning;
with Files.Items;
separate (Files.Operations.Editing)
function Rotate_Selected
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Turns    : Files.Images.Turning.Quarter_Turns)
   return Operation_Result
is
   Refusal : constant Operation_Result := Selection_Refusal (Model);
   Items   : constant Files.Items.Item_Vectors.Vector := Files.Model.Selection.Selected_Items (Model);
   Turned  : Files.Undo.History.Undo_Item_Vectors.Vector;
   --  The first picture that could not be turned, and why.
   Problem      : Files.Types.UString;
   Problem_Path : Files.Types.UString;
begin
   if Refusal.Status /= Operation_Success then
      return Refusal;
   end if;

   for Item of Items loop
      exit when Files.Jobs.Context.Cancelled;
      if Files.File_Types.Is_Turnable_Picture (To_String (Item.Filetype)) then
         declare
            Identity : Files.Types.UString;
            Done     : constant Files.File_System.Mutation_Result :=
              Files.File_System.Picture_Turning.Turn_Picture
                (To_String (Item.Full_Path), Turns, Expected => "", Identity => Identity);
         begin
            if Done.Success then
               Turned.Append
                 (Files.Undo.History.Undo_Item'
                    (From          => Item.Full_Path,
                     To            => To_Unbounded_String (Files.Undo.Payloads.Turn_Text (4 - Turns)),
                     Forward       => To_Unbounded_String (Files.Undo.Payloads.Turn_Text (Turns)),
                     Identity      => Identity,
                     Tree_Revision => Null_Unbounded_String));
            elsif Length (Problem) = 0 then
               Problem := Done.Error_Key;
               Problem_Path := Item.Full_Path;
            end if;
         end;
      end if;
   end loop;

   if Turned.Is_Empty then
      return
        Failed
          --  Nothing in the selection was a picture to turn, unless it was
          --  stopped or refused; one among pictures is passed over.
          (Model,
           (if Length (Problem) > 0 then To_String (Problem)
            elsif Files.Jobs.Context.Cancelled then "error.rotate.failed"
            else "error.rotate.unsupported"),
           To_String (Problem_Path));
   end if;
   declare
      Notice : constant String :=
        Undo_Notice (Record_Undo (Model, Files.Undo.History.Undo_Turn_Picture, Published (Turned)));
   begin
      if Length (Problem) > 0 then
         --  Those turned are shown, with what went wrong with another.
         Reload_With_Error (Model, Settings, To_String (Problem), Notice_Key => Notice);
         return Make_Result (Operation_Failed, To_String (Problem), To_String (Problem_Path));
      end if;
      --  They stay selected, to be turned again.
      declare
         Reloaded : constant Operation_Result :=
           Reload_Saying (Model, Settings, Notice, Preserve_Selection => True);
      begin
         return
           (if Reloaded.Status = Operation_Success
            then Make_Result (Operation_Success, "", To_String (Turned.First_Element.From))
            else Reloaded);
      end;
   end;
end Rotate_Selected;
