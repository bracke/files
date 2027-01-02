with Files.Model.Handover;
with Files.Model.Tabs;
with Files.Commands.Context_Menus;
with Files.Commands.Status;
with Files.Model.Context_Menu;
separate (Files.Controller.Handle_Key)
--  The context menu on top owns the keyboard: Up and Down step over its
--  enabled command rows, Home and End jump to the first and last of them
--  (Files.Model.Context_Menu.Move_Highlight), Enter asks for the
--  highlighted row to be run (as a click on it is, by the interaction
--  layer, which holds the settings path), and every other key is consumed
--  so the grid behind stays put.
procedure Context_Menu_Key (Handled : out Boolean; Result : out Controller_Result) is
   use type Files.Commands.Context_Menus.Context_Menu_Row_Kind;
   Rows      : constant Files.Commands.Context_Menus.Context_Menu_Rows :=
     Files.Commands.Context_Menus.Context_Menu_Rows_For
       (Files.Model.Context_Menu.Target_Of (Model),
        Listed_Elsewhere =>
           Files.Model.Filtering.Search_Results_Are_Active (Model) or else Files.Model.Recent.In_Recent_View (Model),
        In_Trash         => Files.Model.Current_Is_Trash (Model),
        In_Recent        => Files.Model.Recent.In_Recent_View (Model),
        Two_Files        => Files.Model.Selection.Two_Files_Selected (Model),
        One_Folder       => Files.Model.Selection.One_Folder_Selected (Model),
        Several          => Files.Model.Selection.Selected_Count (Model) > 1,
        One_File         => Files.Model.Selection.One_File_Selected (Model),
        Pictures         => Files.Model.Selection.Includes_Turnable_Picture (Model),
        Two_Folders      => Files.Model.Selection.Two_Folders_Selected (Model),
        PDFs             => Files.Model.Selection.Several_PDFs_Selected (Model),
        One_PDF          => Files.Model.Selection.One_PDF_Selected (Model),
        Sound            => Files.Model.Selection.One_Sound_Selected (Model),
        Last_Tab         => Files.Model.Active_Tab (Model) = Files.Model.Tabs.Count (Model),
        Only_Tab         => Files.Model.Tabs.Count (Model) = 1,
        Elevation        => Files.Model.Can_Elevate (Model),
        Split            => Files.Model.Is_Split (Model),
        Own_Commands     => Natural (Settings.Commands.Length),
        Handover         => Files.Model.Handover.Offers (Model));
   Current   : constant Natural := Files.Model.Context_Menu.Highlight (Model);

   --  The rows the highlight may land on: enabled command rows.
   function Selectable return Files.Model.Context_Menu.Row_Flags is
     ([for Index in 1 .. Rows.Count =>
         Rows.Rows (Index).Kind = Files.Commands.Context_Menus.Menu_Command
         and then Files.Commands.Status.Is_Enabled (Rows.Rows (Index).Command, Model)]);

   --  Move the highlight by Step selectable rows and report whether it moved.
   function Moved (Step : Integer) return Controller_Result is
   begin
      Files.Model.Context_Menu.Move_Highlight (Model, Selectable, Step);
      return Changed_Result (Current, Files.Model.Context_Menu.Highlight (Model), Controller_Selection_Moved);
   end Moved;
begin
   Handled := True;
   Result := Make_Result (Controller_Ignored);
   if Modifiers /= Guikit.Input.No_Modifiers then
      return;
   end if;
   case Key is
      when Guikit.Input.Key_Return =>
         if Current in 1 .. Rows.Count
           and then Rows.Rows (Current).Kind = Files.Commands.Context_Menus.Menu_Command
         then
            Result :=
              (Make_Result (Controller_Activation_Requested, Rows.Rows (Current).Command) with delta
                 Activation => Run_Menu_Row);
         else
            --  Nothing highlighted (a mouse-opened menu not yet arrowed): a
            --  bare Enter just dismisses it.
            Files.Model.Context_Menu.Close (Model);
            Result := Successful_Command_Result (Files.Commands.Close_Overlay_Command);
         end if;
      when others =>
         declare
            Step : constant Integer :=
              Files.Input_Actions.List_Step (Files.Input_Actions.Grid_Navigation_Of (Key), Rows.Count);
         begin
            if Step /= 0 then
               Result := Moved (Step);
            end if;
         end;
   end case;
end Context_Menu_Key;
