with Files.Model.Recent;
separate (Files.Operations.Opening)
function Open_Selected
  (Model     : in out Files.Model.Window_Model;
   Settings  : Files.Settings.Settings_Model;
   Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers)
   return Operation_Result
is
   Actions  : Files.Desktop_Applications.Open_Action_Vectors.Vector;
   Paths    : Files.Types.String_Vectors.Vector;
   Prepared : Operation_Result;
begin
   --  The checks every item must pass (the selection, no folder among
   --  several, an action for each type, no unsafe placeholder) are
   --  Prepare_Open_Actions', which reports the first refusal.
   Prepare_Open_Actions (Model, Settings, Modifiers, Actions, Paths, Prepared);
   if Prepared.Status /= Operation_Success then
      return Prepared;
   elsif Actions.Is_Empty then
      --  A folder: open it in the window.
      declare
         procedure Install
           (Model : in out Files.Model.Window_Model;
            Load  : Files.File_System.Directory_Load_Result) is
         begin
            Files.Model.Navigate_To (Model, To_String (Load.Path), Load.Items);
            --  Opening a folder records it too: recent folders are useful.
            Files.Model.Recent.Note_Recent_Open (Model, To_String (Load.Path));
         end Install;
      begin
         return Support.Load_And_Show (Model, Settings, To_String (Prepared.Path), Install'Access);
      end;
   end if;
   return Launch_Open_Actions (Model, Actions, Paths);
end Open_Selected;
