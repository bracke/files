with Files.Rendering;
with Ada.Calendar;
with Ada.Strings.Fixed;
with Files.Commands.Overlay_Buttons;
with Files.Model.Quick_Look;
with Files.UI_Types;
with Files.Operations.Opening.Testing;
with Files.Operation_Results;
with Files.Settings.Testing;
with Files.Settings.Open_Actions;
separate (Files_Suite.Open_Actions)
   procedure Test_Return_And_Double_Click_Open (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Settings  : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Arguments : Files.Settings.String_Vectors.Vector;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers;
      Model     : Files.Model.Window_Model := Sample_Model;
      Result    : Files.Operation_Results.Operation_Result;
      Routed    : Files.Controller.Controller_Result;
   begin
      --  Keep the configured-action contracts deterministic; the host opener
      --  fallback would otherwise resolve unmapped lookups in this environment.
      Settings.Use_System_Default_Opener := False;
      Arguments.Append (To_Unbounded_String ("--readonly"));
      Arguments.Append (To_Unbounded_String ("{path}"));
      Arguments.Append (To_Unbounded_String ("{name}"));
      Modifiers (Guikit.Input.Control_Key) := True;
      Files.Model.Selection.Select_Visible (Model, 1);

      Files.Model.Set_Error (Model, "error.open_action.missing");
      Files.Settings.Testing.Add_Open_Action
        (Settings,
         "text/plain+control",
         Files.Settings.Open_Actions.Make_Action (No_Op_Executable, Arguments));
      Result := Files.Operations.Opening.Testing.Prepare_Open_Selected_Action (Model, Settings, Modifiers);
      Files_Suite.Support.Assert_Equal
        (Result.Status,
         Files.Operation_Results.Operation_Success,
         "modifier-specific action can be prepared");
      Files_Suite.Support.Assert_Equal
        (To_String (Result.Action.Arguments.Element (2)),
         Join (Root, "Alpha.txt"),
         "prepared modifier-specific action expands path");
      Routed := Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return, Modifiers);
      Files_Suite.Support.Assert_Equal
        (Routed.Command,
         Files.Commands.Open_Selected_Items_Command,
         "Return routes file open command");
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Action_Executed,
         "Return executes configured open action");
      Files_Suite.Support.Assert_Equal
        (To_String (Routed.Operation.Action.Arguments.Element (2)),
         Join (Root, "Alpha.txt"),
         "Return open preserves modifier-specific action lookup");
      Files_Suite.Support.Assert_Equal (Files.Model.Last_Error_Key (Model), "", "Return open clears stale error state");

      Files.Model.Selection.Select_Visible (Model, 2);
      Routed :=
        Files.Controller.Handle_Item_Click
          (Model, Settings, Visible_Index => 1, Activate => True, Modifiers => Modifiers);
      Files_Suite.Support.Assert_Equal
        (Routed.Command,
         Files.Commands.Open_Selected_Items_Command,
         "double-click file routes open command");
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Action_Executed,
         "double-click file executes configured action");
      Files_Suite.Support.Assert_Equal
        (Files.Model.Selection.Selected_Index (Model), 1, "double-click selects activated file");

      --  An application can take long to show itself: until its time is
      --  over the bottom bar says what was handed over.
      Assert (Files.Model.Launch_Is_Noted (Model) and then Files.Model.Launch_Name (Model) = "Alpha.txt",
              "a started file is said by name: " & Files.Model.Launch_Name (Model));
      declare
         use type Ada.Calendar.Time;
         Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         Start    : constant Ada.Calendar.Time := Ada.Calendar.Clock;
      begin
         Assert (Ada.Strings.Fixed.Index (To_String (Snapshot.Launch_Text), "Alpha.txt") > 0,
                 "the bottom bar says so: " & To_String (Snapshot.Launch_Text));
         Files.Model.Expire_Launch_Notice (Model, Start);
         Assert (Files.Model.Launch_Is_Noted (Model), "for its time");
         Files.Model.Expire_Launch_Notice (Model, Start + Files.Model.Launch_Notice_Time + 1.0);
         Assert (not Files.Model.Launch_Is_Noted (Model)
                 and then Length (Files.Rendering.Build_Snapshot (Model, Settings).Launch_Text) = 0,
                 "and no longer");
      end;

      --  Quick Look's Open button runs the same command: the preview gives
      --  way, and the item is opened as the double click opened it.
      Files.Model.Quick_Look.Toggle (Model);
      Assert (Files.Model.Quick_Look.Is_Open (Model), "Quick Look opens over the selected file");
      Assert
        (Files.Commands.Overlay_Buttons.Accepts
           (Files.UI_Types.Quick_Look_Overlay, Files.Commands.Open_Selected_Items_Command),
         "Quick Look answers its Open button's command while it is on top");
      Routed :=
        Files.Controller.Execute_Non_Settings_Command
          (Files.Commands.Open_Selected_Items_Command, Model, Settings, Modifiers);
      Assert (not Files.Model.Quick_Look.Is_Open (Model), "opening from Quick Look closes the preview");
      Files_Suite.Support.Assert_Equal
        (Routed.Operation.Status,
         Files.Operation_Results.Operation_Action_Executed,
         "opening from Quick Look executes the configured action");

      --  Enter in the preview is the same button.
      Files.Model.Quick_Look.Toggle (Model);
      Routed :=
        Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return, Guikit.Input.No_Modifiers);
      Assert (not Files.Model.Quick_Look.Is_Open (Model), "Enter in Quick Look closes the preview");
      Files_Suite.Support.Assert_Equal
        (Routed.Command, Files.Commands.Open_Selected_Items_Command, "and runs the open command");
   end Test_Return_And_Double_Click_Open;
